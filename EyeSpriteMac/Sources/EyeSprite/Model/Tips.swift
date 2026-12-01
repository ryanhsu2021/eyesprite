import Foundation

/// 内置提示语目录。文案放在 L10n 里，随语言实时切换；用户改写后优先用改写内容。
enum TipCatalog {
    static let version = 2

    static let builtinIds: [String] = [
        "blink", "faraway", "kegel", "breathe", "neck", "stand", "squat", "eight",
        "palms", "temple", "waist", "wrist", "water", "walk", "focus", "yawn"
    ]

    /// 某条提示语当前该显示的文字。
    static func text(for item: TipItem) -> String {
        if item.custom { return item.text.trimmingCharacters(in: .whitespacesAndNewlines) }
        let own = item.text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !own.isEmpty { return own }
        return L10n.t("tip." + item.id)
    }

    /// 当前可用的提示语（已勾选且非空）。
    static func activeTexts(_ s: AppSettings) -> [String] {
        s.tips
            .filter { $0.enabled }
            .map { text(for: $0) }
            .filter { !$0.isEmpty }
    }

    /// 随机挑一条，尽量避免和上一条重复。
    static func pick(_ s: AppSettings, avoiding last: String) -> String {
        let pool = activeTexts(s)
        guard !pool.isEmpty else { return "" }
        if pool.count == 1 { return pool[0] }
        var choice = pool.randomElement() ?? ""
        var guardCount = 0
        while choice == last && guardCount < 6 {
            choice = pool.randomElement() ?? ""
            guardCount += 1
        }
        return choice
    }
}
