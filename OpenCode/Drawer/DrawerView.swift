import SwiftUI

/// The session drawer: the only session list. Pinned first, then Recents,
/// with Catch Up at the top, search, and New Session + Settings at the bottom.
struct DrawerView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    @State private var query = ""
    @State private var catchUpOnly = false
    @State private var showServers = false
    @State private var renaming: Session?
    @State private var renameText = ""
    @State private var deleting: Session?

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }

    private func filtered(_ list: [Session]) -> [Session] {
        var items = list
        if !trimmedQuery.isEmpty {
            items = items.filter {
                $0.displayTitle.lowercased().contains(trimmedQuery)
                    || ($0.projectName ?? "").lowercased().contains(trimmedQuery)
            }
        }
        if catchUpOnly {
            let ids = Set(app.attentionSessionsList.map(\.id))
            items = items.filter { ids.contains($0.id) }
        }
        return items
    }

    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    header
                    searchField
                    Divider().overlay(palette.border.opacity(0.5))
                    listContent
                    footer
                }
                .frame(width: min(geo.size.width * 0.88, 372), alignment: .leading)
                .background(palette.background.ignoresSafeArea())
                .overlay(alignment: .trailing) {
                    Rectangle().fill(palette.border.opacity(0.5)).frame(width: 0.6).ignoresSafeArea()
                }
                Spacer(minLength: 0)
            }
        }
        .sheet(isPresented: $showServers) {
            ServersView()
        }
        .alert("Rename Session", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Session title", text: $renameText)
            Button("Cancel", role: .cancel) { renaming = nil }
            Button("Save") {
                if let session = renaming {
                    let title = renameText
                    Task { await app.renameSession(id: session.id, title: title) }
                }
                renaming = nil
            }
        }
        .confirmationDialog(
            "Delete “\(deleting?.displayTitle ?? "session")”?",
            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
            titleVisibility: .visible
        ) {
            Button("Delete Session", role: .destructive) {
                if let session = deleting {
                    Task { await app.deleteSession(id: session.id) }
                }
                deleting = nil
            }
            Button("Cancel", role: .cancel) { deleting = nil }
        } message: {
            Text("This removes the session and its transcript from the server.")
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            OpenCodeMark(
                color: palette.text,
                coreColor: palette.secondary.opacity(0.7),
                holeColor: palette.background
            )
            .frame(width: 28, height: 28)

            Menu {
                serverMenu
            } label: {
                HStack(spacing: 5) {
                    Text(app.activeServer?.friendlyName ?? "OpenCode")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(app.conn == .connected || app.conn == .connecting ? palette.text : palette.secondary)
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(palette.tertiary)
                    if app.conn != .connected && app.conn != .idle {
                        StatusDot(color: app.conn == .rejected ? palette.warning : palette.warning, size: 6, pulsing: app.conn == .connecting || app.conn == .reconnecting)
                    }
                }
            }
            .accessibilityLabel("Server: \(app.activeServer?.friendlyName ?? "OpenCode"), \(app.conn.label)")

            Spacer(minLength: 4)

            IconButton(systemName: "xmark", size: 34) {
                app.isDrawerOpen = false
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    @ViewBuilder private var serverMenu: some View {
        ForEach(app.servers) { server in
            Button {
                guard server.id != app.activeServerID || app.conn != .connected else { return }
                app.isDrawerOpen = false
                Task { await app.connect(to: server) }
            } label: {
                if server.id == app.activeServerID {
                    Label(server.friendlyName + (app.conn == .connected ? "" : " · \(app.conn.label)"), systemImage: "checkmark.circle.fill")
                } else {
                    Label(server.friendlyName, systemImage: "circle")
                }
            }
        }
        Divider()
        if app.conn == .offline {
            Button {
                app.retryConnection()
            } label: { Label("Try Again", systemImage: "arrow.clockwise") }
        }
        if app.conn == .rejected, let server = app.activeServer {
            Button {
                app.isDrawerOpen = false
                app.isSettingsOpen = true
            } label: { Label("Edit Server…", systemImage: "pencil") }
            .accessibilityHint("Opens Settings › Servers for \(server.friendlyName)")
        }
        Button {
            app.isDrawerOpen = false
            showServers = true
        } label: { Label("Manage Servers…", systemImage: "server.rack") }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(palette.tertiary)
            TextField("Search sessions", text: $query)
                .font(.system(size: 15))
                .foregroundStyle(palette.text)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(palette.tertiary)
                }
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.surface))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(palette.border.opacity(0.45), lineWidth: 0.6))
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
    }

    // MARK: List

    @ViewBuilder private var listContent: some View {
        let pinned = filtered(app.pinnedSessions)
        let recents = filtered(app.recentSessions)
        let attention = app.attentionSessionsList

        ScrollView {
            LazyVStack(alignment: .leading, spacing: 4, pinnedViews: []) {
                catchUpCard(count: attention.count)
                    .padding(.horizontal, 14)
                    .padding(.top, 12)
                    .padding(.bottom, 4)

                if app.conn == .offline || app.conn == .rejected || app.conn == .reconnecting {
                    connectionNote
                        .padding(.horizontal, 14)
                        .padding(.bottom, 6)
                }

                if !pinned.isEmpty {
                    sectionHeader("Pinned", count: pinned.count)
                    ForEach(pinned) { session in
                        row(session, isPinned: true)
                    }
                }

                if !recents.isEmpty {
                    sectionHeader("Recents", count: recents.count)
                    ForEach(recents) { session in
                        row(session, isPinned: false)
                    }
                }

                if pinned.isEmpty && recents.isEmpty {
                    emptyState
                }

                if app.isExperimentOn("drawer.archivedSection") && !app.archivedSessions.isEmpty && trimmedQuery.isEmpty && !catchUpOnly {
                    sectionHeader("Archived", count: app.archivedSessions.count)
                    ForEach(app.archivedSessions) { session in
                        row(session, isPinned: false)
                    }
                }
            }
            .padding(.bottom, 18)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var connectionNote: some View {
        let (icon, text, color): (String, String, Color) = {
            switch app.conn {
            case .rejected: return ("lock.fill", "Sign-in failed for \(app.activeServer?.friendlyName ?? "this server")", palette.warning)
            case .reconnecting: return ("arrow.triangle.2.circlepath", "Reconnecting to \(app.activeServer?.friendlyName ?? "server")…", palette.warning)
            default: return ("wifi.exclamationmark", "Offline — showing cached sessions", palette.warning)
            }
        }()
        return HStack(spacing: 9) {
            Image(systemName: icon).font(.system(size: 12, weight: .semibold)).foregroundStyle(color)
            Text(text).font(.system(size: 13, weight: .medium)).foregroundStyle(palette.secondary)
            Spacer(minLength: 4)
            if app.conn == .offline || app.conn == .reconnecting {
                Button("Retry") { app.retryConnection() }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.accent)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(color.opacity(0.1)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(color.opacity(0.25), lineWidth: 0.6))
    }

    private func catchUpCard(count: Int) -> some View {
        Button {
            catchUpOnly.toggle()
            Haptics.select()
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(palette.accent.opacity(catchUpOnly ? 0.32 : 0.16)).frame(width: 38, height: 38)
                    Image(systemName: count > 0 ? "sparkles" : "checkmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(palette.accent)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Catch Up")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(palette.text)
                    Text(count > 0 ? "\(count) session\(count == 1 ? "" : "s") need a look" : "You’re all caught up")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.secondary)
                }
                Spacer()
                Image(systemName: catchUpOnly ? "line.3.horizontal.decrease.circle.fill" : "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(catchUpOnly ? palette.accent : palette.tertiary)
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(catchUpOnly ? palette.accent.opacity(0.08) : palette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(catchUpOnly ? palette.accent.opacity(0.5) : palette.border.opacity(0.45), lineWidth: 0.7)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(scale: 0.985))
        .accessibilityLabel(count > 0 ? "Catch Up, \(count) sessions need a look" : "Catch Up, all caught up")
    }

    private func sectionHeader(_ title: String, count: Int) -> some View {
        HStack(spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .tracking(0.9)
                .foregroundStyle(palette.tertiary)
            Text("\(count)")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(palette.tertiary.opacity(0.8))
            Spacer()
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 4)
    }

    private func row(_ session: Session, isPinned: Bool) -> some View {
        SessionRowView(
            session: session,
            isCurrent: session.id == app.currentSessionID && !app.isSettingsOpen,
            isPinned: isPinned,
            isUnread: app.isUnread(session),
            needsInput: app.needsInput(session),
            isBusy: app.isBusy(session),
            showProject: true,
            onOpen: {
                Haptics.select()
                app.selectSession(session.id)
            },
            onPin: { app.togglePin(session.id) },
            onRead: {
                app.markRead(session.id)
                Haptics.tap()
            },
            onMute: { app.toggleMute(session.id) },
            onRename: {
                renameText = session.title
                renaming = session
            },
            onHide: { app.toggleHidden(session.id) },
            onDelete: { deleting = session }
        )
        .padding(.horizontal, 8)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: trimmedQuery.isEmpty ? "bubble.left.and.bubble.right" : "magnifyingglass")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(palette.tertiary)
            Text(emptyTitle)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(palette.secondary)
            Text(emptyDetail)
                .font(.system(size: 13))
                .foregroundStyle(palette.tertiary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
    }

    private var emptyTitle: String {
        if !trimmedQuery.isEmpty { return "No sessions match “\(query)”" }
        if catchUpOnly { return "Nothing to catch up on" }
        if app.conn == .connecting { return "Loading sessions…" }
        return "No sessions yet"
    }

    private var emptyDetail: String {
        if !trimmedQuery.isEmpty || catchUpOnly { return "Try a different search or turn off Catch Up." }
        return "Tap New Session below and send your first prompt."
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 10) {
            Button {
                Haptics.tap()
                query = ""
                catchUpOnly = false
                app.newSession()
            } label: {
                Label("New Session", systemImage: "square.and.pencil")
            }
            .buttonStyle(PrimaryButtonStyle())

            Button {
                Haptics.tap()
                app.isDrawerOpen = false
                app.isSettingsOpen = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(palette.text)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(palette.elevated.opacity(0.85)))
                    .overlay(Circle().strokeBorder(palette.border.opacity(0.6), lineWidth: 0.6))
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel("Settings")
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(
            palette.background
                .overlay(alignment: .top) { Rectangle().fill(palette.border.opacity(0.45)).frame(height: 0.6) }
        )
    }
}

// MARK: - Row

struct SessionRowView: View {
    @Environment(\.palette) private var palette

    let session: Session
    let isCurrent: Bool
    let isPinned: Bool
    let isUnread: Bool
    let needsInput: Bool
    let isBusy: Bool
    var showProject: Bool = true
    var onOpen: () -> Void
    var onPin: () -> Void
    var onRead: () -> Void
    var onMute: () -> Void
    var onRename: () -> Void
    var onHide: () -> Void
    var onDelete: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(alignment: .center, spacing: 10) {
                indicator
                    .frame(width: 14, height: 14)

                VStack(alignment: .leading, spacing: 3) {
                    Text(session.displayTitle)
                        .font(.system(size: 15, weight: isCurrent || needsInput ? .semibold : .regular))
                        .foregroundStyle(isCurrent ? palette.text : palette.text.opacity(0.92))
                        .lineLimit(1)
                    HStack(spacing: 5) {
                        if showProject, let project = session.projectName {
                            Image(systemName: "folder")
                                .font(.system(size: 9, weight: .semibold))
                            Text(project).lineLimit(1)
                            Text("·")
                        }
                        Text(RelativeTime.short(session.updatedAt))
                        if isPinned {
                            Image(systemName: "pin.fill").font(.system(size: 9, weight: .semibold))
                        }
                    }
                    .font(.system(size: 12))
                    .foregroundStyle(palette.tertiary)
                }

                Spacer(minLength: 4)

                if isUnread {
                    Circle().fill(palette.info).frame(width: 7, height: 7)
                        .accessibilityLabel("Unread")
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(isCurrent ? palette.elevated.opacity(0.85) : Color.clear)
            )
            .overlay(alignment: .leading) {
                if isCurrent {
                    RoundedRectangle(cornerRadius: 2).fill(palette.accent).frame(width: 3, height: 20).offset(x: -3)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                onPin()
            } label: { Label(isPinned ? "Unpin" : "Pin", systemImage: isPinned ? "pin.slash" : "pin") }
            Button {
                onRead()
            } label: { Label("Mark as Read", systemImage: "envelope.open") }
            Button {
                onMute()
            } label: { Label("Mute", systemImage: "bell.slash") }
            Button {
                onRename()
            } label: { Label("Rename…", systemImage: "pencil") }
            Button {
                onHide()
            } label: { Label("Hide from Drawer", systemImage: "eye.slash") }
            Divider()
            Button(role: .destructive) {
                onDelete()
            } label: { Label("Delete…", systemImage: "trash") }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(session.displayTitle)\(needsInput ? ", needs your input" : isUnread ? ", unread" : "")")
    }

    @ViewBuilder private var indicator: some View {
        if isBusy {
            ProgressView()
                .controlSize(.mini)
                .tint(palette.info)
        } else if needsInput {
            StatusDot(color: palette.warning, size: 9, pulsing: true)
        } else if isUnread {
            StatusDot(color: palette.info, size: 8)
        } else {
            Circle().fill(palette.tertiary.opacity(0.35)).frame(width: 5, height: 5)
        }
    }
}
