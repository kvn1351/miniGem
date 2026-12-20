import AppKit
import SwiftUI

struct MarkdownThreadView: View {
    let markdown: String
    var onOpenLink: ((URL) -> Void)? = nil
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(Self.parseBlocks(markdown).enumerated()), id: \.offset) { _, block in
                switch block {
                case .code(let lang, let content):
                    CodeBlockCard(language: lang, code: content)
                case .heading(let level, let text):
                    inlineView(text, fontSize: headingSize(level), weight: .semibold)
                        .padding(.top, level <= 2 ? 4 : 2)
                case .quote(let text):
                    HStack(alignment: .top, spacing: 8) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color(red: 0.34, green: 0.56, blue: 1.0).opacity(0.65))
                            .frame(width: 3)
                        inlineView(text, fontSize: 13.5, weight: .regular, isSecondary: true)
                    }
                    .padding(.vertical, 2)
                case .list(let items):
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(item.marker)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(.secondary)
                                    .frame(minWidth: item.ordered ? 18 : 10, alignment: .trailing)
                                inlineView(item.text, fontSize: 13.5, weight: .regular)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.leading, CGFloat(item.indent) * 12)
                        }
                    }
                case .table(let headers, let rows):
                    MarkdownTableView(headers: headers, rows: rows, onOpenLink: handleOpenLink)
                case .divider:
                    Divider().opacity(0.35).padding(.vertical, 2)
                case .paragraph(let text):
                    inlineView(text, fontSize: 13.5, weight: .regular, lineSpacing: 3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .textSelection(.enabled)
        .environment(\.openURL, OpenURLAction { url in
            handleOpenLink(url)
            return .handled
        })
    }

    private func handleOpenLink(_ url: URL) {
        if let onOpenLink {
            onOpenLink(url)
        } else {
            NSWorkspace.shared.open(url)
        }
    }

    private func headingSize(_ level: Int) -> CGFloat {
        switch level {
        case 1: return 17
        case 2: return 15.5
        case 3: return 14.5
        default: return 13.5
        }
    }

    @ViewBuilder
    private func inlineView(
        _ text: String,
        fontSize: CGFloat,
        weight: Font.Weight,
        isSecondary: Bool = false,
        lineSpacing: CGFloat = 2
    ) -> some View {
        Self.inlineMarkdownView(
            text,
            fontSize: fontSize,
            weight: weight,
            isSecondary: isSecondary,
            lineSpacing: lineSpacing,
            onOpenLink: handleOpenLink
        )
    }

    private static let linkDetector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
    private static let codeWrappedMdLinkRegex = try? NSRegularExpression(pattern: #"`\[([^\]]+)\]\((https?://[^\s)]+)\)`"#)
    private static let codeWrappedURLRegex = try? NSRegularExpression(pattern: #"`(https?://[^\s`]+)`"#)

    static func parseInlineAttributed(_ raw: String) -> (AttributedString, Bool) {
        var text = raw
        if let regex = codeWrappedMdLinkRegex {
            let range = NSRange(text.startIndex..., in: text)
            text = regex.stringByReplacingMatches(in: text, range: range, withTemplate: "[$1]($2)")
        }
        if let regex = codeWrappedURLRegex {
            let range = NSRange(text.startIndex..., in: text)
            text = regex.stringByReplacingMatches(in: text, range: range, withTemplate: "[$1]($1)")
        }

        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace
        )
        var attr = (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)

        // Linkify any remaining bare http(s) URLs that weren't already wrapped in markdown link syntax
        if let detector = linkDetector {
            let plain = String(attr.characters)
            let matches = detector.matches(in: plain, range: NSRange(plain.startIndex..., in: plain))
            for match in matches {
                guard let url = match.url,
                      let scheme = url.scheme?.lowercased(),
                      scheme == "http" || scheme == "https",
                      let swiftRange = Range(match.range, in: plain),
                      let lower = AttributedString.Index(swiftRange.lowerBound, within: attr),
                      let upper = AttributedString.Index(swiftRange.upperBound, within: attr) else {
                    continue
                }
                if attr[lower..<upper].link == nil {
                    attr[lower..<upper].link = url
                }
            }
        }

        var hasLink = false
        for run in attr.runs where run.link != nil {
            hasLink = true
            attr[run.range].foregroundColor = Color(red: 0.20, green: 0.50, blue: 1.0)
            attr[run.range].underlineStyle = .single
        }

        return (attr, hasLink)
    }

    @ViewBuilder
    static func inlineMarkdownView(
        _ raw: String,
        fontSize: CGFloat,
        weight: Font.Weight,
        isSecondary: Bool = false,
        lineSpacing: CGFloat = 2,
        onOpenLink: @escaping (URL) -> Void
    ) -> some View {
        let (attr, hasLink) = parseInlineAttributed(raw)
        if hasLink {
            LinkableMarkdownTextView(
                attributed: attr,
                fontSize: fontSize,
                nsWeight: nsFontWeight(from: weight),
                isSecondary: isSecondary,
                lineSpacing: lineSpacing,
                onOpenLink: onOpenLink
            )
        } else {
            Text(attr)
                .font(.system(size: fontSize, weight: weight))
                .foregroundStyle(isSecondary ? .secondary : .primary)
                .lineSpacing(lineSpacing)
        }
    }

    private static func nsFontWeight(from weight: Font.Weight) -> NSFont.Weight {
        switch weight {
        case .semibold: return .semibold
        case .bold: return .bold
        case .medium: return .medium
        default: return .regular
        }
    }

    // MARK: - Lightweight Block Parser

    enum Block {
        case paragraph(String)
        case heading(Int, String)
        case code(String, String)
        case quote(String)
        case list([ListItem])
        case table([String], [[String]])
        case divider
    }

    struct ListItem {
        let indent: Int
        let ordered: Bool
        let marker: String
        let text: String
    }

    static func parseBlocks(_ input: String) -> [Block] {
        let lines = input.components(separatedBy: "\n")
        var blocks: [Block] = []
        var i = 0

        while i < lines.count {
            let line = lines[i]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.isEmpty {
                i += 1
                continue
            }

            // Fenced code block
            if trimmed.hasPrefix("```") {
                let lang = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                i += 1
                var codeLines: [String] = []
                while i < lines.count && !lines[i].trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                    codeLines.append(lines[i])
                    i += 1
                }
                if i < lines.count { i += 1 }
                blocks.append(.code(lang, codeLines.joined(separator: "\n")))
                continue
            }

            // Horizontal rule
            if trimmed == "---" || trimmed == "***" || trimmed == "___" {
                blocks.append(.divider)
                i += 1
                continue
            }

            // Heading
            if let heading = parseHeading(trimmed) {
                blocks.append(.heading(heading.0, heading.1))
                i += 1
                continue
            }

            // Blockquote
            if trimmed.hasPrefix(">") {
                var quoteLines: [String] = []
                while i < lines.count {
                    let t = lines[i].trimmingCharacters(in: .whitespaces)
                    guard t.hasPrefix(">") else { break }
                    let stripped = t.dropFirst().trimmingCharacters(in: .whitespaces)
                    quoteLines.append(stripped)
                    i += 1
                }
                blocks.append(.quote(quoteLines.joined(separator: "\n")))
                continue
            }

            // Markdown pipe table
            if trimmed.hasPrefix("|"), i + 1 < lines.count, isTableSeparator(lines[i + 1]) {
                let headers = splitTableRow(trimmed)
                i += 2
                var rows: [[String]] = []
                while i < lines.count {
                    let t = lines[i].trimmingCharacters(in: .whitespaces)
                    guard t.hasPrefix("|") else { break }
                    rows.append(splitTableRow(t))
                    i += 1
                }
                blocks.append(.table(headers, rows))
                continue
            }

            // List
            if parseListItem(line) != nil {
                var items: [ListItem] = []
                while i < lines.count, let item = parseListItem(lines[i]) {
                    items.append(item)
                    i += 1
                }
                blocks.append(.list(items))
                continue
            }

            // Paragraph
            var paraLines: [String] = []
            while i < lines.count {
                let cur = lines[i]
                let curTrim = cur.trimmingCharacters(in: .whitespaces)
                if curTrim.isEmpty || curTrim.hasPrefix("```") || curTrim.hasPrefix(">")
                    || parseHeading(curTrim) != nil || parseListItem(cur) != nil
                    || curTrim == "---" || (curTrim.hasPrefix("|") && i + 1 < lines.count && isTableSeparator(lines[i + 1])) {
                    break
                }
                paraLines.append(cur)
                i += 1
            }
            blocks.append(.paragraph(paraLines.joined(separator: "\n")))
        }

        return blocks
    }

    private static func parseHeading(_ line: String) -> (Int, String)? {
        var hashes = 0
        for ch in line {
            if ch == "#" { hashes += 1 } else { break }
        }
        guard (1...6).contains(hashes) else { return nil }
        let rest = line.dropFirst(hashes)
        guard rest.first == " " else { return nil }
        return (hashes, String(rest.dropFirst()).trimmingCharacters(in: .whitespaces))
    }

    private static func parseListItem(_ line: String) -> ListItem? {
        let leadingSpaces = line.prefix { $0 == " " }.count
        let indent = leadingSpaces / 2
        let trimmed = String(line.dropFirst(leadingSpaces))

        if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("• ") {
            return ListItem(indent: indent, ordered: false, marker: "•", text: String(trimmed.dropFirst(2)))
        }
        if let dotIndex = trimmed.firstIndex(of: "."), dotIndex != trimmed.startIndex {
            let numPart = trimmed[..<dotIndex]
            let afterDot = trimmed.index(after: dotIndex)
            if numPart.allSatisfy(\.isNumber), afterDot < trimmed.endIndex, trimmed[afterDot] == " " {
                let rest = String(trimmed[trimmed.index(after: afterDot)...])
                return ListItem(indent: indent, ordered: true, marker: "\(numPart).", text: rest)
            }
        }
        return nil
    }

    private static func isTableSeparator(_ line: String) -> Bool {
        let t = line.trimmingCharacters(in: .whitespaces)
        guard t.hasPrefix("|") && t.contains("---") else { return false }
        let allowed = CharacterSet(charactersIn: "|:- ")
        return t.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    private static func splitTableRow(_ line: String) -> [String] {
        var s = line.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("|") { s.removeFirst() }
        if s.hasSuffix("|") && !s.hasSuffix("\\|") { s.removeLast() }
        var cells: [String] = []
        var current = ""
        var escaped = false
        for ch in s {
            if escaped {
                if ch != "|" { current.append("\\") }
                current.append(ch)
                escaped = false
            } else if ch == "\\" {
                escaped = true
            } else if ch == "|" {
                cells.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
            } else {
                current.append(ch)
            }
        }
        if escaped { current.append("\\") }
        cells.append(current.trimmingCharacters(in: .whitespaces))
        return cells
    }
}

