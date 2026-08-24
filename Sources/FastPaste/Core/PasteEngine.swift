import AppKit
import Foundation

/// Puts a clipboard item's content back on the system pasteboard and
/// simulates ⌘V in whichever app was active before the history panel
/// appeared. Requires Accessibility permission (CGEvent posting) — this only
/// works because FastPaste ships outside the Mac App Store, unsandboxed.
struct PasteEngine {
    func paste(_ item: ClipboardItem, restoringFocusTo app: NSRunningApplication?) {
        writeToPasteboard(item)

        app?.activate()

        // Give the target app a beat to become key before synthesizing the
        // keystroke, otherwise ⌘V can land on the wrong window.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            Self.simulateCommandV()
        }
    }

    private func writeToPasteboard(_ item: ClipboardItem) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        switch item.type {
        case .text:
            if let string = String(data: item.content, encoding: .utf8) {
                pasteboard.setString(string, forType: .string)
            }
        case .richText:
            pasteboard.setData(item.content, forType: .rtf)
            if let string = String(data: item.content, encoding: .utf8) {
                pasteboard.setString(string, forType: .string)
            }
        case .image:
            pasteboard.setData(item.content, forType: .tiff)
        case .url:
            if let string = String(data: item.content, encoding: .utf8) {
                pasteboard.setString(string, forType: .URL)
                pasteboard.setString(string, forType: .string)
            }
        case .file:
            var isStale = false
            if let url = try? URL(resolvingBookmarkData: item.content, bookmarkDataIsStale: &isStale) {
                pasteboard.writeObjects([url as NSURL])
            }
        }
    }

    private static func simulateCommandV() {
        guard let source = CGEventSource(stateID: .hidSystemState) else { return }
        let vKeyCode: CGKeyCode = 0x09
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: true)
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: false)
        keyDown?.flags = .maskCommand
        keyUp?.flags = .maskCommand
        keyDown?.post(tap: .cghidEventTap)
        keyUp?.post(tap: .cghidEventTap)
    }
}
