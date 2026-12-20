# AGENTS.md

## Releases, Versioning, and Pushing

- **Only create new versions/releases and push them to GitHub when explicitly requested by the user.**
- Do **not** bump `CFBundleShortVersionString` / `CFBundleVersion` in `Resources/Info.plist`, create git tags (`v*`), push commits or tags to `origin`, or trigger GitHub Releases automatically after making local changes.
- Local git commits and local builds (`make install`) are fine during iterative development, unless the user says otherwise.

## Project Notes

- **Build & Install**: Run `make install` to build the release binary, bundle `miniGem.app`, sign it with the local `miniGem Development` certificate (when present in Keychain) to preserve macOS TCC permissions, and install to `/Applications/miniGem.app`.
- **SwiftUI / CommandLineTools**: Avoid `@State` in SwiftUI views when building with Swift CommandLineTools without full Xcode (`SwiftUIMacros.StateMacro` plugin is unavailable); use `ObservableObject` with `@Published` (`@StateObject` / `@ObservedObject`) instead.
- **JavaScript scripts**: Validate edits to `Resources/bridge.js`, `Resources/content.js`, and `Resources/overlay-bridge.js` with `node --check` before building.
