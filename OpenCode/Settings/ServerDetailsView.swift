import SwiftUI

/// Read-only view of what the connected OpenCode server reports: connection,
/// MCP servers, connected accounts, and skills.
struct ServerDetailsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    private var server: ServerConfig? { app.activeServer }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                connectionGroup
                details(.mcp, title: "MCP Servers", empty: "No MCP servers reported by this OpenCode server.")
                details(.account, title: "Accounts", empty: "No provider accounts reported.")
                details(.skill, title: "Skills", empty: "No skills reported.")

                VStack(spacing: 10) {
                    Button {
                        Task { await app.loadServerDetails() }
                    } label: {
                        HStack(spacing: 8) {
                            if app.serverDetailsLoading {
                                ProgressView().controlSize(.mini).tint(palette.accent)
                            } else {
                                Image(systemName: "arrow.clockwise")
                            }
                            Text(app.serverDetailsLoading ? "Refreshing…" : "Refresh")
                        }
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(app.conn != .connected || app.serverDetailsLoading)
                    .opacity(app.conn != .connected ? 0.5 : 1)

                    Button {
                        UIPasteboard.general.string = debugSummary
                        Haptics.tap()
                        app.toast("Server details copied.")
                    } label: {
                        Label("Copy Debug Info", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(SecondaryButtonStyle())

                    if app.conn != .connected {
                        Text("Connect to the server to refresh these details.")
                            .font(.system(size: 12))
                            .foregroundStyle(palette.tertiary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 6)
                    }
                }
            }
            .padding(18)
        }
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("Server Details")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await app.loadServerDetails() }
        .task { await app.loadServerDetails() }
    }

    // MARK: Connection

    private var connectionGroup: some View {
        SettingsGroup(title: "Connection", footer: "Server details are read-only here. Change providers, plugins, or MCP servers in OpenCode on your computer.") {
            infoRow("Name", server?.friendlyName ?? "—")
            RowDivider()
            infoRow("Address", server?.origin ?? "—", monospaced: true)
            RowDivider()
            infoRow("Status", app.conn.label)
            RowDivider()
            infoRow("Latency", app.roundTripMs.map { "\($0) ms" } ?? "—", monospaced: true)
            RowDivider()
            infoRow("OpenCode", app.info.map { "v\($0.version)" } ?? "—", monospaced: true)
            RowDivider()
            infoRow("Hostname", app.info?.hostname ?? "—", monospaced: true)
            RowDivider()
            infoRow("Username", server?.username ?? "opencode", monospaced: true)
            RowDivider()
            infoRow("Saved Credentials", credentialLabel)
            RowDivider()
            infoRow("Custom Headers", "\(server?.customHeaders.count ?? 0)")
            if let urls = app.info?.urls, !urls.isEmpty {
                RowDivider()
                VStack(alignment: .leading, spacing: 6) {
                    Text("Advertised Addresses")
                        .font(.system(size: 13))
                        .foregroundStyle(palette.secondary)
                    ForEach(urls, id: \.self) { url in
                        Text(url)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(palette.text)
                            .textSelection(.enabled)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let directory = app.defaultDirectory, !directory.isEmpty {
                RowDivider()
                infoRow("Default Directory", directory, monospaced: true)
            }
        }
    }

    private var credentialLabel: String {
        guard let server else { return "—" }
        if !server.password.isEmpty { return "Password or token saved" }
        if !server.customHeaders.isEmpty { return "Headers only" }
        return "None"
    }

    // MARK: Detail lists

    private func details(_ kind: ServerDetailEntry.Kind, title: String, empty: String) -> some View {
        let entries = app.serverDetails.filter { $0.kind == kind }
        return SettingsGroup(
            title: title,
            footer: app.serverDetailsLoading ? nil : (entries.isEmpty ? empty : nil)
        ) {
            if entries.isEmpty {
                Text(app.serverDetailsLoading ? "Loading…" : "None reported")
                    .font(.system(size: 13))
                    .foregroundStyle(palette.tertiary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                    detailRow(entry)
                    if index < entries.count - 1 { RowDivider() }
                }
            }
        }
    }

    private func detailRow(_ entry: ServerDetailEntry) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon(for: entry.kind))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(palette.accent)
                .frame(width: 28, height: 28)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(palette.accent.opacity(0.12)))
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.name)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(palette.text)
                    .lineLimit(2)
                if let detail = entry.detail, !detail.isEmpty {
                    Text(detail)
                        .font(.system(size: 12))
                        .foregroundStyle(palette.tertiary)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            if !entry.status.isEmpty {
                Text(entry.status.uppercased())
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .tracking(0.5)
                    .foregroundStyle(statusColor(entry.status))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(statusColor(entry.status).opacity(0.14)))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private func icon(for kind: ServerDetailEntry.Kind) -> String {
        switch kind {
        case .mcp: return "puzzlepiece.extension.fill"
        case .account: return "person.crop.circle.fill"
        case .skill: return "sparkles"
        }
    }

    private func statusColor(_ status: String) -> Color {
        let value = status.lowercased()
        if value.contains("fail") || value.contains("error") || value.contains("disconnect") || value.contains("offline") {
            return palette.danger
        }
        if value.contains("connect") || value.contains("ready") || value.contains("active") || value.contains("enabled") || value.contains("ok") {
            return palette.success
        }
        if value.contains("pending") || value.contains("start") || value.contains("load") {
            return palette.warning
        }
        return palette.secondary
    }

    private func infoRow(_ title: String, _ value: String, monospaced: Bool = false) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(title)
                .font(.system(size: 14))
                .foregroundStyle(palette.secondary)
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 14, weight: .medium, design: .monospaced))
                .foregroundStyle(palette.text)
                .monospaced(monospaced)
                .multilineTextAlignment(.trailing)
                .lineLimit(3)
                .textSelection(.enabled)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    private var debugSummary: String {
        var lines: [String] = []
        lines.append("OpenCode for iOS \(DeviceInfo.appVersion) (\(DeviceInfo.buildNumber))")
        lines.append("Device: \(DeviceInfo.modelName) · iOS \(DeviceInfo.systemVersion)")
        lines.append("Server: \(server?.friendlyName ?? "none")")
        lines.append("Address: \(server?.origin ?? "—")")
        lines.append("Status: \(app.conn.label)")
        lines.append("Latency: \(app.roundTripMs.map { "\($0) ms" } ?? "—")")
        lines.append("Server Version: \(app.info?.version ?? "—")")
        lines.append("Hostname: \(app.info?.hostname ?? "—")")
        if let directory = app.defaultDirectory { lines.append("Directory: \(directory)") }
        lines.append("Models: \(app.models.count) · Agents: \(app.agents.count) · Sessions: \(app.sessions.count)")
        lines.append("MCP: \(app.serverDetails.filter { $0.kind == .mcp }.map { "\($0.name)=\($0.status)" }.joined(separator: ", "))")
        lines.append("Skills: \(app.serverDetails.filter { $0.kind == .skill }.count)")
        lines.append("Theme: \(app.activeTheme.name) · Appearance: \(app.appearanceMode.label)")
        return lines.joined(separator: "\n")
    }
}

private extension Text {
    /// Applies a monospaced design only when asked, keeping the call site tidy.
    func monospaced(_ enabled: Bool) -> Text {
        enabled ? self.font(.system(size: 13, weight: .medium, design: .monospaced)) : self
    }
}
