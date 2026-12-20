import AppKit
import SwiftUI

@MainActor
final class QuickOverlayController: ObservableObject {
    let engine = GeminiOverlayEngine()
    let speech = SpeechInputController()

    @Published var draftText = ""
    @Published var isDarkMode = true
    @Published var isPanelVisible = false
    @Published var isDraggingImage = false
    @Published var themeShortcutHint: String? = KeyCombo.toggleThemeDefault.displayString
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
    private var isImagePickerOpen = false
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

        let dropContainer = ImageDropContainerView(frame: initialBounds)
        dropContainer.autoresizingMask = [.width, .height]
        dropContainer.wantsLayer = true
        dropContainer.layer?.backgroundColor = NSColor.clear.cgColor
        dropContainer.addSubview(host)
        dropContainer.onDragStateChanged = { [weak self] active in
            self?.isDraggingImage = active
        }
        dropContainer.onImageDropped = { [weak self] image in
            self?.attachImage(image)
        }

        // Single outer Liquid Glass / vibrancy mask handles the 26pt continuous corner clip cleanly
        if #available(macOS 26.0, *) {
            panel.hasShadow = false
            let glass = NSGlassEffectView(frame: initialBounds)
            glass.style = .regular
            glass.cornerRadius = 26
            glass.tintColor = NSColor(white: 0.14, alpha: 0.34)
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
        guard !isImagePickerOpen else { return }
        isImagePickerOpen = true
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
                self.isImagePickerOpen = false
                if response == .OK, let url = openPanel.url,
                   let image = await ComposerImage.fromFileURLAsync(url) {
                    self.attachImage(image)
                }
                if self.panel.isVisible {
                    self.panel.makeKeyAndOrderFront(nil)
                }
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
        isPanelVisible = true
        engine.setOverlayActive(true)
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
        isPanelVisible = true
        engine.setOverlayActive(true)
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
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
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
        guard !engine.isGenerating else { return }
        let shouldAutoSpeak = usedVoiceForDraft || speech.isListening
        if speech.isListening {
            speech.stop()
        }
        let text = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty || engine.pendingImage != nil else { return }

        // Clear synchronously and reset composerID so macOS NSTextField never leaves submitted text selected
        draftText = ""
        usedVoiceForDraft = false
        if let editor = panel.firstResponder as? NSText {
            editor.string = ""
        }
        composerID = UUID()
        engine.send(prompt: text, autoSpeakReply: shouldAutoSpeak)
        focusTrigger += 1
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
        isPanelVisible = false
        panel.orderOut(nil)
        engine.setOverlayActive(false)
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
            ctx.duration = 0.20
            ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            panel.animator().setFrame(nextFrame, display: true)
        }
    }

    private func positionOnActiveScreenIfNeeded() {
        let screen = activeScreen()
        guard let visible = screen?.visibleFrame else { return }
        // Preserve user's dragged position if it's still cleanly on the active display; otherwise center Spotlight-style
        if hasPositionedOnce && visible.intersects(panel.frame.insetBy(dx: 40, dy: 20)) {
            return
        }
        let x = round(visible.midX - panelWidth / 2)
        let topY = round(visible.maxY - min(180, visible.height * 0.20))
        let y = max(visible.minY + 24, topY - currentHeight)
        panel.setFrame(NSRect(x: x, y: y, width: panelWidth, height: currentHeight), display: true)
        hasPositionedOnce = true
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
            isPanelVisible: controller.isPanelVisible,
            isDraggingImage: controller.isDraggingImage,
            themeShortcutHint: controller.themeShortcutHint,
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
