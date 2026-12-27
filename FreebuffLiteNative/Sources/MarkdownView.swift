import SwiftUI
import UIKit

// MARK: - Blocks

struct MarkdownListItem: Equatable {
    let level: Int
    let marker: String
    let text: String
}

enum MarkdownBlock: Equatable {
    case paragraph(String)
    case heading(level: Int, text: String)
    case code(language: String?, text: String)
    case list(items: [MarkdownListItem])
    case quote(String)
    case divider
}

enum MarkdownParser {
    static func parse(_ source: String) -> [MarkdownBlock] {
        let normalized = source
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = normalized.components(separatedBy: "\n")
        var blocks: [MarkdownBlock] = []
        var index = 0
        let count = lines.count

        while index < count {
            let line = lines[index]
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty {
                index += 1
                continue
            }

            // Fenced code block. An unclosed fence (while streaming) runs to the end.
            if trimmed.hasPrefix("```") {
                let language = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                var codeLines: [String] = []
                index += 1
                while index < count {
                    let candidate = lines[index]
                    if candidate.trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                        index += 1
                        break
                    }
                    codeLines.append(candidate)
                    index += 1
                }
                blocks.append(.code(language: language.isEmpty ? nil : language, text: codeLines.joined(separator: "\n")))
                continue
            }

            if let heading = parseHeading(trimmed) {
                blocks.append(.heading(level: heading.level, text: heading.text))
                index += 1
                continue
            }

            if isDivider(trimmed) {
                blocks.append(.divider)
                index += 1
                continue
            }

            if trimmed.hasPrefix(">") {
                var quoteLines: [String] = []
                while index < count {
                    let candidate = lines[index].trimmingCharacters(in: .whitespaces)
                    guard candidate.hasPrefix(">") else { break }
                    var body = String(candidate.dropFirst())
                    if body.hasPrefix(" ") { body.removeFirst() }
                    quoteLines.append(body)
                    index += 1
                }
                blocks.append(.quote(quoteLines.joined(separator: "\n")))
                continue
            }

            if parseListItem(line) != nil {
                var items: [MarkdownListItem] = []
                while index < count {
                    let current = lines[index]
                    if let item = parseListItem(current) {
                        items.append(item)
                        index += 1
                    } else if current.trimmingCharacters(in: .whitespaces).isEmpty {
                        break
                    } else if let last = items.last, !startsBlock(current) {
                        items[items.count - 1] = MarkdownListItem(
                            level: last.level,
                            marker: last.marker,
                            text: last.text + " " + current.trimmingCharacters(in: .whitespaces)
                        )
                        index += 1
                    } else {
                        break
                    }
                }
                blocks.append(.list(items: items))
                continue
            }

            var paragraphLines: [String] = []
            while index < count {
                let current = lines[index]
                let trimmedLine = current.trimmingCharacters(in: .whitespaces)
                if trimmedLine.isEmpty || startsBlock(current) { break }
                paragraphLines.append(trimmedLine)
                index += 1
            }
            if paragraphLines.isEmpty {
                index += 1
            } else {
                blocks.append(.paragraph(paragraphLines.joined(separator: " ")))
            }
        }
        return blocks
    }

    private static func startsBlock(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { return true }
        if trimmed.hasPrefix("```") { return true }
        if parseHeading(trimmed) != nil { return true }
        if isDivider(trimmed) { return true }
        if trimmed.hasPrefix(">") { return true }
        if parseListItem(line) != nil { return true }
        return false
    }

    private static func parseHeading(_ line: String) -> (level: Int, text: String)? {
        var level = 0
        var index = line.startIndex
        while index < line.endIndex, line[index] == "#", level < 7 {
            level += 1
            index = line.index(after: index)
        }
        guard level >= 1, level <= 6, index < line.endIndex, line[index] == " " else { return nil }
        var text = String(line[index...]).trimmingCharacters(in: .whitespaces)
        while text.hasSuffix("#") { text.removeLast() }
        text = text.trimmingCharacters(in: .whitespaces)
        return text.isEmpty ? nil : (level, text)
    }

    private static func isDivider(_ line: String) -> Bool {
        let compact = line.filter { !$0.isWhitespace }
        guard compact.count >= 3 else { return false }
        let unique = Set(compact)
        return unique.count == 1 && (unique.first == "-" || unique.first == "*" || unique.first == "_")
    }

    private static func parseListItem(_ line: String) -> MarkdownListItem? {
        let leadingSpaces = line.prefix(while: { $0 == " " || $0 == "\t" }).count
        let level = min(leadingSpaces / 2, 4)
        let rest = line.dropFirst(leadingSpaces)
        guard let first = rest.first else { return nil }

        if first == "-" || first == "*" || first == "+" {
            let after = rest.dropFirst()
            if let space = after.first, space == " " || space == "\t" {
                let text = String(after.dropFirst()).trimmingCharacters(in: .whitespaces)
                if !text.isEmpty {
                    return MarkdownListItem(level: level, marker: "\u{2022}", text: text)
                }
            }
            return nil
        }

        var digits = ""
        var index = rest.startIndex
        while index < rest.endIndex, rest[index].isNumber, digits.count < 4 {
            digits.append(rest[index])
            index = rest.index(after: index)
        }
        if !digits.isEmpty, index < rest.endIndex, rest[index] == "." || rest[index] == ")" {
            index = rest.index(after: index)
            if index < rest.endIndex, rest[index] == " " || rest[index] == "\t" {
                index = rest.index(after: index)
                let text = String(rest[index...]).trimmingCharacters(in: .whitespaces)
                if !text.isEmpty {
                    return MarkdownListItem(level: level, marker: digits + ".", text: text)
                }
            }
        }
        return nil
    }
}

