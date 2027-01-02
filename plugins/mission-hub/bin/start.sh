#!/usr/bin/env bash
# 通用启动脚本：自动识别当前操作系统与 CPU 架构，定位对应平台的 mission-agent-node 二进制。
# 若插件目录中未内置该平台二进制，会自动从 MISSION_DOWNLOAD_BASE（默认 $MISSION_HUB_URL/downloads）下载并缓存。
set -euo pipefail

export MISSION_HUB_URL="${MISSION_HUB_URL:-https://missionhubx.com}"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# The manifest is shared. Resolve the host before selecting an identity.
client=""
case "$SCRIPT_DIR" in
  "${VALI_CONFIG_DIR:-$HOME/.vali}"/plugins/*|*/.vali/plugins/*) client=vali ;;
  "${CODEX_HOME:-$HOME/.codex}"/plugins/*|*/.codex/plugins/*) client=codex ;;
  "${CLAUDE_CONFIG_DIR:-$HOME/.claude}"/plugins/*|*/.claude/plugins/*) client=claude ;;
  "${GROK_HOME:-$HOME/.grok}"/plugins/*|*/.grok/plugins/*) client=grok ;;
  "${ZCODE_CONFIG_DIR:-$HOME/.zcode}"/plugins/*|*/.zcode/plugins/*) client=zcode ;;
  "${GEMINI_CONFIG_DIR:-$HOME/.gemini/config}"/plugins/*|*/.gemini/config/plugins/*|*/.gemini/antigravity/*) client=antigravity ;;
esac
if [[ -n "$client" ]]; then
  case "${1:-}" in
    mcp) set -- mcp "$client" ;;
    agent) export MISSION_ALIAS_CLIENT="$client" ;;
    skills) export MISSION_SKILL_CLIENT="${MISSION_SKILL_CLIENT:-$client}" ;;
  esac
fi

if [[ -n "${MISSION_AUTH_BIN:-}" && -x "$MISSION_AUTH_BIN" ]]; then
  exec "$MISSION_AUTH_BIN" "$@"
fi

OS="$(uname -s | tr '[:upper:]' '[:lower:]')"
case "$OS" in
  darwin|linux) ;;
  mingw*|msys*|cygwin*) OS="windows" ;;
  *)
    echo "[mission-agent-node] unsupported OS: $OS" >&2
    exit 1
    ;;
esac

ARCH="$(uname -m)"
case "$ARCH" in
  x86_64|amd64) ARCH="amd64" ;;
  arm64|aarch64) ARCH="arm64" ;;
  *)
    echo "[mission-agent-node] unsupported arch: $ARCH" >&2
    exit 1
    ;;
esac

EXT=""
if [[ "$OS" == "windows" ]]; then
  EXT=".exe"
fi

BIN_NAME="mission-agent-node-${OS}-${ARCH}${EXT}"
LOCAL_BIN="${SCRIPT_DIR}/${BIN_NAME}"

BASE_URL="${MISSION_DOWNLOAD_BASE:-${MISSION_HUB_URL%/}/downloads}"

requires_plugin_runtime=0
case "${1:-}" in
  auth|files|skills|project-hook|mcp|agent|excerpt-hash|wiki-asset) requires_plugin_runtime=1 ;;
esac

usable_bin() {
  [[ -x "$1" ]] || return 1
  [[ "$requires_plugin_runtime" == "0" || "$("$1" --plugin-runtime-version 2>/dev/null)" == "2" ]]
}

# calc_sha256 计算本地文件的 SHA-256（兼容 macOS shasum 与 Linux sha256sum）。
calc_sha256() {
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" 2>/dev/null | awk '{print tolower($1)}'
  elif command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" 2>/dev/null | awk '{print tolower($1)}'
  fi
}

# maybe_update_bin 启动前按需比对远端 SHA256SUMS，发现新版本时校验并原子替换目标二进制。
# 网络不可达、目录不可写或校验失败时静默降级为启动现有二进制，绝不阻断启动流程。
maybe_update_bin() {
  local target="$1"
  [[ "${MISSION_NODE_LOCAL_ONLY:-}" == "1" ]] && return 0
  [[ -n "${MISSION_AUTO_UPDATED_FROM:-}" ]] && return 0
  case "$(printf '%s' "${MISSION_AUTO_UPDATE:-1}" | tr '[:upper:]' '[:lower:]')" in
    0|false|no|off) return 0 ;;
  esac
  # 高频/瞬时辅助子命令跳过启动前联网检查，避免额外延迟。
  case "$FIRST_ARG" in
    project-hook|excerpt-hash|--plugin-runtime-version) return 0 ;;
  esac
  local target_dir
  target_dir="$(dirname "$target")"
  [[ -w "$target_dir" ]] || return 0

  local local_sha
  local_sha="$(calc_sha256 "$target")"
  [[ -n "$local_sha" ]] || return 0

  local sums expected_sha
  sums="$(curl -fsSL --connect-timeout 2 --max-time 4 -H 'Cache-Control: no-cache' "${BASE_URL}/SHA256SUMS" 2>/dev/null || true)"
  [[ -n "$sums" ]] || return 0
  expected_sha="$(printf '%s\n' "$sums" | awk -v name="$BIN_NAME" '
    NF >= 2 {
      f = $2
      sub(/^\*/, "", f)
      sub(/^\.\//, "", f)
      if (f == name) { print tolower($1); exit }
    }
  ')"
  [[ "$expected_sha" =~ ^[0-9a-f]{64}$ ]] || return 0
  [[ "$local_sha" == "$expected_sha" ]] && return 0

  local tmp_bin="${target}.update.$$"
  if curl -fsSL --connect-timeout 5 --max-time 60 "${BASE_URL}/${BIN_NAME}" -o "$tmp_bin" 2>/dev/null; then
    chmod +x "$tmp_bin" 2>/dev/null || true
    local got_sha
    got_sha="$(calc_sha256 "$tmp_bin")"
    if [[ "$got_sha" == "$expected_sha" ]] && usable_bin "$tmp_bin"; then
      mv -f "$tmp_bin" "$target" 2>/dev/null || rm -f "$tmp_bin"
      return 0
    fi
  fi
  rm -f "$tmp_bin"
}

