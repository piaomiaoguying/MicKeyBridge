# MicKeyBridge

<img src="icon-512.png" width="128" alt="MicKeyBridge icon">

把 MacBook 键盘上的**话筒（听写）键**重映射为 **fn + A**，一键唤起微信输入法「AI 录音笔」。

只为一个按键映射而安装 Karabiner-Elements 太重了。MicKeyBridge 只做这一件事：

- 单进程，内存约 5 MB，CPU 接近 0%
- 普通用户权限运行：不需要 root、不需要 DriverKit 系统扩展、不需要虚拟 HID 驱动
- 只拦话筒键（F5），其他按键完全不受影响
- 纯本地运行，无网络请求、无统计、无遥测

English: A tiny macOS background utility that turns the MacBook microphone/dictation key into `fn + A` to open WeType's AI voice recorder. Single process, ~5 MB RAM, no root, no system extension, no network access.

## 工作原理

1. 通过 `CGEventTap` 在 HID 事件层拦截话筒键：内建键盘话筒键在 macOS 事件层表现为 `keyCode 176`（带 fn 标志），工具同时也兼容标准 F5 的 `keyCode 96`。原始事件被吞掉，因此不会触发系统听写。
2. 向系统投递完整按键序列：`fn 按下（flagsChanged）→ a 按下/抬起 → fn 抬起`。微信输入法通过 fn 键的 `flagsChanged` 状态识别快捷键，只发带 fn 标志的 `a` 是不够的。
3. 由 LaunchAgent 在登录时自动启动；系统唤醒后自动重新启用事件监听。

## 环境要求

- macOS 13 Ventura 及以上（已在 macOS 15.8 测试）
- 微信输入法 Mac 版，且「AI 录音笔」快捷键为默认的 `fn + A`（可在 微信输入法 设置 → 快捷键 中确认）
- 构建需要 Xcode Command Line Tools：`xcode-select --install`

## 安装

```bash
git clone https://github.com/piaomiaoguying/MicKeyBridge.git
cd MicKeyBridge
./install.sh
```

脚本会：

1. 编译并安装 `~/Applications/MicKeyBridge.app`
2. 安装 LaunchAgent：`~/Library/LaunchAgents/com.mickeybridge.app.plist`（开机自启）
3. 打开「系统设置 → 隐私与安全性 → 辅助功能」

请在辅助功能列表中打开 **MicKeyBridge** 开关（若列表中没有，点击 `+` 添加 `~/Applications/MicKeyBridge.app`）。授权后直接按键盘上的话筒键即可。

### 关于代码签名

默认使用 ad-hoc 签名。ad-hoc 签名的哈希会随每次重新编译变化，系统会认为应用已更换，需要重新授权辅助功能。

如果希望重编后保留授权，使用固定证书签名：

```bash
CODE_SIGN_IDENTITY="Apple Development: 你的证书名" ./install.sh
```

### LaunchAgent 为什么用 `open` 启动

LaunchAgent 通过 `/usr/bin/open -g -W` 拉起应用（而不是直接执行二进制），这样 macOS 会把应用识别为正常的 app bundle 身份并匹配辅助功能授权；`-W` 让 launchd 在应用退出后自动重新拉起，实现常驻。

## 验证

```bash
tail -f ~/Library/Logs/MicKeyBridge.log
```

- 看到 `started, event tap installed`：事件监听已生效
- 按下话筒键后出现 `mic key (176) -> fn+a`：触发成功

## 自定义

编辑 [main.swift](main.swift)：

- `targetKeyCode`：目标按键，默认 `0`（A）
- `triggerKeyCodes`：要拦截的键码集合，默认 `[96, 176]`（标准 F5 与 macOS 话筒键）
- 调试：以环境变量 `MICKEY_DEBUG=1` 运行可记录事件明细（会记录按键码，仅本地日志，用完请关闭）

## 卸载

```bash
./uninstall.sh
```

然后到「系统设置 → 隐私与安全性 → 辅助功能」中移除 MicKeyBridge 条目。

## 已知限制

- 密码输入框等 Secure Input 激活时，macOS 禁止 `CGEventTap` 接收键盘事件，此时话筒键不会触发录音笔；普通编辑场景不受影响。
- 如果微信输入法修改了 AI 录音笔的快捷键，需要同步修改工具逻辑。
- 不同机型/键盘的话筒键键码可能不同；可结合日志确认实际键码后加入 `triggerKeyCodes`。

## 隐私

- 完全本机运行，不包含任何网络请求、统计或遥测。
- 仅拦截话筒键；事件回调只比较按键码，不记录、不保存、不上传其他按键或输入内容。
- 默认日志仅包含启动状态与话筒键触发记录，保存在 `~/Library/Logs/MicKeyBridge.log`。
- 调试模式（`MICKEY_DEBUG=1`）会在本地日志记录按键码，仅用于排障，用完请关闭并删除日志。

## 目录结构

```
MicKeyBridge/
├── main.swift                   # 应用源码
├── Info.plist                   # 应用元信息
├── icon.svg / icon-512.png      # 图标源文件与预览图
├── AppIcon.icns                 # 应用图标
├── build.sh                     # 编译、签名到 build/
├── install.sh                   # 构建 + 安装应用 + LaunchAgent
├── uninstall.sh                 # 卸载
├── launchagent.plist.template   # LaunchAgent 模板
├── LICENSE
└── README.md
```

## License

[MIT](LICENSE)
