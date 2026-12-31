import Foundation
import SwiftUI

// MARK: - Flexible JSON

/// Lenient JSON value used for server payloads this client only reads a few
/// fields from (tool state, SSE properties, plugin lists). Unknown shapes never
/// fail a whole response.
enum JSONValue: Codable, Hashable, Sendable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case array([JSONValue])
    case object([String: JSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() { self = .null; return }
        if let value = try? container.decode(Bool.self) { self = .bool(value); return }
        if let value = try? container.decode(Double.self) { self = .number(value); return }
        if let value = try? container.decode(String.self) { self = .string(value); return }
        if let value = try? container.decode([JSONValue].self) { self = .array(value); return }
        if let value = try? container.decode([String: JSONValue].self) { self = .object(value); return }
        self = .null
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .bool(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        case .null: try container.encodeNil()
        }
    }

    var string: String? {
        if case .string(let value) = self { return value }
        return nil
    }

    var double: Double? {
        switch self {
        case .number(let value): return value
        case .string(let value): return Double(value)
        default: return nil
        }
    }

    var int: Int? { double.map { Int($0) } }

    var bool: Bool? {
        if case .bool(let value) = self { return value }
        return nil
    }

    var array: [JSONValue]? {
        if case .array(let value) = self { return value }
        return nil
    }

    var object: [String: JSONValue]? {
        if case .object(let value) = self { return value }
        return nil
    }

    subscript(key: String) -> JSONValue? { object?[key] }

    /// A short human-readable rendering for rows that only need a string.
    var displayText: String {
        switch self {
        case .string(let value): return value
        case .number(let value): return value == value.rounded() && abs(value) < 1e15 ? String(Int(value)) : String(value)
        case .bool(let value): return value ? "true" : "false"
        case .null: return ""
        case .array(let values): return values.map(\.displayText).joined(separator: ", ")
        case .object(let map):
            return map.keys.sorted().map { "\($0): \(map[$0]?.displayText ?? "")" }.joined(separator: "\n")
        }
    }

    /// First string found under any of the given keys, at the top level.
    func string(forKeys keys: [String]) -> String? {
        guard let object else { return nil }
        for key in keys {
            if let value = object[key]?.string, !value.isEmpty { return value }
        }
        return nil
    }
}

// MARK: - Server

struct ServerConfig: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String = ""
    var urlString: String
    var alternateURLs: [String] = []
    var username: String = "opencode"
    var password: String = ""
    var customHeaders: [String: String] = [:]
    var reportedHostname: String?
    var createdAt: Date = Date()

    /// Normalizes user input ("my-mac.local:4096", "192.168.1.20:3000") into an
    /// origin with scheme and no trailing slash.
    static func normalize(_ raw: String) -> String? {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if !text.contains("://") {
            text = "http://" + text
        }
        guard var components = URLComponents(string: text),
              let scheme = components.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let host = components.host, !host.isEmpty else { return nil }
        components.scheme = scheme
        components.host = host.lowercased()
        components.query = nil
        components.fragment = nil
        var path = components.path
        while path.hasSuffix("/") { path.removeLast() }
        components.path = path
        return components.url?.absoluteString
    }

    /// Canonical origin used for requests. Never empty when init from a link.
    var origin: String { Self.normalize(urlString) ?? urlString }

    /// Every address to try, in order, without duplicates.
    var candidateOrigins: [String] {
        var seen = Set<String>()
        return ([origin] + alternateURLs.compactMap { Self.normalize($0) }).filter { seen.insert($0).inserted }
    }

    var hostLabel: String {
        guard let components = URLComponents(string: origin), let host = components.host else { return origin }
        if let port = components.port { return "\(host):\(port)" }
        return host
    }

    var routeLabel: String {
        (URLComponents(string: origin)?.scheme?.uppercased() ?? "HTTP") + " · " + hostLabel
    }

    static func prettyHost(_ host: String) -> String {
        let base = host.replacingOccurrences(of: ".local", with: "").replacingOccurrences(of: ".ts.net", with: "")
        let trimmed = base.split(separator: ".").first.map(String.init) ?? base
        return trimmed.split(separator: "-").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }

    /// The name shown everywhere: the user's name, else the machine's reported
    /// hostname, else a formatted first host label, else "OpenCode Server".
    var friendlyName: String {
        let chosen = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !chosen.isEmpty { return chosen }
        if let reported = reportedHostname?.trimmingCharacters(in: .whitespacesAndNewlines), !reported.isEmpty {
            return reported
        }
        if let host = URLComponents(string: origin)?.host, !host.isEmpty {
            let isAddress = host.allSatisfy { $0.isNumber || $0 == "." || $0 == ":" }
            if !isAddress { return Self.prettyHost(host) }
            return "Server " + (host.split(separator: ".").last.map(String.init) ?? "1")
        }
        return "OpenCode Server"
    }
}

