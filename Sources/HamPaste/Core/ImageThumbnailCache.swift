import AppKit

/// Downsampled previews of image clipboard items, cached by item id.
///
/// The stored content is whatever was on the pasteboard — often a full-screen
/// screenshot several megapixels wide. Decoding that on every render of a
/// 190pt card (and there's a row of them, in a scroll view) is exactly the
/// kind of per-frame work that makes the panel hitch, so each item is decoded
/// and shrunk once.
@MainActor
enum ImageThumbnailCache {
    /// Generous enough to stay sharp on Retina at the card's preview size.
    private static let maxPixelSize: CGFloat = 320

    private static var cache: [UUID: NSImage?] = [:]

    static func thumbnail(for item: ClipboardItem) -> NSImage? {
        if let cached = cache[item.id] { return cached }

        let thumbnail = makeThumbnail(from: item.content)
        cache[item.id] = thumbnail
        return thumbnail
    }

    private static func makeThumbnail(from data: Data) -> NSImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }

        // ImageIO does the scaling while decoding, so the full-size bitmap
        // never has to exist in memory at all.
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }

        return NSImage(
            cgImage: cgImage,
            size: NSSize(width: cgImage.width, height: cgImage.height)
        )
    }
}
