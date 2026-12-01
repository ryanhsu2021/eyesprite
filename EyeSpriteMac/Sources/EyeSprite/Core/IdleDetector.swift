import Foundation
import CoreGraphics
import AppKit

struct IdleProbe {
    var idleSpan: TimeInterval = 0
    var locked = false
    var fullscreen = false
}

/// 空闲判断。macOS 上的等价实现：
/// 1) CGEventSource 记录的「最后一次键鼠输入」间隔 —— 只读时间戳，不装钩子、不记录内容；
/// 2) 锁屏 / 屏保 —— CGSession 字典里的 ScreenIsLocked，命中即视为离开；
/// 3) 前台全屏应用 —— 视频、演示、全屏阅读时不判离开，避免看片被误判。
final class IdleDetector {

    /// 任意输入事件的类型值（kCGAnyInputEventType）。
    private static let anyInput = CGEventType(rawValue: ~0)

    func idleSpan() -> TimeInterval {
        guard let ev = Self.anyInput else { return 0 }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: ev)
    }

    func isLocked() -> Bool {
        guard let dict = CGSessionCopyCurrentDictionary() as? [String: Any] else { return false }
        if let locked = dict["CGSSessionScreenIsLocked"] as? Bool { return locked }
        if let locked = dict["CGSSessionScreenIsLocked"] as? Int { return locked != 0 }
        return false
    }

    /// 前台应用是否有一扇铺满屏幕的窗口。
    func frontmostFullscreen() -> Bool {
        guard let front = NSWorkspace.shared.frontmostApplication else { return false }
        let pid = front.processIdentifier
        guard pid != ProcessInfo.processInfo.processIdentifier else { return false }

        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                    kCGNullWindowID) as? [[String: Any]] else {
            return false
        }
        let screenFrame = NSScreen.screens.first?.frame ?? .zero
        for info in list {
            guard let owner = info[kCGWindowOwnerPID as String] as? pid_t, owner == pid else { continue }
            guard let layer = info[kCGWindowLayer as String] as? Int, layer == 0 else { continue }
            guard let boundsDict = info[kCGWindowBounds as String] as? [String: Any],
                  let rect = CGRect(dictionaryRepresentation: boundsDict as CFDictionary) else { continue }
            if rect.width >= screenFrame.width - 2 && rect.height >= screenFrame.height - 2 {
                return true
            }
        }
        return false
    }

    /// 综合判断：只有输入空闲超过阈值时才去查全屏，平时每 0.5 秒只取一个时间戳。
    func isAway(thresholdSeconds: Int) -> (away: Bool, probe: IdleProbe) {
        var probe = IdleProbe()
        probe.idleSpan = idleSpan()

        if isLocked() {
            probe.locked = true
            return (true, probe)
        }
        if probe.idleSpan < Double(max(5, thresholdSeconds)) {
            return (false, probe)
        }
        probe.fullscreen = frontmostFullscreen()
        return (!probe.fullscreen, probe)
    }

    /// 诊断输出（--probe）。
    func report() -> String {
        let p = isAway(thresholdSeconds: 1)
        return """
        idle=\(String(format: "%.1f", p.probe.idleSpan))s
        locked=\(isLocked())
        fullscreen=\(p.probe.fullscreen)
        """
    }
}
