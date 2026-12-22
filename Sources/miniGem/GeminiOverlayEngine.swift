import AppKit
import Foundation
import WebKit

struct OverlayMessage: Identifiable, Equatable {
    enum Role: String, Equatable, Sendable {
        case user
        case assistant
    }

    let id: String
    let turnIndex: Int
    let role: Role
    var text: String
    /// Pre-decoded thumbnail image cached per user turn (avoids decoding PNG Data on every SwiftUI body tick).
    var thumbnail: NSImage?
    var hasAttachment: Bool
    var isStreaming: Bool
    var isThinking: Bool
    var canEdit = false

    static func == (lhs: OverlayMessage, rhs: OverlayMessage) -> Bool {
        lhs.id == rhs.id
            && lhs.turnIndex == rhs.turnIndex
            && lhs.role == rhs.role
            && lhs.text == rhs.text
            && (lhs.thumbnail === rhs.thumbnail)
            && lhs.hasAttachment == rhs.hasAttachment
            && lhs.isStreaming == rhs.isStreaming
            && lhs.isThinking == rhs.isThinking
            && lhs.canEdit == rhs.canEdit
    }
}

@MainActor
final class GeminiOverlayEngine: NSObject, ObservableObject, WKNavigationDelegate, WKScriptMessageHandler {
    @Published private(set) var messages: [OverlayMessage] = []
    @Published private(set) var isReady = false
    @Published private(set) var isGenerating = false
    @Published private(set) var isApplyingPromptEdit = false
    @Published private(set) var signedOut = false
    @Published private(set) var modelName = ""
    @Published private(set) var conversationURL: URL?
    @Published private(set) var pendingImage: ComposerImage?
    @Published private(set) var pendingImageThumbnail: NSImage?
    @Published private(set) var isUploadingImage = false
    @Published private(set) var speakingMessageID: String?
    @Published private(set) var isLoadingSpeech = false
    @Published var errorBanner: String?

    private let home = GeminiPolicy.homeURL
    private let world = WKContentWorld.world(name: "miniGemOverlay")
    private let webView: WKWebView
    private let hostWindow: NSWindow

    private var hasLoadedOnce = false
    private var newChatNavigation: WKNavigation?
    private var overlayVisible = false
    private var preUploadTask: Task<Void, Never>?
    private var preUploadCompleted = false
    private var sendTask: Task<Void, Never>?
    private var listenMonitorTask: Task<Void, Never>?
    private var autoListenTask: Task<Void, Never>?
    private var pendingAutoListenTurnIndex: Int?
    private var domReportsTTSPlaying = false
    private var queuedPreUploadImage: ComposerImage?
    private var pendingUserThumbnails: [Int: NSImage] = [:]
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

        // Keep the backing WKWebView on-screen with imperceptible non-zero alpha (0.001) so macOS WindowServer
        // keeps document.visibilityState == "visible" and Angular @defer(on viewport) hydrates message-actions (Listen).
        let screenOrigin = NSScreen.main?.visibleFrame.origin ?? .zero
        hostWindow = NSWindow(
            contentRect: NSRect(x: screenOrigin.x, y: screenOrigin.y, width: 1024, height: 800),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        hostWindow.isOpaque = false
        hostWindow.backgroundColor = .clear
        hostWindow.alphaValue = 0.001
        hostWindow.ignoresMouseEvents = true
        hostWindow.hasShadow = false
        hostWindow.sharingType = .none
        hostWindow.isReleasedWhenClosed = false
        hostWindow.collectionBehavior = [.canJoinAllSpaces, .ignoresCycle, .stationary]
        hostWindow.contentView = webView
        hostWindow.orderBack(nil)

        super.init()

        if let source = GeminiPolicy.loadBundledScript("overlay-bridge") {
            config.userContentController.addUserScript(
                WKUserScript(source: source, injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: world)
            )
        }
        config.userContentController.add(WeakScriptMessageHandler(self), contentWorld: world, name: "overlayState")
        webView.navigationDelegate = self
    }

