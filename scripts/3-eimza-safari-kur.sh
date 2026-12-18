#!/bin/bash
set -euo pipefail

# Online kurulum: AKIS 6.8.13 + ArkSigner + Uygulamasiz Headless eimza-tray.jar + Safari HTTPS :5977 Koprusu
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "=== [1/6] AKIS (TUBITAK) ve ArkSigner indiriliyor ve kuruluyor (sudo) ==="
AKIS_URL="$(curl -sL "https://akiskart.bilgem.tubitak.gov.tr/destek/" | grep -oiE 'https?://[^"'\'' <>]*Akia_macos_intel[^"'\'' <>]*\.zip' | sort -V | tail -n 1)"
echo "  AKIS URL: $AKIS_URL"
curl -fL "$AKIS_URL" -o "$TMP/akia.zip"
unzip -qo "$TMP/akia.zip" -d "$TMP/akia"
AKIS_PKG="$(find "$TMP/akia" -name '*.pkg' | head -n 1)"

ARK_URL="$(curl -sL "https://www.arksigner.com/indir-mac" | grep -oiE 'https?://[^"'\'' <>]*ArkSigner-Installer[^"'\'' <>]*\.dmg' | head -n 1)"
echo "  ArkSigner URL: $ARK_URL"
curl -fL "$ARK_URL" -o "$TMP/arksigner.dmg"
hdiutil attach "$TMP/arksigner.dmg" -nobrowse -quiet -mountpoint "$TMP/ark_mnt"
ARK_PKG="$(find "$TMP/ark_mnt" -name '*.pkg' | head -n 1)"

sudo installer -pkg "$AKIS_PKG" -target /
sudo installer -pkg "$ARK_PKG" -target /
hdiutil detach "$TMP/ark_mnt" -quiet
# ArkSigner postinstall LaunchAgents sahiplik duzeltmesi
sudo chown "$USER":staff "$HOME/Library/LaunchAgents"

echo "=== [2/6] Resmi eimza-tray.jar (cdn.uyap.gov.tr) ve Temurin JRE 21 kuruluyor ==="
ADALET_URL="$(curl -sL "https://cdn.uyap.gov.tr/framework/public/latest.json" | grep -oE 'https://cdn\.uyap\.gov\.tr/framework/public/adalet-eimza-tray-[^"]*mac-amd64\.zip' | head -n 1)"
echo "  Adalet E-Imza URL: $ADALET_URL"
curl -fL "$ADALET_URL" -o "$TMP/adalet.zip"
unzip -qo "$TMP/adalet.zip" -d "$TMP/adalet"
mkdir -p "$HOME/.eimza/jre21" "$HOME/.eimza/tls" "$HOME/.local/bin"
cp -f "$TMP"/adalet/"Adalet Eimza.app"/Contents/Resources/eimza-tray-*.jar "$HOME/.eimza/eimza-tray.jar"

if [ ! -x "$HOME/.eimza/jre21/Contents/Home/bin/java" ]; then
  curl -fL "https://api.adoptium.net/v3/binary/latest/21/ga/mac/x64/jre/hotspot/normal/eclipse" -o "$TMP/jre21.tar.gz"
  tar -xzf "$TMP/jre21.tar.gz" -C "$HOME/.eimza/jre21" --strip-components=1
fi

echo "=== [3/6] Headless eimza-tray.jar servisi yapilandiriliyor (Adalet Eimza.app yok!) ==="
cat <<RUNEOF > "$HOME/.eimza/run-headless.sh"
#!/bin/bash
export JAVA_TOOL_OPTIONS="-Dapple.awt.UIElement=true"
exec "$HOME/.eimza/jre21/Contents/Home/bin/java" \\
  -Xms64m -Xmx384m \\
  -Djava.awt.headless=false \\
  -Dapple.awt.UIElement=true \\
  -Dfile.encoding=UTF-8 \\
  -Djava.library.path=/usr/local/lib:/opt/homebrew/lib \\
  --add-opens=java.smartcardio/sun.security.smartcardio=ALL-UNNAMED \\
  --add-exports=jdk.crypto.cryptoki/sun.security.pkcs11.wrapper=ALL-UNNAMED \\
  -jar "$HOME/.eimza/eimza-tray.jar" \\
  --server.address=127.0.0.1 \\
  --server.port=5976
RUNEOF
chmod +x "$HOME/.eimza/run-headless.sh"

