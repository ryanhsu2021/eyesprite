import AppKit
import SwiftUI
import UserNotifications

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {

    let state = AppState()
    private let nav = Navigator()
    private var status: StatusItemController!
    private let overlay = BreakOverlayController()
    private var window: NSWindow?

    private var captureMode = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        // 界面配色固定为浅色：系统深色模式下，Picker 分段控件与 TextField 是
        // AppKit 原生控件，会画成白字，叠在我们的浅色卡片上就是「看不见文字」。
        NSApp.appearance = NSAppearance(named: .aqua)

        L10n.apply(state.settings.language)
        status = StatusItemController(state: state,
                                      onOpen: { [weak self] in self?.showMain(.overview) },
                                      onSettings: { [weak self] in self?.showMain(.settings) })

        state.onTick = { [weak self] in self?.status.update() }
        state.onBreakStarted = { [weak self] in self?.presentBreak(preview: false) }
        state.onBreakEnded = { [weak self] _ in
            self?.overlay.close()
        }
        state.onLongBreakSoon = {
            SystemBits.notify(title: L10n.t("notif.longSoonTitle"), body: L10n.t("notif.longSoonBody"))
        }
        state.onAwaySettled = { away in
            let minutes = max(1, Int((away / 60).rounded()))
            SystemBits.notify(title: L10n.t("notif.awayTitle"),
                              body: L10n.f("notif.awayBody", minutes))
        }

        NotificationCenter.default.addObserver(forName: .eyeSpritePreview, object: nil, queue: .main) { [weak self] _ in
            self?.presentBreak(preview: true)
        }

        state.start()

        if CommandLine.arguments.contains("--demo") {
            // 开发自检：立刻弹一次真实休息遮罩，6 秒后自动退出
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                self?.state.breakNow()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 6) {
                NSApp.terminate(nil)
            }
            return
        }

        if CommandLine.arguments.contains("--capture") || CommandLine.arguments.contains("--capture-tall") {
            captureMode = true
            captureScreens(tall: CommandLine.arguments.contains("--capture-tall"))
            return
        }

        if !state.settings.startMinimized {
            showMain(.overview)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationWillTerminate(_ notification: Notification) {
        state.saveNow()
        StatsStore.save(state.stats)
        state.stopTimer()
    }

    // MARK: - 主窗口

    func showMain(_ page: Page) {
        nav.page = page
        if window == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 960, height: 660),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                             backing: .buffered, defer: false)
            w.title = L10n.t("app.name")
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.backgroundColor = NSColor(srgbRed: 0.95, green: 0.96, blue: 0.95, alpha: 1)
            w.isReleasedWhenClosed = false
            w.minSize = NSSize(width: 880, height: 600)
            w.delegate = self
            w.contentView = NSHostingView(rootView: RootView(state: state, nav: nav))
            w.center()
            window = w
        }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        return false
    }

    // MARK: - 休息遮罩

    private func presentBreak(preview: Bool) {
        if captureMode { return }
        let force = state.settings.forceBreak && !preview
        overlay.show(state: state, preview: preview) { [weak self] in
            guard let self else { return }
            if force { return }
            if preview {
                self.overlay.close()
            } else {
                self.state.skipBreak()
            }
        }
    }

    // MARK: - 自检截图

    private func captureScreens(tall: Bool = false) {
        let dir = Paths.support
        func render<V: View>(_ view: V, size: NSSize, name: String) {
            let host = NSHostingView(rootView: view)
            host.appearance = NSAppearance(named: .aqua)
            host.frame = NSRect(origin: .zero, size: size)
            host.layoutSubtreeIfNeeded()
            host.displayIfNeeded()
            guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
            host.cacheDisplay(in: host.bounds, to: rep)
            if let data = rep.representation(using: .png, properties: [:]) {
                try? data.write(to: dir.appendingPathComponent(name))
            }
        }

        state.engine.suppressIdle = true
        if tall {
            nav.page = .settings
            render(RootView(state: state, nav: nav),
                   size: NSSize(width: 960, height: 1700),
                   name: "mac-settings-full.png")
            NSLog("capture tall done")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { NSApp.terminate(nil) }
            return
        }
        for page in Page.allCases {
            nav.page = page
            render(RootView(state: state, nav: nav),
                   size: NSSize(width: 960, height: 660),
                   name: "mac-\(page.rawValue).png")
        }
        // 真实进入一次短休，让遮罩上有倒计时和随机提示语
        state.engine.breakNow()
        state.refreshSnapshot()
        render(BreakView(state: state, preview: false, onSkip: {}),
               size: NSSize(width: 1280, height: 800),
               name: "mac-break.png")
        state.engine.skipBreak()

        // 空闲检测面板展开的样子
        state.settings.idleDetection = true
        nav.page = .settings
        render(RootView(state: state, nav: nav),
               size: NSSize(width: 960, height: 900),
               name: "mac-settings-idle.png")
        state.settings.idleDetection = false

        // 再截一张英文界面
        state.settings.language = "en"
        L10n.apply("en")
        state.applyLanguage()
        render(RootView(state: state, nav: nav),
               size: NSSize(width: 960, height: 660),
               name: "mac-settings-en.png")
        state.settings.language = "zh-Hans"
        L10n.apply("zh-Hans")
        state.applyLanguage()

        NSLog("capture done")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { NSApp.terminate(nil) }
    }
}
