"""Submit a sanitized chat via the Mission Hub node's one-shot stdio proxy."""
import json
import re
import subprocess
import sys
from pathlib import Path


def submit(article):
    if not isinstance(article, dict) or not all(
        isinstance(article.get(k), str) and article[k].strip()
        for k in ("project", "path", "title", "content")
    ):
        raise ValueError("需要 project、path、title 和 content")
    if not re.fullmatch(r"ai-chats/\d{4}-\d{2}-\d{2}-[a-z0-9-]+\.md", article["path"]):
        raise ValueError("请使用 ai-chats/YYYY-MM-DD-<slug>-<随机后缀>.md")
    args = {k: article[k] for k in (
        "project", "path", "title", "content", "description", "tags", "sources", "task_id"
    ) if k in article}
    args.update(type="ai_chat", memory_state="proposed")
    request = {"jsonrpc": "2.0", "id": 1, "method": "tools/call",
               "params": {"name": "wiki_upsert_article", "arguments": args}}
    start = Path(__file__).resolve().parents[3] / "bin/start.sh"
    # Mission Hub's proxy routes tools/call directly and drains responses on EOF.
    proc = subprocess.run(["bash", str(start), "mcp"], timeout=120, check=True,
                          input=json.dumps(request, ensure_ascii=False) + "\n",
                          stdout=subprocess.PIPE, encoding="utf-8")
    reply = json.loads(proc.stdout)
    if reply.get("id") != 1 or reply.get("error"):
        raise ValueError("MCP 调用失败，请检查连接和工具可用性")
    result = reply["result"]
    if result.get("isError"):
        raise ValueError("Wiki 拒绝提交，请检查项目、权限和参数")
    saved = json.loads(result["content"][0]["text"])
    if (saved["type"] != "ai_chat" or saved["memory_state"] != "proposed"
            or not ("/" + saved["path"]).endswith("/" + args["path"])):
        raise ValueError("词条回执与请求不符")
    return {k: saved[k] for k in ("path", "type", "memory_state")}


if __name__ == "__main__":
    try:
        print(json.dumps(submit(json.load(sys.stdin)), ensure_ascii=False))
    except (ValueError, KeyError, IndexError, TypeError, AttributeError, OSError,
            subprocess.SubprocessError) as exc:
        sys.exit(f"{exc}。未确认提交成功，请先按原路径核查，勿自动重复提交。")
