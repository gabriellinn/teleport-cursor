#!/bin/bash
# Builds build/Teleport Cursor.app.
#   --install  also copies it to ~/Applications and opens it
#   --dmg      builds for Apple silicon and Intel, and packs build/Teleport-Cursor-<version>.dmg
set -euo pipefail
cd "$(dirname "$0")/.."

MODE="${1:-}"
APP="build/Teleport Cursor.app"
ARCHS=("$(uname -m)")
[[ "$MODE" == "--dmg" ]] && ARCHS=(arm64 x86_64)

BINARIES=()
for ARCH in "${ARCHS[@]}"; do
    OPTIONS=(-c release --product TeleportCursor --triple "$ARCH-apple-macosx13.0" --scratch-path ".build/$ARCH")
    swift build "${OPTIONS[@]}"
    BINARIES+=("$(swift build "${OPTIONS[@]}" --show-bin-path)/TeleportCursor")
done

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
lipo -create "${BINARIES[@]}" -output "$APP/Contents/MacOS/TeleportCursor"
cp Info.plist "$APP/Contents/"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
codesign --force --sign - "$APP"
echo "Done: $APP"

if [[ "$MODE" == "--install" ]]; then
    TARGET="$HOME/Applications/Teleport Cursor.app"
    pkill -x TeleportCursor && sleep 1 || true
    mkdir -p "$HOME/Applications"
    rm -rf "$TARGET"
    cp -R "$APP" "$TARGET"
    open "$TARGET"
    echo "Installed: $TARGET"
elif [[ "$MODE" == "--dmg" ]]; then
    VERSION="$(plutil -extract CFBundleShortVersionString raw Info.plist)"
    DMG="build/Teleport-Cursor-$VERSION.dmg"
    STAGING="$(mktemp -d)"
    trap 'rm -rf "$STAGING"' EXIT
    cp -R "$APP" "$STAGING/"
    ln -s /Applications "$STAGING/Applications"
    hdiutil create -volname "Teleport Cursor" -srcfolder "$STAGING" -format UDZO -ov "$DMG"
    echo "Done: $DMG"
fi
