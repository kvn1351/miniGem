import Foundation

// The system crosshair handles Retina scaling, multiple displays and Escape.
func captureRegion() async throws -> Data? {
    let files = FileManager.default
    let directory = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try files.createDirectory(at: directory, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
    defer { try? files.removeItem(at: directory) }
    let image = directory.appendingPathComponent("Screenshot.png")
    let capture = Process()
    capture.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
    capture.arguments = ["-i", "-s", "-x", "-t", "png", image.path]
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
    // Escape exits without producing a file (status varies across macOS versions).
    guard files.fileExists(atPath: image.path) else { return nil }
    guard status == 0 else { throw UserError("Could not capture the selected area. Try again.") }
    return try Data(contentsOf: image)
}
