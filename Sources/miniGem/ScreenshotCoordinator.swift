import AppKit
import CoreGraphics
import Foundation

@MainActor
final class ScreenshotCoordinator {
    private var captureTask: Task<Void, Never>?

    var onRequirePermission: (() -> Void)?
    var onError: ((String) -> Void)?

    func captureArea(into overlay: QuickOverlayController) {
        let priorTask = captureTask
        priorTask?.cancel()
        captureTask = Task { [weak self] in
            // Wait for any previous screencapture process to terminate cleanly before starting another
            await priorTask?.value
            guard let self, !Task.isCancelled else { return }
            do {
                guard CGPreflightScreenCaptureAccess() else {
                    self.onRequirePermission?()
                    return
                }
                let wasVisible = overlay.isVisible
                let append = wasVisible && overlay.hasActiveDraftOrThread
                if wasVisible { overlay.hide(restorePreviousApp: false) }

                guard let data = try await captureRegion() else {
                    if wasVisible { overlay.show() }
                    return
                }
                try Task.checkCancellation()
                if append {
                    overlay.attachFiles([.screenshot(data)])
                    overlay.show()
                } else {
                    overlay.showNewChatWithScreenshot(.screenshot(data))
                }
            } catch is CancellationError {
                return
            } catch {
                if !CGPreflightScreenCaptureAccess() {
                    self.onRequirePermission?()
                } else {
                    self.onError?(error.localizedDescription)
                }
            }
        }
    }

    func captureActiveApp(
        into overlay: QuickOverlayController,
        mainWindow: NSWindow
    ) {
        let priorTask = captureTask
        priorTask?.cancel()
        captureTask = Task { [weak self] in
            await priorTask?.value
            guard let self, !Task.isCancelled else { return }
            do {
                guard CGPreflightScreenCaptureAccess() else {
                    self.onRequirePermission?()
                    return
                }

                let frontApp = NSWorkspace.shared.frontmostApplication
                let targetApp: NSRunningApplication?
                if frontApp == NSRunningApplication.current {
                    if overlay.isVisible && !mainWindow.isKeyWindow,
                       let prev = overlay.previousApplication,
                       !prev.isTerminated {
                        targetApp = prev
                    } else {
                        targetApp = NSRunningApplication.current
                    }
                } else {
                    targetApp = frontApp
                }

                guard let app = targetApp else {
                    throw UserError("No active application found to capture.")
                }

                let appName = app.localizedName ?? "App"
                let excluded = overlay.internalWindowNumbers
                let pid = app.processIdentifier
                let windowID: CGWindowID

                if app == NSRunningApplication.current {
                    if let keyWin = NSApp.keyWindow,
                       keyWin.isVisible,
                       keyWin.windowNumber > 0,
                       !excluded.contains(keyWin.windowNumber) {
                        windowID = CGWindowID(keyWin.windowNumber)
                    } else if mainWindow.isVisible && mainWindow.windowNumber > 0 {
                        windowID = CGWindowID(mainWindow.windowNumber)
                    } else {
                        throw UserError("No open window found for \(appName).")
                    }
                } else {
                    // Query WindowServer off the main actor
                    let found = await Task.detached(priority: .userInitiated) {
                        findActiveWindow(for: pid, excluding: excluded)
                    }.value
                    guard let found else {
                        throw UserError("No open window found for \(appName).")
                    }
                    windowID = found
                }

                let data = try await captureWindow(windowID: windowID)
                try Task.checkCancellation()

                let image = ComposerImage.screenshot(data, ofApplication: app.localizedName ?? "")

                if overlay.isVisible && overlay.hasActiveDraftOrThread {
                    overlay.attachFiles([image])
                    if !overlay.isKeyWindow { overlay.show() }
                } else {
                    overlay.showNewChatWithScreenshot(image)
                }
            } catch is CancellationError {
                return
            } catch {
                if !CGPreflightScreenCaptureAccess() {
                    self.onRequirePermission?()
                } else {
                    self.onError?(error.localizedDescription)
                }
            }
        }
    }
}
