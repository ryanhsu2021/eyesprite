import Foundation

/// 运行时文案。默认跟随系统语言，可在设置里强制中文 / English。
enum L10n {
    static private(set) var code = "zh-Hans"

    static var isChinese: Bool { code == "zh-Hans" }

    /// - Parameter mode: auto / zh-Hans / en
    static func apply(_ mode: String) {
        switch mode {
        case "zh-Hans": code = "zh-Hans"
        case "en": code = "en"
        default:
            let preferred = Locale.preferredLanguages.first ?? "en"
            code = preferred.hasPrefix("zh") ? "zh-Hans" : "en"
        }
    }

    static func t(_ key: String) -> String {
        let table = code == "zh-Hans" ? zh : en
        if let s = table[key] { return s }
        if let s = en[key] { return s }
        return key
    }

    /// 带参数的文案：{0} {1} 依次替换
    static func f(_ key: String, _ args: CVarArg...) -> String {
        var s = t(key)
        for (i, a) in args.enumerated() {
            s = s.replacingOccurrences(of: "{\(i)}", with: "\(a)")
        }
        return s
    }

    static func minutes(_ v: Int) -> String {
        "\(v) \(t("unit.min"))"
    }

    // MARK: - 中文

    private static let zh: [String: String] = [
        "app.name": "护眼精灵",
        "unit.min": "分钟",
        "unit.times": "次",

        "sb.open": "打开主界面…",
        "sb.breakNow": "立即休息",
        "sb.pause": "暂停 20 分钟",
        "sb.resume": "恢复保护",
        "sb.start": "开始保护",
        "sb.stop": "停止保护",
        "sb.settings": "设置…",
        "sb.quit": "退出护眼精灵",
        "sb.status": "状态：{0}",

        "st.protecting": "保护中",
        "st.breaking": "休息中",
        "st.idle": "已离开",
        "st.paused": "已暂停",
        "st.stopped": "已停止",

        "nav.overview": "概览",
        "nav.stats": "统计",
        "nav.settings": "设置",

        "ov.toNextShort": "下次短休",
        "ov.toNextLong": "下次长休",
        "ov.todayShort": "今日短休",
        "ov.todayLong": "今日长休",
        "ov.todayFocus": "今日用眼",
        "ov.focusToday": "今日用眼 {0} 分钟",
        "ov.breakNow": "立即休息",
        "ov.pause": "暂停 20 分钟",
        "ov.resume": "恢复保护",
        "ov.start": "开始保护",
        "ov.preview": "预览休息画面",
        "ov.idleOn": "空闲检测已开启：无输入满 {0} 判定为离开，倒计时暂停；离开满 {1} 再回来，直接开始新一轮。",
        "ov.idleOff": "空闲检测已关闭：即使离开电脑，倒计时也照常走。需要时可在设置里打开。",
        "ov.idleShifted": "空闲中 · 计时已暂停",
        "ov.stoppedLabel": "保护已停止",
        "ov.breakRemaining": "休息剩余",
        "ov.pauseRemaining": "暂停剩余",
        "ov.previewHint": "点击预览",
        "ov.longProgress": "长休进度",

        "br.shortTitle": "该让眼睛歇一会儿了",
        "br.longTitle": "起来动一动",
        "br.remaining": "休息剩余",
        "br.longRemaining": "长休息剩余",
        "br.skip": "跳过这次休息",
        "br.leavePreview": "退出预览",
        "br.previewBadge": "预览",
        "br.now": "现在",
        "br.brand": "护眼精灵",
        "br.longTip": "离开屏幕。走一走、望望远、喝口水，让睫状肌松下来。",
        "br.forceHint": "强制休息模式：倒计时结束前无法关闭",

        "se.title": "设置",
        "se.autoSaved": "改动即时生效",
        "se.rhythm": "休息节奏",
        "se.shortGap": "短休息间隔",
        "se.shortGapDesc": "连续用眼多久提醒一次",
        "se.shortDuration": "短休息时长",
        "se.shortDurationDesc": "短暂离开屏幕，远眺放松",
        "se.longGap": "长休息间隔",
        "se.longGapDesc": "多久进入一次长休息",
        "se.longDuration": "长休息时长",
        "se.longDurationDesc": "起来走动、远眺、喝口水",
        "se.behavior": "行为",
        "se.force": "强制休息（不可跳过）",
        "se.forceDesc": "休息窗口无法关闭，直到倒计时结束",
        "se.idle": "空闲检测",
        "se.idleDesc": "默认关闭。开启后，人不在电脑前时暂停计时",
        "se.idlePrinciple": "工作原理",
        "se.idlePrincipleBody": "只读取系统记录的「最后一次键鼠输入时间」：超过设定时长没有输入，就判定为离开，两个倒计时一起暂停，回来按离开时长结算。前台全屏应用时不判定，避免看视频被误判；锁屏立即判定。全程不记录任何按键内容。",
        "se.idleThreshold": "多久没输入算离开",
        "se.idleAwayReset": "离开多久算休息过",
        "se.alert": "长休息前提醒",
        "se.alertDesc": "提前 1 分钟提醒，方便收尾手上的事",
        "se.sound": "休息提示音",
        "se.soundDesc": "开始休息时播放一声系统提示音",
        "se.startup": "开机自启",
        "se.startupDesc": "登录后自动在菜单栏开始守护",
        "se.minimized": "启动时不打开窗口",
        "se.minimizedDesc": "只在菜单栏待着，需要时再打开",
        "se.language": "界面语言",
        "se.langDesc": "默认跟随系统语言，切换后立即生效",
        "se.langAuto": "跟随系统",
        "se.tipsSection": "休息提示语",
        "se.tipsDesc": "勾选需要的提示语，休息时随机展示一条；文字可以直接改成自己的说法。",
        "se.tipsEnabled": "已启用 {0} / {1} 条",
        "se.tipsAdd": "添加一条",
        "se.tipsReset": "恢复系统默认",
        "se.tipsEmpty": "至少要勾选一条提示语，否则休息时没有内容可显示。",
        "se.tipsDelete": "删除这条",
        "se.tipsHint": "点文字即可编辑，改完自动保存",
        "se.tipsPlaceholder": "写一句自己的提醒…",
        "se.general": "通用",

        "st.title": "统计",
        "st.subtitle": "本机记录，不上传任何数据",
        "st.week": "最近 7 天",
        "st.today": "今天",
        "st.short": "短休完成",
        "st.long": "长休完成",
        "st.skipped": "跳过",
        "st.focus": "用眼时长",
        "st.total": "累计守护",
        "st.empty": "还没有记录，先专心用眼一会儿吧。",

        "notif.longSoonTitle": "长休息还有 1 分钟",
        "notif.longSoonBody": "把手头的事情告一段落，准备起来走动一下。",
        "notif.awayTitle": "欢迎回来",
        "notif.awayBody": "你离开了 {0} 分钟，已经算休息过了，计时重新开始。",

        "tip.blink": "慢慢眨眼 10 次，每次闭眼停 2 秒，让泪膜重新铺满眼球",
        "tip.faraway": "找一个 6 米外的固定点，盯着数到 20 再回到屏幕",
        "tip.kegel": "做 10 次提肛收缩，每次收紧保持 3 秒再放松",
        "tip.breathe": "4 秒吸气、4 秒屏息、6 秒呼气，做 3 轮",
        "tip.neck": "双肩耸到耳朵，停 5 秒再放下，重复 5 次",
        "tip.stand": "站起来，双手举过头顶向上伸，保持 10 秒",
        "tip.squat": "做 10 个缓慢深蹲，膝盖不要超过脚尖",
        "tip.eight": "眼珠沿「8」字慢慢转 3 圈，头保持不动",
        "tip.palms": "双手搓热，虚盖在闭着的眼睛上 30 秒",
        "tip.temple": "用指腹按揉太阳穴 30 秒，顺带松开紧皱的眉头",
        "tip.waist": "双手扶腰轻轻后仰，给久坐的腰椎松一口气",
        "tip.wrist": "十指交叉翻掌向上推，拉开手腕和前臂",
        "tip.water": "起身倒一杯温水，慢慢喝完再回来",
        "tip.walk": "起身走一圈，让下肢的血流起来",
        "tip.focus": "在窗外找一个近处和一个远处的东西，来回对焦 5 次",
        "tip.yawn": "故意打个大哈欠，顺便松开咬肌和下巴"
    ]

