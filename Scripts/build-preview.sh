#!/bin/zsh
set -eu
cd "$(dirname "$0")/.."
swift build --product OneThingPreview
preview_bundle="$PWD/.build/OneThingPreview.app"
mkdir -p "$preview_bundle/Contents/MacOS"
cp .build/debug/OneThingPreview "$preview_bundle/Contents/MacOS/OneThingPreview"
cat > "$preview_bundle/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>OneThingPreview</string>
<key>CFBundleIdentifier</key><string>local.onething.preview</string>
<key>CFBundleName</key><string>OneThingPreview</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
printf '%s\n' "$preview_bundle"
