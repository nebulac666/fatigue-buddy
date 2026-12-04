#!/bin/bash
# Copyright 2026 nebulac666
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
cd "$(dirname "$0")"
app="困困搭档.app"
mkdir -p "$app/Contents/MacOS"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>FatigueBuddyDesktop</string>
<key>CFBundleIdentifier</key><string>local.fatiguebuddy.desktop</string>
<key>CFBundleName</key><string>困困搭档</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1.1</string>
<key>CFBundleVersion</key><string>5</string>
<key>CFBundleIconFile</key><string>AppIcon.icns</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>NSCameraUsageDescription</key><string>用摄像头估算疲惫度，并实时更新卡通表情。</string>
</dict></plist>
PLIST
xcrun clang -fobjc-arc -mmacosx-version-min=13.0 -framework Cocoa -framework AVFoundation \
    -framework Vision -framework QuartzCore -framework CoreMedia -framework CoreVideo -lsqlite3 main.m -o "$app/Contents/MacOS/FatigueBuddyDesktop"
mkdir -p "$app/Contents/Resources"
cp Assets/FatigueBuddy.icns "$app/Contents/Resources/AppIcon.icns"
if [ -f "$app/Contents/Resources/FatigueBuddy.icns" ]; then
    rm "$app/Contents/Resources/FatigueBuddy.icns"
fi
cp Assets/MascotSheet.png "$app/Contents/Resources/"
cp LICENSE NOTICE THIRD_PARTY_NOTICES.md "$app/Contents/Resources/"
# Remove resources bundled by earlier character versions during an incremental build.
if [ -d "$app/Contents/Resources/Expressions" ]; then
    rm -r "$app/Contents/Resources/Expressions"
fi
codesign --force --sign - "$app"
codesign --verify --strict "$app"
plutil -lint "$app/Contents/Info.plist"
