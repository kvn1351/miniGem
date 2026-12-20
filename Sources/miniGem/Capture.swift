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
              let alpha = info[kCGWindowAlpha as String] as? Double, alpha > 0,
              let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
              let bounds = CGRect(dictionaryRepresentation: boundsDict) else {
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

private func runScreenCapture(arguments: [String], allowEmptyExit: Bool, errorMessage: String) async throws -> Data? {
    let files = FileManager.default
    let directory = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try files.createDirectory(at: directory, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
    defer { try? files.removeItem(at: directory) }
    let image = directory.appendingPathComponent("Screenshot.png")
    let capture = Process()
    capture.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
    capture.arguments = arguments + [image.path]
    try Task.checkCancellation()
    try capture.run()
    let status = await withTaskCancellationHandler {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                capture.waitUntilExit()
                continuation.resume(returning: capture.terminationStatus)
            }
        }
    } onCancel: {
        if capture.isRunning { capture.terminate() }
    }
    try Task.checkCancellation()
    if !files.fileExists(atPath: image.path) {
        if allowEmptyExit { return nil }
        throw UserError(errorMessage)
    }
    guard status == 0 else { throw UserError(errorMessage) }
    return try Data(contentsOf: image)
}
