import SwiftUI

struct SettingsView: View {
    @Bindable var settings: AppSettings
    let store: ClipboardStore?

    var body: some View {
        TabView {
            GeneralSettingsTab(settings: settings, store: store)
                .tabItem { Label("General", systemImage: "gearshape") }

            ShortcutsSettingsTab(settings: settings)
                .tabItem { Label("Shortcuts", systemImage: "keyboard") }

            PrivacySettingsTab(settings: settings)
                .tabItem { Label("Privacy", systemImage: "hand.raised") }

            AboutSettingsTab()
                .tabItem { Label("About", systemImage: "info.circle") }
        }
        .frame(width: 460, height: 380)
        .tint(HamPastePalette.leather)
    }
}
