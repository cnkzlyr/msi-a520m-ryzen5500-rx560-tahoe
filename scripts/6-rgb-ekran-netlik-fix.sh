#!/bin/bash
set -euo pipefail

# ASUS VA249HG (Vendor 0x06B3 / Product 0x24DE) HDMI YCbCr bulaniklik duzeltmesi
# Full RGB 4:4:4 zorunlu EDID override (120 Hz + HDMI ses korunur) + 1080p keskin font ayari.
OVERRIDE_DIR="/Library/Displays/Contents/Resources/Overrides/DisplayVendorID-6b3"
OVERRIDE_FILE="$OVERRIDE_DIR/DisplayProductID-24de"

echo "ASUS VA249HG Full RGB 4:4:4 EDID override yukleniyor (sudo gerekir)..."
sudo mkdir -p "$OVERRIDE_DIR"
sudo tee "$OVERRIDE_FILE" >/dev/null <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>DisplayProductID</key>
	<integer>9438</integer>
	<key>DisplayProductName</key>
	<string>ASUS VA249HG (Full RGB 120Hz)</string>
	<key>DisplayVendorID</key>
	<integer>1715</integer>
	<key>IODisplayEDID</key>
	<data>
	AP///////wAGs94kAQEBASAiAQOANR54An5FqVBNnycOUFQlSgCBQIGAgcCpwNHAAQEB
	AQEBAjqAGHE4LUBYLEUADyghAAAeAAAA/QAweB6WIgAKICAgICAgAAAA/ABWQTI0OUhH
	CiAgICAgAAAA/wBUNExNVEYwMzEyOTYKAe4CAzHBSwEDAhIREwQfkD9AIwkHB4MBAADi
	AOpnAwwAEAAARG0aAAACCTB48AAAAAAABHSA0HI4LUAQLEWADyghAAAeBHSAGHE4LUBY
	LEUADyghAAAeAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
	Fw==
	</data>
</dict>
</plist>
EOF

# 1080p (1x) ekranda bulanik font kalinlastirmayi kapat
defaults -currentHost write -g AppleFontSmoothing -int 0

echo "✓ Full RGB 4:4:4 EDID override ve keskin font ayari uygulandi (tam etki icin yeniden baslatin)."
echo "  Not: Safari'de 120 FPS icin Ayarlar > Ileri Duzey > Web gelistiricileri icin ozellikleri goster -> Ozellik Bayraklari -> 'Prefer Page Rendering Updates near 60fps' KAPALI yapin."
