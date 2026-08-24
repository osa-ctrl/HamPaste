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
        NSApp.appearance = settings.appearance.nsAppearance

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
                        // Not "Tink" — that's a common macOS alert-sound choice, so on
                        // systems where the user has it set as their system alert it's
                        // indistinguishable from an error beep (reported: copies looked
                        // "broken" because every one played what sounded like a failure).
                        NSSound(named: "Pop")?.play()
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
        guard AppSettings.shared.numberHotkeysEnabled else {
            HamPasteLog.hotkeys.info("pasteSlot \(index + 1, privacy: .public) ignored — number hotkeys disabled in Settings")
            return
        }
        guard let store else {
            HamPasteLog.hotkeys.error("pasteSlot \(index + 1, privacy: .public) failed — store is nil")
            return
        }
        let items: [ClipboardItem]
        do {
            items = try store.fetchAll()
        } catch {
            HamPasteLog.hotkeys.error(
                "pasteSlot \(index + 1, privacy: .public) failed — fetchAll threw: \(error.localizedDescription, privacy: .public)"
            )
            return
        }
        guard items.indices.contains(index) else {
            HamPasteLog.hotkeys.info(
                "pasteSlot \(index + 1, privacy: .public) ignored — only \(items.count, privacy: .public) items in history"
            )
            return
        }
        panelController?.pasteFromHotkey(items[index])
    }
}
