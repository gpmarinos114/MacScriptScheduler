#!/bin/bash
# Builds MacScheduler and packages it as a proper macOS .app bundle.
# Usage:
#   ./build_app.sh             — builds and puts MacScheduler.app in this folder
#   ./build_app.sh --install   — also copies to /Applications

set -e
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

APP_NAME="MacScheduler"
APP_BUNDLE="$SCRIPT_DIR/$APP_NAME.app"
BINARY_NAME="MacScheduler"

echo "▶ Building $APP_NAME (release)…"
swift build -c release

BINARY="$SCRIPT_DIR/.build/release/$BINARY_NAME"

echo "▶ Assembling $APP_NAME.app bundle…"
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# Copy binary
cp "$BINARY" "$APP_BUNDLE/Contents/MacOS/$BINARY_NAME"

# Copy Info.plist
cp "$SCRIPT_DIR/Info.plist" "$APP_BUNDLE/Contents/Info.plist"

echo "▶ Ad-hoc signing…"
codesign --force --deep --sign - "$APP_BUNDLE" 2>/dev/null || true

echo "✅ Built: $APP_BUNDLE"

if [[ "$1" == "--install" ]]; then
    echo "▶ Installing to /Applications…"
    rm -rf "/Applications/$APP_NAME.app"
    cp -R "$APP_BUNDLE" "/Applications/"
    echo "✅ Installed to /Applications/$APP_NAME.app"
    open "/Applications/$APP_NAME.app"
else
    echo ""
    echo "To install to /Applications, run:  ./build_app.sh --install"
    echo "To just launch the bundle now, run: open $APP_BUNDLE"
    open "$APP_BUNDLE"
fi
