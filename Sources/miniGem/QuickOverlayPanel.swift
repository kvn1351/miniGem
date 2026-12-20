import AppKit
import SwiftUI
import UniformTypeIdentifiers

final class ImageDropContainerView: NSView {
    var onDragStateChanged: ((Bool) -> Void)?
    var onImageDropped: ((ComposerImage) -> Void)?

    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([
            .fileURL,
            .png,
            .tiff,
            NSPasteboard.PasteboardType("public.jpeg"),
            NSPasteboard.PasteboardType("public.heic"),
            NSPasteboard.PasteboardType("public.image"),
            NSPasteboard.PasteboardType("org.webmproject.webp"),
            NSPasteboard.PasteboardType("com.compuserve.gif"),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        let canAccept = ComposerImage.canReadImage(from: sender.draggingPasteboard)
        onDragStateChanged?(canAccept)
        return canAccept ? .copy : []
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        ComposerImage.canReadImage(from: sender.draggingPasteboard) ? .copy : []
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        onDragStateChanged?(false)
    }

    override func draggingEnded(_ sender: NSDraggingInfo) {
        onDragStateChanged?(false)
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        onDragStateChanged?(false)
        guard let image = ComposerImage.fromPasteboard(sender.draggingPasteboard) else { return false }
        onImageDropped?(image)
        return true
    }
}

final class FloatingAssistantPanel: NSPanel {
    var onEscape: (() -> Void)?
    var onPasteImage: ((ComposerImage) -> Bool)?
    var onPasteText: ((String) -> Void)?
    var onNewChatShortcut: (() -> Void)?
    var onOpenInMainShortcut: (() -> Void)?
    var onToggleThemeShortcut: (() -> Void)?
    var onOpenSettingsShortcut: (() -> Void)?
    var matchesToggleThemeEvent: ((NSEvent) -> Bool)?

    private var dragStartMouse: NSPoint?
    private var dragStartOrigin: NSPoint = .zero
    private var isDraggingWindow = false
    private var isSnappedToCenter = false

    private let centerSnapEnterDistance: CGFloat = 14
    private let centerSnapExitDistance: CGFloat = 22
    private let dragActivationThreshold: CGFloat = 3.5

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func cancelOperation(_ sender: Any?) {
        onEscape?()
    }

    private func horizontalCenterOriginX(for proposedOrigin: NSPoint) -> CGFloat? {
        let probe = NSPoint(x: proposedOrigin.x + frame.width / 2, y: proposedOrigin.y + frame.height / 2)
        guard let targetScreen = NSScreen.screens.first(where: { $0.frame.contains(probe) }) ?? screen ?? NSScreen.main else {
            return nil
        }
        return round(targetScreen.visibleFrame.midX - frame.width / 2)
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown {
            if event.keyCode == 53 {
                onEscape?()
                return
            }
            if handleCommandKeyEvent(event) {
                return
            }
        }

        switch event.type {
        case .leftMouseDown:
            let hitView = contentView?.hitTest(event.locationInWindow)
            let isTextOrScroll = (hitView is NSText) || (hitView is NSControl) || (hitView?.enclosingScrollView != nil)
            if !isTextOrScroll {
                dragStartMouse = NSEvent.mouseLocation
                dragStartOrigin = frame.origin
                isDraggingWindow = false
                if let centerX = horizontalCenterOriginX(for: frame.origin) {
                    isSnappedToCenter = abs(frame.origin.x - centerX) <= 1.5
                } else {
                    isSnappedToCenter = false
                }
            } else {
                dragStartMouse = nil
                isDraggingWindow = false
                isSnappedToCenter = false
            }
            super.sendEvent(event)
            return

        case .leftMouseDragged:
            if let startMouse = dragStartMouse {
                let currentMouse = NSEvent.mouseLocation
                let dx = currentMouse.x - startMouse.x
                let dy = currentMouse.y - startMouse.y
                if !isDraggingWindow && hypot(dx, dy) >= dragActivationThreshold {
                    isDraggingWindow = true
                }
                if isDraggingWindow {
                    let rawOrigin = NSPoint(x: dragStartOrigin.x + dx, y: dragStartOrigin.y + dy)
                    var targetX = round(rawOrigin.x)
                    if let centerX = horizontalCenterOriginX(for: rawOrigin) {
                        let dist = abs(rawOrigin.x - centerX)
                        if isSnappedToCenter {
                            if dist > centerSnapExitDistance {
                                isSnappedToCenter = false
                            } else {
                                targetX = centerX
                            }
                        } else if dist <= centerSnapEnterDistance {
                            isSnappedToCenter = true
                            targetX = centerX
                            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                        }
                    }
                    setFrameOrigin(NSPoint(x: targetX, y: round(rawOrigin.y)))
                    return
                }
            }
            super.sendEvent(event)
            return

        case .leftMouseUp:
            let wasDragging = isDraggingWindow
            dragStartMouse = nil
            isDraggingWindow = false
            isSnappedToCenter = false
            if wasDragging {
                return
            }
            super.sendEvent(event)
            return

        default:
            super.sendEvent(event)
        }
    }

