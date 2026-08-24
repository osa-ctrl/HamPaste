import SwiftUI

@main
struct HamPasteApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // Placeholder SF Symbol until the hamster mascot menu bar icon is supplied.
        MenuBarExtra("HamPaste", systemImage: "doc.on.clipboard") {
            MenuBarMenu(appDelegate: appDelegate)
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
