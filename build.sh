#!/usr/bin/env zsh
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="NodeCleaner"
STAGE="$(mktemp -d "$DIR/.nodecleaner-build.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT
APP_BUNDLE="$STAGE/$APP_NAME.app"
MACOS_DIR="$APP_BUNDLE/Contents/MacOS"
RES_DIR="$APP_BUNDLE/Contents/Resources"


mkdir -p "$MACOS_DIR" "$RES_DIR"
cp "$DIR"/Assets/UI/*.svg "$RES_DIR/"
cp -R "$DIR"/Resources/*.lproj "$RES_DIR/"

# 如果存在自定义图标，复制到 Resources
if [[ -f "$DIR/Assets/AppIcon.icns" ]]; then
  cp "$DIR/Assets/AppIcon.icns" "$RES_DIR/AppIcon.icns"
fi

echo "正在编译 $APP_NAME.app (Apple Silicon 原生 SwiftUI)..."
SDK="$(xcrun --sdk macosx --show-sdk-path)"
# Some Command Line Tools releases ship the SDK without its SwiftUI macro plugin.
probe="$STAGE/probe.swift"
echo 'import SwiftUI; struct Probe: View { @State var flag = false; var body: some View { EmptyView() } }' > "$probe"
for candidate in "$SDK" "${SDK:h}"/MacOSX*.sdk(NOn); do
  if swiftc -sdk "$candidate" -target arm64-apple-macos13.0 -typecheck "$probe" >/dev/null 2>&1; then
    SDK="$candidate"
    break
  fi
done
swiftc -sdk "$SDK" -target arm64-apple-macos13.0 \
  -O \
  -parse-as-library \
  -framework SwiftUI \
  -framework AppKit \
  "$DIR"/Sources/*.swift \
  -o "$MACOS_DIR/$APP_NAME"

cat > "$APP_BUNDLE/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleExecutable</key>
  <string>NodeCleaner</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>com.nodecleaner.app</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>NodeCleaner</string>
  <key>CFBundleDisplayName</key>
  <string>NodeCleaner</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>2.1.0</string>
  <key>CFBundleVersion</key>
  <string>3</string>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
PLIST

codesign --force --deep --sign - "$APP_BUNDLE"
codesign --verify --strict "$APP_BUNDLE"
if [[ -d "$DIR/$APP_NAME.app" ]]; then mv "$DIR/$APP_NAME.app" "$STAGE/previous.app"; fi
mv "$APP_BUNDLE" "$DIR/$APP_NAME.app" || { mv "$STAGE/previous.app" "$DIR/$APP_NAME.app"; exit 1; }

echo "编译完成: $DIR/$APP_NAME.app"
