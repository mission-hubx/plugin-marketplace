---
name: share-chat
description: Archive the current Agent conversation (including original images and referenced files) into Mission Hub Wiki as a pending-review `ai_chat` article via `wiki_upsert_article` and `wiki_upload_asset`. Use when the user invokes `/share-chat` or asks to share, archive, or send the current conversation to Mission Hub Wiki.
---

# Mission Hub — 分享 AI 对话为待审批词条（`/share-chat`）

将当前会话的原始对话内容（连同对话中出现的**原始图片与文件附件**）提交到 Mission Hub Wiki，生成类型为 `ai_chat`、状态为 `proposed`（待审核）的词条，由人工在 Web 端「知识审核」队列中确认入库。

## 执行步骤

### 1. 确定目标项目

- 优先使用当前会话已注入或工作区绑定的 Mission Hub 项目 UUID（`.mission-hub/project.json` 或 `MISSION_PROJECT_ID`）。
- 若用户显式指定了项目名称/ID，或当前未绑定项目，调用 `project_list` 确认目标 `project` UUID；不要猜测项目。

### 2. 上传对话中的原始图片与文件附件

扫描当前对话中涉及的全部本地图片（如用户粘贴/附带的截图、生成的图片、图表文件）和原始文件附件（如 PDF、DOCX、XLSX、CSV、JSON、日志、源码、压缩包等），按以下优先级逐一上传，拿到服务端返回的持久化引用：

1. **首选（推荐，支持大文件且不消耗上下文 Token）**：调用本插件的本地客户端命令通过 `multipart/form-data` 直传：
   ```bash
   bash <插件目录>/bin/start.sh wiki-asset upload --project "<project>" --file "<本地文件绝对路径>" [--alt "<可选说明>"]
   ```
   命令会输出一行 JSON，包含 `id`、`kind`（`image` 或 `file`）、`url`（`/v1/wiki/assets/<id>?project=<project>`）和可直接粘贴的 `markdown` 字段（图片为 `![alt](url)`，文件为 `[filename](url)`）。
2. **降级（无本地 CLI 或纯远程 MCP 场景，适合小文件/小图）**：调用 MCP 工具 `wiki_upload_asset`，传入 `project`、`filename`、`content_base64`（可选 `alt`、`mime_type`），同样会返回 `url` 与 `markdown`。
3. **无法读取本地原文件时**：在对话对应位置保留清晰占位说明（如 `[附件：filename — 本地路径不可访问，未上传]`），不要编造内容或丢失上下文。

### 3. 整理原始对话内容

严格按以下规范组织词条 Markdown 正文：

- **逐轮保留原文**：按时间顺序以 `## User` 与 `## Assistant` 分段保留用户与 Agent 的原始对话内容，不改写用户原话。
- **原位嵌入图片与文件**：将第 2 步返回的 `markdown`（`![alt](/v1/wiki/assets/...)` 或 `[filename](/v1/wiki/assets/...)`）放回对应轮次的原始位置；若涉及多个附件，可在文末补充「## 附件清单」列出全部已上传图片与文件链接。
- **敏感信息自动脱敏**：提交前检查并替换明显的 API Key、Bearer Token、密码、私钥、Cookie 等敏感凭据为 `[REDACTED]`。
- **工具输出精简/折叠**：冗长的命令行日志或工具原始 JSON 输出使用 `<details><summary>工具输出摘要</summary>...</details>` 折叠，避免干扰阅读。
- **文件路径防覆盖**：`path` 统一命名为 `ai-chats/<YYYY-MM-DD>-<slug>.md`（`<slug>` 为简短主题英文/拼音或时间后缀），避免覆盖历史词条。

### 4. 提交待审批词条

调用 MCP 工具 `wiki_upsert_article`：

- `project`：目标项目 UUID
- `path`：`ai-chats/<YYYY-MM-DD>-<slug>.md`
- `title`：简洁明确的对话主题标题
- `type`：固定传 `"ai_chat"`
- `memory_state`：固定传 `"proposed"`（服务端亦会强制保持 `proposed`）
- `description`：1–2 句对话背景与核心结论摘要
- `tags`：相关主题标签（建议包含 `ai-chat` 及业务/模块关键词）
- `sources`：对话中引用的代码仓库路径、文档路径或上传的资产 URL 列表
- `task_id`（可选）：若本次对话关联了 Mission Hub 任务或工作项，一并填入以便审核追溯
- `content`：第 3 步整理好的完整 Markdown 正文

### 5. 反馈结果

提交成功后，向用户简明汇报：
- 目标项目、词条标题、词条路径（`path`）与类型（`ai_chat` / 待审核 `proposed`）
- 本次随对话一并上传的图片与原始文件数量及文件名
- 提醒用户前往 Mission Hub Web 端对应项目的 **Wiki → 知识审核** 队列中查阅并点击「批准入库」或「驳回」