// MARK: - Inline styling

struct InlineStyle {
    var bold = false
    var italic = false
    var code = false
    var strike = false
    var link: URL? = nil
}

enum MarkdownInline {
    static func attributed(
        _ source: String,
        size: CGFloat,
        weight: Font.Weight,
        color: Color,
        design: Font.Design = .default
    ) -> AttributedString {
        var output = AttributedString()
        append(source, to: &output, style: InlineStyle(), size: size, weight: weight, color: color, design: design)
        return output
    }

    private static func flush(
        _ buffer: inout String,
        to output: inout AttributedString,
        style: InlineStyle,
        size: CGFloat,
        weight: Font.Weight,
        color: Color,
        design: Font.Design
    ) {
        guard !buffer.isEmpty else { return }
        output.append(styled(buffer, style: style, size: size, weight: weight, color: color, design: design))
        buffer = ""
    }

    private static func styled(
        _ text: String,
        style: InlineStyle,
        size: CGFloat,
        weight: Font.Weight,
        color: Color,
        design: Font.Design
    ) -> AttributedString {
        var piece = AttributedString(text)
        if style.code {
            piece.font = .system(size: max(size - 1.5, 11), weight: style.bold ? .semibold : .regular, design: .monospaced)
            piece.foregroundColor = color
            piece.backgroundColor = Theme.surfaceAlt
        } else {
            var font = Font.system(size: size, weight: style.bold ? .bold : weight, design: design)
            if style.italic { font = font.italic() }
            piece.font = font
            piece.foregroundColor = style.link != nil ? Theme.accent : color
        }
        if style.strike {
            piece.strikethroughStyle = .single
        }
        if let link = style.link {
            piece.link = link
            piece.underlineStyle = .single
        }
        return piece
    }

