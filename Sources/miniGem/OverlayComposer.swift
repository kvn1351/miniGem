import AppKit
import SwiftUI

struct OverlayComposer: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let focusTrigger: Int
    let isVisible: Bool
    let isEditable: Bool
    let onSubmit: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        let editor = ComposerTextView()
        editor.delegate = context.coordinator
        scroll.documentView = editor
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let editor = scroll.documentView as? ComposerTextView else { return }
        let previous = context.coordinator.parent
        context.coordinator.parent = self
        if editor.string != text {
            editor.string = text
            let end = NSRange(location: editor.string.utf16.count, length: 0)
            editor.setSelectedRange(end)
            editor.scrollRangeToVisible(end)
        }
        editor.isEditable = isEditable
        editor.onSubmit = onSubmit
        editor.setPlaceholder(placeholder)
        if isVisible != editor.panelVisible || previous.isEditable != isEditable {
            editor.panelVisible = isVisible
            editor.restartBlink()
        }
        if isVisible && (previous.focusTrigger != focusTrigger || !context.coordinator.requestedFocus) {
            context.coordinator.requestedFocus = true
            DispatchQueue.main.async { [weak editor] in
                guard let editor, editor.panelVisible, let window = editor.window else { return }
                window.makeFirstResponder(editor)
            }
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: OverlayComposer
        var requestedFocus = false

        init(_ parent: OverlayComposer) { self.parent = parent }

        func textDidChange(_ notification: Notification) {
            guard let editor = notification.object as? ComposerTextView else { return }
            parent.text = editor.string
            editor.needsDisplay = true
            editor.restartBlink()
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            (notification.object as? ComposerTextView)?.restartBlink()
        }
    }
}

private final class ComposerTextView: NSTextView {
    private static let composerFont = NSFont.systemFont(ofSize: 21)
    private static let googleColors = [
        NSColor(srgbRed: 66 / 255, green: 133 / 255, blue: 244 / 255, alpha: 1),
        NSColor(srgbRed: 234 / 255, green: 67 / 255, blue: 53 / 255, alpha: 1),
        NSColor(srgbRed: 251 / 255, green: 188 / 255, blue: 5 / 255, alpha: 1),
        NSColor(srgbRed: 52 / 255, green: 168 / 255, blue: 83 / 255, alpha: 1),
    ]

    var onSubmit: (() -> Void)?
    var panelVisible = false
    private let storage: NSTextStorage
    private var placeholder = ""
    private let caret = CALayer()
    private var blinkTimer: Timer?
    private var caretColor = 0

    init() {
        storage = NSTextStorage()
        let layout = NSLayoutManager()
        let container = NSTextContainer(size: NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        storage.addLayoutManager(layout)
        layout.addTextContainer(container)
        super.init(frame: .zero, textContainer: container)
        drawsBackground = false
        isRichText = false
        allowsUndo = true
        isVerticallyResizable = true
        autoresizingMask = [.width]
        textContainerInset = .zero
        container.lineFragmentPadding = 0
        container.widthTracksTextView = true
        font = Self.composerFont
        textColor = .labelColor
        insertionPointColor = .clear
        wantsLayer = true
        caret.cornerRadius = 1
        caret.isHidden = true
        caret.actions = ["position": NSNull(), "bounds": NSNull(), "hidden": NSNull(), "backgroundColor": NSNull()]
        layer?.addSublayer(caret)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    deinit { blinkTimer?.invalidate() }

    func setPlaceholder(_ value: String) {
        guard placeholder != value else { return }
        placeholder = value
        setAccessibilityLabel(value)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        if string.isEmpty {
            (placeholder as NSString).draw(at: textContainerOrigin, withAttributes: [
                .font: Self.composerFont, .foregroundColor: NSColor.placeholderTextColor,
            ])
        }
    }

    override func keyDown(with event: NSEvent) {
        if isEditable, (event.keyCode == 36 || event.keyCode == 76),
           event.modifierFlags.intersection([.shift, .option, .control, .command]).isEmpty, !hasMarkedText() {
            onSubmit?()
        } else {
            super.keyDown(with: event)
        }
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        NotificationCenter.default.removeObserver(self, name: NSWindow.didBecomeKeyNotification, object: window)
        NotificationCenter.default.removeObserver(self, name: NSWindow.didResignKeyNotification, object: window)
        stopBlink()
        super.viewWillMove(toWindow: newWindow)
        if let newWindow {
            for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
                NotificationCenter.default.addObserver(self, selector: #selector(windowKeyChanged), name: name, object: newWindow)
            }
        }
    }

    override func becomeFirstResponder() -> Bool {
        guard super.becomeFirstResponder() else { return false }
        DispatchQueue.main.async { [weak self] in self?.restartBlink() }
        return true
    }

    override func resignFirstResponder() -> Bool {
        guard super.resignFirstResponder() else { return false }
        stopBlink()
        return true
    }

    override func layout() {
        super.layout()
        if !caret.isHidden { positionCaret() }
    }

    @objc private func windowKeyChanged() { restartBlink() }

    func restartBlink() {
        stopBlink()
        guard panelVisible, isEditable, let window, window.isKeyWindow, window.firstResponder === self,
              selectedRange().length == 0 else { return }
        positionCaret()
        caret.backgroundColor = Self.googleColors[caretColor].cgColor
        caret.isHidden = false
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        blinkTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.blink() }
        }
    }

    private func stopBlink() {
        blinkTimer?.invalidate()
        blinkTimer = nil
        caret.isHidden = true
    }

    private func blink() {
        if caret.isHidden {
            caretColor = (caretColor + 1) % Self.googleColors.count
            caret.backgroundColor = Self.googleColors[caretColor].cgColor
        }
        caret.isHidden.toggle()
    }

    private func positionCaret() {
        guard let window else { return }
        // Use AppKit's insertion geometry for wrapped lines, emoji and bidirectional text.
        let screenRect = firstRect(forCharacterRange: selectedRange(), actualRange: nil)
        let rect = convert(window.convertFromScreen(screenRect), from: nil)
        caret.frame = NSRect(x: rect.minX, y: rect.minY, width: 2, height: rect.height)
    }
}
