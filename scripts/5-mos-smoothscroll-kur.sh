#!/bin/bash
set -euo pipefail

# Gorunmez arka plan Mos smooth-scroll kurulumu (menu cubugu simgesi kapali, orijinal macOS imlec korunur)
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

MOS_URL="$(curl -sL -H "User-Agent: macos-setup" "https://api.github.com/repos/Caldis/Mos/releases/latest" | grep -oE 'https://[^"]+\.dmg' | head -n 1)"
echo "Mos indiriliyor: $MOS_URL"
curl -fL "$MOS_URL" -o "$TMP/Mos.dmg"
hdiutil attach "$TMP/Mos.dmg" -nobrowse -quiet -mountpoint "$TMP/mos_mnt"

DEST="$HOME/Library/Application Support/SmoothScroll"
mkdir -p "$DEST"
rm -rf "$DEST/Mos.app"
cp -R "$TMP/mos_mnt/Mos.app" "$DEST/Mos.app"
hdiutil detach "$TMP/mos_mnt" -quiet
xattr -dr com.apple.quarantine "$DEST/Mos.app" 2>/dev/null || true

defaults write -g com.apple.swipescrolldirection -bool false
defaults write com.caldis.Mos hideStatusItem -int 1
defaults write com.caldis.Mos smooth -int 1
defaults write com.caldis.Mos smoothVertical -int 1
defaults write com.caldis.Mos smoothHorizontal -int 1
defaults write com.caldis.Mos reverse -int 0
defaults write com.caldis.Mos reverseVertical -int 0
defaults write com.caldis.Mos reverseHorizontal -int 0
defaults write com.caldis.Mos scrollFrameSync -int 0
defaults write com.caldis.Mos step -string "33.6"
defaults write com.caldis.Mos speed -string "2.7"
defaults write com.caldis.Mos duration -string "4.35"

cat <<PLISTEOF > "$HOME/Library/LaunchAgents/local.smoothscroll.daemon.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>local.smoothscroll.daemon</string>
  <key>ProgramArguments</key><array><string>$DEST/Mos.app/Contents/MacOS/Mos</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
</dict></plist>
PLISTEOF

launchctl bootout "gui/$(id -u)/local.smoothscroll.daemon" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$HOME/Library/LaunchAgents/local.smoothscroll.daemon.plist"
echo "✓ Gizli smooth-scroll servisi kuruldu. Gerekirse Sistem Ayarlari > Gizlilik ve Guvenlik > Erisilebilirlik'ten Mos'a izin verin."
