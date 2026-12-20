import AppKit
import Carbon.HIToolbox
import SwiftUI

private final class AboutModalWindow: NSWindow {
    override func cancelOperation(_ sender: Any?) {
        close()
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.type == .keyDown {
            let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
            if flags == .command, event.charactersIgnoringModifiers?.lowercased() == "w" {
                close()
                return true
            }
            if event.keyCode == UInt16(kVK_Escape), flags.isEmpty {
                close()
                return true
            }
        }
        return super.performKeyEquivalent(with: event)
    }
}

/// AppKit cursor-rect overlay that sets `.pointingHand` without touching the global NSCursor push/pop stack.
private struct PointingHandCursorView: NSViewRepresentable {
    final class CursorRectView: NSView {
        override func resetCursorRects() {
            addCursorRect(bounds, cursor: .pointingHand)
        }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }

    func makeNSView(context: Context) -> CursorRectView { CursorRectView(frame: .zero) }
    func updateNSView(_ nsView: CursorRectView, context: Context) {
        nsView.window?.invalidateCursorRects(for: nsView)
    }
}

private struct AboutView: View {
    private let versionText: String = {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        if let build, !build.isEmpty {
            return "Version \(short) (\(build))"
        }
        return "Version \(short)"
    }()

    private let profileURL = URL(string: "https://github.com/kvn1351")!
    private let repoURL = URL(string: "https://github.com/kvn1351/miniGem")!

    var body: some View {
        VStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 84, height: 84)
                .shadow(color: .black.opacity(0.18), radius: 8, y: 4)
                .padding(.top, 12)

            VStack(spacing: 3) {
                Text("miniGem")
                    .font(.system(size: 20, weight: .bold))
                Text(versionText)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 4) {
                Text("Made by")
                    .foregroundStyle(.secondary)
                Button {
                    NSWorkspace.shared.open(profileURL)
                } label: {
                    Text("@kvn1351")
                        .fontWeight(.medium)
                        .foregroundStyle(Color(nsColor: .linkColor))
                        .overlay(PointingHandCursorView())
                }
                .buttonStyle(.plain)
                .help("Open github.com/kvn1351")
                Text("with ❤️")
                    .foregroundStyle(.secondary)
            }
            .font(.system(size: 13))
            .padding(.top, 4)

            Button {
                NSWorkspace.shared.open(repoURL)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.left.forwardslash.chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                    Text("View on GitHub")
                        .font(.system(size: 12.5, weight: .medium))
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(
                    Capsule(style: .continuous)
                        .fill(Color.primary.opacity(0.07))
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.8)
                )
                .overlay(PointingHandCursorView())
            }
            .buttonStyle(.plain)
            .help("Open github.com/kvn1351/miniGem")
            .padding(.top, 4)
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 24)
        .frame(width: 320, height: 268)
    }
}

@MainActor
final class AboutWindowController: NSObject {
    private var window: AboutModalWindow?

    var isKeyWindow: Bool {
        window?.isKeyWindow ?? false
    }

    func show(relativeTo parentWindow: NSWindow?) {
        let win = ensureWindow()
        win.appearance = NSApp.appearance

        if !win.isVisible {
            win.centerClamped(relativeTo: parentWindow)
        }

        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
    }

    func close() {
        window?.close()
    }

    func applyAppearance(mode: AppThemeMode) {
        window?.appearance = mode.nsAppearance
    }

    private func ensureWindow() -> AboutModalWindow {
        if let window { return window }

        let win = AboutModalWindow(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 268),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.title = "About miniGem"
        win.titleVisibility = .hidden
        win.titlebarAppearsTransparent = true
        win.isMovableByWindowBackground = true
        win.isReleasedWhenClosed = false
        win.standardWindowButton(.miniaturizeButton)?.isHidden = true
        win.standardWindowButton(.zoomButton)?.isHidden = true
        win.collectionBehavior = [.moveToActiveSpace]
        win.contentView = NSHostingView(rootView: AboutView())
        self.window = win
        return win
    }
}

extension NSWindow {
    func centerClamped(relativeTo parentWindow: NSWindow?) {
        let targetScreen = parentWindow?.screen ?? screen ?? NSScreen.main
        var origin: NSPoint
        if let parentWindow, parentWindow.isVisible {
            let pf = parentWindow.frame
            origin = NSPoint(
                x: round(pf.midX - frame.width / 2),
                y: round(pf.midY - frame.height / 2)
            )
        } else if let visible = targetScreen?.visibleFrame {
            origin = NSPoint(
                x: round(visible.midX - frame.width / 2),
                y: round(visible.midY - frame.height / 2)
            )
        } else {
            center()
            return
        }

        if let visible = targetScreen?.visibleFrame {
            let minX = visible.minX + 12
            let maxX = max(minX, visible.maxX - frame.width - 12)
            let minY = visible.minY + 12
            let maxY = max(minY, visible.maxY - frame.height - 12)
            origin.x = min(max(origin.x, minX), maxX)
            origin.y = min(max(origin.y, minY), maxY)
        }
        setFrameOrigin(origin)
    }
}
