import AppKit

struct ComposerImage {
    let data: Data
    let name: String
    let mimeType: String

    static func screenshot(_ data: Data) -> Self {
        Self(data: data, name: "Screenshot.png", mimeType: "image/png")
    }

    @MainActor static func fromClipboard(_ clipboard: NSPasteboard) -> Self? {
        if let png = clipboard.data(forType: .png) {
            return Self(data: png, name: "Clipboard.png", mimeType: "image/png")
        }
        if let jpeg = clipboard.data(forType: NSPasteboard.PasteboardType("public.jpeg")) {
            return Self(data: jpeg, name: "Clipboard.jpg", mimeType: "image/jpeg")
        }
        if let tiff = clipboard.data(forType: .tiff),
           let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            return Self(data: png, name: "Clipboard.png", mimeType: "image/png")
        }
        return nil
    }
}
