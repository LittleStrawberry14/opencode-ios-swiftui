import SwiftUI
import UserNotifications
import UIKit

// MARK: - Voice

struct VoiceSettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        @Bindable var app = app
        ScrollView {
            VStack(spacing: 18) {
                SettingsGroup(
                    title: "Voice Calls",
                    footer: "Live voice calls aren’t included in this build. Everything on this page is saved on this iPhone so your choices carry over, but there is no call screen or audio pipeline behind them yet."
                ) {
                    SettingsToggleRow(
                        title: "Voice",
                        detail: "Turn on the voice call feature.",
                        isOn: $app.voiceEnabled
                    )
                }

                SettingsGroup(
                    title: "Engine & Provider",
                    footer: "Automatic uses the first engine your server reports as ready. Voice calls are not yet available in this build."
                ) {
                    SettingsMenuRow(
                        title: "Engine",
                        options: VoiceEngine.allCases,
                        label: \.label,
                        selection: $app.voiceEngine,
                        footer: app.voiceEngine.provider
                    )
                    RowDivider()
                    NavigationLink {
                        VoiceProviderView()
                    } label: {
                        NavRow(title: "Voice Provider", value: app.voiceProvider.label)
                    }
                    .buttonStyle(.plain)
                }
                .opacity(app.voiceEnabled ? 1 : 0.65)

                SettingsGroup(title: "Call Behavior") {
                    SettingsMenuRow(
                        title: "Voice",
                        options: CallVoice.allCases,
                        label: \.label,
                        selection: $app.callVoice,
                        footer: "The voice used for spoken replies during a call."
                    )
                    RowDivider()
                    SettingsToggleRow(
                        title: "Raise to Talk",
                        detail: "Hold the phone to your ear to start talking during a call.",
                        isOn: $app.raiseToTalk
                    )
                    RowDivider()
                    SettingsToggleRow(
                        title: "Call Sounds",
                        detail: "Play soft tones when a call connects and ends. Also respected by the Ambient Call Sounds experiment.",
                        isOn: $app.callSounds
                    )
                }
                .opacity(app.voiceEnabled ? 1 : 0.65)

                SettingsGroup(
                    title: "Voice Messages",
                    footer: "Dictation in the composer always inserts text in this build."
                ) {
                    SettingsToggleRow(
                        title: "Send Voice as Audio",
                        detail: "Record a voice clip and send it as an audio attachment instead of text.",
                        isOn: $app.sendVoiceAsAudio
                    )
                }

                SettingsGroup(title: "Call History") {
                    VStack(spacing: 8) {
                        Image(systemName: "phone.down")
                            .font(.system(size: 26, weight: .light))
                            .foregroundStyle(palette.tertiary)
                        Text("No calls yet")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(palette.secondary)
                        Text("Calls you make will appear here with their duration and a link to the transcript.")
                            .font(.system(size: 12))
                            .foregroundStyle(palette.tertiary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 18)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                }
            }
            .padding(18)
        }
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("Voice")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct VoiceProviderView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @State private var showOpenAI = false
    @State private var showXAI = false

    var body: some View {
        @Bindable var app = app
        ScrollView {
            VStack(spacing: 18) {
                SettingsGroup(title: "Provider", footer: app.voiceProvider.detail) {
                    SettingsMenuRow(
                        title: "Voice Provider",
                        options: VoiceProviderChoice.allCases,
                        label: \.label,
                        selection: $app.voiceProvider
                    )
                }

                SettingsGroup(
                    title: "OpenAI",
                    footer: "Used when the provider is Your OpenAI Account with the GPT-Live or Realtime engine. The key is stored in this app’s preferences on this iPhone."
                ) {
                    keyField("OpenAI API Key", text: $app.openAIKey, placeholder: "sk-…", revealed: $showOpenAI)
                }

                SettingsGroup(
                    title: "xAI",
                    footer: "Used by the Grok Live engine. Stored the same way as the OpenAI key."
                ) {
                    keyField("xAI API Key", text: $app.xAIKey, placeholder: "xai-…", revealed: $showXAI)
                }

                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 13))
                        .foregroundStyle(palette.tertiary)
                    Text("Keys are kept for the future call feature and are not used by chat or dictation. Clear a field to remove its key.")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.tertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 6)
            }
            .padding(18)
        }
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("Voice Provider")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func keyField(_ title: String, text: Binding<String>, placeholder: String, revealed: Binding<Bool>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .tracking(0.8)
                .foregroundStyle(palette.tertiary)
            HStack(spacing: 8) {
                Group {
                    if revealed.wrappedValue {
                        TextField(placeholder, text: text)
                    } else {
                        SecureField(placeholder, text: text)
                    }
                }
                .font(.system(size: 14, design: .monospaced))
                .foregroundStyle(palette.text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textContentType(.password)

                if !text.wrappedValue.isEmpty {
                    Button {
                        text.wrappedValue = ""
                        Haptics.tap()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(palette.tertiary)
                    }
                    .accessibilityLabel("Clear \(title)")
                }
                Button {
                    revealed.wrappedValue.toggle()
                } label: {
                    Image(systemName: revealed.wrappedValue ? "eye.slash" : "eye")
                        .foregroundStyle(palette.secondary)
                }
                .accessibilityLabel(revealed.wrappedValue ? "Hide \(title)" : "Show \(title)")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.elevated.opacity(0.6)))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(palette.border.opacity(0.5), lineWidth: 0.6))

            Text(text.wrappedValue.isEmpty ? "No key saved" : "Key saved on this iPhone")
                .font(.system(size: 11))
                .foregroundStyle(text.wrappedValue.isEmpty ? palette.tertiary : palette.success)
        }
        .padding(14)
    }
}

