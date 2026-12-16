#!/bin/bash
# Kesto.app'i derler, paketler ve (isteğe bağlı) DMG oluşturur.
# Kullanım: ./scripts/build-app.sh [sürüm] [--dmg]
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${1:-1.0.0}"
# Sürüm Info.plist'e sed ile yazılıyor: yalnızca güvenli karakterler
[[ "$VERSION" =~ ^[0-9A-Za-z.-]+$ ]] || { echo "Geçersiz sürüm: $VERSION" >&2; exit 1; }
APP="build/Kesto.app"

echo "▸ Derleniyor (release, Apple Silicon + Intel)…"
swift build -c release --arch arm64 --arch x86_64
BINDIR="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)"
BIN="$BINDIR/Kesto"

echo "▸ Paketleniyor: $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Kesto"
sed "s/__VERSION__/$VERSION/g" Resources/Info.plist > "$APP/Contents/Info.plist"
cp -R Resources/*.lproj "$APP/Contents/Resources/"

echo "▸ Quick Look eklentisi paketleniyor…"
APPEX="$APP/Contents/PlugIns/KestoQuickLook.appex"
mkdir -p "$APPEX/Contents/MacOS"
cp "$BINDIR/KestoQuickLook" "$APPEX/Contents/MacOS/KestoQuickLook"
sed "s/__VERSION__/$VERSION/g" Resources/QuickLook/Info.plist > "$APPEX/Contents/Info.plist"

echo "▸ Çeviriler denetleniyor…"
python3 scripts/check-strings.py

echo "▸ İkon çiziliyor…"
ICONSET="build/AppIcon.iconset"
rm -rf "$ICONSET"
if [[ -f Resources/AppIcon.png ]]; then
    # Hazır ikon görseli (1024×1024, şeffaf köşeli) → tüm boyutlar
    mkdir -p "$ICONSET"
    for SIZE in 16 32 128 256 512; do
        sips -z $SIZE $SIZE Resources/AppIcon.png --out "$ICONSET/icon_${SIZE}x${SIZE}.png" >/dev/null
        sips -z $((SIZE*2)) $((SIZE*2)) Resources/AppIcon.png --out "$ICONSET/icon_${SIZE}x${SIZE}@2x.png" >/dev/null
    done
else
    swift scripts/make-icon.swift "$ICONSET" chest
fi
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

echo "▸ Ad-hoc imzalanıyor…"
# Önce eklenti (sandbox yetkisiyle), sonra uygulama. --deep eklentinin yetkilerini silerdi.
codesign --force --sign - --entitlements Resources/QuickLook/QuickLook.entitlements "$APPEX"
codesign --force --sign - "$APP"
codesign --verify --deep --strict "$APP"

if [[ "${2:-}" == "--dmg" ]]; then
    echo "▸ DMG oluşturuluyor…"
    STAGE="build/dmg"
    rm -rf "$STAGE" "build/Kesto-$VERSION.dmg"
    mkdir -p "$STAGE"
    cp -R "$APP" "$STAGE/"
    ln -s /Applications "$STAGE/Applications"
    hdiutil create -volname "Kesto $VERSION" -srcfolder "$STAGE" -ov -format UDZO "build/Kesto-$VERSION.dmg" >/dev/null
    echo "✓ build/Kesto-$VERSION.dmg"
fi
echo "✓ $APP hazır"
