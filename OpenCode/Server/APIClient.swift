import Foundation

// MARK: - Errors

struct APIError: LocalizedError, Equatable {
    var message: String
    var status: Int?
    var isTransport: Bool = false

    var errorDescription: String? { message }
    var isCredentialRejection: Bool { status == 401 }

    static func transport(_ error: Error) -> APIError {
        APIError(message: Self.friendlyMessage(for: error), status: nil, isTransport: true)
    }

    static func friendlyMessage(for error: Error) -> String {
        guard let urlError = error as? URLError else { return error.localizedDescription }
        switch urlError.code {
        case .cannotFindHost, .dnsLookupFailed: return "Couldn’t find that server. Check the address and that you’re on the same network."
        case .cannotConnectToHost: return "The server didn’t accept the connection. Is OpenCode running?"
        case .timedOut: return "The server didn’t answer in time."
        case .notConnectedToInternet, .networkConnectionLost: return "You appear to be offline."
        case .appTransportSecurityRequiresSecureConnection: return "The server requires HTTPS."
        case .cancelled: return "Cancelled."
        default: return urlError.localizedDescription
        }
    }
}

// MARK: - Pairing result

struct PairingResult: Equatable {
    var origin: String
    var token: String
    var deviceName: String?
}

// MARK: - Client

/// Transport for the OpenCode V2 REST + SSE contract. Stateless: every call
/// receives the server it targets, and every candidate origin is tried until
/// one answers.
final class APIClient: @unchecked Sendable {
    private let session: URLSession

