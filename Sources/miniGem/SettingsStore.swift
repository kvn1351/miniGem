import Foundation

enum AppThemeMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }
}

enum SettingsTab: String, CaseIterable, Identifiable {
    case general
    case appearance
    case shortcuts

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "General"
        case .appearance: return "Appearance"
        case .shortcuts: return "Shortcuts"
        }
    }

    var systemImage: String {
        switch self {
        case .general: return "gearshape"
        case .appearance: return "paintbrush"
        case .shortcuts: return "command"
        }
    }
}

struct SettingsOption: Identifiable, Hashable {
    let id: String
    let label: String
    let disabled: Bool

    init(id: String, label: String, disabled: Bool = false) {
        self.id = id
        self.label = label
        self.disabled = disabled
    }
}

@MainActor
final class SettingsStore: ObservableObject {
    @Published var selectedTab: SettingsTab = .general

    // App appearance (synced with main window + overlay)
    @Published var themeMode: AppThemeMode = .system {
        didSet {
            guard !isHydrating, oldValue != themeMode else { return }
            onSetThemeMode?(themeMode)
        }
    }

    // Chat defaults (from Gemini picker)
    @Published var availableModels: [SettingsOption] = []
    @Published var availableThinkingLevels: [SettingsOption] = []
    @Published var isLoadingModelOptions: Bool = false
    @Published var modelPickerError: String? = nil

    @Published var defaultModel: String = "" {
        didSet { pushIfChanged("model", old: oldValue, new: defaultModel) }
    }
    @Published var defaultThinking: String = "" {
        didSet { pushIfChanged("thinking", old: oldValue, new: defaultThinking) }
    }
    @Published var overlayCustomDefaults: Bool = false {
        didSet { pushIfChanged("overlayCustomDefaults", old: oldValue, new: overlayCustomDefaults) }
    }
    @Published var overlayModel: String = "" {
        didSet { pushIfChanged("overlayModel", old: oldValue, new: overlayModel) }
    }
    @Published var overlayThinking: String = "" {
        didSet { pushIfChanged("overlayThinking", old: oldValue, new: overlayThinking) }
    }
    @Published var showHigherLimits: Bool = true {
        didSet { pushIfChanged("showHigherLimits", old: oldValue, new: showHigherLimits) }
    }

    // Appearance & Layout
    @Published var codeTheme: String = "auto" {
        didSet { pushIfChanged("codeTheme", old: oldValue, new: codeTheme) }
    }
    @Published var tableStyle: String = "beaver" {
        didSet { pushIfChanged("tableStyle", old: oldValue, new: tableStyle) }
    }
    @Published var chatFont: String = "" {
        didSet { pushIfChanged("chatFont", old: oldValue, new: chatFont) }
    }
    @Published var chatFontSize: Int = 16 {
        didSet { pushIfChanged("chatFontSize", old: oldValue, new: chatFontSize) }
    }
    @Published var chatCustomFont: String = "" {
        didSet { pushIfChanged("chatCustomFont", old: oldValue, new: chatCustomFont.trimmingCharacters(in: .whitespacesAndNewlines)) }
    }
    @Published var codeFont: String = "default" {
        didSet { pushIfChanged("codeFont", old: oldValue, new: codeFont) }
    }
    @Published var codeFontSize: Int = 12 {
        didSet { pushIfChanged("codeFontSize", old: oldValue, new: codeFontSize) }
    }
    @Published var codeCustomFont: String = "" {
        didSet { pushIfChanged("codeCustomFont", old: oldValue, new: codeCustomFont.trimmingCharacters(in: .whitespacesAndNewlines)) }
    }
    @Published var widerResponses: Bool = true {
        didSet { pushIfChanged("widerResponses", old: oldValue, new: widerResponses) }
    }
    @Published var responseWidth: Double = 80 {
        didSet {
            let rounded = Int(responseWidth.rounded())
            guard !isHydrating, Int(oldValue.rounded()) != rounded else { return }
            onApplyPatchToWeb?(["responseWidth": rounded])
        }
    }