@MainActor
private final class CopyFeedbackStore: ObservableObject {
    @Published var copied = false

    func triggerCopy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        copied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in
            self?.copied = false
        }
    }
}

private struct CodeBlockCard: View {
    let language: String
    let code: String
    @StateObject private var feedback = CopyFeedbackStore()
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(language.isEmpty ? "code" : language)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    feedback.triggerCopy(code)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: feedback.copied ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 10.5, weight: .medium))
                        Text(feedback.copied ? "Copied" : "Copy")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .foregroundStyle(feedback.copied ? Color.green : Color.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(.primary.opacity(0.06), in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.primary.opacity(colorScheme == .dark ? 0.08 : 0.05))

            ScrollView(.horizontal, showsIndicators: false) {
                Text(code)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.primary.opacity(0.92))
                    .padding(10)
                    .textSelection(.enabled)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(colorScheme == .dark ? Color.black.opacity(0.32) : Color.black.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(.primary.opacity(0.10), lineWidth: 0.75)
        )
    }
}

private struct MarkdownTableView: View {
    let headers: [String]
    let rows: [[String]]
    let onOpenLink: (URL) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                GridRow {
                    ForEach(Array(headers.enumerated()), id: \.offset) { _, header in
                        MarkdownThreadView.inlineMarkdownView(
                            header,
                            fontSize: 12,
                            weight: .semibold,
                            isSecondary: true,
                            lineSpacing: 1,
                            onOpenLink: onOpenLink
                        )
                    }
                }
                Divider().opacity(0.3)
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    GridRow {
                        ForEach(0..<headers.count, id: \.self) { col in
                            MarkdownThreadView.inlineMarkdownView(
                                col < row.count ? row[col] : "",
                                fontSize: 12.5,
                                weight: .regular,
                                isSecondary: false,
                                lineSpacing: 1,
                                onOpenLink: onOpenLink
                            )
                        }
                    }
                }
            }
            .padding(10)
        }
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.primary.opacity(0.04)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.primary.opacity(0.09), lineWidth: 0.75))
    }
}

