import AppKit

final class ImageDropContainerView: NSView {
    var onDragStateChanged: ((Bool) -> Void)?
    var onFilesDropped: (([ComposerImage]) -> Void)?

    private var canAcceptCurrentDrag = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes(ComposerImage.supportedPasteboardTypes)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        canAcceptCurrentDrag = ComposerImage.canReadAttachment(from: sender.draggingPasteboard)
        onDragStateChanged?(canAcceptCurrentDrag)
        return canAcceptCurrentDrag ? .copy : []
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        canAcceptCurrentDrag ? .copy : []
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        canAcceptCurrentDrag = false
        onDragStateChanged?(false)
    }

    override func draggingEnded(_ sender: NSDraggingInfo) {
        canAcceptCurrentDrag = false
        onDragStateChanged?(false)
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        canAcceptCurrentDrag = false
        onDragStateChanged?(false)
        let files = ComposerImage.attachments(from: sender.draggingPasteboard)
        guard !files.isEmpty else { return false }
        onFilesDropped?(files)
        return true
    }
}

final class FloatingAssistantPanel: NSPanel {
    var onEscape: (() -> Void)?
    var onPasteFiles: (([ComposerImage]) -> Void)?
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

    override func orderOut(_ sender: Any?) {
        resetDragState()
        super.orderOut(sender)
    }

    override func resignKey() {
        resetDragState()
        super.resignKey()
    }

    private func resetDragState() {
        dragStartMouse = nil
        isDraggingWindow = false
        isSnappedToCenter = false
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
            if handleCommandKeyEvent(event) {
                return
            }
            // Leave Escape to the input method during composition.
            if event.keyCode == 53,
               event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty {
                let hasMarkedText = (firstResponder as? NSTextInputClient)?.hasMarkedText() ?? false
                if !hasMarkedText {
                    if !event.isARepeat { onEscape?() }
                    return
                }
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
                resetDragState()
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
            resetDragState()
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
        let files = ComposerImage.attachments(from: .general)
        if !files.isEmpty, let onPasteFiles {
            onPasteFiles(files)
            return true
        }
        if let textView = firstResponder as? NSTextView, textView.isEditable {
            // Native plain-text paste handles replacing identical text without double-inserting
            textView.pasteAsPlainText(self)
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
                if NSApp.sendAction(selector, to: current, from: self) {
                    return true
                }
            }
            responder = current.nextResponder
        }
        return NSApp.sendAction(selector, to: nil, from: self)
    }

    private func handleCommandKeyEvent(_ event: NSEvent) -> Bool {
        guard event.type == .keyDown else { return false }
        // Strip Caps Lock / Numeric Pad / Function flags so Caps Lock never breaks shortcuts
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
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
