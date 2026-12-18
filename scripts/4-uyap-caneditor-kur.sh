#!/bin/bash
set -euo pipefail

# Online kurulum: cnkzlyr/uyap-editor-modern (Java 14 eawt shim + .icns ikonlar) + cnkzlyr/caneditor
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
GH_USER="${GH_USER:-cnkzlyr}"
AUTH_ARGS=()
if [ -n "${GITHUB_TOKEN:-}" ]; then
  AUTH_ARGS=(-H "Authorization: Bearer $GITHUB_TOKEN")
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "=== [1/3] uv + Python 3.12 hazirlaniyor ==="
if [ ! -x "$HOME/.local/bin/uv" ]; then
  curl -LsSf https://astral.sh/uv/install.sh | sh
fi
export PATH="$HOME/.local/bin:$PATH"

echo "=== [2/3] CanEditor ($GH_USER/caneditor) kuruluyor ==="
mkdir -p "$HOME/caneditor" "$HOME/.local/bin"
curl -fSL -H "User-Agent: macos-setup" "${AUTH_ARGS[@]}" "https://api.github.com/repos/$GH_USER/caneditor/tarball" -o "$TMP/caneditor.tar.gz"
tar -xzf "$TMP/caneditor.tar.gz" --strip-components=1 -C "$HOME/caneditor"
(
  cd "$HOME/caneditor"
  uv venv --python 3.12 .venv
  uv pip install --python .venv/bin/python -r requirements.txt
  [ ! -f .env ] && [ -f .env.example ] && cp .env.example .env && chmod 600 .env
  .venv/bin/python cli.py law --bootstrap
  .venv/bin/python cli.py build-templates
  .venv/bin/pytest -q
)
cat <<'CEOF' > "$HOME/.local/bin/caneditor"
#!/bin/bash
exec "$HOME/caneditor/.venv/bin/python" "$HOME/caneditor/cli.py" "$@"
CEOF
chmod +x "$HOME/.local/bin/caneditor"
grep -q '\.local/bin' "$HOME/.zshrc" 2>/dev/null || echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.zshrc"

echo "=== [3/3] UYAP Editor Modern ($GH_USER/uyap-editor-modern) + macOS duzeltmeleri kuruluyor ==="
ASSET_URL="$(curl -fsSL -H "User-Agent: macos-setup" "${AUTH_ARGS[@]}" "https://api.github.com/repos/$GH_USER/uyap-editor-modern/releases/latest" | "$HOME/caneditor/.venv/bin/python" -c '
import json, sys
d = json.load(sys.stdin)
for a in d.get("assets", []):
    if "macos" in a.get("name", "").lower():
        print(a["url"])
        break
')"
[ -n "$ASSET_URL" ] || { echo "HATA: uyap-editor-modern macOS release asset bulunamadi (private repo ise GITHUB_TOKEN verin)."; exit 1; }

curl -fSL -H "User-Agent: macos-setup" "${AUTH_ARGS[@]}" -H "Accept: application/octet-stream" "$ASSET_URL" -o "$TMP/uyap-macos.zip"
unzip -qo "$TMP/uyap-macos.zip" -d "$TMP/uyap"

