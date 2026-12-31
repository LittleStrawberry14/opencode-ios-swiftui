import SwiftUI
import UIKit

// MARK: - Brand mark

/// The OpenCode app mark: a square frame with a sunken block in its lower half.
/// Drawn from the same geometry as the app icon so it stays crisp at any size.
struct OpenCodeMark: View {
    var color: Color
    var coreColor: Color
    var holeColor: Color

    init(color: Color = .white, coreColor: Color = Color(hex: 0x5A5858), holeColor: Color) {
        self.color = color
        self.coreColor = coreColor
        self.holeColor = holeColor
    }

    var body: some View {
        GeometryReader { geo in
            let w = min(geo.size.width, geo.size.height)
            let h = w
            let unit = w / 420
            ZStack {
                position(Rectangle().fill(color), size: (256 * unit, 320 * unit), in: CGSize(width: w, height: h))
                position(Rectangle().fill(holeColor), size: (128 * unit, 192 * unit), in: CGSize(width: w, height: h))
                position(Rectangle().fill(coreColor), size: (128 * unit, 128 * unit), in: CGSize(width: w, height: h), yOffset: 32 * unit)
            }
            .frame(width: w, height: w)
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    private func position(_ view: some View, size: (CGFloat, CGFloat), in canvas: CGSize, yOffset: CGFloat = 0) -> some View {
        view
            .frame(width: size.0, height: size.1)
            .frame(width: canvas.width, height: canvas.height)
            .offset(y: yOffset)
    }
}

// MARK: - Surfaces

struct Panel<Content: View>: View {
    @Environment(\.palette) private var palette
    var padding: CGFloat = 16
    var cornerRadius: CGFloat = 20
    var fill: Color?
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(fill ?? palette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(palette.border.opacity(0.55), lineWidth: 0.7)
            )
    }
}

struct SectionLabel: View {
    @Environment(\.palette) private var palette
    let title: String

    var body: some View {
        Text(title.uppercased())
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .tracking(0.9)
            .foregroundStyle(palette.tertiary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Buttons

struct PressableStyle: ButtonStyle {
    var scale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.palette) private var palette

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold, design: .rounded))
            .foregroundStyle(Color.black.opacity(0.88))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(Capsule(style: .continuous).fill(palette.accent.opacity(configuration.isPressed ? 0.75 : 1)))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.75), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.palette) private var palette

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .medium, design: .rounded))
            .foregroundStyle(palette.text)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(Capsule(style: .continuous).fill(palette.elevated.opacity(configuration.isPressed ? 1 : 0.8)))
            .overlay(Capsule(style: .continuous).strokeBorder(palette.border.opacity(0.7), lineWidth: 0.7))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.75), value: configuration.isPressed)
    }
}

/// Small circular icon button used in headers and the composer.
struct IconButton: View {
    @Environment(\.palette) private var palette
    let systemName: String
    var size: CGFloat = 36
    var tint: Color?
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(tint ?? palette.text)
                .frame(width: size, height: size)
                .background(Circle().fill(palette.elevated.opacity(0.75)))
                .overlay(Circle().strokeBorder(palette.border.opacity(0.6), lineWidth: 0.6))
                .contentShape(Circle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(systemName)
    }
}

// MARK: - Small pieces

struct StatusDot: View {
    let color: Color
    var size: CGFloat = 8
    var pulsing: Bool = false
    @State private var animate = false

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .overlay(
                Circle()
                    .stroke(color.opacity(animate ? 0 : 0.7), lineWidth: 2)
                    .scaleEffect(animate ? 2.4 : 1)
                    .opacity(pulsing ? 1 : 0)
            )
            .onAppear {
                guard pulsing else { return }
                withAnimation(.easeOut(duration: 1.3).repeatForever(autoreverses: false)) { animate = true }
            }
    }
}

struct Chip: View {
    @Environment(\.palette) private var palette
    let text: String
    var icon: String?
    var tint: Color?

    var body: some View {
        HStack(spacing: 5) {
            if let icon {
                Image(systemName: icon).font(.system(size: 10, weight: .semibold))
            }
            Text(text).font(.system(size: 12, weight: .medium, design: .rounded)).lineLimit(1)
        }
        .foregroundStyle(tint ?? palette.secondary)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule(style: .continuous).fill(palette.elevated.opacity(0.9)))
        .overlay(Capsule(style: .continuous).strokeBorder(palette.border.opacity(0.5), lineWidth: 0.6))
    }
}

/// Three overlapping swatches used for theme rows.
struct ThemeSwatch: View {
    let palette: ThemePalette
    var size: CGFloat = 11

    var body: some View {
        HStack(spacing: -size * 0.28) {
            ForEach(Array(palette.swatch.enumerated()), id: \.offset) { index, color in
                Circle()
                    .fill(color)
                    .frame(width: size, height: size)
                    .overlay(Circle().strokeBorder(Color.black.opacity(0.25), lineWidth: 0.5))
                    .overlay(Circle().strokeBorder(palette.surface, lineWidth: 1.5).padding(-0.5))
                    .zIndex(Double(3 - index))
            }
        }
    }
}

