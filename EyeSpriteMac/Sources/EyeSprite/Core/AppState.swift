import Foundation
import AppKit
import Combine
import UserNotifications
import ServiceManagement

/// 系统侧的小能力：提示音、通知、开机自启。
enum SystemBits {

    static func playBreakSound() {
        // 系统自带音效，音量跟随系统，不额外打包音频文件
        NSSound(named: NSSound.Name("Glass"))?.play()
    }

    static func notify(title: String, body: String) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            let req = UNNotificationRequest(identifier: UUID().uuidString,
                                            content: content,
                                            trigger: nil)
            center.add(req)
        }
    }
}

enum LaunchAtLogin {
    static var isAvailable: Bool { Bundle.main.bundleIdentifier != nil }

    static func apply(_ enabled: Bool) {
        guard isAvailable else { return }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("launch at login: \(error.localizedDescription)")
        }
    }
}

/// 全局状态：设置 + 统计 + 计时引擎 + 每 0.5 秒的心跳。
final class AppState: ObservableObject {

    let settings: AppSettings
    let stats: StatsData
    let engine: GuardEngine

    @Published private(set) var snapshot = GuardSnapshot()
    @Published private(set) var currentTip = ""
    /// 语言切换后自增，强制界面重建文案
    @Published private(set) var langRevision = 0

    /// 状态栏图标每次心跳都要刷新
    var onTick: (() -> Void)?
    var onBreakStarted: (() -> Void)?
    var onBreakEnded: ((Bool) -> Void)?
    var onLongBreakSoon: (() -> Void)?
    var onAwaySettled: ((TimeInterval) -> Void)?

    private var timer: Timer?
    private var bag = Set<AnyCancellable>()
    private var statsSaveCounter = 0
    private var lastMinuteSaved = 0

    init() {
        settings = SettingsStore.load()
        stats = StatsStore.load()
        engine = GuardEngine(settings: settings)
        L10n.apply(settings.language)
        bind()
    }

    private func bind() {
        engine.onBreakStarted = { [weak self] in
            guard let self else { return }
            self.currentTip = TipCatalog.pick(self.settings, avoiding: self.currentTip)
            if self.settings.soundEnabled { SystemBits.playBreakSound() }
            self.onBreakStarted?()
        }
        engine.onBreakEnded = { [weak self] completed in
            guard let self else { return }
            if completed {
                if self.engine.kind == .short { self.stats.addShort() } else { self.stats.addLong() }
            } else {
                self.stats.addSkipped()
            }
            StatsStore.save(self.stats)
            self.onBreakEnded?(completed)
        }
        engine.onLongBreakSoon = { [weak self] in self?.onLongBreakSoon?() }
        engine.onAwaySettled = { [weak self] away in self?.onAwaySettled?(away) }

        // 设置一改就落盘（objectWillChange 在改动之前触发，dispatch 一下拿到新值）
        settings.objectWillChange
            .sink { [weak self] in
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    SettingsStore.save(self.settings)
                }
            }
            .store(in: &bag)
    }

    func start() {
        engine.start()
        tick()
        timer?.invalidate()
        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        engine.tick()
        let secs = engine.takeFocusSeconds()
        if secs > 0 {
            stats.addFocus(seconds: secs)
            statsSaveCounter += secs
        }
        if statsSaveCounter >= 60 {
            statsSaveCounter = 0
            StatsStore.save(stats)
        }
        snapshot = engine.snapshot()
        onTick?()
    }

    // MARK: - 对界面暴露的动作

    func breakNow() { engine.breakNow() }
    func pause20() { engine.pause(20 * 60) }
    func pauseIndefinite() { engine.pause(0) }
    func resume() { engine.resume() }
    func startProtection() { engine.start() }
    func stopProtection() { engine.stop() }
    func skipBreak() { engine.skipBreak() }

    func applyLanguage() {
        L10n.apply(settings.language)
        langRevision += 1
        SettingsStore.save(settings)
    }

    func saveNow() { SettingsStore.save(settings) }

    /// 自检截图时手动刷新一次快照（正常由心跳驱动）
    func refreshSnapshot() { snapshot = engine.snapshot() }

    func restoreDefaultTips() {
        settings.tips = SettingsStore.defaultTips()
        settings.tipsVersion = TipCatalog.version
        SettingsStore.save(settings)
    }

    var enabledTipCount: Int { settings.tips.filter { $0.enabled }.count }
}

// MARK: - 展示辅助

extension GuardSnapshot {
    var stateText: String {
        if inBreak { return L10n.t("st.breaking") }
        switch state {
        case .stopped: return L10n.t("st.stopped")
        case .paused: return L10n.t("st.paused")
        case .protecting: return idle ? L10n.t("st.idle") : L10n.t("st.protecting")
        }
    }
}
