import Foundation
import SwiftUI
import Observation

// MARK: - Persistence helpers

enum Store {
    static func save<T: Encodable>(_ value: T?, key: String) {
        let defaults = UserDefaults.standard
        if let value, let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
    }

    static func load<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}

struct ServerCache: Codable {
    var sessions: [Session] = []
    var transcripts: [String: [TranscriptItem]] = [:]
}

struct PendingAttachment: Identifiable, Equatable {
    var id = UUID()
    var name: String
    var data: Data
}

struct LogEntry: Identifiable, Equatable {
    var id = UUID()
    var date = Date()
    var message: String
}

enum ConnectionState: Equatable {
    case idle
    case connecting
    case connected
    case reconnecting
    case offline
    case rejected

    var isConnected: Bool { self == .connected }

    var label: String {
        switch self {
        case .idle: return "Not connected"
        case .connecting: return "Connecting…"
        case .connected: return "Connected"
        case .reconnecting: return "Reconnecting…"
        case .offline: return "Offline"
        case .rejected: return "Sign-in failed"
        }
    }
}

// MARK: - App model

@MainActor
@Observable
final class AppModel {
    // MARK: Persisted state

    var servers: [ServerConfig] { didSet { Store.save(servers, key: "servers") } }
    var activeServerID: UUID? { didSet { Store.save(activeServerID, key: "activeServerID") } }
    var caches: [String: ServerCache] { didSet { Store.save(caches, key: "caches") } }
    var pinned: [String: [String]] { didSet { Store.save(pinned, key: "pinned") } }
    var muted: [String: [String]] { didSet { Store.save(muted, key: "muted") } }
    var hiddenIDs: [String: [String]] { didSet { Store.save(hiddenIDs, key: "hiddenIDs") } }
    var lastViewed: [String: String] { didSet { Store.save(lastViewed, key: "lastViewed") } }
    var chosenSessions: [String: String] { didSet { Store.save(chosenSessions, key: "chosenSessions") } }
    /// Per server, per session: the `updatedAt` the person last saw.
    var seen: [String: [String: Double]] { didSet { Store.save(seen, key: "seen") } }
    var experiments: [String: Bool] { didSet { Store.save(experiments, key: "experiments") } }

    // MARK: Preferences

    var appearanceMode: AppearanceMode { didSet { UserDefaults.standard.set(appearanceMode.rawValue, forKey: "pref.appearanceMode") } }
    var themeID: String { didSet { UserDefaults.standard.set(themeID, forKey: "pref.themeID") } }
    var openAtLaunch: OpenAtLaunch { didSet { UserDefaults.standard.set(openAtLaunch.rawValue, forKey: "pref.openAtLaunch") } }
    var newSessionStart: NewSessionStart { didSet { UserDefaults.standard.set(newSessionStart.rawValue, forKey: "pref.newSessionStart") } }
    var returnKeySends: Bool { didSet { UserDefaults.standard.set(returnKeySends, forKey: "pref.returnKeySends") } }
    var agentSelection: Bool { didSet { UserDefaults.standard.set(agentSelection, forKey: "pref.agentSelection") } }
    var sendVoiceAsAudio: Bool { didSet { UserDefaults.standard.set(sendVoiceAsAudio, forKey: "pref.sendVoiceAsAudio") } }
    var defaultAgent: String { didSet { UserDefaults.standard.set(defaultAgent, forKey: "pref.defaultAgent") } }
    var inAppNotices: InAppNotices { didSet { UserDefaults.standard.set(inAppNotices.rawValue, forKey: "pref.inAppNotices") } }
    var hapticsEnabled: Bool { didSet { UserDefaults.standard.set(hapticsEnabled, forKey: "pref.hapticsEnabled") } }
    var voiceEnabled: Bool { didSet { UserDefaults.standard.set(voiceEnabled, forKey: "pref.voiceEnabled") } }
    var voiceEngine: VoiceEngine { didSet { UserDefaults.standard.set(voiceEngine.rawValue, forKey: "pref.voiceEngine") } }
    var voiceProvider: VoiceProviderChoice { didSet { UserDefaults.standard.set(voiceProvider.rawValue, forKey: "pref.voiceProvider") } }
    var callVoice: CallVoice { didSet { UserDefaults.standard.set(callVoice.rawValue, forKey: "pref.callVoice") } }
    var raiseToTalk: Bool { didSet { UserDefaults.standard.set(raiseToTalk, forKey: "pref.raiseToTalk") } }
    var callSounds: Bool { didSet { UserDefaults.standard.set(callSounds, forKey: "pref.callSounds") } }
    var openAIKey: String { didSet { UserDefaults.standard.set(openAIKey, forKey: "pref.openAIKey") } }
    var xAIKey: String { didSet { UserDefaults.standard.set(xAIKey, forKey: "pref.xAIKey") } }
    var developerMode: Bool { didSet { UserDefaults.standard.set(developerMode, forKey: "pref.developerMode") } }
    var recordDiagnostics: Bool { didSet { UserDefaults.standard.set(recordDiagnostics, forKey: "pref.recordDiagnostics") } }
    var includeTranscripts: Bool { didSet { UserDefaults.standard.set(includeTranscripts, forKey: "pref.includeTranscripts") } }
    var motionWatch: Bool { didSet { UserDefaults.standard.set(motionWatch, forKey: "pref.motionWatch") } }
    var demoCallAudio: Bool { didSet { UserDefaults.standard.set(demoCallAudio, forKey: "pref.demoCallAudio") } }