struct ServerInfo: Codable, Hashable {
    var version: String
    var hostname: String?
    var urls: [String]?

    private enum CodingKeys: String, CodingKey { case version, hostname, urls }

    init(version: String, hostname: String? = nil, urls: [String]? = nil) {
        self.version = version
        self.hostname = hostname
        self.urls = urls
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = (try? container.decode(String.self, forKey: .version)) ?? "unknown"
        hostname = try? container.decodeIfPresent(String.self, forKey: .hostname)
        urls = try? container.decodeIfPresent([String].self, forKey: .urls)
    }
}

// MARK: - Sessions & transcript

struct Session: Identifiable, Codable, Hashable {
    var id: String
    var title: String
    var updatedAt: Date
    var createdAt: Date?
    var parentID: String?
    var directory: String?
    var agent: String?
    var archived: Bool = false
    var busy: Bool = false

    var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Untitled session" : trimmed
    }

    var projectName: String? {
        guard let directory, !directory.isEmpty else { return nil }
        let name = (directory as NSString).lastPathComponent
        return name.isEmpty ? nil : name
    }
}

enum TranscriptKind: String, Codable {
    case userText
    case userAttachments
    case assistantText
    case reasoning
    case tool
    case error
    case idle
    case notice
}

struct TranscriptItem: Identifiable, Codable, Hashable {
    var id: String
    var kind: TranscriptKind
    var text: String = ""
    var name: String?
    var status: String?
    var timestamp: Date?
    var tokens: Int?

    var isRunning: Bool {
        guard kind == .tool, let status = status?.lowercased() else { return false }
        return status == "pending" || status == "running" || status == "in_progress" || status == "started"
    }

    var isFailure: Bool {
        guard kind == .tool, let status = status?.lowercased() else { return false }
        return status == "error" || status == "failed"
    }
}

struct ModelRef: Codable, Hashable {
    var id: String
    var providerID: String
    var variant: String?
}

struct ModelInfo: Identifiable, Hashable, Decodable {
    var modelID: String
    var providerID: String
    var name: String
    var enabled: Bool = true
    var status: String = "stable"
    var inputs: [String] = []
    var contextLimit: Int?
    var variants: [String] = []

    var id: String { providerID + "/" + modelID }
    var ref: ModelRef { ModelRef(id: modelID, providerID: providerID) }
    var providerName: String { providerID.split(separator: "-").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ") }

    private enum CodingKeys: String, CodingKey {
        case modelID, providerID, name, enabled, status, capabilities, limit, variants
    }

    private struct Capabilities: Decodable { var input: [String]? }
    private struct Limit: Decodable { var context: Int? }
    private struct Variant: Decodable { var id: String }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        modelID = (try? container.decode(String.self, forKey: .modelID)) ?? ""
        providerID = (try? container.decode(String.self, forKey: .providerID)) ?? ""
        name = (try? container.decode(String.self, forKey: .name)) ?? modelID
        enabled = (try? container.decodeIfPresent(Bool.self, forKey: .enabled)) ?? true
        status = (try? container.decodeIfPresent(String.self, forKey: .status)) ?? "stable"
        inputs = (try? container.decodeIfPresent(Capabilities.self, forKey: .capabilities))?.input ?? []
        contextLimit = (try? container.decodeIfPresent(Limit.self, forKey: .limit))?.context
        variants = (try? container.decodeIfPresent([Variant].self, forKey: .variants))?.map(\.id) ?? []
    }

    /// The catalog rule from the reference client: keep every enabled model
    /// except deprecated ones. Alpha and beta are maturity labels, not filters.
    var isSelectable: Bool {
        enabled && status.lowercased() != "deprecated" && !modelID.isEmpty && !providerID.isEmpty
    }
}

