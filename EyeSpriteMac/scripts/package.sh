#!/bin/bash
# 打成可分发的 zip（保留 .app 结构与签名）
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Resources/Info.plist 2>/dev/null || echo "0.1.0")
APP="dist/EyeSprite.app"

if [ ! -d "$APP" ]; then
    ./scripts/build.sh
fi

ZIP="dist/EyeSprite-mac-${VERSION}.zip"
rm -f "$ZIP"
# ditto 能保留扩展属性与代码签名
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"
echo "==> $ZIP"
du -sh "$ZIP"