    init() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 60
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.httpAdditionalHeaders = ["Accept": "application/json"]
        session = URLSession(configuration: configuration)
    }

    // MARK: Requests

    private func makeRequest(
        origin: String,
        server: ServerConfig?,
        path: String,
        query: [URLQueryItem],
        method: String,
        body: Data?,
        timeout: TimeInterval,
        useAuth: Bool,
        accept: String?
    ) -> URLRequest? {
        guard let base = URL(string: origin), var components = URLComponents(url: base, resolvingAgainstBaseURL: false) else { return nil }
        var basePath = components.path
        while basePath.hasSuffix("/") { basePath.removeLast() }
        let suffix = path.hasPrefix("/") ? path : "/" + path
        components.path = basePath + suffix
        if !query.isEmpty { components.queryItems = query }
        guard let url = components.url else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = timeout
        request.httpBody = body
        if let accept {
            request.setValue(accept, forHTTPHeaderField: "Accept")
        }
        if let body, method != "GET" {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if useAuth, let server {
            let raw = "\(server.username.isEmpty ? "opencode" : server.username):\(server.password)"
            let encoded = Data(raw.utf8).base64EncodedString()
            request.setValue("Basic \(encoded)", forHTTPHeaderField: "Authorization")
            for (key, value) in server.customHeaders where !key.isEmpty {
                request.setValue(value, forHTTPHeaderField: key)
            }
        }
        return request
    }

    /// Executes a request across the server's candidate origins. Connection
    /// failures move to the next address; an HTTP answer is final.
    func perform(
        server: ServerConfig,
        path: String,
        query: [URLQueryItem] = [],
        method: String = "GET",
        body: Data? = nil,
        timeout: TimeInterval = 20,
        useAuth: Bool = true,
        origins: [String]? = nil
    ) async throws -> Data {
        let candidates = origins ?? server.candidateOrigins
        guard !candidates.isEmpty else {
            throw APIError(message: "The server address isn’t valid.", status: nil)
        }
        var lastError: APIError?
        for origin in candidates {
            guard let request = makeRequest(
                origin: origin, server: server, path: path, query: query,
                method: method, body: body, timeout: timeout, useAuth: useAuth, accept: nil
            ) else {
                lastError = APIError(message: "The server address isn’t valid.", status: nil)
                continue
            }
            do {
                let (data, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse else {
                    lastError = APIError(message: "The server sent an unexpected response.", status: nil)
                    continue
                }
                if (200..<300).contains(http.statusCode) { return data }
                throw Self.apiError(from: data, status: http.statusCode)
            } catch let error as APIError {
                throw error
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                lastError = APIError.transport(error)
            }
        }
        throw lastError ?? APIError(message: "Couldn’t reach the server.", status: nil, isTransport: true)
    }

    func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw APIError(message: "The server sent a response this app couldn’t read.", status: nil)
        }
    }

    func request<T: Decodable>(
        _ type: T.Type,
        server: ServerConfig,
        path: String,
        query: [URLQueryItem] = [],
        method: String = "GET",
        body: Data? = nil,
        timeout: TimeInterval = 20
    ) async throws -> T {
        let data = try await perform(server: server, path: path, query: query, method: method, body: body, timeout: timeout)
        return try decode(type, from: data)
    }

    func requestWithLatency<T: Decodable>(
        _ type: T.Type,
        server: ServerConfig,
        path: String,
        timeout: TimeInterval = 10
    ) async throws -> (value: T, milliseconds: Int) {
        let start = Date()
        var lastError: Error = APIError(message: "Couldn’t reach the server.", status: nil, isTransport: true)
        for origin in server.candidateOrigins {
            do {
                let data = try await perform(server: server, path: path, timeout: timeout, origins: [origin])
                let value = try decode(type, from: data)
                return (value, max(1, Int(Date().timeIntervalSince(start) * 1000)))
            } catch let error as APIError where error.isTransport || error.status == nil {
                lastError = error
                continue
            }
        }
        throw lastError
    }

    static func apiError(from data: Data, status: Int) -> APIError {
        var message = "The server answered with status \(status)."
        if let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let error = object["error"] as? [String: Any], let text = error["message"] as? String {
                message = text
            } else if let text = object["error"] as? String {
                message = text
            } else if let text = object["message"] as? String {
                message = text
            }
        }
        if status == 401 {
            message = "The server rejected this device’s credentials. Pair again or check the password."
        }
        return APIError(message: message, status: status)
    }

    // MARK: Endpoints

    func info(server: ServerConfig) async throws -> ServerInfo {
        try await request(ServerInfo.self, server: server, path: "/api/info", timeout: 10)
    }

    /// Redeems a single-use pairing code. The first origin to answer wins;
    /// the code is spent on arrival, so each candidate is tried exactly once.
    func redeem(link: PairingLink) async throws -> PairingResult {
        var seen = Set<String>()
        let origins = link.origins.filter { seen.insert($0).inserted }
        guard !origins.isEmpty else {
            throw APIError(message: "The pairing link doesn’t list a server address.", status: nil)
        }
        let encodedCode = link.code.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? link.code
        let anonymous = ServerConfig(urlString: origins[0], password: "")
        return try await withThrowingTaskGroup(of: Result<PairingResult, APIError>.self) { group in
            for origin in origins {
                group.addTask { [self] in
                    do {
                        let data = try await perform(
                            server: anonymous, path: "/auth/connect/\(encodedCode)",
                            timeout: 20, useAuth: false, origins: [origin]
                        )
                        struct Payload: Decodable {
                            struct Device: Decodable { var name: String? }
                            var token: String
                            var device: Device?
                        }
                        let payload: Payload
                        do { payload = try JSONDecoder().decode(Payload.self, from: data) } catch {
                            throw APIError(message: "The server answered but didn’t return a pairing token.", status: nil)
                        }
                        let name = payload.device?.name?.trimmingCharacters(in: .whitespacesAndNewlines)
                        return .success(PairingResult(origin: origin, token: payload.token, deviceName: name?.isEmpty == true ? nil : name))
                    } catch let error as APIError {
                        return .failure(error)
                    } catch {
                        return .failure(APIError.transport(error))
                    }
                }
            }
            var failures: [APIError] = []
            for try await result in group {
                switch result {
                case .success(let value):
                    group.cancelAll()
                    return value
                case .failure(let error):
                    failures.append(error)
                }
            }
            if failures.contains(where: { $0.status == 401 }) {
                throw APIError(message: "This pairing code expired or was already used. Pairing links work once — generate a fresh code in OpenCode Desktop or with “opencode pair --remote”.", status: 401)
            }
            if let answered = failures.first(where: { !$0.isTransport }) {
                throw APIError(message: "Couldn’t pair with that code: \(answered.message)", status: answered.status)
            }
            throw failures.first ?? APIError(message: "Couldn’t reach any of the addresses in that pairing link.", status: nil, isTransport: true)
        }
    }

    func sessions(server: ServerConfig) async throws -> [Session] {
        struct Payload: Decodable {
            struct Row: Decodable {
                struct Time: Decodable { var updated: Double?; var created: Double?; var archived: Double?; var busy: Double? }
                struct Location: Decodable { var directory: String? }
                var id: String
                var title: String?
                var time: Time?
                var location: Location?
                var parentID: String?
                var agent: String?
            }
            var data: [Row]
        }
        let payload: Payload = try await request(Payload.self, server: server, path: "/api/session")
        let now = Date()
        return payload.data.map { row in
            let rawUpdated = row.time?.updated ?? 0
            let updated = rawUpdated > 0 ? Date(timeIntervalSince1970: rawUpdated / 1000) : now
            let created = row.time?.created.flatMap { $0 > 0 ? Date(timeIntervalSince1970: $0 / 1000) : nil }
            return Session(
                id: row.id,
                title: row.title ?? "",
                updatedAt: updated,
                createdAt: created,
                parentID: row.parentID,
                directory: row.location?.directory,
                agent: row.agent,
                archived: row.time?.archived != nil,
                busy: row.time?.busy != nil
            )
        }
    }

    func createSession(server: ServerConfig, directory: String, id: String) async throws -> Session {
        struct Body: Encodable { struct Location: Encodable { var directory: String }; var id: String; var location: Location }
        struct Payload: Decodable { var data: CreateRow }
        let body = try JSONEncoder().encode(Body(id: id, location: .init(directory: directory)))
        let payload: Payload = try await request(Payload.self, server: server, path: "/api/session", method: "POST", body: body)
        return Session(
            id: payload.data.id,
            title: payload.data.title ?? "",
            updatedAt: Date(),
            directory: payload.data.location?.directory ?? directory
        )
    }

    func deleteSession(server: ServerConfig, id: String) async throws {
        _ = try await perform(server: server, path: "/api/session/\(Self.escape(id))", method: "DELETE")
    }

    func renameSession(server: ServerConfig, id: String, title: String) async throws {
        struct Body: Encodable { var title: String }
        _ = try await perform(server: server, path: "/api/session/\(Self.escape(id))", method: "PATCH", body: try JSONEncoder().encode(Body(title: title)))
    }

    func setSessionModel(server: ServerConfig, id: String, ref: ModelRef) async throws {
        struct Body: Encodable {
            struct Model: Encodable { var id: String; var providerID: String; var variant: String? }
            var model: Model
        }
        let body = try JSONEncoder().encode(Body(model: .init(id: ref.id, providerID: ref.providerID, variant: ref.variant)))
        _ = try await perform(server: server, path: "/api/session/\(Self.escape(id))/model", method: "POST", body: body)
    }

    func setSessionAgent(server: ServerConfig, id: String, agent: String) async throws {
        struct Body: Encodable { var agent: String }
        _ = try await perform(server: server, path: "/api/session/\(Self.escape(id))/agent", method: "POST", body: try JSONEncoder().encode(Body(agent: agent)))
    }

    func sendPrompt(server: ServerConfig, sessionID: String, text: String, messageID: String, attachments: [PendingAttachment] = []) async throws {
        struct Body: Encodable {
            struct File: Encodable { var uri: String; var name: String }
            var id: String
            var text: String
            var files: [File]?
        }
        let files: [Body.File]? = attachments.isEmpty ? nil : attachments.map {
            Body.File(uri: "data:image/jpeg;base64," + $0.data.base64EncodedString(), name: $0.name)
        }
        let body = try JSONEncoder().encode(Body(id: messageID, text: text, files: files))
        _ = try await perform(server: server, path: "/api/session/\(Self.escape(sessionID))/prompt", method: "POST", body: body, timeout: 30)
    }

    func prompt(server: ServerConfig, sessionID: String, text: String, messageID: String) async throws {
        try await sendPrompt(server: server, sessionID: sessionID, text: text, messageID: messageID)
    }

    func interrupt(server: ServerConfig, sessionID: String) async throws {
        _ = try await perform(server: server, path: "/api/session/\(Self.escape(sessionID))/interrupt", method: "POST", body: Data("{}".utf8))
    }

    func messages(server: ServerConfig, sessionID: String) async throws -> [TranscriptItem] {
        let data = try await perform(
            server: server,
            path: "/api/session/\(Self.escape(sessionID))/message",
            query: [URLQueryItem(name: "order", value: "desc"), URLQueryItem(name: "limit", value: "200")]
        )
        struct Payload: Decodable { var data: [WireMessage] }
        let payload: Payload
        do { payload = try JSONDecoder().decode(Payload.self, from: data) } catch {
            throw APIError(message: "The transcript response couldn’t be read.", status: nil)
        }
        return TranscriptBuilder.build(from: Array(payload.data.reversed()))
    }

    func models(server: ServerConfig) async throws -> [ModelInfo] {
        let payload: Envelope<[ModelInfo]> = try await request(Envelope<[ModelInfo]>.self, server: server, path: "/api/model")
        return payload.data.filter(\.isSelectable)
    }

    func agents(server: ServerConfig) async throws -> [AgentInfo] {
        let payload: Envelope<[AgentInfo]> = try await request(Envelope<[AgentInfo]>.self, server: server, path: "/api/agent")
        return payload.data.filter { !$0.name.isEmpty }
    }

    func defaultDirectory(server: ServerConfig) async throws -> String? {
        let payload: DirectoryPayload? = try? await request(DirectoryPayload.self, server: server, path: "/api/location")
        guard let directory = payload?.directory, !directory.isEmpty else { return nil }
        return directory
    }

    /// Reads a `{data: [...]}` list of free-form objects into detail entries.
    func detailEntries(server: ServerConfig, path: String, kind: ServerDetailEntry.Kind) async throws -> [ServerDetailEntry] {
        let payload: Envelope<[JSONValue]> = try await request(Envelope<[JSONValue]>.self, server: server, path: path)
        return payload.data.enumerated().compactMap { index, value in
            guard let object = value.object else { return nil }
            let name = object["name"]?.string ?? object["id"]?.string ?? object["label"]?.string ?? "Item \(index + 1)"
            let id = object["id"]?.string ?? object["name"]?.string ?? "\(index)"
            var status = object["status"]?.string ?? object["state"]?.string ?? ""
            if status.isEmpty {
                if let connected = object["connected"]?.bool { status = connected ? "connected" : "off" }
                else if let enabled = object["enabled"]?.bool { status = enabled ? "enabled" : "disabled" }
                else { status = "available" }
            }
            let detail = object["description"]?.string ?? object["error"]?.string ?? object["method"]?.string ?? object["type"]?.string
            return ServerDetailEntry(id: "\(kind.rawValue)-\(id)", name: name, status: status, detail: detail, kind: kind)
        }
    }

    func plugins(server: ServerConfig) async throws -> [String] {
        let payload: Envelope<[JSONValue]> = try await request(Envelope<[JSONValue]>.self, server: server, path: "/api/plugin")
        return payload.data.compactMap { value in
            if let text = value.string { return text }
            return value["id"]?.string ?? value["name"]?.string
        }
    }

    // MARK: Event stream

    func events(server: ServerConfig) -> AsyncThrowingStream<ServerEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task { [session] in
                var lastError: Error?
                for origin in server.candidateOrigins {
                    if Task.isCancelled { break }
                    guard var request = self.makeRequest(
                        origin: origin, server: server, path: "/api/event", query: [], method: "GET",
                        body: nil, timeout: 60 * 60 * 24, useAuth: true, accept: "text/event-stream"
                    ) else { continue }
                    request.timeoutInterval = 60 * 60 * 24
                    do {
                        let (bytes, response) = try await session.bytes(for: request)
                        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                            throw APIError(message: "The event stream was refused.", status: status)
                        }
                        var dataLines: [String] = []
                        for try await line in bytes.lines {
                            if line.isEmpty {
                                if !dataLines.isEmpty {
                                    let text = dataLines.joined(separator: "\n")
                                    dataLines.removeAll()
                                    if let event = Self.decodeEvent(text) {
                                        continuation.yield(event)
                                    }
                                }
                            } else if line.hasPrefix("data:") {
                                var value = String(line.dropFirst(5))
                                if value.hasPrefix(" ") { value.removeFirst() }
                                dataLines.append(value)
                            } else if line.hasPrefix("event:") {
                                // The type travels in the JSON payload; ignore this field.
                            }
                        }
                        continuation.finish()
                        return
                    } catch is CancellationError {
                        continuation.finish()
                        return
                    } catch {
                        lastError = error
                        continue
                    }
                }
                continuation.finish(throwing: lastError ?? APIError(message: "The event stream ended.", status: nil, isTransport: true))
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    static func decodeEvent(_ text: String) -> ServerEvent? {
        guard let data = text.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(ServerEvent.self, from: data)
    }

    static func escape(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? value
    }
}

