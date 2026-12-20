import AppKit
import SwiftUI
import WebKit

@MainActor
final class App: NSObject, NSApplicationDelegate, NSWindowDelegate, WKNavigationDelegate, WKUIDelegate {
    private let window = GeminiWindow(contentRect: NSRect(x: 0, y: 0, width: 1050, height: 760),
                                  styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: true)
    private let surface = NSView()
    private let chatMinimum = NSSize(width: 370, height: 420)
    private let web = WKWebView()
    private let world = WKContentWorld.world(name: "miniGem")
    private let home = URL(string: "https://gemini.google.com/app")!
    private var regularFrame: NSRect?
    private var hotKeys: HotKeys?
    private var operation: Task<Void, Never>?
    private var voiceTask: Task<Void, Never>?
    private var microphoneObserver: NSKeyValueObservation?
    private var capsule: (host: NSHostingView<VoiceCapsule>, chatFrame: NSRect)?
    private var captureNavigation: WKNavigation?
    private var pendingImage: ComposerImage?

    func applicationDidFinishLaunching(_ notification: Notification) {
        func script(_ name: String) -> String {
            try! String(contentsOf: Bundle.main.url(forResource: name, withExtension: "js")!, encoding: .utf8)
        }
        let source = script("bridge").replacingOccurrences(of: "// GEMINI_REFINED", with: script("content"))
        web.configuration.userContentController.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentEnd,
                                                                           forMainFrameOnly: true, in: world))
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = true
        window.delegate = self
        window.title = "miniGem"
        window.isReleasedWhenClosed = false
        window.minSize = chatMinimum
        window.contentView = surface
        web.frame = surface.bounds
        web.autoresizingMask = [.width, .height]
        surface.addSubview(web)
        window.center()
        makeMenu()
        hotKeys = HotKeys { [weak self] id in
            if id == 1 { self?.voice() } else { self?.screenshot() }
        }
        show()
        web.load(URLRequest(url: home))
        if let conflicts = hotKeys?.conflicts, !conflicts.isEmpty {
            alert("Global shortcut unavailable: \(conflicts.joined(separator: ", ")). Free it in System Settings → Keyboard → Keyboard Shortcuts (check Screenshots for ⇧⌘3), then reopen miniGem. The Chat menu still works.")
        }
    }

    private func makeMenu() {
        let bar = NSMenu()
        func menu(_ name: String) -> NSMenu {
            let submenu = NSMenu(title: name)
            bar.addItem(withTitle: name, action: nil, keyEquivalent: "").submenu = submenu
            return submenu
        }
        let app = menu("miniGem")
        app.addItem(withTitle: "Gemini Refined Settings…", action: #selector(settings), keyEquivalent: ",")
        app.addItem(withTitle: "Hide miniGem", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        app.addItem(withTitle: "Quit miniGem", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let chat = menu("Chat")
        chat.addItem(withTitle: "New Chat", action: #selector(newChat), keyEquivalent: "n")
        chat.addItem(withTitle: "Voice Prompt", action: #selector(voice), keyEquivalent: " ").keyEquivalentModifierMask = .option
        chat.addItem(withTitle: "Screenshot to New Chat", action: #selector(screenshot), keyEquivalent: "3").keyEquivalentModifierMask = [.command, .shift]
        chat.addItem(withTitle: "Toggle Floating Window", action: #selector(toggleFloat), keyEquivalent: "f").keyEquivalentModifierMask = [.command, .shift]
        chat.addItem(withTitle: "Reload", action: #selector(reload), keyEquivalent: "r")
        chat.addItem(withTitle: "Close", action: #selector(closeWindow), keyEquivalent: "w")
        let edit = menu("Edit")
        for (name, action, key) in [("Undo", "undo:", "z"), ("Redo", "redo:", "Z"), ("Cut", "cut:", "x"), ("Copy", "copy:", "c"), ("Select All", "selectAll:", "a")] {
            edit.addItem(withTitle: name, action: Selector(action), keyEquivalent: key)
        }
        let paste = NSMenuItem(title: "Paste", action: #selector(pasteFromClipboard(_:)), keyEquivalent: "v")
        paste.target = self
        edit.insertItem(paste, at: edit.items.count - 1)
        NSApp.mainMenu = bar
    }

    private func show() {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        if let capsule { window.makeFirstResponder(capsule.host) }
        else { window.makeFirstResponder(web) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if capsule != nil { toggleFloat() }
        show()
        return true
    }

    private func cancel() {
        operation?.cancel()
        voiceTask?.cancel()
        revealVoiceChat()
        if web.microphoneCaptureState != .none {
            web.setMicrophoneCaptureState(.none, completionHandler: nil)
        }
        pendingImage = nil
        captureNavigation = nil
    }

    func windowWillClose(_ notification: Notification) {
        cancel()
        if regularFrame != nil { toggleFloat() }
    }
    func applicationDidHide(_ notification: Notification) { cancel() }

    @objc private func closeWindow() { window.close() }

    @objc private func toggleFloat() {
        revealVoiceChat()
        if let frame = regularFrame {
            window.level = .normal
            window.collectionBehavior = []
            window.styleMask.insert(.resizable)
            window.setFrame(frame, display: true)
            regularFrame = nil
        } else if let frame = (NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main)?.visibleFrame {
            regularFrame = window.frame
            window.styleMask.remove(.resizable)
            window.level = .floating
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            window.setFrame(NSRect(x: frame.maxX - 456, y: frame.maxY - 576, width: 440, height: 560), display: true)
        }
    }

    @objc private func newChat() {
        cancel()
        show()
        web.load(URLRequest(url: home))
    }

    @objc private func reload() { cancel(); web.reload() }
    @objc private func settings() {
        if regularFrame != nil { toggleFloat() }
        Task { await self.performAction("settings") }
    }

    @objc private func voice() {
        if capsule != nil { stopVoice(); return }
        guard window.attachedSheet == nil else { show(); return }
        operation?.cancel()
        voiceTask?.cancel()
        if regularFrame == nil { toggleFloat() }
        showVoiceCapsule()
        voiceTask = Task { await startVoice() }
    }

    private func showVoiceCapsule() {
        let size = VoiceCapsule.size
        let host = NSHostingView(rootView: VoiceCapsule(startedAt: nil, stop: { [weak self] in self?.stopVoice() }))
        capsule = (host, window.frame)
        let visible = window.screen?.visibleFrame ?? window.frame
        web.alphaValue = 0
        web.autoresizingMask = []
        window.styleMask = .borderless
        window.minSize = .zero
        window.isOpaque = false
        window.backgroundColor = .clear
        window.isMovableByWindowBackground = true
        window.setFrame(NSRect(x: visible.midX - size.width / 2, y: visible.minY + 60,
                               width: size.width, height: size.height), display: true)
        host.frame = surface.bounds
        surface.addSubview(host)
        window.onEscape = { [weak self] in self?.closeWindow() }
        window.invalidateShadow()
        microphoneObserver = web.observe(\.microphoneCaptureState, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in self?.microphoneChanged() }
        }
        show()
    }

    private func revealVoiceChat() {
        guard let capsule else { return }
        voiceTask?.cancel()
        microphoneObserver = nil
        window.onEscape = nil
        capsule.host.removeFromSuperview()
        self.capsule = nil
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isMovableByWindowBackground = false
        window.isOpaque = true
        window.backgroundColor = .windowBackgroundColor
        window.minSize = chatMinimum
        window.setFrame(capsule.chatFrame, display: true)
        web.frame = surface.bounds
        web.autoresizingMask = [.width, .height]
        web.alphaValue = 1
        window.makeFirstResponder(web)
        window.invalidateShadow()
    }

    private func microphoneChanged() {
        guard let host = capsule?.host else { return }
        switch web.microphoneCaptureState {
        case .active where host.rootView.startedAt == nil:
            host.rootView = VoiceCapsule(startedAt: Date(), stop: host.rootView.stop)
            voiceTask?.cancel()
        case .none where host.rootView.startedAt != nil:
            revealVoiceChat()
        default:
            break
        }
    }

    private func startVoice() async {
        let deadline = ContinuousClock.now + .seconds(15)
        do {
            var clicked = false
            repeat {
                if !clicked, !web.isLoading {
                    let status = try await callBridge("voice-start")
                    try Task.checkCancellation()
                    if status.isEmpty {
                        clicked = true
                        microphoneChanged()
                    } else if status != "waiting" {
                        alert(status)
                        return
                    }
                }
                try await Task.sleep(for: .milliseconds(clicked ? 500 : 150))
            } while ContinuousClock.now < deadline
            alert("Gemini’s microphone didn’t start. Check the microphone permission and try again.")
        } catch is CancellationError {
            return
        } catch {
            if !Task.isCancelled { alert("Open a Gemini chat and try the microphone again.") }
        }
    }

    private func stopVoice() {
        revealVoiceChat()
        voiceTask = Task {
            let status = try? await callBridge("voice-stop")
            if !Task.isCancelled, status != "", web.microphoneCaptureState != .none {
                web.setMicrophoneCaptureState(.none, completionHandler: nil)
            }
        }
    }

    @objc private func pasteFromClipboard(_ sender: Any?) {
        guard window.isKeyWindow, web.url?.host == home.host,
              let image = ComposerImage.fromClipboard(.general) else {
            NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: sender)
            return
        }
        Task {
            await performAction("paste-image", image: image)
        }
    }

    @objc private func screenshot() {
        guard window.attachedSheet == nil else { show(); return }
        cancel()
        operation = Task {
            do {
                if !web.isLoading, web.url?.host == home.host,
                   try await callBridge("upload-access") == "sign-in-required" {
                    if !Task.isCancelled { showUploadSignIn() }
                    return
                }
                guard !Task.isCancelled else { return }
                guard CGPreflightScreenCaptureAccess() else {
                    showCapturePermission()
                    return
                }
                guard let image = try await captureRegion() else { return }
                try Task.checkCancellation()
                pendingImage = .screenshot(image)
                show()
                captureNavigation = web.load(URLRequest(url: home))
            } catch {
                guard !Task.isCancelled else { return }
                if !CGPreflightScreenCaptureAccess() { showCapturePermission() }
                else { alert(error.localizedDescription) }
            }
        }
    }

    private func showCapturePermission() {
        show()
        let sheet = NSAlert()
        sheet.messageText = "Allow screenshots in miniGem"
        sheet.informativeText = """
        macOS requires Screen Recording access to capture a selected area. Drag to attach it to a new Gemini draft, or press Escape to cancel. The message stays unsent.

        Turn on miniGem under Screen & System Audio Recording. If it’s missing, click + and select miniGem.app. Reopen miniGem if prompted, then press ⇧⌘3 again.
        """
        sheet.addButton(withTitle: "Open System Settings")
        sheet.addButton(withTitle: "Cancel")
        sheet.addButton(withTitle: "Show miniGem in Finder")
        sheet.beginSheetModal(for: window) { [weak self] response in
            switch response {
            case .alertFirstButtonReturn:
                let settings = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!
                if !NSWorkspace.shared.open(settings) {
                    self?.alert("Open System Settings → Privacy & Security → Screen & System Audio Recording and turn on miniGem.")
                }
            case .alertThirdButtonReturn:
                NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
            default:
                break
            }
        }
    }

    private func callBridge(_ action: String, image: ComposerImage? = nil) async throws -> String {
        var arguments: [String: Any] = ["action": action, "value": NSNull()]
        if let image {
            arguments["value"] = ["base64": image.data.base64EncodedString(), "name": image.name, "mimeType": image.mimeType]
        }
        return try await web.callAsyncJavaScript("return await globalThis.miniGem(action, value)",
            arguments: arguments, in: nil, contentWorld: world) as? String ?? ""
    }

    private func showUploadSignIn() {
        guard window.attachedSheet == nil else { return }
        show()
        let sheet = NSAlert()
        sheet.messageText = "Sign in to attach images"
        sheet.informativeText = "Gemini isn’t processing images in this signed-out session. Sign in to Google in miniGem, then try the screenshot shortcut or paste the image again."
        sheet.addButton(withTitle: "Sign In to Gemini")
        sheet.addButton(withTitle: "Cancel")
        sheet.beginSheetModal(for: window) { [weak self] response in
            guard response == .alertFirstButtonReturn, let self else { return }
            if self.regularFrame != nil { self.toggleFloat() }
            Task { await self.performAction("sign-in") }
        }
    }

    private func performAction(_ action: String, image: ComposerImage? = nil) async {
        do {
            let message = try await callBridge(action, image: image)
            guard !Task.isCancelled, window.isVisible else { return }
            switch message {
            case "sign-in-required": showUploadSignIn()
            case "native-paste": NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: nil)
            case "": break
            default: alert(message)
            }
        } catch {
            if !Task.isCancelled { alert("Open Gemini and finish signing in, then try again.\n\(error.localizedDescription)") }
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard let image = pendingImage, navigation === captureNavigation else { return }
        pendingImage = nil
        captureNavigation = nil
        operation = Task { await self.performAction("screenshot", image: image) }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        if navigation === captureNavigation { cancel() }
        if (error as NSError).code != NSURLErrorCancelled { alert(error.localizedDescription) }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        self.webView(webView, didFail: navigation, withError: error)
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard action.targetFrame?.isMainFrame != false, let url = action.request.url else { decisionHandler(.allow); return }
        let googleInterstitial = url.host == "www.google.com" && url.path.hasPrefix("/sorry/")
        if url.scheme == "https", googleInterstitial || ["gemini.google.com", "accounts.google.com", "consent.google.com"].contains(url.host) {
            if action.targetFrame == nil { web.load(action.request); decisionHandler(.cancel) } else { decisionHandler(.allow) }
        } else {
            if ["http", "https"].contains(url.scheme), action.navigationType == .linkActivated { NSWorkspace.shared.open(url) }
            decisionHandler(.cancel)
        }
    }

    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.beginSheetModal(for: window) { response in completionHandler(response == .OK ? panel.urls : nil) }
    }

    private func alert(_ message: String) {
        revealVoiceChat()
        show()
        let alert = NSAlert()
        alert.messageText = "miniGem"
        alert.informativeText = message
        alert.beginSheetModal(for: window)
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = App()
    app.delegate = delegate
    app.setActivationPolicy(.regular)
    withExtendedLifetime(delegate) { app.run() }
}
