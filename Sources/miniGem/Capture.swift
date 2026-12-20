import CoreGraphics
import Foundation

// The system crosshair handles Retina scaling, multiple displays and Escape.
func captureRegion() async throws -> Data? {
    try await runScreenCapture(
        arguments: ["-i", "-s", "-x", "-t", "png"],
        allowEmptyExit: true,
        errorMessage: "Could not capture the selected area. Try again."
    )
}

func findActiveWindow(for pid: pid_t, excluding excludedWindowNumbers: Set<Int> = []) -> CGWindowID? {
    guard let infoList = CGWindowListCopyWindowInfo(
        [.optionOnScreenOnly, .excludeDesktopElements],
        kCGNullWindowID
    ) as? [[String: Any]] else {
        return nil
    }

    var primaryCandidate: CGWindowID?
    var smallCandidate: CGWindowID?
    var panelCandidate: CGWindowID?

    for info in infoList {
        guard let ownerPID = info[kCGWindowOwnerPID as String] as? pid_t, ownerPID == pid,
              let number = info[kCGWindowNumber as String] as? Int,
              !excludedWindowNumbers.contains(number),
              let layer = info[kCGWindowLayer as String] as? Int,
              let alpha = info[kCGWindowAlpha as String] as? Double, alpha > 0.05,
              let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
              let bounds = CGRect(dictionaryRepresentation: boundsDict) else {
            continue
        }
        if let onScreen = info[kCGWindowIsOnscreen as String] as? Bool, !onScreen {
            continue
        }

        let wid = CGWindowID(number)
        if layer == 0 {
            if bounds.width >= 100 && bounds.height >= 80 {
                primaryCandidate = wid
                break
            }
            if smallCandidate == nil && bounds.width >= 20 && bounds.height >= 20 {
                smallCandidate = wid
            }
        } else if layer > 0 && layer < 100 && panelCandidate == nil && bounds.width >= 100 && bounds.height >= 80 {
            panelCandidate = wid
        }
    }

    return primaryCandidate ?? smallCandidate ?? panelCandidate
}

func captureWindow(windowID: CGWindowID) async throws -> Data {
    guard let data = try await runScreenCapture(
        arguments: ["-l\(windowID)", "-o", "-x", "-t", "png"],
        allowEmptyExit: false,
        errorMessage: "Could not capture the active application window. Try again."
    ) else {
        throw UserError("Could not capture the active application window. Try again.")
    }
    return data
}

/// Thread-safe Process termination box eliminating concurrent Process access on Task cancellation.
private final class CancellableProcess: @unchecked Sendable {
    private let lock = NSLock()
    private let process: Process
    private var finished = false
    private var cancelled = false

    init(executableURL: URL, arguments: [String]) {
        let p = Process()
        p.executableURL = executableURL
        p.arguments = arguments
        self.process = p
    }

    func runAndWait() async throws -> Int32 {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                lock.lock()
                if cancelled {
                    lock.unlock()
                    continuation.resume(throwing: CancellationError())
                    return
                }
                process.terminationHandler = { [weak self] proc in
                    self?.lock.lock()
                    self?.finished = true
                    self?.lock.unlock()
                    continuation.resume(returning: proc.terminationStatus)
                }
                do {
                    try process.run()
                    lock.unlock()
                } catch {
                    finished = true
                    process.terminationHandler = nil
                    lock.unlock()
                    continuation.resume(throwing: error)
                }
            }
        } onCancel: {
            lock.lock()
            cancelled = true
            let shouldTerminate = !finished && process.isRunning
            lock.unlock()
            if shouldTerminate {
                process.terminate()
            }
        }
    }
}

private func runScreenCapture(arguments: [String], allowEmptyExit: Bool, errorMessage: String) async throws -> Data? {
    let files = FileManager.default
    let directory = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try files.createDirectory(at: directory, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
    defer { try? files.removeItem(at: directory) }
    let image = directory.appendingPathComponent("Screenshot.png")
    let runner = CancellableProcess(
        executableURL: URL(fileURLWithPath: "/usr/sbin/screencapture"),
        arguments: arguments + [image.path]
    )
    try Task.checkCancellation()
    let status = try await runner.runAndWait()
    try Task.checkCancellation()
    if !files.fileExists(atPath: image.path) {
        if allowEmptyExit { return nil }
        throw UserError(errorMessage)
    }
    guard status == 0 else { throw UserError(errorMessage) }
    return try Data(contentsOf: image)
}
