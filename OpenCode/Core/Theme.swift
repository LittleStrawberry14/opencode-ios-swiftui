import SwiftUI

// MARK: - Color helpers

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }

}

// MARK: - Palette

struct ThemePalette: Hashable {
    var background: Color
    var surface: Color
    var elevated: Color
    var text: Color
    var secondary: Color
    var tertiary: Color
    var accent: Color
    var border: Color
    var userBubble: Color
    var codeBackground: Color
    var toolBackground: Color
    var success: Color
    var warning: Color
    var danger: Color
    var info: Color
    var syntaxKeyword: Color
    var syntaxString: Color
    var syntaxNumber: Color
    var syntaxComment: Color

    var swatch: [Color] { [background, accent, syntaxKeyword] }
}

struct Theme: Identifiable, Hashable {
    let id: String
    let name: String
    let isSystem: Bool
    let dark: ThemePalette
    let light: ThemePalette

    func palette(for scheme: ColorScheme) -> ThemePalette {
        scheme == .dark ? dark : light
    }

    static let system = Theme(
        id: "system", name: "System", isSystem: true,
        dark: ThemePalette(
            background: Color(uiColor: .systemBackground), surface: Color(uiColor: .secondarySystemBackground),
            elevated: Color(uiColor: .tertiarySystemBackground), text: Color(uiColor: .label),
            secondary: Color(uiColor: .secondaryLabel), tertiary: Color(uiColor: .tertiaryLabel),
            accent: Color(uiColor: .systemOrange), border: Color(uiColor: .separator),
            userBubble: Color(uiColor: .secondarySystemBackground), codeBackground: Color(uiColor: .tertiarySystemBackground),
            toolBackground: Color(uiColor: .secondarySystemBackground), success: Color(uiColor: .systemGreen),
            warning: Color(uiColor: .systemOrange), danger: Color(uiColor: .systemRed), info: Color(uiColor: .systemBlue),
            syntaxKeyword: Color(uiColor: .systemPink), syntaxString: Color(uiColor: .systemGreen),
            syntaxNumber: Color(uiColor: .systemOrange), syntaxComment: Color(uiColor: .secondaryLabel)
        ),
        light: ThemePalette(
            background: Color(uiColor: .systemBackground), surface: Color(uiColor: .secondarySystemBackground),
            elevated: Color(uiColor: .tertiarySystemBackground), text: Color(uiColor: .label),
            secondary: Color(uiColor: .secondaryLabel), tertiary: Color(uiColor: .tertiaryLabel),
            accent: Color(uiColor: .systemOrange), border: Color(uiColor: .separator),
            userBubble: Color(uiColor: .secondarySystemBackground), codeBackground: Color(uiColor: .tertiarySystemBackground),
            toolBackground: Color(uiColor: .secondarySystemBackground), success: Color(uiColor: .systemGreen),
            warning: Color(uiColor: .systemOrange), danger: Color(uiColor: .systemRed), info: Color(uiColor: .systemBlue),
            syntaxKeyword: Color(uiColor: .systemPink), syntaxString: Color(uiColor: .systemGreen),
            syntaxNumber: Color(uiColor: .systemOrange), syntaxComment: Color(uiColor: .secondaryLabel)
        )
    )

