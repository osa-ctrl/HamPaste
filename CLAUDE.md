# HamPaste

macOS clipboard manager: menu bar app + global hotkey (⌘⇧V) that shows a
bottom horizontal panel of clipboard history for one-click paste.

## Stack

- Swift 6 / SwiftUI (macOS 14 Sonoma+), AppKit bridges where SwiftUI can't reach
  (NSPanel, CGEvent, Accessibility).
- Swift Package Manager project (no `.xcodeproj`) — build/run/test from the CLI.
- Dependencies: [GRDB.swift](https://github.com/groue/GRDB.swift) (SQLite),
  [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) (global hotkeys),
  **pinned to `1.0.0`** — newer releases use `#Preview` macros that need a
  full Xcode.app (the `PreviewsMacros` plugin isn't in bare Command Line
  Tools), which this dev environment doesn't have. Bump the pin once you're
  building with full Xcode installed and want newer Recorder features.
- Distributed outside the Mac App Store (Developer ID + notarization) — no
  App Sandbox, so Accessibility API and CGEvent paste-simulation work without
  entitlement restrictions.

## Architecture

```
HamPasteApp (App, MenuBarExtra)      — menu bar icon + menu (Settings/Quit)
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
UI/Settings                            — General / Shortcuts / Privacy / About tabs,
                                          bound to Core/AppSettings (UserDefaults-backed)
UI/Onboarding                          — 4-page first-launch flow in a plain NSWindow
                                          (welcome, Accessibility permission, hotkey, done)
Core/AppSettings                       — @Observable UserDefaults-backed settings, single
                                          source of truth read by Monitor/Store/HotKeyManager
Core/LoginItemManager                  — SMAppService wrapper for "launch at login"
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
- **Menu bar / panel icon**: placeholder SF Symbol (`doc.on.clipboard` in the
  menu bar, `hare.fill` in onboarding/empty-state/About) until the hamster
  mascot assets are supplied — see "Mascot assets needed" below for exactly
  what to hand over and where each piece plugs in.
- **No App Sandbox**: distribution is outside the Mac App Store specifically
  so the app can request Accessibility permission and use CGEvent for
  auto-paste. Don't add sandbox entitlements without re-checking this still
  holds.
- **Settings persistence**: `AppSettings` (`@Observable`, UserDefaults-backed)
  is the single source of truth, read via injected closures by
  `ClipboardMonitor` (blacklist, excluded types) and directly by `AppDelegate`
  / `SettingsView`. `ClipboardStore.historyLimit` is a separate settable var
  kept in sync by `GeneralSettingsTab`'s `onChange`, not read from
  `AppSettings` directly — keeps the store unit-testable without touching the
  global settings singleton.
- **Onboarding**: gated by `AppSettings.hasCompletedOnboarding`, shown once on
  first launch from `AppDelegate.applicationDidFinishLaunching`. The
  Accessibility page polls `AXIsProcessTrusted()` every second while visible
  instead of blocking — granting permission is optional at onboarding time,
  reachable again anytime via the Settings → Shortcuts hint text.

## Mascot assets needed

Once you generate the hamster, hand over these (transparent-background PNGs
unless noted) and they'll be wired into the spots already stubbed with
placeholders:

1. **Menu bar icon** — a small monochrome/template-style glyph (renders in
   both light/dark menu bars). ~22×22pt @1x/2x/3x, or one crisp vector-ish
   source I can downsample. Goes in `HamPasteApp.swift`'s `MenuBarExtra`
   (replacing `systemImage: "doc.on.clipboard"`).
2. **Full-color mascot pose** — one friendly "idle" hamster illustration, used
   in three places: onboarding welcome page, the empty-state in the history
   panel, and the About tab. A single square-ish image (e.g. 512×512) works
   for all three if I can crop/scale it; if you want a distinct pose per spot
   (e.g. waving hello vs. sleeping/empty tray for empty-state) even better,
   but one pose is enough to start.
3. **App icon set** — the full macOS icon (I'll need it at 1024×1024, I can
   generate the smaller `.iconset` sizes and `.icns` from that one file via
   `iconutil`). Goes in `Scripts/build-app.sh`'s bundling step
   (`Contents/Resources/AppIcon.icns`, already TODO-commented there).

Format: PNG with transparency, sRGB. Drop the files anywhere in the repo (or
just attach them in chat) and point out which is which — I'll place them and
wire up the references.

## Not yet built

Image/file blob storage on disk (currently images/files round-trip through
memory only — not yet written to a dedicated blob directory as the original
design sketched), the hamster mascot itself, actual Developer ID signing/
notarization (the script in `Scripts/build-app.sh` does it, but needs your
Apple Developer certificate + credentials to run for real).

## Packaging

`Scripts/build-app.sh` builds a release binary, assembles
`.build/app/HamPaste.app` (Info.plist with `LSUIElement`, bundled SPM
resource bundles), and — if you set the right env vars — codesigns and
notarizes it. Verified locally: produces a valid, launchable unsigned `.app`.
See the script's header comment for the env vars
(`DEVELOPER_ID_APPLICATION`, `NOTARY_PROFILE`) and how to obtain them.

## Commands

```
swift build
swift test          # needs full Xcode installed (XCTest isn't in bare CLT)
swift run HamPaste
./Scripts/build-app.sh
```
