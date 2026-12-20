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
    private let window: MainAppWindow
    private let backdrop = MainWindowBackdropView(frame: .zero)
    private let web: WKWebView
    private let world = WKContentWorld.world(name: "miniGem")
    private let home = URL(string: "https://gemini.google.com/app")!
    private let overlay = QuickOverlayController()
    private let shortcutStore = ShortcutStore()
    private let settingsStore = SettingsStore()
    private lazy var settingsController = SettingsWindowController(store: settingsStore, shortcuts: shortcutStore)
    private let aboutController = AboutWindowController()
    private var hotKeys: HotKeys?
    private var screenshotTask: Task<Void, Never>?
    private var lastLoadedHost: String?
    private var themeButton: NSButton?
    private var overlayMenuItem: NSMenuItem?
    private var screenshotAreaMenuItem: NSMenuItem?
    private var screenshotActiveAppMenuItem: NSMenuItem?
    private var themeMode: AppThemeMode = .system
    private var isDarkMode: Bool = true
    private var systemThemeObserver: NSObjectProtocol?

    override init() {
        window = MainAppWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1120, height: 780),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: true
        )
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.applicationNameForUserAgent = "Version/18.4 Safari/605.1.15"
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

        // Offset top-left header bar inside full-screen cross-origin image/file preview iframes below macOS traffic lights
        let subframeLightboxOffset = """
        (() => {
          if (window === window.top) return;
          const shiftHeader = () => {
            if (window.innerWidth < 400 || window.innerHeight < 300) return;
            if (document.querySelector('[data-minigem-sub-header="1"]')) return;
            for (const btn of document.querySelectorAll('button, [role="button"]')) {
              const r = btn.getBoundingClientRect();
              if (r.width >= 14 && r.height >= 14 && r.top >= 0 && r.top < 54 && r.left >= 0 && r.left < 120) {
                let hdr = btn;
                let cur = btn.parentElement;
                while (cur && cur !== document.body && cur !== document.documentElement) {
                  const cr = cur.getBoundingClientRect();
                  if (cr.height <= 110 && cr.top < 56) hdr = cur; else break;
                  cur = cur.parentElement;
                }
                hdr.setAttribute('data-minigem-sub-header', '1');
                hdr.style.setProperty('transform', 'translateY(34px)', 'important');
                return;
              }
            }
          };
          shiftHeader();
          new MutationObserver(shiftHeader).observe(document.documentElement, { childList: true, subtree: true });
          setTimeout(shiftHeader, 200);
          setTimeout(shiftHeader, 600);
        })();
        """
        controller.addUserScript(WKUserScript(source: subframeLightboxOffset, injectionTime: .atDocumentEnd, forMainFrameOnly: false, in: world))
        controller.add(self, contentWorld: world, name: "miniGemLayout")
        controller.add(self, contentWorld: world, name: "miniGemWindowDrag")
        controller.add(self, contentWorld: world, name: "miniGemProxyImage")
        controller.add(self, contentWorld: world, name: "miniGemOpenSettings")

        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = false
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
        backdrop.setEmbeddedWebView(web)
        window.contentView = backdrop
        installTitlebarThemeButton()
        window.center()

        if let saved = UserDefaults.standard.string(forKey: "miniGemTheme"),
           let parsed = AppThemeMode(rawValue: saved) {
            themeMode = parsed
        } else {
            themeMode = .system
        }
        applyThemeMode(themeMode, pushToWeb: false)

        systemThemeObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.themeMode == .system else { return }
                self.applyThemeMode(.system, pushToWeb: true)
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
        overlay.matchesToggleThemeEvent = { [weak self] event in
            guard let self, let combo = self.shortcutStore.combo(for: .toggleTheme) else { return false }
            return KeyCombo(event: event) == combo
        }
        window.matchesToggleThemeEvent = { [weak self] event in
            guard let self, let combo = self.shortcutStore.combo(for: .toggleTheme) else { return false }
            return KeyCombo(event: event) == combo
        }
        window.onToggleThemeShortcut = { [weak self] in
            self?.toggleTheme()
        }
        overlay.onWillActivateOverlayOnly = { [weak self] in
            guard let self else { return }
            self.window.suppressMain = true
            self.window.resignMain()
        }
        overlay.onDidActivateOverlayOnly = { [weak self] in
            self?.window.suppressMain = false
        }

        settingsStore.onLoadFromWeb = { [weak self] includePicker in
            guard let self else { return nil }
            return await self.loadSettingsFromWeb(includePickerOptions: includePicker)
        }
        settingsStore.onApplyPatchToWeb = { [weak self] patch in
            guard let self else { return }
            Task { @MainActor in
                await self.pushSettingsPatchToWeb(patch)
            }
        }
        settingsStore.onSetThemeMode = { [weak self] mode in
            guard let self else { return }
            UserDefaults.standard.set(mode.rawValue, forKey: "miniGemTheme")
            self.applyThemeMode(mode, pushToWeb: true)
        }

        makeMenu()
        hotKeys = HotKeys(bindings: shortcutStore.globalBindings()) { [weak self] id in
            Task { @MainActor in
                switch id {
                case 1:
                    self?.toggleQuickOverlay()
                case 2:
                    self?.screenshotToOverlay()
                case 3:
                    self?.screenshotActiveAppToOverlay()
                default:
                    break
                }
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

        showMainWindow()
        web.load(URLRequest(url: home))

        // Pre-warm the overlay's backing Gemini session shortly after launch so the quick overlay is instant
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
            self?.overlay.warmUp()
        }

        if let conflicts = hotKeys?.conflicts, !conflicts.isEmpty {
            let labels = ShortcutAction.allCases.compactMap { conflicts[$0] }
            alert("Global shortcut unavailable: \(labels.joined(separator: ", ")). You can change shortcuts in Settings → Shortcuts (⌘,) or free them in System Settings → Keyboard → Keyboard Shortcuts.")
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
        } else if settingsController.isVisible && NSApp.keyWindow != window && !overlay.isKeyWindow {
            settingsController.close()
        } else if overlay.isVisible && !window.isKeyWindow {
            overlay.hide()
        } else {
            window.close()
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

    private func pushSettingsPatchToWeb(_ patch: [String: Any]) async {
        _ = try? await web.callAsyncJavaScript(
            "return await globalThis.miniGem('update-settings', value)",
            arguments: ["value": patch],
            in: nil,
            contentWorld: world
        )
        if patch["model"] != nil || patch["thinking"] != nil
            || patch["overlayCustomDefaults"] != nil || patch["overlayModel"] != nil || patch["overlayThinking"] != nil {
            overlay.engine.applyModelDefaults()
        }
    }

    @objc private func toggleTheme() {
        let nextMode: AppThemeMode = isDarkMode ? .light : .dark
        UserDefaults.standard.set(nextMode.rawValue, forKey: "miniGemTheme")
        applyThemeMode(nextMode, pushToWeb: true)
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
        button.autoresizingMask = [.maxXMargin, .minYMargin]
        themeButton = button

        if let zoom = window.standardWindowButton(.zoomButton), let titlebar = zoom.superview {
            let x = zoom.frame.maxX + 12
            let y = zoom.frame.midY - 11
            button.frame = NSRect(x: x, y: y, width: 26, height: 22)
            titlebar.addSubview(button)
        } else {
            button.frame = NSRect(x: 78, y: backdrop.bounds.height - 30, width: 26, height: 22)
            backdrop.addSubview(button)
        }
        updateThemeButtonIcon()
    }

    private func updateThemeButtonIcon() {
        let symbolName = isDarkMode ? "sun.max" : "moon"
        let config = NSImage.SymbolConfiguration(pointSize: 12.5, weight: .medium)
        themeButton?.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Toggle Dark/Light Mode")?
            .withSymbolConfiguration(config)
        themeButton?.contentTintColor = isDarkMode ? NSColor.white.withAlphaComponent(0.75) : NSColor.black.withAlphaComponent(0.70)
        let themeShortcut = shortcutStore.combo(for: .toggleTheme)?.displayString
        let suffix = themeShortcut.map { " (\($0))" } ?? ""
        themeButton?.toolTip = (isDarkMode ? "Switch to Light Mode" : "Switch to Dark Mode") + suffix
    }

    private static func systemIsDark() -> Bool {
        UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark"
    }

    private func applyThemeMode(_ mode: AppThemeMode, pushToWeb: Bool) {
        themeMode = mode
        let resolvedDark: Bool
        let appearance: NSAppearance?
        switch mode {
        case .system:
            resolvedDark = Self.systemIsDark()
            appearance = nil
        case .light:
            resolvedDark = false
            appearance = NSAppearance(named: .aqua)
        case .dark:
            resolvedDark = true
            appearance = NSAppearance(named: .darkAqua)
        }
        isDarkMode = resolvedDark
        NSApp.appearance = appearance
        window.appearance = appearance
        backdrop.updateAppearance(isDark: resolvedDark)
        overlay.applyAppearance(isDark: resolvedDark)
        settingsController.applyAppearance(mode: mode)
        aboutController.applyAppearance(mode: mode)
        settingsStore.syncThemeMode(mode)
        updateThemeButtonIcon()
        if pushToWeb {
            Task {
                _ = try? await web.callAsyncJavaScript(
                    "return await globalThis.miniGem('set-theme', value)",
                    arguments: ["value": resolvedDark ? "dark" : "light"],
                    in: nil,
                    contentWorld: world
                )
            }
        }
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

    @objc private func screenshotActiveAppToOverlay() {
        screenshotTask?.cancel()
        screenshotTask = Task { [weak self] in
            guard let self else { return }
            do {
                guard CGPreflightScreenCaptureAccess() else {
                    self.showCapturePermission()
                    return
                }

                // Determine the active application before modifying overlay visibility/focus
                let frontApp = NSWorkspace.shared.frontmostApplication
                let targetApp: NSRunningApplication?
                if frontApp == NSRunningApplication.current {
                    if self.overlay.isVisible && !self.window.isKeyWindow,
                       let prev = self.overlay.previousApplication,
                       !prev.isTerminated {
                        targetApp = prev
                    } else {
                        targetApp = NSRunningApplication.current
                    }
                } else {
                    targetApp = frontApp
                }

                guard let app = targetApp else {
                    throw UserError("No active application found to capture.")
                }

                let appName = app.localizedName ?? "App"
                let windowID: CGWindowID
                if app == NSRunningApplication.current && self.window.isVisible && self.window.windowNumber > 0 {
                    windowID = CGWindowID(self.window.windowNumber)
                } else if let found = findActiveWindow(
                    for: app.processIdentifier,
                    excluding: self.overlay.internalWindowNumbers
                ) {
                    windowID = found
                } else {
                    throw UserError("No open window found for \(appName).")
                }

                let data = try await captureWindow(windowID: windowID)
                try Task.checkCancellation()

                let safeBase = appName
                    .replacingOccurrences(of: "/", with: "-")
                    .replacingOccurrences(of: ":", with: "-")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let filename = safeBase.isEmpty ? "Screenshot.png" : "\(safeBase).png"
                let image = ComposerImage.screenshot(data, name: filename)

                if self.overlay.isVisible && self.overlay.isKeyWindow && self.overlay.hasActiveDraftOrThread {
                    self.overlay.attachImage(image)
                } else {
                    self.overlay.showNewChatWithScreenshot(image)
                }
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
        macOS requires Screen Recording access to capture screenshots into the quick assistant overlay.

        Turn on miniGem under Screen & System Audio Recording. If it’s missing, click + and select miniGem.app. Reopen miniGem if prompted, then press ⇧⌘2 or ⇧⌘3 again.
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
        if overlay.isKeyWindow || (overlay.isVisible && !window.isKeyWindow) {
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

    // MARK: - WKScriptMessageHandler (Main Window Glass Sidebar, Drag & Image Proxy)

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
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
           let urlString = dict["url"] as? String,
           let url = URL(string: urlString) {
            Task { [weak self] in
                await self?.fetchAndResolveImage(id: id, url: url)
            }
            return
        }
        guard message.name == "miniGemLayout", let _ = message.body as? [String: Any] else { return }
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
        if host == home.host {
            Task {
                _ = try? await web.callAsyncJavaScript(
                    "return await globalThis.miniGem('set-theme', value)",
                    arguments: ["value": isDarkMode ? "dark" : "light"],
                    in: nil,
                    contentWorld: world
                )
            }
        }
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

    private func isAllowedImageHost(_ host: String) -> Bool {
        let h = host.lowercased()
        return h == "googleusercontent.com"
            || h.hasSuffix(".googleusercontent.com")
            || h == "google.com"
            || h.hasSuffix(".google.com")
            || h.hasSuffix(".gstatic.com")
    }

    private func fetchAndResolveImage(id: String, url: URL) async {
        guard url.scheme?.lowercased() == "https", let host = url.host, isAllowedImageHost(host) else { return }
        let cookies = await web.configuration.websiteDataStore.httpCookieStore.allCookies()
        let ua = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.4 Safari/605.1.15"
        let delegate = GoogleImageRedirectDelegate(cookies: cookies, userAgent: ua)
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = true
        config.httpCookieAcceptPolicy = .always
        let session = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }

        var request = URLRequest(url: url)
        let matching = GoogleImageRedirectDelegate.matchingCookies(for: url, from: cookies)
        for (k, v) in HTTPCookie.requestHeaderFields(with: matching) {
            request.setValue(v, forHTTPHeaderField: k)
        }
        request.setValue(ua, forHTTPHeaderField: "User-Agent")
        request.setValue("https://gemini.google.com/", forHTTPHeaderField: "Referer")
        request.setValue("image/avif,image/webp,image/png,image/jpeg,image/gif,image/*,*/*;q=0.8", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode), !data.isEmpty else {
                return
            }
            let mime = Self.detectImageMimeType(data: data, headerMime: http.mimeType)
            guard let mime else { return }
            _ = try? await web.callAsyncJavaScript(
                "globalThis.miniGemResolveImage?.(id, mime, base64)",
                arguments: ["id": id, "mime": mime, "base64": data.base64EncodedString()],
                in: nil,
                contentWorld: world
            )
        } catch {
            // Silently ignore failed image proxy retries
        }
    }

    private static func detectImageMimeType(data: Data, headerMime: String?) -> String? {
        if let header = headerMime?.lowercased(), header.hasPrefix("image/") {
            return header
        }
        let bytes = [UInt8](data.prefix(12))
        if bytes.count >= 4, bytes[0] == 0x89, bytes[1] == 0x50, bytes[2] == 0x4E, bytes[3] == 0x47 { return "image/png" }
        if bytes.count >= 3, bytes[0] == 0xFF, bytes[1] == 0xD8, bytes[2] == 0xFF { return "image/jpeg" }
        if bytes.count >= 4, bytes[0] == 0x47, bytes[1] == 0x49, bytes[2] == 0x46, bytes[3] == 0x38 { return "image/gif" }
        if bytes.count >= 12, bytes[0] == 0x52, bytes[1] == 0x49, bytes[2] == 0x46, bytes[3] == 0x46,
           bytes[8] == 0x57, bytes[9] == 0x45, bytes[10] == 0x42, bytes[11] == 0x50 { return "image/webp" }
        return nil
    }

    private func alert(_ message: String) {
        showMainWindow()
        let alert = NSAlert()
        alert.messageText = "miniGem"
        alert.informativeText = message
        alert.beginSheetModal(for: window)
    }
}

private final class GoogleImageRedirectDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    private let cookies: [HTTPCookie]
    private let userAgent: String

    init(cookies: [HTTPCookie], userAgent: String) {
        self.cookies = cookies
        self.userAgent = userAgent
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        var next = request
        if let url = next.url {
            let matching = Self.matchingCookies(for: url, from: cookies)
            for (k, v) in HTTPCookie.requestHeaderFields(with: matching) {
                next.setValue(v, forHTTPHeaderField: k)
            }
        }
        next.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        completionHandler(next)
    }

    static func matchingCookies(for url: URL, from all: [HTTPCookie]) -> [HTTPCookie] {
        guard let host = url.host?.lowercased() else { return [] }
        let path = url.path.isEmpty ? "/" : url.path
        let isHTTPS = url.scheme?.lowercased() == "https"
        let now = Date()
        return all.filter { cookie in
            if let exp = cookie.expiresDate, exp < now { return false }
            if cookie.isSecure && !isHTTPS { return false }
            let domain = cookie.domain.lowercased()
            let domainMatch: Bool
            if domain.hasPrefix(".") {
                let bare = String(domain.dropFirst())
                domainMatch = host == bare || host.hasSuffix(domain)
            } else {
                domainMatch = host == domain
            }
            guard domainMatch else { return false }
            return path.hasPrefix(cookie.path)
        }
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = App()
    app.delegate = delegate
    app.setActivationPolicy(.regular)
    withExtendedLifetime(delegate) { app.run() }
}
