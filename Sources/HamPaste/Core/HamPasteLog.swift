import OSLog

/// Unified-logging channels for the app.
///
/// This project can't be run under a debugger here (Command Line Tools only,
/// no Xcode.app), so `log show --predicate 'subsystem == "com.hampaste.app"'`
/// is the primary way to see what the app actually did — CLAUDE.md's dev loop
/// already leans on Console output for diagnosing UI behavior, but until now
/// the app emitted nothing of its own to find there.
enum HamPasteLog {
    /// The paste path: panel selection → pasteboard write → focus restore →
    /// synthesized ⌘V. Every step logs, because a failure anywhere in that
    /// chain looks identical from the outside (nothing gets pasted).
    static let paste = Logger(subsystem: "com.hampaste.app", category: "paste")

    /// Global hotkey registration and firing (⌘⇧V, ⌘1-9). Registration can
    /// fail silently when another app already owns a combination, which looks
    /// identical to "the app ignored my keypress".
    static let hotkeys = Logger(subsystem: "com.hampaste.app", category: "hotkeys")
}
