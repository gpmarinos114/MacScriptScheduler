#!/bin/bash
# Creates a distributable MacScheduler.dmg
# Usage:  ./make_dmg.sh
# Output: MacScheduler.dmg  (in this directory)

set -e
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

APP_NAME="MacScheduler"
APP_BUNDLE="$SCRIPT_DIR/$APP_NAME.app"
DMG_OUT="$SCRIPT_DIR/$APP_NAME.dmg"
DMG_TMP="$SCRIPT_DIR/.dmg_staging"
BINARY_NAME="MacScheduler"
VERSION="1.0"

# ── 1. Build release binary ──────────────────────────────────────────────────
echo "▶ Building $APP_NAME $VERSION (release)…"
swift build -c release

BINARY="$SCRIPT_DIR/.build/release/$BINARY_NAME"

# ── 2. Assemble .app bundle ───────────────────────────────────────────────────
echo "▶ Assembling $APP_NAME.app…"
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$BINARY"           "$APP_BUNDLE/Contents/MacOS/$BINARY_NAME"
cp "$SCRIPT_DIR/Info.plist" "$APP_BUNDLE/Contents/Info.plist"

# Embed the app icon if one exists
if [ -f "$SCRIPT_DIR/AppIcon.icns" ]; then
    cp "$SCRIPT_DIR/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
    /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string AppIcon" \
        "$APP_BUNDLE/Contents/Info.plist" 2>/dev/null || true
fi

# ── 3. Ad-hoc sign ────────────────────────────────────────────────────────────
echo "▶ Ad-hoc signing…"
codesign --force --deep --sign - "$APP_BUNDLE"
echo "   Signed OK"

# ── 4. Stage DMG contents ─────────────────────────────────────────────────────
echo "▶ Staging DMG contents…"
rm -rf "$DMG_TMP"
mkdir -p "$DMG_TMP"
cp -R "$APP_BUNDLE" "$DMG_TMP/$APP_NAME.app"
ln -s /Applications "$DMG_TMP/Applications"

# ── 5. Create writable temp DMG ───────────────────────────────────────────────
echo "▶ Creating DMG…"
DMG_TEMP_RW="$SCRIPT_DIR/.tmp_rw.dmg"
rm -f "$DMG_TEMP_RW" "$DMG_OUT"

hdiutil create \
    -volname "$APP_NAME $VERSION" \
    -srcfolder "$DMG_TMP" \
    -ov \
    -fs HFS+ \
    -format UDRW \
    "$DMG_TEMP_RW" > /dev/null

# ── 6. Convert to compressed read-only DMG ────────────────────────────────────
hdiutil convert "$DMG_TEMP_RW" \
    -format UDZO \
    -imagekey zlib-level=9 \
    -o "$DMG_OUT" > /dev/null

# ── 7. Clean up ───────────────────────────────────────────────────────────────
rm -f "$DMG_TEMP_RW"
rm -rf "$DMG_TMP"

DMG_SIZE=$(du -sh "$DMG_OUT" | awk '{print $1}')
echo ""
echo "✅  MacScheduler.dmg created  ($DMG_SIZE)"
echo "    Path: $DMG_OUT"
echo ""
echo "    To install: open MacScheduler.dmg, then drag MacScheduler → Applications"
echo ""

# Open it so the user can see it
open -R "$DMG_OUT"
