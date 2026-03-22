import AppKit

enum ClipboardManager {
    /// Copies the image at the given file URL to the system clipboard.
    static func copyImage(from fileURL: URL) {
        guard let image = NSImage(contentsOf: fileURL) else {
            print("Failed to load image for clipboard: \(fileURL.path)")
            return
        }

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.writeObjects([image])
    }
}
