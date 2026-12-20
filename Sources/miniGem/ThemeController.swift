import AppKit
import Foundation

/// Single source of truth for System / Light / Dark appearance with live macOS theme tracking.
@MainActor
final class ThemeController {
    private static let defaultsKey = "miniGemTheme"

    private(set) var mode: AppThemeMode
    private(set) var isDark: Bool
    private var systemThemeObserver: NSObjectProtocol?

    var onChange: ((_ mode: AppThemeMode, _ isDark: Bool, _ pushToWeb: Bool) -> Void)?

    init() {
        let saved = UserDefaults.standard.string(forKey: Self.defaultsKey).flatMap(AppThemeMode.init(rawValue:)) ?? .system
        self.mode = saved
        self.isDark = Self.resolveDark(for: saved)

        systemThemeObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.mode == .system else { return }
                self.apply(.system, persist: false, pushToWeb: true)
            }
        }
    }

    deinit {
        if let observer = systemThemeObserver {
            DistributedNotificationCenter.default().removeObserver(observer)
        }
    }

    func setMode(_ next: AppThemeMode, pushToWeb: Bool = true) {
        apply(next, persist: true, pushToWeb: pushToWeb)
    }

    func toggleLightDark() {
        setMode(isDark ? .light : .dark, pushToWeb: true)
    }

    func applyInitial() {
        apply(mode, persist: false, pushToWeb: false)
    }

    /// Payload sent to bridge.js `set-theme`: includes whether to follow system so `localStorage` doesn't freeze stale overrides.
    var webThemePayload: [String: Any] {
        [
            "mode": isDark ? "dark" : "light",
            "followSystem": mode == .system,
        ]
    }

    private func apply(_ next: AppThemeMode, persist: Bool, pushToWeb: Bool) {
        mode = next
        if persist {
            UserDefaults.standard.set(next.rawValue, forKey: Self.defaultsKey)
        }
        let resolvedDark = Self.resolveDark(for: next)
        isDark = resolvedDark
        NSApp.appearance = next.nsAppearance
        onChange?(next, resolvedDark, pushToWeb)
    }

    private static func resolveDark(for mode: AppThemeMode) -> Bool {
        switch mode {
        case .light: return false
        case .dark: return true
        case .system:
            if UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark" {
                return true
            }
            if NSApp.appearance == nil {
                return NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            }
            return false
        }
    }
}
