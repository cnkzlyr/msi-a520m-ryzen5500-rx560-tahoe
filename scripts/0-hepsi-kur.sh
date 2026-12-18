#!/bin/bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "=== MSI A520M-A PRO + Ryzen 5 5500 + RX 560 — Tam Post-Install ==="
echo "[1/5] SimpleHDA HAL ses paketi kuruluyor (varsa)..."
[ -f "$REPO_DIR/usb-kurulum/SimpleHDA-HAL-1.0.3.pkg" ] && sudo installer -pkg "$REPO_DIR/usb-kurulum/SimpleHDA-HAL-1.0.3.pkg" -target /

echo "[2/5] SSD EFI kurulumu..."
bash "$SCRIPT_DIR/1-ssd-efi-kur.sh"

echo "[3/5] E-Imza + Safari HTTPS koprusu..."
bash "$SCRIPT_DIR/3-eimza-safari-kur.sh"

echo "[4/5] UYAP Editor Modern + CanEditor..."
bash "$SCRIPT_DIR/4-uyap-caneditor-kur.sh"

echo "[5/6] Mac Mouse Fix 2.2.6 (120 Hz akici kaydirma + UYAP uyumlu)..."
bash "$SCRIPT_DIR/5-mac-mouse-fix-kur.sh"

echo "[6/6] ASUS VA249HG Full RGB 4:4:4 ekran netligi..."
bash "$SCRIPT_DIR/6-rgb-ekran-netlik-fix.sh"

bash "$SCRIPT_DIR/2-donanim-kontrol.sh"
echo "✓ Tum post-install adimlari tamamlandi."
