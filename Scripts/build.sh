#!/bin/bash
set -euo pipefail
TASK_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$TASK_ROOT"
APP="${POETRY_APP_PATH:-$TASK_ROOT/outputs/诗在桌面.app}"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$TASK_ROOT/work/ModuleCache"
xcrun swiftc -O -swift-version 5 -target arm64-apple-macosx13.0 \
    -module-cache-path "$TASK_ROOT/work/ModuleCache" \
    -framework AppKit -framework SwiftUI -framework CoreText -framework ServiceManagement \
    Sources/*.swift -o "$APP/Contents/MacOS/PoetryDesktop"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/poems.json "$APP/Contents/Resources/poems.json"
cp Resources/CORPUS-LICENSE.txt Resources/corpus-report.json "$APP/Contents/Resources/"
if [ -f Resources/MaShanZheng-Regular.ttf ]; then
    cp Resources/MaShanZheng-Regular.ttf "$APP/Contents/Resources/"
    cp Resources/FONT-LICENSE.txt "$APP/Contents/Resources/"
fi
if [ "${POETRY_REGENERATE_ICON:-0}" = "1" ]; then
    "$APP/Contents/MacOS/PoetryDesktop" --icon "$TASK_ROOT/work/icon-1024.png"
    ICONSET="$TASK_ROOT/work/AppIcon.iconset"
    mkdir -p "$ICONSET"
    for SIZE in 16 32 128 256 512; do
        sips -z "$SIZE" "$SIZE" "$TASK_ROOT/work/icon-1024.png" --out "$ICONSET/icon_${SIZE}x${SIZE}.png" >/dev/null
        DOUBLE=$((SIZE * 2))
        sips -z "$DOUBLE" "$DOUBLE" "$TASK_ROOT/work/icon-1024.png" --out "$ICONSET/icon_${SIZE}x${SIZE}@2x.png" >/dev/null
    done
    iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
else
    cp Resources/AppIcon.icns "$APP/Contents/Resources/"
fi
codesign --force --sign - "$APP"
codesign --verify --deep --strict "$APP"
printf 'Built: %s\n' "$APP"