APP_DIR="/Applications/UYAP Dokuman Editoru.app"
SABLON_DIR="/Applications/UYAP Sablon Editoru.app"
mkdir -p "$APP_DIR/Contents/Java" "$SABLON_DIR/Contents/Java" "$APP_DIR/Contents/MacOS" "$SABLON_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources" "$SABLON_DIR/Contents/Resources"
cp -f "$TMP"/uyap/macos/*.jar "$APP_DIR/Contents/Java/"
cp -f "$TMP"/uyap/macos/*.jar "$SABLON_DIR/Contents/Java/"
bash "$TMP/uyap/macos/install.sh"

# Java 14 com.apple.eawt uyumluluk koprusu (Havelsan MacFileUtils fix)
"$HOME/caneditor/.venv/bin/python" "$REPO_DIR/scripts/build-apple-eawt-shim.py" \
  "$APP_DIR/Contents/Java/apple-eawt-shim.jar" \
  "$SABLON_DIR/Contents/Java/apple-eawt-shim.jar"

# Bosluk bolunmesi + --patch-module duzeltmeli baslaticilar
for pair in "$APP_DIR|dokuman|UYAP Doküman Editörü|EDITOR_TYPE_DOCUMENT" "$SABLON_DIR|sablon|UYAP Şablon Editörü|EDITOR_TYPE_TEMPLATE"; do
  IFS='|' read -r BUNDLE BIN_NAME APP_LABEL DEFAULT_MODE <<< "$pair"
  cat <<BEOF > "$BUNDLE/Contents/MacOS/$BIN_NAME"
#!/bin/bash
SOURCE="\${BASH_SOURCE[0]}"
while [ -h "\$SOURCE" ]; do
  DIR="\$(cd -P "\$(dirname "\$SOURCE")" >/dev/null 2>&1 && pwd)"
  SOURCE="\$(readlink "\$SOURCE")"
  [[ \$SOURCE != /* ]] && SOURCE="\$DIR/\$SOURCE"
done
SCRIPT_DIR="\$(cd -P "\$(dirname "\$SOURCE")" >/dev/null 2>&1 && pwd)"
BASE_DIR="\$(cd "\$SCRIPT_DIR/../Java" && pwd)"
MODERNIZER_JAR=""
[ -f "\$BASE_DIR/uyap-modernizer.jar" ] && MODERNIZER_JAR="\$BASE_DIR/uyap-modernizer.jar"
[ -f "\$HOME/.uki/uyap.conf" ] && . "\$HOME/.uki/uyap.conf"
JAVA_CMD="\$BASE_DIR/jdk-14.0.2/bin/java"
[ -x "\$JAVA_CMD" ] || JAVA_CMD="java"
CP_PATH="\$BASE_DIR/."
[ -n "\$MODERNIZER_JAR" ] && CP_PATH="\$MODERNIZER_JAR:\$CP_PATH"
for jar in "\$BASE_DIR"/*.jar; do
  [ "\$jar" != "\$BASE_DIR/*.jar" ] && [ "\$jar" != "\$MODERNIZER_JAR" ] && CP_PATH="\$CP_PATH:\$jar"
done
JAVA_OPTS=(
  "-Djava.library.path=/usr/local/lib:/opt/homebrew/lib:\$BASE_DIR"
  "--patch-module" "java.desktop=\$BASE_DIR/apple-eawt-shim.jar"
  "--add-exports" "java.desktop/com.apple.eawt=ALL-UNNAMED"
  "-Xdock:icon=\$SCRIPT_DIR/../Resources/AppIcon.icns"
  "-Xdock:name=$APP_LABEL"
  "-Dapple.laf.useScreenMenuBar=true"
  "-Dapple.awt.application.name=$APP_LABEL"
  "-Dapple.awt.application.appearance=system"
  "-Dawt.useSystemAAFontSettings=on"
  "-Dswing.aatext=true"
  "-Xms256m" "-Xmx1024m" "-XX:+UseG1GC" "-XX:+UseStringDeduplication"
)
[ -n "\$MODERNIZER_JAR" ] && JAVA_OPTS+=("-javaagent:\$MODERNIZER_JAR")
CLEAN_ARGS=()
for raw_arg in "\$@"; do
  [ -z "\$raw_arg" ] && continue
  [[ "\$raw_arg" == -psn_* ]] && continue
  arg="\${raw_arg#\"}"; arg="\${arg%\"}"; arg="\${arg#file://}"
  [ -e "\$arg" ] && arg="\$(realpath "\$arg" 2>/dev/null || echo "\$arg")"
  CLEAN_ARGS+=("\$arg")
done
if [ \${#CLEAN_ARGS[@]} -eq 0 ]; then
  exec "\$JAVA_CMD" "\${JAVA_OPTS[@]}" -cp "\$CP_PATH" tr.com.havelsan.uyap.system.editor.common.WPAppManager "getNewWPInstance" "$DEFAULT_MODE"
else
  exec "\$JAVA_CMD" "\${JAVA_OPTS[@]}" -cp "\$CP_PATH" tr.com.havelsan.uyap.system.editor.common.WPAppManager "getNewWPInstance" "$DEFAULT_MODE" "\${CLEAN_ARGS[0]}"
fi
BEOF
  chmod +x "$BUNDLE/Contents/MacOS/$BIN_NAME"
done

make_icns() {
  local src="$1" out="$2"
  local iconset="$TMP/$(basename "$out" .icns).iconset"
  mkdir -p "$iconset"
  for sz in 16 32 64 128 256; do sips -z $sz $sz "$src" --out "$iconset/icon_${sz}x${sz}.png" >/dev/null; done
  cp "$iconset/icon_32x32.png" "$iconset/icon_16x16@2x.png"
  cp "$iconset/icon_64x64.png" "$iconset/icon_32x32@2x.png"
  cp "$iconset/icon_256x256.png" "$iconset/icon_128x128@2x.png"
  sips -z 512 512 "$src" --out "$iconset/icon_256x256@2x.png" >/dev/null
  sips -z 512 512 "$src" --out "$iconset/icon_512x512.png" >/dev/null
  iconutil -c icns "$iconset" -o "$out"
}
for f in apps/uyap-editor.png mimetypes/application-udf.png mimetypes/application-usf.png; do
  curl -fsSL -H "User-Agent: macos-setup" "${AUTH_ARGS[@]}" -H "Accept: application/vnd.github.raw" \
    "https://api.github.com/repos/$GH_USER/uyap-editor-modern/contents/platforms/linux/icons/hicolor/256x256/$f" \
    -o "$TMP/$(basename "$f")"
done
make_icns "$TMP/uyap-editor.png" "$APP_DIR/Contents/Resources/AppIcon.icns"
make_icns "$TMP/application-udf.png" "$APP_DIR/Contents/Resources/udf.icns"
make_icns "$TMP/application-usf.png" "$SABLON_DIR/Contents/Resources/AppIcon.icns"
make_icns "$TMP/application-usf.png" "$SABLON_DIR/Contents/Resources/usf.icns"

cat <<'PEOF' > "$APP_DIR/Contents/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleExecutable</key><string>dokuman</string>
  <key>CFBundleIdentifier</key><string>tr.gov.uyap.editor.modern.dokuman</string>
  <key>CFBundleName</key><string>UYAP Doküman Editörü</string>
  <key>CFBundleDisplayName</key><string>UYAP Doküman Editörü</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleVersion</key><string>2.2.1</string>
  <key>CFBundleShortVersionString</key><string>2.2.1</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>CFBundleDocumentTypes</key><array><dict>
    <key>CFBundleTypeName</key><string>UYAP Doküman Dosyası</string>
    <key>CFBundleTypeRole</key><string>Editor</string>
    <key>LSHandlerRank</key><string>Owner</string>
    <key>CFBundleTypeIconFile</key><string>udf</string>
    <key>CFBundleTypeExtensions</key><array><string>udf</string><string>UDF</string></array>
  </dict></array>
</dict></plist>
PEOF

cat <<'PEOF' > "$SABLON_DIR/Contents/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleExecutable</key><string>sablon</string>
  <key>CFBundleIdentifier</key><string>tr.gov.uyap.editor.modern.sablon</string>
  <key>CFBundleName</key><string>UYAP Şablon Editörü</string>
  <key>CFBundleDisplayName</key><string>UYAP Şablon Editörü</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleVersion</key><string>2.2.1</string>
  <key>CFBundleShortVersionString</key><string>2.2.1</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>CFBundleDocumentTypes</key><array><dict>
    <key>CFBundleTypeName</key><string>UYAP Şablon Dosyası</string>
    <key>CFBundleTypeRole</key><string>Editor</string>
    <key>LSHandlerRank</key><string>Owner</string>
    <key>CFBundleTypeIconFile</key><string>usf</string>
    <key>CFBundleTypeExtensions</key><array><string>usf</string><string>USF</string></array>
  </dict></array>
</dict></plist>
PEOF

touch "$APP_DIR" "$SABLON_DIR"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP_DIR" "$SABLON_DIR"
echo "✓ UYAP Editör Modern (ikonlu + Java 14 shim'li) ve CanEditör kuruldu."
