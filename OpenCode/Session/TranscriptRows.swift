import SwiftUI

// MARK: - Markdown blocks

enum MarkdownBlock: Hashable {
    case paragraph(String)
    case heading(Int, String)
    case bullets([String])
    case numbered([String])
    case quote(String)
    case code(language: String?, text: String)

    /// Splits assistant markdown into paragraphs, headings, lists, quotes, and
    /// fenced code blocks. Everything else is rendered as inline markdown.
    static func parse(_ source: String) -> [MarkdownBlock] {
        var blocks: [MarkdownBlock] = []
        let lines = source.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var index = 0
        var paragraph: [String] = []

        func flushParagraph() {
            let text = paragraph.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty { blocks.append(.paragraph(text)) }
            paragraph.removeAll()
        }

        while index < lines.count {
            let line = lines[index]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.hasPrefix("```") {
                flushParagraph()
                let language = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                var code: [String] = []
                index += 1
                while index < lines.count && !lines[index].trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                    code.append(lines[index])
                    index += 1
                }
                index += 1
                blocks.append(.code(language: language.isEmpty ? nil : language, text: code.joined(separator: "\n")))
                continue
            }

            if trimmed.isEmpty {
                flushParagraph()
                index += 1
                continue
            }

            if let heading = headingLevel(trimmed) {
                flushParagraph()
                let text = String(trimmed.dropFirst(heading + 1)).trimmingCharacters(in: .whitespaces)
                blocks.append(.heading(heading, text))
                index += 1
                continue
            }

            if isBullet(trimmed) {
                flushParagraph()
                var items: [String] = []
                while index < lines.count, isBullet(lines[index].trimmingCharacters(in: .whitespaces)) {
                    let item = lines[index].trimmingCharacters(in: .whitespaces)
                    items.append(String(item.dropFirst(2)).trimmingCharacters(in: .whitespaces))
                    index += 1
                }
                blocks.append(.bullets(items))
                continue
            }

            if numberedPrefix(trimmed) != nil {
                flushParagraph()
                var items: [String] = []
                while index < lines.count, let cut = numberedPrefix(lines[index].trimmingCharacters(in: .whitespaces)) {
                    items.append(String(lines[index].trimmingCharacters(in: .whitespaces).dropFirst(cut)).trimmingCharacters(in: .whitespaces))
                    index += 1
                }
                blocks.append(.numbered(items))
                continue
            }

            if trimmed.hasPrefix(">") {
                flushParagraph()
                var quoted: [String] = []
                while index < lines.count, lines[index].trimmingCharacters(in: .whitespaces).hasPrefix(">") {
                    quoted.append(String(lines[index].trimmingCharacters(in: .whitespaces).dropFirst()).trimmingCharacters(in: .whitespaces))
                    index += 1
                }
                blocks.append(.quote(quoted.joined(separator: "\n")))
                continue
            }

            paragraph.append(line)
            index += 1
        }
        flushParagraph()
        return blocks
    }

    private static func headingLevel(_ line: String) -> Int? {
        var count = 0
        for character in line {
            if character == "#" { count += 1 } else { break }
        }
        guard (1...4).contains(count) else { return nil }
        let rest = line.dropFirst(count)
        guard rest.first == " " else { return nil }
        return count
    }

    private static func isBullet(_ line: String) -> Bool {
        line.hasPrefix("- ") || line.hasPrefix("* ") || line.hasPrefix("• ")
    }

    private static func numberedPrefix(_ line: String) -> Int? {
        var digits = 0
        for character in line {
            if character.isNumber { digits += 1 } else { break }
        }
        guard digits > 0, digits <= 3 else { return nil }
        let rest = line.dropFirst(digits)
        guard rest.hasPrefix(". ") || rest.hasPrefix(") ") else { return nil }
        return digits + 2
    }
}

struct InlineMarkdownText: View {
    let source: String
    var font: Font
    var color: Color

