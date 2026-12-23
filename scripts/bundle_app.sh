#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="CoverFlow"
BUNDLE_DIR="$ROOT_DIR/dist/${APP_NAME}.app"
CONTENTS_DIR="$BUNDLE_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

echo "==> Building ${APP_NAME} (release)..."
cd "$ROOT_DIR"
# shellcheck disable=SC2086
swift build -c release ${SWIFT_BUILD_FLAGS:-}

# shellcheck disable=SC2086
BIN_DIR="$(swift build -c release --show-bin-path ${SWIFT_BUILD_FLAGS:-})"
BIN_PATH="${BIN_DIR}/${APP_NAME}"
if [[ ! -f "$BIN_PATH" ]]; then
    echo "Error: Binary not found at $BIN_PATH" >&2
    exit 1
fi

echo "==> Assembling ${BUNDLE_DIR}..."
rm -rf "$BUNDLE_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BIN_PATH" "$MACOS_DIR/${APP_NAME}"
chmod +x "$MACOS_DIR/${APP_NAME}"

# Copy custom AppIcon.icns from Resources (fallback to generator if missing)
if [[ -f "$ROOT_DIR/Resources/AppIcon.icns" ]]; then
    cp "$ROOT_DIR/Resources/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"
else
    swift "$ROOT_DIR/scripts/make_icon.swift" "$RESOURCES_DIR/AppIcon.icns"
fi

cat > "$CONTENTS_DIR/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>sk</string>
    <key>CFBundleExecutable</key>
    <string>CoverFlow</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.adammistrik.coverflow</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>CoverFlow</string>
    <key>CFBundleDisplayName</key>
    <string>CoverFlow</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.3.0</string>
    <key>CFBundleVersion</key>
    <string>4</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSAppleMusicUsageDescription</key>
    <string>CoverFlow potrebuje prístup k tvojej hudobnej knižnici Apple Music, aby mohol zobraziť obaly albumov a zoznamy skladieb.</string>
    <key>NSAppleEventsUsageDescription</key>
    <string>CoverFlow potrebuje povolenie ovládať aplikáciu Hudba (Apple Music) na spúšťanie skladieb a synchronizáciu prehrávania.</string>
</dict>
</plist>
EOF

# Ad-hoc sign so macOS TCC reliably prompts and remembers Apple Music & Automation permissions
if command -v codesign >/dev/null 2>&1; then
    echo "==> Ad-hoc code signing ${BUNDLE_DIR}..."
    codesign --force --deep --sign - "$BUNDLE_DIR" 2>/dev/null || true
fi

touch "$BUNDLE_DIR"
echo "==> Done! App bundle ready at: ${BUNDLE_DIR}"
