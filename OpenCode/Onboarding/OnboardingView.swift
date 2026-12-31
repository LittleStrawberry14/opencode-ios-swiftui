import SwiftUI

enum FieldMood: Equatable {
    case idle
    case listening
    case pairing
    case connected
    case failed
}

/// The animated field around the mark: a ring of needles that breathes while
/// idle, tightens while pairing, and settles when connected. Drawn with
/// Canvas + TimelineView so it runs on iOS 18 without any newer APIs.
struct ResonanceField: View {
    var mood: FieldMood
    @Environment(\.palette) private var palette

    private var tint: Color {
        switch mood {
        case .idle, .listening: return palette.secondary
        case .pairing: return palette.accent
        case .connected: return palette.success
        case .failed: return palette.danger
        }
    }

    private var speed: Double {
        switch mood {
        case .idle: return 0.35
        case .listening: return 0.7
        case .pairing: return 2.3
        case .connected: return 1.2
        case .failed: return 0.25
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let base = min(size.width, size.height)
                let count = 84
                let inner = base * 0.29
                let t = time * speed

                // Soft halo behind the mark.
                let halo = CGRect(x: center.x - base * 0.27, y: center.y - base * 0.27, width: base * 0.54, height: base * 0.54)
                context.fill(Path(ellipseIn: halo), with: .radialGradient(
                    Gradient(colors: [tint.opacity(mood == .idle ? 0.08 : 0.2), tint.opacity(0)]),
                    center: center, startRadius: 0, endRadius: base * 0.3
                ))

                for index in 0..<count {
                    let angle = (Double(index) / Double(count)) * Double.pi * 2
                    let wave = 0.5 + 0.5 * sin(angle * 7 + t)
                    let secondary = 0.5 + 0.5 * cos(angle * 3 - t * 0.6)
                    var length: CGFloat
                    switch mood {
                    case .pairing:
                        length = base * (0.05 + 0.11 * wave)
                    case .connected:
                        length = base * (0.035 + 0.03 * wave)
                    case .failed:
                        length = base * (0.02 + 0.05 * (1 - wave))
                    default:
                        length = base * (0.04 + 0.07 * wave * (0.6 + 0.4 * secondary))
                    }
                    let r0 = inner + base * 0.025 * secondary
                    let r1 = r0 + length
                    var path = Path()
                    path.move(to: CGPoint(x: center.x + cos(angle) * r0, y: center.y + sin(angle) * r0))
                    path.addLine(to: CGPoint(x: center.x + cos(angle) * r1, y: center.y + sin(angle) * r1))
                    let emphasis = CGFloat(mood == .pairing ? 0.9 : (0.45 + 0.35 * wave))
                    context.stroke(
                        path,
                        with: .color(tint.opacity(Double(emphasis))),
                        style: StrokeStyle(lineWidth: max(1.1, base * 0.004), lineCap: .round)
                    )
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// First run: pair with the computer running OpenCode, scan its QR code, or
/// add a server address by hand.
struct OnboardingView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.openURL) private var openURL

    enum Phase: Equatable {
        case idle
        case scanning
        case pairing
        case failed(String)
    }

    @State private var phase: Phase = .idle
    @State private var showScanner = false
    @State private var showManual = false
    @State private var showHelp = false
    @State private var showSteps = false
    @State private var cliStep = 0
    @State private var pendingLink: PairingLink?
    @State private var askPairLink: PairingLink?

    private var mood: FieldMood {
        switch phase {
        case .idle: return .idle
        case .scanning: return .listening
        case .pairing: return .pairing
        case .failed: return .failed
        }
    }

    var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer(minLength: 12)

                ZStack {
                    ResonanceField(mood: mood)
                    OpenCodeMark(
                        color: palette.text,
                        coreColor: palette.secondary.opacity(0.75),
                        holeColor: palette.background
                    )
                    .frame(width: 62, height: 62)
                }
                .frame(height: 290)
                .padding(.horizontal, 8)

                pageContent
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.horizontal, 28)

                Spacer(minLength: 12)
            }
        }
        .sheet(isPresented: $showScanner) {
            ScanSheet { value in
                showScanner = false
                handleScanned(value)
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.hidden)
        }
        .sheet(isPresented: $showManual) {
            NavigationStack {
                ServerFormView(title: "Add Server Manually", onDone: { showManual = false })
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { showManual = false }
                        }
                    }
            }
            .presentationDetents([.large])
        }
        .sheet(isPresented: $showHelp) {
            PairingHelpSheet()
        }
        .sheet(isPresented: $showSteps) {
            PairingStepsSheet()
        }
        .onChange(of: app.pendingPairingLink) { _, link in
            guard let link else { return }
            askPairLink = link
            app.pendingPairingLink = nil
        }
        .alert(
            "Pair with \(askPairLink?.name ?? "this computer")?",
            isPresented: Binding(get: { askPairLink != nil }, set: { if !$0 { askPairLink = nil } })
        ) {
            Button("Cancel", role: .cancel) { askPairLink = nil }
            Button("Pair") {
                if let link = askPairLink { askPairLink = nil; startPairing(link) }
            }
        } message: {
            Text("OpenCode will connect to the server at \(askPairLink?.origins.first ?? "the address in the link") and use its pairing code once.")
        }
    }

    // MARK: Pages

    @ViewBuilder private var pageContent: some View {
        switch phase {
        case .idle:
            idleContent
        case .scanning:
            VStack(spacing: 10) {
                Text("Scan the code on your computer")
                    .font(.system(size: 20, weight: .semibold, design: .rounded))
                    .foregroundStyle(palette.text)
                Text("Point the camera at the QR code shown by OpenCode Desktop, or run “opencode pair --remote” in a terminal.")
                    .font(.system(size: 14))
                    .foregroundStyle(palette.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Open Scanner") { showScanner = true }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, 8)
                Button("Cancel") { phase = .idle }
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(palette.secondary)
                    .padding(.top, 4)
            }
        case .pairing:
            VStack(spacing: 10) {
                ProgressView().tint(palette.accent)
                Text("Pairing…")
                    .font(.system(size: 21, weight: .semibold, design: .rounded))
                    .foregroundStyle(palette.text)
                Text("Waiting for your computer to accept this device.")
                    .font(.system(size: 14))
                    .foregroundStyle(palette.secondary)
                    .multilineTextAlignment(.center)
                Button("Cancel") { phase = .idle }
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(palette.secondary)
                    .padding(.top, 6)
            }
        case .failed(let message):
            VStack(spacing: 10) {
                Text("Couldn’t Pair")
                    .font(.system(size: 21, weight: .semibold, design: .rounded))
                    .foregroundStyle(palette.text)
                Text(message)
                    .font(.system(size: 14))
                    .foregroundStyle(palette.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
                HStack(spacing: 10) {
                    Button("Try Again") {
                        phase = .idle
                        showScanner = true
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    Button("Cancel") { phase = .idle }
                        .buttonStyle(SecondaryButtonStyle())
                }
                .padding(.top, 8)
            }
        }
    }

    private var idleContent: some View {
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                Text("OpenCode")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .tracking(2.6)
                    .foregroundStyle(palette.accent)
                Text("Pair with your computer")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.text)
                    .multilineTextAlignment(.center)
                Text("Connect this iPhone to the OpenCode server running on your machine to start and follow sessions from anywhere on your network.")
                    .font(.system(size: 14))
                    .foregroundStyle(palette.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }

            VStack(spacing: 10) {
                Button {
                    Haptics.tap()
                    phase = .scanning
                    showScanner = true
                } label: {
                    Label("Scan Code", systemImage: "qrcode.viewfinder")
                }
                .buttonStyle(PrimaryButtonStyle())

                Button {
                    Haptics.tap()
                    showManual = true
                } label: {
                    Label("Add Server Manually", systemImage: "keyboard")
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.top, 4)

            HStack(spacing: 18) {
                Button("Paste Link") { pasteLink() }
                Button("Don’t have OpenCode yet?") { showHelp = true }
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(palette.secondary)
            .padding(.top, 2)
        }
    }

    // MARK: Actions

    private func pasteLink() {
        guard let value = UIPasteboard.general.string, !value.isEmpty else {
            phase = .failed("The clipboard is empty. Copy the pairing link from your computer first.")
            return
        }
        handleScanned(value)
    }

    private func handleScanned(_ value: String) {
        guard let link = PairingLink.parse(value) else {
            if let url = URL(string: value), url.scheme?.hasPrefix("http") == true {
                phase = .failed("That link isn’t an OpenCode pairing link. Use the QR code or the link from “opencode pair --remote”.")
            } else {
                phase = .failed("That code isn’t an OpenCode pairing link.")
            }
            Haptics.error()
            return
        }
        startPairing(link)
    }

    private func startPairing(_ link: PairingLink) {
        pendingLink = link
        phase = .pairing
        Task {
            do {
                try await app.pair(link: link)
            } catch {
                let message = (error as? APIError)?.message ?? error.localizedDescription
                phase = .failed(message)
                Haptics.error()
            }
        }
    }
}

// MARK: - Help sheets

struct PairingHelpSheet: View {
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("OpenCode runs on your computer and this app connects to it over your local network or a tailnet.")
                        .font(.system(size: 15))
                        .foregroundStyle(palette.secondary)
                    helpRow(icon: "desktopcomputer", title: "OpenCode Desktop", detail: "Open Settings › Pairing and show the QR code.")
                    helpRow(icon: "terminal", title: "Terminal", detail: "Run “opencode pair --remote”. It copies a pairing link and prints a QR code.")
                    Button {
                        dismiss()
                        if let url = URL(string: "https://opencode.ai/docs") { openURL(url) }
                    } label: {
                        Label("OpenCode documentation", systemImage: "book")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
                .padding(20)
            }
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("Don’t have OpenCode yet?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func helpRow(icon: String, title: String, detail: String) -> some View {
        Panel {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(palette.accent)
                    .frame(width: 34, height: 34)
                    .background(RoundedRectangle(cornerRadius: 10).fill(palette.accent.opacity(0.14)))
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.system(size: 16, weight: .semibold)).foregroundStyle(palette.text)
                    Text(detail).font(.system(size: 13)).foregroundStyle(palette.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

struct PairingStepsSheet: View {
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false

    private let command = "opencode pair --remote"

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                Text("Pair from your computer")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.text)
                step(1, "Open OpenCode Desktop and go to Settings › Pairing.")
                step(2, "Or run this in a terminal where OpenCode is installed:")
                Button {
                    UIPasteboard.general.string = command
                    copied = true
                    Haptics.tap()
                } label: {
                    HStack {
                        Text(command)
                            .font(.system(size: 14, weight: .medium, design: .monospaced))
                            .foregroundStyle(palette.text)
                        Spacer()
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                            .foregroundStyle(copied ? palette.success : palette.secondary)
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 14).fill(palette.codeBackground))
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(palette.border.opacity(0.6), lineWidth: 0.6))
                }
                .buttonStyle(PressableStyle())
                step(3, "Come back here and tap Scan Code, or tap Paste Link.")
                Spacer()
            }
            .padding(22)
            .background(palette.background.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(.black.opacity(0.85))
                .frame(width: 24, height: 24)
                .background(Circle().fill(palette.accent))
            Text(text)
                .font(.system(size: 15))
                .foregroundStyle(palette.text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