// MARK: - Native AppKit Link-Hover TextView (shows pointingHand cursor even in non-activating floating panels)

private final class HoverLinkTextView: NSTextView {
    private var hoverTrackingArea: NSTrackingArea?
    private var isOverLink = false

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverTrackingArea {
            removeTrackingArea(hoverTrackingArea)
        }
        let area = NSTrackingArea(
            rect: .zero,
            options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        hoverTrackingArea = area
    }

    override func mouseMoved(with event: NSEvent) {
        updateCursor(for: event)
        super.mouseMoved(with: event)
    }

    override func mouseEntered(with event: NSEvent) {
        updateCursor(for: event)
        super.mouseEntered(with: event)
    }

    override func mouseExited(with event: NSEvent) {
        if isOverLink {
            isOverLink = false
            NSCursor.arrow.set()
        }
        super.mouseExited(with: event)
    }

    private func updateCursor(for event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let overLink = linkAt(point: point) != nil
        if overLink {
            isOverLink = true
            NSCursor.pointingHand.set()
        } else if isOverLink {
            isOverLink = false
            NSCursor.iBeam.set()
        }
    }

    private func linkAt(point: NSPoint) -> URL? {
        guard let layoutManager = layoutManager,
              let textContainer = textContainer,
              let storage = textStorage,
              storage.length > 0 else { return nil }
        let containerPoint = NSPoint(
            x: point.x - textContainerOrigin.x,
            y: point.y - textContainerOrigin.y
        )
        var fraction: CGFloat = 0
        let glyphIndex = layoutManager.glyphIndex(
            for: containerPoint,
            in: textContainer,
            fractionOfDistanceThroughGlyph: &fraction
        )
        let glyphRect = layoutManager.boundingRect(forGlyphRange: NSRange(location: glyphIndex, length: 1), in: textContainer)
        guard glyphRect.contains(containerPoint) else { return nil }
        let charIndex = layoutManager.characterIndexForGlyph(at: glyphIndex)
        guard charIndex < storage.length else { return nil }
        let value = storage.attribute(.link, at: charIndex, effectiveRange: nil)
        if let url = value as? URL { return url }
        if let str = value as? String { return URL(string: str) }
        return nil
    }
}