    var body: some View {
        Group {
            if let attributed = try? AttributedString(
                markdown: source,
                options: AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
            ) {
                Text(attributed)
            } else {
                Text(source)
            }
        }
        .font(font)
        .foregroundStyle(color)
        .lineSpacing(3)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Renders assistant markdown: paragraphs and inline formatting from
/// AttributedString, plus themed code blocks, lists, quotes, and headings.
struct MarkdownBlocksView: View {
    @Environment(\.palette) private var palette
    let text: String

    var body: some View {
        let blocks = MarkdownBlock.parse(text)
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                blockView(block)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func blockView(_ block: MarkdownBlock) -> some View {
        switch block {
        case .paragraph(let text):
            InlineMarkdownText(source: text, font: .system(size: 16), color: palette.text)
        case .heading(let level, let text):
            InlineMarkdownText(
                source: text,
                font: .system(size: level == 1 ? 21 : level == 2 ? 18 : 16, weight: .bold, design: .rounded),
                color: palette.text
            )
            .padding(.top, 2)
        case .bullets(let items):
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Circle().fill(palette.accent.opacity(0.85)).frame(width: 5, height: 5).offset(y: -2)
                        InlineMarkdownText(source: item, font: .system(size: 16), color: palette.text)
                    }
                }
            }
        case .numbered(let items):
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(index + 1).")
                            .font(.system(size: 15, weight: .semibold, design: .monospaced))
                            .foregroundStyle(palette.accent)
                        InlineMarkdownText(source: item, font: .system(size: 16), color: palette.text)
                    }
                }
            }
        case .quote(let text):
            HStack(alignment: .top, spacing: 10) {
                RoundedRectangle(cornerRadius: 2).fill(palette.accent.opacity(0.7)).frame(width: 3)
                InlineMarkdownText(source: text, font: .system(size: 15), color: palette.secondary)
            }
            .padding(.vertical, 2)
        case .code(let language, let code):
            CodeBlockView(language: language, code: code)
        }
    }
}

/// Fenced code block with a quiet header and horizontal scrolling, themed by
/// the active palette's syntax color for the language tag.
struct CodeBlockView: View {
    @Environment(\.palette) private var palette
    let language: String?
    let code: String
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Text(language?.uppercased() ?? "CODE")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(palette.syntaxKeyword)
                Spacer()
                Button {
                    UIPasteboard.general.string = code
                    copied = true
                    Haptics.tap()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { copied = false }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        Text(copied ? "Copied" : "Copy")
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(copied ? palette.success : palette.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Rectangle().fill(palette.border.opacity(0.4)).frame(height: 0.6)

            ScrollView(.horizontal, showsIndicators: false) {
                Text(code.isEmpty ? " " : code)
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(palette.text)
                    .lineSpacing(3)
                    .textSelection(.enabled)
                    .padding(12)
                    .fixedSize(horizontal: true, vertical: true)
            }
        }
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(palette.codeBackground))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(palette.border.opacity(0.5), lineWidth: 0.6))
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
    }
}

// MARK: - Transcript row

