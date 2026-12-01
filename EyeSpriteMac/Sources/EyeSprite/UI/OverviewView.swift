import SwiftUI
import AppKit

enum Page: String, CaseIterable {
    case overview, stats, settings
    var titleKey: String {
        switch self {
        case .overview: return "nav.overview"
        case .stats: return "nav.stats"
        case .settings: return "nav.settings"
        }
    }
    var symbol: String {
        switch self {
        case .overview: return "circle.dotted"
        case .stats: return "chart.bar.fill"
        case .settings: return "gearshape"
        }
    }
}

final class Navigator: ObservableObject {
    @Published var page: Page = .overview
}

struct RootView: View {
    @ObservedObject var state: AppState
    @ObservedObject var nav: Navigator

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            content
        }
        .frame(minWidth: 880, minHeight: 600)
        .background(Palette.bg)
        .id(state.langRevision)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 9) {
                Circle()
                    .fill(Palette.accent)
                    .frame(width: 9, height: 9)
                Text(L10n.t("app.name"))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .padding(.top, 34)
            .padding(.horizontal, 20)

            VStack(spacing: 4) {
                ForEach(Page.allCases, id: \.self) { p in
                    navRow(p)
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 22)

            Spacer()

            VStack(alignment: .leading, spacing: 4) {
                Text(statusLine)
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.sidebarMuted)
                Text("v\(AppInfo.version)")
                    .font(.system(size: 10.5))
                    .foregroundStyle(Palette.sidebarMuted.opacity(0.7))
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 18)
        }
        .frame(width: 196)
        .background(Palette.sidebar)
        .overlay(alignment: .trailing) {
            // 无边框窗口的拖动区域靠侧栏承担
            Color.clear.frame(width: 1)
        }
    }

    private var statusLine: String {
        let snap = state.snapshot
        if snap.inBreak { return L10n.t("st.breaking") }
        switch snap.state {
        case .stopped: return L10n.t("st.stopped")
        case .paused: return L10n.t("st.paused")
        case .protecting: return snap.idle ? L10n.t("st.idle") : L10n.t("st.protecting")
        }
    }

    private func navRow(_ p: Page) -> some View {
        Button {
            nav.page = p
        } label: {
            HStack(spacing: 10) {
                Image(systemName: p.symbol)
                    .font(.system(size: 12.5, weight: .medium))
                    .frame(width: 17, height: 15)
                Text(L10n.t(p.titleKey))
                    .font(.system(size: 13, weight: nav.page == p ? .semibold : .regular))
                Spacer()
            }
            .foregroundStyle(nav.page == p ? Color.white : Palette.sidebarText)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(nav.page == p ? Palette.sidebarActive : Color.clear)
            )
            .overlay(alignment: .leading) {
                if nav.page == p {
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(Color(hex: 0x5BE0A8))
                        .frame(width: 3, height: 16)
                        .offset(x: -6)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private var content: some View {
        switch nav.page {
        case .overview: OverviewView(state: state)
        case .stats: StatsView(state: state)
        case .settings: SettingsView(state: state)
        }
    }
}

enum AppInfo {
    static var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
    }
}

// MARK: - 概览

struct OverviewView: View {
    @ObservedObject var state: AppState

    private var snap: GuardSnapshot { state.snapshot }
    private var s: AppSettings { state.settings }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                heroCard
                statCards
                actionRow
                idleHint
            }
            .padding(28)
        }
        .background(Palette.bg)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(L10n.t("nav.overview"))
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Palette.textPrimary)
            Spacer()
            HStack(spacing: 7) {
                Circle().fill(dotColor).frame(width: 7, height: 7)
                Text(snap.stateText)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Palette.textSecondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Capsule().fill(Palette.card))
            .overlay(Capsule().stroke(Palette.stroke, lineWidth: 1))
        }
    }

    private var dotColor: Color {
        if snap.inBreak { return Palette.accent }
        switch snap.state {
        case .stopped: return Palette.textMuted
        case .paused: return Palette.warn
        case .protecting: return snap.idle ? Palette.warn : Palette.accent
        }
    }

    private var mainRemaining: TimeInterval {
        if snap.inBreak { return snap.breakRemaining }
        if snap.state == .paused { return snap.pauseRemaining }
        return snap.toShort
    }

    private var mainLabel: String {
        if snap.inBreak {
            return snap.kind == .short ? L10n.t("ov.breakRemaining") : L10n.t("br.longRemaining")
        }
        if snap.state == .paused { return L10n.t("ov.pauseRemaining") }
        if snap.state == .stopped { return L10n.t("ov.stoppedLabel") }
        return L10n.t("ov.toNextShort")
    }

    private var progress: Double {
        if snap.inBreak { return snap.breakProgress }
        if snap.state == .paused { return 0 }
        return snap.shortProgress
    }

    private var heroCard: some View {
        HStack(alignment: .center, spacing: 34) {
            ZStack {
                Circle().stroke(Palette.ringTrack, lineWidth: 10)
                Circle()
                    .trim(from: 0, to: progress < 0.005 ? 0 : progress)
                    .stroke(Palette.accent, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.5), value: progress)
                VStack(spacing: 6) {
                    Text(clock(mainRemaining))
                        .font(.numeral(46, weight: .light))
                        .foregroundStyle(Palette.textPrimary)
                    Text(mainLabel)
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.textMuted)
                }
            }
            .frame(width: 196, height: 196)

            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top, spacing: 34) {
                    metric(L10n.t("ov.toNextLong"), clock(snap.toLong), "")
                    metric(L10n.t("ov.todayFocus"), "\(state.stats.today.focusSeconds / 60)", L10n.t("unit.min"))
                }

                longBreakBar

                if snap.idle {
                    Text(L10n.t("ov.idleShifted"))
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.warn)
                }

                Text(L10n.f("ov.idleOn", L10n.minutes(s.idleThresholdSeconds / 60), L10n.minutes(s.awayResetMinutes)))
                    .font(.system(size: 11.5))
                    .foregroundStyle(Palette.textMuted)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 430, alignment: .leading)
                    .opacity(s.idleDetection ? 1 : 0)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 26)
    }

    private func metric(_ title: String, _ value: String, _ unit: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(Palette.textMuted)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(.numeral(21, weight: .medium))
                    .foregroundStyle(Palette.textPrimary)
                if !unit.isEmpty {
                    Text(unit).font(.system(size: 10.5)).foregroundStyle(Palette.textMuted)
                }
            }
        }
    }

    private var longBreakBar: some View {
        let total = max(1, s.longGap)
        let passed = min(1, max(0, 1 - snap.toLong / total))
        return VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(L10n.t("ov.longProgress"))
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.textMuted)
                Spacer()
                Text(clock(snap.toLong))
                    .font(.numeral(10.5, weight: .medium))
                    .foregroundStyle(Palette.textSecondary)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.ringTrack)
                    Capsule().fill(Palette.accentMid)
                        .frame(width: max(3, geo.size.width * passed))
                }
            }
            .frame(height: 5)
        }
        .frame(width: 320)
    }

    private var statCards: some View {
        HStack(spacing: 14) {
            statCard(L10n.t("ov.todayShort"), "\(state.stats.today.shortCount)", L10n.t("unit.times"))
            statCard(L10n.t("ov.todayLong"), "\(state.stats.today.longCount)", L10n.t("unit.times"))
            statCard(L10n.t("st.skipped"), "\(state.stats.today.skipped)", L10n.t("unit.times"))
        }
    }

    private func statCard(_ title: String, _ value: String, _ unit: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 11.5)).foregroundStyle(Palette.textMuted)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.numeral(26, weight: .medium)).foregroundStyle(Palette.textPrimary)
                Text(unit).font(.system(size: 11)).foregroundStyle(Palette.textMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 16)
    }

    private var actionRow: some View {
        HStack(spacing: 10) {
            Button(L10n.t("ov.breakNow")) { state.breakNow() }
                .buttonStyle(PillButtonStyle(kind: .primary))
                .disabled(snap.state != .protecting || snap.inBreak)

            switch snap.state {
            case .protecting:
                Button(L10n.t("ov.pause")) { state.pause20() }
                    .buttonStyle(PillButtonStyle(kind: .soft))
            case .paused:
                Button(L10n.t("ov.resume")) { state.resume() }
                    .buttonStyle(PillButtonStyle(kind: .soft))
            case .stopped:
                Button(L10n.t("ov.start")) { state.startProtection() }
                    .buttonStyle(PillButtonStyle(kind: .soft))
            }

            Button(L10n.t("ov.preview")) { preview() }
                .buttonStyle(PillButtonStyle(kind: .ghost))

            Spacer()
        }
    }

    @ViewBuilder private var idleHint: some View {
        if !s.idleDetection {
            Text(L10n.t("ov.idleOff"))
                .font(.system(size: 11.5))
                .foregroundStyle(Palette.textMuted)
                .padding(.top, -4)
        }
    }

    private func preview() {
        NotificationCenter.default.post(name: .eyeSpritePreview, object: nil)
    }

    private func clock(_ t: TimeInterval) -> String {
        let v = max(0, Int(t.rounded()))
        let h = v / 3600, m = (v % 3600) / 60, sec = v % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%02d:%02d", m, sec)
    }
}

extension Notification.Name {
    static let eyeSpritePreview = Notification.Name("eyeSprite.preview")
}