    @objc func paste(_ sender: Any?) {
        _ = performOverlayPaste()
    }

    @objc func pasteAsPlainText(_ sender: Any?) {
        _ = performOverlayPaste()
    }

    @discardableResult
    func performOverlayPaste() -> Bool {
        if let image = ComposerImage.fromClipboard(.general), onPasteImage?(image) == true {
            return true
        }
        if let textView = firstResponder as? NSTextView, textView.isEditable {
            let before = textView.string
            textView.pasteAsPlainText(self)
            if textView.string == before,
               let text = NSPasteboard.general.string(forType: .string), !text.isEmpty {
                textView.insertText(text, replacementRange: textView.selectedRange())
            }
            return true
        }
        if let text = NSPasteboard.general.string(forType: .string), !text.isEmpty {
            onPasteText?(text)
            return true
        }
        return sendToResponderChain(#selector(NSText.paste(_:)))
    }

    private func sendToResponderChain(_ selector: Selector) -> Bool {
        var responder = firstResponder
        while let current = responder {
            if current !== self && current.responds(to: selector) {
                current.perform(selector, with: self)
                return true
            }
            responder = current.nextResponder
        }
        return NSApp.sendAction(selector, to: nil, from: self)
    }

    private func handleCommandKeyEvent(_ event: NSEvent) -> Bool {
        guard event.type == .keyDown else { return false }
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard !flags.isEmpty else { return false }
        let chars = event.charactersIgnoringModifiers?.lowercased()

        if matchesToggleThemeEvent?(event) == true {
            onToggleThemeShortcut?()
            return true
        }

        if flags == .command {
            switch chars {
            case "v":
                return performOverlayPaste()
            case "c":
                return sendToResponderChain(#selector(NSText.copy(_:)))
            case "x":
                return sendToResponderChain(#selector(NSText.cut(_:)))
            case "a":
                return sendToResponderChain(#selector(NSText.selectAll(_:)))
            case "z":
                if let tv = firstResponder as? NSTextView, let um = tv.undoManager, um.canUndo {
                    um.undo()
                    return true
                }
                return sendToResponderChain(Selector(("undo:")))
            case "n":
                onNewChatShortcut?()
                return true
            case "o":
                onOpenInMainShortcut?()
                return true
            case ",":
                onOpenSettingsShortcut?()
                return true
            case "w":
                onEscape?()
                return true
            default:
                return false
            }
        } else if flags == [.command, .shift] {
            if chars == "v" {
                return performOverlayPaste()
            }
            if chars == "z" {
                if let tv = firstResponder as? NSTextView, let um = tv.undoManager, um.canRedo {
                    um.redo()
                    return true
                }
                return sendToResponderChain(Selector(("redo:")))
            }
        }
        return false
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if handleCommandKeyEvent(event) {
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

@MainActor
final class QuickOverlayController: ObservableObject {
    let engine = GeminiOverlayEngine()
    let speech = SpeechInputController()

    @Published var draftText = ""
    @Published var isDarkMode = true
    @Published var isDraggingImage = false
    @Published private var focusTrigger = 0
    @Published private var composerID = UUID()

    var onOpenInMainWindow: ((URL?) -> Void)?
    var onRequestSignIn: (() -> Void)?
    var onToggleTheme: (() -> Void)?
    var onOpenSettings: (() -> Void)?
    var matchesToggleThemeEvent: ((NSEvent) -> Bool)?
    var onWillActivateOverlayOnly: (() -> Void)?
    var onDidActivateOverlayOnly: (() -> Void)?

    private let panel: FloatingAssistantPanel
    private var glassBackground: NSView?
    private let panelWidth: CGFloat = 580
    private var currentHeight: CGFloat = 74
    private var hasPositionedOnce = false
    private var previousApp: NSRunningApplication?
    private var usedVoiceForDraft = false

    init() {
        panel = FloatingAssistantPanel(
            contentRect: NSRect(x: 0, y: 0, width: 580, height: 74),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = false
        panel.acceptsMouseMovedEvents = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.isMovableByWindowBackground = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false

        speech.onTranscriptUpdate = { [weak self] text in
            guard let self else { return }
            self.draftText = text
            if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                self.usedVoiceForDraft = true
            }
        }

        panel.onEscape = { [weak self] in
            guard let self else { return }
            if self.speech.isListening {
                self.speech.stop()
            } else {
                self.hide()
            }
        }
        panel.onPasteImage = { [weak self] image in
            guard let self else { return false }
            self.engine.attachImage(image)
            return true
        }
        panel.onPasteText = { [weak self] text in
            guard let self else { return }
            self.draftText += text
            self.focusTrigger += 1
        }
        panel.onNewChatShortcut = { [weak self] in
            self?.startNewChat()
        }
        panel.onOpenInMainShortcut = { [weak self] in
            self?.openCurrentThreadInMain()
        }
        panel.onToggleThemeShortcut = { [weak self] in
            self?.onToggleTheme?()
        }
        panel.onOpenSettingsShortcut = { [weak self] in
            self?.onOpenSettings?()
        }
        panel.matchesToggleThemeEvent = { [weak self] event in
            self?.matchesToggleThemeEvent?(event) ?? false
        }

        let rootView = QuickOverlayHostView(controller: self)
        let host = NSHostingView(rootView: rootView)
        let initialBounds = NSRect(x: 0, y: 0, width: panelWidth, height: currentHeight)
        host.translatesAutoresizingMaskIntoConstraints = true
        host.autoresizingMask = [.width, .height]
        host.frame = initialBounds
        host.wantsLayer = true
        host.layer?.backgroundColor = NSColor.clear.cgColor
        host.layer?.cornerRadius = 26
        host.layer?.cornerCurve = .continuous
        host.layer?.masksToBounds = true

        let dropContainer = ImageDropContainerView(frame: initialBounds)
        dropContainer.autoresizingMask = [.width, .height]
        dropContainer.wantsLayer = true
        dropContainer.layer?.backgroundColor = NSColor.clear.cgColor
        dropContainer.layer?.cornerRadius = 26
        dropContainer.layer?.cornerCurve = .continuous
        dropContainer.layer?.masksToBounds = true
        dropContainer.addSubview(host)
        dropContainer.onDragStateChanged = { [weak self] active in
            self?.isDraggingImage = active
        }
        dropContainer.onImageDropped = { [weak self] image in
            self?.attachImage(image)
        }

        // Use NSGlassEffectView directly as the NSPanel's root contentView on macOS 26+
        // so Liquid Glass provides native refraction, rim, and shadow with zero outer window-border artifact.
        if #available(macOS 26.0, *) {
            panel.hasShadow = false
            let glass = NSGlassEffectView(frame: initialBounds)
            glass.style = .regular
            glass.cornerRadius = 26
            glass.tintColor = NSColor.white.withAlphaComponent(0.54)
            glass.wantsLayer = true
            glass.layer?.backgroundColor = NSColor.clear.cgColor
            glass.layer?.cornerRadius = 26
            glass.layer?.cornerCurve = .continuous
            glass.layer?.masksToBounds = true
            glass.contentView = dropContainer
            panel.contentView = glass
            glassBackground = glass
        } else {
            panel.hasShadow = true
            let vfx = NSVisualEffectView(frame: initialBounds)
            vfx.material = .hudWindow
            vfx.blendingMode = .behindWindow
            vfx.state = .active
            vfx.wantsLayer = true
            vfx.layer?.cornerRadius = 26
            vfx.layer?.cornerCurve = .continuous
            vfx.layer?.masksToBounds = true
            vfx.addSubview(dropContainer)
            panel.contentView = vfx
        }
    }

    var isVisible: Bool { panel.isVisible }
    var isKeyWindow: Bool { panel.isKeyWindow }
    var previousApplication: NSRunningApplication? { previousApp }
    var internalWindowNumbers: Set<Int> { [panel.windowNumber, engine.hostWindowNumber] }
    var hasActiveDraftOrThread: Bool {
        !engine.messages.isEmpty || !draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func attachImage(_ image: ComposerImage) {
        engine.attachImage(image)
        focusTrigger += 1
    }

    func pasteFromClipboard() {
        _ = panel.performOverlayPaste()
    }

    func pickImageFromDisk() {
        let openPanel = NSOpenPanel()
        openPanel.canChooseFiles = true
        openPanel.canChooseDirectories = false
        openPanel.allowsMultipleSelection = false
        openPanel.allowedContentTypes = [.image]
        openPanel.prompt = "Attach"
        openPanel.level = .floating
        openPanel.begin { [weak self] response in
            Task { @MainActor in
                guard let self else { return }
                if response == .OK, let url = openPanel.url, let image = ComposerImage.fromFileURL(url) {
                    self.attachImage(image)
                }
                self.panel.makeKeyAndOrderFront(nil)
            }
        }
    }

    func applyAppearance(isDark: Bool) {
        isDarkMode = isDark
        panel.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
        if #available(macOS 26.0, *), let glass = glassBackground as? NSGlassEffectView {
            glass.tintColor = isDark
                ? NSColor(white: 0.14, alpha: 0.34)
                : NSColor.white.withAlphaComponent(0.54)
        }
    }

    func warmUp() {
        engine.warmUpIfNeeded()
    }

    func toggle() {
        if panel.isVisible && panel.isKeyWindow {
            hide()
        } else {
            show()
        }
    }

    func show() {
        engine.warmUpIfNeeded()
        rememberPreviousApp()
        positionOnActiveScreenIfNeeded()
        activatePanelOnly()
        focusTrigger += 1
    }

    func showNewChatWithScreenshot(_ image: ComposerImage) {
        speech.stop()
        engine.stopListening()
        draftText = ""
        usedVoiceForDraft = false
        engine.startNewChat(with: image)
        rememberPreviousApp()
        hasPositionedOnce = false
        positionOnActiveScreenIfNeeded()
        activatePanelOnly()
        focusTrigger += 1
    }

    private func activatePanelOnly() {
        let wasInactive = !NSApp.isActive
        if wasInactive {
            onWillActivateOverlayOnly?()
        }
        panel.orderFrontRegardless()
        panel.makeKeyAndOrderFront(nil)
        panel.makeMain()
        if wasInactive {
            NSRunningApplication.current.activate(options: [])
            DispatchQueue.main.async { [weak self] in
                self?.onDidActivateOverlayOnly?()
            }
        }
    }

    func startNewChat() {
        speech.stop()
        engine.stopListening()
        draftText = ""
        usedVoiceForDraft = false
        engine.startNewChat(with: nil)
        focusTrigger += 1
    }

    func toggleVoice() {
        if !speech.isListening {
            engine.stopListening()
            usedVoiceForDraft = true
        }
        speech.toggle(currentText: draftText)
    }

    func submit() {
        let shouldAutoSpeak = usedVoiceForDraft || speech.isListening
        if speech.isListening {
            speech.stop()
        }
        let text = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty || engine.pendingImage != nil else { return }

        // Clear immediately and reset field editor so macOS NSTextField never leaves the submitted text selected
        draftText = ""
        usedVoiceForDraft = false
        if let editor = panel.firstResponder as? NSText {
            editor.string = ""
        }
        composerID = UUID()
        engine.send(prompt: text, autoSpeakReply: shouldAutoSpeak)

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.draftText = ""
            self.focusTrigger += 1
        }
    }

    func openCurrentThreadInMain() {
        speech.stop()
        engine.stopListening()
        let url = engine.resolvedConversationURL
        hide(restorePreviousApp: false)
        onOpenInMainWindow?(url)
    }

    func openExternalLink(_ url: URL) {
        hide(restorePreviousApp: false)
        NSWorkspace.shared.open(url)
    }

    func requestSignIn() {
        speech.stop()
        engine.stopListening()
        hide(restorePreviousApp: false)
        onRequestSignIn?()
    }

    func hide(restorePreviousApp: Bool = true) {
        speech.stop()
        engine.stopListening()
        panel.orderOut(nil)
        if restorePreviousApp, let app = previousApp, app != NSRunningApplication.current, !app.isTerminated {
            app.activate()
        }
        previousApp = nil
    }

    private func rememberPreviousApp() {
        if let front = NSWorkspace.shared.frontmostApplication, front != NSRunningApplication.current {
            previousApp = front
        }
    }

    fileprivate func updateHeight(_ newHeight: CGFloat) {
        let clamped = min(max(newHeight, 74), 540)
        guard abs(clamped - currentHeight) > 1 else { return }
        let oldFrame = panel.frame
        let topY = oldFrame.maxY
        currentHeight = clamped

        var nextFrame = NSRect(
            x: oldFrame.origin.x,
            y: topY - clamped,
            width: panelWidth,
            height: clamped
        )

        if let screen = panel.screen ?? activeScreen() {
            let visible = screen.visibleFrame
            if nextFrame.minY < visible.minY + 16 {
                nextFrame.origin.y = visible.minY + 16
            }
            if nextFrame.maxY > visible.maxY - 12 {
                nextFrame.origin.y = visible.maxY - 12 - clamped
            }
        }

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.22
            ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            panel.animator().setFrame(nextFrame, display: true)
        }
    }

    private func positionOnActiveScreenIfNeeded() {
        let screen = activeScreen()
        guard let visible = screen?.visibleFrame else { return }
        if !hasPositionedOnce || !panel.isVisible {
            let x = round(visible.midX - panelWidth / 2)
            // Anchor top edge cleanly in upper-middle (Spotlight-style) so thread grows smoothly downward
            let topY = round(visible.maxY - min(180, visible.height * 0.20))
            let y = max(visible.minY + 24, topY - currentHeight)
            panel.setFrame(NSRect(x: x, y: y, width: panelWidth, height: currentHeight), display: true)
            hasPositionedOnce = true
        }
    }

    private func activeScreen() -> NSScreen? {
        NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
    }

    fileprivate var currentFocusTrigger: Int { focusTrigger }
    fileprivate var currentComposerID: UUID { composerID }
}

private struct QuickOverlayHostView: View {
    @ObservedObject var controller: QuickOverlayController

    var body: some View {
        QuickOverlayView(
            engine: controller.engine,
            speech: controller.speech,
            draftText: $controller.draftText,
            focusTrigger: controller.currentFocusTrigger,
            composerID: controller.currentComposerID,
            isDarkMode: controller.isDarkMode,
            isDraggingImage: controller.isDraggingImage,
            onSubmit: { controller.submit() },
            onToggleVoice: { controller.toggleVoice() },
            onToggleListen: { msg in controller.engine.toggleListen(for: msg) },
            onNewChat: { controller.startNewChat() },
            onOpenInMain: { controller.openCurrentThreadInMain() },
            onToggleTheme: { controller.onToggleTheme?() },
            onPickImage: { controller.pickImageFromDisk() },
            onOpenLink: { url in controller.openExternalLink(url) },
            onSignIn: { controller.requestSignIn() },
            onClose: { controller.hide() },
            onHeightChange: { controller.updateHeight($0) }
        )
    }
}
