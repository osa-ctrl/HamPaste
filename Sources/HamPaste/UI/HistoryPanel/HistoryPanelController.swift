import AppKit
import SwiftUI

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
        let panel = NSPanel(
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
