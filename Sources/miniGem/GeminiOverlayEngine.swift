import AppKit
import Foundation
import WebKit

struct OverlayMessage: Identifiable, Equatable {
    enum Role: String, Equatable {
        case user
        case assistant
    }

    let id: String
    let role: Role
    var text: String
    var imageData: Data?
    var hasAttachment: Bool
    var isStreaming: Bool
    var isThinking: Bool
}

@MainActor
final class GeminiOverlayEngine: NSObject, ObservableObject, WKNavigationDelegate, WKScriptMessageHandler {
    @Published private(set) var messages: [OverlayMessage] = []
    @Published private(set) var isReady = false
    @Published private(set) var isGenerating = false
    @Published private(set) var signedOut = false
    @Published private(set) var modelName = ""
    @Published private(set) var conversationURL: URL?
    @Published private(set) var pendingImage: ComposerImage?
    @Published private(set) var isUploadingImage = false
    @Published var errorBanner: String?

    private let home = URL(string: "https://gemini.google.com/app")!
    private let world = WKContentWorld.world(name: "miniGemOverlay")
    private let webView: WKWebView
    private let hostWindow: NSWindow

    private var hasLoadedOnce = false
    private var preUploadTask: Task<Void, Never>?
    private var sendTask: Task<Void, Never>?
    private var queuedPreUploadImage: ComposerImage?
    private var pendingUserThumbnails: [Int: Data] = [:]
    private var pendingUserTexts: [Int: String] = [:]
    private var optimisticTurnCount = 0
    private var optimisticUserTurn: OverlayMessage?
    private var awaitingFirstStreamResponse = false

