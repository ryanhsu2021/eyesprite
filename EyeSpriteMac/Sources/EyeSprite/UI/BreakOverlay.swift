import SwiftUI
import AppKit

/// 深色休息遮罩：每块屏幕一扇窗口，铺满整屏，盖住菜单栏和 Dock。
final class OverlayWindow: NSWindow {
    var onEscape: (() -> Void)?
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { onEscape?() } else { super.keyDown(with: event) }
    }
}

final class BreakOverlayController {

    private var windows: [OverlayWindow] = []
    private var previewTimer: Timer?

    var isShowing: Bool { !windows.isEmpty }

    func show(state: AppState, preview: Bool, onSkip: @escaping () -> Void) {
        close()
        let screens = NSScreen.screens
        for screen in screens {
            let win = OverlayWindow(contentRect: screen.frame,
                                    styleMask: [.borderless],
                                    backing: .buffered,
                                    defer: false,
                                    screen: screen)
            win.isOpaque = true
            win.backgroundColor = .black
            win.level = .screenSaver
            win.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
            win.hasShadow = false
            win.isMovable = false
            win.ignoresMouseEvents = false
            win.onEscape = onSkip
            win.contentView = NSHostingView(rootView: BreakView(state: state, preview: preview, onSkip: onSkip))
            win.setFrame(screen.frame, display: true)
            win.orderFrontRegardless()
            windows.append(win)
        }
        if let first = windows.first { first.makeKeyAndOrderFront(nil) }

        if preview {
            previewTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: false) { [weak self] _ in
                self?.close()
                onSkip()
            }
        }
    }

    func close() {
        previewTimer?.invalidate()
        previewTimer = nil
        for w in windows {
            w.orderOut(nil)
            w.contentView = nil
        }
        windows.removeAll()
    }
}

// MARK: - 遮罩界面

struct BreakView: View {
    @ObservedObject var state: AppState
    let preview: Bool
    var onSkip: () -> Void

    private var snap: GuardSnapshot { state.snapshot }

    var body: some View {
        ZStack {
            RadialGradient(colors: [Color(hex: 0x1A3B31), Color(hex: 0x0B1D17), Color(hex: 0x050C09)],
                           center: .init(x: 0.5, y: 0.34),
                           startRadius: 0, endRadius: 900)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
                center
                Spacer(minLength: 0)
                bottomBar
            }
            .padding(.horizontal, 40)
            .padding(.vertical, 30)
        }
        .preferredColorScheme(.dark)
    }

    private var topBar: some View {
        HStack {
            if preview {
                Text(L10n.t("br.previewBadge"))
                    .font(.system(size: 11.5, weight: .semibold))
                    .kerning(1.2)
                    .foregroundStyle(.white.opacity(0.95))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(.white.opacity(0.14)))
            }
            Spacer()
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                HStack(spacing: 9) {
                    Text(L10n.t("br.now"))
                        .font(.system(size: 12.5))
                        .foregroundStyle(.white.opacity(0.65))
                    Text(ctx.date, format: .dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
                        .font(.system(size: 17, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Capsule().fill(.white.opacity(0.08)))
            }
        }
    }

    private var center: some View {
        VStack(spacing: 26) {
            ZStack {
                Circle()
                    .stroke(.white.opacity(0.09), lineWidth: 3)
                    .frame(width: 232, height: 232)
                Circle()
                    .trim(from: 0, to: max(0.004, snap.breakProgress))
                    .stroke(Palette.accent.opacity(0.95),
                            style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 232, height: 232)
                    .animation(.linear(duration: 0.5), value: snap.breakProgress)

                VStack(spacing: 8) {
                    Text(formatted(snap.breakRemaining))
                        .font(.numeral(58, weight: .ultraLight))
                        .foregroundStyle(.white)
                        .monospacedDigit()
                    Text(snap.kind == .short ? L10n.t("br.remaining") : L10n.t("br.longRemaining"))
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }

            VStack(spacing: 10) {
                Text(snap.kind == .short ? L10n.t("br.shortTitle") : L10n.t("br.longTitle"))
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(.white.opacity(0.92))

                Text(state.currentTip)
                    .font(.system(size: 20, weight: .regular))
                    .foregroundStyle(.white.opacity(0.88))
                    .multilineTextAlignment(.center)
                    .lineSpacing(6)
                    .frame(maxWidth: 620)
            }
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 14) {
            if state.settings.forceBreak && !preview {
                Text(L10n.t("br.forceHint"))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.white.opacity(0.45))
            } else {
                Button(action: onSkip) {
                    Text(preview ? L10n.t("br.leavePreview") : L10n.t("br.skip"))
                        .font(.system(size: 13.5))
                        .foregroundStyle(.white.opacity(0.9))
                        .padding(.horizontal, 22)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(.white.opacity(0.08)))
                        .overlay(Capsule().stroke(.white.opacity(0.24), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }

            Text(L10n.t("br.brand"))
                .font(.system(size: 11))
                .kerning(1.6)
                .foregroundStyle(.white.opacity(0.28))
        }
    }

    private func formatted(_ t: TimeInterval) -> String {
        let v = max(0, Int(t.rounded()))
        return String(format: "%02d:%02d", v / 60, v % 60)
    }
}
