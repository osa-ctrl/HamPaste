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
                        SettingsIconBadge(section: section, size: 22, symbolSize: 11, cornerRadius: 6)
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
        HStack(spacing: 14) {
            SettingsIconBadge(section: section, size: 40, symbolSize: 18, cornerRadius: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text(section.title)
                    .font(.title3.bold())
                Text(section.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(20)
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
                .foregroundStyle(.white)
        }
    }
}