    static let all: [Theme] = [
        system,
        Theme(
            id: "opencode", name: "OpenCode",
            isSystem: false,
            dark: ThemePalette(
                background: Color(hex: 0x0E0D0D), surface: Color(hex: 0x1A1818), elevated: Color(hex: 0x252222),
                text: Color(hex: 0xF4F1EE), secondary: Color(hex: 0xA8A29E), tertiary: Color(hex: 0x6E6864),
                accent: Color(hex: 0xFF8A3D), border: Color(hex: 0x332F2E), userBubble: Color(hex: 0x221F1F),
                codeBackground: Color(hex: 0x161414), toolBackground: Color(hex: 0x1C1A1A),
                success: Color(hex: 0x6BCB77), warning: Color(hex: 0xFFB454), danger: Color(hex: 0xFF6B6B), info: Color(hex: 0x64A8FF),
                syntaxKeyword: Color(hex: 0xFF9D6B), syntaxString: Color(hex: 0xA6D189), syntaxNumber: Color(hex: 0xE5C07B), syntaxComment: Color(hex: 0x7C7773)
            ),
            light: ThemePalette(
                background: Color(hex: 0xFBFAF8), surface: Color(hex: 0xF1EEEA), elevated: Color(hex: 0xFFFFFF),
                text: Color(hex: 0x1D1A19), secondary: Color(hex: 0x6B6460), tertiary: Color(hex: 0x9C948F),
                accent: Color(hex: 0xD9621A), border: Color(hex: 0xDED8D2), userBubble: Color(hex: 0xEFEAE5),
                codeBackground: Color(hex: 0xEAE5E0), toolBackground: Color(hex: 0xF1EEEA),
                success: Color(hex: 0x248A3D), warning: Color(hex: 0xC26A00), danger: Color(hex: 0xD13438), info: Color(hex: 0x0A66C2),
                syntaxKeyword: Color(hex: 0xB24A12), syntaxString: Color(hex: 0x3E7A2E), syntaxNumber: Color(hex: 0x8A5A00), syntaxComment: Color(hex: 0x8D857F)
            )
        ),
        Theme(
            id: "tokyo-night", name: "Tokyo Night",
            isSystem: false,
            dark: ThemePalette(
                background: Color(hex: 0x1A1B26), surface: Color(hex: 0x24283B), elevated: Color(hex: 0x2E3450),
                text: Color(hex: 0xC0CAF5), secondary: Color(hex: 0x9AA5CE), tertiary: Color(hex: 0x565F89),
                accent: Color(hex: 0x7AA2F7), border: Color(hex: 0x3B4261), userBubble: Color(hex: 0x24283B),
                codeBackground: Color(hex: 0x16161E), toolBackground: Color(hex: 0x1F2335),
                success: Color(hex: 0x9ECE6A), warning: Color(hex: 0xE0AF68), danger: Color(hex: 0xF7768E), info: Color(hex: 0x7DCFFF),
                syntaxKeyword: Color(hex: 0xBB9AF7), syntaxString: Color(hex: 0x9ECE6A), syntaxNumber: Color(hex: 0xFF9E64), syntaxComment: Color(hex: 0x565F89)
            ),
            light: ThemePalette(
                background: Color(hex: 0xE6E7ED), surface: Color(hex: 0xD9DBE6), elevated: Color(hex: 0xF2F3F8),
                text: Color(hex: 0x343B58), secondary: Color(hex: 0x4C566A), tertiary: Color(hex: 0x8990A8),
                accent: Color(hex: 0x34548A), border: Color(hex: 0xBFC3D4), userBubble: Color(hex: 0xD3D7E5),
                codeBackground: Color(hex: 0xD0D3E0), toolBackground: Color(hex: 0xD9DBE6),
                success: Color(hex: 0x33635C), warning: Color(hex: 0x8F5E15), danger: Color(hex: 0x8C4351), info: Color(hex: 0x166775),
                syntaxKeyword: Color(hex: 0x5A4A78), syntaxString: Color(hex: 0x485E30), syntaxNumber: Color(hex: 0x965027), syntaxComment: Color(hex: 0x8486A0)
            )
        ),
        Theme(
            id: "catppuccin", name: "Catppuccin",
            isSystem: false,
            dark: ThemePalette(
                background: Color(hex: 0x1E1E2E), surface: Color(hex: 0x313244), elevated: Color(hex: 0x45475A),
                text: Color(hex: 0xCDD6F4), secondary: Color(hex: 0xA6ADC8), tertiary: Color(hex: 0x7F849C),
                accent: Color(hex: 0xCBA6F7), border: Color(hex: 0x45475A), userBubble: Color(hex: 0x313244),
                codeBackground: Color(hex: 0x181825), toolBackground: Color(hex: 0x292B3D),
                success: Color(hex: 0xA6E3A1), warning: Color(hex: 0xF9E2AF), danger: Color(hex: 0xF38BA8), info: Color(hex: 0x89B4FA),
                syntaxKeyword: Color(hex: 0xCBA6F7), syntaxString: Color(hex: 0xA6E3A1), syntaxNumber: Color(hex: 0xFAB387), syntaxComment: Color(hex: 0x6C7086)
            ),
            light: ThemePalette(
                background: Color(hex: 0xEFF1F5), surface: Color(hex: 0xDCE0E8), elevated: Color(hex: 0xFFFFFF),
                text: Color(hex: 0x4C4F69), secondary: Color(hex: 0x6C6F85), tertiary: Color(hex: 0x9CA0B0),
                accent: Color(hex: 0x8839EF), border: Color(hex: 0xBCC0CC), userBubble: Color(hex: 0xE6E9EF),
                codeBackground: Color(hex: 0xD3D7E0), toolBackground: Color(hex: 0xE6E9EF),
                success: Color(hex: 0x40A02B), warning: Color(hex: 0xDF8E1D), danger: Color(hex: 0xD20F39), info: Color(hex: 0x1E66F5),
                syntaxKeyword: Color(hex: 0x8839EF), syntaxString: Color(hex: 0x40A02B), syntaxNumber: Color(hex: 0xFE640B), syntaxComment: Color(hex: 0x9CA0B0)
            )
        ),
        Theme(
            id: "dracula", name: "Dracula",
            isSystem: false,
            dark: ThemePalette(
                background: Color(hex: 0x282A36), surface: Color(hex: 0x343746), elevated: Color(hex: 0x44475A),
                text: Color(hex: 0xF8F8F2), secondary: Color(hex: 0xBFC1CC), tertiary: Color(hex: 0x7B7F95),
                accent: Color(hex: 0xBD93F9), border: Color(hex: 0x44475A), userBubble: Color(hex: 0x343746),
                codeBackground: Color(hex: 0x21222C), toolBackground: Color(hex: 0x2E303F),
                success: Color(hex: 0x50FA7B), warning: Color(hex: 0xF1FA8C), danger: Color(hex: 0xFF5555), info: Color(hex: 0x8BE9FD),
                syntaxKeyword: Color(hex: 0xFF79C6), syntaxString: Color(hex: 0xF1FA8C), syntaxNumber: Color(hex: 0xBD93F9), syntaxComment: Color(hex: 0x6272A4)
            ),
            light: ThemePalette(
                background: Color(hex: 0xF4F4F0), surface: Color(hex: 0xE4E4E9), elevated: Color(hex: 0xFFFFFF),
                text: Color(hex: 0x2B2C36), secondary: Color(hex: 0x55576A), tertiary: Color(hex: 0x8A8CA0),
                accent: Color(hex: 0x644AC9), border: Color(hex: 0xC8C8D4), userBubble: Color(hex: 0xE7E7EE),
                codeBackground: Color(hex: 0xDCDCE6), toolBackground: Color(hex: 0xEBEBF1),
                success: Color(hex: 0x14710A), warning: Color(hex: 0x846E15), danger: Color(hex: 0xA31415), info: Color(hex: 0x036A96),
                syntaxKeyword: Color(hex: 0xA31486), syntaxString: Color(hex: 0x846E15), syntaxNumber: Color(hex: 0x644AC9), syntaxComment: Color(hex: 0x8A8CA0)
            )
        ),
        Theme(
            id: "rose-pine", name: "Rosé Pine",
            isSystem: false,
            dark: ThemePalette(
                background: Color(hex: 0x191724), surface: Color(hex: 0x1F1D2E), elevated: Color(hex: 0x26233A),
                text: Color(hex: 0xE0DEF4), secondary: Color(hex: 0x908CAA), tertiary: Color(hex: 0x6E6A86),
                accent: Color(hex: 0xEBBCBA), border: Color(hex: 0x403D52), userBubble: Color(hex: 0x26233A),
                codeBackground: Color(hex: 0x17131F), toolBackground: Color(hex: 0x21202E),
                success: Color(hex: 0x9CCFD8), warning: Color(hex: 0xF6C177), danger: Color(hex: 0xEB6F92), info: Color(hex: 0x31748F),
                syntaxKeyword: Color(hex: 0x31748F), syntaxString: Color(hex: 0xF6C177), syntaxNumber: Color(hex: 0xEBBCBA), syntaxComment: Color(hex: 0x6E6A86)
            ),
            light: ThemePalette(
                background: Color(hex: 0xFAF4ED), surface: Color(hex: 0xF2E9E1), elevated: Color(hex: 0xFFFCF8),
                text: Color(hex: 0x575279), secondary: Color(hex: 0x797593), tertiary: Color(hex: 0x9893A5),
                accent: Color(hex: 0xB4637A), border: Color(hex: 0xDFDAD9), userBubble: Color(hex: 0xF0E7DE),
                codeBackground: Color(hex: 0xF2E9E1), toolBackground: Color(hex: 0xF4EDE5),
                success: Color(hex: 0x56949F), warning: Color(hex: 0xEA9D34), danger: Color(hex: 0xB4637A), info: Color(hex: 0x286983),
                syntaxKeyword: Color(hex: 0x286983), syntaxString: Color(hex: 0xEA9D34), syntaxNumber: Color(hex: 0xD7827E), syntaxComment: Color(hex: 0x9893A5)
            )
        ),
        Theme(
            id: "github", name: "GitHub",
            isSystem: false,
            dark: ThemePalette(
                background: Color(hex: 0x0D1117), surface: Color(hex: 0x161B22), elevated: Color(hex: 0x21262D),
                text: Color(hex: 0xE6EDF3), secondary: Color(hex: 0x8D96A0), tertiary: Color(hex: 0x6E7681),
                accent: Color(hex: 0x58A6FF), border: Color(hex: 0x30363D), userBubble: Color(hex: 0x161B22),
                codeBackground: Color(hex: 0x161B22), toolBackground: Color(hex: 0x161B22),
                success: Color(hex: 0x3FB950), warning: Color(hex: 0xD29922), danger: Color(hex: 0xF85149), info: Color(hex: 0x58A6FF),
                syntaxKeyword: Color(hex: 0xFF7B72), syntaxString: Color(hex: 0xA5D6FF), syntaxNumber: Color(hex: 0x79C0FF), syntaxComment: Color(hex: 0x8B949E)
            ),
            light: ThemePalette(
                background: Color(hex: 0xFFFFFF), surface: Color(hex: 0xF6F8FA), elevated: Color(hex: 0xFFFFFF),
                text: Color(hex: 0x1F2328), secondary: Color(hex: 0x59636E), tertiary: Color(hex: 0x818B98),
                accent: Color(hex: 0x0969DA), border: Color(hex: 0xD1D9E0), userBubble: Color(hex: 0xF6F8FA),
                codeBackground: Color(hex: 0xF6F8FA), toolBackground: Color(hex: 0xF6F8FA),
                success: Color(hex: 0x1A7F37), warning: Color(hex: 0x9A6700), danger: Color(hex: 0xCF222E), info: Color(hex: 0x0969DA),
                syntaxKeyword: Color(hex: 0xCF222E), syntaxString: Color(hex: 0x0A3069), syntaxNumber: Color(hex: 0x0550AE), syntaxComment: Color(hex: 0x6E7781)
            )
        ),
    ]

    static func theme(id: String) -> Theme {
        all.first { $0.id == id } ?? .system
    }
}

// MARK: - Environment

private struct ThemeKey: EnvironmentKey {
    static let defaultValue: Theme = .system
}

private struct PaletteKey: EnvironmentKey {
    static let defaultValue: ThemePalette = Theme.system.dark
}

extension EnvironmentValues {
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }

    var palette: ThemePalette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}
