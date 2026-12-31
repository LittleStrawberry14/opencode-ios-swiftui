import SwiftUI
import PhotosUI
import Speech
import AVFoundation

// MARK: - Dictation

/// Minimal on-device dictation: streams microphone audio to `SFSpeechRecognizer`
/// and replaces the composer text with the running transcript.
@MainActor
@Observable
final class DictationEngine {
    var isListening = false
    var error: String?
    var onText: ((String) -> Void)?

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: Locale.preferredLanguages.first ?? "en-US"))
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var baseText = ""

    func toggle(existing: String) {
        if isListening { stop() } else { start(existing: existing) }
    }

    private func start(existing: String) {
        error = nil
        SFSpeechRecognizer.requestAuthorization { status in
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                guard status == .authorized else {
                    self.error = "Speech recognition isn’t allowed. Enable it in Settings."
                    return
                }
                AVAudioApplication.requestRecordPermission { granted in
                    DispatchQueue.main.async {
                        if granted { self.begin(existing: existing) }
                        else { self.error = "Microphone access is off. Enable it in Settings." }
                    }
                }
            }
        }
    }

    private func begin(existing: String) {
        guard let recognizer, recognizer.isAvailable else {
            error = "Dictation isn’t available right now."
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            self.request = request
            baseText = existing

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            input.removeTap(onBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                request.append(buffer)
            }
            engine.prepare()
            try engine.start()
            isListening = true

            task = recognizer.recognitionTask(with: request) { [weak self] result, recognitionError in
                DispatchQueue.main.async {
                    guard let self else { return }
                    if let result {
                        let spoken = result.bestTranscription.formattedString
                        let combined = self.baseText.isEmpty ? spoken : self.baseText + " " + spoken
                        self.onText?(combined)
                    }
                    if recognitionError != nil || (result?.isFinal ?? false) {
                        self.stop()
                    }
                }
            }
        } catch {
            self.error = "Couldn’t start dictation: \(error.localizedDescription)"
            stop()
        }
    }

    func stop() {
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        task = nil
        request = nil
        isListening = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

// MARK: - Composer

struct ComposerView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Binding var showModelPicker: Bool

    @State private var dictation = DictationEngine()
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var showPhotoPicker = false
    @FocusState private var focused: Bool

    private var canSend: Bool {
        !app.draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !app.draftAttachments.isEmpty
    }

    var body: some View {
        @Bindable var app = app
        VStack(spacing: 8) {
            if let error = dictation.error {
                HStack(spacing: 6) {
                    Image(systemName: "mic.slash.fill").font(.system(size: 11))
                    Text(error).font(.system(size: 12))
                    Spacer()
                    Button("Dismiss") { dictation.error = nil }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.accent)
                }
                .foregroundStyle(palette.warning)
                .padding(.horizontal, 16)
            }

            VStack(alignment: .leading, spacing: 9) {
                topRow
                if app.isExperimentOn("composer.attachmentShelf"), !app.draftAttachments.isEmpty {
                    attachmentShelf
                }
                inputRow
                if app.isStreaming || app.isSending { statusRow }
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(palette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(focused ? palette.accent.opacity(0.55) : palette.border.opacity(0.6), lineWidth: 0.8)
            )
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
        }
        .background(
            LinearGradient(colors: [palette.background.opacity(0), palette.background], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .bottom)
        )
        .onAppear {
            dictation.onText = { text in
                app.draftText = text
            }
        }
        .photosPicker(isPresented: $showPhotoPicker, selection: $photoItems, maxSelectionCount: 4, matching: .images)
        .onChange(of: photoItems) { _, items in
            guard !items.isEmpty else { return }
            Task { await loadPhotos(items) }
        }
    }

    // MARK: Rows

    private var topRow: some View {
        HStack(spacing: 7) {
            Button {
                Haptics.tap()
                showModelPicker = true
            } label: {
                Chip(
                    text: app.currentModel?.name ?? "Choose Model",
                    icon: "cpu",
                    tint: app.currentModel == nil ? palette.secondary : palette.text
                )
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel("Model: \(app.currentModel?.name ?? "none selected")")

            if app.agentSelection {
                Menu {
                    ForEach(app.agents) { agent in
                        Button {
                            Task { await app.chooseAgent(agent.name) }
                        } label: {
                            if agent.name == app.activeAgentName {
                                Label(agent.name, systemImage: "checkmark")
                            } else {
                                Text(agent.name)
                            }
                        }
                    }
                    if app.agents.isEmpty {
                        Text("No agents reported by the server")
                    }
                } label: {
                    Chip(text: app.activeAgentName, icon: "person.crop.circle", tint: palette.accent)
                }
                .accessibilityLabel("Agent: \(app.activeAgentName)")
            }

            Spacer(minLength: 4)

            if app.isStreaming {
                Button {
                    Task { await app.stop() }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "stop.fill").font(.system(size: 9, weight: .bold))
                        Text("Stop").font(.system(size: 12, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(palette.danger)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(palette.danger.opacity(0.14)))
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Stop the run")
            }
        }
        .padding(.horizontal, 2)
    }

    private var attachmentShelf: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(app.draftAttachments) { attachment in
                    ZStack(alignment: .topTrailing) {
                        if let image = UIImage(data: attachment.data) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 58, height: 58)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        } else {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(palette.elevated)
                                .frame(width: 58, height: 58)
                                .overlay(Image(systemName: "photo").foregroundStyle(palette.secondary))
                        }
                        Button {
                            app.draftAttachments.removeAll { $0.id == attachment.id }
                            Haptics.tap()
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 17))
                                .foregroundStyle(.white, Color.black.opacity(0.7))
                        }
                        .offset(x: 6, y: -6)
                        .accessibilityLabel("Remove \(attachment.name)")
                    }
                    .padding(.top, 6)
                    .padding(.trailing, 6)
                }
            }
            .padding(.horizontal, 2)
        }
        .frame(height: 64)
    }

    private var inputRow: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Menu {
                Button {
                    showPhotoPicker = true
                } label: { Label("Photos", systemImage: "photo.on.rectangle") }
                Button {
                    pasteImage()
                } label: { Label("Paste Image", systemImage: "doc.on.clipboard") }
                if !app.draftAttachments.isEmpty {
                    Divider()
                    Button(role: .destructive) {
                        app.draftAttachments = []
                    } label: { Label("Remove Attachments", systemImage: "trash") }
                }
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(palette.text)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(palette.elevated))
                    .overlay(Circle().strokeBorder(palette.border.opacity(0.6), lineWidth: 0.6))
            }
            .accessibilityLabel("Add Attachment")

            TextField("Message OpenCode…", text: Binding(get: { app.draftText }, set: { app.draftText = $0 }), axis: .vertical)
                .font(.system(size: 16))
                .foregroundStyle(palette.text)
                .lineLimit(1...6)
                .focused($focused)
                .padding(.vertical, 8)
                .padding(.horizontal, 4)
                .disabled(!app.conn.isConnected)

            Button {
                Haptics.tap()
                dictation.toggle(existing: app.draftText)
            } label: {
                Image(systemName: dictation.isListening ? "mic.fill" : "mic")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(dictation.isListening ? palette.accent : palette.secondary)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(dictation.isListening ? palette.accent.opacity(0.16) : Color.clear))
            }
            .accessibilityLabel(dictation.isListening ? "Stop Dictation" : "Dictate")

            sendButton
        }
        .padding(.horizontal, 2)
    }

    @ViewBuilder private var sendButton: some View {
        if app.isStreaming {
            Button {
                Task { await app.stop() }
            } label: {
                Image(systemName: "stop.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(palette.danger))
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel("Stop")
        } else {
            Button {
                Task { await app.send() }
            } label: {
                ZStack {
                    Circle().fill(canSend ? palette.accent : palette.elevated)
                    if app.isSending {
                        ProgressView().controlSize(.mini).tint(.black)
                    } else {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(canSend ? Color.black.opacity(0.85) : palette.tertiary)
                    }
                }
                .frame(width: 36, height: 36)
            }
            .buttonStyle(PressableStyle())
            .disabled(!canSend || app.isSending || !app.conn.isConnected)
            .accessibilityLabel("Send")
        }
    }

    private var statusRow: some View {
        HStack(spacing: 6) {
            if app.isSending {
                ProgressView().controlSize(.mini).tint(palette.accent)
                Text("Sending…")
            } else {
                Image(systemName: "waveform").font(.system(size: 12)).foregroundStyle(palette.accent)
                Text("OpenCode is working — you can keep typing your next message.")
            }
            Spacer(minLength: 0)
        }
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(palette.tertiary)
        .padding(.horizontal, 4)
    }

    // MARK: Actions

    private func pasteImage() {
        guard let image = UIPasteboard.general.image, let data = image.jpegData(compressionQuality: 0.82) else {
            app.toast("There’s no image on the clipboard.")
            return
        }
        app.draftAttachments.append(PendingAttachment(name: "pasted-image.jpg", data: downsized(data)))
        Haptics.tap()
    }

    private func loadPhotos(_ items: [PhotosPickerItem]) async {
        var loaded = 0
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data),
               let jpeg = image.jpegData(compressionQuality: 0.82) {
                loaded += 1
                app.draftAttachments.append(PendingAttachment(name: "photo-\(app.draftAttachments.count + 1).jpg", data: downsized(jpeg)))
            }
        }
        photoItems = []
        if loaded > 0 { Haptics.tap() }
        else { app.toast("Couldn’t load those photos.") }
    }

    /// Caps the longest side at 2048 px, like the reference client's outbound images.
    private func downsized(_ data: Data) -> Data {
        guard let image = UIImage(data: data) else { return data }
        let longest = max(image.size.width, image.size.height)
        guard longest > 2048 else { return data }
        let scale = 2048 / longest
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let rendered = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return rendered.jpegData(compressionQuality: 0.82) ?? data
    }
}

