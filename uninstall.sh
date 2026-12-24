#!/bin/bash
set -euo pipefail

APP_DEST="$HOME/Applications/MicKeyBridge.app"
AGENT_LABEL="com.mickeybridge.app"
AGENT_PLIST="$HOME/Library/LaunchAgents/$AGENT_LABEL.plist"

launchctl bootout "gui/$(id -u)/$AGENT_LABEL" 2>/dev/null || true
pkill -f "$APP_DEST/Contents/MacOS/MicKeyBridge" 2>/dev/null || true
sleep 1

rm -f "$AGENT_PLIST"
rm -rf "$APP_DEST"
rm -f "$HOME/Library/Logs/MicKeyBridge.log" "$HOME/Library/Logs/MicKeyBridge.launchd.log"

echo "MicKeyBridge 已卸载。"
echo "请到 系统设置 → 隐私与安全性 → 辅助功能 中移除 MicKeyBridge 的授权条目。"
