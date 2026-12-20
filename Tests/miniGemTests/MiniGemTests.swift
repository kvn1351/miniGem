import AppKit
import Carbon.HIToolbox
import Foundation
import Testing
@testable import miniGem

@Suite("GeminiPolicy")
struct GeminiPolicyTests {
    @Test("Allows legitimate internal Google hosts and country TLDs")
    func allowedInternalHosts() {
        #expect(GeminiPolicy.isAllowedInternalHost("gemini.google.com"))
        #expect(GeminiPolicy.isAllowedInternalHost("GEMINI.GOOGLE.COM"))
        #expect(GeminiPolicy.isAllowedInternalHost("accounts.google.com"))
        #expect(GeminiPolicy.isAllowedInternalHost("accounts.google.de"))
        #expect(GeminiPolicy.isAllowedInternalHost("accounts.google.co.uk"))
        #expect(GeminiPolicy.isAllowedInternalHost("accounts.google.com.au"))
        #expect(GeminiPolicy.isAllowedInternalHost("consent.google.ch"))
        #expect(GeminiPolicy.isAllowedInternalHost("accounts.youtube.com"))
    }

    @Test("Rejects spoofed prefix hosts and unrelated domains")
    func rejectsSpoofedInternalHosts() {
        #expect(!GeminiPolicy.isAllowedInternalHost("accounts.google.evil.com"))
        #expect(!GeminiPolicy.isAllowedInternalHost("consent.google.attacker.org"))
        #expect(!GeminiPolicy.isAllowedInternalHost("evilgemini.google.com"))
        #expect(!GeminiPolicy.isAllowedInternalHost("example.com"))
    }

    @Test("Validates Google auth URLs with scheme and strict host matching")
    func googleAuthURLValidation() {
        #expect(GeminiPolicy.isGoogleAuthURL(URL(string: "https://accounts.google.com/ServiceLogin")!))
        #expect(GeminiPolicy.isGoogleAuthURL(URL(string: "https://www.google.co.uk/accounts/Login")!))
        #expect(GeminiPolicy.isGoogleAuthURL(URL(string: "https://www.google.com/sorry/index")!))
        #expect(!GeminiPolicy.isGoogleAuthURL(URL(string: "http://accounts.google.com/ServiceLogin")!))
        #expect(!GeminiPolicy.isGoogleAuthURL(URL(string: "https://www.google.evil.com/accounts/Login")!))
        #expect(!GeminiPolicy.isGoogleAuthURL(URL(string: "https://www.google.com/search?q=test")!))
    }

    @Test("Validates allowed image proxy hosts strictly")
    func allowedImageHosts() {
        #expect(GeminiPolicy.isAllowedImageHost("lh3.googleusercontent.com"))
        #expect(GeminiPolicy.isAllowedImageHost("googleusercontent.com"))
        #expect(GeminiPolicy.isAllowedImageHost("encrypted-tbn0.gstatic.com"))
        #expect(!GeminiPolicy.isAllowedImageHost("evilgoogleusercontent.com"))
        #expect(!GeminiPolicy.isAllowedImageHost("attacker.example"))
    }
}

@Suite("GoogleImageProxy")
struct GoogleImageProxyTests {
    @Test("RFC 6265 path boundary matching prevents prefix leaks")
    func rfc6265PathMatching() {
        #expect(GoogleImageProxy.pathMatchesRFC6265(requestPath: "/", cookiePath: "/"))
        #expect(GoogleImageProxy.pathMatchesRFC6265(requestPath: "/app", cookiePath: "/app"))
        #expect(GoogleImageProxy.pathMatchesRFC6265(requestPath: "/app/123", cookiePath: "/app"))
        #expect(GoogleImageProxy.pathMatchesRFC6265(requestPath: "/app/123", cookiePath: "/app/"))
        #expect(!GoogleImageProxy.pathMatchesRFC6265(requestPath: "/application", cookiePath: "/app"))
        #expect(!GoogleImageProxy.pathMatchesRFC6265(requestPath: "/app2", cookiePath: "/app"))
    }

