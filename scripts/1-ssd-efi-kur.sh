#!/bin/bash
set -euo pipefail

# MSI A520M-A PRO + Ryzen 5 5500 + RX 560: USB'siz SSD EFI Kurulum Betigi
# Windows (EFI/Microsoft) ve ikinci EFI (Fedora disk0s3) bolumune dokunmaz.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
SRC_EFI="${1:-$REPO_DIR/EFI}"
EFI_DEV="${EFI_DEV:-disk0s1}"

if [ ! -f "$SRC_EFI/OC/config.plist" ]; then
  echo "HATA: $SRC_EFI/OC/config.plist bulunamadi." >&2
  exit 1
fi

if grep -q "W00000000001" "$SRC_EFI/OC/config.plist"; then
  echo "UYARI: config.plist icinde ornek SMBIOS (REDACTED) degerleri var!"
  echo "iCloud/iMessage kullanacaksaniz once GenSMBIOS ile MacPro7,1 seri numarasi uretin."
fi

echo "[1/5] $EFI_DEV dosya sistemi kontrol ediliyor ve baglaniyor (sudo)..."
sudo fsck_msdos -y "/dev/r$EFI_DEV" >/dev/null 2>&1 || true
sudo diskutil mount "/dev/$EFI_DEV"
MP="$(diskutil info "/dev/$EFI_DEV" | awk -F': *' '/Mount Point/{print $2}')"
[ -n "$MP" ] && [ -d "$MP" ] || { echo "HATA: $EFI_DEV baglanamadi."; exit 1; }
echo "  Baglandi: $MP"

echo "[2/5] Mevcut EFI/OC ve EFI/Boot yedekleniyor..."
BK="$HOME/Downloads/SSD_EFI_BACKUP_$(date +%Y%m%d_%H%M%S)"
mkdir -p "$BK"
[ -d "$MP/EFI/OC" ] && cp -R "$MP/EFI/OC" "$BK/OC_old"
[ -d "$MP/EFI/Boot" ] && cp -R "$MP/EFI/Boot" "$BK/Boot_old"
[ -d "$MP/EFI/BOOT" ] && cp -R "$MP/EFI/BOOT" "$BK/BOOT_old"
echo "  Yedek: $BK"

echo "[3/5] OpenCore 1.0.8 RELEASE EFI/OC ve BOOTx64.efi kopyalaniyor..."
mkdir -p "$MP/EFI/Boot"
rm -rf "$MP/EFI/OC"
cp -R "$SRC_EFI/OC" "$MP/EFI/OC"
cp -f "$SRC_EFI/BOOT/BOOTx64.efi" "$MP/EFI/Boot/bootx64.efi"

# Eger disk0s1 icinde eski bozuk Fedora grub.cfg varsa OpenCore'a zincirle
if [ -f "$MP/EFI/fedora/grub.cfg" ]; then
  cp -f "$MP/EFI/fedora/grub.cfg" "$BK/grub.cfg.disk0s1.old"
  cat <<'GRUBEOF' > "$MP/EFI/fedora/grub.cfg"
insmod part_gpt
insmod fat
insmod chain
search --no-floppy --file --set=root /EFI/OC/OpenCore.efi
chainloader /EFI/OC/OpenCore.efi
boot
GRUBEOF
  echo "  Not: $EFI_DEV/EFI/fedora/grub.cfg otomatik OpenCore chainload olarak ayarlandi."
fi

echo "[4/5] EFI icerigi dogrulaniyor..."
ls -la "$MP/EFI" "$MP/EFI/OC"
df -h "$MP"

echo "[5/5] $EFI_DEV guvenle ayriliyor..."
sync
diskutil unmount "/dev/$EFI_DEV"
echo "✓ SSD EFI kurulumu tamamlandi. USB'yi cikarip yeniden baslatabilirsiniz."
