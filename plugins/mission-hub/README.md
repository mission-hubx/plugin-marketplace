# Mission Hub Plugin (v1.6.20)

### 节点代码交付

所有角色的代码变更都留在节点本地，开发人员 review 后手动推送。升级 Hub 后，待领取的任务也会关闭 Vali 自动推送。升级节点并重启后，普通任务和 A2A 任务都会收到此规则。CLI 和自定义命令通过子进程 Git 配置限制推送，不修改开发人员的 Git 配置。外部会话、清理环境变量的工具及直接访问仓库 API 的操作仍需通过仓库写权限控制。

### 执行任务时读取附件

更新 Hub 和节点后，节点会在启动执行器前下载当前 Mission 绑定任务的附件。严格权限模式下，请先在项目中授权执行节点浏览对应类型的任务。提示词会列出任务编号、文件名、字节数和本地路径。附件仅供参考，执行结束后自动清理。若下载失败，节点会报告失败并停止本次执行。


在 macOS 上，`mcp codex` 在父进程退出后约 1 秒内停止。独立接单需要单独启动 `-mode node-only`。在目标 Git 仓库中，确认 Mission Hub 与 Codex CLI 已登录，再执行以下示例。请按项目调整模型和节点名。启动后会自动执行派发到该节点的任务，按 Ctrl+C 停止。

```sh
MISSION_EXECUTOR=codex MISSION_EXEC_BIN="$(command -v codex)" \
MISSION_NODE_NAME="$(hostname -s)-codex-worker" MISSION_AGENT_ID="codex-$(hostname -s)-worker" \
MISSION_NODE_CAPABILITIES=codex,code MISSION_NODE_MAX_AGENTS=1 \
MISSION_DEFAULT_MODEL=gpt-6.3-astra MISSION_WORK_DIR="$PWD" \
mission-agent-node -mode node-only
```

将 `mission-agent-node` 替换为本机二进制的完整路径，例如插件目录中的 `bin/mission-agent-node-darwin-arm64`。任务指定的模型优先于默认模型。

Codex、Vali、Claude、ZCode 与 Antigravity 分别注册为 `<主机名>-codex`、`<主机名>-vali`、`<主机名>-claude`、`<主机名>-zcode` 与 `<主机名>-antigravity`，按客户端和 Hub 独立缓存 ID、保留别名、每分钟发送心跳，并自动同步各自的默认模型。同一客户端的多个窗口共用该客户端的记录。Codex 可用 `MISSION_AGENT_ID`，Vali/Claude/ZCode/Antigravity 可分别用 `MISSION_VALI_AGENT_ID` / `MISSION_CLAUDE_AGENT_ID` / `MISSION_ZCODE_AGENT_ID` / `MISSION_ANTIGRAVITY_AGENT_ID` 指定同类型身份，类型不匹配时不会发送心跳。可在看板或用 `/mission agent alias <别名>` 改名。更新后请重启所有旧会话。

将本机接入 `https://missionhubx.com`（Mission Hub），提供 **项目工程规则自动加载** 与 **`/project`（含 `fs`）、`/task`、`/worklog` 斜杠命令**，并可按需启用 **MCP 工具调用** 与 **本机集群节点（Node）自动接活**，支持 Antigravity / Claude / Codex(GPT) / ZCode / Vali / Custom CLI。

## 安装插件

### Antigravity

推荐使用 `agy` CLI 从 Git 仓库直接安装：

```bash
agy plugin install https://github.com/luobintianya/mission-hub
```

若本机未安装 `agy` CLI，也可直接克隆到全局插件目录（热加载，无需重启）：

```bash
git clone https://github.com/luobintianya/mission-hub.git ~/.gemini/config/plugins/mission-hub
```

安装后在插件详情页选择「连接 Mission Hub」，或在会话中运行 `/mission setup`。

### Vali / Claude Code / ZCode

