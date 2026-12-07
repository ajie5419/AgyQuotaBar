#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
AGY_DIR="$HOME/.gemini/antigravity-cli"

echo "1. Installing Antigravity CLI hooks to $AGY_DIR..."
mkdir -p "$AGY_DIR"
cp "$ROOT_DIR/hooks/statusline-cache.sh" "$AGY_DIR/statusline-cache.sh"
cp "$ROOT_DIR/hooks/refresh-quota.py" "$AGY_DIR/refresh-quota.py"
chmod +x "$AGY_DIR/statusline-cache.sh" "$AGY_DIR/refresh-quota.py"

python3 - <<'PY'
import json, os

settings_path = os.path.expanduser("~/.gemini/antigravity-cli/settings.json")
data = {}
if os.path.exists(settings_path):
    try:
        with open(settings_path, "r", encoding="utf-8") as f:
            data = json.load(f)
    except Exception:
        data = {}

if "statusLine" not in data:
    data["statusLine"] = {
        "type": "command",
        "command": "~/.gemini/antigravity-cli/statusline-cache.sh",
        "stack_with_default": True,
    }
    with open(settings_path, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
    print("   Added statusLine hook to settings.json")
else:
    print("   settings.json already has a statusLine config; skipped modifying it.")
PY

echo "2. Building AgyQuotaBar.app..."
"$ROOT_DIR/scripts/bundle.sh"

echo "3. Installing to /Applications/AgyQuotaBar.app..."
pkill -x AgyQuotaBar >/dev/null 2>&1 || true
rm -rf /Applications/AgyQuotaBar.app
cp -R "$ROOT_DIR/build/AgyQuotaBar.app" /Applications/AgyQuotaBar.app

echo "4. Launching AgyQuotaBar..."
open /Applications/AgyQuotaBar.app
echo "Installed and running!"
