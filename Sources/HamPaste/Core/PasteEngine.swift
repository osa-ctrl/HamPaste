import AppKit
import ApplicationServices
import Foundation

/// Puts a clipboard item's content back on the system pasteboard and
/// simulates ⌘V in whichever app was active before the history panel
/// appeared. Requires Accessibility permission (CGEvent posting) — this only
/// works because HamPaste ships outside the Mac App Store, unsandboxed.
struct PasteEngine {
    func paste(_ item: ClipboardItem, restoringFocusTo app: NSRunningApplication?) {
        let trusted = AXIsProcessTrusted()
        HamPasteLog.paste.info(
            """
            paste requested: type=\(String(describing: item.type), privacy: .public) \
            bytes=\(item.content.count, privacy: .public) \
            target=\(app?.bundleIdentifier ?? "nil", privacy: .public) \
            axTrusted=\(trusted, privacy: .public)
            """
        )

        writeToPasteboard(item)

        // Read straight back out: `writeToPasteboard` clears the pasteboard
        // before writing, so a write that silently produced nothing leaves the
        // clipboard *emptier than before* — which is indistinguishable, from
        // the outside, from "the hotkey never fired".
        let readback = NSPasteboard.general.string(forType: .string)
        HamPasteLog.paste.info(
            "pasteboard after write: types=\(NSPasteboard.general.types?.map(\.rawValue).joined(separator: ",") ?? "none", privacy: .public) stringLength=\(readback?.count ?? -1, privacy: .public)"
        )

        // Posting a CGEvent without Accessibility permission fails *silently*:
        // no error, no exception, the keystroke simply never reaches anyone.
        // From the user's side that's indistinguishable from a broken app —
        // the content really is on the clipboard, so ⌘V by hand works, which
        // makes it look like the paste "half worked". Say so instead.
        guard trusted else {
            HamPasteLog.paste.error("not trusted for Accessibility — cannot synthesize ⌘V; content left on the clipboard")
            Self.warnAboutMissingAccessibility()
            return
        }

        guard let app else {
            Self.simulateCommandV()
            return
        }

        app.activate()

        // Activation is asynchronous: the old code guessed at it with a fixed
        // 50ms delay, which loses the race whenever the target app takes
        // longer to come back to the front — the ⌘V then lands while HamPaste
        // is still frontmost and goes nowhere. Waiting for the app to actually
        // report itself frontmost removes the guess.
        Self.whenFrontmost(app) { becameFrontmost in
            HamPasteLog.paste.info(
                "synthesizing ⌘V; target became frontmost=\(becameFrontmost, privacy: .public)"
            )
            Self.simulateCommandV()
        }
    }

    /// Polls until `app` is frontmost, then calls `completion` after a short
    /// settle delay.
    ///
    /// Being frontmost isn't quite enough on its own — the app still has to
    /// restore its key window and first responder, and a keystroke delivered
    /// in that gap lands on no text field. The extra beat covers that, and the
    /// timeout means a target that never comes forward still gets its ⌘V
    /// attempt rather than the paste vanishing.
    private static func whenFrontmost(
        _ app: NSRunningApplication,
        timeout: TimeInterval = 0.5,
        completion: @escaping (Bool) -> Void
    ) {
        let deadline = Date().addingTimeInterval(timeout)

        func poll() {
            if NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) { completion(true) }
                return
            }
            guard Date() < deadline else {
                HamPasteLog.paste.error(
                    "timed out waiting for \(app.bundleIdentifier ?? "target", privacy: .public) to become frontmost"
                )
                completion(false)
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.01) { poll() }
        }

        poll()
    }

    /// Shown at most once per launch — a paste that can't synthesize ⌘V is
    /// worth explaining, but not worth an alert on every single attempt.
    private static var hasWarnedAboutAccessibility = false

    private static func warnAboutMissingAccessibility() {
        guard !hasWarnedAboutAccessibility else { return }
        hasWarnedAboutAccessibility = true

        let alert = NSAlert()
        alert.messageText = "HamPaste needs Accessibility permission"
        alert.informativeText = """
            Your clipboard item was copied, but HamPaste can't paste it for you \
            until it's allowed to control your computer. Press ⌘V to paste it now.

            If HamPaste is already listed under Accessibility, remove it with the \
            “−” button and add it again — the permission is tied to the app's \
            signature, which changes each time the app is rebuilt.
            """
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Open System Settings…")
        alert.addButton(withTitle: "Later")

        if alert.runModal() == .alertFirstButtonReturn {
            let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
            NSWorkspace.shared.open(url)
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
            // Decoded, not the raw RTF bytes — see `plainTextRepresentation`.
            if let string = item.plainTextRepresentation {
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
        guard let source = CGEventSource(stateID: .hidSystemState) else {
            HamPasteLog.paste.error("CGEventSource(.hidSystemState) was nil — cannot synthesize ⌘V")
            return
        }
        let vKeyCode: CGKeyCode = 0x09
        guard
            let keyDown = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: true),
            let keyUp = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: false)
        else {
            HamPasteLog.paste.error("CGEvent creation returned nil — cannot synthesize ⌘V")
            return
        }
        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
        HamPasteLog.paste.info("posted ⌘V key events")
    }
}