```bash
# Vali
vali plugin marketplace add luobintianya/mission-hub && vali plugin install mission-hub@mission-hub

# Claude Code
claude plugin marketplace add luobintianya/mission-hub && claude plugin install mission-hub@mission-hub

# ZCode
zcode plugins marketplace add luobintianya/mission-hub && zcode plugins install mission-hub@mission-hub
```

Claude Code 安装后在会话中运行 `/mission-hub:mission setup`。

### Codex

```bash
codex plugin marketplace add luobintianya/mission-hub
codex plugin add mission-hub@mission-hub
codex plugin list --marketplace mission-hub
```

安装后重启 Codex。若从当前源码仓库安装，可在 Mission 仓库根目录将第一条命令的源替换为 `./plugins/mission-hub`。插件只提供一个 `Mission` 技能入口，合并了账号认证与 Mission Hub MCP 工作流。

Codex 通过插件自带的本地 Go MCP 代理连接 Mission Hub。安装完成后，可在插件页面选择 **Setup** 检查账号并在需要时打开浏览器授权。也可在输入框键入 `$mission` 选择统一技能，再输入 `login`，完成浏览器授权后开启新会话。首次启用工程规则自动加载时，在 Codex 中审核并信任插件的 SessionStart Hook。

### 浏览器授权与自动续期

在对话中输入 `/mission login`（或在终端执行插件目录下的 `bash bin/start.sh auth login`，由 Go 客户端 `mission-agent-node` 驱动），本机会启动临时回环回调服务并自动打开浏览器完成 OAuth 2.1 + PKCE 授权，将 `access_token` 与 `refresh_token` 以 `0600` 权限保存到 `~/.mission-hub/credentials.json`：

```bash
bash ~/.gemini/config/plugins/mission-hub/bin/start.sh auth login
```

Antigravity、Claude Code 和 Codex 的插件 MCP 工具、会话启动 Hook、`/project sync` 与 `/project files` 共用同一台机器上的 Go 客户端凭据，在到期前或遇到 `401` 时自动续期，**全程无需手动复制粘贴 Token**。可通过 `bash bin/start.sh auth status` 查看登录状态，或 `bash bin/start.sh auth logout` 退出。

如需在无浏览器 / CI 环境使用静态令牌，仍可在 Mission Hub 的「MCP 与外部客户端接入」页面签发令牌后，写入 `~/.mission-hub/token`（或配置环境变量 `MISSION_TOKEN`）：

```bash
mkdir -p ~/.mission-hub && echo '<YOUR_MISSION_TOKEN>' > ~/.mission-hub/token
```

## 工程规则、项目 Skills 与插件自动加载

每次会话启动（含 `/clear`、压缩后）时，**仅当本机已完成 Mission Hub 认证且当前工作区显式绑定了项目**时，插件才会将该项目专属的 **工程规则**、**项目 Skills** 与 **插件清单** 同步到工作区 `.mission-hub/synced/`（不修改仓库原有目录，且自动写入本机 `.git/info/exclude` 避免污染 `git status`），并注入当前会话：

1. 环境变量 `MISSION_PROJECT_ID`
2. 工作区级绑定：`<workspace>/.mission-hub/project.json`（通过 `/project bind` 写入）

未完成认证或当前工作区未显式绑定项目时，会话启动 Hook 保持**完全静默**（不注入授权/客户端提示，不回退全局 `~/.mission-hub/active-project.json` 或 `git remote` 匹配，也不会主动触发 Mission Hub 检索或引导启用插件）。全局活跃项目与 `git remote` 匹配仅用于显式执行 `/project` / `/project sync` 等命令。

不同项目之间的规则、Skill 与插件完全隔离：切换项目或更新配置时，插件会按内容哈希增量更新，并自动清理旧项目残留的 `.mission-hub/synced/skills/` 目录。也可随时手动执行 `/project sync` 触发同步。

认证凭据按 `MISSION_TOKEN` 环境变量 → `~/.mission-hub/credentials.json`（`/mission login` OAuth 自动续期）→ `~/.mission-hub/token`（手动签发静态令牌）的优先级解析；Hub 地址默认 `https://missionhubx.com`，可用 `MISSION_HUB_URL` 覆盖。可选的 `MISSION_ENGINE`（`antigravity` / `vali` / `claude` / `zcode` / `codex`）指定建议插件给出的安装命令，不设则由客户端自动识别。

