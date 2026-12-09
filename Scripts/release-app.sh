#!/bin/zsh
# 正式发行包构建：Developer ID 签名 + Apple 公证 + dmg。
# 用法：zsh Scripts/release-app.sh
# 依赖：本机钥匙串中有 Developer ID Application 证书；
#       ~/.appstoreconnect/private_keys/ 下有 App Store Connect API Key（.p8）。
set -eu
cd "$(dirname "$0")/.."

KEY_ID="${ONEISLE_KEY_ID:-GC47ZPLVRD}"
ISSUER_ID="${ONEISLE_ISSUER_ID:-0dc1017f-19f4-4cb9-b9d6-b489ee9f4a59}"
KEY_FILE="$HOME/.appstoreconnect/private_keys/AuthKey_${KEY_ID}.p8"
IDENTITY="Developer ID Application: guangjun zhang (NL7UP828L5)"

[[ -f "$KEY_FILE" ]] || { echo "缺少 API Key 文件：$KEY_FILE" >&2; exit 1; }

# 1. 复用现有构建脚本产出 .build/OneIsle.app（ad-hoc 签名，随后重签）。
zsh Scripts/build-app.sh
app_bundle="$PWD/.build/OneIsle.app"

version="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app_bundle/Contents/Info.plist")"
dmg="$PWD/.build/OneIsle-${version}.dmg"
zip="$PWD/.build/OneIsle-${version}.zip"

# 2. 重签名：Developer ID + Hardened Runtime + 安全时间戳（公证硬性要求）。
codesign --force --options runtime --timestamp --sign "$IDENTITY" "$app_bundle"
codesign --verify --strict --verbose=2 "$app_bundle"

# 3. 打成 dmg（用户最终下载的产物）。
rm -f "$dmg"
hdiutil create -volname OneIsle -srcfolder "$app_bundle" -ov -format UDZO "$dmg"
codesign --force --timestamp --sign "$IDENTITY" "$dmg"

# 4. 公证 dmg 并装订票据。
xcrun notarytool submit "$dmg" --key "$KEY_FILE" --key-id "$KEY_ID" --issuer "$ISSUER_ID" --wait
xcrun stapler staple "$dmg"
xcrun stapler staple "$app_bundle"

# 5. Gatekeeper 视角验收。
spctl -a -vvv -t install "$dmg"
spctl -a -vvv "$app_bundle"

# 同时留一份 zip 供直接解压使用的用户。
rm -f "$zip"
ditto -c -k --keepParent "$app_bundle" "$zip"

printf '发行包已就绪：\n  %s\n  %s\n' "$dmg" "$zip"
