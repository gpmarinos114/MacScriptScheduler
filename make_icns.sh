#!/bin/bash
# Converts a 1024x1024 PNG into AppIcon.icns in the project root.
# Usage:  bash make_icns.sh your_icon.png

set -e
SOURCE="${1:-icon_source.png}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [ ! -f "$SOURCE" ]; then
    echo "❌  File not found: $SOURCE"
    echo "    Usage: bash make_icns.sh your_1024x1024_icon.png"
    exit 1
fi

ICONSET="$SCRIPT_DIR/AppIcon.iconset"
rm -rf "$ICONSET"
mkdir "$ICONSET"

echo "▶ Generating icon sizes from $SOURCE…"

sips -z 16   16   "$SOURCE" --out "$ICONSET/icon_16x16.png"      > /dev/null
sips -z 32   32   "$SOURCE" --out "$ICONSET/icon_16x16@2x.png"   > /dev/null
sips -z 32   32   "$SOURCE" --out "$ICONSET/icon_32x32.png"      > /dev/null
sips -z 64   64   "$SOURCE" --out "$ICONSET/icon_32x32@2x.png"   > /dev/null
sips -z 128  128  "$SOURCE" --out "$ICONSET/icon_128x128.png"    > /dev/null
sips -z 256  256  "$SOURCE" --out "$ICONSET/icon_128x128@2x.png" > /dev/null
sips -z 256  256  "$SOURCE" --out "$ICONSET/icon_256x256.png"    > /dev/null
sips -z 512  512  "$SOURCE" --out "$ICONSET/icon_256x256@2x.png" > /dev/null
sips -z 512  512  "$SOURCE" --out "$ICONSET/icon_512x512.png"    > /dev/null
sips -z 1024 1024 "$SOURCE" --out "$ICONSET/icon_512x512@2x.png" > /dev/null

echo "▶ Compiling AppIcon.icns…"
iconutil -c icns "$ICONSET" -o "$SCRIPT_DIR/AppIcon.icns"
rm -rf "$ICONSET"

echo "✅  AppIcon.icns created at $SCRIPT_DIR/AppIcon.icns"
echo "    Run ./make_dmg.sh to rebuild the app with the new icon."
