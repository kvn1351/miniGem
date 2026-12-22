# Working on miniGem

miniGem is a SwiftPM macOS app, not a browser extension. AppKit owns the windows and shortcuts, SwiftUI renders the quick assistant, and two WKWebViews drive the real Gemini website. Keep the app lightweight, especially while the overlay is hidden.

## Protect the user's session

- Assume the Mac is in use. Test offscreen first. Don't steal focus, send global keystrokes, change the clipboard, take desktop screenshots, open the mic, play audible audio, or trigger permission prompts for routine verification.
- Don't launch a second full app for a test. It can register shortcuts, load the user's session, or interfere with the running copy. Don't send prompts, edit chats, or upload files to a real account without permission. Use synthetic data and local fixtures.
- Never log cookies, tokens, chat contents, or screenshots of unrelated windows. Preserve origin checks, private content worlds, URL allowlists and cookie filtering. Use `WeakScriptMessageHandler` for native callbacks.
- Local builds, installs and commits are fine unless the user says otherwise. Keep unrelated work out of commits. **Only push, tag, publish a release, or bump `CFBundleShortVersionString` / `CFBundleVersion` in `Resources/Info.plist` when explicitly requested.**

## Find the right surface

Swift files are in `Sources/miniGem/`; edit scripts in `Resources/`, never inside a built `.app`.

| Surface | Start here |
| --- | --- |
| Main window, including narrow **compact** mode | `MiniGemApp.swift` → `installWebScripts()` injects `compactWidth` and substitutes `content.js` and `compact.js` into `bridge.js` in the `miniGem` world. `subframe-lightbox.js` also runs in subframes. Don't run `bridge.js` standalone to test the assembled UI. |
| **Mini mode** / Quick Overlay (default ⌥Space) | `QuickOverlayPanel.swift` owns lifecycle and draft; `FloatingAssistantPanel.swift` routes keys; `QuickOverlayView.swift`, `OverlayComposer.swift` and `MarkdownThreadView.swift` render the native UI. The hidden webpage is not the visible transcript. |
| Gemini turns, uploads and Listen | `GeminiOverlayEngine.swift` calls `miniGemOverlay(action, payload)` in `Resources/overlay-bridge.js` in the `miniGemOverlay` world. Snapshots return through `overlayState`. Check Swift and JS together when changing an action, field or turn ID. |
| Dictation vs. playback | `SpeechInputController.swift` handles microphone input and transcription. Listen uses Gemini's web controls, not macOS speech synthesis. Stopping one isn't the same as stopping the other. |
| Shortcuts, screenshots, security | `HotKeys.swift` / `HotKeyStore.swift`, `ScreenshotCoordinator.swift` / `ComposerImage.swift`, `GeminiPolicy.swift` / `GoogleImageProxy.swift`. |

## Build and check

- Use the repo `Makefile` from the project root. `Package.swift` targets macOS 14; the README specifies the macOS 26 SDK. With Command Line Tools alone, avoid SwiftUI `@State` (missing `SwiftUIMacros.StateMacro`); use `ObservableObject`, `@Published`, `@StateObject` and `@ObservedObject` as in existing views.
- After script changes, run `node --check Resources/<changed-file>.js` before building. `make check-js` checks all resource scripts **only if Node is on PATH**. Syntax checks don't exercise DOM behavior.
- `make test` runs JS checks and Swift Testing with the Command Line Tools plugin flags. For a focused run use `swift test --filter MarkdownParserTests` with the plugin flags from `Makefile` if needed. Existing suites in `Tests/miniGemTests/MiniGemTests.swift` cover policy, image proxy, shortcuts and Markdown, not end-to-end overlay behavior.
- `make build` creates and signs `miniGem.app` locally. `make install` also replaces `/Applications/miniGem.app` without restarting it. Prefer the `miniGem Development` identity to preserve TCC permissions; the Makefile falls back to ad-hoc signing. Verify with `codesign --verify --strict /Applications/miniGem.app`. For script changes, `cmp Resources/overlay-bridge.js /Applications/miniGem.app/Contents/Resources/overlay-bridge.js` checks the installed copy (adjust filename).
- **Bare `make` runs `make run`: it kills miniGem and opens the local bundle.** Don't use it for background checks. A running process still needs a quit/reopen to pick up a new binary or injected scripts. Let the user do that unless asked to relaunch.

## Offscreen testing recipe

Use ordinary unit tests for pure logic. For native interaction or WebKit behavior, the following disposable smoke test runs from the repo root without starting `MiniGemEntry`, activating a window, contacting Gemini, or recording audio. It replaces only the entry point in a temporary copy, dispatches Escape to the actual panel, then runs the actual overlay bridge against local HTML. Adapt the **stimulus and assertions** to the bug; don't patch the behavior being tested.

