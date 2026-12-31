import SwiftUI
import AVFoundation

/// Camera preview that reports QR payloads. The session runs on a background
/// queue; the callback is delivered on the main actor.
struct QRScannerView: UIViewControllerRepresentable {
    var onCode: (String) -> Void
    var onFailure: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> ScannerViewController {
        let controller = ScannerViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: ScannerViewController, context: Context) {
        context.coordinator.parent = self
    }

    final class Coordinator: NSObject, AVCaptureMetadataOutputObjectsDelegate {
        var parent: QRScannerView
        private var delivered = false

        init(_ parent: QRScannerView) {
            self.parent = parent
        }

        func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
            guard !delivered else { return }
            guard let object = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
                  object.type == .qr, let value = object.stringValue, !value.isEmpty else { return }
            delivered = true
            let callback = parent.onCode
            DispatchQueue.main.async { callback(value) }
        }
    }
}

final class ScannerViewController: UIViewController {
    weak var delegate: AVCaptureMetadataOutputObjectsDelegate?
    private let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "ai.opencode.scanner")
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var configured = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        configureIfAuthorized()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if configured { queue.async { [session] in if !session.isRunning { session.startRunning() } } }
        else { configureIfAuthorized() }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if configured { queue.async { [session] in if session.isRunning { session.stopRunning() } } }
    }

    private func configureIfAuthorized() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configure()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    if granted { self?.configure() }
                }
            }
        default:
            break
        }
    }

    private func configure() {
        guard !configured, let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device) else { return }
        session.beginConfiguration()
        if session.canAddInput(input) { session.addInput(input) }
        let output = AVCaptureMetadataOutput()
        if session.canAddOutput(output) {
            session.addOutput(output)
            output.setMetadataObjectsDelegate(delegate, queue: .main)
            if output.availableMetadataObjectTypes.contains(.qr) {
                output.metadataObjectTypes = [.qr]
            }
        }
        session.commitConfiguration()
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        layer.frame = view.bounds
        view.layer.addSublayer(layer)
        previewLayer = layer
        configured = true
        queue.async { [session] in session.startRunning() }
    }
}

/// The sheet that presents the scanner with a viewfinder and fallbacks for
/// no camera or denied access.
struct ScanSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var onFound: (String) -> Void

    @State private var cameraStatus: AVAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
    @State private var hint: String?
    @State private var pastedText = ""

    private var hasCamera: Bool { AVCaptureDevice.default(for: .video) != nil }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if cameraStatus == .authorized && hasCamera {
                QRScannerView(
                    onCode: { value in onFound(value) },
                    onFailure: { _ in hint = "Couldn’t read that code. Try Paste Link instead." }
                )
                .ignoresSafeArea()
                viewfinder
            } else {
                fallback
            }
            VStack {
                header
                Spacer()
                footer
            }
            .padding(.horizontal, 20)
        }
        .onAppear { cameraStatus = AVCaptureDevice.authorizationStatus(for: .video) }
    }

    private var header: some View {
        HStack {
            Text("Scan Code")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
            Spacer()
            Button("Cancel") { dismiss() }
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(.white.opacity(0.85))
        }
        .padding(.top, 18)
    }

    private var viewfinder: some View {
        ZStack {
            Color.black.opacity(0.28).ignoresSafeArea()
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(Color.white.opacity(0.9), style: StrokeStyle(lineWidth: 2.5, dash: [26, 14]))
                .frame(width: 250, height: 250)
            if let hint {
                Text(hint)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(Color.black.opacity(0.6)))
                    .offset(y: 160)
            }
        }
        .allowsHitTesting(false)
    }

    private var fallback: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: cameraStatus == .denied || cameraStatus == .restricted ? "camera.fill" : "camera")
                .font(.system(size: 42, weight: .light))
                .foregroundStyle(.white.opacity(0.8))
            Text(cameraStatus == .denied || cameraStatus == .restricted ? "Camera Access Is Off" : "No Camera Available")
                .font(.system(size: 20, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
            Text(cameraStatus == .denied || cameraStatus == .restricted
                 ? "Allow camera access in Settings to scan the QR code from OpenCode Desktop or the CLI."
                 : "Paste the pairing link that OpenCode Desktop or “opencode pair --remote” copied.")
                .font(.system(size: 14))
                .foregroundStyle(.white.opacity(0.65))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
            Spacer()
        }
    }

    private var footer: some View {
        VStack(spacing: 12) {
            if cameraStatus == .denied || cameraStatus == .restricted {
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                } label: {
                    Label("Open Settings", systemImage: "gearshape")
                }
                .buttonStyle(PrimaryButtonStyle())
            }
            HStack(spacing: 10) {
                TextField("Paste a pairing link", text: $pastedText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.system(size: 15))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(Capsule().fill(Color.white.opacity(0.12)))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.2), lineWidth: 0.7))
                Button("Paste Link") {
                    if let value = UIPasteboard.general.string, !value.isEmpty {
                        onFound(value)
                    } else {
                        hint = "The clipboard is empty."
                    }
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Capsule().fill(Color.white.opacity(0.16)))
            }
            Text("Or run “opencode pair --remote” in your terminal and paste it here.")
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.55))
                .padding(.bottom, 18)
        }
    }
}


