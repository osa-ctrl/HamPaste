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
            hide()
        } else {
            show()
        }
    }

    func show() {
        previouslyActiveApp = NSWorkspace.shared.frontmostApplication

        let panel = self.panel ?? makePanel()
        self.panel = panel

        positionAtBottomCenter(panel)
        panel.makeKeyAndOrderFront(nil)
    }

    func hide() {
        panel?.orderOut(nil)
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
            onDismiss: { [weak self] in self?.hide() }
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