    // MARK: - English

    private static let en: [String: String] = [
        "app.name": "EyeSprite",
        "unit.min": "min",
        "unit.times": "times",

        "sb.open": "Open EyeSprite…",
        "sb.breakNow": "Take a break now",
        "sb.pause": "Pause for 20 minutes",
        "sb.resume": "Resume protection",
        "sb.start": "Start protection",
        "sb.stop": "Stop protection",
        "sb.settings": "Settings…",
        "sb.quit": "Quit EyeSprite",
        "sb.status": "Status: {0}",

        "st.protecting": "Protecting",
        "st.breaking": "On break",
        "st.idle": "Away",
        "st.paused": "Paused",
        "st.stopped": "Stopped",

        "nav.overview": "Overview",
        "nav.stats": "Stats",
        "nav.settings": "Settings",

        "ov.toNextShort": "Next short break",
        "ov.toNextLong": "Next long break",
        "ov.todayShort": "Short breaks",
        "ov.todayLong": "Long breaks",
        "ov.todayFocus": "Screen time",
        "ov.focusToday": "{0} minutes of screen time today",
        "ov.breakNow": "Take a break",
        "ov.pause": "Pause 20 min",
        "ov.resume": "Resume",
        "ov.start": "Start",
        "ov.preview": "Preview break screen",
        "ov.idleOn": "Idle detection is on: after {0} without input you count as away and the timer pauses. Come back after {1} away and the cycle restarts.",
        "ov.idleOff": "Idle detection is off: the timer keeps running even when you leave. Turn it on in Settings when you need it.",
        "ov.idleShifted": "Away · timer paused",
        "ov.stoppedLabel": "Protection stopped",
        "ov.breakRemaining": "Break left",
        "ov.pauseRemaining": "Pause left",
        "ov.previewHint": "Click to preview",
        "ov.longProgress": "Long break progress",

        "br.shortTitle": "Time to rest your eyes",
        "br.longTitle": "Stand up and move",
        "br.remaining": "Break left",
        "br.longRemaining": "Long break left",
        "br.skip": "Skip this break",
        "br.leavePreview": "Exit preview",
        "br.previewBadge": "PREVIEW",
        "br.now": "Now",
        "br.brand": "EyeSprite",
        "br.longTip": "Leave the screen. Walk, look far away, drink water — let your ciliary muscle relax.",
        "br.forceHint": "Forced break: the window stays until the countdown ends",

        "se.title": "Settings",
        "se.autoSaved": "Changes apply instantly",
        "se.rhythm": "Rhythm",
        "se.shortGap": "Short break interval",
        "se.shortGapDesc": "How long you work between short breaks",
        "se.shortDuration": "Short break length",
        "se.shortDurationDesc": "Look away from the screen for a moment",
        "se.longGap": "Long break interval",
        "se.longGapDesc": "How often a long break comes around",
        "se.longDuration": "Long break length",
        "se.longDurationDesc": "Stand up, walk, look far away, drink water",
        "se.behavior": "Behavior",
        "se.force": "Force breaks (cannot skip)",
        "se.forceDesc": "The break window stays until the countdown ends",
        "se.idle": "Idle detection",
        "se.idleDesc": "Off by default. When on, the timer pauses while you are away",
        "se.idlePrinciple": "How it works",
        "se.idlePrincipleBody": "It only reads the system's last input timestamp: no keyboard or mouse activity beyond the threshold counts as being away, both countdowns pause, and on return the away time is settled. A frontmost full-screen app (video, presentation) prevents the away verdict, and a locked screen counts as away immediately. No keystrokes are ever recorded.",
        "se.idleThreshold": "Away after no input for",
        "se.idleAwayReset": "Away time counts as a break after",
        "se.alert": "Remind before long break",
        "se.alertDesc": "A one-minute heads-up so you can wrap up",
        "se.sound": "Break sound",
        "se.soundDesc": "Play a system sound when a break starts",
        "se.startup": "Launch at login",
        "se.startupDesc": "Start guarding from the menu bar after you log in",
        "se.minimized": "Do not open the window on launch",
        "se.minimizedDesc": "Stay in the menu bar only",
        "se.language": "Language",
        "se.langDesc": "Follows the system by default, applies instantly",
        "se.langAuto": "System",
        "se.tipsSection": "Break tips",
        "se.tipsDesc": "Pick the ones you like; a random enabled tip shows during each break. Click the text to rewrite it.",
        "se.tipsEnabled": "{0} of {1} enabled",
        "se.tipsAdd": "Add one",
        "se.tipsReset": "Restore defaults",
        "se.tipsEmpty": "Keep at least one tip enabled, otherwise breaks have nothing to show.",
        "se.tipsDelete": "Delete this tip",
        "se.tipsHint": "Click the text to edit; it saves automatically",
        "se.tipsPlaceholder": "Write your own reminder…",
        "se.general": "General",

        "st.title": "Stats",
        "st.subtitle": "Stored locally. Nothing is uploaded.",
        "st.week": "Last 7 days",
        "st.today": "Today",
        "st.short": "Short breaks",
        "st.long": "Long breaks",
        "st.skipped": "Skipped",
        "st.focus": "Screen time",
        "st.total": "All-time",
        "st.empty": "No records yet — focus for a while first.",

        "notif.longSoonTitle": "Long break in 1 minute",
        "notif.longSoonBody": "Wrap up what you are doing and get ready to move.",
        "notif.awayTitle": "Welcome back",
        "notif.awayBody": "You were away for {0} minutes — that counts as a break, so the cycle restarts.",

        "tip.blink": "Blink slowly 10 times, holding each blink for 2 seconds to refresh your tear film",
        "tip.faraway": "Find a spot 6 meters away, count to 20, then look back at the screen",
        "tip.kegel": "Do 10 pelvic floor squeezes, holding each for 3 seconds",
        "tip.breathe": "In for 4, hold for 4, out for 6. Three rounds",
        "tip.neck": "Shrug your shoulders up to your ears, hold 5 seconds, release. Five times",
        "tip.stand": "Stand up and stretch both arms overhead for 10 seconds",
        "tip.squat": "Do 10 slow squats, keeping your knees behind your toes",
        "tip.eight": "Trace a figure eight with your eyes, three slow laps, head still",
        "tip.palms": "Rub your palms warm, then cup them over closed eyes for 30 seconds",
        "tip.temple": "Massage your temples for 30 seconds and unclench your brow",
        "tip.waist": "Hands on hips, lean back gently to take the load off your lower back",
        "tip.wrist": "Interlace your fingers, turn the palms out and press up to open your wrists",
        "tip.water": "Walk over and pour a glass of warm water. Sip it slowly",
        "tip.walk": "Take a lap around the room and get your circulation going",
        "tip.focus": "Find one near and one far object out the window, refocus between them 5 times",
        "tip.yawn": "Fake a big yawn and let your jaw and face go slack"
    ]
}