private struct LinkableMarkdownTextView: NSViewRepresentable {
    let attributed: AttributedString
    let fontSize: CGFloat
    let nsWeight: NSFont.Weight
    let isSecondary: Bool
    let lineSpacing: CGFloat
    let onOpenLink: (URL) -> Void

    final class Coordinator: NSObject, NSTextViewDelegate {
        var onOpenLink: (URL) -> Void

        init(onOpenLink: @escaping (URL) -> Void) {
            self.onOpenLink = onOpenLink
        }

        func textView(_ textView: NSTextView, clickedOnLink link: Any, at charIndex: Int) -> Bool {
            let url: URL?
            if let u = link as? URL {
                url = u
            } else if let s = link as? String {
                url = URL(string: s)
            } else {
                url = nil
            }
            guard let url else { return false }
            onOpenLink(url)
            return true
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onOpenLink: onOpenLink)
    }

    func makeNSView(context: Context) -> HoverLinkTextView {
        let tv = HoverLinkTextView(frame: .zero)
        tv.isEditable = false
        tv.isSelectable = true
        tv.drawsBackground = false
        tv.isHorizontallyResizable = false
        tv.isVerticallyResizable = false
        tv.textContainerInset = .zero
        tv.textContainer?.lineFragmentPadding = 0
        tv.textContainer?.widthTracksTextView = false
        tv.delegate = context.coordinator
        tv.linkTextAttributes = [
            .foregroundColor: NSColor(red: 0.20, green: 0.50, blue: 1.0, alpha: 1.0),
            .underlineStyle: NSUnderlineStyle.single.rawValue,
            .cursor: NSCursor.pointingHand,
        ]
        tv.textStorage?.setAttributedString(buildNSAttributedString())
        return tv
    }

