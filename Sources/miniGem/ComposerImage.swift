import AppKit
import UniformTypeIdentifiers

struct ComposerImage: Sendable {
    static let maxByteCount = 25 * 1024 * 1024 // 25 MB safety cap

    static let supportedPasteboardTypes: [NSPasteboard.PasteboardType] = [
        .fileURL,
        .png,
        .tiff,
        NSPasteboard.PasteboardType("public.jpeg"),
        NSPasteboard.PasteboardType("public.heic"),
        NSPasteboard.PasteboardType("org.webmproject.webp"),
        NSPasteboard.PasteboardType("com.compuserve.gif"),
    ]

    let data: Data
    let name: String
    let mimeType: String

    private(set) var displayTitle: String?

    static func screenshot(_ data: Data, ofApplication appName: String? = nil) -> Self {
        guard let appName else {
            return Self(data: data, name: "Screenshot.png", mimeType: "image/png")
        }
        let title = appName.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = title.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        return Self(
            data: data,
            name: base.isEmpty ? "Screenshot.png" : "\(base).png",
            mimeType: "image/png",
            displayTitle: title.isEmpty ? "App screenshot" : "Screenshot of \(title)"
        )
    }

    func bridgePayload() -> [String: String] {
        [
            "base64": data.base64EncodedString(),
            "name": name,
            "mimeType": mimeType,
        ]
    }

    func bridgePayloadAsync() async -> [String: String] {
        let copy = self
        return await Task.detached(priority: .userInitiated) {
            copy.bridgePayload()
        }.value
    }

