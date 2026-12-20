import AppKit
import Carbon.HIToolbox
import Foundation

struct KeyCombo: Codable, Equatable, Hashable, Sendable {
    var keyCode: UInt32
    var carbonModifiers: UInt32

    static let toggleOverlayDefault = KeyCombo(keyCode: UInt32(kVK_Space), carbonModifiers: UInt32(optionKey))
    static let screenshotAreaDefault = KeyCombo(keyCode: UInt32(kVK_ANSI_2), carbonModifiers: UInt32(cmdKey | shiftKey))
    static let screenshotActiveAppDefault = KeyCombo(keyCode: UInt32(kVK_ANSI_3), carbonModifiers: UInt32(cmdKey | shiftKey))
    static let toggleThemeDefault = KeyCombo(keyCode: UInt32(kVK_ANSI_L), carbonModifiers: UInt32(cmdKey | shiftKey))

    init(keyCode: UInt32, carbonModifiers: UInt32) {
        self.keyCode = keyCode
        self.carbonModifiers = carbonModifiers
    }

    init?(event: NSEvent, requireNonShiftModifier: Bool = false) {
        let keyCode = UInt32(event.keyCode)
        if Self.isModifierKeyCode(keyCode) { return nil }
        let mods = Self.carbonModifiers(from: event.modifierFlags)
        let isFn = Self.isFunctionKeyCode(keyCode)
        // Require at least one modifier unless it's a function key (F1–F20)
        if mods == 0 && !isFn { return nil }
        // Global shortcuts must not be Shift-only (e.g. Shift+A) or bare Escape
        if requireNonShiftModifier && !isFn {
            let primaryMods = mods & ~UInt32(shiftKey)
            if primaryMods == 0 { return nil }
        }
        if Int(keyCode) == kVK_Escape && mods == 0 { return nil }
        self.keyCode = keyCode
        self.carbonModifiers = mods
    }

    /// Standard macOS app shortcuts that must not be overwritten by custom bindings.
    var isReservedSystemEditShortcut: Bool {
        guard carbonModifiers == UInt32(cmdKey) else { return false }
        switch Int(keyCode) {
        case kVK_ANSI_Q, kVK_ANSI_W, kVK_ANSI_H, kVK_ANSI_Comma,
             kVK_ANSI_C, kVK_ANSI_V, kVK_ANSI_X, kVK_ANSI_A, kVK_ANSI_Z:
            return true
        default:
            return false
        }
    }

