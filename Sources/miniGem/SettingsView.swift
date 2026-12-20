import AppKit
import SwiftUI

struct SettingsView: View {
    @ObservedObject var store: SettingsStore
    @ObservedObject var shortcuts: ShortcutStore
    let onRefreshModels: () -> Void
    let onOpenKeyboardSettings: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            tabBar
            Divider()
            Group {
                switch store.selectedTab {
                case .general:
                    generalTab
                case .appearance:
                    appearanceTab
                case .shortcuts:
                    shortcutsTab
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 560, height: 590)
    }

    // MARK: - Native macOS Preference Tab Bar

    private var tabBar: some View {
        HStack(spacing: 6) {
            ForEach(SettingsTab.allCases) { tab in
                let isSelected = store.selectedTab == tab
                Button {
                    shortcuts.setRecording(nil)
                    store.selectedTab = tab
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.systemImage)
                            .font(.system(size: 18, weight: isSelected ? .semibold : .regular))
                            .frame(height: 22)
                        Text(tab.title)
                            .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                    }
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                    .frame(width: 82, height: 48)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(isSelected ? Color.primary.opacity(0.08) : Color.clear)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - General Tab

    private var generalTab: some View {
        Form {
            Section("Theme") {
                Picker("Appearance", selection: $store.themeMode) {
                    Text("System").tag(AppThemeMode.system)
                    Text("Light").tag(AppThemeMode.light)
                    Text("Dark").tag(AppThemeMode.dark)
                }
                .pickerStyle(.segmented)
            }

            Section {
                HStack(spacing: 8) {
                    Picker("Default model", selection: $store.defaultModel) {
                        Text("Use Gemini’s default").tag("")
                        ForEach(modelOptionsWithCurrent) { option in
                            Text(option.label)
                                .tag(option.id)
                        }
                    }
                    .disabled(modelOptionsWithCurrent.isEmpty && store.defaultModel.isEmpty)
                    if store.isLoadingModelOptions {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Button(action: onRefreshModels) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .buttonStyle(.borderless)
                        .help("Refresh available models from Gemini")
                    }
                }

                Picker("Default thinking level", selection: $store.defaultThinking) {
                    Text("Use Gemini’s default").tag("")
                    ForEach(thinkingOptionsWithCurrent) { option in
                        Text(option.label)
                            .tag(option.id)
                    }
                }
                .disabled(thinkingOptionsWithCurrent.isEmpty && store.defaultThinking.isEmpty)

                Toggle("Show higher limits indicator (🔥 12–10 pm PT)", isOn: $store.showHigherLimits)

                if let error = store.modelPickerError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Chat Defaults")
            } footer: {
                Text("Model and thinking defaults apply automatically to new chats. Changing the thinking level also updates your current chat.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                Toggle("Use custom defaults for Quick Overlay", isOn: $store.overlayCustomDefaults)

                if store.overlayCustomDefaults {
                    Picker("Overlay model", selection: $store.overlayModel) {
                        Text("Same as main window").tag("")
                        ForEach(optionsWithSaved(store.availableModels, current: store.overlayModel)) { option in
                            Text(option.label)
                                .tag(option.id)
                        }
                    }
                    .disabled(store.availableModels.isEmpty && store.overlayModel.isEmpty)

                    Picker("Overlay thinking level", selection: $store.overlayThinking) {
                        Text("Same as main window").tag("")
                        ForEach(optionsWithSaved(store.availableThinkingLevels, current: store.overlayThinking)) { option in
                            Text(option.label)
                                .tag(option.id)
                        }
                    }
                    .disabled(store.availableThinkingLevels.isEmpty && store.overlayThinking.isEmpty)
                }
            } header: {
                Text("Quick Overlay")
            } footer: {
                Text(store.overlayCustomDefaults
                    ? "Quick Overlay chats will use these overrides instead of your main window defaults."
                    : "Quick Overlay uses the same model and thinking level as the main window.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Appearance Tab

    private var appearanceTab: some View {
        Form {
            Section("Layout & Reading") {
                Toggle("Use wider responses", isOn: $store.widerResponses)

                LabeledContent("Response width") {
                    HStack(spacing: 10) {
                        Slider(value: $store.responseWidth, in: 40...100)
                            .frame(width: 170)
                        Text("\(Int(store.responseWidth.rounded()))%")
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .frame(width: 40, alignment: .trailing)
                    }
                }
                .disabled(!store.widerResponses)
                .opacity(store.widerResponses ? 1 : 0.5)

                Picker("Table style", selection: $store.tableStyle) {
                    ForEach(SettingsStore.tableStyles) { option in
                        Text(option.label).tag(option.id)
                    }
                }

                Picker("Code block theme", selection: $store.codeTheme) {
                    ForEach(SettingsStore.codeThemes) { option in
                        Text(option.label).tag(option.id)
                    }
                }
            }

            Section("Typography") {
                Picker("Chat font", selection: $store.chatFont) {
                    ForEach(SettingsStore.chatFonts) { option in
                        Text(option.label).tag(option.id)
                    }
                }

                Stepper(value: $store.chatFontSize, in: 10...30) {
                    LabeledContent("Chat size") {
                        Text("\(store.chatFontSize) px")
                            .font(.system(size: 12.5, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }

                if store.chatFont == "custom" {
                    TextField("Custom chat font family", text: $store.chatCustomFont, prompt: Text("Font name or CSS font stack"))
                }

                Picker("Code font", selection: $store.codeFont) {
                    ForEach(SettingsStore.codeFonts) { option in
                        Text(option.label).tag(option.id)
                    }
                }

                Stepper(value: $store.codeFontSize, in: 10...30) {
                    LabeledContent("Code size") {
                        Text("\(store.codeFontSize) px")
                            .font(.system(size: 12.5, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }

                if store.codeFont == "custom" {
                    TextField("Custom code font family", text: $store.codeCustomFont, prompt: Text("Font name or CSS font stack"))
                }
            }

            Section("Liquid Glass") {
                Toggle("Liquid glass effects", isOn: $store.glassEffects)
                Toggle("Liquid glass input bar and scroll button", isOn: $store.liquidGlassInput)
                    .disabled(!store.glassEffects)
                Toggle("Liquid glass menus", isOn: $store.liquidGlassMenus)
                    .disabled(!store.glassEffects)
            }

            Section("Interface") {
                Toggle("Remove bottom fade", isOn: $store.hideComposerFade)
                Toggle("Always expand user messages", isOn: $store.alwaysExpandMessages)
                Toggle("Hide good/bad response buttons", isOn: $store.hideFeedback)
                Toggle("Hide hover tooltips", isOn: $store.hideTooltips)
                Toggle("Hide “Get app” button", isOn: $store.hideGetApp)
                Toggle("Hide sidebar Activity button", isOn: $store.hideActivity)
                Toggle("Hide sidebar location info", isOn: $store.hideLocation)
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Shortcuts Tab

    private var shortcutsTab: some View {
        Form {
            Section {
                ForEach(ShortcutAction.allCases.filter { $0.isGlobal }) { action in
                    ShortcutRowView(
                        action: action,
                        shortcuts: shortcuts,
                        onOpenKeyboardSettings: onOpenKeyboardSettings
                    )
                }
            } header: {
                Text("Global Shortcuts")
            } footer: {
                Text("Global shortcuts work from any application on your Mac.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("App Shortcuts") {
                ForEach(ShortcutAction.allCases.filter { !$0.isGlobal }) { action in
                    ShortcutRowView(
                        action: action,
                        shortcuts: shortcuts,
                        onOpenKeyboardSettings: onOpenKeyboardSettings
                    )
                }
            }

            Section {
                HStack {
                    Text("Click a shortcut to record. Press Esc to cancel or Delete to clear.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Reset All Defaults") {
                        shortcuts.setRecording(nil)
                        shortcuts.resetAll()
                    }
                    .controlSize(.small)
                    .disabled(ShortcutAction.allCases.allSatisfy { shortcuts.isDefault($0) })
                }
            }
        }
        .formStyle(.grouped)
    }

    private var modelOptionsWithCurrent: [SettingsOption] {
        optionsWithSaved(store.availableModels, current: store.defaultModel)
    }

    private var thinkingOptionsWithCurrent: [SettingsOption] {
        optionsWithSaved(store.availableThinkingLevels, current: store.defaultThinking)
    }

    private func optionsWithSaved(_ base: [SettingsOption], current: String) -> [SettingsOption] {
        // Exclude unavailable/upsell models so users cannot pick a broken default
        var list = base.filter { !$0.disabled || $0.id == current }
        if !current.isEmpty && !list.contains(where: { $0.id == current }) {
            list.append(SettingsOption(id: current, label: "\(current) (saved)", disabled: false))
        }
        return list
    }
}

private struct ShortcutRowView: View {
    let action: ShortcutAction
    @ObservedObject var shortcuts: ShortcutStore
    let onOpenKeyboardSettings: () -> Void

    private var isRecording: Bool {
        shortcuts.recordingAction == action
    }

    private var combo: KeyCombo? {
        shortcuts.combo(for: action)
    }

    private var conflictLabel: String? {
        shortcuts.conflicts[action]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(action.title)
                        .font(.system(size: 13, weight: .medium))
                    Text(action.subtitle)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                HStack(spacing: 6) {
                    Button {
                        if isRecording {
                            shortcuts.setRecording(nil)
                        } else {
                            shortcuts.setRecording(action)
                        }
                    } label: {
                        HStack(spacing: 3) {
                            if isRecording {
                                Text("Press shortcut…")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(Color.accentColor)
                            } else if let combo {
                                ForEach(Array(combo.keyTokens.enumerated()), id: \.offset) { _, token in
                                    Text(token)
                                        .font(.system(size: 12, weight: .medium, design: .rounded))
                                        .foregroundStyle(.primary)
                                        .padding(.horizontal, token.count > 1 ? 5 : 4)
                                        .padding(.vertical, 2)
                                        .background(
                                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                                .fill(Color.primary.opacity(0.08))
                                        )
                                }
                            } else {
                                Text("Record Shortcut")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(minWidth: 112, minHeight: 26)
                        .padding(.horizontal, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(isRecording ? Color.accentColor.opacity(0.12) : Color(nsColor: .controlBackgroundColor))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(
                                    isRecording ? Color.accentColor : Color.primary.opacity(0.16),
                                    lineWidth: isRecording ? 1.5 : 0.8
                                )
                        )
                    }
                    .buttonStyle(.plain)

                    if !shortcuts.isDefault(action) {
                        Button {
                            shortcuts.setRecording(nil)
                            shortcuts.reset(action)
                        } label: {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)
                                .frame(width: 22, height: 22)
                        }
                        .buttonStyle(.plain)
                        .help("Reset to default (\(action.defaultCombo.displayString))")
                    }
                }
            }

            if let conflictLabel {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.orange)
                    Text("\(conflictLabel) is already used by macOS or another app.")
                        .font(.system(size: 11))
                        .foregroundStyle(.orange)
                    Spacer()
                    Button("Keyboard Settings") {
                        onOpenKeyboardSettings()
                    }
                    .buttonStyle(.link)
                    .font(.system(size: 11))
                }
            }
        }
        .padding(.vertical, 2)
    }
}
