import Foundation
import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    static let togglePanel = Self("togglePanel", default: .init(.v, modifiers: [.command, .shift]))

    static let pasteSlots: [Self] = [
        Self("pasteSlot1", default: .init(.one, modifiers: [.command])),
        Self("pasteSlot2", default: .init(.two, modifiers: [.command])),
        Self("pasteSlot3", default: .init(.three, modifiers: [.command])),
        Self("pasteSlot4", default: .init(.four, modifiers: [.command])),
        Self("pasteSlot5", default: .init(.five, modifiers: [.command])),
        Self("pasteSlot6", default: .init(.six, modifiers: [.command])),
        Self("pasteSlot7", default: .init(.seven, modifiers: [.command])),
        Self("pasteSlot8", default: .init(.eight, modifiers: [.command])),
        Self("pasteSlot9", default: .init(.nine, modifiers: [.command])),
    ]
}

/// Wires global hotkeys (⌘⇧V to toggle the panel, ⌘1-9 to paste a specific
/// slot without opening the panel) via the KeyboardShortcuts package, which
/// also supplies the shortcut-recorder UI used in Settings.
final class HotKeyManager {
    func start(onTogglePanel: @escaping () -> Void, onPasteSlot: @escaping (Int) -> Void) {
        KeyboardShortcuts.onKeyUp(for: .togglePanel) {
            HamPasteLog.hotkeys.info("togglePanel hotkey fired")
            onTogglePanel()
        }
        HamPasteLog.hotkeys.info(
            "registered togglePanel: \(KeyboardShortcuts.getShortcut(for: .togglePanel).map(String.init(describing:)) ?? "none", privacy: .public)"
        )

        for (index, name) in KeyboardShortcuts.Name.pasteSlots.enumerated() {
            KeyboardShortcuts.onKeyUp(for: name) {
                HamPasteLog.hotkeys.info("pasteSlot hotkey fired: slot=\(index + 1, privacy: .public)")
                onPasteSlot(index)
            }
            HamPasteLog.hotkeys.info(
                "registered \(name.rawValue, privacy: .public): \(KeyboardShortcuts.getShortcut(for: name).map(String.init(describing:)) ?? "none", privacy: .public)"
            )
        }
    }
}
