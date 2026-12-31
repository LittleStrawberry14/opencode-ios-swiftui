import SwiftUI

// MARK: - Segmented picker

/// Theme-aware segmented control used for Appearance (System / Light / Dark)
/// and any other small mutually exclusive choice.
struct ThemedSegmented<Value: Hashable>: View {
    @Environment(\.palette) private var palette
    let options: [Value]
    let label: (Value) -> String
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 3) {
            ForEach(options, id: \.self) { option in
                let isSelected = option == selection
                Button {
                    guard selection != option else { return }
                    Haptics.select()
                    withAnimation(.snappy(duration: 0.22)) { selection = option }
                } label: {
                    Text(label(option))
                        .font(.system(size: 14, weight: isSelected ? .semibold : .medium, design: .rounded))
                        .foregroundStyle(isSelected ? palette.text : palette.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(isSelected ? palette.elevated : Color.clear)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .strokeBorder(isSelected ? palette.border.opacity(0.7) : Color.clear, lineWidth: 0.7)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(label(option))
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(palette.surface))
        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(palette.border.opacity(0.45), lineWidth: 0.6))
    }
}

// MARK: - Appearance

struct AppearanceSettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        @Bindable var app = app
        ScrollView {
            VStack(spacing: 18) {
                SettingsGroup(
                    title: "Appearance",
                    footer: "System follows the iPhone’s light or dark setting. Each theme carries its own light and dark palette, so switching appearance keeps the same accent family."
                ) {
                    VStack(alignment: .leading, spacing: 10) {
                        ThemedSegmented(
                            options: AppearanceMode.allCases,
                            label: \.label,
                            selection: $app.appearanceMode
                        )
                        HStack(spacing: 8) {
                            Image(systemName: icon(for: app.appearanceMode))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(palette.accent)
                            Text(appearanceDetail)
                                .font(.system(size: 13))
                                .foregroundStyle(palette.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(14)
                }

                SettingsGroup(title: "Theme") {
                    NavigationLink {
                        ThemesSettingsView()
                    } label: {
                        HStack(spacing: 12) {
                            ThemeSwatch(palette: previewPalette, size: 13)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(app.activeTheme.name)
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundStyle(palette.text)
                                Text(app.activeTheme.isSystem ? "Follows the system colors" : "Custom palette")
                                    .font(.system(size: 12))
                                    .foregroundStyle(palette.tertiary)
                            }
                            Spacer(minLength: 8)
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

                SettingsGroup(title: "Preview", footer: "This preview follows your choices as you change them.") {
                    AppearancePreview()
                        .padding(14)
                }
            }
            .padding(18)
        }
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("Appearance")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var previewPalette: ThemePalette {
        app.activeTheme.palette(for: resolvedScheme)
    }

    private var resolvedScheme: ColorScheme {
        switch app.appearanceMode {
        case .system: return systemScheme
        case .light: return .light
        case .dark: return .dark
        }
    }

    @Environment(\.colorScheme) private var systemScheme

    private var appearanceDetail: String {
        switch app.appearanceMode {
        case .system: return "Following the system setting right now: \(systemScheme == .dark ? "Dark" : "Light")."
        case .light: return "Always use the light palette, regardless of the system setting."
        case .dark: return "Always use the dark palette, regardless of the system setting."
        }
    }

    private func icon(for mode: AppearanceMode) -> String {
        switch mode {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }
}

/// A small slice of the conversation screen rendered entirely from the
/// environment palette, so changing appearance or theme updates it in place.
struct AppearancePreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Circle().fill(Color(hex: 0x6C8CFF)).frame(width: 22, height: 22)
                    .overlay(Text("Y").font(.system(size: 11, weight: .bold)).foregroundStyle(.white))
                Text("You")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(palette.secondary)
                Spacer()
                Text("now")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(palette.tertiary)
            }
            Text("Can you make the login test stop flaking?")
                .font(.system(size: 14))
                .foregroundStyle(palette.text)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(palette.userBubble))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(palette.border.opacity(0.5), lineWidth: 0.6))

            HStack(spacing: 7) {
                OpenCodeMark(color: palette.text, coreColor: palette.secondary.opacity(0.7), holeColor: palette.background)
                    .frame(width: 18, height: 18)
                Text("OpenCode")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(palette.secondary)
                Spacer()
                Text("12s")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(palette.tertiary)
            }

            Text("The test awaited a toast that sometimes renders late. I switched it to wait for the button’s disabled state instead.")
                .font(.system(size: 14))
                .foregroundStyle(palette.text)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("SWIFT")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .tracking(0.8)
                        .foregroundStyle(palette.syntaxKeyword)
                    Spacer()
                    Text("Copy")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                Rectangle().fill(palette.border.opacity(0.4)).frame(height: 0.6)
                Text("await app.buttons[\"Sign in\"].waitUntil(.enabled)\nXCTAssertTrue(app.staticTexts[\"Welcome\"].exists)")
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(palette.text)
                    .lineSpacing(2)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(palette.codeBackground))
            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(palette.border.opacity(0.5), lineWidth: 0.6))
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

            HStack(spacing: 8) {
                Image(systemName: "terminal.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(palette.accent)
                Text("bash")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(palette.text)
                Spacer()
                Text("DONE")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .tracking(0.5)
                    .foregroundStyle(palette.tertiary)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(palette.toolBackground))
            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(palette.border.opacity(0.5), lineWidth: 0.6))

            HStack(spacing: 8) {
                Text("Message OpenCode…")
                    .font(.system(size: 13))
                    .foregroundStyle(palette.tertiary)
                Spacer()
                Image(systemName: "arrow.up")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Color.black.opacity(0.85))
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(palette.accent))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(palette.surface))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(palette.border.opacity(0.6), lineWidth: 0.7))
        }
    }

    @Environment(\.palette) private var palette
}