struct AgentInfo: Identifiable, Hashable, Decodable {
    var name: String
    var description: String?
    var mode: String?

    var id: String { name }

    private enum CodingKeys: String, CodingKey { case name, description, mode }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = (try? container.decode(String.self, forKey: .name)) ?? ""
        description = try? container.decodeIfPresent(String.self, forKey: .description)
        mode = try? container.decodeIfPresent(String.self, forKey: .mode)
    }
}

struct ServerEvent: Decodable {
    var type: String
    var properties: JSONValue?

    var sessionID: String? {
        properties?.string(forKeys: ["sessionID", "sessionId", "session_id"])
            ?? properties?["session"]?["id"]?.string
            ?? properties?["info"]?["sessionID"]?.string
    }
}

/// Detail rows for the Server Details page (MCP servers, accounts, skills).
struct ServerDetailEntry: Identifiable, Hashable {
    var id: String
    var name: String
    var status: String
    var detail: String?
    var kind: Kind

    enum Kind: String { case mcp, account, skill }
}

// MARK: - Envelope

struct Envelope<Value: Decodable>: Decodable {
    var data: Value
}

struct DirectoryPayload: Decodable {
    var directory: String
}

// MARK: - Settings vocabulary

enum AppearanceMode: String, Codable, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var label: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

enum OpenAtLaunch: String, Codable, CaseIterable, Identifiable {
    case newSession, lastSession, chosenSession
    var id: String { rawValue }
    var label: String {
        switch self {
        case .newSession: return "New Session"
        case .lastSession: return "Last Session"
        case .chosenSession: return "Chosen Session…"
        }
    }
}

enum NewSessionStart: String, Codable, CaseIterable, Identifiable {
    case defaultDirectory, recentProject
    var id: String { rawValue }
    var label: String {
        switch self {
        case .defaultDirectory: return "Default Directory"
        case .recentProject: return "Recent Project"
        }
    }
}

enum InAppNotices: String, Codable, CaseIterable, Identifiable {
    case off, needsInput, allActivity
    var id: String { rawValue }
    var label: String {
        switch self {
        case .off: return "Off"
        case .needsInput: return "Needs Input"
        case .allActivity: return "All Activity"
        }
    }
}

enum VoiceEngine: String, Codable, CaseIterable, Identifiable {
    case automatic, gptLive, realtime, geminiLive, grokLive
    var id: String { rawValue }
    var label: String {
        switch self {
        case .automatic: return "Choose Automatically"
        case .gptLive: return "GPT-Live"
        case .realtime: return "Realtime"
        case .geminiLive: return "Gemini Live"
        case .grokLive: return "Grok Live"
        }
    }
    var provider: String {
        switch self {
        case .automatic: return "Automatic"
        case .gptLive: return "OpenAI · WebRTC"
        case .realtime: return "OpenAI Realtime"
        case .geminiLive: return "Google · Gemini Live"
        case .grokLive: return "xAI"
        }
    }
}

enum VoiceProviderChoice: String, Codable, CaseIterable, Identifiable {
    case automatic, otherProviders, openAIAccount
    var id: String { rawValue }
    var label: String {
        switch self {
        case .automatic: return "Choose Automatically"
        case .otherProviders: return "Other Providers"
        case .openAIAccount: return "Your OpenAI Account"
        }
    }
    var detail: String {
        switch self {
        case .automatic: return "Use whichever voice provider the server is ready to run."
        case .otherProviders: return "Run calls through the server's own provider keys."
        case .openAIAccount: return "Use the OpenAI key stored on this iPhone for calls."
        }
    }
}

enum CallVoice: String, Codable, CaseIterable, Identifiable {
    case alloy, ash, ballad, coral, echo, sage, shimmer, verse
    var id: String { rawValue }
    var label: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
}

// MARK: - Experiments

struct Experiment: Identifiable, Hashable {
    let id: String
    let title: String
    let detail: String
    let group: String
    let defaultOn: Bool