// MARK: - Shared row models

private struct CreateRow: Decodable {
    struct Location: Decodable { var directory: String? }
    var id: String
    var title: String?
    var location: Location?
}

// MARK: - Wire messages

struct WireMessage: Decodable {
    struct Part: Decodable {
        var type: String
        var text: String?
        var name: String?
        var state: JSONValue?
        var content: [JSONValue]?
    }

    struct File: Decodable {
        var name: String?
        var mime: String?
        var uri: String?
    }

    struct WireError: Decodable {
        var type: String?
        var message: String?
    }

    struct Tokens: Decodable {
        var input: Double?
        var output: Double?
        var reasoning: Double?
    }

    var id: String
    var type: String
    var text: String?
    var content: [Part]?
    var files: [File]?
    var error: WireError?
    var name: String?
    var status: String?
    var tokens: Tokens?
    var outcome: String?
}

enum TranscriptBuilder {
    static func build(from messages: [WireMessage]) -> [TranscriptItem] {
        var items: [TranscriptItem] = []
        for message in messages {
            switch message.type {
            case "user":
                let files = (message.files ?? []).compactMap { $0.name ?? $0.uri.map { ($0 as NSString).lastPathComponent } }
                if !files.isEmpty {
                    items.append(TranscriptItem(id: "\(message.id)-files", kind: .userAttachments, text: files.joined(separator: ", ")))
                }
                let text = (message.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty {
                    items.append(TranscriptItem(id: message.id, kind: .userText, text: text))
                }
            case "assistant":
                var ordinal = 0
                let parts = message.content ?? []
                if parts.isEmpty, let text = message.text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
                    items.append(TranscriptItem(id: "\(message.id)-text", kind: .assistantText, text: text))
                }
                for part in parts {
                    switch part.type {
                    case "text":
                        let text = (part.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !text.isEmpty else { continue }
                        items.append(TranscriptItem(id: "\(message.id)-text-\(ordinal)", kind: .assistantText, text: text))
                        ordinal += 1
                    case "reasoning":
                        let text = (part.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !text.isEmpty else { continue }
                        items.append(TranscriptItem(id: "\(message.id)-reason-\(ordinal)", kind: .reasoning, text: text))
                        ordinal += 1
                    case "tool":
                        items.append(toolItem(messageID: message.id, ordinal: ordinal, part: part))
                        ordinal += 1
                    default:
                        continue
                    }
                }
                if let error = message.error, let text = error.message ?? error.type, !text.isEmpty {
                    items.append(TranscriptItem(id: "\(message.id)-error", kind: .error, text: text))
                }
                if let usage = message.tokens {
                    let total = Int((usage.input ?? 0) + (usage.output ?? 0) + (usage.reasoning ?? 0))
                    if total > 0, let index = items.lastIndex(where: { $0.kind == .assistantText }) {
                        items[index].tokens = total
                    }
                }
            case "error", "run_error", "failure":
                let text = message.error?.message ?? message.text ?? "The run failed."
                items.append(TranscriptItem(id: "\(message.id)-error", kind: .error, text: text))
            case "system", "notice", "synthetic":
                let text = (message.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty { items.append(TranscriptItem(id: message.id, kind: .notice, text: text)) }
            default:
                let text = (message.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty { items.append(TranscriptItem(id: message.id, kind: .notice, text: text)) }
            }
        }
        return items
    }

    private static func toolItem(messageID: String, ordinal: Int, part: WireMessage.Part) -> TranscriptItem {
        let state = part.state
        let status = state?["status"]?.string ?? "completed"
        var detail = state?["output"]?.displayText ?? state?["error"]?.displayText ?? ""
        if detail.isEmpty, let input = state?["input"] {
            detail = input.displayText
        }
        let title = state?["title"]?.string ?? part.name ?? "Tool"
        return TranscriptItem(
            id: "\(messageID)-tool-\(ordinal)",
            kind: .tool,
            text: detail,
            name: title,
            status: status
        )
    }
}
