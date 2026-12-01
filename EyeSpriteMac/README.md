# 护眼精灵 for macOS（Beta 0.1.0）

Windows 版（`../EyeGuardian`，WPF/.NET 9）的同款实现，为 macOS 重写：原生 SwiftUI + AppKit，常驻菜单栏，不是套壳应用。

> **当前状态：Beta。** 功能已跑通，但尚未经过大规模实机验证，建议先小范围试用；有问题欢迎提 Issue。
>
> 下载：[EyeSprite-mac-0.1.0-beta.zip](https://github.com/ryanhsu2021/eyesprite/releases/download/v0.1.0-mac-beta/EyeSprite-mac-0.1.0-beta.zip)（1.5 MB，通用二进制，macOS 13+）

## 功能（与 Windows 版一致）

- **双档节奏**：默认每 30 分钟短休 1 分钟，每 60 分钟长休 5 分钟，四个数值都可调。
- **全屏休息遮罩**：每块屏幕一扇窗口，盖住菜单栏和 Dock；显示倒计时圆环、当前时间、随机提示语；可跳过，也可开启「强制休息」。
- **菜单栏常驻**：环形进度图标 + 倒计时文字，右键菜单可立即休息、暂停 20 分钟、恢复、停止、设置、退出。
- **休息提示语**：16 条内置（眨眼、远眺、提肛、深呼吸……），可勾选、可直接改写、可新增自定义、可一键恢复默认。
- **长休息前提醒**：长休前 60 秒弹系统通知。
- **休息提示音**：休息开始时播放系统音效（Glass），可关闭。
- **空闲检测**（默认关闭）：无键鼠输入超过设定时长判定为离开，两个倒计时一起暂停；离开够久再回来直接开始新一轮。开启时设置页会展开「工作原理」说明。
- **统计**：今日短休 / 长休 / 跳过 / 用眼时长，最近 7 天柱状图，累计数据。仅存本机。
- **中英双语**：默认跟随系统，可强制中文或 English，切换即时生效。
- **开机自启**：走 `SMAppService`，注册的是「登录项」，可在系统设置的「登录项」里看到。
- **外观固定浅色**：系统开深色模式也不影响——避免 AppKit 原生控件（语言分段选择器、提示语输入框）在浅色卡片上变成白字看不见。

## 与 Windows 版的差异（平台约束）

| 点 | Windows | macOS |
| --- | --- | --- |
| 空闲检测信号 | `GetLastInputInfo` + 音频峰值 + 前台全屏 | `CGEventSource` 输入间隔 + 锁屏状态 + 前台全屏窗口 |
| 音频判断 | 有（避免看视频被误判） | 未做：macOS 侧改用「前台全屏应用」兜底，非全屏看视频时仍可能判为离开 |
| 提示音 | `SystemSounds.Asterisk` | `NSSound("Glass")` |
| 提醒方式 | 托盘气泡 | 通知中心 |
| 开机自启 | HKCU Run 键 | `SMAppService.mainApp`（需在 .app 内运行） |
| 分发体积 | 单文件 exe 约 152 MB | .app 约 1.1 MB（依赖系统 Swift 运行时） |
| 系统要求 | Windows 10 1809+ / .NET 9 | macOS 13+ / Apple Silicon 或 Intel |

## 构建

```bash
cd EyeSpriteMac
swift build -c release --disable-sandbox    # 本机 SwiftPM 沙箱受限时需要该参数
./scripts/build.sh                          # 产出 dist/EyeSprite.app（ad-hoc 签名）
swift scripts/make-icon.swift               # 重新生成 AppIcon.icns（可选）
./scripts/package.sh                        # 打成可分发的 zip
```

首次打开若被 Gatekeeper 拦（未公证），右键 → 打开，或在「系统设置 → 隐私与安全性」里允许。

## 命令行自检

```bash
dist/EyeSprite.app/Contents/MacOS/EyeSprite --selftest   # 计时/空闲结算逻辑断言，约 70 秒
dist/EyeSprite.app/Contents/MacOS/EyeSprite --probe      # 打印 idle / locked / fullscreen 三个信号
dist/EyeSprite.app/Contents/MacOS/EyeSprite --capture    # 渲染各页面到 PNG（开发用）
dist/EyeSprite.app/Contents/MacOS/EyeSprite --demo       # 立刻弹一次休息遮罩，6 秒后退出
```

## 数据位置

```
~/Library/Application Support/EyeSprite/settings.json
~/Library/Application Support/EyeSprite/stats.json
```

删除这两个文件即恢复默认设置与统计。

## 代码结构

```
Sources/EyeSprite/
  main.swift              入口与命令行开关
  AppDelegate.swift       菜单栏、主窗口、休息遮罩、自检截图
  Core/GuardEngine.swift  计时核心（绝对时间点调度、离开结算）
  Core/IdleDetector.swift 空闲检测三信号
  Core/AppState.swift     设置/统计/心跳的聚合层
  Core/L10n.swift         中英文案
  Model/                  设置、统计、提示语目录
  UI/                     菜单栏、遮罩、概览、统计、设置
  Dev/SelfTest.swift      逻辑自检
```

## 许可

MIT，见仓库根目录 `LICENSE`。产品思路参考 [avestura/EyesGuard](https://github.com/avestura/EyesGuard)，代码为独立实现。
