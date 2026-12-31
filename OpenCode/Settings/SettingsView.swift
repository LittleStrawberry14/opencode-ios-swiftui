import SwiftUI

/// Full-screen Settings surface that slides over the session screen. The root
/// list is custom-drawn so it follows the active theme; pushed pages use the
/// standard navigation bar for the back button.
struct SettingsContainerView: View {
    @Environment(\.palette) private var palette

    var body: some View {
        NavigationStack {
            SettingsView()
        }
        .background(palette.background.ignoresSafeArea())
    }
}

struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.openURL) private var openURL

    @State private var showServers = false

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                header
                serverCard
                serverGroup
                appearanceGroup
                conversationGroup
                voiceGroup
                advancedGroup
                aboutGroup
                footer
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 34)
        }
        .background(palette.background.ignoresSafeArea())
        .scrollDismissesKeyboard(.interactively)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showServers) {
            ServersView()
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Settings")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.text)
                Text("OpenCode for iOS \(DeviceInfo.appVersion) (\(DeviceInfo.buildNumber))")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(palette.tertiary)
            }
            Spacer()
            Button {
                Haptics.tap()
                app.isSettingsOpen = false
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(palette.text)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(palette.elevated.opacity(0.85)))
                    .overlay(Circle().strokeBorder(palette.border.opacity(0.6), lineWidth: 0.6))
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel("Close Settings")
        }
        .padding(.top, 4)
    }

    // MARK: Server card

    private var serverCard: some View {
        let dot: Color = {
            switch app.conn {
            case .connected: return palette.success
            case .connecting, .reconnecting: return palette.warning
            case .offline, .rejected: return palette.danger
            case .idle: return palette.tertiary
            }
        }()
        return HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(palette.accent.opacity(0.14))
                    .frame(width: 44, height: 44)
                OpenCodeMark(
                    color: palette.text,
                    coreColor: palette.secondary.opacity(0.7),
                    holeColor: palette.background
                )
                .frame(width: 22, height: 22)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(app.activeServer?.friendlyName ?? "No server selected")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(palette.text)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    StatusDot(color: dot, size: 6, pulsing: app.conn == .connecting || app.conn == .reconnecting)
                    Text(statusLine)
                        .font(.system(size: 12))
                        .foregroundStyle(palette.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 6)
            if let info = app.info {
                Text("v\(info.version)")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(palette.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(palette.elevated))
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(palette.surface))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(palette.border.opacity(0.5), lineWidth: 0.7))
    }

    private var statusLine: String {
        if app.conn == .connected {
            if let ms = app.roundTripMs {
                return "\(app.activeServer?.hostLabel ?? "connected") · \(ms) ms"
            }
            return app.activeServer?.hostLabel ?? "Connected"
        }
        return app.conn.label
    }

    // MARK: Groups

    private var serverGroup: some View {
        SettingsGroup(title: "Server") {
            Button {
                Haptics.tap()
                showServers = true
            } label: {
                NavRow(
                    title: "Servers",
                    icon: "server.rack",
                    value: "\(app.servers.count) saved"
                )
            }
            .buttonStyle(.plain)

            RowDivider()

            NavigationLink {
                ServerDetailsView()
            } label: {
                NavRow(title: "Server Details", icon: "gauge.with.dots.needle.67percent", value: app.conn.label)
            }
            .buttonStyle(.plain)
        }
    }

    private var appearanceGroup: some View {
        SettingsGroup(title: "Appearance") {
            NavigationLink {
                AppearanceSettingsView()
            } label: {
                NavRow(title: "Appearance", icon: "circle.lefthalf.filled", value: app.appearanceMode.label)
            }
            .buttonStyle(.plain)

            RowDivider()

            NavigationLink {
                ThemesSettingsView()
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "paintpalette.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(palette.accent)
                        .frame(width: 28, height: 28)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(palette.accent.opacity(0.14)))
                    Text("Theme")
                        .font(.system(size: 16))
                        .foregroundStyle(palette.text)
                    Spacer(minLength: 8)
                    ThemeSwatch(palette: app.activeTheme.dark, size: 10)
                    Text(app.activeTheme.name)
                        .font(.system(size: 15))
                        .foregroundStyle(palette.secondary)
                        .lineLimit(1)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.tertiary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private var conversationGroup: some View {
        SettingsGroup(title: "Conversation") {
            NavigationLink {
                SessionsSettingsView()
            } label: {
                NavRow(
                    title: "Sessions",
                    icon: "bubble.left.and.bubble.right.fill",
                    value: app.openAtLaunch.label
                )
            }
            .buttonStyle(.plain)

            RowDivider()

            NavigationLink {
                ControlsSettingsView()
            } label: {
                NavRow(title: "Controls & Shortcuts", icon: "hand.tap.fill", value: nil)
            }
            .buttonStyle(.plain)
        }
    }

    private var voiceGroup: some View {
        SettingsGroup(title: "Voice") {
            NavigationLink {
                VoiceSettingsView()
            } label: {
                NavRow(
                    title: "Voice",
                    icon: "waveform",
                    value: app.voiceEnabled ? "On" : "Off"
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var advancedGroup: some View {
        SettingsGroup(title: "Advanced") {
            NavigationLink {
                NotificationsSettingsView()
            } label: {
                NavRow(title: "Notifications", icon: "bell.badge.fill", value: app.inAppNotices.label)
            }
            .buttonStyle(.plain)

            RowDivider()

            NavigationLink {
                ExperimentalSettingsView()
            } label: {
                NavRow(
                    title: "Experimental",
                    icon: "flask.fill",
                    badge: activeExperimentCount > 0 ? "\(activeExperimentCount) on" : nil
                )
            }
            .buttonStyle(.plain)

            RowDivider()

            NavigationLink {
                DeveloperSettingsView()
            } label: {
                NavRow(
                    title: "Developer",
                    icon: "hammer.fill",
                    iconTint: palette.secondary,
                    badge: app.developerMode ? "On" : nil
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var activeExperimentCount: Int {
        Experiment.all.filter { app.isExperimentOn($0.id) != $0.defaultOn }.count
    }

    private var aboutGroup: some View {
        SettingsGroup(title: "About") {
            Button {
                Haptics.tap()
                app.isWhatsNewOpen = true
            } label: {
                NavRow(title: "What’s New", icon: "sparkles", value: "Version \(DeviceInfo.appVersion)")
            }
            .buttonStyle(.plain)

            RowDivider()

            Button {
                sendFeedback()
            } label: {
                NavRow(title: "Send Feedback", icon: "envelope.fill", value: "Email")
            }
            .buttonStyle(.plain)

            RowDivider()

            HStack(spacing: 12) {
                Image(systemName: "info.circle.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(palette.secondary)
                    .frame(width: 28, height: 28)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(palette.secondary.opacity(0.14)))
                Text("Version")
                    .font(.system(size: 16))
                    .foregroundStyle(palette.text)
                Spacer()
                Text("\(DeviceInfo.appVersion) (\(DeviceInfo.buildNumber))")
                    .font(.system(size: 14, design: .monospaced))
                    .foregroundStyle(palette.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
    }

    private var footer: some View {
        VStack(spacing: 6) {
            OpenCodeMark(
                color: palette.tertiary,
                coreColor: palette.tertiary.opacity(0.6),
                holeColor: palette.background
            )
            .frame(width: 22, height: 22)
            Text("An independent, native SwiftUI client for OpenCode servers.")
                .font(.system(size: 12))
                .foregroundStyle(palette.tertiary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 6)
    }

    // MARK: Feedback

    private func sendFeedback() {
        let version = "\(DeviceInfo.appVersion) (\(DeviceInfo.buildNumber))"
        let device = "\(DeviceInfo.modelName) · iOS \(DeviceInfo.systemVersion)"
        let subject = "OpenCode for iOS feedback"
        let body = "\n\n—\nApp \(version)\n\(device)"
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = "feedback@opencode.ai"
        components.queryItems = [
            URLQueryItem(name: "subject", value: subject),
            URLQueryItem(name: "body", value: body)
        ]
        guard let url = components.url else {
            app.toast("Couldn’t open Mail.")
            return
        }
        openURL(url) { accepted in
            if !accepted { app.toast("No mail app is set up on this device.") }
        }
    }
}