    override init() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.applicationNameForUserAgent = "Version/18.4 Safari/605.1.15"
        config.mediaTypesRequiringUserActionForPlayback = .all
        webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 1024, height: 800), configuration: config)

        // Keep the backing WKWebView inside an invisible offscreen window so WebKit never throttles
        // Angular hydration, layout rects, file inputs, or streaming mutations.
        hostWindow = NSWindow(
            contentRect: NSRect(x: -16000, y: -16000, width: 1024, height: 800),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        hostWindow.isOpaque = false
        hostWindow.alphaValue = 0
        hostWindow.ignoresMouseEvents = true
        hostWindow.hasShadow = false
        hostWindow.isReleasedWhenClosed = false
        hostWindow.collectionBehavior = [.ignoresCycle, .stationary]
        hostWindow.contentView = webView
        hostWindow.orderBack(nil)

        super.init()

        if let url = Bundle.main.url(forResource: "overlay-bridge", withExtension: "js"),
           let source = try? String(contentsOf: url, encoding: .utf8) {
            config.userContentController.addUserScript(
                WKUserScript(source: source, injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: world)
            )
        }
        config.userContentController.add(self, contentWorld: world, name: "overlayState")
        webView.navigationDelegate = self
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

    func warmUpIfNeeded() {
        guard !hasLoadedOnce else { return }
        hasLoadedOnce = true
        webView.load(URLRequest(url: home))
    }

    func reloadSession() {
        hasLoadedOnce = true
        errorBanner = nil
        webView.load(URLRequest(url: conversationURL ?? home))
    }

    func startNewChat(with image: ComposerImage? = nil) {
        preUploadTask?.cancel()
        sendTask?.cancel()
        errorBanner = nil
        messages = []
        pendingUserThumbnails = [:]
        pendingUserTexts = [:]
        optimisticTurnCount = 0
        optimisticUserTurn = nil
        awaitingFirstStreamResponse = false
        isGenerating = false
        conversationURL = nil
        pendingImage = image
        isUploadingImage = image != nil
        queuedPreUploadImage = image
        hasLoadedOnce = true
        webView.load(URLRequest(url: home))
    }

    func attachImage(_ image: ComposerImage) {
        warmUpIfNeeded()
        errorBanner = nil
        pendingImage = image
        isUploadingImage = true
        queuedPreUploadImage = nil
        preUploadTask?.cancel()
        preUploadTask = Task { [weak self] in
            guard let self else { return }
            await self.uploadImageToComposer(image)
        }
    }

    func clearPendingImage() {
        preUploadTask?.cancel()
        queuedPreUploadImage = nil
        pendingImage = nil
        isUploadingImage = false
        Task { [weak self] in
            _ = try? await self?.callBridge("clear-attachment")
        }
    }

    func send(prompt rawText: String) {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        let imageToSend = pendingImage
        guard !text.isEmpty || imageToSend != nil else { return }
        warmUpIfNeeded()
        errorBanner = nil

        let userIndex = messages.filter { $0.role == .user }.count
        if !text.isEmpty {
            pendingUserTexts[userIndex] = text
        }
        if let imageData = imageToSend?.data {
            pendingUserThumbnails[userIndex] = imageData
        }

        let optimisticUser = OverlayMessage(
            id: "optimistic-u-\(userIndex)",
            role: .user,
            text: text,
            imageData: imageToSend?.data,
            hasAttachment: imageToSend != nil,
            isStreaming: false,
            isThinking: false
        )
        let optimisticAssistant = OverlayMessage(
            id: "optimistic-a-\(userIndex)",
            role: .assistant,
            text: "",
            imageData: nil,
            hasAttachment: false,
            isStreaming: true,
            isThinking: true
        )

        optimisticTurnCount = messages.count
        optimisticUserTurn = optimisticUser
        awaitingFirstStreamResponse = true
        messages.append(optimisticUser)
        messages.append(optimisticAssistant)
        isGenerating = true
        pendingImage = nil
        isUploadingImage = false
        queuedPreUploadImage = nil

        sendTask?.cancel()
        sendTask = Task { [weak self] in
            guard let self else { return }
            do {
                var payload: [String: Any] = ["text": text]
                if let imageToSend {
                    payload["image"] = [
                        "base64": imageToSend.data.base64EncodedString(),
                        "name": imageToSend.name,
                        "mimeType": imageToSend.mimeType,
                    ]
                }
                let result = try await self.callBridge("send", payload: payload)
                guard !Task.isCancelled else { return }
                if result == "sign-in-required" {
                    self.signedOut = true
                    self.isGenerating = false
                    self.awaitingFirstStreamResponse = false
                    self.optimisticUserTurn = nil
                    self.errorBanner = "Sign in to Gemini in the main window to send messages."
                } else if !result.isEmpty {
                    self.isGenerating = false
                    self.awaitingFirstStreamResponse = false
                    self.optimisticUserTurn = nil
                    self.errorBanner = result
                }
            } catch {
                guard !Task.isCancelled else { return }
                self.isGenerating = false
                self.awaitingFirstStreamResponse = false
                self.optimisticUserTurn = nil
                self.errorBanner = "Couldn’t reach Gemini: \(error.localizedDescription)"
            }
        }
    }

    func stopGenerating() {
        sendTask?.cancel()
        awaitingFirstStreamResponse = false
        isGenerating = false
        Task { [weak self] in
            _ = try? await self?.callBridge("stop")
        }
    }

    private func uploadImageToComposer(_ image: ComposerImage) async {
        do {
            let result = try await callBridge("attach", payload: [
                "base64": image.data.base64EncodedString(),
                "name": image.name,
                "mimeType": image.mimeType,
            ])
            guard !Task.isCancelled else { return }
            isUploadingImage = false
            if result == "sign-in-required" {
                signedOut = true
                errorBanner = "Sign in to Gemini in the main window to attach screenshots."
            } else if !result.isEmpty {
                errorBanner = result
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
            "return await globalThis.miniGemOverlay(action, payload)",
            arguments: arguments,
            in: nil,
            contentWorld: world
        ) as? String ?? ""
    }

    // MARK: - WKScriptMessageHandler

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "overlayState", let dict = message.body as? [String: Any] else { return }
        let urlString = dict["url"] as? String ?? ""
        let isNewChat = dict["isNewChat"] as? Bool ?? true
        let signedOut = dict["signedOut"] as? Bool ?? false
        let ready = dict["ready"] as? Bool ?? false
        let generating = dict["isGenerating"] as? Bool ?? false
        let modelName = dict["modelName"] as? String ?? ""
        let rawTurns = dict["turns"] as? [[String: Any]] ?? []

        var parsed: [OverlayMessage] = []
        parsed.reserveCapacity(rawTurns.count)
        for t in rawTurns {
            let id = t["id"] as? String ?? UUID().uuidString
            let role: OverlayMessage.Role = (t["role"] as? String) == "user" ? .user : .assistant
            let text = t["text"] as? String ?? ""
            let hasAttachment = t["hasAttachment"] as? Bool ?? false
            let isStreaming = t["isStreaming"] as? Bool ?? false
            let isThinking = t["isThinking"] as? Bool ?? false
            parsed.append(OverlayMessage(
                id: id,
                role: role,
                text: text,
                imageData: nil,
                hasAttachment: hasAttachment,
                isStreaming: isStreaming,
                isThinking: isThinking
            ))
        }

        applyBridgeState(
            urlString: urlString,
            isNewChat: isNewChat,
            signedOut: signedOut,
            ready: ready,
            generating: generating,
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
        modelName: String,
        domTurns: [OverlayMessage]
    ) {
        self.signedOut = signedOut
        self.isReady = ready
        if !modelName.isEmpty { self.modelName = modelName }
        if !isNewChat, let url = URL(string: urlString), url.host == home.host {
            self.conversationURL = url
        }

        // Attach local screenshot thumbnails & fallback prompt text onto matching user turns
        var userCounter = 0
        var enriched = domTurns.map { msg -> OverlayMessage in
            var copy = msg
            if copy.role == .user {
                if copy.text.isEmpty, let savedText = pendingUserTexts[userCounter] {
                    copy.text = savedText
                }
                if let thumb = pendingUserThumbnails[userCounter] {
                    copy.imageData = thumb
                }
                userCounter += 1
            }
            return copy
        }

        // Reconcile optimistic user turn + thinking indicator while Gemini creates the new DOM turn
        if awaitingFirstStreamResponse {
            if enriched.count > optimisticTurnCount {
                awaitingFirstStreamResponse = false
                optimisticUserTurn = nil
                // If DOM shows the user turn but Gemini hasn't inserted the model-response yet, keep a thinking bubble
                if enriched.last?.role == .user {
                    enriched.append(OverlayMessage(
                        id: "pending-thinking-\(enriched.count)",
                        role: .assistant,
                        text: "",
                        imageData: nil,
                        hasAttachment: false,
                        isStreaming: true,
                        isThinking: true
                    ))
                }
                messages = enriched
                isGenerating = generating || (enriched.last?.isThinking == true)
            } else {
                // Keep optimistic bubbles visible until Gemini commits the user turn to DOM
                isGenerating = true
            }
            return
        }

        if !enriched.isEmpty {
            if generating && enriched.last?.role == .user {
                enriched.append(OverlayMessage(
                    id: "pending-thinking-\(enriched.count)",
                    role: .assistant,
                    text: "",
                    imageData: nil,
                    hasAttachment: false,
                    isStreaming: true,
                    isThinking: true
                ))
            }
            messages = enriched
        }
        isGenerating = generating
    }

    // MARK: - WKNavigationDelegate

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if let image = queuedPreUploadImage {
            queuedPreUploadImage = nil
            preUploadTask?.cancel()
            preUploadTask = Task { [weak self] in
                guard let self else { return }
                await self.uploadImageToComposer(image)
            }
        }
        Task { [weak self] in
            _ = try? await self?.callBridge("snapshot")
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard navigationAction.targetFrame?.isMainFrame != false, let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }
        if url.scheme == "https", ["gemini.google.com", "accounts.google.com", "consent.google.com"].contains(url.host) {
            decisionHandler(.allow)
        } else {
            decisionHandler(.cancel)
        }
    }
}
