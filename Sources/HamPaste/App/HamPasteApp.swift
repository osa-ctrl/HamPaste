import SwiftUI

@main
struct HamPasteApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuBarMenu(appDelegate: appDelegate)
        } label: {
            Mascot.menuBarIcon.image
                .resizable()
                .scaledToFit()
                .frame(width: 18, height: 18)
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView(settings: AppSettings.shared, store: appDelegate.store)
        }
    }
}

private struct MenuBarMenu: View {
    let appDelegate: AppDelegate

    var body: some View {
        Button("Show History") { appDelegate.panelController?.toggle() }
        Divider()
        SettingsLink { Text("Settings…") }
        Divider()
        Button("Quit HamPaste") { NSApp.terminate(nil) }
    }
}
