# FastPaste

macOS clipboard manager: menu bar app + global hotkey (⌘⇧V) that shows a
bottom horizontal panel of clipboard history for one-click paste.

## Stack

- Swift 6 / SwiftUI (macOS 14 Sonoma+), AppKit bridges where SwiftUI can't reach
  (NSPanel, CGEvent, Accessibility).
- Swift Package Manager project (no `.xcodeproj`) — build/run/test from the CLI.
- Dependencies: [GRDB.swift](https://github.com/groue/GRDB.swift) (SQLite),
  [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) (global hotkeys).
- Distributed outside the Mac App Store (Developer ID + notarization) — no
  App Sandbox, so Accessibility API and CGEvent paste-simulation work without
  entitlement restrictions.

## Architecture

```
FastPasteApp (App, MenuBarExtra)      — menu bar icon + menu (Settings/Quit)
Core/ClipboardMonitor                  — polls NSPasteboard.changeCount (no native
                                          change-notification API exists on macOS)
Core/PrivacyFilter                     — drops items flagged concealed/transient
                                          (org.nspasteboard.*), and blacklisted apps
Core/ClipboardStore                    — GRDB-backed history CRUD, pin, retention limit
Core/ContentEncryptor                  — AES-GCM encrypts item content at rest;
                                          key lives in Keychain, not on disk
Core/PasteEngine                       — sets pasteboard + simulates ⌘V via CGEvent,
                                          restores focus to the previously active app
Core/HotKeyManager                     — wraps KeyboardShortcuts for ⌘⇧V and ⌘1-9
UI/HistoryPanel                        — borderless NSPanel + SwiftUI content (glass
                                          material), bottom-center, non-activating
UI/Settings                            — General / Shortcuts / Privacy / About tabs
```

## Design decisions worth knowing

- **Encryption**: the design conversation proposed SQLCipher for whole-database
  encryption. Implemented instead as **per-field AES-GCM on the `content` blob**
  via `ContentEncryptor`, keyed from Keychain. Reason: SQLCipher has no
  official SPM package, and per-field encryption protects the actually
  sensitive data (clipboard content) while keeping metadata (timestamps, type,
  pin state) queryable without a decrypt-the-whole-DB step. Revisit if a real
  SQLCipher SPM package becomes available and whole-DB encryption is required.
- **Dedup**: re-copying content that's already in history bumps the existing
  row to the top instead of creating a duplicate (matched by `contentHash`,
  SHA-256 of the raw content).
- **Retention**: pinned items never count against the configurable history
  limit (default 50, range 20–200 in Settings).
- **Menu bar / panel icon**: placeholder SF Symbol (`doc.on.clipboard`) until
  the hamster mascot assets are supplied by the user — swap in
  `Resources/Mascot/` once available (menu bar icon, onboarding, empty state,
  Settings "About" tab).
- **No App Sandbox**: distribution is outside the Mac App Store specifically
  so the app can request Accessibility permission and use CGEvent for
  auto-paste. Don't add sandbox entitlements without re-checking this still
  holds.

## Not yet built

Settings UI, onboarding flow, app icon/bundle packaging (`.app` + codesign +
notarization), image/file blob storage on disk. Core pipeline (monitor →
privacy filter → store → panel → paste) is the current focus.

## Commands

```
swift build
swift test
swift run FastPaste
```
