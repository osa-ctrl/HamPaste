import SwiftUI

@main
struct FastPasteApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // Placeholder SF Symbol until the hamster mascot menu bar icon is supplied.
        MenuBarExtra("FastPaste", systemImage: "doc.on.clipboard") {
            MenuBarMenu(appDelegate: appDelegate)
        }
        .menuBarExtraStyle(.menu)
    }
}

private struct MenuBarMenu: View {
    let appDelegate: AppDelegate

    var body: some View {
        Button("Show History") { appDelegate.panelController?.toggle() }
        Divider()
        Button("Settings…") { appDelegate.showSettings() }
        Divider()
        Button("Quit FastPaste") { NSApp.terminate(nil) }
    }
}
