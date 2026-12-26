import AppKit
import SwiftUI

@MainActor
final class QuickOverlayController: ObservableObject {
    let engine = GeminiOverlayEngine()
    let speech = SpeechInputController()

    @Published var draftText = ""
    @Published var editedText = ""
    @Published private(set) var editingPrompt: OverlayMessage?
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
    private var panelWidth: CGFloat
    private var composerHeight: CGFloat? = 66
    private var heightKey: String { composerHeight == nil ? "miniGemThreadHeight" : "miniGemComposerHeight" }
    private var preferredHeight: CGFloat {
        let saved = UserDefaults.standard.double(forKey: heightKey)
        return max(composerHeight ?? 320, saved > 0 ? saved : (composerHeight ?? 520))
    }
    private let panelCornerRadius: CGFloat = 26
    private var hasPositionedOnce = false
    private var previousApp: NSRunningApplication?
    private var usedVoiceForDraft = false
    private var hiddenAt: ContinuousClock.Instant?

    init() {
        let savedWidth = UserDefaults.standard.double(forKey: "miniGemPanelWidth")
        panelWidth = savedWidth > 0 ? max(420, savedWidth) : 620
        let initialHeight = max(66, UserDefaults.standard.double(forKey: "miniGemComposerHeight"))
        panel = FloatingAssistantPanel(
            contentRect: NSRect(x: 0, y: 0, width: panelWidth, height: initialHeight),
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
        panel.onResizeEnd = { [weak self] old, new in
            guard let self else { return }
            if old.width != new.width {
                self.panelWidth = new.width
                UserDefaults.standard.set(new.width, forKey: "miniGemPanelWidth")
            }
            if old.height != new.height {
                UserDefaults.standard.set(new.height, forKey: self.heightKey)
            }
            self.panel.invalidateShadow()
        }

        engine.onUnconfirmedPrompt = { [weak self] text in
            guard let self, self.draftText.isEmpty, !self.speech.isActive else { return }
            self.draftText = text
        }
        engine.preferredHostScreen = { [weak self] in
            self?.panel.screen ?? self?.activeScreen()
        }

        speech.onTranscriptUpdate = { [weak self] text in
            guard let self else { return }
            self.draftText = text
            if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                self.usedVoiceForDraft = true
            }
        }

        panel.onFocusLost = { [weak self] in
            self?.engine.playbackFocusLost()
        }
        panel.onEscape = { [weak self] in
            guard let self else { return }
            if self.speech.isActive {
                self.speech.stop()
                self.focusTrigger += 1
            } else if self.editingPrompt != nil {
                self.cancelPromptEdit()
            } else {
                self.hide()
            }
        }
        panel.onPasteFiles = { [weak self] files in
            self?.attachFiles(files)
        }
        panel.onPasteText = { [weak self] text in
            guard let self, !self.engine.isApplyingPromptEdit else { return }
            if self.editingPrompt != nil {
                self.editedText += text
            } else {
                if self.speech.isActive { self.speech.stop() }
                self.draftText += text
            }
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
        let initialBounds = NSRect(origin: .zero, size: panel.frame.size)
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
        dropContainer.onFilesDropped = { [weak self] files in
            self?.attachFiles(files)
        }

        // Native macOS Spotlight HUD frosted backdrop with continuous squircle maskImage
        // so both the behind-window Gaussian blur and the window drop shadow hug the exact 26pt corners.
        panel.hasShadow = true
        let vfx = NSVisualEffectView(frame: initialBounds)
        vfx.material = .hudWindow
        vfx.blendingMode = .behindWindow
        vfx.state = .active
        vfx.maskImage = Self.makeContinuousRoundedMaskImage(cornerRadius: panelCornerRadius)
        vfx.wantsLayer = true
        vfx.layer?.backgroundColor = NSColor.clear.cgColor
        vfx.layer?.cornerRadius = panelCornerRadius
        vfx.layer?.cornerCurve = .continuous
        vfx.layer?.masksToBounds = true
        vfx.addSubview(dropContainer)
        panel.contentView = vfx
    }

    private static func makeContinuousRoundedMaskImage(cornerRadius: CGFloat) -> NSImage {
        let cap = cornerRadius + 2
        let edge = cap * 2 + 4
        let size = NSSize(width: edge, height: edge)
        let image = NSImage(size: size, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let path = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).path(in: rect).cgPath
            ctx.setFillColor(NSColor.black.cgColor)
            ctx.addPath(path)
            ctx.fillPath()
            return true
        }
        image.capInsets = NSEdgeInsets(top: cap, left: cap, bottom: cap, right: cap)
        image.resizingMode = .stretch
        return image
    }

