import Foundation

/// 用可编程的假信号源验证计时核心：阈值是否透传、离开是否暂停、离开多久算休息过。
/// 用法：EyeSprite --selftest （约 70 秒，结果打到标准输出）
enum SelfTest {

    final class FakeIdle: IdleSource {
        var away = false
        var span: TimeInterval = 0
        var lastThreshold = -1
        var calls = 0

        func isAway(thresholdSeconds: Int) -> (away: Bool, probe: IdleProbe) {
            calls += 1
            lastThreshold = thresholdSeconds
            var p = IdleProbe()
            p.idleSpan = span
            return (away, p)
        }
    }

    private static var failures = 0

    private static func check(_ name: String, _ ok: Bool, _ detail: String = "") {
        print("  [\(ok ? "PASS" : "FAIL")] \(name)\(detail.isEmpty ? "" : "  -> " + detail)")
        if !ok { failures += 1 }
    }

    private static func base() -> AppSettings {
        let s = AppSettings()
        s.shortGapMinutes = 30
        s.longGapMinutes = 60
        s.shortDurationMinutes = 1
        s.longDurationMinutes = 5
        s.idleDetection = true
        s.idleThresholdSeconds = 120
        s.awayResetMinutes = 5
        return s
    }

    /// 忠实等待：引擎按真实时间累计离开时长。
    private static func run(_ e: GuardEngine, seconds: Int, each: ((Int) -> Void)? = nil) {
        for i in 1...seconds {
            Thread.sleep(forTimeInterval: 1)
            e.tick()
            each?(i)
        }
    }

    static func runAll() -> Int32 {
        print("=== 1. 阈值参数是否真的传给探测器 ===")
        var s = base()
        var fake = FakeIdle()
        var e = GuardEngine(settings: s, idle: fake)
        e.start()
        e.tick()
        check("首次探测使用设置值 120s", fake.lastThreshold == 120, "实测 \(fake.lastThreshold)s")
        s.idleThresholdSeconds = 300
        e.tick()
        check("改设置后立即变 300s（无需重启）", fake.lastThreshold == 300, "实测 \(fake.lastThreshold)s")

        print("\n=== 2. 总开关关闭时不调用探测器 ===")
        s = base()
        s.idleDetection = false
        fake = FakeIdle()
        fake.away = true
        e = GuardEngine(settings: s, idle: fake)
        e.start()
        run(e, seconds: 2)
        check("关闭空闲检测 -> IsIdle 恒为 false", !e.snapshot().idle)
        check("关闭空闲检测 -> 根本不调用探测器", fake.calls == 0, "调用 \(fake.calls) 次")

        print("\n=== 3. 判定离开时两个倒计时停住 ===")
        s = base()
        fake = FakeIdle()
        e = GuardEngine(settings: s, idle: fake)
        e.start()
        e.tick()
        let before = e.snapshot().toShort
        fake.away = true
        run(e, seconds: 4)
        let after = e.snapshot().toShort
        check("离开 4 秒，距下次短休不再减少", abs(after - before) < 0.8,
              String(format: "离开前 %.0fs / 离开后 %.0fs", before, after))
        check("离开期间快照标记 idle", e.snapshot().idle)

        print("\n=== 4. 离开 3 秒（小于 5 分钟阈值）不结算 ===")
        var settled: TimeInterval?
        e.onAwaySettled = { settled = $0 }
        fake.away = false
        e.tick()
        check("回来不触发休息结算", settled == nil)
        check("倒计时被补回（离开的时间不算用眼）", e.snapshot().toShort >= before - 1,
              String(format: "现在 %.0fs", e.snapshot().toShort))

        print("\n=== 5. 离开满 1 分钟（阈值设为 1 分钟）→ 结算成一次休息 ===")
        s = base()
        s.awayResetMinutes = 1
        fake = FakeIdle()
        e = GuardEngine(settings: s, idle: fake)
        e.start()
        e.tick()
        settled = nil
        var at = -1
        e.onAwaySettled = { v in settled = v; if at < 0 { at = 0 } }
        fake.away = true
        run(e, seconds: 62)
        fake.away = false
        e.tick()
        check("离开 62s ≥ 60s 阈值 -> 触发结算", settled != nil,
              settled.map { String(format: "结算 %.0fs", $0) } ?? "未触发")
        let toShort = e.snapshot().toShort
        check("结算后短休倒计时回满（约 30 分钟）", toShort > 29.5 * 60,
              String(format: "实测 %.1f 分钟", toShort / 60))

        print("\n=== 6. 暂停 / 恢复不白扣时间 ===")
        s = base()
        e = GuardEngine(settings: s, idle: FakeIdle())
        e.start()
        e.tick()
        let beforePause = e.snapshot().toShort
        e.pause(20 * 60)
        run(e, seconds: 3)
        check("暂停中状态为 paused", { if case .paused = e.snapshot().state { return true }; return false }())
        e.resume()
        e.tick()
        check("恢复后剩余时间基本不变（暂停时长被补回）",
              abs(e.snapshot().toShort - beforePause) < 4,
              String(format: "暂停前 %.0fs / 恢复后 %.0fs", beforePause, e.snapshot().toShort))

        print(failures == 0 ? "\n结果：全部通过" : "\n结果：\(failures) 项失败")
        return failures == 0 ? 0 : 1
    }
}
