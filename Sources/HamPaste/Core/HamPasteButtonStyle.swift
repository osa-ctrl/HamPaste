import SwiftUI

/// Capsule CTA buttons matching DESIGN.md's Primary Filled / Outlined CTA
/// components: one filled accent color for the primary action, a hairline-
/// bordered outline for secondary — no third button color, no shadow.
struct PillButtonStyle: ButtonStyle {
    enum Variant {
        case primary, secondary
    }

    var variant: Variant = .primary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, HamPasteMetrics.Spacing.xl)
            .padding(.vertical, HamPasteMetrics.Spacing.sm + 2)
            .foregroundStyle(variant == .primary ? Color.white : HamPastePalette.espresso)
            .background(
                Capsule().fill(variant == .primary ? HamPastePalette.leather : Color.clear)
            )
            .overlay(
                Capsule().strokeBorder(
                    variant == .secondary ? HamPastePalette.hairline : .clear,
                    lineWidth: 1
                )
            )
            .opacity(configuration.isPressed ? 0.7 : 1)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PillButtonStyle {
    static var pillPrimary: PillButtonStyle { PillButtonStyle(variant: .primary) }
    static var pillSecondary: PillButtonStyle { PillButtonStyle(variant: .secondary) }
}
