#!/bin/zsh
set -eu
cd "$(dirname "$0")/.."
npm --prefix AtlasWebEngine run build
cp AtlasWebEngine/dist/atlas/index.html Sources/OneThingCore/LittleCityAtlas/index.html
swift build --product OneThing
app_binary_directory="$(swift build --show-bin-path)"
app_bundle="$PWD/.build/OneIsle.app"
mkdir -p "$app_bundle/Contents/MacOS"
install -m 755 "$app_binary_directory/OneThing" "$app_bundle/Contents/MacOS/OneIsle"
mkdir -p "$app_bundle/Contents/Resources"
ditto Sources/OneThingCore/Resources "$app_bundle/Contents/Resources"
ditto Sources/OneThingCore/LittleCityAtlas "$app_bundle/Contents/Resources/LittleCityAtlas"
# SwiftPM resource bundle: Bundle.module must resolve inside the .app (it fatalErrors otherwise).
ditto "$app_binary_directory/OneThing_OneThingCore.bundle" "$app_bundle/Contents/Resources/OneThing_OneThingCore.bundle"
cat > "$app_bundle/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>OneIsle</string>
<key>CFBundleIdentifier</key><string>local.onething.app</string>
<key>CFBundleName</key><string>OneIsle</string>
<key>CFBundleDisplayName</key><string>OneIsle</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleShortVersionString</key><string>0.8.1</string>
<key>CFBundleVersion</key><string>55</string>
<key>CFBundleLocalizations</key><array><string>zh-Hans</string><string>en</string></array>
<key>LSUIElement</key><true/>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
plutil -lint "$app_bundle/Contents/Info.plist"
codesign --force --sign - "$app_bundle"
codesign --verify --strict --verbose=2 "$app_bundle"
printf '%s\n' "$app_bundle"