    static let all: [Experiment] = [
        // Composer
        Experiment(id: "composer.draftHistory", title: "Draft History", detail: "Keep recently sent text so a draft can be recalled with an undo.", group: "Composer", defaultOn: false),
        Experiment(id: "composer.voiceLevelMeter", title: "Dictation Level Meter", detail: "Show a live level meter while dictating.", group: "Composer", defaultOn: false),
        Experiment(id: "composer.attachmentShelf", title: "Attachment Shelf", detail: "Preview attachments in a horizontal shelf above the composer.", group: "Composer", defaultOn: true),
        // Calls
        Experiment(id: "calls.autoReconnect", title: "Auto-Reconnect Calls", detail: "Rejoin a dropped voice call when the network returns.", group: "Calls", defaultOn: true),
        Experiment(id: "calls.captions", title: "Live Captions", detail: "Show a live transcript while a call is running.", group: "Calls", defaultOn: false),
        Experiment(id: "calls.ambientSounds", title: "Ambient Call Sounds", detail: "Play the soft join and leave tones.", group: "Calls", defaultOn: true),
        // Drawer
        Experiment(id: "sidebar-needs-attention-only", title: "Needs Attention Only", detail: "Restrict the top Status bucket to questions and approvals.", group: "Drawer", defaultOn: false),
        Experiment(id: "quickSessionOpening", title: "Quick Session Opening", detail: "Skip the drawer animation when opening a session from a link.", group: "Drawer", defaultOn: false),
        Experiment(id: "drawer.archivedSection", title: "Archived Section", detail: "Show archived sessions in their own collapsed section.", group: "Drawer", defaultOn: false),
        // Transcript
        Experiment(id: "transcript.compactTools", title: "Compact Tool Rows", detail: "Draw tool calls as a single line that expands on tap.", group: "Transcript", defaultOn: false),
        Experiment(id: "transcript.dimReasoning", title: "Dim Reasoning", detail: "Render reasoning blocks in a quieter secondary color.", group: "Transcript", defaultOn: true),
        Experiment(id: "transcript.showTokenCounts", title: "Token Counts", detail: "Show message token totals under assistant replies.", group: "Transcript", defaultOn: false),
    ]
}

// MARK: - Pairing link

struct PairingLink: Equatable {
    var origins: [String]
    var code: String
    var name: String?

    /// Accepts the raw `opencode pair` JSON, `opencode-ios://pair?...` deep
    /// links, `https://opencode.ai/pair#<base64url>` pages, and plain
    /// `https://host/auth/connect/<code>` links.
    static func parse(_ raw: String) -> PairingLink? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if text.hasPrefix("{") { return parseJSON(text) }
        guard let components = URLComponents(string: text), let scheme = components.scheme?.lowercased() else { return nil }

        if scheme == "opencode-ios" || scheme == "opencode" {
            let items = components.queryItems ?? []
            guard let code = items.first(where: { $0.name == "code" })?.value, !code.isEmpty else { return nil }
            let origins = items.filter { $0.name == "url" || $0.name == "urls" }.compactMap(\.value).compactMap(ServerConfig.normalize)
            let name = items.first(where: { $0.name == "name" })?.value
            return PairingLink(origins: origins, code: code, name: name?.isEmpty == true ? nil : name)
        }

        if let host = components.host?.lowercased(), host == "opencode.ai", components.path.hasPrefix("/pair"),
           let fragment = components.percentEncodedFragment, let data = base64URLData(fragment),
           let decoded = String(data: data, encoding: .utf8) {
            return parseJSON(decoded)
        }

        if components.path.contains("/auth/connect/"), let last = components.path.split(separator: "/").last, !last.isEmpty {
            var origin = "\(scheme)://\(components.host ?? "")"
            if let port = components.port { origin += ":\(port)" }
            let origins = [ServerConfig.normalize(origin)].compactMap { $0 }
            return PairingLink(origins: origins, code: String(last), name: nil)
        }
        return nil
    }

    private static func parseJSON(_ text: String) -> PairingLink? {
        guard let data = text.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let code = object["code"] as? String, !code.isEmpty else { return nil }
        let urls = (object["urls"] as? [String]) ?? (object["url"] as? String).map { [$0] } ?? []
        let origins = urls.compactMap(ServerConfig.normalize)
        let name = (object["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        return PairingLink(origins: origins, code: code, name: name?.isEmpty == true ? nil : name)
    }

    private static func base64URLData(_ text: String) -> Data? {
        var value = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while value.count % 4 != 0 { value += "=" }
        return Data(base64Encoded: value)
    }
}
