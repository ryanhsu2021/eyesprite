import AppKit

// MARK: - 命令行诊断

let args = CommandLine.arguments

if args.contains("--probe") {
    print(IdleDetector().report())
    exit(0)
}

if args.contains("--selftest") {
    exit(SelfTest.runAll())
}

if args.contains("--version") {
    print("EyeSprite 0.1.0")
    exit(0)
}

// MARK: - 启动

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
