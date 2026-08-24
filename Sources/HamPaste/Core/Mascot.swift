import SwiftUI

/// Loads the hamster mascot artwork bundled under `Mascot/` (declared as an
/// SPM resource in Package.swift). Falls back to an SF Symbol if a PNG is
/// somehow missing, so a bad asset never crashes the app.
enum Mascot {
    case sitting
    case celebrating
    case thumbsUp
    case running
    /// Tightly cropped to the hamster's silhouette (little to no padding) —
    /// the full-illustration poses have enough margin around the character
    /// that shrinking them to an 18pt menu bar icon leaves nothing legible.
    case menuBarIcon

    private var fileName: String {
        switch self {
        case .sitting: "hamster-sitting"
        case .celebrating: "hamster-celebrating"
        case .thumbsUp: "hamster-thumbsup"
        case .running: "hamster-running"
        case .menuBarIcon: "hamster-menubar"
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
    var nsImage: NSImage? {
        guard let url = Bundle.module.url(forResource: fileName, withExtension: "png", subdirectory: "Mascot") else {
            return nil
        }
        return NSImage(contentsOf: url)
    }
}
