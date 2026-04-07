#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
PROJECT_DIR="$(pwd)"
DIST_DIR="$PROJECT_DIR/dist"
APP_PATH="$DIST_DIR/Mirror.app"
DMG_PATH="$DIST_DIR/Mirror.dmg"

if [ ! -d "$APP_PATH" ]; then
    echo "Mirror.app not found, building it first..."
    bash "$PROJECT_DIR/scripts/build-app.sh"
fi

rm -f "$DMG_PATH"

echo "==> Creating DMG"
create-dmg \
    --volname "Mirror" \
    --window-pos 200 120 \
    --window-size 600 380 \
    --icon-size 100 \
    --icon "Mirror.app" 175 180 \
    --hide-extension "Mirror.app" \
    --app-drop-link 425 180 \
    --no-internet-enable \
    "$DMG_PATH" \
    "$APP_PATH"

echo "==> Done: $DMG_PATH"
ls -lh "$DMG_PATH"
