import SwiftUI

/// Loads the hamster mascot artwork bundled under `Mascot/` (declared as an
/// SPM resource in Package.swift). Falls back to an SF Symbol if a PNG is
/// somehow missing, so a bad asset never crashes the app.
enum Mascot: Equatable {
    case sitting
    case celebrating
    case thumbsUp
    case running
    /// Tightly cropped to the hamster's silhouette (little to no padding) —
    /// the full-illustration poses have enough margin around the character
    /// that shrinking them to an 18pt menu bar icon leaves nothing legible.
    case menuBarIcon
    /// Holding a gear — Settings → General section badge.
    case gear
    /// Holding a padlock — Settings → Privacy section badge, Onboarding
    /// Accessibility page.
    case lock
    /// Holding a keycap — Settings → Shortcuts section badge, Onboarding
    /// hotkey page.
    case keycap
    /// Thumbs up with the clipboard — Settings → About section badge.
    case badge

    private var fileName: String {
        switch self {
        case .sitting: "hamster-sitting"
        case .celebrating: "hamster-celebrating"
        case .thumbsUp: "hamster-thumbsup"
        case .running: "hamster-running"
        case .menuBarIcon: "hamster-menubar"
        case .gear: "hamster-gear"
        case .lock: "hamster-lock"
        case .keycap: "hamster-keycap"
        case .badge: "hamster-badge"
        }
    }

    /// SwiftUI `Image` for the mascot, resizable and aspect-fit by default.
    var image: Image {
        guard
            let url = Bundle.module.url(forResource: fileName, withExtension: "png", subdirectory: "Mascot"),
            let nsImage = NSImage(contentsOf: url)
        else {
            return Image(systemName: "hare.fill")
        }
        return Image(nsImage: nsImage)
    }

    /// Raw `NSImage` for AppKit-only spots (e.g. the menu bar icon).
    ///
    /// For `.menuBarIcon` this explicitly sets `.size` to the standard 18pt
    /// status-item glyph size. `MenuBarExtra`'s label doesn't reliably honor
    /// a SwiftUI `.frame()` on a custom `Image(nsImage:)` — the size that
    /// actually controls the rendered menu bar icon is the underlying
    /// `NSImage.size`, which otherwise defaults to the PNG's raw pixel
    /// dimensions (256×256pt here) and blows up the whole menu bar.
    var nsImage: NSImage? {
        guard let url = Bundle.module.url(forResource: fileName, withExtension: "png", subdirectory: "Mascot"),
              let image = NSImage(contentsOf: url)
        else {
            return nil
        }
        if self == .menuBarIcon {
            image.size = NSSize(width: 18, height: 18)
        }
        return image
    }
}