## 支持的斜杠命令（输入框直接输入 `/` 触发）

- **`/mission`**：登录 Mission Hub、查看认证状态或退出，支持 `setup`、`login`、`auth status` 和 `auth logout`。
- **`/project`**：先从已有项目中选定工作项目，再执行分析、FS 拆解或项目文件操作；支持 `list` / `bind` / `use`（`switch`） / `status` / `unbind` / `analysis` / `modules` / `fs` / `files`。不创建项目；选定项目后使用 `/task create` 在该项目下创建任务
- **`/project modules`** 根据仓库、任务和 FS 梳理模块及其职责、代码路径与依赖。使用 `/project modules sync` 将差异合并到项目设置。
- **`/project fs`**：将 FS/需求文档绑定到项目或指定模块并拆解生成任务项（自动记录项目、模块归属与原文档精确行信息 `spec.sourceRefs`），支持 `bind` / `split` / `sync`（`update`） / `diff` / `status`，文档更新后自动比对决定新增、更新或仅刷新行号偏移
- **`/task`**：统一任务全生命周期命令（以项目任务为主，兼容 Mission 调度），支持 `list` / `status` / `triage` / `create`（`start`） / `attach` / `claim`（`run`） / `loop`（循环持续处理上游任务） / `comment` / `advance` / `approve` / `decide` / `resume` / `cancel` / `replay` / `node status|start|stop`
- **`/worklog`**：整理并上报或查询 2 小时对齐的工时记录
- **`/a2a`**：发现同账号或同群组的其他 Agent（执行节点 / MCP Agent），通过 `a2a_list_agents`、`a2a_send_message`、`a2a_check_inbox`、`a2a_reply`、`a2a_get_conversation` 进行持久化多轮双向沟通

## 双向同步项目文件夹

用 `/project bind` 绑定项目后，指定要同步的本地文件夹和可选的 Mission 项目内目录：

```text
/project files status --folder ./docs --prefix docs
/project files sync --folder ./docs --prefix docs
/project files pull --folder ./download --prefix docs --project <项目ID>
```

`push` 上传本地改动，`pull` 下载平台改动，`sync` 同步两端。插件保留子目录并根据内容哈希只传输差异。发现双方都修改的文件时，先保留两端。确认方向后可通过 `sync --prefer local` 或 `sync --prefer mission` 解决冲突。已同步文件的删除需要 `--delete`。下载目录应先创建。

同步只写入项目文档。要生成 Wiki 索引和图谱，请在 Mission 中打开该项目的「项目文档」，对所需文件选择「分享到项目知识库」。

文件同步由 Go 客户端执行，与工程规则同步共用 `/mission login` 的 OAuth 凭据和自动续期。在终端也可执行 `bash <插件目录>/bin/start.sh files sync --folder ./docs --prefix docs`。

## 支持的执行引擎（`MISSION_EXECUTOR`）

| `MISSION_EXECUTOR` | 说明 |
| :--- | :--- |
| `auto`（默认） | 自动探测：优先 Antigravity，其次 `MISSION_EXEC_CMD`、`claude`、`codex`、`zcode` |
| `antigravity` | 调用本机 Antigravity `ConversationService` 自动开新会话执行 |
| `claude` | 调用本机 `claude` CLI（Claude Code）非交互执行 |
| `codex` / `gpt` | 调用本机 `codex` CLI 执行 |
| `zcode` | 调用本机 `zcode` CLI 执行 |
| `custom` | 通过 `MISSION_EXEC_CMD` 自定义命令模板（支持 `{{model}}`、`{{title}}`，Prompt 走 stdin 与 `MISSION_TASK_PROMPT`） |

## MCP 接入与节点桥接

### 方式一：插件内置 Go MCP（OAuth 2.1 免填 Token）