```bash
(
set -eu
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp Sources/miniGem/*.swift "$work/"
sed '/^@main/,$d' Sources/miniGem/MiniGemApp.swift > "$work/MiniGemApp.swift"
cat > "$work/Probe.swift" <<'SWIFT'
import AppKit
import WebKit

@main struct Probe {
    @MainActor static func main() async throws {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let c = QuickOverlayController()
        let panel = Mirror(reflecting: c).children.first { $0.label == "panel" }!.value as! FloatingAssistantPanel
        func escape(_ repeatKey: Bool = false) {
            panel.sendEvent(NSEvent.keyEvent(with: .keyDown, location: .zero,
                modifierFlags: [], timestamp: 0, windowNumber: panel.windowNumber,
                context: nil, characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}",
                isARepeat: repeatKey, keyCode: 53)!)
        }
        c.isPanelVisible = true
        c.draftText = "hello"
        // Cancel synchronously on the main actor BEFORE yielding to the permission task.
        c.speech.toggle(currentText: c.draftText)
        precondition(c.speech.isActive)
        escape()
        precondition(!c.speech.isActive && c.isPanelVisible && c.draftText == "hello")
        escape(true)
        precondition(c.isPanelVisible)
        try await Task.sleep(for: .milliseconds(250)) // allow SwiftUI focus update
        let editor = panel.firstResponder as! NSTextView
        editor.insertText(" world", replacementRange: NSRange(location: 5, length: 0))
        precondition(c.draftText == "hello world")
        escape()
        precondition(!c.isPanelVisible)
        print("PASS: Escape, key repeat, typing, dismissal")

        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        let web = WKWebView(frame: NSRect(x: 0, y: 0, width: 1024, height: 800), configuration: config)
        let html = "<div class='conversation-container'><model-response><message-actions><button aria-label='Listen'>Listen</button></message-actions></model-response></div>"
        web.loadHTMLString(html, baseURL: URL(string: "https://gemini.google.com/app")!)
        let deadline = ContinuousClock.now + .seconds(5)
        while web.isLoading && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(30))
        }
        precondition(!web.isLoading)
        let world = WKContentWorld.world(name: "miniGemOverlay")
        let js = try String(contentsOfFile: "Resources/overlay-bridge.js", encoding: .utf8)
        _ = try await web.callAsyncJavaScript(js, arguments: [:], in: nil, contentWorld: world)
        let result = try await web.callAsyncJavaScript("""
            let clicks = 0;
            document.querySelector('button').onclick = () => clicks++;
            const error = await miniGemOverlay('listen', {turnIndex: 0});
            return !error && clicks === 1;
            """, arguments: [:], in: nil, contentWorld: world)
        precondition(result as? Bool == true)
        print("PASS: bridge clicked the requested Listen control once")
    }
}
SWIFT
swiftc -parse-as-library -target "$(uname -m)-apple-macosx14.0" "$work"/*.swift -o "$work/probe"
"$work/probe"
)
```

### Adapt the probe to the change

- **Safety:** The speech check above tests cancellation during startup, not speech recognition. If changing startup or Escape handling, isolate the permission/capture boundary first. Never yield while real capture is pending. Avoid `show()` / `toggle()` in a background probe: they activate the app and warm a live page. For lifecycle tests, isolate activation and navigation in the disposable copy, not in production code.
- **Layout:** Size the panel, supply synthetic turns, allow a layout pass, then use `panel.contentView`, `layoutSubtreeIfNeeded()`, `bitmapImageRepForCachingDisplay(in:)` and `cacheDisplay(in:to:)`. Inspect the resulting PNG from the temporary directory before cleanup. This captures only the test view. For scrolling, try a very long answer → short follow-up → thinking → first streamed line. Verify the new text is in view, not just that the message count increased.
- **Time and input:** Drive the recorded `ContinuousClock.Instant` in the temporary harness instead of sleeping two minutes. Check 119 seconds, exactly 120, and 121; expiry is **more than** two minutes hidden. Reopening resumes dictation; screenshot entry shouldn't auto-start it. Exercise cancellation while permissions are pending, draft preservation and focus, not just published flags.
- **WebKit:** The fixture's base URL satisfies the origin guard; keep HTML self-contained, with no external assets. The probe loads JS explicitly because a loose `swiftc` binary has no app bundle resources. Use the same content world for injection and calls. For snapshots, register `overlayState` before creating the web view. Test direct and More-menu controls, shadow roots, delayed/replaced footers, earlier vs. latest turns, and cancellation. Don't silently substitute the latest reply for a missing target.
- **Visibility and audio:** Detached WKWebViews may throttle timers. For timing tests, mirror the engine's noninteractive backing window (`alphaValue = 0.001`, `ignoresMouseEvents = true`, `orderBack(nil)`, then `orderOut(nil)`). Measure `document.visibilityState`; alpha alone doesn't guarantee visibility. Use only zero-filled PCM/WAV fixtures. Compare cold and warm starts, `playing`, `currentTime`, `ended`, and native playback state. A silent `AudioContext` can itself report `.playing`. Check Stop during warmup and that the monitor doesn't mistake silence for speech.
- **Report the boundary:** A fixture click proves control selection, not live Gemini availability. Silent audio cannot prove the first spoken word was audible. State what passed, what was simulated, and what still needs a signed-in or audible check. Give the user a short manual check rather than automating their desktop. Remove temporary probes, logs and diagnostic banners before shipping.
