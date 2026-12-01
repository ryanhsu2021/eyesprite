import Foundation

enum GuardState { case protecting, paused, stopped }
enum BreakKind { case short, long }

/// 抽成接口，方便用假信号源验证「离开结算」逻辑。
protocol IdleSource: AnyObject {
    func isAway(thresholdSeconds: Int) -> (away: Bool, probe: IdleProbe)
}

extension IdleDetector: IdleSource {}

struct GuardSnapshot {
    var state: GuardState = .stopped
    var inBreak = false
    var kind: BreakKind = .short
    var toShort: TimeInterval = 0
    var toLong: TimeInterval = 0
    var breakRemaining: TimeInterval = 0
    var breakDuration: TimeInterval = 60
    var shortProgress: Double = 0
    var breakProgress: Double = 0
    var idle = false
    var pauseRemaining: TimeInterval = 0
    var pauseIndefinite = false
}

/// 护眼计时核心。与 Windows 版一致：全部用「绝对时间点」推算剩余量，
/// 不靠每秒减一，所以不会漂移，休眠唤醒后也不会错乱。
final class GuardEngine {

    private let settings: AppSettings
    private let idle: IdleSource

    private var shortDue = Date()
    private var longDue = Date()
    private var breakStart = Date()
    private var breakEndAt = Date()
    private var lastTick = Date()

    private var shortGapAtStart: TimeInterval = 30 * 60
    private var breakDuration: TimeInterval = 60

    private var pauseRemaining: TimeInterval = 0
    private var pauseIndefinite = false
    private var pausedAt: Date?
    private var alertedLong = false
    private var focusAccum: TimeInterval = 0

    private var awaySince: Date?
    private var awaySeconds: TimeInterval = 0

    private(set) var state: GuardState = .stopped
    private(set) var inBreak = false
    private(set) var kind: BreakKind = .short
    private(set) var isIdle = false
    private(set) var probe = IdleProbe()

    /// 截图 / 自检时临时忽略空闲判定，不改用户设置。
    var suppressIdle = false

    var onBreakStarted: (() -> Void)?
    var onBreakEnded: ((Bool) -> Void)?
    var onLongBreakSoon: (() -> Void)?
    var onAwaySettled: ((TimeInterval) -> Void)?
    var onStateChanged: (() -> Void)?

    init(settings: AppSettings, idle: IdleSource? = nil) {
        self.settings = settings
        self.idle = idle ?? IdleDetector()
    }

    var pauseRemainingValue: TimeInterval { pauseIndefinite ? 0 : pauseRemaining }
    var pauseIsIndefinite: Bool { pauseIndefinite }

    // MARK: - 控制

    func start() {
        let now = Date()
        state = .protecting
        lastTick = now
        clearAway()
        resetShort(now)
        resetLong(now)
        alertedLong = false
        onStateChanged?()
    }

    func stop() {
        if inBreak { forceEndBreak() }
        state = .stopped
        pauseIndefinite = false
        pauseRemaining = 0
        clearAway()
        onStateChanged?()
    }

    func pause(_ duration: TimeInterval) {
        guard state == .protecting, !inBreak else { return }
        pauseIndefinite = duration <= 0
        pauseRemaining = duration
        pausedAt = Date()
        state = .paused
        onStateChanged?()
    }

    func resume() {
        guard state == .paused else { return }
        let now = Date()
        if let from = pausedAt {
            let span = now.timeIntervalSince(from)
            if span > 0 {
                shortDue = shortDue.addingTimeInterval(span)
                longDue = longDue.addingTimeInterval(span)
            }
        }
        pausedAt = nil
        lastTick = now
        pauseRemaining = 0
        pauseIndefinite = false
        state = .protecting
        onStateChanged?()
    }

    /// 立即开始一次休息。
    func breakNow() {
        guard state == .protecting, !inBreak else { return }
        beginBreak(.short)
    }

    func skipBreak() {
        guard inBreak else { return }
        endBreak(completed: false)
    }

    // MARK: - 主循环

