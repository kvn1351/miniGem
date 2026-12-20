import Foundation
import WebKit

/// Pooled, redirect-validated image proxy for Google-hosted images blocked by WebKit cross-site cookie ITP.
final class GoogleImageProxy: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    struct ResolvedImage: Sendable {
        let mimeType: String
        let base64: String
    }

    private static let maxResponseBytes = 15 * 1024 * 1024 // 15 MB

    private let lock = NSLock()
    private var cachedCookies: [HTTPCookie] = []
    private var cookiesFetchedAt: Date = .distantPast
    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        config.timeoutIntervalForRequest = 20
        config.httpMaximumConnectionsPerHost = 6
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()

    deinit {
        session.invalidateAndCancel()
    }

    @MainActor
    func fetchImage(url: URL, cookieStore: WKHTTPCookieStore) async -> ResolvedImage? {
        guard url.scheme?.lowercased() == "https",
              let host = url.host,
              GeminiPolicy.isAllowedImageHost(host) else {
            return nil
        }

        // Cache WKHTTPCookieStore snapshot briefly (5s) so bursts of broken images don't hammer WebKit IPC
        let cookies: [HTTPCookie]
        let now = Date()
        if let fresh = readFreshCookies(now: now) {
            cookies = fresh
        } else {
            let fetched = await cookieStore.allCookies()
            storeCookies(fetched, at: now)
            cookies = fetched
        }

        return await performDownload(url: url, cookies: cookies)
    }

    private func readFreshCookies(now: Date) -> [HTTPCookie]? {
        lock.lock()
        defer { lock.unlock() }
        if !cachedCookies.isEmpty && now.timeIntervalSince(cookiesFetchedAt) < 5.0 {
            return cachedCookies
        }
        return nil
    }

    private func storeCookies(_ cookies: [HTTPCookie], at date: Date) {
        lock.lock()
        cachedCookies = cookies
        cookiesFetchedAt = date
        lock.unlock()
    }

    private func currentCookies() -> [HTTPCookie] {
        lock.lock()
        defer { lock.unlock() }
        return cachedCookies
    }

    private func performDownload(url: URL, cookies: [HTTPCookie]) async -> ResolvedImage? {
        var request = URLRequest(url: url)
        let matching = Self.matchingCookies(for: url, from: cookies)
        for (k, v) in HTTPCookie.requestHeaderFields(with: matching) {
            request.setValue(v, forHTTPHeaderField: k)
        }
        request.setValue(GeminiPolicy.fullSafariUserAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("https://gemini.google.com/", forHTTPHeaderField: "Referer")
        request.setValue("image/avif,image/webp,image/png,image/jpeg,image/gif,image/*,*/*;q=0.8", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse,
                  (200..<300).contains(http.statusCode),
                  !data.isEmpty,
                  data.count <= Self.maxResponseBytes,
                  let finalURL = http.url,
                  finalURL.scheme?.lowercased() == "https",
                  let finalHost = finalURL.host,
                  GeminiPolicy.isAllowedImageHost(finalHost),
                  let mime = Self.detectImageMimeType(data: data, headerMime: http.mimeType) else {
                return nil
            }
            // Base64-encode off the main actor
            return ResolvedImage(mimeType: mime, base64: data.base64EncodedString())
        } catch {
            return nil
        }
    }

    // Re-validate scheme and allowed Google image host on EVERY redirect hop!
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        guard let nextURL = request.url,
              nextURL.scheme?.lowercased() == "https",
              let host = nextURL.host,
              GeminiPolicy.isAllowedImageHost(host) else {
            completionHandler(nil)
            return
        }
        var redirected = request
        let matching = Self.matchingCookies(for: nextURL, from: currentCookies())
        for (k, v) in HTTPCookie.requestHeaderFields(with: matching) {
            redirected.setValue(v, forHTTPHeaderField: k)
        }
        redirected.setValue(GeminiPolicy.fullSafariUserAgent, forHTTPHeaderField: "User-Agent")
        completionHandler(redirected)
    }

    static func matchingCookies(for url: URL, from cookies: [HTTPCookie]) -> [HTTPCookie] {
        guard let host = url.host?.lowercased() else { return [] }
        let path = url.path.isEmpty ? "/" : url.path
        let isHTTPS = url.scheme?.lowercased() == "https"
        let now = Date()
        return cookies.filter { cookie in
            if cookie.isSecure && !isHTTPS { return false }
            if let expires = cookie.expiresDate, expires < now { return false }
            let domain = cookie.domain.lowercased()
            let domainMatches: Bool
            if domain.hasPrefix(".") {
                let suffix = String(domain.dropFirst())
                domainMatches = (host == suffix || host.hasSuffix(domain))
            } else {
                domainMatches = (host == domain)
            }
            guard domainMatches else { return false }
            return pathMatchesRFC6265(requestPath: path, cookiePath: cookie.path)
        }
    }

    static func pathMatchesRFC6265(requestPath: String, cookiePath: String) -> Bool {
        if requestPath == cookiePath { return true }
        if cookiePath == "/" { return true }
        guard requestPath.hasPrefix(cookiePath) else { return false }
        if cookiePath.hasSuffix("/") { return true }
        let idx = requestPath.index(requestPath.startIndex, offsetBy: cookiePath.count)
        return requestPath[idx] == "/"
    }

    static func detectImageMimeType(data: Data, headerMime: String?) -> String? {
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
}