    // MARK: Runtime state

    var conn: ConnectionState = .idle
    var lastErrorMessage: String?
    var info: ServerInfo?
    var roundTripMs: Int?
    var sessions: [Session] = []
    var currentSessionID: String?
    var transcript: [TranscriptItem] = []
    var transcriptLoading = false
    var draftText = ""
    var draftAttachments: [PendingAttachment] = []
    var models: [ModelInfo] = []
    var agents: [AgentInfo] = []
    var selectedModel: ModelRef?
    var selectedAgent: String?
    var defaultDirectory: String?
    var busySessions: Set<String> = []
    var attentionSessions: Set<String> = []
    var isSending = false
    var isStreaming = false
    var isDrawerOpen = false
    var isSettingsOpen = false
    var isWhatsNewOpen = false
    var toastMessage: String?
    var logs: [LogEntry] = []
    var serverDetails: [ServerDetailEntry] = []
    var serverDetailsLoading = false
    var plugins: [String] = []
    var pluginChecked = false
    var pendingPairingLink: PairingLink?

    @ObservationIgnored let client = APIClient()
    @ObservationIgnored private var drafts: [String: String] = [:]
    @ObservationIgnored private var streamTask: Task<Void, Never>?
    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    @ObservationIgnored private var toastTask: Task<Void, Never>?
    @ObservationIgnored private var reconnectAttempts = 0
    @ObservationIgnored private var reconnectTask: Task<Void, Never>?

    init() {
        let defaults = UserDefaults.standard
        servers = Store.load([ServerConfig].self, key: "servers") ?? []
        activeServerID = Store.load(UUID.self, key: "activeServerID")
        caches = Store.load([String: ServerCache].self, key: "caches") ?? [:]
        pinned = Store.load([String: [String]].self, key: "pinned") ?? [:]
        muted = Store.load([String: [String]].self, key: "muted") ?? [:]
        hiddenIDs = Store.load([String: [String]].self, key: "hiddenIDs") ?? [:]
        lastViewed = Store.load([String: String].self, key: "lastViewed") ?? [:]
        chosenSessions = Store.load([String: String].self, key: "chosenSessions") ?? [:]
        seen = Store.load([String: [String: Double]].self, key: "seen") ?? [:]
        experiments = Store.load([String: Bool].self, key: "experiments") ?? [:]

        appearanceMode = AppearanceMode(rawValue: defaults.string(forKey: "pref.appearanceMode") ?? "") ?? .system
        themeID = defaults.string(forKey: "pref.themeID") ?? "opencode"
        openAtLaunch = OpenAtLaunch(rawValue: defaults.string(forKey: "pref.openAtLaunch") ?? "") ?? .lastSession
        newSessionStart = NewSessionStart(rawValue: defaults.string(forKey: "pref.newSessionStart") ?? "") ?? .defaultDirectory
        returnKeySends = defaults.bool(forKey: "pref.returnKeySends")
        agentSelection = defaults.bool(forKey: "pref.agentSelection")
        sendVoiceAsAudio = defaults.bool(forKey: "pref.sendVoiceAsAudio")
        defaultAgent = defaults.string(forKey: "pref.defaultAgent") ?? ""
        inAppNotices = InAppNotices(rawValue: defaults.string(forKey: "pref.inAppNotices") ?? "") ?? .needsInput
        hapticsEnabled = defaults.object(forKey: "pref.hapticsEnabled") as? Bool ?? true
        voiceEnabled = defaults.bool(forKey: "pref.voiceEnabled")
        voiceEngine = VoiceEngine(rawValue: defaults.string(forKey: "pref.voiceEngine") ?? "") ?? .automatic
        voiceProvider = VoiceProviderChoice(rawValue: defaults.string(forKey: "pref.voiceProvider") ?? "") ?? .automatic
        callVoice = CallVoice(rawValue: defaults.string(forKey: "pref.callVoice") ?? "") ?? .coral
        raiseToTalk = defaults.bool(forKey: "pref.raiseToTalk")
        callSounds = defaults.object(forKey: "pref.callSounds") as? Bool ?? true
        openAIKey = defaults.string(forKey: "pref.openAIKey") ?? ""
        xAIKey = defaults.string(forKey: "pref.xAIKey") ?? ""
        developerMode = defaults.bool(forKey: "pref.developerMode")
        recordDiagnostics = defaults.bool(forKey: "pref.recordDiagnostics")
        includeTranscripts = defaults.bool(forKey: "pref.includeTranscripts")
        motionWatch = defaults.bool(forKey: "pref.motionWatch")
        demoCallAudio = defaults.bool(forKey: "pref.demoCallAudio")
    }

