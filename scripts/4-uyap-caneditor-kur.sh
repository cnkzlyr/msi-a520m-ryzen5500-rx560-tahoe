#!/bin/bash
set -euo pipefail

# Online kurulum: cnkzlyr/uyap-editor-modern (native macOS osacompile droplet + Java 14 eawt shim + .icns ikonlar) + cnkzlyr/caneditor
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

echo "=== [3/3] UYAP Editor Modern ($GH_USER/uyap-editor-modern) + macOS Finder cift tiklama & ikon kurulumu ==="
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

# En guncel macOS kurulum/baslatici ve ikonlari dogrudan main dalindan cek (eski release paketi bile olsa guncel kalsin)
mkdir -p "$TMP/uyap/macos/bin" "$TMP/uyap/macos/icons"
for pair in \
  "platforms/macos/install.sh|install.sh" \
  "platforms/macos/bin/dokuman.sh|bin/dokuman.sh" \
  "platforms/macos/bin/sablon.sh|bin/sablon.sh" \
  "platforms/macos/icons/uyap-editor.png|icons/uyap-editor.png" \
  "platforms/macos/icons/application-udf.png|icons/application-udf.png" \
  "platforms/macos/icons/application-usf.png|icons/application-usf.png"; do
  IFS='|' read -r REMOTE LOCAL_REL <<< "$pair"
  curl -fsSL -H "User-Agent: macos-setup" "${AUTH_ARGS[@]}" -H "Accept: application/vnd.github.raw" \
    "https://api.github.com/repos/$GH_USER/uyap-editor-modern/contents/$REMOTE" \
    -o "$TMP/uyap/macos/$LOCAL_REL" || true
done

"$HOME/caneditor/.venv/bin/python" "$REPO_DIR/scripts/build-apple-eawt-shim.py" "$TMP/uyap/macos/apple-eawt-shim.jar"
chmod +x "$TMP/uyap/macos/install.sh" "$TMP/uyap/macos/bin/"*.sh
bash "$TMP/uyap/macos/install.sh"
echo "✓ UYAP Editör Modern (yerel Finder çift tıklama + Dock ikonu + Java 14 shim) ve CanEditör kuruldu."