// MARK: - Notifications

struct NotificationsSettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.openURL) private var openURL

    @State private var status: UNAuthorizationStatus = .notDetermined
    @State private var requesting = false

    var body: some View {
        @Bindable var app = app
        ScrollView {
            VStack(spacing: 18) {
                SettingsGroup(
                    title: "System Notifications",
                    footer: "This build doesn’t register for remote push notifications. The system permission below is requested so alerts can be scheduled on this device by future updates; until then nothing is delivered while the app is closed."
                ) {
                    HStack(spacing: 12) {
                        Image(systemName: statusIcon)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(statusColor)
                            .frame(width: 30, height: 30)
                            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(statusColor.opacity(0.14)))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Notifications")
                                .font(.system(size: 16))
                                .foregroundStyle(palette.text)
                            Text(statusLabel)
                                .font(.system(size: 12))
                                .foregroundStyle(palette.secondary)
                        }
                        Spacer(minLength: 8)
                        switch status {
                        case .notDetermined:
                            Button {
                                requestPermission()
                            } label: {
                                if requesting {
                                    ProgressView().controlSize(.mini).tint(palette.accent)
                                } else {
                                    Text("Enable").font(.system(size: 14, weight: .semibold)).foregroundStyle(palette.accent)
                                }
                            }
                            .disabled(requesting)
                        case .denied:
                            Button("System Settings") {
                                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                            }
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(palette.accent)
                        default:
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 17))
                                .foregroundStyle(palette.success)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                }

                SettingsGroup(
                    title: "In-App Notices",
                    footer: "Needs Input flags sessions that are waiting on a question or approval. All Activity also flags sessions that finished while you were looking elsewhere. Off turns both off."
                ) {
                    SettingsMenuRow(
                        title: "In-App Notices",
                        options: InAppNotices.allCases,
                        label: \.label,
                        selection: $app.inAppNotices
                    )
                }

                SettingsGroup(
                    title: "Notify Plugin",
                    footer: "The server-side notify plugin lets OpenCode send alerts when a run finishes. This checks whether your active server lists a notify or notification plugin. It does not install anything on the server."
                ) {
                    HStack(spacing: 12) {
                        Image(systemName: pluginIcon)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(pluginColor)
                            .frame(width: 30, height: 30)
                            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(pluginColor.opacity(0.14)))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Notify Plugin")
                                .font(.system(size: 16))
                                .foregroundStyle(palette.text)
                            Text(pluginLabel)
                                .font(.system(size: 12))
                                .foregroundStyle(palette.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 8)
                        Button {
                            Task { await app.checkNotifyPlugin() }
                        } label: {
                            if !app.pluginChecked && app.conn == .connected {
                                ProgressView().controlSize(.mini).tint(palette.accent)
                            } else {
                                Text("Check").font(.system(size: 14, weight: .semibold)).foregroundStyle(palette.accent)
                            }
                        }
                        .disabled(app.conn != .connected)
                        .opacity(app.conn == .connected ? 1 : 0.5)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                }

                Text("Push delivery while the app is closed, notification actions like Reply or Approve, and Live Activity progress are not part of this build.")
                    .font(.system(size: 12))
                    .foregroundStyle(palette.tertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 6)
            }
            .padding(18)
        }
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .task { await refreshStatus() }
    }

    private var statusLabel: String {
        switch status {
        case .notDetermined: return "Not requested yet"
        case .denied: return "Turned off for OpenCode in iOS Settings"
        case .authorized: return "Allowed on this device"
        case .provisional: return "Quiet delivery allowed"
        case .ephemeral: return "Allowed temporarily"
        @unknown default: return "Unknown"
        }
    }

    private var statusIcon: String {
        switch status {
        case .authorized, .provisional, .ephemeral: return "bell.badge.fill"
        case .denied: return "bell.slash.fill"
        default: return "bell.fill"
        }
    }

    private var statusColor: Color {
        switch status {
        case .authorized, .provisional, .ephemeral: return palette.success
        case .denied: return palette.warning
        default: return palette.secondary
        }
    }

    private var pluginLabel: String {
        if app.conn != .connected { return "Connect to a server to check" }
        if !app.pluginChecked { return "Not checked yet" }
        if app.notifyPluginReady { return "Detected on \(app.activeServer?.friendlyName ?? "server")" }
        return "Not found on \(app.activeServer?.friendlyName ?? "server")"
    }

    private var pluginIcon: String {
        if app.conn != .connected || !app.pluginChecked { return "puzzlepiece.extension" }
        return app.notifyPluginReady ? "puzzlepiece.extension.fill" : "puzzlepiece.extension"
    }

    private var pluginColor: Color {
        if app.conn != .connected || !app.pluginChecked { return palette.secondary }
        return app.notifyPluginReady ? palette.success : palette.tertiary
    }

    private func refreshStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        status = settings.authorizationStatus
    }

    private func requestPermission() {
        requesting = true
        Task {
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])
            await refreshStatus()
            requesting = false
            if status == .authorized || status == .provisional {
                app.toast("Notifications allowed. Remote push isn’t active in this build.")
            }
        }
    }
}