    func tick() {
        let now = Date()
        var delta = now.timeIntervalSince(lastTick)
        if delta < 0 { delta = 0 }
        // 睡眠 / 休眠唤醒：超过 2 分钟的跳变不计入用眼时间
        if delta > 120 { delta = 0 }
        lastTick = now

        switch state {
        case .stopped:
            isIdle = false
            return

        case .paused:
            if !pauseIndefinite {
                pauseRemaining -= delta
                if pauseRemaining <= 0 {
                    resume()
                    return
                }
            }
            clearAway()
            return

        case .protecting:
            break
        }

        if inBreak {
            clearAway()
            if now >= breakEndAt { endBreak(completed: true) }
            return
        }

        let verdict = settings.idleDetection && !suppressIdle
            ? idle.isAway(thresholdSeconds: settings.idleThresholdSeconds)
            : (away: false, probe: IdleProbe())
        probe = verdict.probe
        isIdle = verdict.away

        if isIdle {
            if awaySince == nil { awaySince = now }
            awaySeconds += delta
            shortDue = shortDue.addingTimeInterval(delta)
            longDue = longDue.addingTimeInterval(delta)
            return
        }

        if awaySince != nil { settleAway(now) }

        focusAccum += delta

        if now >= longDue { beginBreak(.long); return }
        if now >= shortDue { beginBreak(.short); return }

        let toLong = longDue.timeIntervalSince(now)
        if settings.alertBeforeLongBreak {
            if !alertedLong && toLong <= 60 && toLong > 0 {
                alertedLong = true
                onLongBreakSoon?()
            } else if toLong > 70 {
                alertedLong = false
            }
        }
    }

    /// 取出累计工作秒数（用于统计用眼时长）。
    func takeFocusSeconds() -> Int {
        guard focusAccum >= 1 else { return 0 }
        let v = Int(focusAccum)
        focusAccum -= Double(v)
        return v
    }

    func snapshot() -> GuardSnapshot {
        let now = Date()
        var s = GuardSnapshot()
        s.state = state
        s.inBreak = inBreak
        s.kind = kind
        s.idle = isIdle
        s.pauseRemaining = pauseRemainingValue
        s.pauseIndefinite = pauseIndefinite
        s.breakDuration = breakDuration

        if inBreak {
            s.breakRemaining = max(0, breakEndAt.timeIntervalSince(now))
            s.breakProgress = breakDuration > 0 ? 1 - s.breakRemaining / breakDuration : 0
            s.toShort = 0
            s.toLong = 0
            s.shortProgress = 1
        } else {
            s.toShort = max(0, shortDue.timeIntervalSince(now))
            s.toLong = max(0, longDue.timeIntervalSince(now))
            let gap = max(1, shortGapAtStart)
            s.shortProgress = min(1, max(0, 1 - s.toShort / gap))
        }
        return s
    }

    // MARK: - 内部

    private func settleAway(_ now: Date) {
        let seconds = awaySeconds
        awaySince = nil
        awaySeconds = 0
        let resetAfter = TimeInterval(max(1, settings.awayResetMinutes) * 60)
        if seconds >= resetAfter {
            resetShort(now)
            resetLong(now)
            onAwaySettled?(seconds)
            return
        }
        // 离开一会儿就回来：给 60 秒缓冲，不要刚坐下就被叫起来
        let grace: TimeInterval = 60
        if shortDue.timeIntervalSince(now) < grace { shortDue = now.addingTimeInterval(grace) }
        if longDue.timeIntervalSince(now) < grace { longDue = now.addingTimeInterval(grace) }
    }

    private func clearAway() {
        awaySince = nil
        awaySeconds = 0
        isIdle = false
        probe = IdleProbe()
    }

    private func resetShort(_ now: Date) {
        shortGapAtStart = settings.shortGap
        shortDue = now.addingTimeInterval(shortGapAtStart)
    }

    private func resetLong(_ now: Date) {
        longDue = now.addingTimeInterval(settings.longGap)
        alertedLong = false
    }

    private func beginBreak(_ k: BreakKind) {
        kind = k
        inBreak = true
        breakStart = Date()
        breakDuration = k == .short ? settings.shortDuration : settings.longDuration
        breakEndAt = breakStart.addingTimeInterval(breakDuration)
        alertedLong = false
        onBreakStarted?()
    }

    private func endBreak(completed: Bool) {
        let wasKind = kind
        inBreak = false
        let now = Date()
        resetShort(now)
        if wasKind == .long { resetLong(now) }
        onBreakEnded?(completed)
    }

    private func forceEndBreak() {
        inBreak = false
        onBreakEnded?(false)
    }
}
