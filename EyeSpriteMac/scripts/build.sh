#!/bin/bash
# 打包成可双击运行的 .app（ad-hoc 签名，无需开发者账号）
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-release}"
APP="dist/EyeSprite.app"

# 沙箱里 SwiftPM 的 manifest 编译会被二次沙箱拦住，这里关掉 SwiftPM 自身的沙箱
echo "==> swift build -c $CONFIG"
swift build -c "$CONFIG" --disable-sandbox

BIN="$(swift build -c "$CONFIG" --disable-sandbox --show-bin-path)/EyeSprite"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/EyeSprite"
cp Resources/Info.plist "$APP/Contents/Info.plist"
if [ -f Resources/AppIcon.icns ]; then
    cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
fi
printf 'APPL????' > "$APP/Contents/PkgInfo"

codesign --force --sign - --timestamp=none "$APP" >/dev/null 2>&1 || echo "warn: codesign skipped"
echo "==> $APP"
du -sh "$APP"
