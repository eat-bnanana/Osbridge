#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

CONFIG="${1:-release}"
swift build --disable-sandbox -c "$CONFIG"

BIN="$ROOT/.build/$CONFIG/Osbridge"
APP="$ROOT/dist/Osbridge.app"
RES_BUNDLE="$ROOT/.build/$CONFIG/Osbridge_Osbridge.bundle"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp "$BIN" "$APP/Contents/MacOS/Osbridge"
chmod +x "$APP/Contents/MacOS/Osbridge"
cp "$ROOT/Info.plist" "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"

if [[ -d "$RES_BUNDLE" ]]; then
  cp -R "$RES_BUNDLE" "$APP/Contents/Resources/"
  # Also flatten common assets so Bundle.main can find them.
  cp "$ROOT/Sources/Osbridge/Resources/"*.png "$APP/Contents/Resources/" 2>/dev/null || true
fi

if [[ -f "$ROOT/Sources/Osbridge/Resources/AppIcon.icns" ]]; then
  cp "$ROOT/Sources/Osbridge/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi

for locale in zh-Hans en; do
  if [[ -d "$ROOT/Sources/Osbridge/Resources/${locale}.lproj" ]]; then
    mkdir -p "$APP/Contents/Resources/${locale}.lproj"
    cp "$ROOT/Sources/Osbridge/Resources/${locale}.lproj/"* "$APP/Contents/Resources/${locale}.lproj/"
  fi
done

# Make sure the binary can find SwiftPM resources next to the app bundle.
if [[ -d "$RES_BUNDLE" ]]; then
  cp -R "$RES_BUNDLE" "$APP/Contents/MacOS/"
fi

xattr -cr "$APP" >/dev/null 2>&1 || true
codesign --force --deep --sign - "$APP" >/dev/null

echo "Built $APP"
