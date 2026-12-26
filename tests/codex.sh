#!/usr/bin/env bash
# Test local installation without changing the user's Codex config or contacting Mission Hub.
set -euo pipefail
cd "$(dirname "$0")/.."
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
export CODEX_HOME="$(cd "$scratch" && pwd -P)"

codex plugin marketplace add .
codex plugin add mission-hub@plugin-marketplace
codex plugin list --marketplace plugin-marketplace --json > "$scratch/plugins.json"
codex mcp list --json > "$scratch/mcp.json"
python3 - "$CODEX_HOME" <<'PY'
import json
import sys
from pathlib import Path

home = Path(sys.argv[1])
plugins = json.loads((home / "plugins.json").read_text())["installed"]
plugin = next(p for p in plugins if p["pluginId"] == "mission-hub@plugin-marketplace")
assert plugin["enabled"]
servers = json.loads((home / "mcp.json").read_text())
server = next(s for s in servers if s["name"] == "mission-hub")
assert server["enabled"]
root = home / "plugins/cache/plugin-marketplace/mission-hub" / plugin["version"]
assert server["transport"]["args"] == [str(root / "bin/start.sh"), "mcp"]
for skill in ("mission", "project", "task", "worklog", "wiki", "share-chat"):
    assert (root / "skills" / skill / "SKILL.md").is_file()
assert (root / "skills/share-chat/scripts/submit.py").is_file()
PY

export MISSION_AUTH_BIN=/bin/echo
for root in "$CODEX_HOME"/plugins/cache/plugin-marketplace/mission-hub/*; do
  [[ "$(bash "$root/bin/start.sh" mcp)" == "mcp codex" ]]
  [[ "$(bash "$root/hooks/load-project.sh" codex)" == "project-hook codex" ]]
done
[[ "$(bash plugins/mission-hub/bin/start.sh mcp)" == "mcp" ]]

export VALI_CONFIG_DIR="$scratch/vali"
vali_bin="$VALI_CONFIG_DIR/plugins/cache/plugin-marketplace/mission-hub/test/bin"
mkdir -p "$vali_bin"
cp plugins/mission-hub/bin/start.sh "$vali_bin/"
[[ "$(bash "$vali_bin/start.sh" mcp)" == "mcp vali" ]]
[[ "$(bash "$vali_bin/start.sh" mcp codex)" == "mcp vali" ]]

export GEMINI_CONFIG_DIR="$scratch/gemini-config"
agy_bin="$GEMINI_CONFIG_DIR/plugins/mission-hub/bin"
mkdir -p "$agy_bin"
cp plugins/mission-hub/bin/start.sh "$agy_bin/"
[[ "$(bash "$agy_bin/start.sh" mcp)" == "mcp antigravity" ]]
agy_home_bin="$scratch/.gemini/antigravity/plugins/mission-hub/bin"
mkdir -p "$agy_home_bin"
cp plugins/mission-hub/bin/start.sh "$agy_home_bin/"
[[ "$(bash "$agy_home_bin/start.sh" mcp)" == "mcp antigravity" ]]
alias_probe="$scratch/alias-probe.sh"
printf '#!/usr/bin/env bash\nprintf "%%s:%%s\\n" "${MISSION_ALIAS_CLIENT:-}" "$*"\n' > "$alias_probe"
chmod +x "$alias_probe"
[[ "$(MISSION_AUTH_BIN="$alias_probe" bash "$agy_bin/start.sh" agent alias my-agy)" == "antigravity:agent alias my-agy" ]]
export MISSION_AUTH_BIN=/usr/bin/printenv
[[ "$(MISSION_HUB_URL= bash plugins/mission-hub/bin/start.sh MISSION_HUB_URL)" == "https://missionhubx.com" ]]
[[ "$(MISSION_HUB_URL=https://example.org bash plugins/mission-hub/bin/start.sh MISSION_HUB_URL)" == "https://example.org" ]]