    func updateNSView(_ tv: HoverLinkTextView, context: Context) {
        context.coordinator.onOpenLink = onOpenLink
        let next = buildNSAttributedString()
        if tv.attributedString() != next {
            tv.textStorage?.setAttributedString(next)
            tv.invalidateIntrinsicContentSize()
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView tv: HoverLinkTextView, context: Context) -> CGSize? {
        guard let tc = tv.textContainer, let lm = tv.layoutManager else { return nil }
        let targetWidth = proposal.width ?? CGFloat.greatestFiniteMagnitude
        tc.containerSize = NSSize(width: max(1, targetWidth), height: CGFloat.greatestFiniteMagnitude)
        lm.ensureLayout(for: tc)
        let used = lm.usedRect(for: tc)
        let w = proposal.width != nil ? min(targetWidth, ceil(used.width)) : ceil(used.width)
        return CGSize(width: max(1, w), height: max(ceil(used.height), ceil(fontSize + 3)))
    }

    private func buildNSAttributedString() -> NSAttributedString {
        let result = NSMutableAttributedString()
        let baseFont = NSFont.systemFont(ofSize: fontSize, weight: nsWeight)
        let baseColor = isSecondary ? NSColor.secondaryLabelColor : NSColor.labelColor
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = lineSpacing

        for run in attributed.runs {
            let chunk = String(attributed[run.range].characters)
            var font = baseFont
            var attrs: [NSAttributedString.Key: Any] = [
                .foregroundColor: baseColor,
                .paragraphStyle: paragraph,
            ]
            if let intent = run.inlinePresentationIntent {
                if intent.contains(.code) {
                    font = NSFont.monospacedSystemFont(ofSize: max(10, fontSize - 0.5), weight: nsWeight)
                    attrs[.backgroundColor] = NSColor.labelColor.withAlphaComponent(0.07)
                } else {
                    if intent.contains(.stronglyEmphasized) {
                        font = NSFontManager.shared.convert(font, toHaveTrait: .boldFontMask)
                    }
                    if intent.contains(.emphasized) {
                        font = NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask)
                    }
                }
                if intent.contains(.strikethrough) {
                    attrs[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
                }
            }
            attrs[.font] = font

            if let url = run.link {
                attrs[.link] = url
                attrs[.foregroundColor] = NSColor(red: 0.20, green: 0.50, blue: 1.0, alpha: 1.0)
                attrs[.underlineStyle] = NSUnderlineStyle.single.rawValue
                attrs[.cursor] = NSCursor.pointingHand
            }
            result.append(NSAttributedString(string: chunk, attributes: attrs))
        }
        return result
    }
}
