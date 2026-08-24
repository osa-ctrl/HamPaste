import AppKit
import SwiftUI

/// Borderless panels return NO from `canBecomeKeyWindow` by default, which
/// both breaks keyboard input (the search field can never focus) and makes
/// AppKit order the panel *beneath* the active app's windows when shown from
/// a non-activated (accessory) app — confirmed via Console: "-[NSWindow
/// makeKeyWindow] called on <NSPanel> which returned NO from
/// -[NSWindow canBecomeKeyWindow]". Overriding it is what lets a
/// non-activating panel behave like Spotlight/Raycast's launcher.
private final class KeyableBorderlessPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

/// Owns the borderless, non-activating history panel: shows it bottom-center
/// on the active screen without stealing focus from whatever app the user
/// was just in, and routes paste selections back through `PasteEngine`.
final class HistoryPanelController {
    private var panel: NSPanel?
    private let store: ClipboardStore
    private let pasteEngine = PasteEngine()
    private var previouslyActiveApp: NSRunningApplication?

    init(store: ClipboardStore) {
        self.store = store
    }

    func toggle() {
        if let panel, panel.isVisible {
            dismiss()
        } else {
            show()
        }
    }

    func show() {
        previouslyActiveApp = NSWorkspace.shared.frontmostApplication

        let panel = self.panel ?? makePanel()
        self.panel = panel

        positionAtBottomCenter(panel)

        // A non-activating panel CAN become key without its owning app being
        // the active one in theory, but in practice that's unstable: the
        // panel would grab key status for an instant and immediately resign
        // it again (confirmed via Console — repeated order/resign cycles
        // every poll), which made the panel look like it never opened at
        // all. Briefly activating here — same pattern Spotlight/Raycast/
        // Alfred use — and restoring focus afterward (see `dismiss()` and
        // `PasteEngine`) fixes that without permanently stealing focus.
        NSApp.activate()
        panel.makeKeyAndOrderFront(nil)
    }

    /// Hides the panel without touching focus — used when something else
    /// (another app the user clicked into) already took over, which is
    /// exactly when `didResignKeyNotification` fires.
    func hide() {
        panel?.orderOut(nil)
    }

    /// Hides the panel *and* restores focus to whatever was active before it
    /// opened — used when the user backs out without picking anything
    /// (Escape, clicking the same toggle hotkey again).
    private func dismiss() {
        hide()
        previouslyActiveApp?.activate()
    }

    /// Pastes directly without ever showing the panel — used by the ⌘1-9
    /// quick-paste hotkeys.
    func pasteFromHotkey(_ item: ClipboardItem) {
        pasteEngine.paste(item, restoringFocusTo: NSWorkspace.shared.frontmostApplication)
    }

    private func makePanel() -> NSPanel {
        let panel = KeyableBorderlessPanel(
            contentRect: NSRect(x: 0, y: 0, width: 720, height: 140),
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hasShadow = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let rootView = HistoryPanelView(
            store: store,
            onSelect: { [weak self] item in self?.select(item) },
            onDismiss: { [weak self] in self?.dismiss() }
        )
        panel.contentView = NSHostingView(rootView: rootView)

        // Dismiss when the user clicks outside the panel (another app's
        // window, or the desktop) — that's exactly when this panel resigns
        // key, now that it can actually become key at all.
        NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: panel,
            queue: .main
        ) { [weak self] _ in
            self?.hide()
        }

        return panel
    }

    private func positionAtBottomCenter(_ panel: NSPanel) {
        guard let screen = NSScreen.main else { return }
        let screenFrame = screen.visibleFrame
        let panelSize = panel.frame.size
        let x = screenFrame.midX - panelSize.width / 2
        let y = screenFrame.minY + 24
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }

    private func select(_ item: ClipboardItem) {
        hide()
        pasteEngine.paste(item, restoringFocusTo: previouslyActiveApp)
    }
}
