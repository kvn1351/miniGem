import AppKit
import SwiftUI

// MARK: - Memoized Markdown Parsing Cache

private final class BlockBox: NSObject {
    let blocks: [MarkdownThreadView.Block]
    init(_ blocks: [MarkdownThreadView.Block]) { self.blocks = blocks }
}

private final class InlineBox: NSObject {
    let attributed: AttributedString
    let hasLink: Bool
    init(_ attributed: AttributedString, _ hasLink: Bool) {
        self.attributed = attributed
        self.hasLink = hasLink
    }
}

private enum MarkdownCache {
    static let blocks: NSCache<NSString, BlockBox> = {
        let c = NSCache<NSString, BlockBox>()
        c.countLimit = 128
        return c
    }()

    static let inline: NSCache<NSString, InlineBox> = {
        let c = NSCache<NSString, InlineBox>()
        c.countLimit = 512
        return c
    }()
}

struct MarkdownThreadView: View {
    let markdown: String
    var onOpenLink: ((URL) -> Void)? = nil

    var body: some View {
        let blocks = Self.cachedBlocks(markdown)
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                blockView(block)
            }
        }
        .textSelection(.enabled)
        .environment(\.openURL, OpenURLAction { url in
            handleOpenLink(url)
            return .handled
        })
    }

    private func blockView(_ block: Block) -> AnyView {
        switch block {
        case .code(let lang, let content):
            return AnyView(CodeBlockCard(language: lang, code: content))
        case .heading(let level, let text):
            return AnyView(
                inlineView(text, fontSize: headingSize(level), weight: .semibold)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, level <= 2 ? 4 : 2)
            )
        case .quote(let innerBlocks):
            return AnyView(
                HStack(alignment: .top, spacing: 8) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color(red: 0.34, green: 0.56, blue: 1.0).opacity(0.65))
                        .frame(width: 3)
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(innerBlocks.enumerated()), id: \.offset) { _, inner in
                            if case .paragraph(let p) = inner {
                                inlineView(p, fontSize: 13.5, weight: .regular, isSecondary: true)
                                    .fixedSize(horizontal: false, vertical: true)
                            } else {
                                blockView(inner)
                            }
                        }
                    }
                }
                .padding(.vertical, 2)
            )
        case .list(let items):
            return AnyView(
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
            )
        case .table(let headers, let rows):
            return AnyView(MarkdownTableView(headers: headers, rows: rows, onOpenLink: handleOpenLink))
        case .divider:
            return AnyView(Divider().opacity(0.35).padding(.vertical, 2))
        case .paragraph(let text):
            return AnyView(
                inlineView(text, fontSize: 13.5, weight: .regular, lineSpacing: 3)
                    .fixedSize(horizontal: false, vertical: true)
            )
        }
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
    // Allows balanced parentheses inside URLs (e.g. Wikipedia links)
    private static let codeWrappedMdLinkRegex = try? NSRegularExpression(
        pattern: #"`\[([^\]]+)\]\((https?://(?:[^\s()]+|\([^\s()]*\))+)\)`"#
    )
    private static let codeWrappedURLRegex = try? NSRegularExpression(pattern: #"`(https?://[^\s`]+)`"#)

    static func parseInlineAttributed(_ raw: String) -> (AttributedString, Bool) {
        let key = raw as NSString
        if let cached = MarkdownCache.inline.object(forKey: key) {
            return (cached.attributed, cached.hasLink)
        }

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

        // Linkify bare http(s) URLs outside inline code spans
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
                let slice = attr[lower..<upper]
                let insideCode = slice.runs.contains { $0.inlinePresentationIntent?.contains(.code) == true }
                if !insideCode && slice.link == nil {
                    attr[lower..<upper].link = url
                }
            }
        }

        let hasLink = attr.runs.contains { $0.link != nil }
        MarkdownCache.inline.setObject(InlineBox(attr, hasLink), forKey: key)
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
            .alignmentGuide(.firstTextBaseline) { _ in ceil(fontSize * 0.92) }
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
        case quote([Block])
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

    static func cachedBlocks(_ input: String) -> [Block] {
        let key = input as NSString
        if let cached = MarkdownCache.blocks.object(forKey: key) {
            return cached.blocks
        }
        let parsed = parseBlocks(input)
        MarkdownCache.blocks.setObject(BlockBox(parsed), forKey: key)
        return parsed
    }

    static func parseBlocks(_ input: String) -> [Block] {
        let normalized = input
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = normalized.components(separatedBy: "\n")
        var blocks: [Block] = []
        var i = 0

        while i < lines.count {
            let line = lines[i]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.isEmpty {
                i += 1
                continue
            }

            // Fenced code block (matches exact opening backtick count >= 3)
            if let fenceCount = openingFenceCount(trimmed) {
                let lang = String(trimmed.dropFirst(fenceCount)).trimmingCharacters(in: .whitespaces)
                let closingFence = String(repeating: "`", count: fenceCount)
                i += 1
                var codeLines: [String] = []
                while i < lines.count {
                    let t = lines[i].trimmingCharacters(in: .whitespaces)
                    if t.hasPrefix(closingFence) && t.allSatisfy({ $0 == "`" }) && t.count >= fenceCount {
                        break
                    }
                    codeLines.append(lines[i])
                    i += 1
                }
                if i < lines.count { i += 1 }
                blocks.append(.code(lang, codeLines.joined(separator: "\n")))
                continue
            }

            // Horizontal rule
            if isDivider(trimmed) {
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

            // Blockquote (recursively parses inner lists, headings, code blocks, paragraphs)
            if trimmed.hasPrefix(">") {
                var quoteLines: [String] = []
                while i < lines.count {
                    let t = lines[i].trimmingCharacters(in: .whitespaces)
                    guard t.hasPrefix(">") else { break }
                    var rest = t.dropFirst()
                    if rest.first == " " { rest = rest.dropFirst() }
                    quoteLines.append(String(rest))
                    i += 1
                }
                let inner = parseBlocks(quoteLines.joined(separator: "\n"))
                if !inner.isEmpty {
                    blocks.append(.quote(inner))
                }
                continue
            }

            // Markdown pipe table
            if trimmed.contains("|"), i + 1 < lines.count, isTableSeparator(lines[i + 1]) {
                var headers = splitTableRow(trimmed)
                i += 2
                var rows: [[String]] = []
                while i < lines.count {
                    let t = lines[i].trimmingCharacters(in: .whitespaces)
                    guard !t.isEmpty && t.contains("|") else { break }
                    rows.append(splitTableRow(t))
                    i += 1
                }
                let colCount = max(headers.count, rows.map(\.count).max() ?? 0)
                if headers.count < colCount {
                    headers.append(contentsOf: repeatElement("", count: colCount - headers.count))
                }
                for idx in rows.indices where rows[idx].count < colCount {
                    rows[idx].append(contentsOf: repeatElement("", count: colCount - rows[idx].count))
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
                if curTrim.isEmpty || openingFenceCount(curTrim) != nil || curTrim.hasPrefix(">")
                    || parseHeading(curTrim) != nil || parseListItem(cur) != nil
                    || isDivider(curTrim)
                    || (curTrim.contains("|") && i + 1 < lines.count && isTableSeparator(lines[i + 1])) {
                    break
                }
                paraLines.append(cur)
                i += 1
            }
            blocks.append(.paragraph(paraLines.joined(separator: "\n")))
        }

        return blocks
    }

    private static func openingFenceCount(_ trimmed: String) -> Int? {
        let count = trimmed.prefix { $0 == "`" }.count
        return count >= 3 ? count : nil
    }

    private static func isDivider(_ trimmed: String) -> Bool {
        let stripped = trimmed.replacingOccurrences(of: " ", with: "")
        guard stripped.count >= 3 else { return false }
        return stripped.allSatisfy { $0 == "-" }
            || stripped.allSatisfy { $0 == "*" }
            || stripped.allSatisfy { $0 == "_" }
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
        var spaces = 0
        var idx = line.startIndex
        while idx < line.endIndex {
            let ch = line[idx]
            if ch == " " {
                spaces += 1
            } else if ch == "\t" {
                spaces += 2
            } else {
                break
            }
            idx = line.index(after: idx)
        }
        let indent = spaces / 2
        let trimmed = String(line[idx...])

        if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("+ ") || trimmed.hasPrefix("• ") {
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

    static func isTableSeparator(_ line: String) -> Bool {
        let t = line.trimmingCharacters(in: .whitespaces)
        guard t.contains("-") && t.contains("|") else { return false }
        let allowed = CharacterSet(charactersIn: "|:- ")
        guard t.unicodeScalars.allSatisfy({ allowed.contains($0) }) else { return false }
        let cells = splitTableRow(t)
        return !cells.isEmpty && cells.allSatisfy { cell in
            let core = cell.trimmingCharacters(in: CharacterSet(charactersIn: ": "))
            return !core.isEmpty && core.allSatisfy { $0 == "-" }
        }
    }

    static func splitTableRow(_ line: String) -> [String] {
        var s = line.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("|") { s.removeFirst() }
        // Strip trailing unescaped pipe (count preceding backslashes)
        if s.hasSuffix("|") {
            let withoutPipe = s.dropLast()
            var backslashes = 0
            for ch in withoutPipe.reversed() {
                if ch == "\\" { backslashes += 1 } else { break }
            }
            if backslashes.isMultiple(of: 2) {
                s = String(withoutPipe)
            }
        }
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
    private var token = UUID()

    func triggerCopy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        let current = UUID()
        token = current
        copied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in
            if self?.token == current {
                self?.copied = false
            }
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

    private var columnCount: Int { headers.count }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 8) {
                GridRow {
                    ForEach(0..<columnCount, id: \.self) { col in
                        MarkdownThreadView.inlineMarkdownView(
                            col < headers.count ? headers[col] : "",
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
                        ForEach(0..<columnCount, id: \.self) { col in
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
            .fixedSize(horizontal: false, vertical: true)
            .padding(10)
            // Give the grid a finite width so prose wraps. Only wide tables need to scroll.
            .containerRelativeFrame(.horizontal, alignment: .leading) { width, _ in
                max(width, CGFloat(columnCount) * 132)
            }
        }
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.primary.opacity(0.04)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.primary.opacity(0.09), lineWidth: 0.75))
    }
}

// MARK: - Native AppKit Link-Hover TextView (safe layout, dynamic appearance, pointingHand cursor)

private final class HoverLinkTextView: NSTextView {
    var onAppearanceChange: (() -> Void)?
    private var hoverTrackingArea: NSTrackingArea?
    private var isOverLink = false

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        if newSize.width.isFinite && newSize.width > 0 {
            textContainer?.containerSize = NSSize(width: newSize.width, height: 100_000)
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        onAppearanceChange?()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil && isOverLink {
            isOverLink = false
            NSCursor.arrow.set()
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverTrackingArea {
            removeTrackingArea(hoverTrackingArea)
        }
        let area = NSTrackingArea(
            rect: .zero,
            options: [.mouseMoved, .mouseEnteredAndExited, .cursorUpdate, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        hoverTrackingArea = area
    }

    override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        updateCursor(for: event)
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        updateCursor(for: event)
    }

    override func cursorUpdate(with event: NSEvent) {
        if isOverOwnWindow && linkAt(point: convert(event.locationInWindow, from: nil)) != nil {
            isOverLink = true
            NSCursor.pointingHand.set()
        } else {
            super.cursorUpdate(with: event)
        }
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        if isOverLink {
            isOverLink = false
            if isOverOwnWindow {
                NSCursor.arrow.set()
            }
        }
    }

    private var isOverOwnWindow: Bool {
        guard let window, window.isVisible else { return false }
        let topWindowNum = NSWindow.windowNumber(at: NSEvent.mouseLocation, belowWindowWithWindowNumber: 0)
        return topWindowNum == window.windowNumber
    }

    private func updateCursor(for event: NSEvent) {
        guard isOverOwnWindow else {
            isOverLink = false
            return
        }
        let point = convert(event.locationInWindow, from: nil)
        if linkAt(point: point) != nil {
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
        layoutManager.ensureLayout(for: textContainer)
        let glyphCount = layoutManager.numberOfGlyphs
        guard glyphCount > 0 else { return nil }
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
        guard glyphIndex < glyphCount else { return nil }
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

    @Environment(\.colorScheme) private var colorScheme

    final class Coordinator: NSObject, NSTextViewDelegate {
        var onOpenLink: (URL) -> Void
        var lastAttributed: AttributedString?
        var lastColorScheme: ColorScheme?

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
            // Reset cursor before dismissing panel so pointingHand is never left stuck
            NSCursor.arrow.set()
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
            .foregroundColor: NSColor.linkColor,
            .underlineStyle: NSUnderlineStyle.single.rawValue,
            .cursor: NSCursor.pointingHand,
        ]
        tv.onAppearanceChange = { [weak tv] in
            guard let tv else { return }
            applyContent(to: tv)
        }
        applyContent(to: tv)
        context.coordinator.lastAttributed = attributed
        context.coordinator.lastColorScheme = colorScheme
        return tv
    }

    func updateNSView(_ tv: HoverLinkTextView, context: Context) {
        context.coordinator.onOpenLink = onOpenLink
        tv.onAppearanceChange = { [weak tv] in
            guard let tv else { return }
            applyContent(to: tv)
        }
        if context.coordinator.lastAttributed != attributed || context.coordinator.lastColorScheme != colorScheme {
            applyContent(to: tv)
            context.coordinator.lastAttributed = attributed
            context.coordinator.lastColorScheme = colorScheme
            tv.invalidateIntrinsicContentSize()
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView tv: HoverLinkTextView, context: Context) -> CGSize? {
        guard let tc = tv.textContainer, let lm = tv.layoutManager else { return nil }
        // Guard against .infinity / non-finite widths from horizontal ScrollView / Grid probes
        let hasFiniteProposal = (proposal.width?.isFinite == true) && ((proposal.width ?? 0) > 0)
        let measureWidth: CGFloat = hasFiniteProposal ? proposal.width! : 10_000
        tc.containerSize = NSSize(width: max(1, measureWidth), height: 100_000)
        lm.ensureLayout(for: tc)
        let used = lm.usedRect(for: tc)
        let finalWidth = hasFiniteProposal ? min(measureWidth, ceil(used.width)) : min(10_000, ceil(used.width))
        return CGSize(width: max(1, finalWidth), height: max(ceil(used.height), ceil(fontSize + 3)))
    }

    private func applyContent(to tv: HoverLinkTextView) {
        var built = NSAttributedString()
        tv.effectiveAppearance.performAsCurrentDrawingAppearance {
            built = buildNSAttributedString()
        }
        tv.textStorage?.setAttributedString(built)
    }

    private func buildNSAttributedString() -> NSAttributedString {
        let result = NSMutableAttributedString()
        let baseColor = isSecondary ? NSColor.secondaryLabelColor : NSColor.labelColor
        let codeBg = NSColor.labelColor.withAlphaComponent(0.08)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = lineSpacing

        for run in attributed.runs {
            let chunk = String(attributed[run.range].characters)
            let intent = run.inlinePresentationIntent ?? []
            let effectiveWeight: NSFont.Weight = intent.contains(.stronglyEmphasized) ? .bold : nsWeight
            var font: NSFont
            var attrs: [NSAttributedString.Key: Any] = [
                .foregroundColor: baseColor,
                .paragraphStyle: paragraph,
            ]
            if intent.contains(.code) {
                font = NSFont.monospacedSystemFont(ofSize: max(10, fontSize - 0.5), weight: effectiveWeight)
                attrs[.backgroundColor] = codeBg
            } else {
                font = NSFont.systemFont(ofSize: fontSize, weight: effectiveWeight)
            }
            if intent.contains(.emphasized) {
                font = NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask)
            }
            if intent.contains(.strikethrough) {
                attrs[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
            }
            attrs[.font] = font

            if let url = run.link {
                attrs[.link] = url
                attrs[.foregroundColor] = NSColor.linkColor
                attrs[.underlineStyle] = NSUnderlineStyle.single.rawValue
                attrs[.cursor] = NSCursor.pointingHand
            }
            result.append(NSAttributedString(string: chunk, attributes: attrs))
        }
        return result
    }
}
