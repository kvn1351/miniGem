import AppKit
import SwiftUI

@MainActor
private final class MessageCopyStore: ObservableObject {
    @Published var copiedID: String?
    private var token = UUID()

    func copy(_ text: String, id: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        let current = UUID()
        token = current
        copiedID = id
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in
            if self?.token == current, self?.copiedID == id {
                self?.copiedID = nil
            }
        }
    }
}

struct QuickOverlayView: View {
    @ObservedObject var engine: GeminiOverlayEngine
    @ObservedObject var speech: SpeechInputController
    @Binding var draftText: String

    let focusTrigger: Int
    let composerID: UUID
    let isDarkMode: Bool
    let isPanelVisible: Bool
    let isDraggingImage: Bool
    let themeShortcutHint: String?
    let onSubmit: () -> Void
    let onToggleVoice: () -> Void
    let onToggleListen: (OverlayMessage) -> Void
    let onNewChat: () -> Void
    let onOpenInMain: () -> Void
    let onToggleTheme: () -> Void
    let onPickImage: () -> Void
    let onOpenLink: (URL) -> Void
    let onSignIn: () -> Void
    let onClose: () -> Void
    let onHeightChange: (CGFloat) -> Void

    @FocusState private var isInputFocused: Bool
    @StateObject private var copyStore = MessageCopyStore()
    @Environment(\.colorScheme) private var colorScheme

    private var hasThread: Bool { !engine.messages.isEmpty }
    private var hasAttachment: Bool { engine.pendingImage != nil }

    private var glowMode: SiriGlowOverlay.Mode {
        if speech.isListening { return .listening }
        if engine.isGenerating { return .thinking }
        return .idle
    }

    private var canSend: Bool {
        !engine.isGenerating && (!draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || engine.pendingImage != nil)
    }

    private var estimatedComposerLines: Int {
        guard !draftText.isEmpty else { return 1 }
        let explicitLines = draftText.components(separatedBy: "\n")
        var total = 0
        for line in explicitLines {
            total += max(1, Int(ceil(Double(max(1, line.count)) / 38.0)))
        }
        return min(max(total, 1), 4)
    }

    private var targetHeight: CGFloat {
        if hasThread {
            return 520
        }
        let extraComposerHeight = CGFloat(estimatedComposerLines - 1) * 25
        var height: CGFloat = 66 + extraComposerHeight
        if hasAttachment { height += 68 }
        if engine.signedOut { height += 54 }
        if engine.errorBanner != nil || speech.errorMessage != nil { height += 44 }
        return height
    }

    private static let geminiAccent = Color(red: 0.34, green: 0.56, blue: 1.0)

    private var spotlightTint: Color {
        colorScheme == .dark
            ? Color(red: 0.08, green: 0.08, blue: 0.09).opacity(0.56)
            : Color.white.opacity(0.34)
    }

    private var spotlightDivider: some View {
        Rectangle()
            .fill(colorScheme == .dark ? Color.white.opacity(0.11) : Color.black.opacity(0.08))
            .frame(height: 0.75)
            .padding(.horizontal, 16)
    }

