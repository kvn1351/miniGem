import AppKit
import SwiftUI
import WebKit

@MainActor
final class App: NSObject, NSApplicationDelegate, NSWindowDelegate, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    private let window: NSWindow
    private let backdrop = MainWindowBackdropView(frame: .zero)
    private let web: WKWebView
    private let world = WKContentWorld.world(name: "miniGem")
    private let home = URL(string: "https://gemini.google.com/app")!
    private let overlay = QuickOverlayController()
    private var hotKeys: HotKeys?
    private var screenshotTask: Task<Void, Never>?
    private var lastLoadedHost: String?

    override init() {
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1120, height: 780),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: true
        )
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        web = WKWebView(frame: .zero, configuration: config)
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        func script(_ name: String) -> String {
            try! String(contentsOf: Bundle.main.url(forResource: name, withExtension: "js")!, encoding: .utf8)
        }
        let source = script("bridge").replacingOccurrences(of: "// GEMINI_REFINED", with: script("content"))
        let controller = web.configuration.userContentController
        controller.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: world))
        controller.add(self, contentWorld: world, name: "miniGemLayout")
        controller.add(self, contentWorld: world, name: "miniGemWindowDrag")

        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = true
        web.isInspectable = true
        // Transparent WebView + underPageBackgroundColor lets native macOS translucent glass shine through Gemini's sidebar
        web.setValue(false, forKey: "drawsBackground")
        web.underPageBackgroundColor = .clear

        window.delegate = self
        window.title = "miniGem"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isOpaque = false
        window.backgroundColor = .clear
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 520, height: 440)

        backdrop.frame = window.contentView?.bounds ?? NSRect(x: 0, y: 0, width: 1120, height: 780)
        backdrop.autoresizingMask = [.width, .height]
        web.frame = backdrop.bounds
        web.autoresizingMask = [.width, .height]
        backdrop.addSubview(web)
        window.contentView = backdrop
        window.center()

        overlay.onOpenInMainWindow = { [weak self] url in
            self?.openConversationInMainWindow(url)
        }
        overlay.onRequestSignIn = { [weak self] in
            guard let self else { return }
            self.showMainWindow()
            Task { await self.performAction("sign-in") }
        }

        makeMenu()
        hotKeys = HotKeys { [weak self] id in
            Task { @MainActor in
                if id == 1 {
                    self?.toggleQuickOverlay()
                } else {
                    self?.screenshotToOverlay()
                }
            }
        }

        showMainWindow()
        web.load(URLRequest(url: home))

        // Pre-warm the overlay's backing Gemini session shortly after launch so ⌥Space is instant
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
            self?.overlay.warmUp()
        }

        if let conflicts = hotKeys?.conflicts, !conflicts.isEmpty {
            alert("Global shortcut unavailable: \(conflicts.joined(separator: ", ")). Free it in System Settings → Keyboard → Keyboard Shortcuts, then reopen miniGem. The Chat menu still works.")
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
        app.addItem(NSMenuItem.separator())
        app.addItem(withTitle: "Hide miniGem", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        app.addItem(withTitle: "Quit miniGem", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        let chat = menu("Chat")
        chat.addItem(withTitle: "New Chat", action: #selector(newChat), keyEquivalent: "n")
        chat.addItem(withTitle: "Quick Assistant Overlay", action: #selector(toggleQuickOverlay), keyEquivalent: " ").keyEquivalentModifierMask = .option
        chat.addItem(withTitle: "Screenshot to Quick Overlay", action: #selector(screenshotToOverlay), keyEquivalent: "2").keyEquivalentModifierMask = [.command, .shift]
        chat.addItem(NSMenuItem.separator())
        chat.addItem(withTitle: "Reload", action: #selector(reload), keyEquivalent: "r")
        chat.addItem(withTitle: "Close Window", action: #selector(closeWindow), keyEquivalent: "w")

        let edit = menu("Edit")
        for (name, action, key) in [("Undo", "undo:", "z"), ("Redo", "redo:", "Z"), ("Cut", "cut:", "x"), ("Copy", "copy:", "c"), ("Select All", "selectAll:", "a")] {
            edit.addItem(withTitle: name, action: Selector(action), keyEquivalent: key)
        }
        let paste = NSMenuItem(title: "Paste", action: #selector(pasteFromClipboard(_:)), keyEquivalent: "v")
        paste.target = self
        edit.insertItem(paste, at: edit.items.count - 1)
        NSApp.mainMenu = bar
    }

    private func showMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(web)
    }

    private func openConversationInMainWindow(_ url: URL?) {
        showMainWindow()
        let target = url ?? home
        if web.url != target {
            web.load(URLRequest(url: target))
        } else {
            web.reload()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return true
    }

    @objc private func closeWindow() {
        if overlay.isVisible && !window.isKeyWindow {
            overlay.hide()
        } else {
            window.close()
        }
    }

    @objc private func newChat() {
        showMainWindow()
        web.load(URLRequest(url: home))
    }

    @objc private func reload() {
        web.reload()
    }

    @objc private func settings() {
        showMainWindow()
        Task { await self.performAction("settings") }
    }

    @objc private func toggleQuickOverlay() {
        overlay.toggle()
    }

    @objc private func screenshotToOverlay() {
        screenshotTask?.cancel()
        screenshotTask = Task { [weak self] in
            guard let self else { return }
            do {
                guard CGPreflightScreenCaptureAccess() else {
                    self.showCapturePermission()
                    return
                }
                // Hide overlay briefly if open so it doesn't obstruct the area being captured
                let wasVisible = self.overlay.isVisible
                if wasVisible { self.overlay.hide() }

                guard let data = try await captureRegion() else {
                    if wasVisible { self.overlay.show() }
                    return
                }
                try Task.checkCancellation()
                self.overlay.showNewChatWithScreenshot(.screenshot(data))
            } catch is CancellationError {
                return
            } catch {
                if !CGPreflightScreenCaptureAccess() {
                    self.showCapturePermission()
                } else {
                    self.alert(error.localizedDescription)
                }
            }
        }
    }

    private func showCapturePermission() {
        showMainWindow()
        let sheet = NSAlert()
        sheet.messageText = "Allow screenshots in miniGem"
        sheet.informativeText = """
        macOS requires Screen Recording access to capture a selected area into the quick assistant overlay.

        Turn on miniGem under Screen & System Audio Recording. If it’s missing, click + and select miniGem.app. Reopen miniGem if prompted, then press ⇧⌘2 again.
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
        showMainWindow()
        let sheet = NSAlert()
        sheet.messageText = "Sign in to attach images"
        sheet.informativeText = "Sign in to Google in miniGem to attach screenshots or paste images."
        sheet.addButton(withTitle: "Sign In to Gemini")
        sheet.addButton(withTitle: "Cancel")
        sheet.beginSheetModal(for: window) { [weak self] response in
            guard response == .alertFirstButtonReturn, let self else { return }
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

    // MARK: - WKScriptMessageHandler (Main Window Glass Sidebar & Drag)

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == "miniGemWindowDrag" {
            if let event = NSApp.currentEvent {
                window.performDrag(with: event)
            }
            return
        }
        guard message.name == "miniGemLayout", let dict = message.body as? [String: Any] else { return }
        let width = (dict["sidebarWidth"] as? NSNumber)?.doubleValue ?? 0
        let isDark = dict["isDark"] as? Bool ?? false
        let surfaceColor: NSColor?
        if let r = (dict["surfaceR"] as? NSNumber)?.doubleValue,
           let g = (dict["surfaceG"] as? NSNumber)?.doubleValue,
           let b = (dict["surfaceB"] as? NSNumber)?.doubleValue {
            surfaceColor = NSColor(srgbRed: CGFloat(r), green: CGFloat(g), blue: CGFloat(b), alpha: 1)
        } else {
            surfaceColor = nil
        }
        backdrop.updateLayout(sidebarWidth: CGFloat(width), surfaceColor: surfaceColor, isDark: isDark)
        let desired: NSAppearance.Name = isDark ? .darkAqua : .aqua
        if window.appearance?.name != desired {
            window.appearance = NSAppearance(named: desired)
        }
    }

    // MARK: - WKNavigationDelegate

    private func isAllowedInternalHost(_ host: String) -> Bool {
        let h = host.lowercased()
        if h == "gemini.google.com"
            || h == "accounts.youtube.com"
            || h == "myaccount.google.com"
            || h == "gds.google.com"
            || h == "ogs.google.com"
            || h == "apis.google.com"
            || h == "ssl.gstatic.com" {
            return true
        }
        if h.hasPrefix("accounts.google.") || h.hasPrefix("consent.google.") {
            return true
        }
        return false
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        let host = webView.url?.host
        // If user just finished Google Sign-In and returned to gemini.google.com, refresh the overlay session too!
        if host == home.host && lastLoadedHost != nil && lastLoadedHost != home.host {
            overlay.engine.reloadSession()
        }
        lastLoadedHost = host
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        let nsError = error as NSError
        // Ignore benign cancellations and WebKit policy-change interrupts (code 102)
        if nsError.code == NSURLErrorCancelled || (nsError.domain == "WebKitErrorDomain" && nsError.code == 102) {
            return
        }
        alert(error.localizedDescription)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        self.webView(webView, didFail: navigation, withError: error)
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard action.targetFrame?.isMainFrame != false, let url = action.request.url else {
            decisionHandler(.allow)
            return
        }
        let host = url.host ?? ""
        let isGoogleFlow = isAllowedInternalHost(host)
            || (host.hasPrefix("www.google.") && (url.path.hasPrefix("/sorry/") || url.path.hasPrefix("/accounts/") || url.path.hasPrefix("/signin")))

        // Allow Google/Gemini/Auth hosts and programmatic sign-in redirects (e.g., regional accounts or SSO)
        if url.scheme == "https", (isGoogleFlow || action.navigationType != .linkActivated) {
            if action.targetFrame == nil {
                web.load(action.request)
                decisionHandler(.cancel)
            } else {
                decisionHandler(.allow)
            }
        } else {
            if ["http", "https"].contains(url.scheme), action.navigationType == .linkActivated {
                NSWorkspace.shared.open(url)
            }
            decisionHandler(.cancel)
        }
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url {
            let host = url.host ?? ""
            if url.scheme == "https", isAllowedInternalHost(host) {
                webView.load(navigationAction.request)
            } else if ["http", "https"].contains(url.scheme) {
                NSWorkspace.shared.open(url)
            }
        }
        return nil
    }

    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.beginSheetModal(for: window) { response in completionHandler(response == .OK ? panel.urls : nil) }
    }

    private func alert(_ message: String) {
        showMainWindow()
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