    @Test("Filters cookies by domain, path, secure flag, and expiry")
    func cookieMatching() {
        let valid = HTTPCookie(properties: [
            .domain: ".googleusercontent.com",
            .path: "/img",
            .name: "SID",
            .value: "ok",
            .secure: "TRUE",
            .expires: Date().addingTimeInterval(3600),
        ])!
        let expired = HTTPCookie(properties: [
            .domain: ".googleusercontent.com",
            .path: "/",
            .name: "OLD",
            .value: "stale",
            .expires: Date().addingTimeInterval(-60),
        ])!
        let wrongPath = HTTPCookie(properties: [
            .domain: ".googleusercontent.com",
            .path: "/other",
            .name: "OTHER",
            .value: "no",
        ])!
        let wrongDomain = HTTPCookie(properties: [
            .domain: "evil.com",
            .path: "/",
            .name: "EVIL",
            .value: "no",
        ])!

        let target = URL(string: "https://lh3.googleusercontent.com/img/photo.png")!
        let matched = GoogleImageProxy.matchingCookies(for: target, from: [valid, expired, wrongPath, wrongDomain])
        #expect(matched.map(\.name) == ["SID"])

        // Secure cookie must not match plain HTTP
        let httpTarget = URL(string: "http://lh3.googleusercontent.com/img/photo.png")!
        #expect(GoogleImageProxy.matchingCookies(for: httpTarget, from: [valid]).isEmpty)
    }

    @Test("Detects MIME type from headers and image magic bytes while rejecting non-images")
    func mimeDetection() {
        let pngBytes = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0])
        let jpegBytes = Data([0xFF, 0xD8, 0xFF, 0xE0, 0, 0, 0, 0, 0, 0, 0, 0])
        let gifBytes = Data("GIF89a000000".utf8)
        let webpBytes = Data("RIFF0000WEBP".utf8)
        let htmlBytes = Data("<html><body>Sign in</body></html>".utf8)

        #expect(GoogleImageProxy.detectImageMimeType(data: pngBytes, headerMime: nil) == "image/png")
        #expect(GoogleImageProxy.detectImageMimeType(data: jpegBytes, headerMime: "application/octet-stream") == "image/jpeg")
        #expect(GoogleImageProxy.detectImageMimeType(data: gifBytes, headerMime: nil) == "image/gif")
        #expect(GoogleImageProxy.detectImageMimeType(data: webpBytes, headerMime: nil) == "image/webp")
        #expect(GoogleImageProxy.detectImageMimeType(data: htmlBytes, headerMime: "text/html") == nil)
        #expect(GoogleImageProxy.detectImageMimeType(data: htmlBytes, headerMime: nil) == nil)
    }
}

@Suite("HotKeyStore")
struct HotKeyStoreTests {
    @Test("Identifies reserved macOS editing/app shortcuts")
    func reservedShortcuts() {
        #expect(KeyCombo(keyCode: UInt32(kVK_ANSI_Q), carbonModifiers: UInt32(cmdKey)).isReservedSystemEditShortcut)
        #expect(KeyCombo(keyCode: UInt32(kVK_ANSI_V), carbonModifiers: UInt32(cmdKey)).isReservedSystemEditShortcut)
        #expect(KeyCombo(keyCode: UInt32(kVK_ANSI_Comma), carbonModifiers: UInt32(cmdKey)).isReservedSystemEditShortcut)
        #expect(!KeyCombo(keyCode: UInt32(kVK_ANSI_V), carbonModifiers: UInt32(cmdKey | shiftKey)).isReservedSystemEditShortcut)
        #expect(!KeyCombo.toggleOverlayDefault.isReservedSystemEditShortcut)
    }

    @Test("Produces valid NSMenuItem key equivalents for function and navigation keys")
    func functionKeyEquivalents() {
        #expect(KeyCombo.menuEquivalent(for: UInt32(kVK_F1)) == String(UnicodeScalar(NSF1FunctionKey)!))
        #expect(KeyCombo.menuEquivalent(for: UInt32(kVK_F12)) == String(UnicodeScalar(NSF12FunctionKey)!))
        #expect(KeyCombo.menuEquivalent(for: UInt32(kVK_Home)) == String(UnicodeScalar(NSHomeFunctionKey)!))
        #expect(KeyCombo.menuEquivalent(for: UInt32(kVK_End)) == String(UnicodeScalar(NSEndFunctionKey)!))
        #expect(KeyCombo.menuEquivalent(for: UInt32(kVK_PageUp)) == String(UnicodeScalar(NSPageUpFunctionKey)!))
        #expect(KeyCombo.menuEquivalent(for: UInt32(kVK_PageDown)) == String(UnicodeScalar(NSPageDownFunctionKey)!))
        #expect(KeyCombo.menuEquivalent(for: UInt32(kVK_ForwardDelete)) == String(UnicodeScalar(NSDeleteFunctionKey)!))
        #expect(KeyCombo.menuEquivalent(for: UInt32(kVK_ANSI_L)) == "l")
    }