    // MARK: Derived

    var activeServer: ServerConfig? { servers.first { $0.id == activeServerID } }
    var activeKey: String { activeServerID?.uuidString ?? "" }
    var activeTheme: Theme { Theme.theme(id: themeID) }
    var colorSchemeOverride: ColorScheme? {
        switch appearanceMode {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var currentSession: Session? { sessions.first { $0.id == currentSessionID } }
    var currentModel: ModelInfo? {
        if let selected = selectedModel, let match = models.first(where: { $0.providerID == selected.providerID && $0.modelID == selected.id }) {
            return match
        }
        return models.first
    }
    var activeAgentName: String {
        if agentSelection, let selectedAgent, !selectedAgent.isEmpty { return selectedAgent }
        if !defaultAgent.isEmpty { return defaultAgent }
        return selectedAgent ?? agents.first?.name ?? "build"
    }

    func isExperimentOn(_ id: String) -> Bool {
        if let value = experiments[id] { return value }
        return Experiment.all.first { $0.id == id }?.defaultOn ?? false
    }

    func experimentBinding(_ id: String) -> Binding<Bool> {
        Binding(get: { self.isExperimentOn(id) }, set: { self.experiments[id] = $0 })
    }

    // MARK: Logging & toast

    func log(_ message: String) {
        logs.insert(LogEntry(message: message), at: 0)
        if logs.count > 200 { logs.removeLast(logs.count - 200) }
    }

    func toast(_ message: String) {
        toastMessage = message
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            guard !Task.isCancelled else { return }
            self?.toastMessage = nil
        }
    }

    // MARK: Server management

    @discardableResult
    func addServer(urlString: String, name: String, password: String, headers: [String: String]) -> ServerConfig? {
        guard let normalized = ServerConfig.normalize(urlString) else {
            lastErrorMessage = "That address isn’t valid. Use something like 192.168.1.20:4096 or https://my-mac.example.com."
            return nil
        }
        var server = ServerConfig(name: name.trimmingCharacters(in: .whitespacesAndNewlines), urlString: normalized, password: password)
        server.customHeaders = headers
        servers.append(server)
        if activeServerID == nil { activeServerID = server.id }
        return server
    }

    func updateServer(_ server: ServerConfig) {
        guard let index = servers.firstIndex(where: { $0.id == server.id }) else { return }
        servers[index] = server
    }

    func removeServer(_ server: ServerConfig) {
        servers.removeAll { $0.id == server.id }
        caches.removeValue(forKey: server.id.uuidString)
        if activeServerID == server.id {
            disconnect()
            activeServerID = servers.first?.id
        }
    }

    func disconnect() {
        streamTask?.cancel()
        streamTask = nil
        reconnectTask?.cancel()
        reconnectTask = nil
        refreshTask?.cancel()
        refreshTask = nil
        conn = .idle
        info = nil
        roundTripMs = nil
        sessions = []
        transcript = []
        currentSessionID = nil
        isStreaming = false
        busySessions = []
        attentionSessions = []
    }

    // MARK: Connection

    func boot() async {
        guard conn == .idle, let server = activeServer else { return }
        await connect(to: server)
    }

    func connect(to server: ServerConfig) async {
        streamTask?.cancel()
        streamTask = nil
        reconnectTask?.cancel()
        reconnectTask = nil
        reconnectAttempts = 0

        if activeServerID != server.id || sessions.isEmpty {
            draftText = ""
            draftAttachments = []
            currentSessionID = nil
            transcript = []
        }
        activeServerID = server.id
        conn = .connecting
        lastErrorMessage = nil
        info = nil
        roundTripMs = nil
        serverDetails = []
        plugins = []
        pluginChecked = false

        loadCache(for: server)

        do {
            let (fetched, milliseconds) = try await client.requestWithLatency(ServerInfo.self, server: server, path: "/api/info", timeout: 10)
            guard activeServerID == server.id else { return }
            info = fetched
            roundTripMs = milliseconds
            conn = .connected
            log("connected to \(server.friendlyName) (OpenCode \(fetched.version)) in \(milliseconds) ms")
            applyLaunchSelection(for: server)
            await refreshAll(server: server)
            guard activeServerID == server.id, conn == .connected else { return }
            startEventStream(server: server)
        } catch {
            guard activeServerID == server.id else { return }
            let api = error as? APIError
            conn = api?.isCredentialRejection == true ? .rejected : .offline
            lastErrorMessage = api?.message ?? error.localizedDescription
            log("connect failed: \(lastErrorMessage ?? "unknown error")")
        }
    }

    func retryConnection() {
        guard let server = activeServer else { return }
        Task { await connect(to: server) }
    }

    private func loadCache(for server: ServerConfig) {
        let cached = caches[server.id.uuidString] ?? ServerCache()
        sessions = cached.sessions
        if let id = currentSessionID, let items = cached.transcripts[id] {
            transcript = items
        }
    }

    private func storeCache() {
        guard let server = activeServer else { return }
        var cache = caches[server.id.uuidString] ?? ServerCache()
        cache.sessions = Array(sessions.prefix(200))
        if let id = currentSessionID { cache.transcripts[id] = transcript }
        // Keep only the most recent transcripts so the cache stays small.
        if cache.transcripts.count > 4 {
            let keep = Set([currentSessionID].compactMap { $0 } + sessions.prefix(4).map(\.id))
            cache.transcripts = cache.transcripts.filter { keep.contains($0.key) }
        }
        caches[server.id.uuidString] = cache
    }

    /// Picks the session shown when Home comes up, following Open at Launch.
    private func applyLaunchSelection(for server: ServerConfig) {
        let key = server.id.uuidString
        let cached = caches[key]?.transcripts ?? [:]
        let live = sessions.filter { !$0.archived && ($0.parentID ?? "").isEmpty }

        func valid(_ id: String?) -> String? {
            guard let id, !id.isEmpty else { return nil }
            if sessions.contains(where: { $0.id == id }) { return id }
            if cached[id] != nil { return id }
            return nil
        }

        let preferred: String?
        switch openAtLaunch {
        case .newSession: preferred = nil
        case .lastSession: preferred = valid(lastViewed[key])
        case .chosenSession: preferred = valid(chosenSessions[key]) ?? valid(lastViewed[key])
        }

        // A session already open in this launch wins over the preference.
        if let existing = currentSessionID, sessions.contains(where: { $0.id == existing }) {
            return
        }
        currentSessionID = preferred ?? (openAtLaunch == .newSession ? nil : valid(live.first?.id))
        if let id = currentSessionID {
            lastViewed[key] = id
            transcript = caches[key]?.transcripts[id] ?? []
        } else {
            transcript = []
        }
    }

    // MARK: Refresh

    func refreshAll(server: ServerConfig? = nil) async {
        guard let server = server ?? activeServer, activeServerID == server.id else { return }
        let wasConnected = conn == .connected
        if !wasConnected && conn != .reconnecting { conn = .connecting }

        if let fetchedSessions = try? await client.sessions(server: server) {
            guard activeServerID == server.id else { return }
            let previous = Dictionary(uniqueKeysWithValues: sessions.map { ($0.id, $0) })
            sessions = fetchedSessions
            for session in fetchedSessions {
                if let old = previous[session.id], old.updatedAt != session.updatedAt, session.id != currentSessionID {
                    if inAppNotices != .off { attentionSessions.insert(session.id) }
                }
            }
            storeCache()
        } else if !wasConnected {
            conn = .offline
            lastErrorMessage = lastErrorMessage ?? "Couldn’t load sessions from the server."
        }
        if let fetchedModels = try? await client.models(server: server), activeServerID == server.id {
            models = fetchedModels
            reconcileModelSelection()
        }
        if let fetchedAgents = try? await client.agents(server: server), activeServerID == server.id {
            agents = fetchedAgents
        }
        if let directory = try? await client.defaultDirectory(server: server), activeServerID == server.id {
            defaultDirectory = directory
        }
        if activeServerID == server.id, let id = currentSessionID {
            await loadTranscript(sessionID: id)
        }
    }

    private func reconcileModelSelection() {
        if let selected = selectedModel, models.contains(where: { $0.providerID == selected.providerID && $0.modelID == selected.id }) {
            return
        }
        selectedModel = models.first?.ref
    }

    func refreshSessions() async {
        guard let server = activeServer else { return }
        if let fetched = try? await client.sessions(server: server), activeServerID == server.id {
            sessions = fetched
            storeCache()
        }
    }

    // MARK: Sessions

    func selectSession(_ id: String?) {
        guard let server = activeServer else { return }
        let key = server.id.uuidString
        let previousKey = currentSessionID ?? "draft:\(key)"
        drafts[previousKey] = draftText

        currentSessionID = id
        isDrawerOpen = false
        if let id {
            lastViewed[key] = id
            markRead(id)
            transcript = caches[key]?.transcripts[id] ?? []
            draftText = drafts[id] ?? ""
            draftAttachments = []
            Task { await loadTranscript(sessionID: id) }
        } else {
            transcript = []
            draftText = drafts["draft:\(key)"] ?? ""
            draftAttachments = []
            isStreaming = false
        }
    }

    func newSession() {
        selectSession(nil)
    }

    func loadTranscript(sessionID: String) async {
        guard let server = activeServer else { return }
        transcriptLoading = transcript.isEmpty
        do {
            let items = try await client.messages(server: server, sessionID: sessionID)
            guard currentSessionID == sessionID, activeServerID == server.id else { return }
            transcript = items
            transcriptLoading = false
            storeCache()
        } catch {
            guard currentSessionID == sessionID, activeServerID == server.id else { return }
            transcriptLoading = false
            log("transcript load failed: \((error as? APIError)?.message ?? error.localizedDescription)")
        }
    }

    func markRead(_ id: String) {
        guard let session = sessions.first(where: { $0.id == id }) else { return }
        var map = seen[activeKey] ?? [:]
        map[id] = session.updatedAt.timeIntervalSince1970
        seen[activeKey] = map
        attentionSessions.remove(id)
    }

    func renameSession(id: String, title: String) async {
        guard let server = activeServer else { return }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if let index = sessions.firstIndex(where: { $0.id == id }) {
            sessions[index].title = trimmed
            storeCache()
        }
        do {
            try await client.renameSession(server: server, id: id, title: trimmed)
        } catch {
            toast("Couldn’t rename the session.")
            await refreshSessions()
        }
    }

    func deleteSession(id: String) async {
        guard let server = activeServer else { return }
        let snapshot = sessions
        sessions.removeAll { $0.id == id }
        if currentSessionID == id { selectSession(nil) }
        do {
            try await client.deleteSession(server: server, id: id)
            storeCache()
        } catch {
            sessions = snapshot
            toast("Couldn’t delete the session.")
        }
    }

    func togglePin(_ id: String) {
        var list = pinned[activeKey] ?? []
        if let index = list.firstIndex(of: id) {
            list.remove(at: index)
        } else {
            list.append(id)
        }
        pinned[activeKey] = list
        Haptics.tap()
    }

    func toggleMute(_ id: String) {
        var list = muted[activeKey] ?? []
        if let index = list.firstIndex(of: id) {
            list.remove(at: index)
        } else {
            list.append(id)
            attentionSessions.remove(id)
        }
        muted[activeKey] = list
        Haptics.tap()
    }

    func toggleHidden(_ id: String) {
        var list = hiddenIDs[activeKey] ?? []
        if let index = list.firstIndex(of: id) {
            list.remove(at: index)
        } else {
            list.append(id)
        }
        hiddenIDs[activeKey] = list
        Haptics.tap()
    }

    /// Sessions shown in the drawer's Recents, minus hidden ones.
    var visibleSessions: [Session] {
        let hidden = Set(hiddenIDs[activeKey] ?? [])
        return sessions.filter { !hidden.contains($0.id) && ($0.parentID ?? "").isEmpty && !$0.archived }
    }

    var pinnedSessions: [Session] {
        let ids = pinned[activeKey] ?? []
        return ids.compactMap { id in visibleSessions.first { $0.id == id } }
    }

    var recentSessions: [Session] {
        let pinnedSet = Set(pinned[activeKey] ?? [])
        return visibleSessions
            .filter { !pinnedSet.contains($0.id) }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    var archivedSessions: [Session] {
        sessions.filter { $0.archived }.sorted { $0.updatedAt > $1.updatedAt }
    }

    func isUnread(_ session: Session) -> Bool {
        if session.id == currentSessionID { return false }
        if (muted[activeKey] ?? []).contains(session.id) { return false }
        guard let lastSeen = seen[activeKey]?[session.id] else { return false }
        return session.updatedAt.timeIntervalSince1970 > lastSeen + 1
    }

    func needsInput(_ session: Session) -> Bool {
        attentionSessions.contains(session.id) && !(muted[activeKey] ?? []).contains(session.id)
    }

    func isBusy(_ session: Session) -> Bool {
        busySessions.contains(session.id) || session.busy
    }

    var attentionSessionsList: [Session] {
        sessions.filter { !$0.archived && (needsInput($0) || isUnread($0) || isBusy($0)) }
    }

    // MARK: Models & agents

    func chooseModel(_ model: ModelInfo) async {
        selectedModel = model.ref
        Haptics.select()
        guard let server = activeServer, let id = currentSessionID else { return }
        do {
            try await client.setSessionModel(server: server, id: id, ref: model.ref)
        } catch {
            log("model switch failed: \((error as? APIError)?.message ?? error.localizedDescription)")
        }
    }

    func chooseAgent(_ name: String) async {
        selectedAgent = name
        Haptics.select()
        guard let server = activeServer, let id = currentSessionID else { return }
        do {
            try await client.setSessionAgent(server: server, id: id, agent: name)
        } catch {
            log("agent switch failed: \((error as? APIError)?.message ?? error.localizedDescription)")
        }
    }

    // MARK: Sending

    func send() async {
        let trimmed = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        let attachments = draftAttachments
        guard !trimmed.isEmpty || !attachments.isEmpty, !isSending else { return }
        guard let server = activeServer else { return }
        guard conn == .connected else {
            toast("Not connected to \(server.friendlyName).")
            return
        }

        let archivedDraft = draftText
        let promptText = trimmed.isEmpty ? "Please look at the attached image." : trimmed
        isSending = true
        if hapticsEnabled { Haptics.tap() }

        do {
            var sessionID = currentSessionID
            if sessionID == nil {
                let directory = defaultDirectory ?? currentSession?.directory ?? "."
                let newID = "ses_" + UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
                let created = try await client.createSession(server: server, directory: directory, id: newID)
                sessionID = created.id
                sessions.insert(Session(id: created.id, title: "", updatedAt: Date(), directory: created.directory), at: 0)
                currentSessionID = created.id
                lastViewed[activeKey] = created.id
                transcript = []
            }
            guard let sid = sessionID else { isSending = false; return }

            let messageID = "msg_" + UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
            let optimisticText = attachments.isEmpty ? promptText : promptText + "\n\n" + attachments.map(\.name).joined(separator: ", ")
            transcript.append(TranscriptItem(id: messageID, kind: .userText, text: optimisticText))
            draftText = ""
            draftAttachments = []
            isStreaming = true

            try await client.sendPrompt(server: server, sessionID: sid, text: promptText, messageID: messageID, attachments: attachments)
            isSending = false
            log("prompt sent to session \(sid)")
            scheduleTranscriptRefresh(after: 0.4)
        } catch {
            isSending = false
            isStreaming = false
            if transcript.last?.kind == .userText, draftText.isEmpty {
                transcript.removeLast()
                draftText = archivedDraft
            }
            let message = (error as? APIError)?.message ?? error.localizedDescription
            lastErrorMessage = message
            toast(message)
            log("send failed: \(message)")
        }
    }

    func stop() async {
        guard let server = activeServer, let id = currentSessionID else { return }
        do {
            try await client.interrupt(server: server, sessionID: id)
            log("interrupt requested for \(id)")
            isStreaming = false
            scheduleTranscriptRefresh(after: 0.5)
        } catch {
            toast("Couldn’t stop the run.")
        }
    }

    // MARK: Event stream

    private func startEventStream(server: ServerConfig) {
        streamTask?.cancel()
        let generation = UUID()
        streamGeneration = generation
        streamTask = Task { [weak self] in
            let stream = APIClient().events(server: server)
            do {
                for try await event in stream {
                    guard let self, !Task.isCancelled, self.streamGeneration == generation else { return }
                    self.handle(event: event, server: server)
                }
                guard let self, !Task.isCancelled, self.streamGeneration == generation else { return }
                self.streamEnded(server: server)
            } catch {
                guard let self, !Task.isCancelled, self.streamGeneration == generation else { return }
                self.log("event stream ended: \((error as? APIError)?.message ?? error.localizedDescription)")
                self.streamEnded(server: server)
            }
        }
    }

    @ObservationIgnored private var streamGeneration = UUID()

    private func streamEnded(server: ServerConfig) {
        guard activeServerID == server.id, conn == .connected || conn == .reconnecting else { return }
        conn = .reconnecting
        scheduleReconnect(server: server)
    }

    private func scheduleReconnect(server: ServerConfig) {
        reconnectTask?.cancel()
        reconnectAttempts += 1
        let delay = min(8.0, 0.6 * pow(1.7, Double(reconnectAttempts)))
        reconnectTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard let self, !Task.isCancelled, self.activeServerID == server.id else { return }
            do {
                let (fetched, milliseconds) = try await self.client.requestWithLatency(ServerInfo.self, server: server, path: "/api/info", timeout: 8)
                guard self.activeServerID == server.id else { return }
                self.info = fetched
                self.roundTripMs = milliseconds
                self.conn = .connected
                self.reconnectAttempts = 0
                self.log("reconnected to \(server.friendlyName)")
                await self.refreshAll(server: server)
                self.startEventStream(server: server)
            } catch {
                guard self.activeServerID == server.id else { return }
                if self.reconnectAttempts >= 3 {
                    self.conn = .offline
                    self.lastErrorMessage = "Couldn’t reconnect to \(server.friendlyName)."
                } else {
                    self.scheduleReconnect(server: server)
                }
            }
        }
    }

    private func handle(event: ServerEvent, server: ServerConfig) {
        let type = event.type
        let sessionID = event.sessionID

        switch type {
        case "server.connected":
            if conn != .connected { conn = .connected }
        case "session.execution.started":
            if let id = sessionID {
                busySessions.insert(id)
                if id == currentSessionID { isStreaming = true }
            }
        case "session.execution.succeeded", "session.execution.failed", "session.execution.interrupted":
            if let id = sessionID {
                busySessions.remove(id)
                if id == currentSessionID {
                    isStreaming = false
                    scheduleTranscriptRefresh(after: 0.15)
                }
                if type == "session.execution.succeeded", id != currentSessionID, inAppNotices == .allActivity {
                    attentionSessions.insert(id)
                }
            }
            refreshSessionsSoon()
        case "session.created", "session.deleted", "session.renamed", "session.moved", "session.archived", "session.unarchived":
            if type == "session.deleted", let id = sessionID {
                sessions.removeAll { $0.id == id }
                if currentSessionID == id { selectSession(nil) }
            } else {
                refreshSessionsSoon()
            }
        case "permission.asked", "form.created":
            if let id = sessionID {
                attentionSessions.insert(id)
                if id != currentSessionID, inAppNotices != .off { toast("A session needs your input.") }
            }
        case "permission.replied", "form.replied", "form.cancelled":
            if let id = sessionID { attentionSessions.remove(id) }
        case "session.text.delta", "session.text.started", "session.text.ended",
             "session.reasoning.delta", "session.reasoning.started", "session.reasoning.ended",
             "session.tool.input.delta", "session.tool.called", "session.tool.progress",
             "session.tool.success", "session.tool.failed", "session.step.started",
             "session.step.streamed", "session.step.ended", "session.step.failed",
             "session.message.content.updated":
            if let id = sessionID {
                busySessions.insert(id)
                if id == currentSessionID {
                    isStreaming = true
                    scheduleTranscriptRefresh(after: 0.7)
                }
            }
        default:
            break
        }
    }

    private func refreshSessionsSoon() {
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard let self, !Task.isCancelled else { return }
            await self.refreshSessions()
        }
    }

