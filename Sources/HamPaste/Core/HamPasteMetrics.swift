import SwiftUI

/// Shape/spacing scale for the whole UI, translated from the Sleeve/Linear-
/// style reference in DESIGN.md down to menu-bar-app proportions — its
/// literal pixel values (96px display type, 1200px page width) are sized for
/// a marketing site, not a compact panel, so this keeps the *system*
/// (restrained pill/rounded shapes, a 4px-based spacing rhythm, tight
/// tracking reserved for the single largest heading per screen) rather than
/// copying numbers that don't fit here.
enum HamPasteMetrics {
    enum Spacing {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 20
        static let xxl: CGFloat = 24
    }

    enum Radius {
        /// Small badges, chips.
        static let small: CGFloat = 8
        /// Text fields, inline inputs, sidebar icon badges.
        static let input: CGFloat = 10
        /// Clipboard item cards.
        static let card: CGFloat = 14
        /// The history panel itself.
        static let panel: CGFloat = 18
    }

    /// Applied only to the single largest heading on a given screen — never
    /// to body text, matching DESIGN.md's "tight tracking only at display
    /// sizes" rule.
    static let displayTracking: CGFloat = -0.3
}
