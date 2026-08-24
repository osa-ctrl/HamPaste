import AppKit
import SwiftUI

/// Warm palette sampled directly from the hamster mascot artwork (fur cream,
/// leather pouch brown, nose pink) via k-means quantization — not invented
/// hex values. Used to give onboarding and the rest of the UI a consistent
/// identity instead of default system blue/gray.
///
/// Every token is appearance-aware: each resolves to a light or dark value
/// depending on the current `NSAppearance`, via `NSColor(dynamicProvider:)`.
/// There's no Asset Catalog in this SPM project (resources are plain copied
/// files, not an `.xcassets`), so that's the manual equivalent of a Color
/// Set — it works the same whether read from a SwiftUI view or an isolated
/// `NSPanel`/`NSWindow` controller (History Panel, Onboarding), since AppKit
/// resolves it at draw time from the current appearance rather than needing
/// `colorScheme` threaded through `@Environment`.
enum HamPastePalette {
    static let cream = dynamic(light: (0xFB, 0xEE, 0xE0), dark: (0x2A, 0x21, 0x19))
    static let sand = dynamic(light: (0xF0, 0xD5, 0xB9), dark: (0x36, 0x2A, 0x1E))
    static let gold = dynamic(light: (0xCA, 0x99, 0x75), dark: (0xD9, 0xA9, 0x7E))
    /// Primary accent — buttons, links, selected states.
    static let leather = dynamic(light: (0x9E, 0x6B, 0x4A), dark: (0xC0, 0x88, 0x58))
    /// Highest-contrast text tone — dark brown on the light theme's cream
    /// surfaces, flipped to a warm off-white so it stays high-contrast on
    /// the dark theme's near-black surfaces instead of going dark-on-dark.
    static let espresso = dynamic(light: (0x5C, 0x3A, 0x2A), dark: (0xF5, 0xE6, 0xD8))
    /// Secondary accent — small highlights (pins, badges), used sparingly.
    static let blush = dynamic(light: (0xF0, 0xB3, 0xA6), dark: (0xE8, 0x99, 0x8A))

    /// Body/paragraph text role — `leather` darkened by lightness only (same
    /// hue/chroma) so it clears 4.5:1 on `cream`/`sand`, which raw `leather`
    /// measures at only 3.2–4.0:1 (fine for its actual role as an accent/
    /// button fill, not enough for running text). `leather` itself is left
    /// untouched: darkening it globally would also flatten every button,
    /// hairline, and selected-state that currently use it as an accent.
    static let leatherText = dynamic(light: (0x7F, 0x56, 0x3B), dark: (0xC0, 0x88, 0x58))

    /// Fixed (non-appearance-adaptive) dark ink for icon glyphs on top of
    /// `gold`/`blush` badge fills. Those two colors are close in luminance to
    /// their *own* dark-mode variants (unlike `cream`/`espresso`, which
    /// genuinely flip light/dark), so a plain white glyph measures 2.1–2.5:1
    /// against them in *either* appearance — a fixed dark ink clears 3:1
    /// against both variants of both colors. See `SettingsSection.glyphColor`.
    static let badgeInk = Color(red: 0x5C / 255, green: 0x3A / 255, blue: 0x2A / 255)

    /// Solid-ish card fill. Cards sit inside the history panel's own
    /// translucent `.regularMaterial`, so they use an opaque warm tone
    /// instead of a second `.material` layer — stacking two translucent
    /// surfaces collapses legibility (Apple's own materials-and-depth
    /// guidance: never stack a light translucent surface on another).
    static let cardSurface = cream.opacity(0.92)

    static let backgroundGradient = LinearGradient(
        colors: [cream, sand],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// Structural border tone — cards and panels are defined by this 1px
    /// hairline instead of a heavier stroke or drop shadow.
    static let hairline = leather.opacity(0.2)
    /// Barely-there fill for input backgrounds and nested sub-surfaces —
    /// warm counterpart to a neutral "paper white" tier.
    static let subtleSurface = sand.opacity(0.25)

    private static func dynamic(
        light: (UInt8, UInt8, UInt8),
        dark: (UInt8, UInt8, UInt8)
    ) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let c = isDark ? dark : light
            return NSColor(
                red: CGFloat(c.0) / 255,
                green: CGFloat(c.1) / 255,
                blue: CGFloat(c.2) / 255,
                alpha: 1
            )
        })
    }
}