    deinit {
        preUploadTask?.cancel()
        sendTask?.cancel()
        listenMonitorTask?.cancel()
        autoListenTask?.cancel()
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

    func setOverlayActive(_ active: Bool) {
        overlayVisible = active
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
        autoListenTask?.cancel()
        pendingAutoListenTurnIndex = nil
        awaitingFirstStreamResponse = false
        isGenerating = false
        isUploadingImage = false
        preUploadCompleted = false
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
        autoListenTask?.cancel()
        pendingAutoListenTurnIndex = nil
        errorBanner = nil
        messages = []
        pendingUserThumbnails = [:]
        pendingUserTexts = [:]
        optimisticTurnCount = 0
        awaitingFirstStreamResponse = false
        isGenerating = false
        conversationURL = nil
        pendingImage = image
        pendingImageThumbnail = image.flatMap { Self.makeThumbnail(from: $0.data) }
        preUploadCompleted = false
        isUploadingImage = image != nil
        queuedPreUploadImage = image
        hasLoadedOnce = true
        isReady = false
        newChatNavigation = webView.load(URLRequest(url: home))
    }

    func attachImage(_ image: ComposerImage) {
        warmUpIfNeeded()
        errorBanner = nil
        pendingImage = image
        pendingImageThumbnail = Self.makeThumbnail(from: image.data)
        preUploadCompleted = false
        isUploadingImage = true
        preUploadTask?.cancel()

        // Queue upload if the hidden Gemini page is still loading; didFinish will execute it
        if webView.isLoading || !isReady {
            queuedPreUploadImage = image
            return
        }
        queuedPreUploadImage = nil
        preUploadTask = Task { [weak self] in
            guard let self else { return }
            await self.uploadImageToComposer(image)
        }
    }

    func clearPendingImage() {
        preUploadTask?.cancel()
        queuedPreUploadImage = nil
        pendingImage = nil
        pendingImageThumbnail = nil
        preUploadCompleted = false
        isUploadingImage = false
        Task { [weak self] in
            _ = try? await self?.callBridge("clear-attachment")
        }
    }

    func send(prompt rawText: String, autoSpeakReply: Bool = false) {
        guard !isGenerating, !isApplyingPromptEdit else { return }
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        let imageToSend = pendingImage
        let thumbnailToSend = pendingImageThumbnail
        let alreadyUploaded = preUploadCompleted
        guard !text.isEmpty || imageToSend != nil else { return }

        stopListening()
        autoListenTask?.cancel()
        warmUpIfNeeded()
        errorBanner = nil

        let userIndex = messages.filter { $0.role == .user }.count
        pendingAutoListenTurnIndex = autoSpeakReply ? userIndex : nil
        if !text.isEmpty {
            pendingUserTexts[userIndex] = text
        }
        if let thumbnailToSend {
            pendingUserThumbnails[userIndex] = thumbnailToSend
        }

        let optimisticUser = OverlayMessage(
            id: "optimistic-u-\(userIndex)",
            turnIndex: userIndex,
            role: .user,
            text: text,
            thumbnail: thumbnailToSend,
            hasAttachment: imageToSend != nil,
            isStreaming: false,
            isThinking: false
        )
        let optimisticAssistant = OverlayMessage(
            id: "optimistic-a-\(userIndex)",
            turnIndex: userIndex,
            role: .assistant,
            text: "",
            thumbnail: nil,
            hasAttachment: false,
            isStreaming: true,
            isThinking: true
        )

        optimisticTurnCount = messages.count
        awaitingFirstStreamResponse = true
        messages.append(optimisticUser)
        messages.append(optimisticAssistant)
        isGenerating = true
        pendingImage = nil
        pendingImageThumbnail = nil
        preUploadCompleted = false
        isUploadingImage = false
        queuedPreUploadImage = nil

        sendTask?.cancel()
        sendTask = Task { [weak self] in
            guard let self else { return }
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
                var payload: [String: Any] = ["text": text]
                if let imageToSend {
                    if alreadyUploaded {
                        payload["hasPreUploadedImage"] = true
                    } else {
                        payload["image"] = await imageToSend.bridgePayloadAsync()
                    }
                }
                guard !Task.isCancelled else { return }
                let result = try await self.callBridge("send", payload: payload)
                guard !Task.isCancelled else { return }
                if result == "sign-in-required" {
                    self.rollbackOptimisticTurn(userIndex: userIndex, restoredImage: imageToSend)
                    self.signedOut = true
                    self.errorBanner = "Sign in to Gemini in the main window to send messages."
                } else if !result.isEmpty {
                    self.rollbackOptimisticTurn(userIndex: userIndex, restoredImage: imageToSend)
                    self.errorBanner = result
                }
            } catch {
                guard !Task.isCancelled else { return }
                self.rollbackOptimisticTurn(userIndex: userIndex, restoredImage: imageToSend)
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
        autoListenTask?.cancel()
        pendingAutoListenTurnIndex = nil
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

    private func rollbackOptimisticTurn(userIndex: Int, restoredImage: ComposerImage?) {
        if awaitingFirstStreamResponse, messages.count >= optimisticTurnCount {
            messages = Array(messages.prefix(optimisticTurnCount))
        }
        pendingUserTexts.removeValue(forKey: userIndex)
        pendingUserThumbnails.removeValue(forKey: userIndex)
        pendingAutoListenTurnIndex = nil
        awaitingFirstStreamResponse = false
        isGenerating = false
        if let restoredImage, pendingImage == nil {
            pendingImage = restoredImage
            pendingImageThumbnail = Self.makeThumbnail(from: restoredImage.data)
        }
    }

    func stopGenerating() {
        sendTask?.cancel()
        autoListenTask?.cancel()
        pendingAutoListenTurnIndex = nil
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
        let hadPriorPlayback = speakingMessageID != nil || isLoadingSpeech || domReportsTTSPlaying
        listenMonitorTask?.cancel()
        listenMonitorTask = nil
        speakingMessageID = message.id
        isLoadingSpeech = true
        domReportsTTSPlaying = false

        let targetID = message.id
        let turnIndex = message.turnIndex

        listenMonitorTask = Task { [weak self] in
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

            // Monitor WKWebView media playback state + DOM TTS state so UI updates cleanly when audio starts & ends
            var sawPlaying = false
            let loadDeadline = ContinuousClock.now + .seconds(12)
            while !Task.isCancelled, self.speakingMessageID == targetID {
                try? await Task.sleep(for: .milliseconds(350))
                guard !Task.isCancelled, self.speakingMessageID == targetID else { return }
                let playbackState = await self.webView.requestMediaPlaybackState()
                guard !Task.isCancelled, self.speakingMessageID == targetID else { return }
                let playingNow = (playbackState == .playing) || self.domReportsTTSPlaying
                if playingNow {
                    sawPlaying = true
                    if self.isLoadingSpeech {
                        self.isLoadingSpeech = false
                    }
                } else if sawPlaying {
                    self.speakingMessageID = nil
                    self.isLoadingSpeech = false
                    self.syncBridgeIdleState()
                    return
                } else if ContinuousClock.now >= loadDeadline {
                    self.speakingMessageID = nil
                    self.isLoadingSpeech = false
                    self.errorBanner = "Gemini didn’t start playback. Try Listen again."
                    self.syncBridgeIdleState()
                    return
                }
            }
        }
    }

    func stopListening() {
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

    private func uploadImageToComposer(_ image: ComposerImage) async {
        do {
            let payload = await image.bridgePayloadAsync()
            guard !Task.isCancelled else { return }
            let result = try await callBridge("attach", payload: payload)
            guard !Task.isCancelled else { return }
            isUploadingImage = false
            if result == "sign-in-required" {
                signedOut = true
                errorBanner = "Sign in to Gemini in the main window to attach screenshots."
            } else if !result.isEmpty {
                errorBanner = result
            } else {
                preUploadCompleted = true
            }
        } catch {
            guard !Task.isCancelled else { return }
            isUploadingImage = false
            errorBanner = "Image upload failed: \(error.localizedDescription)"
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

    private static func makeThumbnail(from data: Data) -> NSImage? {
        guard let image = NSImage(data: data) else { return nil }
        return image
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
                thumbnail: nil,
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
                    copy.thumbnail = thumb
                }
                userCounter += 1
            }
            return copy
        }

        // Reconcile optimistic user turn + thinking indicator while Gemini creates the new DOM turn
        if awaitingFirstStreamResponse {
            if enriched.count > optimisticTurnCount {
                awaitingFirstStreamResponse = false
                if enriched.last?.role == .user {
                    enriched.append(OverlayMessage(
                        id: "pending-thinking-\(enriched.count)",
                        turnIndex: enriched.last?.turnIndex ?? 0,
                        role: .assistant,
                        text: "",
                        thumbnail: nil,
                        hasAttachment: false,
                        isStreaming: true,
                        isThinking: true
                    ))
                }
                if messages != enriched { messages = enriched }
                let stillBusy = generating || (enriched.last?.isThinking == true)
                if isGenerating != stillBusy { isGenerating = stillBusy }
                maybeTriggerAutoListen(generating: stillBusy)
            } else {
                if !isGenerating { isGenerating = true }
            }
            return
        }

        if !enriched.isEmpty {
            if generating && enriched.last?.role == .user {
                enriched.append(OverlayMessage(
                    id: "pending-thinking-\(enriched.count)",
                    turnIndex: enriched.last?.turnIndex ?? 0,
                    role: .assistant,
                    text: "",
                    thumbnail: nil,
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
        maybeTriggerAutoListen(generating: generating)
    }

    private func maybeTriggerAutoListen(generating: Bool) {
        guard let expectedTurn = pendingAutoListenTurnIndex,
              !generating,
              let reply = messages.last(where: {
                  $0.role == .assistant && $0.turnIndex == expectedTurn && !$0.isStreaming && !$0.isThinking && !$0.text.isEmpty
              }) else {
            return
        }
        pendingAutoListenTurnIndex = nil
        autoListenTask?.cancel()
        autoListenTask = Task { [weak self] in
            // Brief settle so Gemini finishes mounting the reply's 3-dot action footer
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            self?.startListening(for: reply)
        }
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
                queuedPreUploadImage = nil
            }
            return
        }

        if let image = queuedPreUploadImage {
            queuedPreUploadImage = nil
            preUploadTask?.cancel()
            preUploadTask = Task { [weak self] in
                guard let self else { return }
                await self.uploadImageToComposer(image)
            }
        }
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
        queuedPreUploadImage = nil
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
