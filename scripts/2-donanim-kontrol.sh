#!/bin/bash
set -u

echo "=== macOS & Donanim ==="
sw_vers
sysctl -n machdep.cpu.brand_string
echo "OpenCore: $(nvram 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102:opencore-version 2>/dev/null || echo 'Bilinmiyor')"
echo "Boot Args: $(nvram boot-args 2>/dev/null || echo '(temiz)')"

echo ""
echo "=== GPU & Ekran (120Hz + Metal) ==="
system_profiler SPDisplaysDataType 2>/dev/null | grep -E "Chipset Model:|VRAM|Metal:|Resolution:|UI Looks like:"

echo ""
echo "=== SATA SSD & TRIM ==="
system_profiler SPSerialATADataType 2>/dev/null | grep -E "Model:|TRIM Support:|Link Speed:"

echo ""
echo "=== Yuklu 3. Parti Kext'ler ==="
kextstat | grep -v com.apple

echo ""
echo "=== Ses Cihazlari (SimpleHDA + AppleALC + HDMI) ==="
system_profiler SPAudioDataType 2>/dev/null | grep -E "^\s{8}\S|Transport:|Default Output"

echo ""
echo "=== E-Imza & Kart Okuyucu ==="
ls -la /usr/local/lib/libakisp11.dylib 2>/dev/null || echo "EKSIK: libakisp11.dylib"
lsof -iTCP:5975,5976,5977 -sTCP:LISTEN -n -P 2>/dev/null || echo "E-Imza portlari dinlemiyor"
curl -sS -m 5 -H "Origin: https://avukat.uyap.gov.tr" "https://localhost:5977/api/v1/signature/getCertificates" 2>&1 | head -c 240; echo ""
