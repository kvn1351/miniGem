import AppKit
import Foundation
import WebKit
import ImageIO
import OSLog

struct AttachmentPreview: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let thumbnail: NSImage?

    init(_ file: ComposerImage) {
        title = file.displayTitle ?? file.name
        if file.mimeType.hasPrefix("image/"),
           let source = CGImageSourceCreateWithData(file.data as CFData, nil),
           let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
               kCGImageSourceCreateThumbnailFromImageAlways: true,
               kCGImageSourceCreateThumbnailWithTransform: true,
               kCGImageSourceThumbnailMaxPixelSize: 440,
           ] as CFDictionary) {
            thumbnail = NSImage(cgImage: image, size: .zero)
        } else {
            thumbnail = nil
        }
    }
}

struct PendingAttachment: Identifiable {
    let file: ComposerImage
    let preview: AttachmentPreview
    var id: UUID { preview.id }

    init(_ file: ComposerImage) {
        self.file = file
        preview = AttachmentPreview(file)
    }
}

struct OverlayMessage: Identifiable, Equatable {
    enum Role: String, Equatable, Sendable {
        case user
        case assistant
    }

    let id: String
    let turnIndex: Int
    let role: Role
    var text: String
    var previews: [AttachmentPreview] = []
    var hasAttachment: Bool
    var isStreaming: Bool
    var isThinking: Bool
    var canEdit = false

    static func == (lhs: OverlayMessage, rhs: OverlayMessage) -> Bool {
        lhs.id == rhs.id
            && lhs.turnIndex == rhs.turnIndex
            && lhs.role == rhs.role
            && lhs.text == rhs.text
            && lhs.previews == rhs.previews
            && lhs.hasAttachment == rhs.hasAttachment
            && lhs.isStreaming == rhs.isStreaming
            && lhs.isThinking == rhs.isThinking
            && lhs.canEdit == rhs.canEdit
    }
}

