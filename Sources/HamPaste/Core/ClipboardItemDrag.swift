import AppKit
import UniformTypeIdentifiers

extension ClipboardItem {
    /// Builds the `NSItemProvider` that represents this item while it's being
    /// dragged out of the history panel.
    ///
    /// This is the drag-and-drop counterpart to `PasteEngine.writeToPasteboard`
    /// and deliberately mirrors its per-type mapping: whatever a paste would
    /// have produced is what a drop produces too, so dragging an item into an
    /// app and pasting it there land the same content.
    ///
    /// Where a type has both a "rich" and a plain-text representation, both are
    /// registered — the *first* registration wins for a receiver that accepts
    /// several, so the richer form is registered first and plain text stays as
    /// the fallback for destinations that only take strings.
    func dragItemProvider() -> NSItemProvider {
        let provider = NSItemProvider()

        switch type {
        case .text:
            registerPlainText(on: provider)

        case .url:
            // A URL registered as an NSURL is what lets browsers and Finder
            // treat the drop as a link rather than as literal characters;
            // the string registration keeps plain text fields working.
            if let string = utf8String, let url = URL(string: string) {
                provider.registerObject(url as NSURL, visibility: .all)
            }
            registerPlainText(on: provider)

        case .richText:
            provider.registerDataRepresentation(
                forTypeIdentifier: UTType.rtf.identifier,
                visibility: .all
            ) { completion in
                completion(self.content, nil)
                return nil
            }
            registerPlainText(on: provider)

        case .image:
            // Stored as TIFF (see `PasteEngine.writeToPasteboard`). PNG is
            // registered alongside it because plenty of destinations — web
            // views, chat apps, Slack-likes — accept PNG but not TIFF.
            provider.registerDataRepresentation(
                forTypeIdentifier: UTType.tiff.identifier,
                visibility: .all
            ) { completion in
                completion(self.content, nil)
                return nil
            }
            if let png = pngRepresentation {
                provider.registerDataRepresentation(
                    forTypeIdentifier: UTType.png.identifier,
                    visibility: .all
                ) { completion in
                    completion(png, nil)
                    return nil
                }
            }

        case .file:
            // Resolving the bookmark yields the real on-disk URL, so dropping
            // onto Finder moves/copies the actual file instead of pasting its
            // path as text. `NSItemProvider(contentsOf:)` vends it file-backed,
            // which is what Finder expects.
            var isStale = false
            if
                let url = try? URL(resolvingBookmarkData: content, bookmarkDataIsStale: &isStale),
                let fileProvider = NSItemProvider(contentsOf: url)
            {
                return fileProvider
            }
            registerPlainText(on: provider)
        }

        return provider
    }

    private var utf8String: String? {
        String(data: content, encoding: .utf8)
    }

    /// Falls back to `previewText` so a drag never silently carries nothing —
    /// content that can't be decoded still drops as the text the user saw on
    /// the card.
    private func registerPlainText(on provider: NSItemProvider) {
        let string = plainTextRepresentation ?? previewText
        guard !string.isEmpty else { return }
        provider.registerObject(string as NSString, visibility: .all)
    }

    private var pngRepresentation: Data? {
        guard
            let rep = NSBitmapImageRep(data: content)
        else {
            return nil
        }
        return rep.representation(using: .png, properties: [:])
    }
}
