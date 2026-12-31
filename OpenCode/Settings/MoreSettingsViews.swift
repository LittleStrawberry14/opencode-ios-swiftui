import SwiftUI

// MARK: - Sessions

struct SessionsSettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    private var agentOptions: [String] { [""] + app.agents.map(\.name) }
    private var pinnedIDs: [String] { app.pinned[app.activeKey] ?? [] }
    private var mutedIDs: [String] { app.muted[app.activeKey] ?? [] }
    private var hiddenIDs: [String] { app.hiddenIDs[app.activeKey] ?? [] }

    var body: some View {
        @Bindable var app = app
        ScrollView {
            VStack(spacing: 18) {
                SettingsGroup(
                    title: "New Session",
                    footer: "Default Directory uses the folder your OpenCode server reports. Recent Project starts in the directory of the conversation you used most recently."
                ) {
                    SettingsMenuRow(
                        title: "Start In",
                        options: NewSessionStart.allCases,
                        label: \.label,
                        selection: $app.newSessionStart
                    )
                }

                SettingsGroup(
                    title: "Agents",
                    footer: "The default agent is requested for new sessions. With Agent Selection on, the chip in the composer overrides it for the open session."
                ) {
                    SettingsToggleRow(
                        title: "Agent Selection",
                        detail: "Show an agent chip in the composer so you can switch agents per session.",
                        isOn: $app.agentSelection
                    )
                    RowDivider()
                    SettingsMenuRow(
                        title: "Default Agent",
                        options: agentOptions,
                        label: { $0.isEmpty ? "Server Default" : $0 },
                        selection: $app.defaultAgent,
                        footer: app.agents.isEmpty ? "No agents reported by the server yet. Connect to list them." : nil
                    )
                }

                if !pinnedIDs.isEmpty {
                    idGroup(title: "Pinned Sessions", ids: pinnedIDs, actionTitle: "Unpin") { app.togglePin($0) }
                }
                if !mutedIDs.isEmpty {
                    idGroup(title: "Muted Sessions", ids: mutedIDs, actionTitle: "Unmute") { app.toggleMute($0) }
                }
                if !hiddenIDs.isEmpty {
                    idGroup(
                        title: "Hidden Sessions",
                        ids: hiddenIDs,
                        actionTitle: "Unhide",
                        footer: "Hidden sessions stay on the server and are only filtered out of the drawer on this iPhone."
                    ) { app.toggleHidden($0) }
                }

                SettingsGroup(title: "Drawer", footer: "Catch Up lives at the top of the drawer and collects sessions that are busy, unread, or waiting on your input.") {
                    SettingsMenuRow(
                        title: "In-App Notices",
                        options: InAppNotices.allCases,
                        label: \.label,
                        selection: $app.inAppNotices,
                        footer: "Decides which finished sessions light up in Catch Up. Push notifications are configured under Notifications."
                    )
                }
            }
            .padding(18)
        }
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("Sessions")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func idGroup(title: String, ids: [String], actionTitle: String, footer: String? = nil, action: @escaping (String) -> Void) -> some View {
        SettingsGroup(title: title, footer: footer) {
            ForEach(Array(ids.enumerated()), id: \.element) { index, id in
                HStack(spacing: 10) {
                    Text(app.sessions.first { $0.id == id }?.displayTitle ?? "Unavailable session")
                        .font(.system(size: 15))
                        .foregroundStyle(palette.text)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Button(actionTitle) {
                        Haptics.tap()
                        action(id)
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.accent)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                if index < ids.count - 1 { RowDivider() }
            }
        }
    }
}

// MARK: - Controls & Shortcuts

struct ControlsSettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    private var chosenID: String? { app.chosenSessions[app.activeKey] }

    var body: some View {
        @Bindable var app = app
        ScrollView {
            VStack(spacing: 18) {
                SettingsGroup(
                    title: "Open at Launch",
                    footer: "Decides which conversation is on screen when OpenCode finishes connecting."
                ) {
                    SettingsMenuRow(
                        title: "Open at Launch",
                        options: OpenAtLaunch.allCases,
                        label: \.label,
                        selection: $app.openAtLaunch
                    )
                    if app.openAtLaunch == .chosenSession {
                        RowDivider()
                        if app.recentSessions.isEmpty {
                            Text("No sessions to choose from yet. Send a prompt first.")
                                .font(.system(size: 13))
                                .foregroundStyle(palette.tertiary)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            ForEach(Array(app.recentSessions.prefix(12).enumerated()), id: \.element.id) { index, session in
                                Button {
                                    Haptics.select()
                                    app.chosenSessions[app.activeKey] = session.id
                                } label: {
                                    HStack(spacing: 10) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(session.displayTitle)
                                                .font(.system(size: 15))
                                                .foregroundStyle(palette.text)
                                                .lineLimit(1)
                                            if let project = session.projectName {
                                                Text(project)
                                                    .font(.system(size: 11, design: .monospaced))
                                                    .foregroundStyle(palette.tertiary)
                                                    .lineLimit(1)
                                            }
                                        }
                                        Spacer(minLength: 8)
                                        if chosenID == session.id {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.system(size: 17))
                                                .foregroundStyle(palette.accent)
                                        }
                                    }
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                if index < app.recentSessions.prefix(12).count - 1 { RowDivider() }
                            }
                        }
                    }
                }

                SettingsGroup(
                    title: "Feedback",
                    footer: "Haptics fire on send, stop, pull-to-refresh, and drawer actions."
                ) {
                    SettingsToggleRow(
                        title: "Haptics",
                        detail: "Subtle taps and selections when you interact with controls.",
                        isOn: $app.hapticsEnabled
                    )
                }

                SettingsGroup(title: "Gestures") {
                    shortcutRow("hand.draw.fill", "Swipe from the left edge", "Open the session drawer")
                    RowDivider()
                    shortcutRow("line.3.horizontal", "Drawer button", "Open the session drawer from the header")
                    RowDivider()
                    shortcutRow("chevron.down.circle.fill", "Tap the session title", "Rename, share, inspect, or delete the session")
                    RowDivider()
                    shortcutRow("wifi", "Tap the connection pill", "Open Settings, reconnect, or view session info")
                }

                SettingsGroup(title: "Composer") {
                    shortcutRow("plus.circle.fill", "Plus button", "Attach photos, paste an image, or clear attachments")
                    RowDivider()
                    shortcutRow("cpu", "Model chip", "Pick the model for this session")
                    RowDivider()
                    shortcutRow("person.crop.circle.fill", "Agent chip", "Switch agents when Agent Selection is on")
                    RowDivider()
                    shortcutRow("mic.fill", "Microphone", "Dictate into the message field")
                    RowDivider()
                    shortcutRow("stop.fill", "Stop", "Interrupt the run in progress")
                }

                SettingsGroup(title: "Siri, Shortcuts & Widgets", footer: "App Intents, Shortcuts actions, widgets, Live Activities, and the share extension are not included in this build. They are listed here for parity with the full app.") {
                    shortcutRow("mic.badge.plus", "Siri & Shortcuts", "Not included in this build")
                    RowDivider()
                    shortcutRow("rectangle.3.group", "Widgets & Live Activities", "Not included in this build")
                }
                .opacity(0.75)
            }
            .padding(18)
        }
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("Controls & Shortcuts")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func shortcutRow(_ icon: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(palette.accent)
                .frame(width: 26, height: 26)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(palette.accent.opacity(0.12)))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(palette.text)
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(palette.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

// MARK: - Experimental

struct ExperimentalSettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    private var groups: [(String, [Experiment])] {
        var order: [String] = []
        var map: [String: [Experiment]] = [:]
        for experiment in Experiment.all {
            if map[experiment.group] == nil { order.append(experiment.group) }
            map[experiment.group, default: []].append(experiment)
        }
        return order.map { ($0, map[$0] ?? []) }
    }

    private var changedCount: Int {
        Experiment.all.filter { app.isExperimentOn($0.id) != $0.defaultOn }.count
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                HStack(spacing: 10) {
                    Image(systemName: "flask.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(palette.accent)
                    Text("\(Experiment.all.count) experiments · \(changedCount) changed from default")
                        .font(.system(size: 13))
                        .foregroundStyle(palette.secondary)
                    Spacer()
                }
                .padding(.horizontal, 6)

                ForEach(groups, id: \.0) { group, items in
                    SettingsGroup(title: group) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { index, experiment in
                            SettingsToggleRow(
                                title: experiment.title,
                                detail: experiment.detail,
                                isOn: app.experimentBinding(experiment.id)
                            )
                            if index < items.count - 1 { RowDivider() }
                        }
                    }
                }

                Button {
                    Haptics.tap()
                    app.experiments = [:]
                    app.toast("Experiments reset to defaults.")
                } label: {
                    Label("Reset to Defaults", systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(changedCount == 0)
                .opacity(changedCount == 0 ? 0.5 : 1)

                Text("Flags are stored on this iPhone. Some change how the transcript and composer are drawn right away; others only take effect while a feature that is still in progress is active.")
                    .font(.system(size: 12))
                    .foregroundStyle(palette.tertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 6)
            }
            .padding(18)
        }
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("Experimental")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Developer

struct DeveloperSettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    private var logText: String {
        app.logs.map { entry in
            let formatter = ISO8601DateFormatter()
            return "\(formatter.string(from: entry.date))  \(entry.message)"
        }
        .joined(separator: "\n")
    }

    var body: some View {
        @Bindable var app = app
        ScrollView {
            VStack(spacing: 18) {
                SettingsGroup(
                    title: "Developer",
                    footer: "These switches are saved on this iPhone. The event log below records connection, stream, and send activity for the current launch."
                ) {
                    SettingsToggleRow(title: "Developer Mode", detail: "Keep extra diagnostics available across the app.", isOn: $app.developerMode)
                    RowDivider()
                    SettingsToggleRow(title: "Record Diagnostics", detail: "Collect timing and connection details while you use the app.", isOn: $app.recordDiagnostics)
                    RowDivider()
                    SettingsToggleRow(title: "Include Transcripts", detail: "Attach conversation text to diagnostic exports. Off keeps prompts and replies out of diagnostics.", isOn: $app.includeTranscripts)
                        .disabled(!app.recordDiagnostics)
                        .opacity(app.recordDiagnostics ? 1 : 0.5)
                    RowDivider()
                    SettingsToggleRow(title: "Motion Watch", detail: "Note device motion events in the log.", isOn: $app.motionWatch)
                    RowDivider()
                    SettingsToggleRow(title: "Demo Call Audio", detail: "Use a test tone on the call audio route when call diagnostics run. Voice calls are not part of this build.", isOn: $app.demoCallAudio)
                }

                SettingsGroup(title: "Event Log", footer: "Showing the newest \(min(app.logs.count, 60)) of \(app.logs.count) entries.") {
                    if app.logs.isEmpty {
                        Text("Nothing logged yet. Connection and stream activity will appear here.")
                            .font(.system(size: 13))
                            .foregroundStyle(palette.tertiary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(Array(app.logs.prefix(60).enumerated()), id: \.element.id) { _, entry in
                                HStack(alignment: .top, spacing: 8) {
                                    Text(timeLabel(entry.date))
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundStyle(palette.tertiary)
                                        .frame(width: 62, alignment: .leading)
                                    Text(entry.message)
                                        .font(.system(size: 11.5, design: .monospaced))
                                        .foregroundStyle(palette.secondary)
                                        .textSelection(.enabled)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                VStack(spacing: 10) {
                    Button {
                        UIPasteboard.general.string = logText
                        Haptics.tap()
                        app.toast("Event log copied.")
                    } label: {
                        Label("Copy Log", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(app.logs.isEmpty)
                    .opacity(app.logs.isEmpty ? 0.5 : 1)

                    if !logText.isEmpty {
                        ShareLink(item: logText) {
                            Label("Share Log…", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(SecondaryButtonStyle())
                    }

                    Button(role: .destructive) {
                        app.logs = []
                        Haptics.tap()
                    } label: {
                        Label("Clear Log", systemImage: "trash")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(app.logs.isEmpty)
                    .opacity(app.logs.isEmpty ? 0.5 : 1)
                }
            }
            .padding(18)
        }
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("Developer")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func timeLabel(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }
}

// MARK: - What's New

struct WhatsNewView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss

    private let highlights: [(String, String, String)] = [
        ("qrcode.viewfinder", "Pair in seconds", "Scan the QR code from OpenCode Desktop or the CLI, open a pairing link, or type your server’s address."),
        ("bubble.left.and.bubble.right.fill", "A native transcript", "Streaming replies with markdown, code blocks, reasoning, and tool progress — all rebuilt in SwiftUI."),
        ("paintpalette.fill", "Seven themes", "OpenCode, Tokyo Night, Catppuccin, Dracula, Rosé Pine, GitHub, and System, each with light and dark palettes."),
        ("cpu", "Models and agents", "Pick the model and agent per session from whatever your server reports."),
        ("mic.fill", "Dictation and photos", "Dictate with the keyboard’s speech engine, attach photos, or paste images into a message."),
        ("tray.full.fill", "A drawer that keeps up", "Catch Up, pinned sessions, search, mute, hide, and unread markers for every conversation on your server.")
    ]

    private let missing: [String] = [
        "Live voice calls (voice settings are saved but calls aren’t available)",
        "Siri, Shortcuts, widgets, Live Activities, and the share extension",
        "Remote push notifications",
        "On-device server management for plugins, MCP, or integrations (read-only in Server Details)"
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(spacing: 12) {
                        ZStack {
                            Circle().fill(palette.accent.opacity(0.12)).frame(width: 96, height: 96)
                            OpenCodeMark(
                                color: palette.text,
                                coreColor: palette.secondary.opacity(0.7),
                                holeColor: palette.background
                            )
                            .frame(width: 46, height: 46)
                        }
                        Text("What’s New in OpenCode")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.text)
                            .multilineTextAlignment(.center)
                        Text("Version \(DeviceInfo.appVersion) · First release")
                            .font(.system(size: 13, design: .monospaced))
                            .foregroundStyle(palette.tertiary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 10)

                    SettingsGroup(title: "Highlights") {
                        ForEach(Array(highlights.enumerated()), id: \.offset) { index, item in
                            featureRow(icon: item.0, title: item.1, detail: item.2)
                            if index < highlights.count - 1 { RowDivider() }
                        }
                    }

                    SettingsGroup(
                        title: "Not in this build",
                        footer: "These are called out so nothing looks broken: the settings exist, but the runtime features ship in a later update."
                    ) {
                        ForEach(Array(missing.enumerated()), id: \.offset) { index, item in
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: "circle.dashed")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(palette.tertiary)
                                    .padding(.top, 1)
                                Text(item)
                                    .font(.system(size: 14))
                                    .foregroundStyle(palette.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            if index < missing.count - 1 { RowDivider() }
                        }
                    }
                }
                .padding(18)
            }
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("What’s New")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        app.isWhatsNewOpen = false
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func featureRow(icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(palette.accent)
                .frame(width: 30, height: 30)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(palette.accent.opacity(0.13)))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(palette.text)
                Text(detail)
                    .font(.system(size: 13))
                    .foregroundStyle(palette.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }
}