    @Test("ShortcutStore deduplicates bindings, supports clearing, and resets cleanly")
    @MainActor
    func shortcutStoreLifecycle() {
        let suiteName = "miniGemTests.shortcuts.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = ShortcutStore(defaults: defaults)
        #expect(store.combo(for: .toggleOverlay) == .toggleOverlayDefault)
        #expect(store.combo(for: .screenshotArea) == .screenshotAreaDefault)

        // Assigning screenshotArea's default combo to toggleOverlay clears screenshotArea
        store.set(.screenshotAreaDefault, for: .toggleOverlay)
        #expect(store.combo(for: .toggleOverlay) == .screenshotAreaDefault)
        #expect(store.combo(for: .screenshotArea) == nil)

        // Clearing an action persists across reload
        let reloaded = ShortcutStore(defaults: defaults)
        #expect(reloaded.combo(for: .toggleOverlay) == .screenshotAreaDefault)
        #expect(reloaded.combo(for: .screenshotArea) == nil)

        reloaded.resetAll()
        #expect(reloaded.combo(for: .toggleOverlay) == .toggleOverlayDefault)
        #expect(reloaded.combo(for: .screenshotArea) == .screenshotAreaDefault)
    }
}

@Suite("MarkdownParser")
struct MarkdownParserTests {
    @Test("Handles CRLF line endings, all divider syntaxes, and nested fences")
    func blockParsingEdgeCases() {
        let md = "# Title\r\n\r\n***\r\n\r\n````markdown\r\n```swift\r\nlet x = 1\r\n```\r\n````\r\n\r\n___"
        let blocks = MarkdownThreadView.parseBlocks(md)
        #expect(blocks.count == 4)

        if case .heading(let level, let title) = blocks[0] {
            #expect(level == 1)
            #expect(title == "Title")
        } else {
            Issue.record("Expected heading")
        }

        if case .divider = blocks[1] {} else { Issue.record("Expected divider for ***") }

        if case .code(let lang, let body) = blocks[2] {
            #expect(lang == "markdown")
            #expect(body.contains("```swift"))
            #expect(body.contains("let x = 1"))
        } else {
            Issue.record("Expected 4-backtick fenced code block")
        }

        if case .divider = blocks[3] {} else { Issue.record("Expected divider for ___") }
    }

    @Test("Parses tables with escaped pipes, relaxed separators, and uneven column counts")
    func tableParsing() {
        let md = """
        | Model | Notes |
        |---|---|
        | **Gemini** | a \\| b |
        | Short |
        | Extra | Col2 | Col3 |
        """
        let blocks = MarkdownThreadView.parseBlocks(md)
        #expect(blocks.count == 1)
        if case .table(let headers, let rows) = blocks[0] {
            #expect(headers == ["Model", "Notes", ""])
            #expect(rows.count == 3)
            #expect(rows[0] == ["**Gemini**", "a | b", ""])
            #expect(rows[1] == ["Short", "", ""])
            #expect(rows[2] == ["Extra", "Col2", "Col3"])
        } else {
            Issue.record("Expected table block")
        }
    }

    @Test("Parses nested blockquotes and tab/plus lists")
    func quotesAndLists() {
        let md = """
        > - item one
        > - item two

        + alpha
        \t+ beta
        """
        let blocks = MarkdownThreadView.parseBlocks(md)
        #expect(blocks.count == 2)
        if case .quote(let inner) = blocks[0] {
            #expect(inner.count == 1)
            if case .list(let items) = inner[0] {
                #expect(items.count == 2)
            } else {
                Issue.record("Expected list inside blockquote")
            }
        } else {
            Issue.record("Expected blockquote")
        }

        if case .list(let items) = blocks[1] {
            #expect(items.count == 2)
            #expect(items[0].indent == 0 && items[0].text == "alpha")
            #expect(items[1].indent == 1 && items[1].text == "beta")
        } else {
            Issue.record("Expected list block")
        }
    }

    @Test("Parses inline links, code-wrapped links, balanced-paren URLs, and keeps code spans unlinked")
    func inlineParsing() {
        let (wikiAttr, wikiHasLink) = MarkdownThreadView.parseInlineAttributed(
            "See `[Swift](https://en.wikipedia.org/wiki/Swift_(programming_language))`"
        )
        #expect(wikiHasLink)
        let wikiURLs = wikiAttr.runs.compactMap(\.link)
        #expect(wikiURLs.first?.absoluteString == "https://en.wikipedia.org/wiki/Swift_(programming_language)")

        let (bareAttr, bareHasLink) = MarkdownThreadView.parseInlineAttributed(
            "Visit https://example.com/docs and keep `foo https://ignored.test bar` literal"
        )
        #expect(bareHasLink)
        let bareURLs = bareAttr.runs.compactMap(\.link).map(\.absoluteString)
        #expect(bareURLs == ["https://example.com/docs"])
    }
}