    var modifierFlags: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if carbonModifiers & UInt32(controlKey) != 0 { flags.insert(.control) }
        if carbonModifiers & UInt32(optionKey) != 0 { flags.insert(.option) }
        if carbonModifiers & UInt32(shiftKey) != 0 { flags.insert(.shift) }
        if carbonModifiers & UInt32(cmdKey) != 0 { flags.insert(.command) }
        return flags
    }

    var keyTokens: [String] {
        var tokens: [String] = []
        if carbonModifiers & UInt32(controlKey) != 0 { tokens.append("⌃") }
        if carbonModifiers & UInt32(optionKey) != 0 { tokens.append("⌥") }
        if carbonModifiers & UInt32(shiftKey) != 0 { tokens.append("⇧") }
        if carbonModifiers & UInt32(cmdKey) != 0 { tokens.append("⌘") }
        tokens.append(Self.label(for: keyCode))
        return tokens
    }

    var displayString: String {
        keyTokens.joined()
    }

    var menuKeyEquivalent: String {
        Self.menuEquivalent(for: keyCode)
    }

    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        let clean = flags.intersection(.deviceIndependentFlagsMask)
        var mods: UInt32 = 0
        if clean.contains(.command) { mods |= UInt32(cmdKey) }
        if clean.contains(.option) { mods |= UInt32(optionKey) }
        if clean.contains(.control) { mods |= UInt32(controlKey) }
        if clean.contains(.shift) { mods |= UInt32(shiftKey) }
        return mods
    }

    static func isModifierKeyCode(_ keyCode: UInt32) -> Bool {
        switch Int(keyCode) {
        case kVK_Command, kVK_RightCommand,
             kVK_Shift, kVK_RightShift,
             kVK_Option, kVK_RightOption,
             kVK_Control, kVK_RightControl,
             kVK_CapsLock, kVK_Function:
            return true
        default:
            return false
        }
    }

    static func isFunctionKeyCode(_ keyCode: UInt32) -> Bool {
        switch Int(keyCode) {
        case kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6,
             kVK_F7, kVK_F8, kVK_F9, kVK_F10, kVK_F11, kVK_F12,
             kVK_F13, kVK_F14, kVK_F15, kVK_F16, kVK_F17, kVK_F18,
             kVK_F19, kVK_F20:
            return true
        default:
            return false
        }
    }

    static func label(for keyCode: UInt32) -> String {
        switch Int(keyCode) {
        case kVK_ANSI_A: return "A"
        case kVK_ANSI_B: return "B"
        case kVK_ANSI_C: return "C"
        case kVK_ANSI_D: return "D"
        case kVK_ANSI_E: return "E"
        case kVK_ANSI_F: return "F"
        case kVK_ANSI_G: return "G"
        case kVK_ANSI_H: return "H"
        case kVK_ANSI_I: return "I"
        case kVK_ANSI_J: return "J"
        case kVK_ANSI_K: return "K"
        case kVK_ANSI_L: return "L"
        case kVK_ANSI_M: return "M"
        case kVK_ANSI_N: return "N"
        case kVK_ANSI_O: return "O"
        case kVK_ANSI_P: return "P"
        case kVK_ANSI_Q: return "Q"
        case kVK_ANSI_R: return "R"
        case kVK_ANSI_S: return "S"
        case kVK_ANSI_T: return "T"
        case kVK_ANSI_U: return "U"
        case kVK_ANSI_V: return "V"
        case kVK_ANSI_W: return "W"
        case kVK_ANSI_X: return "X"
        case kVK_ANSI_Y: return "Y"
        case kVK_ANSI_Z: return "Z"
        case kVK_ANSI_0: return "0"
        case kVK_ANSI_1: return "1"
        case kVK_ANSI_2: return "2"
        case kVK_ANSI_3: return "3"
        case kVK_ANSI_4: return "4"
        case kVK_ANSI_5: return "5"
        case kVK_ANSI_6: return "6"
        case kVK_ANSI_7: return "7"
        case kVK_ANSI_8: return "8"
        case kVK_ANSI_9: return "9"
        case kVK_ANSI_Minus: return "-"
        case kVK_ANSI_Equal: return "="
        case kVK_ANSI_LeftBracket: return "["
        case kVK_ANSI_RightBracket: return "]"
        case kVK_ANSI_Backslash: return "\\"
        case kVK_ANSI_Semicolon: return ";"
        case kVK_ANSI_Quote: return "'"
        case kVK_ANSI_Comma: return ","
        case kVK_ANSI_Period: return "."
        case kVK_ANSI_Slash: return "/"
        case kVK_ANSI_Grave: return "`"
        case kVK_Space: return "Space"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Delete: return "⌫"
        case kVK_ForwardDelete: return "⌦"
        case kVK_Escape: return "⎋"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_Home: return "↖"
        case kVK_End: return "↘"
        case kVK_PageUp: return "⇞"
        case kVK_PageDown: return "⇟"
        case kVK_F1: return "F1"
        case kVK_F2: return "F2"
        case kVK_F3: return "F3"
        case kVK_F4: return "F4"
        case kVK_F5: return "F5"
        case kVK_F6: return "F6"
        case kVK_F7: return "F7"
        case kVK_F8: return "F8"
        case kVK_F9: return "F9"
        case kVK_F10: return "F10"
        case kVK_F11: return "F11"
        case kVK_F12: return "F12"
        case kVK_F13: return "F13"
        case kVK_F14: return "F14"
        case kVK_F15: return "F15"
        case kVK_F16: return "F16"
        case kVK_F17: return "F17"
        case kVK_F18: return "F18"
        case kVK_F19: return "F19"
        case kVK_F20: return "F20"
        default: return "Key \(keyCode)"
        }
    }

    static func menuEquivalent(for keyCode: UInt32) -> String {
        func fn(_ scalar: Int) -> String { String(UnicodeScalar(scalar)!) }
        switch Int(keyCode) {
        case kVK_Space: return " "
        case kVK_Return: return "\r"
        case kVK_Tab: return "\t"
        case kVK_Delete: return "\u{08}"
        case kVK_ForwardDelete: return fn(NSDeleteFunctionKey)
        case kVK_Escape: return "\u{1B}"
        case kVK_UpArrow: return fn(NSUpArrowFunctionKey)
        case kVK_DownArrow: return fn(NSDownArrowFunctionKey)
        case kVK_LeftArrow: return fn(NSLeftArrowFunctionKey)
        case kVK_RightArrow: return fn(NSRightArrowFunctionKey)
        case kVK_Home: return fn(NSHomeFunctionKey)
        case kVK_End: return fn(NSEndFunctionKey)
        case kVK_PageUp: return fn(NSPageUpFunctionKey)
        case kVK_PageDown: return fn(NSPageDownFunctionKey)
        case kVK_F1: return fn(NSF1FunctionKey)
        case kVK_F2: return fn(NSF2FunctionKey)
        case kVK_F3: return fn(NSF3FunctionKey)
        case kVK_F4: return fn(NSF4FunctionKey)
        case kVK_F5: return fn(NSF5FunctionKey)
        case kVK_F6: return fn(NSF6FunctionKey)
        case kVK_F7: return fn(NSF7FunctionKey)
        case kVK_F8: return fn(NSF8FunctionKey)
        case kVK_F9: return fn(NSF9FunctionKey)
        case kVK_F10: return fn(NSF10FunctionKey)
        case kVK_F11: return fn(NSF11FunctionKey)
        case kVK_F12: return fn(NSF12FunctionKey)
        case kVK_F13: return fn(NSF13FunctionKey)
        case kVK_F14: return fn(NSF14FunctionKey)
        case kVK_F15: return fn(NSF15FunctionKey)
        case kVK_F16: return fn(NSF16FunctionKey)
        case kVK_F17: return fn(NSF17FunctionKey)
        case kVK_F18: return fn(NSF18FunctionKey)
        case kVK_F19: return fn(NSF19FunctionKey)
        case kVK_F20: return fn(NSF20FunctionKey)
        default:
            let lbl = label(for: keyCode)
            return lbl.count == 1 ? lbl.lowercased() : ""
        }
    }
}

