#!/bin/bash
# Builds build/Teleport Cursor.app. With --install, copies it to ~/Applications and opens it.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release --product TeleportCursor
APP="build/Teleport Cursor.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/TeleportCursor" "$APP/Contents/MacOS/"
cp Info.plist "$APP/Contents/"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
codesign --force --sign - "$APP"
echo "Done: $APP"

if [[ "${1:-}" == "--install" ]]; then
    TARGET="$HOME/Applications/Teleport Cursor.app"
    pkill -x TeleportCursor && sleep 1 || true
    mkdir -p "$HOME/Applications"
    rm -rf "$TARGET"
    cp -R "$APP" "$TARGET"
    open "$TARGET"
    echo "Installed: $TARGET"
fi
