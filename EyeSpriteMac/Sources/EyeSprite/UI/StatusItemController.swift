import AppKit

/// 菜单栏控制器：圆环进度图标 + 倒计时文字 + 右键菜单。
final class StatusItemController: NSObject, NSMenuDelegate {

    private let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let state: AppState
    private var lastPercent = -1
    private var lastStateKey = ""
    private var lastTitle = ""

    private var onOpen: (() -> Void)?
    private var onSettings: (() -> Void)?

    init(state: AppState, onOpen: @escaping () -> Void, onSettings: @escaping () -> Void) {
        self.state = state
        self.onOpen = onOpen
        self.onSettings = onSettings
        super.init()

        if let button = status.button {
            button.imagePosition = .imageLeading
            button.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        }
        let menu = NSMenu()
        menu.delegate = self
        status.menu = menu
        update()
    }

    // MARK: - 每 0.5 秒刷新

    func update() {
        guard let button = status.button else { return }
        let snap = state.snapshot

        let stateKey: String
        switch snap.state {
        case .stopped: stateKey = "stopped"
        case .paused: stateKey = "paused"
        case .protecting: stateKey = snap.inBreak ? "break" : (snap.idle ? "idle" : "protecting")
        }

        let progress: Double = snap.inBreak ? snap.breakProgress : snap.shortProgress
        let percent = Int((progress * 100).rounded())

        if stateKey != lastStateKey || abs(percent - lastPercent) >= 4 {
            button.image = Self.ringImage(progress: progress, key: stateKey, isDark: isDarkMenuBar)
            lastStateKey = stateKey
            lastPercent = percent
        }

        let title = Self.title(snap)
        if title != lastTitle {
            button.title = title
            lastTitle = title
        }
        button.toolTip = "\(L10n.t("app.name")) · \(snap.stateText)\n\(Self.countdownLine(snap))"
    }

    private var isDarkMenuBar: Bool {
        NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }

    private static func clock(_ t: TimeInterval) -> String {
        let v = max(0, Int(t.rounded()))
        let h = v / 3600, m = (v % 3600) / 60, s = v % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
    }

    private static func title(_ s: GuardSnapshot) -> String {
        switch s.state {
        case .stopped: return " —"
        case .paused: return " " + L10n.t("st.paused")
        case .protecting:
            if s.inBreak { return " " + clock(s.breakRemaining) }
            if s.idle { return " " + L10n.t("st.idle") }
            return " " + clock(s.toShort)
        }
    }

    private static func countdownLine(_ s: GuardSnapshot) -> String {
        if s.inBreak { return L10n.t("ov.breakRemaining") + " " + clock(s.breakRemaining) }
        var parts = ["\(L10n.t("ov.toNextShort")) \(clock(s.toShort))",
                     "\(L10n.t("ov.toNextLong")) \(clock(s.toLong))"]
        if s.state == .paused {
            parts.append("\(L10n.t("ov.pauseRemaining")) \(clock(s.pauseRemaining))")
        }
        return parts.joined(separator: " · ")
    }

    /// 22pt 的圆环：轨道 + 进度弧。系统深色菜单栏下自动提亮。
    private static func ringImage(progress: Double, key: String, isDark: Bool) -> NSImage {
        let size = NSSize(width: 16, height: 16)
        let img = NSImage(size: size)
        img.lockFocus()
        defer { img.unlockFocus() }

        let rect = NSRect(x: 1.5, y: 1.5, width: 13, height: 13)
        let track = isDark ? NSColor.white.withAlphaComponent(0.28) : NSColor.black.withAlphaComponent(0.16)
        track.setStroke()
        let trackPath = NSBezierPath(ovalIn: rect)
        trackPath.lineWidth = 2
        trackPath.stroke()

        let color: NSColor
        switch key {
        case "break": color = NSColor(srgbRed: 0.07, green: 0.63, blue: 0.45, alpha: 1)
        case "paused": color = NSColor(srgbRed: 0.88, green: 0.59, blue: 0.11, alpha: 1)
        case "idle": color = NSColor(srgbRed: 0.55, green: 0.60, blue: 0.58, alpha: 1)
        case "stopped": color = NSColor(srgbRed: 0.55, green: 0.60, blue: 0.58, alpha: 1)
        default: color = isDark ? NSColor(srgbRed: 0.36, green: 0.88, blue: 0.66, alpha: 1)
                                : NSColor(srgbRed: 0.07, green: 0.63, blue: 0.45, alpha: 1)
        }
        color.setStroke()

        let clamped = min(1, max(0, progress))
        if clamped > 0.01 {
            let path = NSBezierPath()
            path.appendArc(withCenter: NSPoint(x: 8, y: 8), radius: 6.5,
                           startAngle: 90, endAngle: 90 - 360 * clamped, clockwise: true)
            path.lineWidth = 2
            path.lineCapStyle = .round
            path.stroke()
        }
        return img
    }

    // MARK: - 菜单

    func menuWillOpen(_ menu: NSMenu) {
        menu.removeAllItems()
        let snap = state.snapshot

        let header = NSMenuItem(title: "\(L10n.t("app.name")) · \(snap.stateText)", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(.separator())

        add(menu, L10n.t("sb.open"), #selector(openWindow), "o")
        add(menu, L10n.t("sb.breakNow"), #selector(breakNow), "b")
        menu.addItem(.separator())

        switch snap.state {
        case .protecting:
            add(menu, L10n.t("sb.pause"), #selector(pause20), "p")
            add(menu, L10n.t("sb.stop"), #selector(stopProtection), "s")
        case .paused:
            add(menu, L10n.t("sb.resume"), #selector(resumeProtection), "p")
            add(menu, L10n.t("sb.stop"), #selector(stopProtection), "s")
        case .stopped:
            add(menu, L10n.t("sb.start"), #selector(startProtection), "s")
        }

        menu.addItem(.separator())
        add(menu, L10n.t("sb.settings"), #selector(openSettings), ",")
        menu.addItem(.separator())
        add(menu, L10n.t("sb.quit"), #selector(quit), "q")
    }

    private func add(_ menu: NSMenu, _ title: String, _ action: Selector, _ key: String) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        menu.addItem(item)
    }

    @objc private func openWindow() { NSApp.activate(ignoringOtherApps: true); onOpen?() }
    @objc private func openSettings() { NSApp.activate(ignoringOtherApps: true); onSettings?() }
    @objc private func breakNow() { state.breakNow() }
    @objc private func pause20() { state.pause20() }
    @objc private func resumeProtection() { state.resume() }
    @objc private func startProtection() { state.startProtection() }
    @objc private func stopProtection() { state.stopProtection() }
    @objc private func quit() { NSApp.terminate(nil) }
}
