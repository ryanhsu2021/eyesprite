import SwiftUI

struct MiniStepper: View {
    let text: String
    var minus: () -> Void
    var plus: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            step("minus", action: minus)
            Text(text)
                .font(.system(size: 12.5, weight: .medium, design: .monospaced))
                .foregroundStyle(Palette.textPrimary)
                .frame(width: 76)
            step("plus", action: plus)
        }
        .background(RoundedRectangle(cornerRadius: 8).fill(Palette.strokeSoft))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Palette.stroke, lineWidth: 1))
    }

    private func step(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Palette.textSecondary)
                .frame(width: 26, height: 26)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct SettingsView: View {
    @ObservedObject var state: AppState
    @ObservedObject var settings: AppSettings

    init(state: AppState) {
        self.state = state
        self.settings = state.settings
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                rhythmCard
                behaviorCard
                generalCard
                tipsCard
                Spacer(minLength: 8)
            }
            .padding(28)
        }
        .background(Palette.bg)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(L10n.t("se.title"))
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Palette.textPrimary)
            Text(L10n.t("se.autoSaved"))
                .font(.system(size: 11))
                .foregroundStyle(Palette.textMuted)
            Spacer()
        }
    }

    // MARK: - 节奏

    private var rhythmCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(text: L10n.t("se.rhythm")).padding(.bottom, 4)

            SettingRow(title: L10n.t("se.shortGap"), subtitle: L10n.t("se.shortGapDesc")) {
                MiniStepper(text: L10n.minutes(settings.shortGapMinutes),
                            minus: { settings.shortGapMinutes = max(1, settings.shortGapMinutes - 5) },
                            plus: { settings.shortGapMinutes = min(480, settings.shortGapMinutes + 5) })
            }
            DividerLine()
            SettingRow(title: L10n.t("se.shortDuration"), subtitle: L10n.t("se.shortDurationDesc")) {
                MiniStepper(text: L10n.minutes(settings.shortDurationMinutes),
                            minus: { settings.shortDurationMinutes = max(1, settings.shortDurationMinutes - 1) },
                            plus: { settings.shortDurationMinutes = min(60, settings.shortDurationMinutes + 1) })
            }
            DividerLine()
            SettingRow(title: L10n.t("se.longGap"), subtitle: L10n.t("se.longGapDesc")) {
                MiniStepper(text: L10n.minutes(settings.longGapMinutes),
                            minus: { settings.longGapMinutes = max(5, settings.longGapMinutes - 5) },
                            plus: { settings.longGapMinutes = min(480, settings.longGapMinutes + 5) })
            }
            DividerLine()
            SettingRow(title: L10n.t("se.longDuration"), subtitle: L10n.t("se.longDurationDesc")) {
                MiniStepper(text: L10n.minutes(settings.longDurationMinutes),
                            minus: { settings.longDurationMinutes = max(1, settings.longDurationMinutes - 1) },
                            plus: { settings.longDurationMinutes = min(60, settings.longDurationMinutes + 1) })
            }
        }
        .card(padding: 20)
    }

    // MARK: - 行为

    private var behaviorCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(text: L10n.t("se.behavior")).padding(.bottom, 4)

            SettingRow(title: L10n.t("se.force"), subtitle: L10n.t("se.forceDesc")) {
                Toggle("", isOn: $settings.forceBreak)
                    .labelsHidden().toggleStyle(.switch).tint(Palette.accent)
            }
            DividerLine()
            SettingRow(title: L10n.t("se.idle"), subtitle: L10n.t("se.idleDesc")) {
                Toggle("", isOn: $settings.idleDetection)
                    .labelsHidden().toggleStyle(.switch).tint(Palette.accent)
            }

            if settings.idleDetection {
                idlePanel.padding(.bottom, 12)
            }

            DividerLine()
            SettingRow(title: L10n.t("se.alert"), subtitle: L10n.t("se.alertDesc")) {
                Toggle("", isOn: $settings.alertBeforeLongBreak)
                    .labelsHidden().toggleStyle(.switch).tint(Palette.accent)
            }
            DividerLine()
            SettingRow(title: L10n.t("se.sound"), subtitle: L10n.t("se.soundDesc")) {
                HStack(spacing: 10) {
                    Button {
                        SystemBits.playBreakSound()
                    } label: {
                        Image(systemName: "speaker.wave.2")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Palette.accentDeep)
                            .frame(width: 26, height: 24)
                            .background(RoundedRectangle(cornerRadius: 7).fill(Palette.accentSoft))
                    }
                    .buttonStyle(.plain)
                    Toggle("", isOn: $settings.soundEnabled)
                        .labelsHidden().toggleStyle(.switch).tint(Palette.accent)
                }
            }
        }
        .card(padding: 20)
    }

    private var idlePanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.t("se.idlePrinciple"))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Palette.accentDeep)
            Text(L10n.t("se.idlePrincipleBody"))
                .font(.system(size: 11.5))
                .foregroundStyle(Palette.textSecondary)
                .lineSpacing(3.5)
                .fixedSize(horizontal: false, vertical: true)

            SettingRow(title: L10n.t("se.idleThreshold")) {
                MiniStepper(text: L10n.minutes(settings.idleThresholdSeconds / 60),
                            minus: { settings.idleThresholdSeconds = max(60, settings.idleThresholdSeconds - 60) },
                            plus: { settings.idleThresholdSeconds = min(600, settings.idleThresholdSeconds + 60) })
            }
            SettingRow(title: L10n.t("se.idleAwayReset")) {
                MiniStepper(text: L10n.minutes(settings.awayResetMinutes),
                            minus: { settings.awayResetMinutes = max(1, settings.awayResetMinutes - 1) },
                            plus: { settings.awayResetMinutes = min(30, settings.awayResetMinutes + 1) })
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Palette.accentSoft.opacity(0.65)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Palette.accentMid.opacity(0.6), lineWidth: 1))
    }

    // MARK: - 通用

    private var generalCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(text: L10n.t("se.general")).padding(.bottom, 4)

            SettingRow(title: L10n.t("se.startup"), subtitle: L10n.t("se.startupDesc")) {
                Toggle("", isOn: $settings.launchAtLogin)
                    .labelsHidden().toggleStyle(.switch).tint(Palette.accent)
                    .onChange(of: settings.launchAtLogin) { v in
                        LaunchAtLogin.apply(v)
                    }
            }
            DividerLine()
            SettingRow(title: L10n.t("se.minimized"), subtitle: L10n.t("se.minimizedDesc")) {
                Toggle("", isOn: $settings.startMinimized)
                    .labelsHidden().toggleStyle(.switch).tint(Palette.accent)
            }
            DividerLine()
            SettingRow(title: L10n.t("se.language"), subtitle: L10n.t("se.langDesc")) {
                Picker("", selection: $settings.language) {
                    Text(L10n.t("se.langAuto")).tag("auto")
                    Text("中文").tag("zh-Hans")
                    Text("English").tag("en")
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 240)
                .onChange(of: settings.language) { _ in
                    state.applyLanguage()
                }
            }
        }
        .card(padding: 20)
    }

    // MARK: - 提示语

    private var tipsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionTitle(text: L10n.t("se.tipsSection"))
                Spacer()
                Text(L10n.f("se.tipsEnabled", state.enabledTipCount, settings.tips.count))
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.textMuted)
            }

            Text(L10n.t("se.tipsDesc"))
                .font(.system(size: 11.5))
                .foregroundStyle(Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 0) {
                ForEach($settings.tips) { $item in
                    tipsRow($item)
                    DividerLine()
                }
            }
            .background(RoundedRectangle(cornerRadius: 10).fill(Palette.strokeSoft.opacity(0.5)))

            if state.enabledTipCount == 0 {
                Text(L10n.t("se.tipsEmpty"))
                    .font(.system(size: 11.5))
                    .foregroundStyle(Palette.warn)
            }

            HStack(spacing: 10) {
                Button(L10n.t("se.tipsAdd")) {
                    settings.tips.append(TipItem(id: UUID().uuidString, text: "", enabled: true, custom: true))
                }
                .buttonStyle(PillButtonStyle(kind: .soft))

                Button(L10n.t("se.tipsReset")) {
                    state.restoreDefaultTips()
                }
                .buttonStyle(PillButtonStyle(kind: .ghost))

                Spacer()
                Text(L10n.t("se.tipsHint"))
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.textMuted)
            }
            .padding(.top, 2)
        }
        .card(padding: 20)
    }

    private func tipsRow(_ item: Binding<TipItem>) -> some View {
        HStack(spacing: 11) {
            Button {
                item.wrappedValue.enabled.toggle()
            } label: {
                Image(systemName: item.wrappedValue.enabled ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 15))
                    .foregroundStyle(item.wrappedValue.enabled ? Palette.accent : Palette.textMuted.opacity(0.6))
            }
            .buttonStyle(.plain)

            TextField(placeholder(item.wrappedValue), text: item.text)
                .textFieldStyle(.plain)
                .font(.system(size: 12.5))
                .foregroundStyle(item.wrappedValue.enabled ? Palette.textPrimary : Palette.textMuted)
                .padding(.vertical, 8)

            if item.wrappedValue.custom {
                Button {
                    settings.tips.removeAll { $0.id == item.wrappedValue.id }
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 11))
                        .foregroundStyle(Palette.textMuted)
                }
                .buttonStyle(.plain)
                .help(L10n.t("se.tipsDelete"))
            }
        }
        .padding(.horizontal, 12)
    }

    private func placeholder(_ item: TipItem) -> String {
        if item.custom {
            return L10n.t("se.tipsPlaceholder")
        }
        let own = item.text
        if !own.isEmpty { return own }
        return L10n.t("tip." + item.id)
    }
}
