import AppKit
import Foundation
import WebKit

enum GeminiPolicy {
    static let homeURL = URL(string: "https://gemini.google.com/app")!
    // WebKit supplies the platform and engine tokens. Match Safari's browser
    // version in both web views and in the image proxy, including redirects.
    static let safariUserAgentAppName: String = {
        let safari = Bundle(path: "/Applications/Safari.app")
        let installed = safari?.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let fallback = os.majorVersion >= 26 ? "\(os.majorVersion).\(os.minorVersion)" : "18.4"
        let version = installed?.split(separator: ".").prefix(2).joined(separator: ".") ?? fallback
        return "Version/\(version) Safari/605.1.15"
    }()
    static let fullSafariUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) \(safariUserAgentAppName)"

    private static func isGoogleCountryHost(_ host: String, prefix: String) -> Bool {
        guard host.hasPrefix(prefix) else { return false }
        let suffix = String(host.dropFirst(prefix.count))
        guard !suffix.isEmpty else { return false }
        let parts = suffix.split(separator: ".", omittingEmptySubsequences: false)
        // Accept valid Google ccTLDs like "com", "de", "ch", "co.uk", "com.au" — reject arbitrary domains like "evil.com"
        if parts.count == 1 {
            let tld = parts[0]
            return (tld == "com") || (tld.count == 2 && tld.allSatisfy(\.isASCII) && tld.allSatisfy(\.isLetter))
        }
        if parts.count == 2 {
            let sld = parts[0]
            let cc = parts[1]
            return (sld == "co" || sld == "com") && cc.count == 2 && cc.allSatisfy(\.isASCII) && cc.allSatisfy(\.isLetter)
        }
        return false
    }

    static func isAllowedInternalHost(_ host: String) -> Bool {
        let h = host.lowercased()
        if h == "gemini.google.com"
            || h == "accounts.youtube.com"
            || h == "myaccount.google.com"
            || h == "gds.google.com"
            || h == "ogs.google.com"
            || h == "apis.google.com"
            || h == "ssl.gstatic.com" {
            return true
        }
        if isGoogleCountryHost(h, prefix: "accounts.google.") || isGoogleCountryHost(h, prefix: "consent.google.") {
            return true
        }
        return false
    }

    static func isAllowedImageHost(_ host: String) -> Bool {
        let h = host.lowercased()
        return h == "googleusercontent.com"
            || h.hasSuffix(".googleusercontent.com")
            || h == "google.com"
            || h.hasSuffix(".google.com")
            || h.hasSuffix(".gstatic.com")
    }

    static func isGoogleAuthURL(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https", let host = url.host else { return false }
        if isAllowedInternalHost(host) { return true }
        let h = host.lowercased()
        return isGoogleCountryHost(h, prefix: "www.google.") && (
            url.path.hasPrefix("/sorry/") || url.path.hasPrefix("/accounts/") || url.path.hasPrefix("/signin")
        )
    }

    static func loadBundledScript(_ name: String) -> String? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "js") else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }
}

/// Breaks the strong retain cycle created by `WKUserContentController.add(_:contentWorld:name:)`.
@MainActor
final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    private weak var target: (any WKScriptMessageHandler)?

    init(_ target: any WKScriptMessageHandler) {
        self.target = target
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(userContentController, didReceive: message)
    }
}
