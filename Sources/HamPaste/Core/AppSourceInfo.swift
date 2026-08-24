import AppKit
import SwiftUI

/// Everything the history card needs to show about the app an item was copied
/// from: its icon, its display name, and the colour that identifies it.
struct AppSourceInfo {
    let name: String
    let icon: NSImage
    /// Sampled from the app's own icon, so Telegram cards read Telegram-blue
    /// and Notes cards read Notes-yellow without hardcoding a table of brands.
    let accent: Color
}

/// Resolves and caches `AppSourceInfo` per bundle identifier.
///
/// Cards live in a horizontal `ScrollView` and are re-rendered constantly, so
/// this must never do the work twice: hitting LaunchServices for a bundle URL
/// and downsampling an icon on every frame would stutter the panel. Failed
/// lookups are cached as `nil` too — an app the user has since uninstalled
/// would otherwise re-query LaunchServices forever.
@MainActor
enum AppSourceCatalog {
    private static var cache: [String: AppSourceInfo?] = [:]

    static func info(forBundleID bundleID: String?) -> AppSourceInfo? {
        guard let bundleID, !bundleID.isEmpty else { return nil }
        if let cached = cache[bundleID] { return cached }

        let resolved = resolve(bundleID: bundleID)
        cache[bundleID] = resolved
        return resolved
    }

    private static func resolve(bundleID: String) -> AppSourceInfo? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            return nil
        }
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        // `displayName` hands back "Telegram.app"; the extension is noise on a
        // card this small.
        let name = FileManager.default.displayName(atPath: url.path)
            .replacingOccurrences(of: ".app", with: "")

        return AppSourceInfo(
            name: name,
            icon: icon,
            accent: Color(nsColor: Self.identityColor(of: icon) ?? .secondaryLabelColor)
        )
    }

    /// Averages the icon's *colourful* pixels.
    ///
    /// A plain average over every pixel drifts toward grey, because most icons
    /// carry a lot of white/grey chrome and transparent margin. Skipping
    /// near-neutral and transparent pixels leaves the hue the icon is actually
    /// recognised by. 16×16 is deliberately tiny — this only needs to answer
    /// "which colour is this app", not reproduce the artwork.
    private static func identityColor(of image: NSImage) -> NSColor? {
        guard
            let tiff = image.tiffRepresentation,
            let rep = NSBitmapImageRep(data: tiff),
            let cgImage = rep.cgImage
        else {
            return nil
        }

        let side = 16
        guard let context = CGContext(
            data: nil,
            width: side,
            height: side,
            bitsPerComponent: 8,
            bytesPerRow: side * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: side, height: side))
        guard let data = context.data else { return nil }

        let pixels = data.bindMemory(to: UInt8.self, capacity: side * side * 4)
        var red = 0.0, green = 0.0, blue = 0.0, counted = 0.0

        for offset in stride(from: 0, to: side * side * 4, by: 4) {
            let r = Double(pixels[offset]) / 255
            let g = Double(pixels[offset + 1]) / 255
            let b = Double(pixels[offset + 2]) / 255
            let alpha = Double(pixels[offset + 3]) / 255

            guard alpha > 0.5 else { continue }
            guard max(r, g, b) - min(r, g, b) > 0.12 else { continue }

            red += r
            green += g
            blue += b
            counted += 1
        }

        guard counted > 0 else { return nil }
        return NSColor(
            red: red / counted,
            green: green / counted,
            blue: blue / counted,
            alpha: 1
        )
    }
}