// MARK: - Model picker

struct ModelPickerView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var grouped: [(provider: String, models: [ModelInfo])] {
        let filtered = query.trimmingCharacters(in: .whitespaces).isEmpty
            ? app.models
            : app.models.filter { $0.name.lowercased().contains(query.lowercased()) || $0.providerName.lowercased().contains(query.lowercased()) }
        let dictionary = Dictionary(grouping: filtered, by: \.providerName)
        return dictionary.keys.sorted().map { ($0, dictionary[$0] ?? []) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(palette.tertiary)
                        TextField("Search models", text: $query)
                            .font(.system(size: 15))
                            .foregroundStyle(palette.text)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                        if !query.isEmpty {
                            Button { query = "" } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(palette.tertiary)
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(palette.surface))
                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(palette.border.opacity(0.5), lineWidth: 0.6))

                    if app.models.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "cpu").font(.system(size: 26, weight: .light)).foregroundStyle(palette.tertiary)
                            Text("No models reported")
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundStyle(palette.secondary)
                            Text("Add a provider in OpenCode on your computer and its enabled models will show up here.")
                                .font(.system(size: 13))
                                .foregroundStyle(palette.tertiary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 36)
                    } else if grouped.isEmpty {
                        Text("No models match “\(query)”.")
                            .font(.system(size: 14))
                            .foregroundStyle(palette.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 30)
                    } else {
                        ForEach(grouped, id: \.provider) { group in
                            SettingsGroup(title: group.provider) {
                                ForEach(Array(group.models.enumerated()), id: \.element.id) { index, model in
                                    modelRow(model)
                                    if index < group.models.count - 1 { RowDivider() }
                                }
                            }
                        }
                    }

                    if app.agentSelection && !app.agents.isEmpty {
                        SettingsGroup(title: "Agent", footer: "Agent Selection is on in Settings › Sessions, so the active agent shows in the composer.") {
                            ForEach(Array(app.agents.enumerated()), id: \.element.id) { index, agent in
                                Button {
                                    Task { await app.chooseAgent(agent.name) }
                                } label: {
                                    HStack(spacing: 10) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(agent.name).font(.system(size: 15, weight: .medium)).foregroundStyle(palette.text)
                                            if let description = agent.description, !description.isEmpty {
                                                Text(description).font(.system(size: 12)).foregroundStyle(palette.tertiary).lineLimit(2)
                                            }
                                        }
                                        Spacer()
                                        if agent.name == app.activeAgentName {
                                            Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(palette.accent)
                                        }
                                    }
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 11)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                if index < app.agents.count - 1 { RowDivider() }
                            }
                        }
                    }
                }
                .padding(18)
            }
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("Model")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func modelRow(_ model: ModelInfo) -> some View {
        let isSelected = app.currentModel?.id == model.id
        return Button {
            Task { await app.chooseModel(model) }
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.name)
                        .font(.system(size: 15, weight: isSelected ? .semibold : .regular))
                        .foregroundStyle(palette.text)
                        .lineLimit(1)
                    HStack(spacing: 6) {
                        if model.status.lowercased() != "stable" && !model.status.isEmpty {
                            Text(model.status.lowercased())
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(palette.warning)
                                .padding(.horizontal, 5).padding(.vertical, 1)
                                .background(Capsule().fill(palette.warning.opacity(0.14)))
                        }
                        if let context = model.contextLimit {
                            Text("\(context / 1000)K context").font(.system(size: 11)).foregroundStyle(palette.tertiary)
                        }
                        if model.inputs.contains("image") {
                            Label("Images", systemImage: "photo").font(.system(size: 10)).foregroundStyle(palette.tertiary)
                        }
                    }
                }
                Spacer(minLength: 4)
                if isSelected {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 17)).foregroundStyle(palette.accent)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
