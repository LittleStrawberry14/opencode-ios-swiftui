import SwiftUI

// MARK: - Add / Edit server form

struct ServerFormView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss

    var title: String = "Add Server"
    var existing: ServerConfig?
    var onDone: () -> Void

    @State private var address = ""
    @State private var name = ""
    @State private var password = ""
    @State private var headersText = ""
    @State private var showHeaders = false
    @State private var showPassword = false
    @State private var busy = false
    @State private var error: String?
    @State private var initialized = false

    private var editing: Bool { existing != nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 7) {
                    fieldLabel("Address")
                    TextField("192.168.1.20:4096 or https://my-mac.ts.net", text: $address)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .font(.system(size: 16, design: .monospaced))
                        .foregroundStyle(palette.text)
                        .padding(13)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(palette.surface))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(palette.border.opacity(0.5), lineWidth: 0.6))
                    Text("Use the address OpenCode prints when it starts. Local (http) and tailnet addresses both work.")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.tertiary)
                }

                VStack(alignment: .leading, spacing: 7) {
                    fieldLabel("Name (optional)")
                    TextField(editing ? existing?.friendlyName ?? "My Mac" : "My Mac", text: $name)
                        .autocorrectionDisabled()
                        .font(.system(size: 16))
                        .foregroundStyle(palette.text)
                        .padding(13)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(palette.surface))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(palette.border.opacity(0.5), lineWidth: 0.6))
                }

                VStack(alignment: .leading, spacing: 7) {
                    fieldLabel("Password (optional)")
                    HStack {
                        Group {
                            if showPassword {
                                TextField("Server password", text: $password)
                            } else {
                                SecureField("Server password", text: $password)
                            }
                        }
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.system(size: 16))
                        .foregroundStyle(palette.text)
                        Button {
                            showPassword.toggle()
                        } label: {
                            Image(systemName: showPassword ? "eye.slash" : "eye")
                                .foregroundStyle(palette.secondary)
                        }
                        .accessibilityLabel(showPassword ? "Hide password" : "Show password")
                    }
                    .padding(13)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(palette.surface))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(palette.border.opacity(0.5), lineWidth: 0.6))
                }

                VStack(alignment: .leading, spacing: 7) {
                    Toggle(isOn: $showHeaders.animation(.easeInOut(duration: 0.2))) {
                        fieldLabel("Custom headers")
                    }
                    .tint(palette.accent)
                    if showHeaders {
                        TextEditor(text: $headersText)
                            .font(.system(size: 14, design: .monospaced))
                            .foregroundStyle(palette.text)
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 88)
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(palette.surface))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(palette.border.opacity(0.5), lineWidth: 0.6))
                        Text("One per line, like “CF-Access-Client-Id: …”. Sent with every request to this server.")
                            .font(.system(size: 12))
                            .foregroundStyle(palette.tertiary)
                    }
                }

                if let error {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(palette.warning)
                        Text(error)
                            .font(.system(size: 13))
                            .foregroundStyle(palette.text)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 12).fill(palette.warning.opacity(0.12)))
                }

                Button {
                    submit()
                } label: {
                    HStack(spacing: 8) {
                        if busy { ProgressView().tint(.black) }
                        Text(busy ? "Connecting…" : (editing ? "Save Changes" : "Connect"))
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(busy || address.trimmingCharacters(in: .whitespaces).isEmpty)
                .opacity(address.trimmingCharacters(in: .whitespaces).isEmpty ? 0.5 : 1)
                .padding(.top, 4)
            }
            .padding(20)
        }
        .background(palette.background.ignoresSafeArea())
        .scrollDismissesKeyboard(.interactively)
        .onAppear(perform: loadExisting)
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .tracking(0.6)
            .foregroundStyle(palette.secondary)
    }

    private func loadExisting() {
        guard !initialized else { return }
        initialized = true
        guard let existing else { return }
        address = existing.urlString
        name = existing.name
        password = existing.password
        headersText = existing.customHeaders.keys.sorted().map { "\($0): \(existing.customHeaders[$0] ?? "")" }.joined(separator: "\n")
        showHeaders = !existing.customHeaders.isEmpty
    }

    private func parsedHeaders() -> [String: String] {
        var result: [String: String] = [:]
        for line in headersText.split(whereSeparator: \.isNewline) {
            let parts = line.split(separator: ":", maxSplits: 1)
            guard parts.count == 2 else { continue }
            let key = parts[0].trimmingCharacters(in: .whitespaces)
            let value = parts[1].trimmingCharacters(in: .whitespaces)
            if !key.isEmpty { result[key] = value }
        }
        return result
    }

    private func submit() {
        error = nil
        guard let normalized = ServerConfig.normalize(address) else {
            error = "That address isn’t valid. Try “192.168.1.20:4096” or “https://my-mac.example.com”."
            Haptics.error()
            return
        }
        busy = true
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let headers = parsedHeaders()

        if var server = existing {
            let changedRoute = server.origin != normalized || server.password != password || server.customHeaders != headers
            server.urlString = normalized
            server.name = trimmedName
            server.password = password
            server.customHeaders = headers
            app.updateServer(server)
            busy = false
            onDone()
            if changedRoute, app.activeServerID == server.id {
                Task { await app.connect(to: server) }
            }
            return
        }

        Task {
            do {
                try await app.addAndConnect(urlString: normalized, name: trimmedName, password: password, headers: headers)
                busy = false
                onDone()
            } catch {
                busy = false
                self.error = (error as? APIError)?.message ?? error.localizedDescription
                Haptics.error()
            }
        }
    }
}

