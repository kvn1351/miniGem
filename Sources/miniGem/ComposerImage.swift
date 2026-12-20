import AppKit
import UniformTypeIdentifiers

struct ComposerImage {
    let data: Data
    let name: String
    let mimeType: String

    static func screenshot(_ data: Data, name: String = "Screenshot.png") -> Self {
        Self(data: data, name: name, mimeType: "image/png")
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

        // 2. Check raw PNG / JPEG / WebP / GIF data directly on the pasteboard
        if let png = pasteboard.data(forType: .png) {
            return Self(data: png, name: "Pasted.png", mimeType: "image/png")
        }
        if let jpeg = pasteboard.data(forType: NSPasteboard.PasteboardType("public.jpeg")) {
            return Self(data: jpeg, name: "Pasted.jpg", mimeType: "image/jpeg")
        }
        if let webp = pasteboard.data(forType: NSPasteboard.PasteboardType("org.webmproject.webp")) {
            return Self(data: webp, name: "Pasted.webp", mimeType: "image/webp")
        }
        if let gif = pasteboard.data(forType: NSPasteboard.PasteboardType("com.compuserve.gif")) {
            return Self(data: gif, name: "Pasted.gif", mimeType: "image/gif")
        }

        // 3. Check HEIC, and fall back to TIFF / generic NSImage only when no plain text is on the pasteboard
        // (avoids mistaking rich text / PDF text copies for image attachments)
        if let heic = pasteboard.data(forType: NSPasteboard.PasteboardType("public.heic")),
           let png = pngData(from: heic) {
            return Self(data: png, name: "Pasted.png", mimeType: "image/png")
        }
        let hasPlainText = (pasteboard.string(forType: .string)?.isEmpty == false)
        if !hasPlainText {
            if let tiff = pasteboard.data(forType: .tiff),
               let png = pngData(from: tiff) {
                return Self(data: png, name: "Pasted.png", mimeType: "image/png")
            }
            if let images = pasteboard.readObjects(forClasses: [NSImage.self]) as? [NSImage],
               let first = images.first,
               let tiff = first.tiffRepresentation,
               let png = pngData(from: tiff) {
                return Self(data: png, name: "Pasted.png", mimeType: "image/png")
            }
        }

        return nil
    }

    @MainActor static func canReadImage(from pasteboard: NSPasteboard) -> Bool {
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [
            .urlReadingFileURLsOnly: true
        ]) as? [URL], urls.contains(where: { isImageFileURL($0) }) {
            return true
        }
        let imageTypes: Set<NSPasteboard.PasteboardType> = [
            .png,
            .tiff,
            NSPasteboard.PasteboardType("public.jpeg"),
            NSPasteboard.PasteboardType("public.heic"),
            NSPasteboard.PasteboardType("public.image"),
            NSPasteboard.PasteboardType("org.webmproject.webp"),
            NSPasteboard.PasteboardType("com.compuserve.gif"),
        ]
        if let types = pasteboard.types, types.contains(where: { imageTypes.contains($0) }) {
            return true
        }
        return pasteboard.canReadObject(forClasses: [NSImage.self], options: nil)
    }

    static func isImageFileURL(_ url: URL) -> Bool {
        guard url.isFileURL else { return false }
        let ext = url.pathExtension.lowercased()
        if ["png", "jpg", "jpeg", "webp", "gif", "heic", "heif", "tiff", "tif", "bmp"].contains(ext) {
            return true
        }
        if let type = UTType(filenameExtension: ext), type.conforms(to: .image) {
            return true
        }
        return false
    }

    static func fromFileURL(_ url: URL) -> Self? {
        guard isImageFileURL(url), let raw = try? Data(contentsOf: url), !raw.isEmpty else { return nil }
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
            // Transcode HEIC / TIFF / BMP / other macOS image formats to PNG for universal Gemini support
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
