import AppKit

extension ClipboardItem {
    /// The item's content as plain text, for the `.string` pasteboard flavor
    /// and the plain-text half of a drag.
    ///
    /// Rich text is stored as raw RTF, so decoding `content` as UTF-8 yields
    /// the *markup* (`{\rtf1\ansi…}`) rather than the words in it — pasting
    /// that into a plain-text field dumps the RTF source on the user. The
    /// attributed-string round trip is what turns it back into the text that
    /// was actually copied.
    ///
    /// `previewText` is deliberately not used as a shortcut here: the monitor
    /// truncates it to 200 characters for the card UI, so it would silently
    /// clip anything longer.
    var plainTextRepresentation: String? {
        switch type {
        case .richText:
            return NSAttributedString(rtf: content, documentAttributes: nil)?.string
        case .text, .url:
            return String(data: content, encoding: .utf8)
        case .image, .file:
            return nil
        }
    }
}