echo "=== [4/6] Yerel Apple-uyumlu HTTPS sertifikasi uretiliyor ve Keychain'e ekleniyor ==="
chmod 700 "$HOME/.eimza/tls"
if [ ! -f "$HOME/.eimza/tls/localhost-cert.pem" ]; then
  cat <<'CNFE' > "$TMP/ca.cnf"
[req]
distinguished_name = dn
x509_extensions = v3_ca
prompt = no
[dn]
CN = UYAP Local E-Imza CA
O = Localhost
[v3_ca]
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid:always,issuer
basicConstraints = critical, CA:TRUE
keyUsage = critical, digitalSignature, cRLSign, keyCertSign
CNFE
  openssl req -x509 -newkey rsa:2048 -nodes \
    -keyout "$HOME/.eimza/tls/ca-key.pem" \
    -out "$HOME/.eimza/tls/ca-cert.pem" \
    -days 3650 -config "$TMP/ca.cnf" 2>/dev/null

  cat <<'LEAFE' > "$TMP/leaf.cnf"
authorityKeyIdentifier=keyid,issuer
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth
subjectAltName=DNS:localhost,IP:127.0.0.1,IP:::1
LEAFE
  openssl req -newkey rsa:2048 -nodes \
    -keyout "$HOME/.eimza/tls/localhost-key.pem" \
    -out "$TMP/localhost.csr" -subj "/CN=localhost" 2>/dev/null
  openssl x509 -req -in "$TMP/localhost.csr" \
    -CA "$HOME/.eimza/tls/ca-cert.pem" -CAkey "$HOME/.eimza/tls/ca-key.pem" -CAcreateserial \
    -out "$HOME/.eimza/tls/localhost-cert.pem" -days 800 -sha256 -extfile "$TMP/leaf.cnf" 2>/dev/null
fi
echo "  Keychain guven penceresini onaylayin..."
security add-trusted-cert -r trustRoot -k "$HOME/Library/Keychains/login.keychain-db" "$HOME/.eimza/tls/ca-cert.pem"

echo "=== [5/6] Python + LaunchAgents (5976 headless + 5975 HTTP / 5977 HTTPS kopru) ==="
if [ -x "$HOME/caneditor/.venv/bin/python" ]; then
  PY_BIN="$HOME/caneditor/.venv/bin/python"
else
  if [ ! -x "$HOME/.local/bin/uv" ]; then
    curl -LsSf https://astral.sh/uv/install.sh | sh
  fi
  "$HOME/.local/bin/uv" venv --python 3.12 "$HOME/.eimza/venv"
  PY_BIN="$HOME/.eimza/venv/bin/python"
fi

cp -f "$REPO_DIR/scripts/adalet-ipv6-bridge.py" "$HOME/.local/bin/adalet-ipv6-bridge.py"
chmod +x "$HOME/.local/bin/adalet-ipv6-bridge.py"

cat <<PLIST1 > "$HOME/Library/LaunchAgents/local.adalet.eimza.headless.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>local.adalet.eimza.headless</string>
  <key>ProgramArguments</key><array><string>$HOME/.eimza/run-headless.sh</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>StandardOutPath</key><string>$HOME/.eimza/headless.log</string>
  <key>StandardErrorPath</key><string>$HOME/.eimza/headless.log</string>
</dict>
</plist>
PLIST1

cat <<PLIST2 > "$HOME/Library/LaunchAgents/local.adalet.eimza.ipv6bridge.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>local.adalet.eimza.ipv6bridge</string>
  <key>ProgramArguments</key><array><string>$PY_BIN</string><string>$HOME/.local/bin/adalet-ipv6-bridge.py</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
</dict>
</plist>
PLIST2

launchctl bootout "gui/$(id -u)/local.adalet.eimza.headless" 2>/dev/null || true
launchctl bootout "gui/$(id -u)/local.adalet.eimza.ipv6bridge" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$HOME/Library/LaunchAgents/local.adalet.eimza.headless.plist"
launchctl bootstrap "gui/$(id -u)" "$HOME/Library/LaunchAgents/local.adalet.eimza.ipv6bridge.plist"

echo "=== [6/6] Safari Userscript hazirlaniyor ==="
mkdir -p "$HOME/Documents/SafariUserscripts"
cp -f "$REPO_DIR/safari/uyap-safari-eimza.user.js" "$HOME/Documents/SafariUserscripts/uyap-safari-eimza.user.js"
open "macappstore://apps.apple.com/app/userscripts/id1463298887" 2>/dev/null || true

echo "✓ E-Imza + Safari HTTPS koprusu kuruldu! Userscripts uygulamasinda Belgeler/SafariUserscripts klasorunu secip Safari genisletmesini etkinlestirin."
