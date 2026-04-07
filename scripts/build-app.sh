#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
PROJECT_DIR="$(pwd)"
DIST_DIR="$PROJECT_DIR/dist"
APP_NAME="Mirror"
APP_PATH="$DIST_DIR/$APP_NAME.app"
CONTENTS="$APP_PATH/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"
BUNDLE_ID="com.mirror.app"
VERSION="1.1.0"
BUILD_NUM="1"

echo "==> Cleaning"
rm -rf "$APP_PATH"
mkdir -p "$DIST_DIR"

echo "==> Building Swift binary (release)"
swift build -c release

BIN_PATH="$(swift build -c release --show-bin-path)/$APP_NAME"
if [ ! -f "$BIN_PATH" ]; then
    echo "Binary not found at $BIN_PATH"
    exit 1
fi

echo "==> Generating app icon"
swift "$PROJECT_DIR/scripts/generate-icon.swift"

echo "==> Assembling .app bundle"
mkdir -p "$MACOS" "$RESOURCES"
cp "$BIN_PATH" "$MACOS/$APP_NAME"
chmod +x "$MACOS/$APP_NAME"

if [ -f "$DIST_DIR/AppIcon.icns" ]; then
    cp "$DIST_DIR/AppIcon.icns" "$RESOURCES/AppIcon.icns"
fi

cat > "$CONTENTS/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>$APP_NAME</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>$BUNDLE_ID</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundleDisplayName</key>
    <string>$APP_NAME</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundleVersion</key>
    <string>$BUILD_NUM</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>© 2026 Mirror</string>
    <key>NSScreenCaptureUsageDescription</key>
    <string>Mirror needs screen recording permission to send the current screen to your AI chat.</string>
    <key>NSAppleEventsUsageDescription</key>
    <string>Mirror needs to send keystrokes to paste screenshots into other apps.</string>
    <key>NSMicrophoneUsageDescription</key>
    <string>Mirror uses your microphone for voice input — speak your question instead of typing.</string>
    <key>NSSpeechRecognitionUsageDescription</key>
    <string>Mirror uses on-device speech recognition to convert your voice to text. Audio never leaves your machine.</string>
</dict>
</plist>
EOF

echo -n "APPL????" > "$CONTENTS/PkgInfo"

echo "==> Ad-hoc code signing"
codesign --sign - --force --deep --timestamp=none "$APP_PATH"

echo "==> Verifying signature"
codesign --verify --verbose=1 "$APP_PATH" || true

echo "==> Done: $APP_PATH"
