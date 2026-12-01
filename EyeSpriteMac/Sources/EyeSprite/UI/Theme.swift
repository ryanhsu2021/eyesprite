import SwiftUI

/// 与 Windows 版同一套色板，保证两端观感一致。
enum Palette {
    static let bg = Color(hex: 0xF2F5F3)
    static let card = Color.white
    static let accent = Color(hex: 0x12A174)
    static let accentDeep = Color(hex: 0x0B7D58)
    static let accentSoft = Color(hex: 0xEAF7F1)
    static let accentMid = Color(hex: 0xB4DECB)
    static let textPrimary = Color(hex: 0x13211B)
    static let textSecondary = Color(hex: 0x57675F)
    static let textMuted = Color(hex: 0x8C9A94)
    static let stroke = Color(hex: 0xE4EAE6)
    static let strokeSoft = Color(hex: 0xEFF4F1)
    static let warn = Color(hex: 0xE0961C)
    static let danger = Color(hex: 0xDC5348)
    static let ringTrack = Color(hex: 0xE8F0EB)
    static let sidebar = Color(hex: 0x0E5842)
    static let sidebarText = Color(hex: 0xCFE6DB)
    static let sidebarMuted = Color(hex: 0x8FB3A5)
    static let sidebarActive = Color.white.opacity(0.13)
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}

/// 等宽数字，倒计时跳动时不左右抖。
extension Font {
    static func numeral(_ size: CGFloat, weight: Font.Weight = .light) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

struct Card: ViewModifier {
    var padding: CGFloat = 18
    var radius: CGFloat = 14
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Palette.card)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(Palette.stroke, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.03), radius: 8, y: 2)
    }
}

extension View {
    func card(padding: CGFloat = 18, radius: CGFloat = 14) -> some View {
        modifier(Card(padding: padding, radius: radius))
    }
}

struct SectionTitle: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(Palette.textMuted)
            .textCase(.uppercase)
            .kerning(0.6)
    }
}

/// 主按钮 / 次按钮 / 幽灵按钮
struct PillButtonStyle: ButtonStyle {
    enum Kind { case primary, soft, ghost }
    var kind: Kind = .primary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .padding(.horizontal, 18)
            .padding(.vertical, 9)
            .foregroundStyle(foreground)
            .background(background(pressed: configuration.isPressed))
            .clipShape(Capsule())
            .overlay(
                Capsule().stroke(kind == .ghost ? Palette.stroke : Color.clear, lineWidth: 1)
            )
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.9 : 1)
    }

    private var foreground: Color {
        switch kind {
        case .primary: return .white
        case .soft: return Palette.accentDeep
        case .ghost: return Palette.textSecondary
        }
    }

    private func background(pressed: Bool) -> Color {
        switch kind {
        case .primary: return pressed ? Palette.accentDeep : Palette.accent
        case .soft: return pressed ? Color(hex: 0xDDF2E8) : Palette.accentSoft
        case .ghost: return pressed ? Color(hex: 0xF1F6F3) : .white
        }
    }
}

/// 一行「标题 + 说明 + 右侧控件」
struct SettingRow<Control: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var control: () -> Control

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(Palette.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 11.5))
                        .foregroundStyle(Palette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            control()
        }
        .padding(.vertical, 11)
    }
}

struct DividerLine: View {
    var body: some View {
        Rectangle().fill(Palette.strokeSoft).frame(height: 1)
    }
}