// MARK: - Themes

struct ThemesSettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.colorScheme) private var colorScheme

    private var previewTheme: Theme { app.activeTheme }
    private var previewScheme: ColorScheme {
        switch app.appearanceMode {
        case .system: return colorScheme
        case .light: return .light
        case .dark: return .dark
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                SettingsGroup(
                    title: "Theme",
                    footer: "Themes recolor the whole app: transcript, composer, drawer, and these settings."
                ) {
                    themeRow(.system)
                    ForEach(Array(Theme.all.filter { !$0.isSystem }.enumerated()), id: \.element.id) { index, theme in
                        RowDivider()
                        themeRow(theme)
                        if index == Theme.all.filter({ !$0.isSystem }).count - 1 {
                            RowDivider()
                            lockRow
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel(title: "Live Preview")
                        .padding(.horizontal, 6)
                    ThemePreviewCard(theme: previewTheme, scheme: previewScheme)
                }
            }
            .padding(18)
        }
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("Theme")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func themeRow(_ theme: Theme) -> some View {
        let isSelected = app.themeID == theme.id
        let sample = theme.palette(for: previewScheme)
        return Button {
            guard !isSelected else { return }
            Haptics.select()
            withAnimation(.easeInOut(duration: 0.25)) { app.themeID = theme.id }
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(sample.background)
                        .frame(width: 38, height: 38)
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(sample.border, lineWidth: 1))
                    HStack(spacing: 3) {
                        Circle().fill(sample.accent).frame(width: 8, height: 8)
                        Circle().fill(sample.syntaxKeyword).frame(width: 8, height: 8)
                        Circle().fill(sample.text).frame(width: 8, height: 8)
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(theme.name)
                        .font(.system(size: 16, weight: isSelected ? .semibold : .regular))
                        .foregroundStyle(palette.text)
                    Text(theme.isSystem ? "Follows iOS colors" : "Light and dark palettes")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.tertiary)
                }
                Spacer(minLength: 8)
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 19))
                        .foregroundStyle(palette.accent)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(theme.name) theme\(isSelected ? ", selected" : "")")
    }

    private var lockRow: some View {
        HStack(spacing: 10) {
            Image(systemName: "paintbrush")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.tertiary)
            Text("Custom themes come from the server’s theme configuration in OpenCode.")
                .font(.system(size: 12))
                .foregroundStyle(palette.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }
}

/// A compact transcript rendered in the candidate theme's own palette, so the
/// preview is accurate even before a theme is selected.
struct ThemePreviewCard: View {
    let theme: Theme
    let scheme: ColorScheme

    private var p: ThemePalette { theme.palette(for: scheme) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                OpenCodeMark(color: p.text, coreColor: p.secondary.opacity(0.7), holeColor: p.background)
                    .frame(width: 18, height: 18)
                Text(theme.name)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(p.text)
                Spacer()
                Text(scheme == .dark ? "DARK" : "LIGHT")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(p.tertiary)
            }

            HStack {
                Spacer(minLength: 40)
                Text("Add a retry to the upload step")
                    .font(.system(size: 13))
                    .foregroundStyle(p.text)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(p.userBubble))
                    .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(p.border.opacity(0.6), lineWidth: 0.6))
            }

            Text("Done — the upload now retries twice before surfacing the error.")
                .font(.system(size: 13))
                .foregroundStyle(p.text)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("TS")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(0.8)
                        .foregroundStyle(p.syntaxKeyword)
                    Spacer()
                    Text("Copy")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(p.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                Rectangle().fill(p.border.opacity(0.5)).frame(height: 0.6)
                Text("for (let i = 0; i < 3; i++) {\n  try { return await upload() } catch {}\n}")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(p.text)
                    .lineSpacing(2)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(p.codeBackground))
            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(p.border.opacity(0.6), lineWidth: 0.6))
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

            HStack(spacing: 8) {
                Image(systemName: "terminal.fill").font(.system(size: 11)).foregroundStyle(p.accent)
                Text("npm test")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(p.text)
                Spacer()
                Text("RUNNING")
                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                    .tracking(0.5)
                    .foregroundStyle(p.info)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(p.toolBackground))
            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(p.border.opacity(0.6), lineWidth: 0.6))

            HStack(spacing: 8) {
                Text("Message OpenCode…")
                    .font(.system(size: 12))
                    .foregroundStyle(p.tertiary)
                Spacer()
                Image(systemName: "arrow.up")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color.black.opacity(0.85))
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(p.accent))
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(p.surface))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(p.border.opacity(0.7), lineWidth: 0.7))
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(p.background))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(p.border.opacity(0.7), lineWidth: 0.7))
        .animation(.easeInOut(duration: 0.25), value: theme.id)
    }
}