struct TranscriptRow: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    let item: TranscriptItem
    @State private var expanded: Bool?

    var body: some View {
        switch item.kind {
        case .userText:
            userRow
        case .userAttachments:
            attachmentsRow
        case .assistantText:
            assistantRow
        case .reasoning:
            reasoningRow
        case .tool:
            toolRow
        case .error:
            errorRow
        case .notice:
            noticeRow
        case .idle:
            idleRow
        }
    }

    // MARK: User

    private var userRow: some View {
        HStack {
            Spacer(minLength: 38)
            Text(item.text)
                .font(.system(size: 16))
                .foregroundStyle(palette.text)
                .lineSpacing(3)
                .textSelection(.enabled)
                .multilineTextAlignment(.leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(palette.userBubble)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(palette.border.opacity(0.45), lineWidth: 0.6)
                )
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private var attachmentsRow: some View {
        HStack {
            Spacer(minLength: 38)
            HStack(spacing: 6) {
                Image(systemName: "photo").font(.system(size: 11, weight: .semibold))
                Text(item.text).font(.system(size: 12, weight: .medium)).lineLimit(1)
            }
            .foregroundStyle(palette.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(palette.elevated))
            .overlay(Capsule().strokeBorder(palette.border.opacity(0.5), lineWidth: 0.6))
        }
    }

    // MARK: Assistant

    private var assistantRow: some View {
        VStack(alignment: .leading, spacing: 5) {
            MarkdownBlocksView(text: item.text)
                .textSelection(.enabled)
            if app.isExperimentOn("transcript.showTokenCounts"), let tokens = item.tokens {
                Text("\(tokens.formatted()) tokens")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(palette.tertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.trailing, 6)
    }

    // MARK: Reasoning

    private var reasoningRow: some View {
        let isOpen = expanded ?? false
        let dimmed = app.isExperimentOn("transcript.dimReasoning")
        return VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.snappy(duration: 0.22)) { expanded = !isOpen }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "brain")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.secondary)
                    Text("Thinking")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(palette.secondary)
                    if !isOpen {
                        Text(summary)
                            .font(.system(size: 12))
                            .foregroundStyle(palette.tertiary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(palette.tertiary)
                        .rotationEffect(.degrees(isOpen ? 90 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isOpen {
                Text(item.text)
                    .font(.system(size: 14))
                    .foregroundStyle(palette.secondary)
                    .lineSpacing(3)
                    .textSelection(.enabled)
                    .padding(.leading, 12)
                    .overlay(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 2).fill(palette.border).frame(width: 2)
                    }
                    .opacity(dimmed ? 0.72 : 1)
            }
        }
        .padding(.vertical, 2)
    }

    private var summary: String {
        let firstLine = item.text.split(whereSeparator: \.isNewline).first.map(String.init) ?? item.text
        return firstLine.count > 72 ? String(firstLine.prefix(72)) + "…" : firstLine
    }

    // MARK: Tool

    private var toolRow: some View {
        let compact = app.isExperimentOn("transcript.compactTools")
        let isOpen = expanded ?? !compact
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.snappy(duration: 0.2)) { expanded = !isOpen }
            } label: {
                HStack(spacing: 8) {
                    statusIcon
                    Text(item.name ?? "Tool")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(palette.text)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(statusLabel)
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .tracking(0.5)
                        .foregroundStyle(statusColor)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(palette.tertiary)
                        .rotationEffect(.degrees(isOpen ? 90 : 0))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isOpen && !item.text.isEmpty {
                Rectangle().fill(palette.border.opacity(0.4)).frame(height: 0.6)
                ScrollView(.horizontal, showsIndicators: false) {
                    Text(truncated(item.text))
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(item.isFailure ? palette.danger.opacity(0.9) : palette.secondary)
                        .lineSpacing(2)
                        .textSelection(.enabled)
                        .padding(12)
                        .fixedSize(horizontal: true, vertical: true)
                }
            }
        }
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(palette.toolBackground))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(item.isFailure ? palette.danger.opacity(0.4) : palette.border.opacity(0.5), lineWidth: 0.6)
        )
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
    }

    @ViewBuilder private var statusIcon: some View {
        if item.isRunning {
            ProgressView().controlSize(.mini).tint(palette.info)
        } else if item.isFailure {
            Image(systemName: "xmark.octagon.fill").font(.system(size: 12)).foregroundStyle(palette.danger)
        } else {
            Image(systemName: "terminal.fill").font(.system(size: 11)).foregroundStyle(palette.accent)
        }
    }

    private var statusLabel: String {
        if item.isRunning { return "RUNNING" }
        if item.isFailure { return "FAILED" }
        return (item.status ?? "done").uppercased()
    }

    private var statusColor: Color {
        if item.isRunning { return palette.info }
        if item.isFailure { return palette.danger }
        return palette.tertiary
    }

    private func truncated(_ text: String) -> String {
        text.count > 4000 ? String(text.prefix(4000)) + "\n… (truncated)" : text
    }

    // MARK: Error / notice / idle

    private var errorRow: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 13))
                .foregroundStyle(palette.danger)
            Text(item.text)
                .font(.system(size: 14))
                .foregroundStyle(palette.text)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(palette.danger.opacity(0.1)))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(palette.danger.opacity(0.3), lineWidth: 0.6))
    }

    private var noticeRow: some View {
        HStack {
            Spacer(minLength: 20)
            Text(item.text)
                .font(.system(size: 12))
                .foregroundStyle(palette.tertiary)
                .multilineTextAlignment(.center)
            Spacer(minLength: 20)
        }
    }

    private var idleRow: some View {
        HStack(spacing: 6) {
            Image(systemName: "stop.circle").font(.system(size: 12))
            Text(item.text).font(.system(size: 13, weight: .medium))
        }
        .foregroundStyle(palette.secondary)
    }
}

// MARK: - Working indicator

/// Shown at the bottom of the transcript while a run is active and no newer
/// output has arrived yet.
struct WorkingRow: View {
    @Environment(\.palette) private var palette

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate * 4.2
            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    ForEach(0..<3, id: \.self) { index in
                        Circle()
                            .fill(palette.accent)
                            .frame(width: 6, height: 6)
                            .opacity(0.3 + 0.7 * max(0, sin(time - Double(index) * 0.7)))
                    }
                }
                Text("Working…")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(palette.secondary)
            }
        }
        .padding(.vertical, 4)
        .accessibilityLabel("Working")
    }
}