    private static func append(
        _ source: String,
        to output: inout AttributedString,
        style: InlineStyle,
        size: CGFloat,
        weight: Font.Weight,
        color: Color,
        design: Font.Design
    ) {
        var buffer = ""
        let chars = Array(source)
        var index = 0

        while index < chars.count {
            let char = chars[index]

            // Backslash escape
            if char == "\\", index + 1 < chars.count {
                let next = chars[index + 1]
                if "\\`*_{}[]()#+-.!~".contains(next) {
                    buffer.append(next)
                    index += 2
                    continue
                }
            }

            // Inline code
            if char == "`" {
                var ticks = 0
                while index + ticks < chars.count, chars[index + ticks] == "`", ticks < 4 { ticks += 1 }
                let fence = String(repeating: "`", count: ticks)
                if let close = findSequence(chars, start: index + ticks, target: fence) {
                    flush(&buffer, to: &output, style: style, size: size, weight: weight, color: color, design: design)
                    var inner = String(chars[(index + ticks)..<close])
                    if inner.hasPrefix(" "), inner.hasSuffix(" "), inner.count > 2 {
                        inner = String(inner.dropFirst().dropLast())
                    }
                    var codeStyle = style
                    codeStyle.code = true
                    output.append(styled(inner, style: codeStyle, size: size, weight: weight, color: color, design: design))
                    index = close + ticks
                    continue
                }
            }

            // Bold / italic
            if char == "*" || char == "_" {
                let isDouble = index + 1 < chars.count && chars[index + 1] == char
                let tokenCount = isDouble ? 2 : 1
                let canOpen = char == "*" || index == 0 || !(chars[index - 1].isLetter || chars[index - 1].isNumber)
                if canOpen, let close = findEmphasisClose(chars, from: index + tokenCount, tokenCount: tokenCount, char: char) {
                    flush(&buffer, to: &output, style: style, size: size, weight: weight, color: color, design: design)
                    var innerStyle = style
                    if isDouble { innerStyle.bold = true } else { innerStyle.italic = true }
                    let inner = String(chars[(index + tokenCount)..<close])
                    append(inner, to: &output, style: innerStyle, size: size, weight: weight, color: color, design: design)
                    index = close + tokenCount
                    continue
                }
            }

            // Strikethrough
            if char == "~", index + 1 < chars.count, chars[index + 1] == "~" {
                if let close = findSequence(chars, start: index + 2, target: "~~"), close > index + 2 {
                    flush(&buffer, to: &output, style: style, size: size, weight: weight, color: color, design: design)
                    var innerStyle = style
                    innerStyle.strike = true
                    append(String(chars[(index + 2)..<close]), to: &output, style: innerStyle, size: size, weight: weight, color: color, design: design)
                    index = close + 2
                    continue
                }
            }

            // Image: show the alt text as a link
            if char == "!", index + 1 < chars.count, chars[index + 1] == "[",
               let link = parseLink(chars, from: index + 1) {
                flush(&buffer, to: &output, style: style, size: size, weight: weight, color: color, design: design)
                var linkStyle = style
                linkStyle.link = URL(string: link.url)
                let label = link.label.isEmpty ? (link.url.isEmpty ? "Image" : "Image link") : link.label
                output.append(styled(label, style: linkStyle, size: size, weight: weight, color: color, design: design))
                index = link.end
                continue
            }

            // Link
            if char == "[", let link = parseLink(chars, from: index) {
                flush(&buffer, to: &output, style: style, size: size, weight: weight, color: color, design: design)
                var linkStyle = style
                linkStyle.link = URL(string: link.url)
                let label = link.label.isEmpty ? link.url : link.label
                if !label.isEmpty {
                    output.append(styled(label, style: linkStyle, size: size, weight: weight, color: color, design: design))
                }
                index = link.end
                continue
            }

            buffer.append(char)
            index += 1
        }
        flush(&buffer, to: &output, style: style, size: size, weight: weight, color: color, design: design)
    }

    private static func findSequence(_ chars: [Character], start: Int, target: String) -> Int? {
        let goal = Array(target)
        guard !goal.isEmpty, start <= chars.count - goal.count else { return nil }
        var position = start
        while position <= chars.count - goal.count {
            var matched = true
            for offset in 0..<goal.count where chars[position + offset] != goal[offset] {
                matched = false
                break
            }
            if matched { return position }
            position += 1
        }
        return nil
    }

    private static func findEmphasisClose(_ chars: [Character], from start: Int, tokenCount: Int, char: Character) -> Int? {
        guard start < chars.count else { return nil }
        var position = start
        while position < chars.count {
            if chars[position] == char {
                if tokenCount == 2 {
                    if position + 1 < chars.count, chars[position + 1] == char, position > start {
                        return position
                    }
                } else {
                    let doubled = position + 1 < chars.count && chars[position + 1] == char
                    if !doubled, position > start {
                        if char == "_", position + 1 < chars.count, chars[position + 1].isLetter || chars[position + 1].isNumber {
                            position += 1
                            continue
                        }
                        return position
                    }
                }
            }
            position += 1
        }
        return nil
    }

