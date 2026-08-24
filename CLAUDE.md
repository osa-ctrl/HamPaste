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
- Distributed outside the Mac App Store — no App Sandbox, so Accessibility
  API and CGEvent paste-simulation work without entitlement restrictions.
  **No paid Apple Developer ID yet** (deliberate — see "Signing & distribution"
  below): releases are unsigned-by-Apple's-standards `.dmg`s on GitHub, and
  Gatekeeper flags them "damaged" on first launch. `README.md` has the
  one-line `xattr` fix to hand to anyone downloading one.
- Public repo: [github.com/osa-ctrl/HamPaste](https://github.com/osa-ctrl/HamPaste).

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
Core/PasteEngine                       — sets pasteboard + simulates ⌘V via CGEvent once
                                          the target app actually reports itself frontmost,
                                          restores focus to the previously active app
Core/ClipboardItemPlainText             — decodes an item's real text (RTF → plain string
                                          via NSAttributedString, not raw RTF markup) for
                                          both PasteEngine and drag
Core/ClipboardItemDrag                  — builds the NSItemProvider a card hands out when
                                          dragged (per-type: RTF+text, TIFF+PNG, real file
                                          URL from its bookmark, text/URL)
Core/AppSourceInfo                      — resolves + caches a clipboard item's source app
                                          (icon, name, an accent color sampled from the
                                          icon itself) for the card header
Core/ImageThumbnailCache                — ImageIO-downsampled preview per image item,
                                          cached by id — decoding a full screenshot on every
                                          card render is exactly the kind of per-frame work
                                          that made the panel hitch
Core/HotKeyManager                     — wraps KeyboardShortcuts for ⌘⇧V and ⌘1-9
Core/HamPasteLog                       — os.Logger channels (`com.hampaste.app`); read with
                                          `/usr/bin/log show --predicate 'subsystem ==
                                          "com.hampaste.app"'` — use the absolute path, `log`
                                          is often shadowed by a shell function/alias
Core/Board                             — user-created "boards" clipboard items can be filed
                                          into (tabs in the panel above the search field);
                                          boarded items are retention-exempt like pins
Core/HamPasteButtonStyle               — shared pill button style (press scale 0.96 + ease-out)
Core/HamPasteMetrics                   — shared spacing/radius/tracking constants
UI/HistoryPanel                        — borderless NSPanel + SwiftUI content (glass
                                          material), bottom-center, briefly activates
                                          the app while shown (see below); slides up/down
                                          off the bottom screen edge rather than fading,
                                          and slides out of the way during a card drag
UI/HistoryPanel/PanelSession           — @Observable open-token the panel's SwiftUI content
                                          watches to reload on each open; the hosting view is
                                          built once and kept, not rebuilt per-open (that
                                          rebuild — right on the frame the open animation
                                          started — was the panel's stutter)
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

- **Signing & distribution — a stable local certificate, deliberately not a
  paid one (yet).** `Scripts/build-app.sh` auto-detects a self-signed,
  non-Apple-issued "HamPaste Local Dev" identity in the login keychain and
  signs with it whenever `DEVELOPER_ID_APPLICATION` isn't set (falling back to
  ad-hoc only if that identity is missing too, e.g. a fresh machine or CI).
  This exists purely so `codesign`'s Designated Requirement keys off a stable
  certificate fingerprint instead of the binary's content hash — ad-hoc
  signing changes on every single rebuild, which reset the Accessibility TCC
  grant constantly during dev (the exact same root cause the Keychain note
  above describes for the AES key). **This does not help distribution** —
  Gatekeeper doesn't trust it on anyone else's Mac, same as ad-hoc. The
  recreate-the-cert recipe is in the script's own header comment. Revisit
  (swap in a real Developer ID + notarization) if this ever needs to reach
  people who aren't comfortable running one Terminal command; the decision to
  skip the $99/year Apple Developer Program for now was explicit, not an
  oversight.
- **Paste timing: wait for real frontmost, not a fixed delay.** `PasteEngine`
  used to `asyncAfter(0.05)` before synthesizing ⌘V, which lost the race
  whenever the target app's activation was slower than that — the keystroke
  landed while HamPaste was still frontmost and went nowhere, reading as "the
  paste half-worked" (content genuinely was on the clipboard; manual ⌘V
  worked; the synthesized one silently didn't). Now it polls
  `NSWorkspace.shared.frontmostApplication` until the target actually reports
  itself frontmost (0.5s timeout) before posting the keystroke. Also: a
  missing Accessibility grant makes `CGEvent.post` fail *completely
  silently* — no error, nothing — which is indistinguishable from a broken
  app; `PasteEngine` now shows an explanatory `NSAlert` (once per launch)
  instead of failing quietly.
