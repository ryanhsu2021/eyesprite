import Foundation
import Combine

/// 一条休息提示语。内置条目的 text 为空表示用系统文案（随语言切换），自定义条目才有固定文字。
struct TipItem: Codable, Identifiable, Equatable {
    var id: String
    var text: String = ""
    var enabled: Bool = true
    var custom: Bool = false

    var isBuiltin: Bool { !custom }
}

/// 全部可配置项，落盘到 ~/Library/Application Support/EyeSprite/settings.json
final class AppSettings: ObservableObject, Codable {

    // 计时（默认：每 30 分钟短休 1 分钟；每 60 分钟长休 5 分钟）
    @Published var shortGapMinutes = 30
    @Published var shortDurationMinutes = 1
    @Published var longGapMinutes = 60
    @Published var longDurationMinutes = 5

    // 行为
    @Published var forceBreak = false
    /// 空闲检测默认关闭，由用户主动开启（设置页会展开一段原理说明）。
    @Published var idleDetection = false
    /// 无键鼠输入多久算离开（秒）。
    @Published var idleThresholdSeconds = 120
    /// 离开超过多少分钟算「已经休息过」，回来重新计时。
    @Published var awayResetMinutes = 5

    @Published var alertBeforeLongBreak = true
    @Published var soundEnabled = true
    @Published var launchAtLogin = false
    @Published var startMinimized = true
    /// auto / zh-Hans / en
    @Published var language = "auto"

    @Published var tipsVersion = 2
    @Published var tips: [TipItem] = []
    @Published var settingsVersion = 1

    init() {
        tips = SettingsStore.defaultTips()
    }

    // 计算属性：引擎只认这些，改设置即时生效
    var shortGap: TimeInterval { TimeInterval(max(1, shortGapMinutes) * 60) }
    var shortDuration: TimeInterval { TimeInterval(max(1, shortDurationMinutes) * 60) }
    var longGap: TimeInterval { TimeInterval(max(5, longGapMinutes) * 60) }
    var longDuration: TimeInterval { TimeInterval(max(1, longDurationMinutes) * 60) }

    // MARK: - Codable

    enum CodingKeys: String, CodingKey {
        case shortGapMinutes, shortDurationMinutes, longGapMinutes, longDurationMinutes
        case forceBreak, idleDetection, idleThresholdSeconds, awayResetMinutes
        case alertBeforeLongBreak, soundEnabled, launchAtLogin, startMinimized
        case language, tips, tipsVersion, settingsVersion
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func int(_ k: CodingKeys, _ d: Int) -> Int { (try? c.decode(Int.self, forKey: k)) ?? d }
        func bool(_ k: CodingKeys, _ d: Bool) -> Bool { (try? c.decode(Bool.self, forKey: k)) ?? d }

        shortGapMinutes = int(.shortGapMinutes, 30)
        shortDurationMinutes = int(.shortDurationMinutes, 1)
        longGapMinutes = int(.longGapMinutes, 60)
        longDurationMinutes = int(.longDurationMinutes, 5)
        forceBreak = bool(.forceBreak, false)
        idleDetection = bool(.idleDetection, false)
        idleThresholdSeconds = int(.idleThresholdSeconds, 120)
        awayResetMinutes = int(.awayResetMinutes, 5)
        alertBeforeLongBreak = bool(.alertBeforeLongBreak, true)
        soundEnabled = bool(.soundEnabled, true)
        launchAtLogin = bool(.launchAtLogin, false)
        startMinimized = bool(.startMinimized, true)
        language = (try? c.decode(String.self, forKey: .language)) ?? "auto"
        tipsVersion = int(.tipsVersion, 0)
        settingsVersion = int(.settingsVersion, 0)
        tips = (try? c.decode([TipItem].self, forKey: .tips)) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(shortGapMinutes, forKey: .shortGapMinutes)
        try c.encode(shortDurationMinutes, forKey: .shortDurationMinutes)
        try c.encode(longGapMinutes, forKey: .longGapMinutes)
        try c.encode(longDurationMinutes, forKey: .longDurationMinutes)
        try c.encode(forceBreak, forKey: .forceBreak)
        try c.encode(idleDetection, forKey: .idleDetection)
        try c.encode(idleThresholdSeconds, forKey: .idleThresholdSeconds)
        try c.encode(awayResetMinutes, forKey: .awayResetMinutes)
        try c.encode(alertBeforeLongBreak, forKey: .alertBeforeLongBreak)
        try c.encode(soundEnabled, forKey: .soundEnabled)
        try c.encode(launchAtLogin, forKey: .launchAtLogin)
        try c.encode(startMinimized, forKey: .startMinimized)
        try c.encode(language, forKey: .language)
        try c.encode(tips, forKey: .tips)
        try c.encode(tipsVersion, forKey: .tipsVersion)
        try c.encode(settingsVersion, forKey: .settingsVersion)
    }
}

enum Paths {
    static var support: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("EyeSprite", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }
    static var settings: URL { support.appendingPathComponent("settings.json") }
    static var stats: URL { support.appendingPathComponent("stats.json") }
}

enum SettingsStore {

    static func load() -> AppSettings {
        guard let data = try? Data(contentsOf: Paths.settings),
              let s = try? JSONDecoder().decode(AppSettings.self, from: data) else {
            let s = AppSettings()
            save(s)
            return s
        }
        clamp(s)
        migrate(s)
        return s
    }

    static func save(_ s: AppSettings) {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? enc.encode(s) { try? data.write(to: Paths.settings, options: .atomic) }
    }

    /// 越界值兜底，避免手改配置文件把计时搞坏。
    private static func clamp(_ s: AppSettings) {
        s.shortGapMinutes = min(max(s.shortGapMinutes, 1), 480)
        s.shortDurationMinutes = min(max(s.shortDurationMinutes, 1), 60)
        s.longGapMinutes = min(max(s.longGapMinutes, 5), 480)
        s.longDurationMinutes = min(max(s.longDurationMinutes, 1), 60)
        s.idleThresholdSeconds = min(max(s.idleThresholdSeconds, 60), 600)
        s.awayResetMinutes = min(max(s.awayResetMinutes, 1), 30)
        if s.tips.isEmpty { s.tips = defaultTips() }
    }

    private static func migrate(_ s: AppSettings) {
        if s.settingsVersion < 1 {
            s.idleDetection = false
            s.settingsVersion = 1
        }
        if s.tipsVersion < TipCatalog.version {
            for item in defaultTips() where !s.tips.contains(where: { $0.id == item.id }) {
                s.tips.append(item)
            }
            s.tipsVersion = TipCatalog.version
        }
        // 内置条目补齐（用户删掉后再恢复默认会用到）
        for builtin in defaultTips() where !s.tips.contains(where: { $0.id == builtin.id }) {
            s.tips.append(builtin)
        }
    }

    static func defaultTips() -> [TipItem] {
        TipCatalog.builtinIds.map { TipItem(id: $0, text: "", enabled: true) }
    }
}
