# HamPaste

A macOS clipboard manager: a menu bar app plus a global hotkey (⌘⇧V) that
shows a bottom panel of your clipboard history for one-click paste — or drag
a card straight into another app.

## Install

1. Download the latest `.dmg` from [Releases](../../releases).
2. Open it and drag **HamPaste** into **Applications**.
3. **First launch will say "HamPaste is damaged and can't be opened."** This
   isn't actually true — see below for why, and the one-line fix.
4. Open **System Settings → Privacy & Security → Accessibility** and turn on
   HamPaste. This is what lets it paste for you (simulating ⌘V) instead of
   just copying to your clipboard.

### Why the "damaged" warning, and how to get past it

HamPaste isn't distributed through the App Store, and it isn't signed with a
paid Apple Developer ID ($99/year) either — this is a small side project, not
a funded product. macOS's Gatekeeper flags *any* app downloaded from a
browser that isn't notarized by Apple, and its wording for that case is
misleadingly alarming. The app isn't corrupted; nothing was tampered with.

To open it anyway, run this once per download in Terminal:

```
xattr -cr /Applications/HamPaste.app
```

Then open HamPaste normally. You'll only need to do this again the next time
you download a *new* version — each download gets flagged fresh by the
browser.

If you'd rather not use Terminal at all: open it once (get the "damaged"
message), then go to **System Settings → Privacy & Security**, scroll down,
and there should be a note about HamPaste being blocked with an **Open
Anyway** button.

## Building from source

```
swift build                 # sanity check — needs Command Line Tools, not full Xcode
./Scripts/build-app.sh      # release build + signed .app bundle
./Scripts/make-dmg.sh       # packages the .app into a distributable .dmg
```

See `CLAUDE.md` for the full architecture writeup, design decisions, and the
local dev-signing setup that keeps Accessibility permission from resetting on
every rebuild.