    private static func parseLink(_ chars: [Character], from start: Int) -> (label: String, url: String, end: Int)? {
        guard start < chars.count, chars[start] == "[" else { return nil }
        var index = start + 1
        var depth = 1
        var labelEnd: Int? = nil
        while index < chars.count {
            if chars[index] == "[" { depth += 1 }
            if chars[index] == "]" {
                depth -= 1
                if depth == 0 {
                    labelEnd = index
                    break
                }
            }
            index += 1
        }
        guard let labelEnd, labelEnd + 1 < chars.count, chars[labelEnd + 1] == "(" else { return nil }
        var cursor = labelEnd + 2
        var parens = 1
        var urlEnd: Int? = nil
        while cursor < chars.count {
            if chars[cursor] == "(" { parens += 1 }
            if chars[cursor] == ")" {
                parens -= 1
                if parens == 0 {
                    urlEnd = cursor
                    break
                }
            }
            cursor += 1
        }
        guard let urlEnd else { return nil }
        let label = String(chars[(start + 1)..<labelEnd])
        var urlString = String(chars[(labelEnd + 2)..<urlEnd]).trimmingCharacters(in: .whitespaces)
        if let space = urlString.firstIndex(of: " ") {
            urlString = String(urlString[..<space])
        }
        if let scheme = URL(string: urlString)?.scheme?.lowercased(), scheme == "http" || scheme == "https" {
            return (label, urlString, urlEnd + 1)
        }
        return (label, "", urlEnd + 1)
    }
}

// MARK: - Views

struct MarkdownView: View {
    let text: String

    var body: some View {
        let blocks = MarkdownParser.parse(text)
        VStack(alignment: .leading, spacing: 10) {
            ForEach(blocks.indices, id: \.self) { index in
                blockView(blocks[index])
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func headingSize(_ level: Int) -> CGFloat {
        if level <= 1 { return 23 }
        if level == 2 { return 20 }
        if level == 3 { return 18 }
        return 16.5
    }

    @ViewBuilder
    private func blockView(_ block: MarkdownBlock) -> some View {
        switch block {
        case .paragraph(let value):
            Text(MarkdownInline.attributed(value, size: 16.5, weight: .regular, color: Theme.textPrimary))
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)

        case .heading(let level, let value):
            Text(MarkdownInline.attributed(value, size: headingSize(level), weight: .bold, color: Theme.textPrimary, design: .rounded))
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
                .frame(maxWidth: .infinity, alignment: .leading)

        case .code(let language, let value):
            CodeBlockView(language: language, code: value)

        case .list(let items):
            VStack(alignment: .leading, spacing: 5) {
                ForEach(items.indices, id: \.self) { index in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(items[index].marker)
                            .font(.system(size: 15))
                            .foregroundStyle(Theme.textSecondary)
                            .frame(minWidth: 18, alignment: .trailing)
                        Text(MarkdownInline.attributed(items[index].text, size: 16.5, weight: .regular, color: Theme.textPrimary))
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    .padding(.leading, CGFloat(items[index].level) * 14)
                }
            }

        case .quote(let value):
            HStack(alignment: .top, spacing: 10) {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(Theme.accent.opacity(0.6))
                    .frame(width: 3)
                Text(MarkdownInline.attributed(value, size: 16, weight: .regular, color: Theme.textSecondary))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .fixedSize(horizontal: false, vertical: true)

        case .divider:
            Rectangle()
                .fill(Theme.border)
                .frame(height: 1)
        }
    }
}

struct CodeBlockView: View {
    let language: String?
    let code: String
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text((language ?? "code").lowercased())
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.codeText.opacity(0.65))
                    .lineLimit(1)
                Spacer(minLength: 8)
                Button {
                    UIPasteboard.general.string = code
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 10, weight: .semibold))
                        Text(copied ? "Copied" : "Copy")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(Theme.codeText.opacity(0.75))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.white.opacity(0.08)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Copy code")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Theme.codeHeader)

            ScrollView(.horizontal, showsIndicators: false) {
                Text(code.isEmpty ? " " : code)
                    .font(.system(size: 13.5, weight: .regular, design: .monospaced))
                    .foregroundStyle(Theme.codeText)
                    .lineSpacing(4)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(12)
            }
        }
        .background(Theme.codeBg)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.white.opacity(0.06), lineWidth: 1)
        )
    }
}