private final class OverlayHostPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class GeminiOverlayEngine: NSObject, ObservableObject, WKNavigationDelegate, WKScriptMessageHandler {
    @Published private(set) var messages: [OverlayMessage] = []
    @Published private(set) var isReady = false
    @Published private(set) var replyWaitStatus: String?
    private static let replyLog = Logger(subsystem: "com.kvn1351.miniGem", category: "OverlayReply")
    @Published private(set) var isGenerating = false {
        didSet {
            guard oldValue != isGenerating else { return }
            if isGenerating {
                monitorReply()
            } else {
                replyWaitStatus = nil
                replyMonitor?.cancel()
                userOnlySince = nil
                replyMonitor = nil
            }
        }
    }
    @Published private(set) var isApplyingPromptEdit = false
    @Published private(set) var signedOut = false
    @Published private(set) var modelName = ""
    @Published private(set) var conversationURL: URL?
    @Published private(set) var attachments: [PendingAttachment] = []
    @Published private(set) var uploadedIDs: [UUID] = []
    @Published private(set) var uploadFailed = false
    var attachmentsReady: Bool { !isUploadingImage && !uploadFailed && !sending }
    @Published private(set) var isUploadingImage = false
    @Published private(set) var speakingMessageID: String? {
        didSet {
            if speakingMessageID == nil, oldValue != nil {
                syncHostWindowPresentation()
            }
        }
    }
    private static let listenLog = Logger(subsystem: "com.kvn1351.miniGem", category: "OverlayListen")
    private static let floatingHostLevel = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1)
    @Published private(set) var isLoadingSpeech = false
    @Published var errorBanner: String?

    private let home = GeminiPolicy.homeURL
    private let world = WKContentWorld.world(name: "miniGemOverlay")
    private let webView: WKWebView
    private let hostWindow: OverlayHostPanel
    private var spaceChangeObserver: NSObjectProtocol?
    private var replyMonitor: Task<Void, Never>?
    var onUnconfirmedPrompt: ((String) -> Void)?
    var preferredHostScreen: (() -> NSScreen?)?
    private var userOnlySince: ContinuousClock.Instant?

    private var hasLoadedOnce = false
    private var newChatNavigation: WKNavigation?
    private var overlayVisible = false
    private var preUploadTask: Task<Void, Never>?
    @Published private var sending = false
    private var sendTask: Task<Void, Never>?
    private var listenMonitorTask: Task<Void, Never>?
    private var pendingAutoListenTurnIndex: Int?
    private var domReportsTTSPlaying = false
    private var pendingUserThumbnails: [Int: [AttachmentPreview]] = [:]
    private var pendingUserTexts: [Int: String] = [:]
    private var optimisticTurnCount = 0
    private var awaitingFirstStreamResponse = false

    override init() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.applicationNameForUserAgent = GeminiPolicy.safariUserAgentAppName
        // Allow Gemini's official Listen TTS audio to play cleanly without requiring a direct click inside the hidden WebView
        config.mediaTypesRequiringUserActionForPlayback = []
        webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 1024, height: 800), configuration: config)

        // Use a non-activating NSPanel so macOS WindowServer lets the backing WebView
        // appear above other apps' fullscreen Spaces instead of staying occluded.
        let screenOrigin = NSScreen.main?.visibleFrame.origin ?? .zero
        hostWindow = OverlayHostPanel(
            contentRect: NSRect(x: screenOrigin.x, y: screenOrigin.y, width: 1024, height: 800),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        hostWindow.isFloatingPanel = true
        hostWindow.hidesOnDeactivate = false
        hostWindow.worksWhenModal = true
        hostWindow.isOpaque = false
        hostWindow.backgroundColor = .clear
        hostWindow.alphaValue = 0.001
        hostWindow.ignoresMouseEvents = true
        hostWindow.hasShadow = false
        hostWindow.sharingType = .none
        hostWindow.isReleasedWhenClosed = false
        hostWindow.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .transient, .canJoinAllApplications]
        hostWindow.level = .normal
        hostWindow.contentView = webView
        hostWindow.orderBack(nil)

        super.init()

        spaceChangeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.shouldFloatHostWindow else { return }
                self.syncHostWindowPresentation(forceReveal: true)
            }
        }

        if let source = GeminiPolicy.loadBundledScript("overlay-bridge") {
            config.userContentController.addUserScript(
                WKUserScript(source: source, injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: world)
            )
        }
        config.userContentController.add(WeakScriptMessageHandler(self), contentWorld: world, name: "overlayState")
        webView.navigationDelegate = self
    }

    deinit {
        if let observer = spaceChangeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
        preUploadTask?.cancel()
        sendTask?.cancel()
        replyMonitor?.cancel()
        listenMonitorTask?.cancel()
    }

    var resolvedConversationURL: URL? {
        if let live = webView.url, live.host == home.host {
            let trimmed = live.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            if !trimmed.isEmpty && trimmed != "app" && !trimmed.hasSuffix("/app") {
                return live
            }
        }
        return conversationURL
    }

    var hostWindowNumber: Int {
        hostWindow.windowNumber
    }

    func warmUpIfNeeded() {
        guard !hasLoadedOnce else { return }
        hasLoadedOnce = true
        webView.load(URLRequest(url: home))
    }

    private var shouldFloatHostWindow: Bool {
        overlayVisible || speakingMessageID != nil
    }

    private func syncHostWindowPresentation(forceReveal: Bool = false) {
        if shouldFloatHostWindow {
            let targetScreen = preferredHostScreen?()
                ?? NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) }
                ?? NSScreen.main
            if let origin = targetScreen?.visibleFrame.origin, hostWindow.frame.origin != origin {
                hostWindow.setFrameOrigin(origin)
            }
            let needsLevelChange = hostWindow.level != Self.floatingHostLevel
            if needsLevelChange {
                hostWindow.level = Self.floatingHostLevel
            }
            let isOccludedOrOffSpace = !hostWindow.isVisible
                || !hostWindow.isOnActiveSpace
                || !hostWindow.occlusionState.contains(.visible)
            let activelySpeaking = speakingMessageID != nil && !isLoadingSpeech
            // Re-order from scratch when occluded or on another Space so WindowServer
            // places the nonactivating panel onto an active fullscreen Space.
            if isOccludedOrOffSpace && !activelySpeaking {
                hostWindow.orderOut(nil)
            }
            if forceReveal || needsLevelChange || isOccludedOrOffSpace {
                hostWindow.orderFrontRegardless()
            }
        } else if hostWindow.level != .normal {
            hostWindow.level = .normal
            hostWindow.orderBack(nil)
        }
    }

    func setOverlayActive(_ active: Bool) {
        overlayVisible = active
        syncHostWindowPresentation(forceReveal: active)
        guard hasLoadedOnce else { return }
        let keepRunning = active || isGenerating || isApplyingPromptEdit || speakingMessageID != nil || isUploadingImage
        Task { [weak self] in
            _ = try? await self?.callBridge("set-active", payload: keepRunning)
        }
    }

    func reloadSession() {
        stopListening()
        preUploadTask?.cancel()
        sendTask?.cancel()
        isApplyingPromptEdit = false
        awaitingFirstStreamResponse = false
        isGenerating = false
        resetUploads()
        hasLoadedOnce = true
        errorBanner = nil
        webView.load(URLRequest(url: conversationURL ?? home))
    }

    func applyModelDefaults() {
        guard hasLoadedOnce else { return }
        Task { [weak self] in
            _ = try? await self?.callBridge("apply-defaults")
        }
    }

    func startNewChat(with image: ComposerImage? = nil) {
        stopListening()
        preUploadTask?.cancel()
        sendTask?.cancel()
        isApplyingPromptEdit = false
        errorBanner = nil
        messages = []
        pendingUserThumbnails = [:]
        pendingUserTexts = [:]
        optimisticTurnCount = 0
        awaitingFirstStreamResponse = false
        isGenerating = false
        conversationURL = nil
        attachments = image.map { [PendingAttachment($0)] } ?? []
        resetUploads()
        hasLoadedOnce = true
        isReady = false
        newChatNavigation = webView.load(URLRequest(url: home))
    }

    private func resetUploads() {
        preUploadTask = nil
        sending = false
        uploadedIDs = []
        uploadFailed = false
        isUploadingImage = !attachments.isEmpty
    }

    func attachFiles(_ files: [ComposerImage]) {
        warmUpIfNeeded()
        attachments.append(contentsOf: files.map(PendingAttachment.init))
        syncAttachments()
    }

    func removeAttachment(_ id: UUID) {
        attachments.removeAll { $0.id == id }
        syncAttachments()
    }

    // Only this worker mutates Gemini's attachment list. Re-read the draft after
    // each await: users can paste or remove files while another file uploads.
    func syncAttachments() {
        guard preUploadTask == nil else { return }
        isUploadingImage = uploadFailed || !attachments.isEmpty || !uploadedIDs.isEmpty
        guard isUploadingImage else { return }
        guard !sending, !webView.isLoading, newChatNavigation == nil else { return }
        errorBanner = nil
        preUploadTask = Task { [weak self] in
            guard let self else { return }
            defer {
                if !Task.isCancelled {
                    preUploadTask = nil
                    isUploadingImage = false
                    syncBridgeIdleState()
                }
            }
            do {
                if uploadFailed {
                    try await updateAttachments("clear-attachments")
                    uploadedIDs = []
                    uploadFailed = false
                }
                while !Task.isCancelled {
                    if let index = uploadedIDs.firstIndex(where: { id in !self.attachments.contains { $0.id == id } }) {
                        try await updateAttachments("remove-attachment", ["index": index, "count": uploadedIDs.count])
                        uploadedIDs.remove(at: index)
                    } else if uploadedIDs.count < attachments.count {
                        let next = attachments[uploadedIDs.count]
                        let file = await next.file.bridgePayloadAsync()
                        try Task.checkCancellation()
                        guard attachments.contains(where: { $0.id == next.id }) else { continue }
                        try await updateAttachments("attach", ["file": file, "count": uploadedIDs.count])
                        uploadedIDs.append(next.id)
                    } else {
                        break
                    }
                }
            } catch {
                guard !Task.isCancelled else { return }
                uploadFailed = true
                errorBanner = error.localizedDescription
            }
        }
    }

    private func updateAttachments(_ action: String, _ payload: [String: Any] = [:]) async throws {
        let result = try await callBridge(action, payload: payload)
        try Task.checkCancellation()
        if result == "sign-in-required" {
            signedOut = true
            throw UserError("Sign in to Gemini in the main window to attach files.")
        }
        if !result.isEmpty { throw UserError(result) }
    }

    func send(prompt rawText: String, autoSpeakReply: Bool = false) {
        guard !isGenerating, !isApplyingPromptEdit, attachmentsReady else { return }
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        let files = attachments
        guard !text.isEmpty || !files.isEmpty else { return }

        stopListening()
        warmUpIfNeeded()
        errorBanner = nil

        let userIndex = messages.filter { $0.role == .user }.count
        pendingAutoListenTurnIndex = autoSpeakReply ? userIndex : nil
        if !text.isEmpty {
            pendingUserTexts[userIndex] = text
        }
        let previews = files.map(\.preview)
        if !previews.isEmpty { pendingUserThumbnails[userIndex] = previews }

        let optimisticUser = OverlayMessage(
            id: "optimistic-u-\(userIndex)",
            turnIndex: userIndex,
            role: .user,
            text: text,
            previews: previews,
            hasAttachment: !files.isEmpty,
            isStreaming: false,
            isThinking: false
        )
        let optimisticAssistant = OverlayMessage(
            id: "optimistic-a-\(userIndex)",
            turnIndex: userIndex,
            role: .assistant,
            text: "",
            hasAttachment: false,
            isStreaming: true,
            isThinking: true
        )

        optimisticTurnCount = messages.count
        awaitingFirstStreamResponse = true
        messages.append(optimisticUser)
        messages.append(optimisticAssistant)
        isGenerating = true
        sending = true
        attachments = []
        uploadedIDs = []

        sendTask?.cancel()
        sendTask = Task { [weak self] in
            guard let self else { return }
            defer {
                if !Task.isCancelled {
                    self.sending = false
                    if !self.uploadFailed { self.syncAttachments() }
                }
            }
            // Ensure active observation while sending & streaming
            _ = try? await self.callBridge("set-active", payload: true)
            // If WebView is still loading a brand-new chat, wait briefly before invoking the JS bridge
            if self.webView.isLoading {
                let deadline = ContinuousClock.now + .seconds(10)
                while self.webView.isLoading && ContinuousClock.now < deadline {
                    try? await Task.sleep(for: .milliseconds(80))
                    guard !Task.isCancelled else { return }
                }
            }

            do {
                let payload: [String: Any] = ["text": text, "attachmentCount": files.count]
                guard !Task.isCancelled else { return }
                let result = try await self.callBridge("send", payload: payload)
                guard !Task.isCancelled else { return }
                if result == "sign-in-required" {
                    self.rollbackOptimisticTurn(userIndex: userIndex, files: files)
                    self.signedOut = true
                    self.errorBanner = "Sign in to Gemini in the main window to send messages."
                } else if !result.isEmpty {
                    self.rollbackOptimisticTurn(userIndex: userIndex, files: files)
                    self.errorBanner = result
                }
            } catch {
                guard !Task.isCancelled else { return }
                self.rollbackOptimisticTurn(userIndex: userIndex, files: files)
                self.errorBanner = "Couldn’t reach Gemini: \(error.localizedDescription)"
            }
        }
    }

    func editPrompt(_ message: OverlayMessage, text rawText: String, onSuccess: @escaping () -> Void) {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isGenerating, !isApplyingPromptEdit, !text.isEmpty, text != message.text else { return }
        guard messages.contains(where: { $0.id == message.id && $0.canEdit && $0.text == message.text }) else {
            errorBanner = "That prompt is no longer available to edit."
            return
        }

        stopListening()
        errorBanner = nil
        isApplyingPromptEdit = true
        sendTask = Task { [weak self] in
            guard let self else { return }
            let result: String
            do {
                result = try await self.callBridge("edit-prompt", payload: [
                    "turnIndex": message.turnIndex, "originalText": message.text, "text": text,
                ])
            } catch {
                result = "Couldn’t update the prompt: \(error.localizedDescription)"
            }
            guard !Task.isCancelled else { return }
            if result.isEmpty {
                // Gemini may discard subsequent turns and reuse their indices.
                self.pendingUserTexts = self.pendingUserTexts.filter { $0.key < message.turnIndex }
                self.pendingUserThumbnails = self.pendingUserThumbnails.filter { $0.key <= message.turnIndex }
                self.isGenerating = true
                onSuccess()
            } else {
                self.errorBanner = result
            }
            self.isApplyingPromptEdit = false
            _ = try? await self.callBridge("snapshot")
            self.syncBridgeIdleState()
        }
    }

    // Force a fresh snapshot even when the JS bridge deduplicated a user-only turn.
    // Only time out a continuous lack of progress, never a long streaming answer.
    private func monitorReply() {
        Self.replyLog.notice("Waiting for reply")
        replyMonitor = Task { [weak self] in
            var lastProgress = ContinuousClock.now
            var previous = self?.messages.last
            var lastSnapshot = lastProgress
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
                guard let self, self.isGenerating else { return }
                let latest = self.messages.last
                if latest != previous {
                    if previous?.isThinking == true && latest?.text.isEmpty == false {
                        Self.replyLog.notice("Reply text received")
                    }
                    previous = latest
                    self.replyWaitStatus = nil
                    lastProgress = .now
                    continue
                }
                let elapsed = lastProgress.duration(to: .now).components.seconds
                if elapsed >= 120 {
                    Self.replyLog.error("Reply stalled for 120s; reconnecting")
                    if self.awaitingFirstStreamResponse, let prompt = self.messages.dropLast().last {
                        self.onUnconfirmedPrompt?(prompt.text)
                        self.messages.removeLast(2)
                    } else if latest?.isThinking == true {
                        self.messages.removeLast()
                        if self.resolvedConversationURL == nil, let prompt = self.messages.last, prompt.role == .user {
                            self.onUnconfirmedPrompt?(prompt.text)
                            self.messages.removeLast()
                        }
                    }
                    self.reloadSession()
                    self.errorBanner = "No reply progress for two minutes. Reconnecting to Gemini. Check the chat before retrying."
                    return
                }
                // WebKit may defer both animation frames and timers in the hidden
                // window. Wake it from native code without blocking the watchdog.
                let force = lastSnapshot.duration(to: .now) >= .seconds(4)
                if force && latest?.isThinking == true {
                    lastSnapshot = .now
                    let pending = self.awaitingFirstStreamResponse
                    Task { [weak self] in
                        guard let self, self.isGenerating else { return }
                        let stage = (try? await self.callBridge("check-reply")) ?? "web-error"
                        guard self.isGenerating, self.messages.last?.isThinking == true else { return }
                        Self.replyLog.notice("Waiting \(elapsed)s, pending=\(pending), page=\(stage, privacy: .public)")
                        guard elapsed >= 12 else { return }
                        switch stage {
                        case "generating": self.replyWaitStatus = "Waiting for Gemini · \(elapsed)s"
                        case "idle", "empty": self.replyWaitStatus = "Waiting for send confirmation · \(elapsed)s"
                        default: self.replyWaitStatus = "Checking for a reply · \(elapsed)s"
                        }
                    }
                } else {
                    self.webView.evaluateJavaScript("if (document.hidden) globalThis.miniGemOverlay?.('refresh'); void 0",
                                                    in: nil, in: self.world, completionHandler: nil)
                }
            }
        }
    }

    private func rollbackOptimisticTurn(userIndex: Int, files: [PendingAttachment]) {
        if awaitingFirstStreamResponse, messages.count >= optimisticTurnCount {
            if let text = pendingUserTexts[userIndex] { onUnconfirmedPrompt?(text) }
            messages = Array(messages.prefix(optimisticTurnCount))
        }
        pendingUserTexts.removeValue(forKey: userIndex)
        pendingUserThumbnails.removeValue(forKey: userIndex)
        pendingAutoListenTurnIndex = nil
        awaitingFirstStreamResponse = false
        isGenerating = false
        attachments.insert(contentsOf: files, at: 0)
        uploadFailed = !files.isEmpty
        isUploadingImage = false
        syncBridgeIdleState()
    }

    func stopGenerating() {
        sendTask?.cancel()
        sending = false
        syncAttachments()
        stopListening()
        if awaitingFirstStreamResponse, messages.count >= optimisticTurnCount {
            let userIndex = max(0, messages.prefix(optimisticTurnCount).filter { $0.role == .user }.count)
            pendingUserTexts.removeValue(forKey: userIndex)
            pendingUserThumbnails.removeValue(forKey: userIndex)
            messages = Array(messages.prefix(optimisticTurnCount))
        }
        awaitingFirstStreamResponse = false
        isGenerating = false
        Task { [weak self] in
            _ = try? await self?.callBridge("stop")
            if let self, !self.overlayVisible {
                _ = try? await self.callBridge("set-active", payload: false)
            }
        }
    }

    func toggleListen(for message: OverlayMessage) {
        if speakingMessageID == message.id {
            stopListening()
            return
        }
        startListening(for: message)
    }

    func startListening(for message: OverlayMessage) {
        pendingAutoListenTurnIndex = nil
        errorBanner = nil
        let hadPriorPlayback = speakingMessageID != nil || isLoadingSpeech || domReportsTTSPlaying
        listenMonitorTask?.cancel()
        listenMonitorTask = nil
        isLoadingSpeech = true
        domReportsTTSPlaying = false
        speakingMessageID = message.id
        syncHostWindowPresentation(forceReveal: true)

        let targetID = message.id
        let turnIndex = message.turnIndex

        listenMonitorTask = Task { [weak self] in
            let activity = ProcessInfo.processInfo.beginActivity(
                options: .userInitiatedAllowingIdleSystemSleep, reason: "Reading a Gemini reply"
            )
            defer { ProcessInfo.processInfo.endActivity(activity) }
            guard let self else { return }
            // Serialize stopping prior playback before starting the new reply so stop-listen never kills the new audio
            if hadPriorPlayback {
                await self.webView.pauseAllMediaPlayback()
                guard !Task.isCancelled else { return }
                _ = try? await self.callBridge("stop-listen")
                guard !Task.isCancelled, self.speakingMessageID == targetID else { return }
            }

            do {
                _ = try? await self.callBridge("set-active", payload: true)
                guard !Task.isCancelled, self.speakingMessageID == targetID else { return }
                let err = try await self.callBridge("listen", payload: ["turnIndex": turnIndex])
                guard !Task.isCancelled, self.speakingMessageID == targetID else { return }
                if !err.isEmpty {
                    Self.listenLog.error("Listen control failed, visible=\(self.hostWindow.occlusionState.contains(.visible)), onActiveSpace=\(self.hostWindow.isOnActiveSpace), level=\(self.hostWindow.level.rawValue), turn=\(turnIndex), reason=\(err, privacy: .public)")
                    self.speakingMessageID = nil
                    self.isLoadingSpeech = false
                    self.errorBanner = err
                    self.syncBridgeIdleState()
                    return
                }
            } catch {
                guard !Task.isCancelled, self.speakingMessageID == targetID else { return }
                self.speakingMessageID = nil
                self.isLoadingSpeech = false
                self.errorBanner = "Couldn’t start Gemini playback. Try Listen again."
                self.syncBridgeIdleState()
                return
            }

            // Gemini can leave a stale Pause control behind after WebKit stops.
            var sawPlaying = false
            var inactiveSince: ContinuousClock.Instant?
            let loadDeadline = ContinuousClock.now + .seconds(12)
            while !Task.isCancelled, self.speakingMessageID == targetID {
                try? await Task.sleep(for: .milliseconds(350))
                guard !Task.isCancelled, self.speakingMessageID == targetID else { return }
                let audio = try? await self.callBridge("listen-state")
                let playing: Bool
                if audio == "playing" || audio == "paused" || audio == "ended" {
                    playing = audio == "playing"
                } else {
                    playing = await self.webView.requestMediaPlaybackState() == .playing
                }
                guard !Task.isCancelled, self.speakingMessageID == targetID else { return }
                if playing {
                    inactiveSince = nil
                    if !sawPlaying { Self.listenLog.notice("Playback started, turn=\(turnIndex)") }
                    sawPlaying = true
                    if self.isLoadingSpeech {
                        self.isLoadingSpeech = false
                    }
                } else if sawPlaying || audio == "ended" {
                    // Allow a brief interruption while focus moves to another app.
                    if inactiveSince == nil { inactiveSince = .now }
                    if audio != "ended", let since = inactiveSince, since.duration(to: .now) < .seconds(1.5) { continue }
                    _ = try? await self.callBridge("end-listen")
                    guard !Task.isCancelled, self.speakingMessageID == targetID else { return }
                    self.speakingMessageID = nil
                    self.isLoadingSpeech = false
                    self.syncBridgeIdleState()
                    return
                } else if ContinuousClock.now >= loadDeadline {
                    Self.listenLog.error("Listen clicked but playback did not start, turn=\(turnIndex)")
                    self.stopListening()
                    self.errorBanner = "Gemini didn’t start playback. Try Listen again."
                    self.syncBridgeIdleState()
                    return
                }
            }
        }
    }

    func playbackFocusLost() {
        guard let id = speakingMessageID else { return }
        Task { [weak self] in
            guard let self, self.speakingMessageID == id else { return }
            _ = try? await self.callBridge("listen-focus-lost")
        }
    }

    func stopListening() {
        pendingAutoListenTurnIndex = nil
        listenMonitorTask?.cancel()
        listenMonitorTask = nil
        let hadPlayback = speakingMessageID != nil || isLoadingSpeech || domReportsTTSPlaying
        speakingMessageID = nil
        isLoadingSpeech = false
        domReportsTTSPlaying = false
        guard hadPlayback else { return }
        webView.pauseAllMediaPlayback(completionHandler: nil)
        Task { [weak self] in
            guard let self, self.speakingMessageID == nil else { return }
            _ = try? await self.callBridge("stop-listen")
            self.syncBridgeIdleState()
        }
    }

    private func syncBridgeIdleState() {
        guard !overlayVisible && !isGenerating && !isApplyingPromptEdit && speakingMessageID == nil && !isUploadingImage else { return }
        Task { [weak self] in
            _ = try? await self?.callBridge("set-active", payload: false)
        }
    }

    private func callBridge(_ action: String, payload: Any? = nil) async throws -> String {
        let arguments: [String: Any] = [
            "action": action,
            "payload": payload ?? NSNull(),
        ]
        return try await webView.callAsyncJavaScript(
            "if (typeof globalThis.miniGemOverlay !== 'function') return 'Gemini is still loading — try again in a moment.'; return await globalThis.miniGemOverlay(action, payload);",
            arguments: arguments,
            in: nil,
            contentWorld: world
        ) as? String ?? ""
    }

    // MARK: - WKScriptMessageHandler

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        // The outgoing document may still publish its old thread until WebKit commits.
        guard newChatNavigation == nil else { return }
        guard message.name == "overlayState", let dict = message.body as? [String: Any] else { return }
        let urlString = dict["url"] as? String ?? ""
        let isNewChat = dict["isNewChat"] as? Bool ?? true
        let signedOut = dict["signedOut"] as? Bool ?? false
        let ready = dict["ready"] as? Bool ?? false
        let generating = dict["isGenerating"] as? Bool ?? false
        let ttsPlaying = dict["ttsPlaying"] as? Bool ?? false
        let modelName = dict["modelName"] as? String ?? ""
        let rawTurns = dict["turns"] as? [[String: Any]] ?? []

        var parsed: [OverlayMessage] = []
        parsed.reserveCapacity(rawTurns.count)
        for t in rawTurns {
            let id = t["id"] as? String ?? UUID().uuidString
            let turnIndex = (t["turnIndex"] as? NSNumber)?.intValue ?? 0
            let role: OverlayMessage.Role = (t["role"] as? String) == "user" ? .user : .assistant
            let text = t["text"] as? String ?? ""
            let hasAttachment = t["hasAttachment"] as? Bool ?? false
            let isStreaming = t["isStreaming"] as? Bool ?? false
            let isThinking = t["isThinking"] as? Bool ?? false
            parsed.append(OverlayMessage(
                id: id,
                turnIndex: turnIndex,
                role: role,
                text: text,
                hasAttachment: hasAttachment,
                isStreaming: isStreaming,
                isThinking: isThinking,
                canEdit: t["canEdit"] as? Bool ?? false
            ))
        }

        applyBridgeState(
            urlString: urlString,
            isNewChat: isNewChat,
            signedOut: signedOut,
            ready: ready,
            generating: generating,
            ttsPlaying: ttsPlaying,
            modelName: modelName,
            domTurns: parsed
        )
    }

    private func applyBridgeState(
        urlString: String,
        isNewChat: Bool,
        signedOut: Bool,
        ready: Bool,
        generating: Bool,
        ttsPlaying: Bool,
        modelName: String,
        domTurns: [OverlayMessage]
    ) {
        if self.signedOut != signedOut { self.signedOut = signedOut }
        if self.isReady != ready { self.isReady = ready }
        self.domReportsTTSPlaying = ttsPlaying
        if !modelName.isEmpty && self.modelName != modelName { self.modelName = modelName }
        if !isNewChat, let url = URL(string: urlString), url.host == home.host, self.conversationURL != url {
            self.conversationURL = url
        }
        guard !isApplyingPromptEdit else { return }

        // Attach pre-decoded local thumbnails & fallback prompt text onto matching user turns
        var userCounter = 0
        var enriched = domTurns.map { msg -> OverlayMessage in
            var copy = msg
            if copy.role == .user {
                if copy.text.isEmpty, let savedText = pendingUserTexts[userCounter] {
                    copy.text = savedText
                }
                if let thumb = pendingUserThumbnails[userCounter] {
                    copy.previews = thumb
                }
                userCounter += 1
            }
            return copy
        }

        // Reconcile optimistic user turn + thinking indicator while Gemini creates the new DOM turn
        if awaitingFirstStreamResponse {
            // Gemini can replace older DOM turns instead of growing the transcript.
            let newestUser = enriched.last(where: { $0.role == .user })
            let prompt = messages[optimisticTurnCount]
            let replacedHistory = !prompt.text.isEmpty && newestUser?.text == prompt.text
                && messages.prefix(optimisticTurnCount).last(where: { $0.role == .user })?.text != prompt.text
            guard enriched.count > optimisticTurnCount || replacedHistory else { return }
            awaitingFirstStreamResponse = false
        }

        if isGenerating && !generating && messages.last?.isThinking == true && enriched.last?.role == .user {
            // A second snapshot can arrive before the response component mounts.
            let now = ContinuousClock.now
            if userOnlySince == nil { userOnlySince = now }
            if let start = userOnlySince, start.duration(to: now) < .seconds(3) { return }
            pendingAutoListenTurnIndex = nil
            errorBanner = "Gemini stopped without a reply. Check the chat before retrying."
        } else {
            userOnlySince = nil
        }
        if !enriched.isEmpty {
            if generating && enriched.last?.role == .user {
                enriched.append(OverlayMessage(
                    id: "pending-thinking-\(enriched.count)",
                    turnIndex: enriched.last?.turnIndex ?? 0,
                    role: .assistant,
                    text: "",
                    hasAttachment: false,
                    isStreaming: true,
                    isThinking: true
                ))
            }
            if messages != enriched { messages = enriched }
        }
        if isGenerating != generating {
            isGenerating = generating
            if !generating {
                syncBridgeIdleState()
            }
        }
        maybeTriggerAutoListen()
    }

    private func maybeTriggerAutoListen() {
        guard overlayVisible, let expectedTurn = pendingAutoListenTurnIndex,
              let reply = messages.last, reply.role == .assistant,
              reply.turnIndex == expectedTurn, !reply.text.isEmpty else { return }
        startListening(for: reply)
    }

    // MARK: - WKNavigationDelegate

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        newChatNavigation = nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard webView.url?.host == home.host else {
            if let host = webView.url?.host?.lowercased(), host.hasPrefix("accounts.google.") {
                signedOut = true
                isUploadingImage = false
                uploadFailed = !attachments.isEmpty
            }
            return
        }

        syncAttachments()
        let keepRunning = overlayVisible || isGenerating || isApplyingPromptEdit || speakingMessageID != nil || isUploadingImage
        Task { [weak self] in
            _ = try? await self?.callBridge("set-active", payload: keepRunning)
            _ = try? await self?.callBridge("snapshot")
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        handleNavigationError(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        if navigation === newChatNavigation { newChatNavigation = nil }
        handleNavigationError(error)
    }

    private func handleNavigationError(_ error: Error) {
        let nsError = error as NSError
        if nsError.code == NSURLErrorCancelled || (nsError.domain == "WebKitErrorDomain" && nsError.code == 102) {
            return
        }
        isUploadingImage = false
        uploadFailed = !attachments.isEmpty
        errorBanner = "Couldn’t connect to Gemini: \(error.localizedDescription)"
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard navigationAction.targetFrame?.isMainFrame != false, let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }
        if GeminiPolicy.isGoogleAuthURL(url) {
            decisionHandler(.allow)
        } else {
            decisionHandler(.cancel)
        }
    }
}
