import AppKit
import SwiftUI
import WebKit

final class MainAppWindow: NSWindow {
    var suppressMain = false
    var matchesToggleThemeEvent: ((NSEvent) -> Bool)?
    var onToggleThemeShortcut: (() -> Void)?

    override var canBecomeMain: Bool { !suppressMain && super.canBecomeMain }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.type == .keyDown, matchesToggleThemeEvent?(event) == true {
            onToggleThemeShortcut?()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

@MainActor
final class App: NSObject, NSApplicationDelegate, NSWindowDelegate, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    private static let compactWidth: CGFloat = 720
    // Gemini enables its mobile layout below 960 CSS pixels.
    private static let desktopViewportWidth: CGFloat = 962

    private let window: MainAppWindow
    private let backdrop = MainWindowBackdropView(frame: .zero)
    private let web: WKWebView
    private let world = WKContentWorld.world(name: "miniGem")
    private let home = GeminiPolicy.homeURL

    private let themeController = ThemeController()
    private let shortcutStore = ShortcutStore()
    private let settingsStore = SettingsStore()
    private let imageProxy = GoogleImageProxy()
    private let screenshots = ScreenshotCoordinator()
    private lazy var overlay = QuickOverlayController()
    private lazy var settingsController = SettingsWindowController(store: settingsStore, shortcuts: shortcutStore)
    private lazy var aboutController = AboutWindowController()

    private var hotKeys: HotKeys?
    private var lastLoadedHost: String?
    private var settingsPatchChain: Task<Void, Never>?
    private var themeButton: NSButton?
    private var overlayMenuItem: NSMenuItem?
    private var screenshotAreaMenuItem: NSMenuItem?
    private var screenshotActiveAppMenuItem: NSMenuItem?

    override init() {
        window = MainAppWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1120, height: 780),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: true
        )
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.applicationNameForUserAgent = GeminiPolicy.safariUserAgentAppName
        web = WKWebView(frame: .zero, configuration: config)
        super.init()
    }

    deinit {
        settingsPatchChain?.cancel()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        installWebScripts()
        configureMainWindow()
        wireControllers()
        makeMenu()
        registerHotKeys()

        themeController.applyInitial()
        showMainWindow()
        web.load(URLRequest(url: home))

        // Pre-warm the overlay's backing Gemini session shortly after launch so summoning is instant
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
            self?.overlay.warmUp()
        }

        if let conflicts = hotKeys?.conflicts, !conflicts.isEmpty {
            let labels = ShortcutAction.allCases.compactMap { conflicts[$0] }
            alert("Global shortcut unavailable: \(labels.joined(separator: ", ")). You can change shortcuts in Settings → Shortcuts (⌘,) or free them in System Settings → Keyboard → Keyboard Shortcuts.")
        }
    }

    private func installWebScripts() {
        let controller = web.configuration.userContentController
        if let bridge = GeminiPolicy.loadBundledScript("bridge"),
           let content = GeminiPolicy.loadBundledScript("content"),
           let compact = GeminiPolicy.loadBundledScript("compact") {
            let source = "const compactWidth = \(Int(Self.compactWidth));\n"
                + bridge.replacingOccurrences(of: "// GEMINI_REFINED", with: content)
                    .replacingOccurrences(of: "// MINIGEM_COMPACT", with: compact)
            controller.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: world))
        }
        if let subframe = GeminiPolicy.loadBundledScript("subframe-lightbox") {
            controller.addUserScript(WKUserScript(source: subframe, injectionTime: .atDocumentEnd, forMainFrameOnly: false, in: world))
        }

        let weakHandler = WeakScriptMessageHandler(self)
        controller.add(weakHandler, contentWorld: world, name: "miniGemWindowDrag")
        controller.add(weakHandler, contentWorld: world, name: "miniGemProxyImage")
        controller.add(weakHandler, contentWorld: world, name: "miniGemOpenSettings")
        controller.add(weakHandler, contentWorld: world, name: "miniGemCompactAction")
    }

    private func configureMainWindow() {
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = false
        #if DEBUG
        web.isInspectable = true
        #endif
        web.setValue(false, forKey: "drawsBackground")
        web.underPageBackgroundColor = .clear

        window.title = "miniGem"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isOpaque = false
        window.backgroundColor = .clear
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 520, height: 440)

        backdrop.frame = window.contentView?.bounds ?? NSRect(x: 0, y: 0, width: 1120, height: 780)
        backdrop.autoresizingMask = [.width, .height]
        backdrop.setEmbeddedWebView(web)
        window.contentView = backdrop
        window.delegate = self
        installTitlebarThemeButton()
        window.center()
    }

    func windowDidResize(_ notification: Notification) {
        updateWebViewport()
    }

    private func updateWebViewport() {
        let width = window.contentLayoutRect.width
        let zoom = web.url?.host == home.host && width > Self.compactWidth
            ? min(1, width / Self.desktopViewportWidth) : 1
        if web.pageZoom != zoom { web.pageZoom = zoom }
    }

    private func wireControllers() {
        let matchToggleTheme: (NSEvent) -> Bool = { [weak self] event in
            guard let self, let combo = self.shortcutStore.combo(for: .toggleTheme) else { return false }
            return KeyCombo(event: event) == combo
        }

        window.matchesToggleThemeEvent = matchToggleTheme
        window.onToggleThemeShortcut = { [weak self] in
            self?.toggleTheme()
        }

        themeController.onChange = { [weak self] mode, isDark, pushToWeb in
            guard let self else { return }
            self.window.appearance = mode.nsAppearance
            self.backdrop.updateAppearance(isDark: isDark)
            self.overlay.applyAppearance(isDark: isDark)
            self.settingsController.applyAppearance(mode: mode)
            self.aboutController.applyAppearance(mode: mode)
            self.settingsStore.syncThemeMode(mode)
            self.updateThemeButtonIcon()
            if pushToWeb {
                self.pushThemeToWeb()
            }
        }

        overlay.onOpenInMainWindow = { [weak self] url in
            self?.openConversationInMainWindow(url)
        }
        overlay.onRequestSignIn = { [weak self] in
            guard let self else { return }
            self.showMainWindow()
            Task { await self.performAction("sign-in") }
        }
        overlay.onToggleTheme = { [weak self] in
            self?.toggleTheme()
        }
        overlay.onOpenSettings = { [weak self] in
            self?.settings()
        }
        overlay.matchesToggleThemeEvent = matchToggleTheme
        overlay.onWillActivateOverlayOnly = { [weak self] in
            self?.window.suppressMain = true
        }
        overlay.onDidActivateOverlayOnly = { [weak self] in
            self?.window.suppressMain = false
        }

        settingsStore.onLoadFromWeb = { [weak self] includePicker in
            guard let self else { return nil }
            return await self.loadSettingsFromWeb(includePickerOptions: includePicker)
        }
        settingsStore.onApplyPatchToWeb = { [weak self] patch in
            self?.enqueueSettingsPatch(patch)
        }
        settingsStore.onSetThemeMode = { [weak self] mode in
            self?.themeController.setMode(mode, pushToWeb: true)
        }

        screenshots.onRequirePermission = { [weak self] in
            self?.showCapturePermission()
        }
        screenshots.onError = { [weak self] message in
            self?.alert(message)
        }
    }

    private func registerHotKeys() {
        hotKeys = HotKeys(bindings: shortcutStore.globalBindings()) { [weak self] action in
            switch action {
            case .toggleOverlay:
                self?.toggleQuickOverlay()
            case .screenshotArea:
                self?.screenshotToOverlay()
            case .screenshotActiveApp:
                self?.screenshotActiveAppToOverlay()
            case .toggleTheme:
                self?.toggleTheme()
            }
        }
        shortcutStore.conflicts = hotKeys?.conflicts ?? [:]
        syncMenuShortcuts()

        shortcutStore.onBindingsChanged = { [weak self] in
            guard let self else { return }
            self.shortcutStore.conflicts = self.hotKeys?.reload(bindings: self.shortcutStore.globalBindings()) ?? [:]
            self.syncMenuShortcuts()
        }
        shortcutStore.onRecordingStateChanged = { [weak self] isRecording in
            guard let self else { return }
            if isRecording {
                self.hotKeys?.suspend()
            } else {
                self.shortcutStore.conflicts = self.hotKeys?.resume() ?? [:]
            }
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
        app.addItem(withTitle: "About miniGem", action: #selector(showAbout), keyEquivalent: "")
        app.addItem(NSMenuItem.separator())
        app.addItem(withTitle: "Settings…", action: #selector(settings), keyEquivalent: ",")
        app.addItem(NSMenuItem.separator())
        app.addItem(withTitle: "Hide miniGem", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        app.addItem(withTitle: "Quit miniGem", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        let chat = menu("Chat")
        chat.addItem(withTitle: "New Chat", action: #selector(newChat), keyEquivalent: "n")
        let overlayItem = chat.addItem(withTitle: "Quick Assistant Overlay", action: #selector(toggleQuickOverlay), keyEquivalent: " ")
        overlayItem.keyEquivalentModifierMask = .option
        overlayMenuItem = overlayItem
        let areaItem = chat.addItem(withTitle: "Screenshot Area to Quick Overlay", action: #selector(screenshotToOverlay), keyEquivalent: "2")
        areaItem.keyEquivalentModifierMask = [.command, .shift]
        screenshotAreaMenuItem = areaItem
        let activeAppItem = chat.addItem(withTitle: "Screenshot Active App to Quick Overlay", action: #selector(screenshotActiveAppToOverlay), keyEquivalent: "3")
        activeAppItem.keyEquivalentModifierMask = [.command, .shift]
        screenshotActiveAppMenuItem = activeAppItem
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
        window.suppressMain = false
        window.deminiaturize(nil)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.makeMain()
        window.orderFrontRegardless()
        window.makeFirstResponder(web)
    }

    private func openConversationInMainWindow(_ url: URL?) {
        let target = url ?? home
        showMainWindow()
        web.load(URLRequest(url: target))
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return true
    }

    @objc private func closeWindow() {
        if aboutController.isKeyWindow {
            aboutController.close()
        } else if settingsController.isKeyWindow {
            settingsController.close()
        } else if overlay.isKeyWindow {
            overlay.hide()
        } else if window.isKeyWindow {
            window.close()
        } else {
            NSApp.keyWindow?.close()
        }
    }

    @objc private func showAbout() {
        if overlay.isVisible {
            overlay.hide(restorePreviousApp: false)
        }
        aboutController.show(relativeTo: window.isVisible ? window : nil)
    }

    @objc private func newChat() {
        showMainWindow()
        web.load(URLRequest(url: home))
    }

    @objc private func reload() {
        web.reload()
    }

    @objc private func settings() {
        if overlay.isVisible {
            overlay.hide(restorePreviousApp: false)
        }
        settingsController.show(relativeTo: window.isVisible ? window : nil)
    }

    private func syncMenuShortcuts() {
        func apply(_ combo: KeyCombo?, to item: NSMenuItem?) {
            guard let item else { return }
            if let combo {
                item.keyEquivalent = combo.menuKeyEquivalent
                item.keyEquivalentModifierMask = combo.modifierFlags
            } else {
                item.keyEquivalent = ""
                item.keyEquivalentModifierMask = []
            }
        }
        apply(shortcutStore.combo(for: .toggleOverlay), to: overlayMenuItem)
        apply(shortcutStore.combo(for: .screenshotArea), to: screenshotAreaMenuItem)
        apply(shortcutStore.combo(for: .screenshotActiveApp), to: screenshotActiveAppMenuItem)
        overlay.themeShortcutHint = shortcutStore.combo(for: .toggleTheme)?.displayString
        updateThemeButtonIcon()
    }

    private func loadSettingsFromWeb(includePickerOptions: Bool) async -> [String: Any]? {
        do {
            let result = try await web.callAsyncJavaScript(
                "return await globalThis.miniGem('get-settings', value)",
                arguments: ["value": includePickerOptions],
                in: nil,
                contentWorld: world
            )
            guard let json = result as? String, !json.isEmpty,
                  let data = json.data(using: .utf8),
                  let parsed = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                return nil
            }
            return parsed
        } catch {
            return nil
        }
    }

    /// Serializes Settings patches in strict FIFO order so rapid slider/text updates never race out of order.
    private func enqueueSettingsPatch(_ patch: [String: Any]) {
        let previous = settingsPatchChain
        settingsPatchChain = Task { @MainActor [weak self] in
            await previous?.value
            guard let self, !Task.isCancelled else { return }
            _ = try? await self.web.callAsyncJavaScript(
                "return await globalThis.miniGem('update-settings', value)",
                arguments: ["value": patch],
                in: nil,
                contentWorld: self.world
            )
            if patch["model"] != nil || patch["thinking"] != nil
                || patch["overlayCustomDefaults"] != nil || patch["overlayModel"] != nil || patch["overlayThinking"] != nil {
                self.overlay.engine.applyModelDefaults()
            }
        }
    }

    private func pushThemeToWeb() {
        let payload = themeController.webThemePayload
        Task { [weak self] in
            guard let self else { return }
            _ = try? await self.web.callAsyncJavaScript(
                "return await globalThis.miniGem('set-theme', value)",
                arguments: ["value": payload],
                in: nil,
                contentWorld: self.world
            )
        }
    }

    @objc private func toggleTheme() {
        themeController.toggleLightDark()
    }

    private func installTitlebarThemeButton() {
        let button = NSButton(frame: NSRect(x: 78, y: 0, width: 26, height: 22))
        button.bezelStyle = .accessoryBarAction
        button.isBordered = false
        button.wantsLayer = true
        button.layer?.cornerRadius = 6
        button.imagePosition = .imageOnly
        button.target = self
        button.action = #selector(toggleTheme)
        themeButton = button

        if let zoom = window.standardWindowButton(.zoomButton), let titlebar = zoom.superview {
            button.translatesAutoresizingMaskIntoConstraints = false
            titlebar.addSubview(button)
            NSLayoutConstraint.activate([
                button.leadingAnchor.constraint(equalTo: zoom.trailingAnchor, constant: 12),
                button.centerYAnchor.constraint(equalTo: zoom.centerYAnchor),
                button.widthAnchor.constraint(equalToConstant: 26),
                button.heightAnchor.constraint(equalToConstant: 22),
            ])
        } else {
            button.autoresizingMask = [.maxXMargin, .minYMargin]
            button.frame = NSRect(x: 78, y: backdrop.bounds.height - 30, width: 26, height: 22)
            backdrop.addSubview(button)
        }
        updateThemeButtonIcon()
    }

    private func updateThemeButtonIcon() {
        let isDark = themeController.isDark
        let symbolName = isDark ? "sun.max" : "moon"
        let config = NSImage.SymbolConfiguration(pointSize: 12.5, weight: .medium)
        themeButton?.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Toggle Dark/Light Mode")?
            .withSymbolConfiguration(config)
        themeButton?.contentTintColor = isDark ? NSColor.white.withAlphaComponent(0.75) : NSColor.black.withAlphaComponent(0.70)
        let themeShortcut = shortcutStore.combo(for: .toggleTheme)?.displayString
        let suffix = themeShortcut.map { " (\($0))" } ?? ""
        themeButton?.toolTip = (isDark ? "Switch to Light Mode" : "Switch to Dark Mode") + suffix
    }

    @objc private func toggleQuickOverlay() {
        overlay.toggle()
    }

    @objc private func screenshotToOverlay() {
        screenshots.captureArea(into: overlay)
    }

    @objc private func screenshotActiveAppToOverlay() {
        screenshots.captureActiveApp(into: overlay, mainWindow: window)
    }

    private func showCapturePermission() {
        guard window.attachedSheet == nil else { return }
        showMainWindow()
        let areaKey = shortcutStore.combo(for: .screenshotArea)?.displayString ?? "⇧⌘2"
        let appKey = shortcutStore.combo(for: .screenshotActiveApp)?.displayString ?? "⇧⌘3"
        let sheet = NSAlert()
        sheet.messageText = "Allow screenshots in miniGem"
        sheet.informativeText = """
        macOS requires Screen Recording access to capture screenshots into the quick assistant overlay.

        Turn on miniGem under Screen & System Audio Recording. If it’s missing, click + and select miniGem.app. Reopen miniGem if prompted, then press \(areaKey) or \(appKey) again.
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
        // Only route to overlay when the overlay panel itself is the key window (never steal paste from Settings!)
        if overlay.isKeyWindow {
            overlay.pasteFromClipboard()
            return
        }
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
            arguments["value"] = await image.bridgePayloadAsync()
        }
        return try await web.callAsyncJavaScript(
            "return await globalThis.miniGem(action, value)",
            arguments: arguments,
            in: nil,
            contentWorld: world
        ) as? String ?? ""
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

    // MARK: - WKScriptMessageHandler

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == "miniGemCompactAction" {
            guard message.frameInfo.isMainFrame, web.url?.host == home.host,
                  let action = message.body as? String else { return }
            switch action {
            case "enter": themeButton?.isHidden = true
            case "leave": themeButton?.isHidden = false
            case "expand": window.zoom(nil)
            default: break
            }
            return
        }
        if message.name == "miniGemOpenSettings" {
            settings()
            return
        }
        if message.name == "miniGemWindowDrag" {
            if let event = NSApp.currentEvent {
                window.performDrag(with: event)
            }
            return
        }
        if message.name == "miniGemProxyImage",
           let dict = message.body as? [String: Any],
           let id = dict["id"] as? String,
           let urlString = dict["url"] as? String {
            Task { [weak self] in
                await self?.resolveProxyImage(id: id, urlString: urlString)
            }
        }
    }

    private func resolveProxyImage(id: String, urlString: String) async {
        let resolved: GoogleImageProxy.ResolvedImage?
        if let url = URL(string: urlString) {
            resolved = await imageProxy.fetchImage(url: url, cookieStore: web.configuration.websiteDataStore.httpCookieStore)
        } else {
            resolved = nil
        }
        // Always call back into JS (even with empty strings on failure) so pendingProxyImages never leaks DOM nodes
        _ = try? await web.callAsyncJavaScript(
            "globalThis.miniGemResolveImage?.(id, mime, base64)",
            arguments: [
                "id": id,
                "mime": resolved?.mimeType ?? "",
                "base64": resolved?.base64 ?? "",
            ],
            in: nil,
            contentWorld: world
        )
    }

    // MARK: - WKNavigationDelegate

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        updateWebViewport()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        let host = webView.url?.host
        if host == home.host {
            pushThemeToWeb()
        } else {
            themeButton?.isHidden = false
        }
        // Only reload the overlay session after sign-in if the overlay was actually signed out
        if host == home.host && lastLoadedHost != nil && lastLoadedHost != home.host && overlay.engine.signedOut {
            overlay.engine.reloadSession()
        }
        lastLoadedHost = host
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        let nsError = error as NSError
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
        let isGoogleFlow = GeminiPolicy.isGoogleAuthURL(url)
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
            if url.scheme == "https", GeminiPolicy.isAllowedInternalHost(host) {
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
        guard window.attachedSheet == nil else { return }
        showMainWindow()
        let alert = NSAlert()
        alert.messageText = "miniGem"
        alert.informativeText = message
        alert.beginSheetModal(for: window)
    }
}

@main
struct MiniGemEntry {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = App()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        withExtendedLifetime(delegate) { app.run() }
    }
}