    var isVisible: Bool { panel.isVisible }
    var isKeyWindow: Bool { panel.isKeyWindow }
    var previousApplication: NSRunningApplication? { previousApp }
    var internalWindowNumbers: Set<Int> { [panel.windowNumber, engine.hostWindowNumber] }
    var hasActiveDraftOrThread: Bool {
        !engine.attachments.isEmpty || !engine.messages.isEmpty || !draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func attachFiles(_ files: [ComposerImage]) {
        guard editingPrompt == nil else {
            engine.errorBanner = "Finish editing the prompt before attaching files."
            return
        }
        engine.attachFiles(files)
        focusTrigger += 1
    }

    func pasteFromClipboard() {
        _ = panel.performOverlayPaste()
    }

    func applyAppearance(isDark: Bool) {
        isDarkMode = isDark
        panel.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
    }

    func warmUp() {
        engine.warmUpIfNeeded()
    }

    func toggle() {
        if panel.isVisible && panel.isKeyWindow {
            hide()
        } else {
            show()
            if editingPrompt == nil && !speech.isActive {
                engine.stopListening()
                speech.toggle(currentText: draftText)
            }
        }
    }

    func show() {
        if let hiddenAt, hiddenAt.duration(to: .now) > .seconds(120) {
            startNewChat()
        }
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
        resetPromptEdit()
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
        hiddenAt = nil
        let wasInactive = !NSApp.isActive
        if wasInactive {
            onWillActivateOverlayOnly?()
        }
        panel.orderFrontRegardless()
        panel.makeKeyAndOrderFront(nil)
        panel.makeMain()
        panel.invalidateShadow()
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
        resetPromptEdit()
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
        focusTrigger += 1
    }

    func beginPromptEdit(_ message: OverlayMessage) {
        guard message.canEdit, !engine.isGenerating, !engine.isApplyingPromptEdit, !engine.isUploadingImage else { return }
        speech.stop()
        engine.errorBanner = nil
        editedText = message.text
        editingPrompt = message
        composerID = UUID()
        focusTrigger += 1
    }

    func cancelPromptEdit() {
        guard !engine.isApplyingPromptEdit else { return }
        engine.errorBanner = nil
        resetPromptEdit()
        focusTrigger += 1
    }

    private func resetPromptEdit() {
        editingPrompt = nil
        editedText = ""
        composerID = UUID()
    }

    func submit() {
        guard !engine.isGenerating, !engine.isApplyingPromptEdit else { return }
        if engine.uploadFailed {
            engine.syncAttachments()
            return
        }
        guard engine.attachmentsReady else { return }
        if let message = editingPrompt {
            engine.editPrompt(message, text: editedText) { [weak self] in
                guard let self else { return }
                self.resetPromptEdit()
                self.focusTrigger += 1
            }
            return
        }
        let shouldAutoSpeak = usedVoiceForDraft || speech.isListening
        if speech.isActive {
            speech.stop()
        }
        let text = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty || !engine.attachments.isEmpty else { return }

        // Recreate the native editor to clear the previous prompt's selection and undo state.
        draftText = ""
        usedVoiceForDraft = false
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
        if isPanelVisible { hiddenAt = .now }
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

    fileprivate func updateHeight(_ newHeight: CGFloat?) {
        composerHeight = newHeight
        panel.resizeMinimum.height = newHeight ?? 320
        guard !panel.isResizing else { return }
        let available = (panel.screen ?? activeScreen())?.visibleFrame.height ?? preferredHeight
        let clamped = min(preferredHeight, available)
        guard abs(clamped - panel.frame.height) > 1 else { return }
        let oldFrame = panel.frame
        let topY = oldFrame.maxY

        var nextFrame = NSRect(
            x: oldFrame.origin.x,
            y: topY - clamped,
            width: oldFrame.width,
            height: clamped
        )

        if let screen = panel.screen ?? activeScreen() {
            let visible = screen.visibleFrame
            nextFrame.origin.y = max(visible.minY, min(visible.maxY - clamped, nextFrame.minY))
        }

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.20
            ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            panel.animator().setFrame(nextFrame, display: true)
        }, completionHandler: { [weak self] in
            Task { @MainActor [weak self] in
                self?.panel.invalidateShadow()
            }
        })
    }

    private func positionOnActiveScreenIfNeeded() {
        let screen = activeScreen()
        guard let visible = screen?.visibleFrame else { return }
        let width = min(panelWidth, visible.width)
        let height = min(preferredHeight, visible.height)
        let preserve = hasPositionedOnce && visible.intersects(panel.frame.insetBy(dx: 40, dy: 20))
        let x = preserve ? panel.frame.midX - width / 2 : round(visible.midX - width / 2)
        let top = preserve ? panel.frame.maxY : round(visible.maxY - min(180, visible.height * 0.20))
        let next = NSRect(
            x: max(visible.minX, min(x, visible.maxX - width)),
            y: max(visible.minY, min(top - height, visible.maxY - height)),
            width: width, height: height
        )
        if next != panel.frame { panel.setFrame(next, display: true) }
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
            draftText: controller.editingPrompt == nil ? Binding(
                get: { controller.draftText },
                set: { text in
                    // A keyboard edit takes over from dictation, including permission startup.
                    if controller.speech.isActive { controller.speech.stop() }
                    controller.draftText = text
                }
            ) : $controller.editedText,
            editingPrompt: controller.editingPrompt,
            focusTrigger: controller.currentFocusTrigger,
            composerID: controller.currentComposerID,
            isDarkMode: controller.isDarkMode,
            isPanelVisible: controller.isPanelVisible,
            isDraggingImage: controller.isDraggingImage,
            themeShortcutHint: controller.themeShortcutHint,
            onSubmit: { controller.submit() },
            onBeginPromptEdit: { controller.beginPromptEdit($0) },
            onCancelPromptEdit: { controller.cancelPromptEdit() },
            onToggleVoice: { controller.toggleVoice() },
            onToggleListen: { msg in
                if controller.speech.isActive { controller.speech.stop() }
                controller.engine.toggleListen(for: msg)
            },
            onNewChat: { controller.startNewChat() },
            onOpenInMain: { controller.openCurrentThreadInMain() },
            onToggleTheme: { controller.onToggleTheme?() },
            onOpenLink: { url in controller.openExternalLink(url) },
            onSignIn: { controller.requestSignIn() },
            onClose: { controller.hide() },
            onHeightChange: { controller.updateHeight($0) }
        )
    }
}
