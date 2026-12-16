#!/bin/bash
# GitHub deposunu oluşturur (ya da var olanı günceller), açıklama ve konuları ayarlar, kodu gönderir.
# Kullanım: ./scripts/publish-github.sh [kullanıcı/depo]
set -euo pipefail
cd "$(dirname "$0")/.."
REPO="${1:-hbrahimozdemir/UnpackFox}"
DESC='UnpackFox — free RAR, ZIP and 7Z extractor for macOS. An open-source WinRAR alternative with a classic archiver interface, in 28 languages'
TOPICS="rar,unrar,rar-extractor,winrar-alternative,mac,macos,macos-app,swift,swiftui,archive,archive-manager,zip,7z,7zip,extractor,decompression,libarchive,turkish,open-source"

if gh repo view "$REPO" >/dev/null 2>&1; then
    echo "▸ Depo zaten var: $REPO"
else
    echo "▸ Depo oluşturuluyor: $REPO (herkese açık)"
    gh repo create "$REPO" --public --description "$DESC" --source . --remote origin
fi
git remote get-url origin >/dev/null 2>&1 || git remote add origin "https://github.com/$REPO.git"
gh repo edit "$REPO" --description "$DESC" --homepage "https://hbrahimozdemir.github.io/UnpackFox/" --add-topic "$TOPICS"
git push -u origin main
echo "✓ https://github.com/$REPO"
