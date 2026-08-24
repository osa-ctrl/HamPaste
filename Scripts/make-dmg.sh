#!/bin/bash
# Packages the already-built HamPaste.app (see build-app.sh) into a
# distributable .dmg: a drag-to-Applications installer, the standard shape
# for a Mac app that isn't going through the App Store.
#
# Usage:
#   ./Scripts/build-app.sh && ./Scripts/make-dmg.sh
set -euo pipefail
cd "$(dirname "$0")/.."

APP_NAME="HamPaste"
OUT_DIR=".build/app"
APP_BUNDLE="$OUT_DIR/$APP_NAME.app"
VERSION="${HAMPASTE_VERSION:-0.1.0}"
DMG_PATH="$OUT_DIR/$APP_NAME-$VERSION.dmg"
STAGING_DIR="$OUT_DIR/dmg-staging"

if [ ! -d "$APP_BUNDLE" ]; then
  echo "error: $APP_BUNDLE not found — run ./Scripts/build-app.sh first" >&2
  exit 1
fi

echo "==> Staging DMG contents"
rm -rf "$STAGING_DIR" "$DMG_PATH"
mkdir -p "$STAGING_DIR"
cp -R "$APP_BUNDLE" "$STAGING_DIR/"
ln -s /Applications "$STAGING_DIR/Applications"

echo "==> Building $DMG_PATH"
hdiutil create -volname "$APP_NAME" \
  -srcfolder "$STAGING_DIR" \
  -ov -format UDZO \
  "$DMG_PATH"

rm -rf "$STAGING_DIR"

echo "==> Done: $DMG_PATH"
echo
echo "This .dmg is not notarized (no Apple Developer ID — see CLAUDE.md)."
echo "Anyone downloading it via a browser will hit Gatekeeper's \"is damaged\""
echo "warning on first launch. Give them the unblock command from README.md."