- **Rich text's plain-text flavor is decoded, not raw RTF bytes.** Storing
  RTF content and then doing `String(data:encoding:.utf8)` on it for the
  pasteboard's `.string` type produces the literal `{\rtf1\ansi…}` markup —
  it decoded as *a* string, just the wrong one. Both `PasteEngine` and the
  drag provider go through `ClipboardItem.plainTextRepresentation`
  (`NSAttributedString(rtf:documentAttributes:)`) instead.
- **Drag-and-drop mirrors what a paste would produce.** Each item type's
  `NSItemProvider` (built in `ClipboardItemDrag`) registers the same
  representations `PasteEngine.writeToPasteboard` would have put on the
  pasteboard, so dragging a card and pasting it land identical content.
  While a drag is in flight the panel slides off-screen (not ordered out —
  tearing down the drag source's window cancels the session) and comes back
  by polling `NSEvent.pressedMouseButtons`, since neither a local nor global
  `NSEvent` monitor reliably sees the mouse-up inside AppKit's own
  drag-tracking loop. `didResignKeyNotification`'s auto-hide is suppressed
  for the same window during a drag, since a drop hands focus to the
  receiving app and would otherwise fire the auto-hide mid-drag.
- **Card header identifies the source app**, via `AppSourceInfo`: icon, name,
  and an accent color sampled from the icon's own pixels (16×16 downsample,
  averaging only non-transparent, non-neutral pixels so an icon's white/gray
  chrome doesn't wash the sampled hue toward gray). No hardcoded per-app color
  table. Image items render a real `ImageThumbnailCache` preview instead of
  the placeholder word "Image".

## Not yet built

Image/file blob storage on disk (currently images/files round-trip through
memory only — not yet written to a dedicated blob directory as the original
design sketched). Actual paid Apple Developer ID + notarization — currently
an explicit decision to skip it, not a blocker; see "Signing & distribution"
above.

## Packaging

`Scripts/build-app.sh` builds a release binary and assembles
`.build/app/HamPaste.app` (Info.plist with `LSUIElement`, bundled SPM
resource bundles + `Resources/AppIcon.icns`), then codesigns it — see the
"Signing & distribution" design note above for which identity it picks and
why. Set `DEVELOPER_ID_APPLICATION` (and `NOTARY_PROFILE`) once there's a
real Apple Developer ID to codesign/notarize for real; see the script's
header comment for those env vars.

`Scripts/make-dmg.sh` packages the built `.app` into a drag-to-Applications
`.dmg` at `.build/app/HamPaste-<version>.dmg` (version from `HAMPASTE_VERSION`,
default `0.1.0`). Releases are published to GitHub via
`gh release create v<version> .build/app/HamPaste-<version>.dmg ...` —
`README.md` has the install instructions (including the Gatekeeper `xattr`
unblock) that belong in the release notes.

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
5. For debugging reported weirdness, prefer logs over guessing — this has
   repeatedly surfaced real root causes directly (the `canBecomeKeyWindow`
   warning and the resign-key flicker both showed up in Console before any
   code reading found them; so did the `axTrusted=false` line that diagnosed
   a "paste silently does nothing" report down to a stale Accessibility
   grant). Two log sources:
   - `HamPasteLog`'s own `com.hampaste.app` subsystem for app-level
     tracing (hotkey firing, pasteboard writes, paste timing/frontmost state).
     Use the **absolute path** `/usr/bin/log` — plain `log` is commonly
     shadowed by a shell function/alias and silently no-ops or misparses args.
     `/usr/bin/log show --predicate 'subsystem == "com.hampaste.app"' --style
     compact --last Nm`, or `log stream` for a live tail during a manual test.
   - `/usr/bin/log show --predicate 'process == "HamPaste"' --style compact
     --last Nm` (filter out the constant `coreaudio`/`AQME`/xpc noise) for
     system-level behavior the app doesn't log itself (window server, TCC).
6. Every rebuild changes the app's on-disk bytes, and TCC re-checks each
   binary against what it originally granted permission to — **unless** it's
   signed with the stable local identity described in the "Signing &
   distribution" design note, a plain ad-hoc-signed rebuild looks like a new
   app and silently loses the Accessibility grant. If a paste report doesn't
   make sense, check `codesign -dvvv` output for which identity actually
   signed the deployed build before chasing anything else.

## Commands

```
swift build
swift test          # needs full Xcode installed (XCTest isn't in bare CLT)
swift run HamPaste
./Scripts/build-app.sh
./Scripts/make-dmg.sh      # after build-app.sh — packages .build/app/HamPaste.app into a .dmg
```