Antigravity 从 `mcp_config.json`、Claude Code 从 `.mcp.json`、Codex 从 `mcp.json` 启动本地 Go MCP。首次设置时浏览器会打开授权页，已有 Go OAuth 凭据时直接复用。安装阶段由各宿主加载插件，浏览器授权由首次设置发起。

如果仅单独配置 MCP 而不装插件，可在 `~/.gemini/config/mcp_config.json` 中写入：

```json
{
  "mcpServers": {
    "mission-hub": {
      "serverUrl": "https://missionhubx.com/v1/mcp"
    }
  }
}
```

### 方式二：本机集群节点（Node）桥接

如果希望本机同时作为集群节点自动接活，可用 `node/mcp_config.json` 里的 `mission-hub` 段覆盖客户端的 MCP 配置：`command` 填插件安装目录下 `bin/start.sh` 的绝对路径，其余按下面的示例。

## 配置示例（`mcp_config.json`）

> `MISSION_AGENT_ID` 可省略，留空时会自动基于本机主机名生成稳定的默认 ID；如需自定义再显式配置。

```json
{
  "mcpServers": {
    "mission-hub": {
      "command": "<PLUGIN_DIR>/bin/start.sh",
      "args": ["-mode", "bridge"],
      "env": {
        "MISSION_HUB_URL": "https://missionhubx.com",
        "MISSION_TOKEN": "<YOUR_MISSION_TOKEN>",
        "MISSION_EXECUTOR": "auto",
        "MISSION_NODE_MAX_AGENTS": "2",
        "MISSION_DEFAULT_MODEL": "flash",
        "MISSION_NODE_CAPABILITIES": "antigravity,code,shell,mcp",
        "MISSION_LOG_FILE": "/tmp/mission-agent-node.log"
      }
    }
  }
}
```

## /share-chat 分享对话到项目 Wiki

登录后，在要分享的会话里说「把这段对话分享到 Mission Hub Wiki」或「只把最近两轮以纯文字分享到 Mission Hub 的订单项目」。Codex 可选择 `mission-hub:share-chat`，Antigravity（反重力）可用 `/share-chat`，Claude Code 可用 `/mission-hub:share-chat`。Vali、ZCode 等加载插件技能的客户端也可用自然语言触发。

[share-chat](./skills/share-chat/SKILL.md) 默认按轮次保留当前可见对话，脱敏后提交，原位引用可安全上传的附件。目标不明确时先选项目。提交后按回执路径到项目 Wiki 的「知识审核」查看待审核的 `ai_chat` 词条。宿主未展示 Wiki 写入工具时，可通过 Python 3 和插件本地 MCP 代理提交。

## /wiki 项目问答与代码查阅

使用本插件的 `wiki` 技能。项目问题可用 `wiki_search_knowledge` 和 `wiki_search_code` 交叉检索，再用 `wiki_search_file` 定位、`wiki_read_file` 读取全文、方法或行段。默认由当前 Agent 组合原子工具综合回答，仅在用户明确要求使用 `wiki_ask` 或服务端副驾驶问答时才调用 `wiki_ask`。例如 `/wiki read src/Calc.java 第 80 行前后 10 行`。工具由 Mission Hub 服务端通过 MCP 提供。

## 节点多客户端调度

以 `-mode node-only` 启动并保留 `MISSION_EXECUTOR=auto`。节点按本机缓存中的 Agent ID 或 A2A agentKey 选择客户端，未匹配时按模型路由。GPT、Codex 和 o1/o3/o4 使用 Codex，Gemini 使用 Antigravity（优先使用已配置的语言服务，否则调用 agy），Claude、Sonnet、Opus、Haiku 使用 Claude Code，GLM 和 ZCode 使用 ZCode。ZCode 使用其本地默认模型。已指定客户端时，冲突的模型系列回退到该客户端的默认模型。

请在节点的 PATH 中提供已登录的客户端。安装新客户端后重启节点以更新注册能力。缺少目标客户端时任务会报错。设置 MISSION_EXECUTOR 为固定客户端可关闭自动路由。并发上限由 MISSION_NODE_MAX_AGENTS 控制。
