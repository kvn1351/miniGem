import AppKit
import Carbon.HIToolbox
import SwiftUI

private final class SettingsModalWindow: NSWindow {
    var shouldDismissOnEscape: (() -> Bool)?

    override func cancelOperation(_ sender: Any?) {
        if shouldDismissOnEscape?() ?? true {
            close()
        }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.type == .keyDown {
            let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
            if flags == .command, event.charactersIgnoringModifiers?.lowercased() == "w" {
                if shouldDismissOnEscape?() ?? true {
                    close()
                    return true
                }
            }
        }
        return super.performKeyEquivalent(with: event)
    }
}

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    let store: SettingsStore
    let shortcuts: ShortcutStore

    private var window: SettingsModalWindow?
    private var keyMonitor: Any?
    private var refreshTask: Task<Void, Never>?

    init(store: SettingsStore, shortcuts: ShortcutStore) {
        self.store = store
        self.shortcuts = shortcuts
        super.init()
    }

    deinit {
        refreshTask?.cancel()
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
        }
    }

    var isVisible: Bool {
        window?.isVisible ?? false
    }

    var isKeyWindow: Bool {
        window?.isKeyWindow ?? false
    }

    func show(relativeTo parentWindow: NSWindow?, initialTab: SettingsTab? = nil) {
        if let initialTab {
            shortcuts.setRecording(nil)
            store.selectedTab = initialTab
        }
        let win = ensureWindow()
        win.appearance = NSApp.appearance

        if !win.isVisible {
            win.centerClamped(relativeTo: parentWindow)
        }

        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)

        installKeyMonitorIfNeeded()

        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            guard let self else { return }
            // Fast hydration of saved prefs first, then picker-only update so user edits aren't clobbered
            await self.store.refreshFromWeb(includePickerOptions: false, hydratePrefs: true)
            guard !Task.isCancelled else { return }
            await self.store.refreshFromWeb(includePickerOptions: true, hydratePrefs: false)
        }
    }

    func close() {
        refreshTask?.cancel()
        refreshTask = nil
        shortcuts.setRecording(nil)
        removeKeyMonitor()
        window?.close()
    }

    func applyAppearance(mode: AppThemeMode) {
        window?.appearance = mode.nsAppearance
    }

    private func ensureWindow() -> SettingsModalWindow {
        if let window { return window }

        let win = SettingsModalWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 590),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        win.title = "Settings"
        win.isReleasedWhenClosed = false
        win.delegate = self
        win.collectionBehavior = [.moveToActiveSpace]
        win.shouldDismissOnEscape = { [weak self, weak win] in
            guard let self else { return true }
            if self.shortcuts.recordingAction != nil {
                self.shortcuts.setRecording(nil)
                return false
            }
            // Don't dismiss the Settings window when Escape is pressed inside a text field
            if win?.firstResponder is NSText {
                win?.makeFirstResponder(nil)
                return false
            }
            return true
        }

        let rootView = SettingsView(
            store: store,
            shortcuts: shortcuts,
            onRefreshModels: { [weak self] in
                guard let self else { return }
                self.refreshTask?.cancel()
                self.refreshTask = Task { @MainActor [weak self] in
                    await self?.store.refreshFromWeb(includePickerOptions: true, hydratePrefs: false)
                }
            },
            onOpenKeyboardSettings: {
                if let url = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") {
                    NSWorkspace.shared.open(url)
                }
            }
        )
        let host = NSHostingView(rootView: rootView)
        win.contentView = host
        self.window = win
        return win
    }

    private func installKeyMonitorIfNeeded() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            guard let win = self.window, win.isKeyWindow else { return event }
            guard let recording = self.shortcuts.recordingAction else {
                // Close Settings cleanly on bare Escape when not editing a text field
                if event.keyCode == UInt16(kVK_Escape),
                   event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty,
                   !(win.firstResponder is NSText) {
                    win.close()
                    return nil
                }
                return event
            }

            let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
            let code = Int(event.keyCode)

            // Esc cancels recording
            if code == kVK_Escape && flags.isEmpty {
                self.shortcuts.setRecording(nil)
                return nil
            }
            // Delete / Forward Delete clears the shortcut
            if (code == kVK_Delete || code == kVK_ForwardDelete) && flags.isEmpty {
                self.shortcuts.set(nil, for: recording)
                self.shortcuts.setRecording(nil)
                return nil
            }

            if let combo = KeyCombo(event: event, requireNonShiftModifier: recording.isGlobal),
               !combo.isReservedSystemEditShortcut {
                self.shortcuts.set(combo, for: recording)
                self.shortcuts.setRecording(nil)
                return nil
            }

            // Swallow lone/invalid/reserved key presses while recording
            NSSound.beep()
            return nil
        }
    }

    private func removeKeyMonitor() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
    }

    func windowWillClose(_ notification: Notification) {
        refreshTask?.cancel()
        refreshTask = nil
        shortcuts.setRecording(nil)
        removeKeyMonitor()
    }

    func windowDidResignKey(_ notification: Notification) {
        shortcuts.setRecording(nil)
    }
}
