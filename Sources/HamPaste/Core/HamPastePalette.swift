import SwiftUI

/// Warm palette sampled directly from the hamster mascot artwork (fur cream,
/// leather pouch brown, nose pink) via k-means quantization — not invented
/// hex values. Used to give onboarding and the rest of the UI a consistent
/// identity instead of default system blue/gray.
enum HamPastePalette {
    static let cream = Color(red: 0xFB / 255, green: 0xEE / 255, blue: 0xE0 / 255)
    static let sand = Color(red: 0xF0 / 255, green: 0xD5 / 255, blue: 0xB9 / 255)
    static let gold = Color(red: 0xCA / 255, green: 0x99 / 255, blue: 0x75 / 255)
    /// Primary accent — buttons, links, selected states.
    static let leather = Color(red: 0x9E / 255, green: 0x6B / 255, blue: 0x4A / 255)
    /// Darkest accent — headings, high-contrast text on light backgrounds.
    static let espresso = Color(red: 0x5C / 255, green: 0x3A / 255, blue: 0x2A / 255)
    /// Secondary accent — small highlights (pins, badges), used sparingly.
    static let blush = Color(red: 0xF0 / 255, green: 0xB3 / 255, blue: 0xA6 / 255)

    static let backgroundGradient = LinearGradient(
        colors: [cream, sand],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}
