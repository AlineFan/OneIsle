#!/bin/zsh
set -eu
cd "$(dirname "$0")/.."
swift build --product OneThing
app_binary_directory="$(swift build --show-bin-path)"
app_bundle="$PWD/.build/OneThing.app"
mkdir -p "$app_bundle/Contents/MacOS"
install -m 755 "$app_binary_directory/OneThing" "$app_bundle/Contents/MacOS/OneThing"
mkdir -p "$app_bundle/Contents/Resources"
cp Sources/OneThingCore/Resources/* "$app_bundle/Contents/Resources/"
cat > "$app_bundle/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>OneThing</string>
<key>CFBundleIdentifier</key><string>local.onething.app</string>
<key>CFBundleName</key><string>One Thing</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.4.15</string>
<key>CFBundleVersion</key><string>32</string>
<key>LSUIElement</key><true/>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
plutil -lint "$app_bundle/Contents/Info.plist"
codesign --force --sign - "$app_bundle"
codesign --verify --strict --verbose=2 "$app_bundle"
printf '%s\n' "$app_bundle"
