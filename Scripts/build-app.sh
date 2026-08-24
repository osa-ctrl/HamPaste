#!/bin/bash
# Assembles a signed, notarized HamPaste.app from a release SPM build.
#
# Usage:
#   ./Scripts/build-app.sh
#
# Env vars (all optional — omitting them still produces a properly-signed
# .app on this machine, see LOCAL_DEV_IDENTITY below):
#   DEVELOPER_ID_APPLICATION   Codesign identity, e.g. "Developer ID Application: Jane Doe (TEAMID1234)"
#                               Find yours with: security find-identity -v -p codesigning
#   NOTARY_PROFILE              Name of a keychain profile created once via:
#                                 xcrun notarytool store-credentials "hampaste-notary" \
#                                   --apple-id you@example.com --team-id TEAMID1234 --password app-specific-password
#                               If set (and DEVELOPER_ID_APPLICATION is set), the script
#                               also notarizes and staples the app.
set -euo pipefail
cd "$(dirname "$0")/.."

APP_NAME="HamPaste"
BUNDLE_ID="com.hampaste.app"
BUILD_DIR=".build/release"
OUT_DIR=".build/app"
APP_BUNDLE="$OUT_DIR/$APP_NAME.app"
VERSION="${HAMPASTE_VERSION:-0.1.0}"

# A self-signed, non-Apple-issued identity used only so local builds have a
# *stable* code signature — see the Keychain/FileKeyStore note in CLAUDE.md.
# Ad-hoc signing (`codesign -s -`) hashes the binary's contents, so every
# rebuild during dev looks like a new app to TCC and re-prompts for
# Accessibility (and would re-prompt for Keychain access too, were the key
# store not already switched to FileKeyStore for the same reason). Signing
# with any real certificate instead — even a self-signed one nobody else
# trusts — gives codesign's Designated Requirement a stable certificate
# fingerprint to key off of instead of the content hash, so grants survive
# rebuilds. This does NOT help distribution: Gatekeeper won't trust it on
# anyone else's Mac. Only used when DEVELOPER_ID_APPLICATION isn't set.
#
# Recreate it (once per machine) if `security find-identity -v -p codesigning`
# doesn't list it:
#   openssl req -x509 -newkey rsa:2048 -keyout key.pem -out cert.pem -days 3650 -nodes \
#     -subj "/CN=HamPaste Local Dev" \
#     -addext "extendedKeyUsage=critical,codeSigning" \
#     -addext "keyUsage=critical,digitalSignature" \
#     -addext "basicConstraints=critical,CA:false"
#   openssl pkcs12 -export -in cert.pem -inkey key.pem -out cert.p12 -passout pass:hampastelocal -legacy
#   security import cert.p12 -k ~/Library/Keychains/login.keychain-db -P hampastelocal -T /usr/bin/codesign -A
#   security add-trusted-cert -p codeSign -k ~/Library/Keychains/login.keychain-db cert.pem   # prompts for your password
LOCAL_DEV_IDENTITY="HamPaste Local Dev"

echo "==> Building release binary"
swift build -c release

echo "==> Assembling $APP_NAME.app"
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

cp "$BUILD_DIR/$APP_NAME" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

# Bundle any SwiftPM resource bundles (GRDB, KeyboardShortcuts, ...) that the
# release build produced, so Bundle.module lookups resolve at runtime.
for bundle in "$BUILD_DIR"/*.bundle; do
  [ -d "$bundle" ] && cp -R "$bundle" "$APP_BUNDLE/Contents/Resources/"
done

if [ -f "Resources/AppIcon.icns" ]; then
  cp "Resources/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
fi

cat > "$APP_BUNDLE/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundleDisplayName</key>
    <string>$APP_NAME</string>
    <key>CFBundleIdentifier</key>
    <string>$BUNDLE_ID</string>
    <key>CFBundleExecutable</key>
    <string>$APP_NAME</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundleVersion</key>
    <string>$VERSION</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>© $(date +%Y) HamPaste</string>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
PLIST

echo "==> Wrote $APP_BUNDLE"

if [ -n "${DEVELOPER_ID_APPLICATION:-}" ]; then
  echo "==> Codesigning with: $DEVELOPER_ID_APPLICATION"
  codesign --deep --force --options runtime \
    --sign "$DEVELOPER_ID_APPLICATION" \
    "$APP_BUNDLE"
  codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"

  if [ -n "${NOTARY_PROFILE:-}" ]; then
    echo "==> Zipping for notarization"
    ZIP_PATH="$OUT_DIR/$APP_NAME.zip"
    ditto -c -k --keepParent "$APP_BUNDLE" "$ZIP_PATH"

    echo "==> Submitting to notarytool (profile: $NOTARY_PROFILE)"
    xcrun notarytool submit "$ZIP_PATH" --keychain-profile "$NOTARY_PROFILE" --wait

    echo "==> Stapling notarization ticket"
    xcrun stapler staple "$APP_BUNDLE"
  else
    echo "==> Skipping notarization (set NOTARY_PROFILE to enable)"
  fi
elif security find-identity -v -p codesigning 2>/dev/null | grep -q "$LOCAL_DEV_IDENTITY"; then
  echo "==> No DEVELOPER_ID_APPLICATION set — signing with local dev identity: $LOCAL_DEV_IDENTITY"
  codesign --deep --force --sign "$LOCAL_DEV_IDENTITY" "$APP_BUNDLE"
  codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"
else
  # Last resort: ad-hoc still beats a fully unsigned binary (see
  # LOCAL_DEV_IDENTITY above for why), it just won't hold permissions across
  # rebuilds the way a real identity does.
  echo "==> No DEVELOPER_ID_APPLICATION or local dev identity found — ad-hoc signing for local testing only"
  codesign --deep --force -s - "$APP_BUNDLE"
fi

echo "==> Done: $APP_BUNDLE"