// MARK: - Servers list

struct ServersView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss

    var showAddServer: Bool = false

    @State private var editing: ServerConfig?
    @State private var showAdd = false
    @State private var showScan = false
    @State private var renaming: ServerConfig?
    @State private var renameText = ""
    @State private var removing: ServerConfig?
    @State private var pairError: String?
    @State private var pairing = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    SettingsGroup(footer: "The current server stays connected while you manage the others. Removing a server forgets its saved password and custom headers.") {
                        ForEach(Array(app.servers.enumerated()), id: \.element.id) { index, server in
                            serverRow(server)
                            if index < app.servers.count - 1 { RowDivider() }
                        }
                    }

                    VStack(spacing: 10) {
                        Button {
                            showAdd = true
                        } label: {
                            Label("Add Server by Address", systemImage: "plus")
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        Button {
                            showScan = true
                        } label: {
                            Label("Scan Pairing Code", systemImage: "qrcode.viewfinder")
                        }
                        .buttonStyle(SecondaryButtonStyle())
                    }

                    if let pairError {
                        Text(pairError)
                            .font(.system(size: 13))
                            .foregroundStyle(palette.danger)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if pairing {
                        HStack(spacing: 8) {
                            ProgressView().tint(palette.accent)
                            Text("Pairing…").font(.system(size: 14)).foregroundStyle(palette.secondary)
                        }
                    }
                }
                .padding(18)
            }
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("Servers")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .sheet(isPresented: $showAdd) {
                NavigationStack {
                    ServerFormView(title: "Add Server", onDone: { showAdd = false })
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAdd = false } }
                        }
                }
            }
            .sheet(isPresented: $showScan) {
                ScanSheet { value in
                    showScan = false
                    pair(scanned: value)
                }
            }
            .sheet(item: $editing) { server in
                NavigationStack {
                    ServerFormView(title: "Edit Server", existing: server, onDone: { editing = nil })
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { editing = nil } }
                        }
                }
            }
            .alert("Rename Server", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
                TextField("Server name", text: $renameText)
                Button("Cancel", role: .cancel) { renaming = nil }
                Button("Save") {
                    if var server = renaming {
                        server.name = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
                        app.updateServer(server)
                    }
                    renaming = nil
                }
            }
            .confirmationDialog(
                "Remove \(removing?.friendlyName ?? "server")?",
                isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                titleVisibility: .visible
            ) {
                Button("Remove Server", role: .destructive) {
                    if let server = removing { app.removeServer(server) }
                    removing = nil
                }
                Button("Cancel", role: .cancel) { removing = nil }
            } message: {
                Text("Its saved password, headers, and cached sessions will be removed from this iPhone.")
            }
            .onAppear {
                if showAddServer { showAdd = true }
            }
        }
    }

    private func serverRow(_ server: ServerConfig) -> some View {
        let isActive = server.id == app.activeServerID
        return HStack(spacing: 12) {
            Button {
                guard !isActive else { return }
                app.isDrawerOpen = false
                app.isSettingsOpen = false
                Task { await app.connect(to: server) }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: isActive ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 19))
                        .foregroundStyle(isActive ? palette.accent : palette.tertiary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(server.friendlyName)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(palette.text)
                        Text(isActive ? "\(server.hostLabel) · \(app.conn.label)" : server.hostLabel)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(isActive && app.conn != .connected ? palette.warning : palette.tertiary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Menu {
                if !isActive {
                    Button {
                        app.isDrawerOpen = false
                        app.isSettingsOpen = false
                        Task { await app.connect(to: server) }
                    } label: { Label("Switch to Server", systemImage: "arrow.left.arrow.right") }
                }
                Button {
                    renameText = server.name
                    renaming = server
                } label: { Label("Rename…", systemImage: "pencil") }
                Button {
                    editing = server
                } label: { Label("Edit…", systemImage: "slider.horizontal.3") }
                if app.servers.count > 1 && !isActive {
                    Divider()
                    Button(role: .destructive) {
                        removing = server
                    } label: { Label("Remove…", systemImage: "trash") }
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: 20))
                    .foregroundStyle(palette.secondary)
                    .frame(width: 34, height: 34)
                    .contentShape(Rectangle())
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    private func pair(scanned value: String) {
        pairError = nil
        guard let link = PairingLink.parse(value) else {
            pairError = "That code isn’t an OpenCode pairing link."
            Haptics.error()
            return
        }
        pairing = true
        Task {
            do {
                try await app.pair(link: link)
                pairing = false
                dismiss()
            } catch {
                pairing = false
                pairError = (error as? APIError)?.message ?? error.localizedDescription
                Haptics.error()
            }
        }
    }
}
