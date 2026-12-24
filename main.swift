import AppKit
import ApplicationServices
import Foundation

// MacBook 话筒/听写键 -> fn+a，触发微信输入法 AI 录音笔。

// 96: 标准 F5 键码；176: macOS 把内建键盘话筒键(F5)转成的专用键码
let triggerKeyCodes: Set<Int64> = [96, 176]
let targetKeyCode: CGKeyCode = 0  // a
let logFile = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent("Library/Logs/MicKeyBridge.log")

let debugMode = ProcessInfo.processInfo.environment["MICKEY_DEBUG"] == "1"
let postQueue = DispatchQueue(label: "com.mickeybridge.app.post")
var eventTap: CFMachPort?

func log(_ message: String) {
    let formatter = ISO8601DateFormatter()
    let line = "\(formatter.string(from: Date())) \(message)\n"
    guard let data = line.data(using: .utf8) else { return }
    if let handle = try? FileHandle(forWritingTo: logFile) {
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: data)
    } else {
        try? data.write(to: logFile)
    }
}

func triggerWeType() {
    postQueue.async {
        guard let source = CGEventSource(stateID: .hidSystemState) else { return }
        // 微信输入法会跟踪 fn 键的 flagsChanged 状态，需完整模拟 按下 fn -> a -> 释放 fn
        func postFnFlags(_ down: Bool) {
            if let event = CGEvent(source: nil) {
                event.type = .flagsChanged
                event.flags = down ? .maskSecondaryFn : []
                event.setIntegerValueField(.keyboardEventKeycode, value: 63)  // kVK_Function
                event.post(tap: .cghidEventTap)
            }
        }
        postFnFlags(true)
        usleep(30_000)
        if let down = CGEvent(keyboardEventSource: source, virtualKey: targetKeyCode, keyDown: true) {
            down.flags = .maskSecondaryFn
            down.post(tap: .cghidEventTap)
        }
        usleep(30_000)
        if let up = CGEvent(keyboardEventSource: source, virtualKey: targetKeyCode, keyDown: false) {
            up.flags = .maskSecondaryFn
            up.post(tap: .cghidEventTap)
        }
        usleep(30_000)
        postFnFlags(false)
    }
}

let callback: CGEventTapCallBack = { _, type, event, _ in
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: true)
        }
        log("event tap disabled (type=\(type.rawValue)), re-enabled")
        return Unmanaged.passUnretained(event)
    }

    if debugMode {
        if type.rawValue == 14 {
            let nsEvent = NSEvent(cgEvent: event)
            let subtype = nsEvent.map { String($0.subtype.rawValue) } ?? "-1"
            log("DEBUG sysdefined subtype=\(subtype) data1=\(String(nsEvent?.data1 ?? 0, radix: 16))")
        } else {
            let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
            let autorepeat = event.getIntegerValueField(.keyboardEventAutorepeat)
            log("DEBUG type=\(type.rawValue) keyCode=\(keyCode) flags=0x\(String(event.flags.rawValue, radix: 16)) repeat=\(autorepeat)")
        }
    }

    if type == .keyDown {
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        if triggerKeyCodes.contains(keyCode) {
            if event.getIntegerValueField(.keyboardEventAutorepeat) == 0 {
                triggerWeType()
                log("mic key (\(keyCode)) -> fn+a")
            }
            return nil
        }
    } else if type == .keyUp {
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        if triggerKeyCodes.contains(keyCode) {
            return nil
        }
    }
    return Unmanaged.passUnretained(event)
}

func createEventTap() -> CFMachPort? {
    var mask: CGEventMask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue)
    if debugMode {
        mask |= (1 << CGEventType.flagsChanged.rawValue) | (1 << 14)
    }
    return CGEvent.tapCreate(
        tap: .cghidEventTap,
        place: .headInsertEventTap,
        options: .defaultTap,
        eventsOfInterest: mask,
        callback: callback,
        userInfo: nil
    )
}

let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
let trustedOptions = [promptKey: true] as CFDictionary
var hasPrompted = false

while true {
    if AXIsProcessTrusted() {
        if let tap = createEventTap() {
            eventTap = tap
            let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
            break
        }
        log("failed to create event tap (accessibility granted but tap creation failed)")
    } else if !hasPrompted {
        hasPrompted = true
        log("waiting for accessibility permission")
        _ = AXIsProcessTrustedWithOptions(trustedOptions)
    }
    sleep(2)
}

NSWorkspace.shared.notificationCenter.addObserver(
    forName: NSWorkspace.didWakeNotification,
    object: nil,
    queue: .main
) { _ in
    if let tap = eventTap {
        CGEvent.tapEnable(tap: tap, enable: true)
    }
}

log("started, event tap installed")
CFRunLoopRun()