    // Liquid Glass & Interface toggles
    @Published var glassEffects: Bool = true {
        didSet { pushIfChanged("glassEffects", old: oldValue, new: glassEffects) }
    }
    @Published var liquidGlassInput: Bool = true {
        didSet { pushIfChanged("liquidGlassInput", old: oldValue, new: liquidGlassInput) }
    }
    @Published var liquidGlassMenus: Bool = true {
        didSet { pushIfChanged("liquidGlassMenus", old: oldValue, new: liquidGlassMenus) }
    }
    @Published var hideComposerFade: Bool = false {
        didSet { pushIfChanged("hideComposerFade", old: oldValue, new: hideComposerFade) }
    }
    @Published var alwaysExpandMessages: Bool = false {
        didSet { pushIfChanged("alwaysExpandMessages", old: oldValue, new: alwaysExpandMessages) }
    }
    @Published var hideFeedback: Bool = false {
        didSet { pushIfChanged("hideFeedback", old: oldValue, new: hideFeedback) }
    }
    @Published var hideTooltips: Bool = false {
        didSet { pushIfChanged("hideTooltips", old: oldValue, new: hideTooltips) }
    }
    @Published var hideGetApp: Bool = false {
        didSet { pushIfChanged("hideGetApp", old: oldValue, new: hideGetApp) }
    }
    @Published var hideActivity: Bool = false {
        didSet { pushIfChanged("hideActivity", old: oldValue, new: hideActivity) }
    }
    @Published var hideLocation: Bool = false {
        didSet { pushIfChanged("hideLocation", old: oldValue, new: hideLocation) }
    }

    var onLoadFromWeb: ((Bool) async -> [String: Any]?)?
    var onApplyPatchToWeb: (([String: Any]) -> Void)?
    var onSetThemeMode: ((AppThemeMode) -> Void)?

    private var isHydrating = false

    static let codeThemes: [SettingsOption] = [
        SettingsOption(id: "", label: "Gemini native"),
        SettingsOption(id: "auto", label: "Auto (follow Gemini theme)"),
        SettingsOption(id: "catppuccin-mocha", label: "Catppuccin Mocha"),
        SettingsOption(id: "catppuccin-macchiato", label: "Catppuccin Macchiato"),
        SettingsOption(id: "catppuccin-frappe", label: "Catppuccin Frappé"),
        SettingsOption(id: "catppuccin-latte", label: "Catppuccin Latte"),
        SettingsOption(id: "one-dark", label: "One Dark"),
        SettingsOption(id: "one-light", label: "One Light"),
        SettingsOption(id: "github-dark", label: "GitHub Dark"),
        SettingsOption(id: "github-light", label: "GitHub Light"),
        SettingsOption(id: "dracula", label: "Dracula"),
        SettingsOption(id: "nord", label: "Nord"),
        SettingsOption(id: "tokyo-night", label: "Tokyo Night"),
        SettingsOption(id: "solarized-dark", label: "Solarized Dark"),
        SettingsOption(id: "solarized-light", label: "Solarized Light"),
        SettingsOption(id: "monokai", label: "Monokai"),
        SettingsOption(id: "material-theme-darker", label: "Material Darker"),
        SettingsOption(id: "material-theme-ocean", label: "Material Ocean"),
        SettingsOption(id: "material-theme-palenight", label: "Material Palenight"),
        SettingsOption(id: "night-owl", label: "Night Owl"),
        SettingsOption(id: "synthwave-84", label: "Synthwave '84"),
        SettingsOption(id: "gruvbox-dark", label: "Gruvbox Dark"),
        SettingsOption(id: "gruvbox-light", label: "Gruvbox Light"),
        SettingsOption(id: "shades-of-purple", label: "Shades of Purple"),
        SettingsOption(id: "laserwave", label: "LaserWave"),
        SettingsOption(id: "vitesse-dark", label: "Vitesse Dark"),
        SettingsOption(id: "vitesse-light", label: "Vitesse Light"),
        SettingsOption(id: "min-dark", label: "Min Dark"),
        SettingsOption(id: "min-light", label: "Min Light"),
    ]

    static let tableStyles: [SettingsOption] = [
        SettingsOption(id: "", label: "Google Vanilla"),
        SettingsOption(id: "beaver", label: "Improved"),
    ]

    static let chatFonts: [SettingsOption] = [
        SettingsOption(id: "", label: "Gemini native"),
        SettingsOption(id: "system", label: "System (Beaver default)"),
        SettingsOption(id: "google", label: "Google Sans"),
        SettingsOption(id: "inter", label: "Inter"),
        SettingsOption(id: "arial", label: "Arial"),
        SettingsOption(id: "helvetica", label: "Helvetica Neue"),
        SettingsOption(id: "georgia", label: "Georgia"),
        SettingsOption(id: "custom", label: "Custom font…"),
    ]

    static let codeFonts: [SettingsOption] = [
        SettingsOption(id: "", label: "Gemini native (Google Sans Code)"),
        SettingsOption(id: "default", label: "Default (SF Mono / JetBrains Mono / Menlo)"),
        SettingsOption(id: "jetbrains-mono", label: "JetBrains Mono"),
        SettingsOption(id: "sf-mono", label: "SF Mono"),
        SettingsOption(id: "fira-code", label: "Fira Code"),
        SettingsOption(id: "cascadia-code", label: "Cascadia Code"),
        SettingsOption(id: "menlo", label: "Menlo"),
        SettingsOption(id: "consolas", label: "Consolas"),
        SettingsOption(id: "source-code-pro", label: "Source Code Pro"),
        SettingsOption(id: "hack", label: "Hack"),
        SettingsOption(id: "inconsolata", label: "Inconsolata"),
        SettingsOption(id: "monaco", label: "Monaco"),
        SettingsOption(id: "courier-new", label: "Courier New"),
        SettingsOption(id: "custom", label: "Custom font…"),
    ]

