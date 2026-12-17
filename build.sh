#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=Discoveries.app/Contents
mkdir -p "$app"/{MacOS,Resources}
cp Mac/Save.applescript Mac/Player.applescript LICENSE "$app/Resources/"
cat > "$app/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Discoveries</string>
<key>CFBundleExecutable</key><string>Discoveries</string>
<key>CFBundleIdentifier</key><string>local.discoveries.stick</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSUIElement</key><true/>
<key>NSBluetoothAlwaysUsageDescription</key><string>Discoveries uses Bluetooth to receive button presses from your M5StickS3 and display song details.</string>
<key>NSAppleEventsUsageDescription</key><string>Discoveries uses Music to read song details, control playback, and save songs to your playlist.</string>
</dict></plist>
PLIST
swiftc -module-cache-path "$TMPDIR/DiscoveriesModules" Mac/main.swift -o "$app/MacOS/Discoveries"
stage=$(mktemp -d)
cp -RX Discoveries.app "$stage/"
codesign --force --sign - "$stage/Discoveries.app"
cp -RX "$stage/Discoveries.app/Contents/" Discoveries.app/Contents/
codesign --verify Discoveries.app
cmp Mac/Save.applescript Discoveries.app/Contents/Resources/Save.applescript