    var body: some View {
        ZStack {
            // Subtle Spotlight surface diffusion tint layered over the native .hudWindow Gaussian blur
            spotlightTint
                .allowsHitTesting(false)

            VStack(spacing: 0) {
                if hasThread {
                    headerBar
                    spotlightDivider
                    threadScrollView
                    spotlightDivider
                }

                if engine.signedOut {
                    signInBanner
                }

                if let error = speech.errorMessage ?? engine.errorBanner {
                    errorPill(error)
                }

                if let image = engine.pendingImage {
                    attachmentStrip(image)
                }

                composerBar
            }

            // Crisp Spotlight 1px perimeter specular rim (hidden while Siri glow takes over the rim)
            if glowMode == .idle {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(
                        colorScheme == .dark ? Color.white.opacity(0.18) : Color.black.opacity(0.10),
                        lineWidth: colorScheme == .dark ? 0.9 : 0.75
                    )
                    .allowsHitTesting(false)
            }

            // Siri / Apple Intelligence animated inward border glow (observes levelMeter directly; paused when hidden/idle)
            SiriGlowOverlay(
                mode: glowMode,
                levelMeter: speech.levelMeter,
                isVisible: isPanelVisible,
                cornerRadius: 26
            )

            // Drag-and-drop image target overlay
            if isDraggingImage {
                ZStack {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(Self.geminiAccent.opacity(colorScheme == .dark ? 0.18 : 0.12))
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(
                            Self.geminiAccent.opacity(0.85),
                            style: StrokeStyle(lineWidth: 2, dash: [7, 5])
                        )
                        .padding(4)
                    HStack(spacing: 8) {
                        Image(systemName: "photo.badge.plus")
                            .font(.system(size: 16, weight: .semibold))
                        Text("Drop image to attach")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.25), lineWidth: 0.8))
                }
                .allowsHitTesting(false)
                .transition(.opacity)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .tint(Self.geminiAccent)
        .animation(.easeOut(duration: 0.15), value: isDraggingImage)
        .onAppear {
            onHeightChange(targetHeight)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                if isPanelVisible { isInputFocused = true }
            }
        }
        .onChange(of: targetHeight) { _, newValue in
            onHeightChange(newValue)
        }
        .onChange(of: focusTrigger) { _, _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
                if isPanelVisible { isInputFocused = true }
            }
        }
    }

    // MARK: - Header Bar

    private var headerBar: some View {
        let themeTipSuffix = themeShortcutHint.map { " (\($0))" } ?? ""
        return HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color(red: 0.30, green: 0.64, blue: 1.0), Color(red: 0.78, green: 0.42, blue: 0.98)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Text("Gemini")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary.opacity(0.92))
                if !engine.modelName.isEmpty {
                    Text(engine.modelName)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(.primary.opacity(0.06), in: Capsule())
                }
            }

            Spacer()

            HeaderPillButton(
                title: "New",
                systemImage: "plus",
                helpText: "New Chat (⌘N)",
                action: onNewChat
            )

            HeaderPillButton(
                title: "Open in Gemini",
                systemImage: "arrow.up.right.square",
                helpText: "Continue this thread in full Gemini (⌘O)",
                action: onOpenInMain
            )

            Button(action: onToggleTheme) {
                Image(systemName: isDarkMode ? "sun.max" : "moon")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
                    .background(.primary.opacity(0.07), in: Circle())
            }
            .buttonStyle(.plain)
            .help((isDarkMode ? "Switch to Light Mode" : "Switch to Dark Mode") + themeTipSuffix)

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
                    .background(.primary.opacity(0.07), in: Circle())
            }
            .buttonStyle(.plain)
            .help("Dismiss (Esc)")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    // MARK: - Full Conversation Thread

    private var threadScrollView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    ForEach(engine.messages) { msg in
                        messageRow(msg)
                            .id(msg.id)
                    }
                    Color.clear
                        .frame(height: 2)
                        .id("bottom-anchor")
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
            .onChange(of: engine.messages.count) { _, _ in
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo("bottom-anchor", anchor: .bottom)
                }
            }
            .onChange(of: engine.messages.last?.isThinking) { _, isThinking in
                if isThinking == false {
                    proxy.scrollTo("bottom-anchor", anchor: .bottom)
                }
            }
        }
    }

    @ViewBuilder
    private func messageRow(_ msg: OverlayMessage) -> some View {
        if msg.role == .user {
            HStack {
                Spacer(minLength: 48)
                VStack(alignment: .trailing, spacing: 8) {
                    if let nsImage = msg.thumbnail {
                        Image(nsImage: nsImage)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(maxWidth: 220, maxHeight: 140)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(.white.opacity(0.22), lineWidth: 0.8)
                            )
                    } else if msg.hasAttachment {
                        Label("Attached image", systemImage: "photo")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                    }

                    if !msg.text.isEmpty {
                        Text(msg.text)
                            .font(.system(size: 13.5))
                            .foregroundStyle(.primary)
                            .textSelection(.enabled)
                    }
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(
                            colorScheme == .dark
                                ? Color.black.opacity(0.28)
                                : Color.black.opacity(0.085)
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(
                            colorScheme == .dark
                                ? Color.white.opacity(0.11)
                                : Color.black.opacity(0.09),
                            lineWidth: 0.75
                        )
                )
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                if msg.isThinking && msg.text.isEmpty {
                    ThinkingShimmerRow(isVisible: isPanelVisible)
                } else {
                    MarkdownThreadView(markdown: msg.text, onOpenLink: onOpenLink)

                    if !msg.isStreaming && !msg.text.isEmpty {
                        let isSpeakingThis = engine.speakingMessageID == msg.id
                        let isLoadingThis = isSpeakingThis && engine.isLoadingSpeech
                        HStack(spacing: 12) {
                            Button {
                                onToggleListen(msg)
                            } label: {
                                HStack(spacing: 4) {
                                    if isLoadingThis {
                                        ProgressView()
                                            .controlSize(.mini)
                                            .scaleEffect(0.75)
                                    } else {
                                        Image(systemName: isSpeakingThis ? "stop.fill" : "speaker.wave.2")
                                    }
                                    Text(isLoadingThis ? "Loading…" : (isSpeakingThis ? "Stop" : "Listen"))
                                }
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(isSpeakingThis ? Self.geminiAccent : Color.secondary)
                            }
                            .buttonStyle(.plain)
                            .help(isSpeakingThis ? "Stop playback" : "Listen to reply")

                            Button {
                                copyStore.copy(msg.text, id: msg.id)
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: copyStore.copiedID == msg.id ? "checkmark" : "doc.on.doc")
                                    Text(copyStore.copiedID == msg.id ? "Copied" : "Copy")
                                }
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(copyStore.copiedID == msg.id ? Color.green : Color.secondary)
                            }
                            .buttonStyle(.plain)
                            Spacer()
                        }
                        .padding(.top, 2)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Banners & Attachment Strip

    private var signInBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "person.crop.circle.badge.exclamationmark")
                .font(.system(size: 15))
                .foregroundStyle(.orange)
            Text("Sign in to Gemini once in the main window to chat here.")
                .font(.system(size: 12.5))
                .foregroundStyle(.primary.opacity(0.88))
                .lineLimit(2)
            Spacer()
            Button("Sign In", action: onSignIn)
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.orange.opacity(0.10))
    }

    private func errorPill(_ message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 12))
                .foregroundStyle(.orange)
            Text(message)
                .font(.system(size: 12))
                .foregroundStyle(.primary.opacity(0.85))
                .lineLimit(2)
            Spacer()
            Button {
                speech.clearError()
                engine.errorBanner = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.red.opacity(0.10))
    }

    private func attachmentStrip(_ image: ComposerImage) -> some View {
        HStack(spacing: 10) {
            ZStack(alignment: .topTrailing) {
                if let nsImage = engine.pendingImageThumbnail {
                    Image(nsImage: nsImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 68, height: 52)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .strokeBorder(.white.opacity(0.25), lineWidth: 0.8)
                        )
                }

                if engine.isUploadingImage {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(.black.opacity(0.38))
                        .frame(width: 68, height: 52)
                        .overlay {
                            ProgressView()
                                .controlSize(.small)
                                .tint(.white)
                        }
                }

                Button {
                    engine.clearPendingImage()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, Color.black.opacity(0.65))
                }
                .buttonStyle(.plain)
                .offset(x: 5, y: -5)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(image.name)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.primary.opacity(0.9))
                Text(engine.isUploadingImage ? "Attaching to new Gemini chat…" : "Ready — type or speak your prompt")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 4)
    }

    // MARK: - Composer Bar

    private var composerButtonFill: Color {
        colorScheme == .dark ? Color.white.opacity(0.11) : Color.black.opacity(0.065)
    }

    private var composerBar: some View {
        HStack(spacing: 11) {
            // Left icon: Gemini Sparkle or live Siri Waveform when speaking
            if speech.isListening {
                SiriWaveformBars(levelMeter: speech.levelMeter, isVisible: isPanelVisible)
                    .frame(width: 28)
                    .transition(.scale.combined(with: .opacity))
            } else {
                Image(systemName: "sparkles")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color(red: 0.30, green: 0.64, blue: 1.0), Color(red: 0.80, green: 0.42, blue: 0.98)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 28)
            }

            // Prompt input field (21pt triggers Apple's optical SF Pro Display metrics, matching Spotlight)
            TextField(
                speech.isListening
                    ? "Listening…"
                    : (hasThread ? "Ask a follow-up…" : (hasAttachment ? "Ask about this screenshot…" : "Ask Gemini anything…")),
                text: $draftText,
                axis: .vertical
            )
            .id(composerID)
            .textFieldStyle(.plain)
            .font(.system(size: 21, weight: .regular))
            .lineLimit(1...4)
            .focused($isInputFocused)
            .onSubmit {
                if !NSEvent.modifierFlags.contains(.shift) && !engine.isGenerating {
                    onSubmit()
                }
            }

            // Attach Image Button
            Button(action: onPickImage) {
                ZStack {
                    Circle()
                        .fill(composerButtonFill)
                        .frame(width: 32, height: 32)
                    Image(systemName: "photo.badge.plus")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(.primary.opacity(0.86))
                }
            }
            .buttonStyle(.plain)
            .help("Attach image (or paste ⌘V / drag & drop)")

            // Mic Button (optional voice input with Siri glow)
            Button {
                onToggleVoice()
                isInputFocused = true
            } label: {
                ZStack {
                    Circle()
                        .fill(
                            speech.isListening
                                ? AnyShapeStyle(
                                    LinearGradient(
                                        colors: [Color(red: 0.25, green: 0.72, blue: 1.0), Color(red: 0.86, green: 0.36, blue: 0.84)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                : AnyShapeStyle(composerButtonFill)
                        )
                        .frame(width: 32, height: 32)
                    Image(systemName: speech.isListening ? "mic.fill" : "mic")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(speech.isListening ? Color.white : Color.primary.opacity(0.86))
                }
            }
            .buttonStyle(.plain)
            .help(speech.isListening ? "Stop voice input" : "Speak your prompt")

            // Send / Stop Button
            if engine.isGenerating {
                Button(action: { engine.stopGenerating() }) {
                    ZStack {
                        Circle()
                            .fill(Color.primary.opacity(0.15))
                            .frame(width: 32, height: 32)
                        Image(systemName: "stop.fill")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(.primary)
                    }
                }
                .buttonStyle(.plain)
                .help("Stop response")
            } else {
                Button(action: onSubmit) {
                    ZStack {
                        Circle()
                            .fill(
                                canSend
                                    ? (colorScheme == .dark ? Color.white.opacity(0.92) : Color.black.opacity(0.84))
                                    : composerButtonFill
                            )
                            .frame(width: 32, height: 32)
                        Image(systemName: "arrow.up")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(
                                canSend
                                    ? (colorScheme == .dark ? Color.black : Color.white)
                                    : Color.secondary.opacity(0.65)
                            )
                    }
                }
                .buttonStyle(.plain)
                .disabled(!canSend)
                .help("Send (Return)")
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .animation(.spring(response: 0.26, dampingFraction: 0.84), value: speech.isListening)
    }
}

private struct HeaderPillButton: View {
    let title: String
    let systemImage: String
    let helpText: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
            }
            .foregroundStyle(.primary.opacity(0.82))
            .padding(.horizontal, 9)
            .padding(.vertical, 4.5)
            .background(.primary.opacity(0.07), in: Capsule())
        }
        .buttonStyle(.plain)
        .help(helpText)
    }
}

private struct ThinkingShimmerRow: View {
    let isVisible: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion || !isVisible)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let phase = reduceMotion ? 0.8 : (0.5 + 0.5 * sin(t * 3.8))
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color(red: 0.30, green: 0.64, blue: 1.0), Color(red: 0.80, green: 0.42, blue: 0.98)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .scaleEffect(0.92 + 0.22 * phase)
                    .opacity(0.55 + 0.45 * phase)
                Text("Thinking…")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
        }
    }
}
