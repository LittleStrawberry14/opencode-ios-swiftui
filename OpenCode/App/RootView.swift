import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.colorScheme) private var systemScheme

    var body: some View {
        let theme = app.activeTheme
        let scheme = app.colorSchemeOverride ?? systemScheme
        let palette = theme.palette(for: scheme)

        ZStack {
            palette.background.ignoresSafeArea()
            Group {
                if app.servers.isEmpty {
                    OnboardingView()
                } else {
                    MainView()
                }
            }
        }
        .environment(\.theme, theme)
        .environment(\.palette, palette)
        .preferredColorScheme(app.colorSchemeOverride)
        .tint(palette.accent)
        .task { await app.boot() }
        .overlay(alignment: .bottom) {
            if let toast = app.toastMessage {
                ToastView(message: toast)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
        .animation(.spring(response: 0.36, dampingFraction: 0.82), value: app.toastMessage)
    }
}

/// The root once at least one server is saved: connection phases, the session
/// screen, the drawer, and Settings as a full-screen push over everything.
struct MainView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    private var hasHomeContent: Bool {
        app.currentSessionID != nil || !app.sessions.isEmpty || !app.transcript.isEmpty
    }

    var body: some View {
        @Bindable var app = app
        ZStack {
            if app.conn == .connecting && !hasHomeContent && app.info == nil {
                ConnectingView()
                    .transition(.opacity)
            } else if (app.conn == .offline || app.conn == .rejected) && !hasHomeContent && app.info == nil {
                ServerUnavailableView()
                    .transition(.opacity)
            } else {
                SessionScreen()
            }

            if app.isDrawerOpen {
                Color.black.opacity(0.5)
                    .ignoresSafeArea()
                    .onTapGesture { app.isDrawerOpen = false }
                    .transition(.opacity)
                    .zIndex(2)
                DrawerView()
                    .transition(.move(edge: .leading))
                    .zIndex(3)
            }

            if app.isSettingsOpen {
                SettingsContainerView()
                    .transition(.move(edge: .trailing))
                    .zIndex(5)
            }
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.88), value: app.isDrawerOpen)
        .animation(.spring(response: 0.44, dampingFraction: 0.9), value: app.isSettingsOpen)
        .animation(.easeInOut(duration: 0.25), value: app.conn)
        .sheet(isPresented: $app.isWhatsNewOpen) {
            WhatsNewView()
        }
    }
}

/// Shown on a cold launch while the saved server answers its first `/api/info`.
struct ConnectingView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @State private var breathe = false

    var body: some View {
        VStack(spacing: 22) {
            Spacer()
            ZStack {
                Circle()
                    .fill(palette.accent.opacity(0.12))
                    .frame(width: 150, height: 150)
                    .scaleEffect(breathe ? 1.12 : 0.94)
                OpenCodeMark(
                    color: palette.text,
                    coreColor: palette.secondary.opacity(0.7),
                    holeColor: palette.background
                )
                .frame(width: 74, height: 74)
            }
            .onAppear {
                withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { breathe = true }
            }
            VStack(spacing: 6) {
                Text("Connecting to \(app.activeServer?.friendlyName ?? "your server")…")
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .foregroundStyle(palette.text)
                    .multilineTextAlignment(.center)
                if let address = app.activeServer?.hostLabel {
                    Text(address)
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundStyle(palette.tertiary)
                }
            }
            Spacer()
            Button("Cancel") {
                app.disconnect()
                app.activeServerID = nil
            }
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(palette.secondary)
            .padding(.bottom, 28)
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Shown when the active server can't be reached and there is nothing cached
/// to show underneath.
struct ServerUnavailableView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @State private var showingServers = false

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: app.conn == .rejected ? "lock.trianglebadge.exclamationmark" : "wifi.exclamationmark")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(app.conn == .rejected ? palette.warning : palette.secondary)
            VStack(spacing: 8) {
                Text(app.conn == .rejected ? "Sign-in failed" : "Couldn’t connect to \(app.activeServer?.friendlyName ?? "your server")")
                    .font(.system(size: 21, weight: .semibold, design: .rounded))
                    .foregroundStyle(palette.text)
                    .multilineTextAlignment(.center)
                if let message = app.lastErrorMessage {
                    Text(message)
                        .font(.system(size: 14))
                        .foregroundStyle(palette.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let server = app.activeServer {
                    Text(server.routeLabel)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(palette.tertiary)
                        .padding(.top, 2)
                }
            }
            .padding(.horizontal, 30)

            VStack(spacing: 10) {
                if app.conn == .rejected {
                    Button {
                        showingServers = true
                    } label: {
                        Label("Edit Server…", systemImage: "pencil")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                } else {
                    Button {
                        app.retryConnection()
                    } label: {
                        Label("Try Again", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
                Button("Servers") {
                    showingServers = true
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.horizontal, 34)
            Spacer()
            if app.logs.first != nil {
                Text(app.logs.first?.message ?? "")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(palette.tertiary)
                    .lineLimit(2)
                    .padding(.horizontal, 28)
                    .padding(.bottom, 20)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(isPresented: $showingServers) {
            ServersView(showAddServer: true)
        }
    }
}
