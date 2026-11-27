#!/bin/bash
# Builds betterNotch.app.
#   ./build.sh           build into build/betterNotch.app
#   ./build.sh install   build, copy to $INSTALL_DIR (default: ~/Desktop) and launch it
#   INSTALL_DIR=/Applications ./build.sh install
set -euo pipefail
cd "$(dirname "$0")"

if [[ ! -f Resources/AppIcon.icns ]]; then
    ./scripts/make-icon.sh
fi

swift build -c release

APP="build/betterNotch.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/BetterNotch "$APP/Contents/MacOS/BetterNotch"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP"
echo "Built: $APP"

if [[ "${1:-}" == "install" ]]; then
    DEST="${INSTALL_DIR:-$HOME/Desktop}/betterNotch.app"
    pkill -x BetterNotch 2>/dev/null || true
    sleep 0.5
    rm -rf "$DEST"
    cp -R "$APP" "$DEST"
    touch "$DEST"   # refresh the Finder icon
    open "$DEST"
    echo "Installed: $DEST"
fi