    @MainActor static func attachments(from pasteboard: NSPasteboard) -> [Self] {
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [
            .urlReadingFileURLsOnly: true
        ]) as? [URL], !urls.isEmpty {
            return urls.compactMap { url in
                if isImageFileURL(url) { return fromFileURL(url) }
                guard let info = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .contentTypeKey]),
                      info.isRegularFile == true, let size = info.fileSize, size > 0, size <= maxByteCount,
                      let data = try? Data(contentsOf: url, options: .mappedIfSafe), data.count <= maxByteCount else { return nil }
                return Self(data: data, name: url.lastPathComponent,
                            mimeType: info.contentType?.preferredMIMEType ?? "application/octet-stream")
            }
        }
        if let items = pasteboard.pasteboardItems, items.count > 1 {
            return items.compactMap { rawImage(from: $0) }
        }
        return fromPasteboard(pasteboard).map { [$0] } ?? []
    }

    @MainActor static func fromClipboard(_ clipboard: NSPasteboard) -> Self? {
        fromPasteboard(clipboard)
    }

    @MainActor static func fromPasteboard(_ pasteboard: NSPasteboard) -> Self? {
        // 1. Check copied/dragged image file URLs (e.g., from Finder, Desktop, or macOS screenshot thumbnail)
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [
            .urlReadingFileURLsOnly: true
        ]) as? [URL] {
            for url in urls {
                if let img = fromFileURL(url) {
                    return img
                }
            }
        }

        if let item = pasteboard.pasteboardItems?.first, let image = rawImage(from: item) {
            return image
        }
        guard pasteboard.string(forType: .string)?.isEmpty != false,
              let images = pasteboard.readObjects(forClasses: [NSImage.self]) as? [NSImage],
              let tiff = images.first?.tiffRepresentation,
              let png = pngData(from: tiff) else { return nil }
        return Self(data: png, name: "Pasted.png", mimeType: "image/png")
    }

    @MainActor private static func rawImage(from pasteboard: NSPasteboardItem) -> Self? {
        if let png = pasteboard.data(forType: .png), png.count <= maxByteCount {
            return Self(data: png, name: "Pasted.png", mimeType: "image/png")
        }
        if let jpeg = pasteboard.data(forType: NSPasteboard.PasteboardType("public.jpeg")), jpeg.count <= maxByteCount {
            return Self(data: jpeg, name: "Pasted.jpg", mimeType: "image/jpeg")
        }
        if let webp = pasteboard.data(forType: NSPasteboard.PasteboardType("org.webmproject.webp")), webp.count <= maxByteCount {
            return Self(data: webp, name: "Pasted.webp", mimeType: "image/webp")
        }
        if let gif = pasteboard.data(forType: NSPasteboard.PasteboardType("com.compuserve.gif")), gif.count <= maxByteCount {
            return Self(data: gif, name: "Pasted.gif", mimeType: "image/gif")
        }

        // 3. Check HEIC, and fall back to TIFF / generic NSImage only when no plain text is on the pasteboard
        // (avoids mistaking rich text / PDF text copies for image attachments)
        if let heic = pasteboard.data(forType: NSPasteboard.PasteboardType("public.heic")),
           heic.count <= maxByteCount,
           let png = pngData(from: heic) {
            return Self(data: png, name: "Pasted.png", mimeType: "image/png")
        }
        let hasPlainText = (pasteboard.string(forType: .string)?.isEmpty == false)
        if !hasPlainText {
            if let tiff = pasteboard.data(forType: .tiff),
               tiff.count <= maxByteCount,
               let png = pngData(from: tiff) {
                return Self(data: png, name: "Pasted.png", mimeType: "image/png")
            }
        }

        return nil
    }

    @MainActor static func canReadAttachment(from pasteboard: NSPasteboard) -> Bool {
        if pasteboard.availableType(from: [.fileURL]) != nil { return true }
        let directTypes: Set<NSPasteboard.PasteboardType> = [
            .png,
            NSPasteboard.PasteboardType("public.jpeg"),
            NSPasteboard.PasteboardType("public.heic"),
            NSPasteboard.PasteboardType("org.webmproject.webp"),
            NSPasteboard.PasteboardType("com.compuserve.gif"),
        ]
        if let types = pasteboard.types, types.contains(where: { directTypes.contains($0) }) {
            return true
        }
        let hasPlainText = (pasteboard.string(forType: .string)?.isEmpty == false)
        if !hasPlainText {
            if let types = pasteboard.types, types.contains(.tiff) {
                return true
            }
            return pasteboard.canReadObject(forClasses: [NSImage.self], options: nil)
        }
        return false
    }

    private static let supportedRasterExtensions: Set<String> = [
        "png", "jpg", "jpeg", "webp", "gif", "heic", "heif", "tiff", "tif", "bmp",
    ]

    static func isImageFileURL(_ url: URL) -> Bool {
        guard url.isFileURL else { return false }
        let ext = url.pathExtension.lowercased()
        return supportedRasterExtensions.contains(ext)
    }

    static func fromFileURL(_ url: URL) -> Self? {
        guard isImageFileURL(url) else { return nil }
        if let values = try? url.resourceValues(forKeys: [.fileSizeKey]),
           let size = values.fileSize, size > maxByteCount {
            return nil
        }
        guard let raw = try? Data(contentsOf: url), !raw.isEmpty, raw.count <= maxByteCount else { return nil }
        let ext = url.pathExtension.lowercased()
        let baseName = url.deletingPathExtension().lastPathComponent
        let cleanBase = baseName.isEmpty ? "Image" : baseName

        switch ext {
        case "png":
            return Self(data: raw, name: "\(cleanBase).png", mimeType: "image/png")
        case "jpg", "jpeg":
            return Self(data: raw, name: "\(cleanBase).jpg", mimeType: "image/jpeg")
        case "webp":
            return Self(data: raw, name: "\(cleanBase).webp", mimeType: "image/webp")
        case "gif":
            return Self(data: raw, name: "\(cleanBase).gif", mimeType: "image/gif")
        default:
            guard let png = pngData(from: raw) else { return nil }
            return Self(data: png, name: "\(cleanBase).png", mimeType: "image/png")
        }
    }

    private static func pngData(from data: Data) -> Data? {
        if let rep = NSBitmapImageRep(data: data),
           let png = rep.representation(using: .png, properties: [:]) {
            return png
        }
        if let image = NSImage(data: data),
           let tiff = image.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            return png
        }
        return nil
    }
}