enum ShortcutAction: String, CaseIterable, Identifiable, Codable, Sendable {
    case toggleOverlay
    case screenshotArea
    case screenshotActiveApp
    case toggleTheme

    var id: String { rawValue }

    var title: String {
        switch self {
        case .toggleOverlay: return "Quick Assistant Overlay"
        case .screenshotArea: return "Screenshot Area to Overlay"
        case .screenshotActiveApp: return "Screenshot Active App to Overlay"
        case .toggleTheme: return "Toggle Dark / Light Mode"
        }
    }

    var subtitle: String {
        switch self {
        case .toggleOverlay: return "Global shortcut to summon or dismiss the floating assistant"
        case .screenshotArea: return "Global shortcut to select a region into a new overlay chat"
        case .screenshotActiveApp: return "Global shortcut to capture the active window into the overlay"
        case .toggleTheme: return "Switch between Dark and Light mode inside miniGem"
        }
    }

    var isGlobal: Bool {
        switch self {
        case .toggleOverlay, .screenshotArea, .screenshotActiveApp:
            return true
        case .toggleTheme:
            return false
        }
    }

    var hotKeyID: UInt32? {
        switch self {
        case .toggleOverlay: return 1
        case .screenshotArea: return 2
        case .screenshotActiveApp: return 3
        case .toggleTheme: return nil
        }
    }

    var defaultCombo: KeyCombo {
        switch self {
        case .toggleOverlay: return .toggleOverlayDefault
        case .screenshotArea: return .screenshotAreaDefault
        case .screenshotActiveApp: return .screenshotActiveAppDefault
        case .toggleTheme: return .toggleThemeDefault
        }
    }
}

@MainActor
final class ShortcutStore: ObservableObject {
    private static let storageKey = "miniGem.shortcuts.v1"

    private struct StoredEntry: Codable, Equatable {
        var combo: KeyCombo?
    }

    private let defaults: UserDefaults
    @Published private var entries: [ShortcutAction: StoredEntry] = [:]
    @Published var conflicts: [ShortcutAction: String] = [:]
    @Published var recordingAction: ShortcutAction? = nil

    var onBindingsChanged: (() -> Void)?
    var onRecordingStateChanged: ((Bool) -> Void)?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        load()
    }

    func combo(for action: ShortcutAction) -> KeyCombo? {
        if let stored = entries[action] {
            return stored.combo
        }
        return action.defaultCombo
    }

    func isDefault(_ action: ShortcutAction) -> Bool {
        combo(for: action) == action.defaultCombo
    }

    func set(_ combo: KeyCombo?, for action: ShortcutAction) {
        // If another action already uses the exact same combo, clear the duplicate cleanly
        if let combo {
            for other in ShortcutAction.allCases where other != action {
                if self.combo(for: other) == combo {
                    entries[other] = StoredEntry(combo: nil)
                }
            }
        }
        entries[action] = StoredEntry(combo: combo)
        save()
        onBindingsChanged?()
    }

    func reset(_ action: ShortcutAction) {
        set(action.defaultCombo, for: action)
    }

    func resetAll() {
        for action in ShortcutAction.allCases {
            entries[action] = StoredEntry(combo: action.defaultCombo)
        }
        save()
        onBindingsChanged?()
    }

    func setRecording(_ action: ShortcutAction?) {
        let wasRecording = recordingAction != nil
        recordingAction = action
        let isRecording = recordingAction != nil
        if wasRecording != isRecording {
            onRecordingStateChanged?(isRecording)
        }
    }

    func globalBindings() -> [(id: UInt32, action: ShortcutAction, combo: KeyCombo)] {
        ShortcutAction.allCases.compactMap { action in
            guard action.isGlobal, let id = action.hotKeyID, let combo = self.combo(for: action) else {
                return nil
            }
            return (id, action, combo)
        }
    }

    private func load() {
        for action in ShortcutAction.allCases {
            entries[action] = StoredEntry(combo: action.defaultCombo)
        }
        guard let data = defaults.data(forKey: Self.storageKey),
              let decoded = try? JSONDecoder().decode([String: StoredEntry].self, from: data) else {
            return
        }
        for (raw, entry) in decoded {
            if let action = ShortcutAction(rawValue: raw) {
                entries[action] = entry
            }
        }
    }

    private func save() {
        var payload: [String: StoredEntry] = [:]
        for action in ShortcutAction.allCases {
            payload[action.rawValue] = StoredEntry(combo: combo(for: action))
        }
        if let data = try? JSONEncoder().encode(payload) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}
