import SwiftUI

@main
struct HamPasteApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuBarMenu(appDelegate: appDelegate)
        } label: {
            if let icon = Mascot.menuBarIcon.nsImage {
                Image(nsImage: icon)
            } else {
                Image(systemName: "hare.fill")
            }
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
