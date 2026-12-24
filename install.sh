#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_DEST="$HOME/Applications/MicKeyBridge.app"
AGENT_LABEL="com.mickeybridge.app"
AGENT_PLIST="$HOME/Library/LaunchAgents/$AGENT_LABEL.plist"

echo "==> 构建应用"
"$SCRIPT_DIR/build.sh"

echo "==> 停止旧实例"
launchctl bootout "gui/$(id -u)/$AGENT_LABEL" 2>/dev/null || true
pkill -f "$APP_DEST/Contents/MacOS/MicKeyBridge" 2>/dev/null || true
sleep 1

echo "==> 安装到 $APP_DEST"
mkdir -p "$HOME/Applications" "$HOME/Library/LaunchAgents"
rm -rf "$APP_DEST"
cp -R "$SCRIPT_DIR/build/MicKeyBridge.app" "$APP_DEST"

echo "==> 安装 LaunchAgent"
sed "s|__HOME__|$HOME|g" "$SCRIPT_DIR/launchagent.plist.template" > "$AGENT_PLIST"

# 让 LaunchServices 立即识别应用与图标
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP_DEST" 2>/dev/null || true

echo "==> 启动"
launchctl bootstrap "gui/$(id -u)" "$AGENT_PLIST"

echo
echo "首次使用需要授予辅助功能权限："
echo "  系统设置 → 隐私与安全性 → 辅助功能 → 打开 MicKeyBridge"
echo "  （若列表中没有 MicKeyBridge，点击 + 添加 $APP_DEST）"
echo
echo "日志: ~/Library/Logs/MicKeyBridge.log"
open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility" 2>/dev/null || true
