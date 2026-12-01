import SwiftUI

struct StatsView: View {
    @ObservedObject var state: AppState

    private var stats: StatsData { state.stats }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                todayCards
                weekCard
                allTimeCard
            }
            .padding(28)
        }
        .background(Palette.bg)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L10n.t("st.title"))
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Palette.textPrimary)
            Text(L10n.t("st.subtitle"))
                .font(.system(size: 11.5))
                .foregroundStyle(Palette.textMuted)
        }
    }

    private var todayCards: some View {
        HStack(spacing: 14) {
            cell(L10n.t("st.short"), "\(stats.today.shortCount)", L10n.t("unit.times"), Palette.accent)
            cell(L10n.t("st.long"), "\(stats.today.longCount)", L10n.t("unit.times"), Palette.accentDeep)
            cell(L10n.t("st.skipped"), "\(stats.today.skipped)", L10n.t("unit.times"), Palette.warn)
            cell(L10n.t("st.focus"), "\(stats.today.focusSeconds / 60)", L10n.t("unit.min"), Palette.textPrimary)
        }
    }

    private func cell(_ title: String, _ value: String, _ unit: String, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 11.5)).foregroundStyle(Palette.textMuted)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.numeral(24, weight: .medium)).foregroundStyle(tint)
                Text(unit).font(.system(size: 11)).foregroundStyle(Palette.textMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 16)
    }

    private var weekCard: some View {
        let data = stats.recent(7)
        let maxValue = max(1, data.map { $0.stat.shortCount + $0.stat.longCount }.max() ?? 1)
        return VStack(alignment: .leading, spacing: 16) {
            SectionTitle(text: L10n.t("st.week"))
            if maxValue <= 1 && data.allSatisfy({ $0.stat.shortCount + $0.stat.longCount == 0 }) {
                Text(L10n.t("st.empty"))
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.textMuted)
                    .frame(maxWidth: .infinity, minHeight: 150)
            } else {
            HStack(alignment: .bottom, spacing: 12) {
                ForEach(Array(data.enumerated()), id: \.offset) { _, item in
                    let total = item.stat.shortCount + item.stat.longCount
                    VStack(spacing: 6) {
                        Text("\(total)")
                            .font(.numeral(10.5, weight: .medium))
                            .foregroundStyle(total > 0 ? Palette.textSecondary : Palette.textMuted.opacity(0.5))
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(total > 0 ? Palette.accent.opacity(0.85) : Palette.strokeSoft)
                            .frame(height: max(4, CGFloat(total) / CGFloat(maxValue) * 108))
                        Text(item.date, format: .dateTime.month(.twoDigits).day(.twoDigits))
                            .font(.system(size: 10))
                            .foregroundStyle(Palette.textMuted)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 168, alignment: .bottom)
            }
        }
        .card(padding: 20)
    }

    private var allTimeCard: some View {
        HStack(spacing: 26) {
            SectionTitle(text: L10n.t("st.total"))
            Text("\(stats.allTimeShort) \(L10n.t("st.short"))")
                .font(.system(size: 12.5))
                .foregroundStyle(Palette.textSecondary)
            Text("\(stats.allTimeLong) \(L10n.t("st.long"))")
                .font(.system(size: 12.5))
                .foregroundStyle(Palette.textSecondary)
            Text("\(stats.allTimeFocusMinutes) \(L10n.t("unit.min"))")
                .font(.system(size: 12.5))
                .foregroundStyle(Palette.textSecondary)
            Spacer()
        }
        .card(padding: 18)
    }
}
