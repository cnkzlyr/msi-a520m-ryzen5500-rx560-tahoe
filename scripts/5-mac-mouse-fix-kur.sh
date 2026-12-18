#!/bin/bash
set -euo pipefail

# Mac Mouse Fix 2.2.6 (ucretsiz acik kaynak) — 120 Hz CVDisplayLink akici kaydirma
# Orijinal macOS imlec ayarina hic dokunmaz; UYAP Java uygulamalarinda cift smooth scroll'u kapatir.
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# Eski Mos varsa temizle
launchctl bootout "gui/$(id -u)/local.smoothscroll.daemon" 2>/dev/null || true
rm -f "$HOME/Library/LaunchAgents/local.smoothscroll.daemon.plist"
killall Mos 2>/dev/null || true
rm -rf "$HOME/Library/Application Support/SmoothScroll"

MMF_URL="https://github.com/noah-nuebling/mac-mouse-fix/releases/download/2.2.6/MacMouseFixApp.zip"
echo "Mac Mouse Fix 2.2.6 indiriliyor..."
curl -fL "$MMF_URL" -o "$TMP/MacMouseFixApp.zip"
ditto -xk "$TMP/MacMouseFixApp.zip" "$TMP/extracted"
rm -rf "/Applications/Mac Mouse Fix.app"
ditto "$TMP/extracted/Mac Mouse Fix.app" "/Applications/Mac Mouse Fix.app"
xattr -dr com.apple.quarantine "/Applications/Mac Mouse Fix.app" 2>/dev/null || true

# Windows kaydirma yonu (imlec ivmesi/hizina DOKUNULMAZ)
defaults write -g com.apple.swipescrolldirection -bool false

# Yapilandirma: direction=1 (cift tersleme yok), ucretli v3 uyarisi kapali, UYAP icin AppOverrides smooth=false
PY_BIN="$HOME/caneditor/.venv/bin/python"
[ -x "$PY_BIN" ] || PY_BIN="/usr/bin/python3"

"$PY_BIN" - <<'PY'
import plistlib, pathlib

src = pathlib.Path("/Applications/Mac Mouse Fix.app/Contents/Resources/default_config.plist")
dst_dir = pathlib.Path.home() / "Library/Application Support/com.nuebling.mac-mouse-fix"
dst_dir.mkdir(parents=True, exist_ok=True)
dst = dst_dir / "config.plist"

with src.open("rb") as f:
    cfg = plistlib.load(f)

cfg["Other"]["checkForUpdates"] = False
cfg["Other"]["checkForPrereleases"] = False
cfg["Scroll"]["direction"] = 1
cfg["Scroll"]["smooth"] = True
cfg["Remaps"] = [
    r for r in cfg.get("Remaps", [])
    if isinstance(r.get("trigger"), dict) and r["trigger"].get("button") in (4, 5)
]

overrides = cfg.setdefault("AppOverrides", {})
order = len(overrides)
for bid in [
    "net.java.openjdk.cmd",
    "net.java.openjdk.java",
    "tr.gov.uyap.editor.modern.dokuman",
    "tr.gov.uyap.editor.modern.sablon",
]:
    overrides[bid] = {
        "Root": {
            "Scroll": {
                "modifierKeys": {
                    "horizontalScrollModifierKeyEnabled": False,
                    "magnificationScrollModifierKeyEnabled": False,
                },
                "smooth": False,
            }
        },
        "meta": {"scrollOverridePanelTableViewOrderKey": order},
    }
    order += 1

with dst.open("wb") as f:
    plistlib.dump(cfg, f, fmt=plistlib.FMT_XML)
PY

open -a "/Applications/Mac Mouse Fix.app"
echo "✓ Mac Mouse Fix 2.2.6 kuruldu. Acilan pencerede 'Enable Mac Mouse Fix' anahtarini acip Erisilebilirlik iznini onaylayin."
