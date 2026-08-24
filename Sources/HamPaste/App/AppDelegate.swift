import AppKit

/// Wires up the app on launch: accessory activation policy (no Dock icon),
/// the pasteboard monitor, the history store, the global hotkeys, and the
/// panel controller they all feed into. Also owns first-launch onboarding.
final class AppDelegate: NSObject, NSApplicationDelegate {
    private(set) var panelController: HistoryPanelController?
    private(set) var store: ClipboardStore?
    private var monitor: ClipboardMonitor?
    private let hotKeyManager = HotKeyManager()
    private var onboardingWindowController: OnboardingWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let settings = AppSettings.shared

        do {
            let store = try ClipboardStore.openDefault(historyLimit: settings.historyLimit)
            self.store = store

            let panelController = HistoryPanelController(store: store)
            self.panelController = panelController

            let monitor = ClipboardMonitor(
                privacyFilter: { PrivacyFilter(blacklistedBundleIDs: Set(AppSettings.shared.blacklistedBundleIDs)) },
                excludedTypes: { AppSettings.shared.excludedTypes },
                onCapture: { [weak store] item in
                    _ = try? store?.record(item)
                    if AppSettings.shared.playSoundOnCopy {
                        NSSound(named: "Tink")?.play()
                    }
                }
            )
            monitor.start()
            self.monitor = monitor

            hotKeyManager.start(
                onTogglePanel: { [weak panelController] in panelController?.toggle() },
                onPasteSlot: { [weak self] index in self?.pasteSlot(index) }
            )
        } catch {
            NSLog("HamPaste failed to start: \(error)")
        }

        if !settings.hasCompletedOnboarding {
            presentOnboarding()
        }
    }

    private func presentOnboarding() {
        let controller = OnboardingWindowController {
            AppSettings.shared.hasCompletedOnboarding = true
        }
        onboardingWindowController = controller
        controller.showWindow(nil)
        NSApp.activate()
    }

    private func pasteSlot(_ index: Int) {
        guard AppSettings.shared.numberHotkeysEnabled else { return }
        guard let store, let items = try? store.fetchAll(), items.indices.contains(index) else { return }
        panelController?.pasteFromHotkey(items[index])
    }
}
