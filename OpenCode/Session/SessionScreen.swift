import SwiftUI
import UIKit

/// The conversation screen: compact header with the session title and a
/// connection pill, the scrolling transcript, and the composer pinned to the
/// bottom. The drawer opens from the left button or a leading-edge swipe.
struct SessionScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    @State private var showModelPicker = false
    @State private var renaming = false
    @State private var renameText = ""
    @State private var confirmDelete = false
    @State private var showInfo = false

    private let suggestions: [(String, String)] = [
        ("Explain this codebase", "sparkles"),
        ("Find and fix a bug", "ladybug"),
        ("Write tests for a module", "checklist"),
        ("Review my recent changes", "magnifyingglass")
    ]

    var body: some View {
        ZStack(alignment: .top) {
            palette.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header
                if showsConnectionBanner {
                    connectionBanner
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                transcriptArea
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            ComposerView(showModelPicker: $showModelPicker)
        }
        .simultaneousGesture(edgeDrag)
        .sheet(isPresented: $showModelPicker) {
            ModelPickerView()
        }
        .sheet(isPresented: $showInfo) {
            SessionInfoView()
        }
        .alert("Rename Session", isPresented: $renaming) {
            TextField("Session title", text: $renameText)
            Button("Cancel", role: .cancel) { renaming = false }
            Button("Save") {
                guard let id = app.currentSessionID else { return }
                let title = renameText
                renaming = false
                Task { await app.renameSession(id: id, title: title) }
            }
        } message: {
            Text("The new title is saved to your server.")
        }
        .confirmationDialog(
            "Delete “\(app.currentSession?.displayTitle ?? "session")”?",
            isPresented: $confirmDelete,
            titleVisibility: .visible
        ) {
            Button("Delete Session", role: .destructive) {
                guard let id = app.currentSessionID else { return }
                confirmDelete = false
                Task { await app.deleteSession(id: id) }
            }
            Button("Cancel", role: .cancel) { confirmDelete = false }
        } message: {
            Text("This removes the session and its transcript from the server.")
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 10) {
            IconButton(systemName: "line.3.horizontal", size: 36) {
                dismissKeyboard()
                Haptics.tap()
                app.isDrawerOpen = true
            }
            .accessibilityLabel("Sessions")

            titleView

            Spacer(minLength: 4)

            connectionPill
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    @ViewBuilder private var titleView: some View {
        if let session = app.currentSession {
            Menu {
                Button {
                    renameText = session.title
                    renaming = true
                } label: { Label("Rename…", systemImage: "pencil") }
                Button {
                    showInfo = true
                } label: { Label("Session Info", systemImage: "info.circle") }
                if !transcriptText.isEmpty {
                    ShareLink(item: transcriptText) {
                        Label("Share Transcript", systemImage: "square.and.arrow.up")
                    }
                }
                Divider()
                Button(role: .destructive) {
                    confirmDelete = true
                } label: { Label("Delete Session…", systemImage: "trash") }
            } label: {
                HStack(spacing: 5) {
                    Text(session.displayTitle)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.text)
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(palette.tertiary)
                }
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Session: \(session.displayTitle). More actions")
        } else {
            Text(app.currentSessionID == nil && !app.sessions.isEmpty ? "New Session" : (app.activeServer?.friendlyName ?? "OpenCode"))
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(palette.text)
                .lineLimit(1)
        }
    }

    private var connectionPill: some View {
        Menu {
            Button {
                Haptics.tap()
                app.isSettingsOpen = true
            } label: { Label("Settings", systemImage: "gearshape") }
            if app.conn != .connected {
                Button {
                    app.retryConnection()
                } label: { Label("Try Again", systemImage: "arrow.clockwise") }
            }
            Button {
                showInfo = true
            } label: { Label("Session Info", systemImage: "info.circle") }
        } label: {
            HStack(spacing: 6) {
                StatusDot(
                    color: connectionColor,
                    size: 7,
                    pulsing: app.conn == .connecting || app.conn == .reconnecting
                )
                Text(connectionLabel)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(palette.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Capsule(style: .continuous).fill(palette.elevated.opacity(0.8)))
            .overlay(Capsule(style: .continuous).strokeBorder(palette.border.opacity(0.55), lineWidth: 0.6))
            .contentShape(Capsule())
        }
        .accessibilityLabel("Connection: \(app.conn.label)")
    }

    private var connectionColor: Color {
        switch app.conn {
        case .connected: return palette.success
        case .connecting, .reconnecting: return palette.warning
        case .offline, .rejected: return palette.danger
        case .idle: return palette.tertiary
        }
    }

    private var connectionLabel: String {
        switch app.conn {
        case .connected: return "Live"
        case .connecting: return "Connecting"
        case .reconnecting: return "Reconnecting"
        case .offline: return "Offline"
        case .rejected: return "Sign-in"
        case .idle: return "Idle"
        }
    }

    private var showsConnectionBanner: Bool {
        app.conn == .offline || app.conn == .reconnecting || app.conn == .rejected
    }

    private var connectionBanner: some View {
        let (icon, text, color): (String, String, Color) = {
            switch app.conn {
            case .rejected:
                return ("lock.fill", "Sign-in failed for \(app.activeServer?.friendlyName ?? "this server"). Check the server password in Settings.", palette.warning)
            case .reconnecting:
                return ("arrow.triangle.2.circlepath", "Reconnecting to \(app.activeServer?.friendlyName ?? "server")…", palette.warning)
            default:
                return ("wifi.exclamationmark", "Offline — showing cached conversations. New messages need a connection.", palette.warning)
            }
        }()
        return HStack(spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(color)
            Text(text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            if app.conn == .rejected {
                Button("Edit") {
                    app.isSettingsOpen = true
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.accent)
            } else {
                Button("Retry") {
                    app.retryConnection()
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.accent)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(color.opacity(0.1)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(color.opacity(0.25), lineWidth: 0.6))
        .padding(.horizontal, 14)
        .padding(.bottom, 8)
    }

    // MARK: Transcript

    private var transcriptArea: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    if app.transcript.isEmpty {
                        if app.transcriptLoading {
                            loadingState
                        } else {
                            emptyHero
                        }
                    } else {
                        ForEach(app.transcript) { item in
                            TranscriptRow(item: item)
                                .id(item.id)
                        }
                    }
                    if app.isStreaming && !(app.transcript.last?.isRunning ?? false) {
                        WorkingRow().id("working")
                    }
                    Color.clear.frame(height: 1).id("bottom")
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 18)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: app.transcript.count) { _, _ in scrollToBottom(proxy) }
            .onChange(of: app.transcript.last?.id) { _, _ in scrollToBottom(proxy) }
            .onChange(of: app.isStreaming) { _, _ in scrollToBottom(proxy) }
            .onChange(of: app.currentSessionID) { _, _ in scrollToBottom(proxy, animated: false) }
            .onAppear { scrollToBottom(proxy, animated: false) }
        }
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy, animated: Bool = true) {
        DispatchQueue.main.async {
            if animated {
                withAnimation(.easeOut(duration: 0.22)) {
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
            } else {
                proxy.scrollTo("bottom", anchor: .bottom)
            }
        }
    }

    private var loadingState: some View {
        HStack(spacing: 10) {
            ProgressView().tint(palette.accent)
            Text("Loading transcript…")
                .font(.system(size: 14))
                .foregroundStyle(palette.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.top, 80)
    }

    private var emptyHero: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 28)

            ZStack {
                Circle()
                    .fill(palette.accent.opacity(0.08))
                    .frame(width: 124, height: 124)
                OpenCodeMark(
                    color: palette.text,
                    coreColor: palette.secondary.opacity(0.7),
                    holeColor: palette.background
                )
                .frame(width: 58, height: 58)
            }

            VStack(spacing: 7) {
                Text(heroTitle)
                    .font(.system(size: 23, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.text)
                    .multilineTextAlignment(.center)
                Text(heroSubtitle)
                    .font(.system(size: 14))
                    .foregroundStyle(palette.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
            }

            if let project = projectLabel {
                Chip(text: project, icon: "folder", tint: palette.secondary)
                    .accessibilityLabel("Working directory \(project)")
            }

            FlowLayout(spacing: 8) {
                ForEach(suggestions, id: \.0) { prompt, icon in
                    Button {
                        Haptics.tap()
                        app.draftText = prompt
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: icon)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(palette.accent)
                            Text(prompt)
                                .font(.system(size: 13, weight: .medium, design: .rounded))
                                .foregroundStyle(palette.text)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(Capsule(style: .continuous).fill(palette.surface))
                        .overlay(Capsule(style: .continuous).strokeBorder(palette.border.opacity(0.55), lineWidth: 0.6))
                    }
                    .buttonStyle(PressableStyle())
                    .disabled(!app.conn.isConnected)
                    .opacity(app.conn.isConnected ? 1 : 0.5)
                }
            }
            .frame(maxWidth: 420)

            Spacer(minLength: 24)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }

    private var heroTitle: String {
        switch app.conn {
        case .connected: return "What are we building?"
        case .connecting: return "Connecting…"
        case .reconnecting: return "Reconnecting…"
        case .offline: return "Server is offline"
        case .rejected: return "Sign-in needed"
        case .idle: return "What are we building?"
        }
    }

    private var heroSubtitle: String {
        let name = app.activeServer?.friendlyName ?? "your server"
        switch app.conn {
        case .connected:
            return "Ask OpenCode to read code, run commands, and edit files on \(name)."
        case .offline:
            return "Start OpenCode on \(name), or check the server address in Settings, then try again."
        case .rejected:
            return "The saved password for \(name) was refused. Update it in Settings › Servers."
        default:
            return "Talking to \(name)…"
        }
    }

    private var projectLabel: String? {
        let directory = app.currentSession?.directory ?? app.defaultDirectory
        guard let directory, !directory.isEmpty else { return nil }
        let name = (directory as NSString).lastPathComponent
        return name.isEmpty ? directory : name
    }

    // MARK: Actions

    private var transcriptText: String {
        app.transcript.compactMap { item -> String? in
            switch item.kind {
            case .userText:
                return "You:\n" + item.text
            case .assistantText:
                return "OpenCode:\n" + item.text
            case .reasoning:
                return nil
            case .tool:
                return "[tool] \(item.name ?? "tool") — \(item.status ?? "done")"
            case .error:
                return "[error] " + item.text
            case .idle, .notice, .userAttachments:
                return item.text.isEmpty ? nil : item.text
            }
        }
        .joined(separator: "\n\n")
    }

    private var edgeDrag: some Gesture {
        DragGesture(minimumDistance: 18, coordinateSpace: .local)
            .onEnded { value in
                guard value.startLocation.x < 28,
                      value.translation.width > 70,
                      abs(value.translation.height) < 90,
                      !app.isDrawerOpen else { return }
                dismissKeyboard()
                Haptics.tap()
                app.isDrawerOpen = true
            }
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

// MARK: - Session info sheet

/// Where the session lives, which model and agent it uses, and quick copy /
/// share actions for the transcript.
struct SessionInfoView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @State private var copied: String?

    private var transcriptText: String {
        app.transcript.compactMap { item -> String? in
            switch item.kind {
            case .userText: return "You:\n" + item.text
            case .assistantText: return "OpenCode:\n" + item.text
            case .reasoning: return nil
            case .tool: return "[tool] \(item.name ?? "tool") — \(item.status ?? "done")"
            case .error: return "[error] " + item.text
            case .idle, .notice, .userAttachments: return item.text.isEmpty ? nil : item.text
            }
        }
        .joined(separator: "\n\n")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    SettingsGroup(title: "Session") {
                        infoRow("Server", app.activeServer?.friendlyName ?? "—")
                        RowDivider()
                        infoRow("Session ID", app.currentSessionID ?? "No session yet", monospaced: true, selectable: true)
                        RowDivider()
                        infoRow("Directory", app.currentSession?.directory ?? app.defaultDirectory ?? "—", monospaced: true)
                        RowDivider()
                        infoRow("Updated", app.currentSession.map { RelativeTime.short($0.updatedAt) } ?? "—")
                        RowDivider()
                        infoRow("State", stateLabel)
                    }

                    SettingsGroup(title: "Run") {
                        infoRow("Model", app.currentModel?.name ?? "None selected")
                        RowDivider()
                        infoRow("Agent", app.activeAgentName)
                        RowDivider()
                        infoRow("Messages", "\(app.transcript.filter { $0.kind == .userText || $0.kind == .assistantText }.count)")
                    }
                    .opacity(app.currentSessionID == nil ? 0.55 : 1)

                    VStack(spacing: 10) {
                        Button {
                            if let id = app.currentSessionID {
                                UIPasteboard.general.string = id
                                flash("Session ID copied")
                            } else {
                                app.toast("There’s no session to copy yet.")
                            }
                        } label: {
                            Label(copied == "id" ? "Copied" : "Copy Session ID", systemImage: copied == "id" ? "checkmark" : "number")
                        }
                        .buttonStyle(SecondaryButtonStyle())

                        Button {
                            guard !transcriptText.isEmpty else {
                                app.toast("The transcript is empty.")
                                return
                            }
                            UIPasteboard.general.string = transcriptText
                            flash("Transcript copied")
                        } label: {
                            Label(copied == "transcript" ? "Copied" : "Copy Transcript", systemImage: copied == "transcript" ? "checkmark" : "doc.on.doc")
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        .disabled(transcriptText.isEmpty)
                        .opacity(transcriptText.isEmpty ? 0.5 : 1)

                        if !transcriptText.isEmpty {
                            ShareLink(item: transcriptText) {
                                Label("Share Transcript…", systemImage: "square.and.arrow.up")
                            }
                            .buttonStyle(SecondaryButtonStyle())
                        }
                    }
                }
                .padding(18)
            }
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("Session Info")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private var stateLabel: String {
        guard app.currentSessionID != nil else { return "Draft" }
        if app.isStreaming { return "Working" }
        if app.conn != .connected { return "Cached" }
        return "Idle"
    }

    private func infoRow(_ title: String, _ value: String, monospaced: Bool = false, selectable: Bool = false) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(title)
                .font(.system(size: 14))
                .foregroundStyle(palette.secondary)
            Spacer(minLength: 8)
            Group {
                if selectable {
                    Text(value).textSelection(.enabled)
                } else {
                    Text(value)
                }
            }
            .font(.system(size: 14, weight: .medium, design: monospaced ? .monospaced : .default))
            .foregroundStyle(palette.text)
            .multilineTextAlignment(.trailing)
            .lineLimit(3)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    private func flash(_ message: String) {
        Haptics.tap()
        copied = message == "Session ID copied" ? "id" : "transcript"
        app.toast(message)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { copied = nil }
    }
}
