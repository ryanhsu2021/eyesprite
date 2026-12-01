import Foundation
import Combine

struct DayStat: Codable, Equatable {
    var shortCount = 0
    var longCount = 0
    var skipped = 0
    var focusSeconds = 0
}

/// 按天统计，落盘到 stats.json。只存在本机。
final class StatsData: ObservableObject, Codable {
    @Published var days: [String: DayStat] = [:]

    static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func key(_ date: Date = Date()) -> String { dayFormatter.string(from: date) }

    var today: DayStat { days[Self.key()] ?? DayStat() }

    func addShort() { mutate { $0.shortCount += 1 } }
    func addLong() { mutate { $0.longCount += 1 } }
    func addSkipped() { mutate { $0.skipped += 1 } }

    func addFocus(seconds: Int) {
        guard seconds > 0 else { return }
        mutate { $0.focusSeconds += seconds }
    }

    private func mutate(_ body: (inout DayStat) -> Void) {
        let k = Self.key()
        var d = days[k] ?? DayStat()
        body(&d)
        days[k] = d
    }

    /// 最近 n 天（从早到晚），缺的那天补零。
    func recent(_ n: Int) -> [(date: Date, stat: DayStat)] {
        var out: [(Date, DayStat)] = []
        let cal = Calendar.current
        for i in stride(from: n - 1, through: 0, by: -1) {
            if let d = cal.date(byAdding: .day, value: -i, to: Date()) {
                out.append((d, days[Self.key(d)] ?? DayStat()))
            }
        }
        return out
    }

    var allTimeShort: Int { days.values.reduce(0) { $0 + $1.shortCount } }
    var allTimeLong: Int { days.values.reduce(0) { $0 + $1.longCount } }
    var allTimeFocusMinutes: Int { days.values.reduce(0) { $0 + $1.focusSeconds } / 60 }

    /// 只保留最近 180 天，避免文件无限长大。
    func prune() {
        let cutoff = Calendar.current.date(byAdding: .day, value: -180, to: Date()) ?? Date()
        let limit = Self.key(cutoff)
        days = days.filter { $0.key >= limit }
    }

    enum CodingKeys: String, CodingKey { case days }

    init() {}

    required init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        days = (try? c.decode([String: DayStat].self, forKey: .days)) ?? [:]
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(days, forKey: .days)
    }
}

enum StatsStore {
    static func load() -> StatsData {
        guard let data = try? Data(contentsOf: Paths.stats),
              let s = try? JSONDecoder().decode(StatsData.self, from: data) else {
            return StatsData()
        }
        s.prune()
        return s
    }

    static func save(_ s: StatsData) {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? enc.encode(s) { try? data.write(to: Paths.stats, options: .atomic) }
    }
}
