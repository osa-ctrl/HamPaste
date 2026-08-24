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
                                          key lives in a 0600 file under Application
                                          Support, not the Keychain (see below)
Core/PasteEngine                       — sets pasteboard + simulates ⌘V via CGEvent,
                                          restores focus to the previously active app
Core/HotKeyManager                     — wraps KeyboardShortcuts for ⌘⇧V and ⌘1-9
UI/HistoryPanel                        — borderless NSPanel + SwiftUI content (glass
                                          material), bottom-center, briefly activates
                                          the app while shown (see below)
UI/Settings                            — NavigationSplitView sidebar (General / Shortcuts /
                                          Privacy / About), each pane a Form(.grouped),
                                          bound to Core/AppSettings (UserDefaults-backed)
UI/Onboarding                          — 4-page first-launch flow in a plain NSWindow
                                          (welcome, Accessibility permission, hotkey, done),
                                          HamPastePalette gradient background + mascot
Core/AppSettings                       — @Observable UserDefaults-backed settings, single
                                          source of truth read by Monitor/Store/HotKeyManager
Core/LoginItemManager                  — SMAppService wrapper for "launch at login"
Core/Mascot                            — loads bundled hamster PNGs; see mascot bullet below
Core/HamPastePalette                   — brand colors, k-means-sampled from the mascot art
                                          (cream/sand/gold/leather/espresso/blush); applied
                                          via .tint() in Settings, accents in the panel,
                                          background gradient in onboarding
```

## Design decisions worth knowing

- **Encryption**: the design conversation proposed SQLCipher for whole-database
  encryption. Implemented instead as **per-field AES-GCM on the `content` blob**
  via `ContentEncryptor`, keyed from `FileKeyStore` (not Keychain). Reason:
  SQLCipher has no official SPM package, and per-field encryption protects the
  actually sensitive data (clipboard content) while keeping metadata
  (timestamps, type, pin state) queryable without a decrypt-the-whole-DB step.
  Revisit if a real SQLCipher SPM package becomes available and whole-DB
  encryption is required.
- **Key storage: file, not Keychain.** Originally the AES key lived in the
  Keychain (`KeychainKeyStore`, still gone from git history if you need it
  back). Keychain's "trust this app" ACL is keyed to the app's exact code
  signature — ad-hoc signing (`codesign -s -`, what you get without a paid
  Developer ID) hashes the binary's *contents*, so every rebuild during dev
  looked like a new app and re-prompted for the login password on every
  single launch. Switched to `FileKeyStore`: a 256-bit key in a 0600 file
  under `~/Library/Application Support/HamPaste/contentKey`, readable only by
  this user account — a fine local threat model for a clipboard manager.
  Revisit once the app has a real Developer ID signature, at which point the
  Keychain ACL will actually stay stable across rebuilds and re-adding
  `KeychainKeyStore` (still conforms to the same `KeyStore` protocol) is a
  one-line swap in `ContentEncryptor.init`.
- **Dedup**: re-copying content that's already in history bumps the existing
  row to the top instead of creating a duplicate (matched by `contentHash`,
  SHA-256 of the raw content).
- **Retention**: pinned items never count against the configurable history
  limit (default 50, range 20–200 in Settings).
- **Mascot art**: `Core/Mascot.swift` loads PNGs bundled under
  `Sources/HamPaste/Mascot/` (SPM resource, declared in `Package.swift`).
  `.menuBarIcon` is a separately-cropped, tightly-bboxed asset — the
  full-illustration poses have too much transparent padding to read at 18pt,
  and `Mascot.nsImage` explicitly sets `NSImage.size` for it since
  `MenuBarExtra` doesn't reliably honor a SwiftUI `.frame()` on a custom
  label image (the underlying `NSImage.size` is what actually controls the
  rendered status-item size).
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
  reachable again anytime via the Settings → Shortcuts hint text. It calls
  `AXIsProcessTrustedWithOptions` (with the prompt flag) rather than plain
  `AXIsProcessTrusted()` when the user taps the button — the plain call only
  *reads* trust status, it never registers the app in System Settings →
  Accessibility at all, so the app would never even show up in that list.
- **History panel briefly activates the app.** `HistoryPanelController`'s
  panel is a custom `KeyableBorderlessPanel` (overrides `canBecomeKey`/
  `canBecomeMain` — plain borderless windows return `NO` there by default,
  which silently breaks keyboard input and text-field focus). Even with that
  fix, a `.nonactivatingPanel` shown from an app that's never `NSApp.activate()`d
  turned out to be unstable in practice: the OS kept handing key status back
  to whatever app actually was frontmost, which instantly tripped the
  `didResignKeyNotification`-based auto-dismiss — the panel would flash open
  and vanish, looking like it never opened, and the CGEvent-simulated ⌘V
  landed with no valid paste target (AppKit's audible `NSBeep()`). Fixed by
  calling `NSApp.activate()` in `show()` (same pattern Raycast/Alfred/
  Spotlight use) and restoring focus to whatever was active before on every
  *explicit* dismiss path (Escape, re-toggle) via a private `dismiss()` — the
  resignKey-triggered auto-hide path just orders out, since something else
  already took over focus in that case.

## Not yet built

Image/file blob storage on disk (currently images/files round-trip through
memory only — not yet written to a dedicated blob directory as the original
design sketched), actual Developer ID signing/notarization (the script in
`Scripts/build-app.sh` does it, but needs your Apple Developer certificate +
credentials to run for real — until then it ad-hoc signs, see the Keychain
note above for why that matters).

## Packaging

`Scripts/build-app.sh` builds a release binary, assembles
`.build/app/HamPaste.app` (Info.plist with `LSUIElement`, bundled SPM
resource bundles + `Resources/AppIcon.icns`), and — if you set the right env
vars — codesigns and notarizes it. Without `DEVELOPER_ID_APPLICATION` set it
still ad-hoc signs (`codesign -s -`) rather than leaving the app fully
unsigned — see the Keychain/`FileKeyStore` design note above for why that
matters. See the script's header comment for the env vars
(`DEVELOPER_ID_APPLICATION`, `NOTARY_PROFILE`) and how to obtain them.

## Testing / dev loop (this machine has no Xcode.app)

This dev environment only has Command Line Tools, not full Xcode — so
`swift test` doesn't work (no XCTest) and there's no Accessibility/screenshot
access to actually see the running UI. The verification loop that's
actually been used throughout this project:

1. `swift build` — fast sanity check, catches compile errors.
2. `./Scripts/build-app.sh` — full release build + `.app` bundle.
3. Copy it into `/Applications` (overwriting the old one):
   ```
   rm -rf "/Applications/HamPaste.app"
   cp -R ".build/app/HamPaste.app" "/Applications/HamPaste.app"
   ```
4. The user launches/quits it themselves and reports back what they see —
   **don't quit a running instance without asking first** if one might
   already be open from a previous test; ask, or just deploy the new build
   and let them relaunch when ready.
5. For debugging reported UI weirdness, `log show --predicate 'process ==
   "HamPaste"' --style compact --last Nm` (filter out the constant
   `coreaudio`/`AQME`/xpc noise) has repeatedly surfaced real root causes
   directly — e.g. the `canBecomeKeyWindow` warning and the resign-key
   flicker both showed up there before any code reading found them. Prefer
   checking logs over guessing when something visual is reported broken.

## Commands

```
swift build
swift test          # needs full Xcode installed (XCTest isn't in bare CLT)
swift run HamPaste
./Scripts/build-app.sh
```
