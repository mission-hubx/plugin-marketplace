#!/usr/bin/env bash
# Exercise the installed skill against a local stdio fixture only.
set -euo pipefail
cd "$(dirname "$0")/.."
scratch=$(mktemp -d)
scratch=$(cd "$scratch" && pwd -P)
trap 'rm -rf "$scratch"' EXIT
export MISSION_AUTH_BIN="$scratch/mock-node"
cat > "$MISSION_AUTH_BIN" <<'PY'
#!/usr/bin/env python3
import json, os, sys
assert sys.argv[1:] == ["mcp", os.environ["CLIENT"]]
req = json.load(sys.stdin)
assert req["method"] == "tools/call"
assert req["params"]["name"] == "wiki_upsert_article"
args = req["params"]["arguments"]
assert args["project"] == "demo" and args["content"] == "## User\n测试"
assert args["memory_state"] == "proposed" and args["type"] == "ai_chat"
assert "folder" not in args
args["path"] = "alice/" + args["path"]
result = {"content": [{"type": "text", "text": json.dumps(args)}]}
if os.getenv("REJECT"):
    result = {"isError": True, "content": [{"type": "text", "text": "denied"}]}
print(json.dumps({"jsonrpc": "2.0", "id": req["id"], "result": result}))
PY
chmod +x "$MISSION_AUTH_BIN"
export CODEX_HOME="$scratch/codex" CLAUDE_CONFIG_DIR="$scratch/claude" GEMINI_CONFIG_DIR="$scratch/antigravity"
article='{"project":"demo","path":"ai-chats/2026-12-26-demo-abcd.md","title":"测试","content":"## User\n测试","memory_state":"active","folder":"wrong"}'
export CLIENT
for CLIENT in codex antigravity claude; do
  root="$scratch/$CLIENT/plugins/mission-hub"
  mkdir -p "$root/skills"
  cp -R plugins/mission-hub/skills/share-chat "$root/skills/"
  cp -R plugins/mission-hub/bin "$root/"
  script="$root/skills/share-chat/scripts/submit.py"
  result=$(python3 "$script" <<<"$article")
  [[ "$result" == *"alice/ai-chats/2026-12-26-demo-abcd.md"* && "$result" != *content* ]]
  if REJECT=1 python3 "$script" <<<"$article" 2>"$scratch/error"; then exit 1; fi
  grep -q 'Wiki 拒绝提交' "$scratch/error"
done
