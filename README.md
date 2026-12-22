# miniGem

A lightweight, native macOS wrapper for Google Gemini with a Liquid Glass floating quick assistant overlay, native voice input & official Listen playback, instant screenshot capture, and built-in Gemini Refined enhancements.

## Highlights

- **Native macOS Quick Assistant Overlay (`⌥Space`)** — Floating Liquid Glass panel across all Spaces (without stealing focus from or raising the main window) with magnetic horizontal center snapping and Force Touch trackpad haptics.
- **Full Follow-Up Threads** — Reopen within two minutes to resume. After more than two minutes hidden, the overlay starts a new chat. Continue a thread in the full window with **Open in Gemini (`⌘O`)**.
- **Voice Input & Official Listen** — `⌥Space` starts dictation immediately. Type or press Escape to stop dictation and keep your draft. Press Escape again to dismiss. Voice prompts play replies automatically using Gemini’s Listen voice.
- **Screenshots and files** — Capture an area (`⇧⌘2`) or the active application window (`⇧⌘3`). Keep the overlay open to add more captures to the same prompt, or paste (`⌘V`) or drop multiple files. Hover over a thumbnail for its name; use its × to remove it.
- **Refined Main Window** — Resizable sidebar with native macOS sidebar material, unified Notebooks/All scrolling with overlay scrollbar, clean code themes, and synced System / Light / Dark appearance.
- **Compact Main Window** — The main window keeps Gemini’s desktop layout until it reaches 720 points wide, then switches to a centered composer and a sidebar drawer.
- **Native macOS Settings (`⌘,`)** — Configure default model & thinking level (with optional separate overrides for Quick Overlay), appearance/typography/Liquid Glass toggles, and custom keyboard shortcuts.

## Installation (Apple Silicon / ARM64)

1. Download `miniGem-v*-arm64.dmg` (or `.zip`) from [Releases](https://github.com/kvn1351/miniGem/releases).
2. Drag `miniGem.app` into `/Applications`.
3. On first launch, if macOS Gatekeeper warns about an ad-hoc signed app, open via **Right-Click → Open** or remove the quarantine attribute:
   ```bash
   xattr -dr com.apple.quarantine /Applications/miniGem.app
   ```

## Building from Source

Requires macOS 26 SDK (Apple Silicon) and Swift toolchain:

```bash
make install
```