/// Grouping for settings pages that mirrors the native inset-grouped look
/// while following the active theme.
struct SettingsGroup<Content: View>: View {
    @Environment(\.palette) private var palette
    var title: String?
    var footer: String?
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                SectionLabel(title: title).padding(.horizontal, 6)
            }
            VStack(spacing: 0) {
                content()
            }
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous).fill(palette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(palette.border.opacity(0.45), lineWidth: 0.6)
            )
            if let footer {
                Text(footer)
                    .font(.system(size: 12))
                    .foregroundStyle(palette.tertiary)
                    .padding(.horizontal, 6)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct RowDivider: View {
    @Environment(\.palette) private var palette
    var body: some View {
        Rectangle().fill(palette.border.opacity(0.45)).frame(height: 0.6).padding(.leading, 16)
    }
}

/// One-line navigation row with an optional value, icon, and badge.
struct NavRow: View {
    @Environment(\.palette) private var palette
    let title: String
    var icon: String?
    var iconTint: Color?
    var value: String?
    var badge: String?

    var body: some View {
        HStack(spacing: 12) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(iconTint ?? palette.accent)
                    .frame(width: 28, height: 28)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill((iconTint ?? palette.accent).opacity(0.14)))
            }
            Text(title)
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(palette.text)
            Spacer(minLength: 8)
            if let badge {
                Text(badge)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(palette.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(palette.elevated))
            }
            if let value {
                Text(value)
                    .font(.system(size: 15))
                    .foregroundStyle(palette.secondary)
                    .lineLimit(1)
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.tertiary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

struct SettingsMenuRow<Value: Hashable>: View {
    @Environment(\.palette) private var palette
    let title: String
    let options: [Value]
    let label: (Value) -> String
    @Binding var selection: Value
    var footer: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Menu {
                ForEach(options, id: \.self) { option in
                    Button {
                        selection = option
                    } label: {
                        if option == selection {
                            Label(label(option), systemImage: "checkmark")
                        } else {
                            Text(label(option))
                        }
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Text(title)
                        .font(.system(size: 16))
                        .foregroundStyle(palette.text)
                    Spacer(minLength: 8)
                    Text(label(selection))
                        .font(.system(size: 15))
                        .foregroundStyle(palette.secondary)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.tertiary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 13)
                .contentShape(Rectangle())
            }
            if let footer {
                Text(footer)
                    .font(.system(size: 12))
                    .foregroundStyle(palette.tertiary)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 10)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct SettingsToggleRow: View {
    @Environment(\.palette) private var palette
    let title: String
    var detail: String?
    @Binding var isOn: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Toggle(isOn: $isOn) {
                Text(title)
                    .font(.system(size: 16))
                    .foregroundStyle(palette.text)
            }
            .tint(palette.accent)
            if let detail {
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(palette.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }
}

// MARK: - Flow layout

/// Wraps chips onto as many lines as they need, used for composer suggestions
/// and the theme grid.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            widest = max(widest, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: proposal.width ?? widest, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - Toast

struct ToastView: View {
    @Environment(\.palette) private var palette
    let message: String

    var body: some View {
        Text(message)
            .font(.system(size: 14, weight: .medium, design: .rounded))
            .foregroundStyle(palette.text)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Capsule(style: .continuous).fill(palette.elevated))
            .overlay(Capsule(style: .continuous).strokeBorder(palette.border.opacity(0.6), lineWidth: 0.6))
            .shadow(color: .black.opacity(0.3), radius: 16, y: 6)
            .padding(.bottom, 96)
    }
}

// MARK: - Haptics

enum Haptics {
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func select() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func error() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }
}

// MARK: - Dates

enum RelativeTime {
    private static let formatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter
    }()

    static func short(_ date: Date, now: Date = Date()) -> String {
        let seconds = now.timeIntervalSince(date)
        if seconds < 60 { return "now" }
        if seconds < 3600 { return "\(Int(seconds / 60))m" }
        if seconds < 86_400 { return "\(Int(seconds / 3600))h" }
        if seconds < 7 * 86_400 { return "\(Int(seconds / 86_400))d" }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date)
    }
}

// MARK: - Device

enum DeviceInfo {
    static var appVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.0"
    }

    static var buildNumber: String {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "1"
    }

    static var systemVersion: String {
        UIDevice.current.systemVersion
    }

    static var modelName: String {
        var systemInfo = utsname()
        uname(&systemInfo)
        let machine = withUnsafeBytes(of: &systemInfo.machine) { raw in
            String(bytes: raw.prefix { $0 != 0 }, encoding: .utf8) ?? "iPhone"
        }
        return machine
    }
}