    private func scheduleTranscriptRefresh(after delay: TimeInterval) {
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard let self, !Task.isCancelled else { return }
            if let id = self.currentSessionID {
                await self.loadTranscript(sessionID: id)
            }
        }
    }

    // MARK: Server details

    func loadServerDetails() async {
        guard let server = activeServer else { return }
        serverDetailsLoading = true
        var entries: [ServerDetailEntry] = []
        if let mcp = try? await client.detailEntries(server: server, path: "/api/mcp", kind: .mcp) { entries += mcp }
        if let accounts = try? await client.detailEntries(server: server, path: "/api/integration", kind: .account) { entries += accounts }
        if let skills = try? await client.detailEntries(server: server, path: "/api/skill", kind: .skill) { entries += skills }
        guard activeServerID == server.id else { return }
        serverDetails = entries
        serverDetailsLoading = false
    }

    func checkNotifyPlugin() async {
        guard let server = activeServer else { return }
        pluginChecked = false
        do {
            plugins = try await client.plugins(server: server)
        } catch {
            plugins = []
        }
        pluginChecked = true
    }

    var notifyPluginReady: Bool {
        plugins.contains { $0.lowercased().contains("notify") || $0.lowercased().contains("notification") }
    }

    // MARK: Pairing

    /// Handles a pairing deep link opened from outside the app.
    func handleIncomingURL(_ url: URL) {
        guard let link = PairingLink.parse(url.absoluteString) else { return }
        pendingPairingLink = link
    }

    /// Redeems a scanned or pasted pairing link, saves the server, and connects.
    func pair(link: PairingLink) async throws {
        let result = try await client.redeem(link: link)
        var alternate: [String] = []
        let placeholder = ServerConfig(urlString: result.origin, password: result.token)
        if let fetched = try? await client.info(server: placeholder) {
            alternate = (fetched.urls ?? []).compactMap(ServerConfig.normalize)
        }
        var server = ServerConfig(
            name: link.name ?? result.deviceName ?? "",
            urlString: result.origin,
            alternateURLs: alternate,
            password: result.token
        )
        server.reportedHostname = nil
        // Re-pairing the same origin updates the existing entry instead of duplicating it.
        if let index = servers.firstIndex(where: { $0.origin == server.origin || $0.candidateOrigins.contains(server.origin) }) {
            let existingID = servers[index].id
            let existingName = servers[index].name
            server.id = existingID
            if !existingName.isEmpty && (link.name ?? result.deviceName ?? "").isEmpty {
                server.name = existingName
            }
            servers[index] = server
        } else {
            servers.append(server)
        }
        Haptics.success()
        log("paired with \(server.friendlyName)")
        await connect(to: server)
    }

    /// Adds a server from a manual address and verifies it before saving.
    func addAndConnect(urlString: String, name: String, password: String, headers: [String: String]) async throws {
        guard let normalized = ServerConfig.normalize(urlString) else {
            throw APIError(message: "That address isn’t valid. Use something like 192.168.1.20:4096 or https://my-mac.example.com.", status: nil)
        }
        var server = ServerConfig(name: name.trimmingCharacters(in: .whitespacesAndNewlines), urlString: normalized, password: password)
        server.customHeaders = headers
        let (fetched, milliseconds) = try await client.requestWithLatency(ServerInfo.self, server: server, path: "/api/info", timeout: 10)
        log("manual server answered in \(milliseconds) ms (OpenCode \(fetched.version))")
        if let index = servers.firstIndex(where: { $0.origin == server.origin }) {
            server.id = servers[index].id
            if server.name.isEmpty { server.name = servers[index].name }
            servers[index] = server
        } else {
            servers.append(server)
        }
        await connect(to: server)
    }
}
