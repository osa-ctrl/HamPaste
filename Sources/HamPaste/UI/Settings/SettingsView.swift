import SwiftUI

enum SettingsSection: String, CaseIterable, Identifiable, Hashable {
    case general, shortcuts, privacy, about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: "General"
        case .shortcuts: "Shortcuts"
        case .privacy: "Privacy"
        case .about: "About"
        }
    }

    var subtitle: String {
        switch self {
        case .general: "Basic behavior and how much history to keep."
        case .shortcuts: "Change how you open HamPaste and paste from it."
        case .privacy: "Control what HamPaste remembers."
        case .about: "HamPaste, and the hamster behind it."
        }
    }

    var symbolName: String {
        switch self {
        case .general: "gearshape.fill"
        case .shortcuts: "keyboard.fill"
        case .privacy: "hand.raised.fill"
        case .about: "info.circle.fill"
        }
    }

    var tint: Color {
        switch self {
        case .general: HamPastePalette.gold
        case .shortcuts: HamPastePalette.leather
        case .privacy: HamPastePalette.blush
        case .about: HamPastePalette.espresso
        }
    }

    /// Icon glyph color for `SettingsIconBadge`, measured per tint rather
    /// than hardcoded to white — a plain white glyph fails 3:1 against
    /// `gold`/`blush` in both appearances, and against `espresso` in dark
    /// mode (where `espresso` itself flips to a light tone).
    var glyphColor: Color {
        switch self {
        case .general, .privacy: HamPastePalette.badgeInk
        case .shortcuts: .white
        case .about: HamPastePalette.cream
        }
    }

    /// Mascot art for the section header badge — the sidebar's 22pt row
    /// icon stays a flat SF Symbol instead (these illustrations are too
    /// detailed to read at that size).
    var mascot: Mascot {
        switch self {
        case .general: .gear
        case .shortcuts: .keycap
        case .privacy: .lock
        case .about: .badge
        }
    }
}

struct SettingsView: View {
    @Bindable var settings: AppSettings
    let store: ClipboardStore?

    @State private var selection: SettingsSection? = .general

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                ForEach(SettingsSection.allCases) { section in
                    Label {
                        Text(section.title)
                    } icon: {
                        SettingsIconBadge(section: section, size: 22, symbolSize: 11, cornerRadius: HamPasteMetrics.Radius.small)
                            .accessibilityHidden(true)
                    }
                    .tag(section)
                    .padding(.vertical, 2)
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(190)
        } detail: {
            VStack(alignment: .leading, spacing: 0) {
                SettingsHeader(section: selection ?? .general)
                Divider()
                ScrollView {
                    detailContent(for: selection ?? .general)
                }
            }
        }
        .tint(HamPastePalette.leather)
        .frame(width: 640, height: 460)
    }

    @ViewBuilder
    private func detailContent(for section: SettingsSection) -> some View {
        switch section {
        case .general: GeneralSettingsTab(settings: settings, store: store)
        case .shortcuts: ShortcutsSettingsTab(settings: settings)
        case .privacy: PrivacySettingsTab(settings: settings)
        case .about: AboutSettingsTab()
        }
    }
}

private struct SettingsHeader: View {
    let section: SettingsSection

    var body: some View {
        HStack(spacing: HamPasteMetrics.Spacing.md + 2) {
            section.mascot.image
                .resizable()
                .scaledToFit()
                .frame(width: 44, height: 44)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(section.title)
                    .font(.title3.bold())
                Text(section.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(HamPasteMetrics.Spacing.xl)
    }
}

private struct SettingsIconBadge: View {
    let section: SettingsSection
    let size: CGFloat
    let symbolSize: CGFloat
    let cornerRadius: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(section.tint.gradient)
                .frame(width: size, height: size)
            Image(systemName: section.symbolName)
                .font(.system(size: symbolSize, weight: .semibold))
                .foregroundStyle(section.glyphColor)
        }
    }
}