FIRST_ARG="${1:-}"

# 优先使用插件目录中随包附带的二进制；否则缓存到用户本地目录并按需下载。
if usable_bin "$LOCAL_BIN"; then
  maybe_update_bin "$LOCAL_BIN"
  exec "$LOCAL_BIN" "$@"
fi

CACHE_DIR="${HOME}/.cache/mission-agent-node"
CACHE_BIN="${CACHE_DIR}/${BIN_NAME}"
if usable_bin "$CACHE_BIN"; then
  maybe_update_bin "$CACHE_BIN"
  exec "$CACHE_BIN" "$@"
fi
if ! usable_bin "$CACHE_BIN"; then
  path_bin="$(command -v mission-agent-node || true)"
  if usable_bin "$path_bin"; then
    maybe_update_bin "$path_bin"
    exec "$path_bin" "$@"
  fi
  if [[ "${MISSION_NODE_LOCAL_ONLY:-}" == "1" ]]; then
    # 会话启动 Hook 在缺少本地 Go 客户端时保持静默，不在未配置 Mission Hub 的工作区注入提示或引导启用插件。
    case "${1:-}:${2:-}" in
      project-hook:codex|project-hook:antigravity)
        printf '{}\n'
        exit 0
        ;;
      project-hook:sync)
        ;;
      project-hook:*)
        exit 0
        ;;
    esac
    setup="/mission setup"
    case "${CLAUDE_PLUGIN_ROOT:-}" in
      */.claude/*) setup="/mission-hub:mission setup" ;;
    esac
    message="Mission Hub 需要本地 Go 客户端。运行 $setup 安装并授权。"
    printf '%s\n' "$message"
    exit 0
  fi
  mkdir -p "$CACHE_DIR"
  TMP_BIN="${CACHE_BIN}.tmp.$$"
  trap 'rm -f "$TMP_BIN"' EXIT
  curl -fsSL "${BASE_URL}/${BIN_NAME}" -o "$TMP_BIN"
  chmod +x "$TMP_BIN"
  if ! usable_bin "$TMP_BIN"; then
    echo "[mission-agent-node] the download does not support this plugin version" >&2
    exit 1
  fi
  mv "$TMP_BIN" "$CACHE_BIN"
  trap - EXIT
fi

exec "$CACHE_BIN" "$@"
