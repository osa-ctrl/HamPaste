import AppKit

/// Wires up the app on launch: accessory activation policy (no Dock icon),
/// the pasteboard monitor, the history store, the global hotkeys, and the
/// panel controller they all feed into.
final class AppDelegate: NSObject, NSApplicationDelegate {
    private(set) var panelController: HistoryPanelController?
    private var store: ClipboardStore?
    private var monitor: ClipboardMonitor?
    private let hotKeyManager = HotKeyManager()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        do {
            let store = try ClipboardStore.openDefault()
            self.store = store

            let panelController = HistoryPanelController(store: store)
            self.panelController = panelController

            let monitor = ClipboardMonitor(
                privacyFilter: { PrivacyFilter(blacklistedBundleIDs: []) },
                onCapture: { [weak store] item in
                    _ = try? store?.record(item)
                }
            )
            monitor.start()
            self.monitor = monitor

            hotKeyManager.start(
                onTogglePanel: { [weak panelController] in panelController?.toggle() },
                onPasteSlot: { [weak self] index in self?.pasteSlot(index) }
            )
        } catch {
            NSLog("FastPaste failed to start: \(error)")
        }
    }

    func showSettings() {
        // TODO: real Settings window (General / Shortcuts / Privacy / About).
        NSApp.activate(ignoringOtherApps: true)
    }

    private func pasteSlot(_ index: Int) {
        guard let store, let items = try? store.fetchAll(), items.indices.contains(index) else { return }
        panelController?.pasteFromHotkey(items[index])
    }
}