    func syncThemeMode(_ mode: AppThemeMode) {
        guard themeMode != mode else { return }
        isHydrating = true
        themeMode = mode
        isHydrating = false
    }

    func refreshFromWeb(includePickerOptions: Bool) async {
        if includePickerOptions {
            isLoadingModelOptions = true
            modelPickerError = nil
        }
        defer {
            if includePickerOptions {
                isLoadingModelOptions = false
            }
        }
        guard let payload = await onLoadFromWeb?(includePickerOptions) else {
            if includePickerOptions && availableModels.isEmpty {
                modelPickerError = "Open a Gemini chat to load available models."
            }
            return
        }
        hydrate(from: payload)
    }

    private func hydrate(from payload: [String: Any]) {
        isHydrating = true
        defer { isHydrating = false }

        if let prefs = payload["prefs"] as? [String: Any] {
            if let v = prefs["model"] as? String { defaultModel = v }
            if let v = prefs["thinking"] as? String { defaultThinking = v }
            if let v = prefs["overlayCustomDefaults"] as? Bool { overlayCustomDefaults = v }
            if let v = prefs["overlayModel"] as? String { overlayModel = v }
            if let v = prefs["overlayThinking"] as? String { overlayThinking = v }
            if let v = prefs["codeTheme"] as? String { codeTheme = v }
            if let v = prefs["tableStyle"] as? String { tableStyle = v }
            if let v = prefs["chatFont"] as? String { chatFont = v }
            if let v = prefs["chatFontSize"] as? NSNumber { chatFontSize = min(max(v.intValue, 10), 30) }
            if let v = prefs["chatCustomFont"] as? String { chatCustomFont = v }
            if let v = prefs["codeFont"] as? String { codeFont = v }
            if let v = prefs["codeFontSize"] as? NSNumber { codeFontSize = min(max(v.intValue, 10), 30) }
            if let v = prefs["codeCustomFont"] as? String { codeCustomFont = v }
            if let v = prefs["widerResponses"] as? Bool { widerResponses = v }
            if let v = prefs["responseWidth"] as? NSNumber { responseWidth = Double(min(max(v.intValue, 40), 100)) }
            if let v = prefs["hideComposerFade"] as? Bool { hideComposerFade = v }
            if let v = prefs["glassEffects"] as? Bool { glassEffects = v }
            if let v = prefs["liquidGlassInput"] as? Bool { liquidGlassInput = v }
            if let v = prefs["liquidGlassMenus"] as? Bool { liquidGlassMenus = v }
            if let v = prefs["alwaysExpandMessages"] as? Bool { alwaysExpandMessages = v }
            if let v = prefs["hideFeedback"] as? Bool { hideFeedback = v }
            if let v = prefs["hideTooltips"] as? Bool { hideTooltips = v }
            if let v = prefs["hideGetApp"] as? Bool { hideGetApp = v }
            if let v = prefs["hideActivity"] as? Bool { hideActivity = v }
            if let v = prefs["hideLocation"] as? Bool { hideLocation = v }
            if let v = prefs["showHigherLimits"] as? Bool { showHigherLimits = v }
        }

        if let rawModels = payload["models"] as? [[String: Any]] {
            availableModels = rawModels.compactMap { item in
                guard let name = item["name"] as? String, !name.isEmpty else { return nil }
                let desc = (item["description"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? name
                let disabled = (item["disabled"] as? Bool) ?? false
                return SettingsOption(id: name, label: desc, disabled: disabled)
            }
            if !availableModels.isEmpty {
                modelPickerError = nil
            }
        }
        if let rawLevels = payload["thinkingLevels"] as? [[String: Any]] {
            availableThinkingLevels = rawLevels.compactMap { item in
                guard let name = item["name"] as? String, !name.isEmpty else { return nil }
                let disabled = (item["disabled"] as? Bool) ?? false
                return SettingsOption(id: name, label: name, disabled: disabled)
            }
        }
        if let err = payload["pickerError"] as? String, !err.isEmpty, availableModels.isEmpty {
            modelPickerError = err
        }
    }

    private func pushIfChanged<T: Equatable>(_ key: String, old: T, new: T) {
        guard !isHydrating, old != new else { return }
        onApplyPatchToWeb?([key: new])
    }
}
