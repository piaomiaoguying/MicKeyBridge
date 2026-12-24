#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$SCRIPT_DIR/build"
APP="$BUILD_DIR/MicKeyBridge.app"
BUNDLE_ID="com.mickeybridge.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

xcrun swiftc -O -o "$APP/Contents/MacOS/MicKeyBridge" "$SCRIPT_DIR/main.swift" \
    -framework AppKit -framework ApplicationServices
cp "$SCRIPT_DIR/Info.plist" "$APP/Contents/Info.plist"
cp "$SCRIPT_DIR/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"

# 可选：设置 CODE_SIGN_IDENTITY 使用固定证书签名，重编后辅助功能权限不会失效。
# 未设置时使用 ad-hoc 签名；ad-hoc 签名每次重编都会变化，需要重新授权辅助功能。
if [ -n "${CODE_SIGN_IDENTITY:-}" ]; then
    codesign --force --sign "$CODE_SIGN_IDENTITY" --identifier "$BUNDLE_ID" "$APP"
else
    codesign --force --sign - --identifier "$BUNDLE_ID" "$APP"
fi

echo "已构建: $APP"
