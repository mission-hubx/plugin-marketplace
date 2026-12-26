# Mission Hub Plugin Marketplace

Mission Hub 插件市场，收录多客户端（Codex / Claude Code / Antigravity / ZCode / Vali）可安装的 Mission Hub 插件。

## 插件列表

| 插件 | 版本 | 说明 |
|------|------|------|
| [mission-hub](./plugins/mission-hub) | 1.6.17 | 连接 AI 客户端到 Mission Hub：自动注入项目工程规则、同步 Project Documents、提供 /project /task /worklog 命令、通过 /share-chat 分享对话到项目 Wiki、支持集群 Node 执行 |

## 安装

### Vali

```bash
vali plugin marketplace add https://github.com/mission-hubx/plugin-marketplace
vali plugin install mission-hub@plugin-marketplace
```

### Claude Code

```bash
claude plugin marketplace add mission-hubx/plugin-marketplace
claude plugin install mission-hub@plugin-marketplace
```

### Codex

```bash
codex plugin marketplace add mission-hubx/plugin-marketplace
codex plugin add mission-hub@plugin-marketplace
codex plugin list --marketplace plugin-marketplace
```

本地开发时，在市场仓库根目录用 `codex plugin marketplace add .` 替换第一条命令。安装后重启 Codex，通过插件页面的 **Setup** 或输入 `$mission login` 登录。需要自动加载项目规则时，请审核并信任 SessionStart Hook。

### Antigravity / ZCode

插件目录内含对应客户端清单（`.claude-plugin/`、`.zcode-plugin/`、根 `plugin.json`、antigravity hooks），按各客户端插件机制指向 `plugins/mission-hub/` 安装即可。

## 维护

- 新插件放入 `plugins/<plugin-name>/`，并在 `.agents/plugins/marketplace.json`（Codex）、`.vali-plugin/marketplace.json` 与 `.claude-plugin/marketplace.json` 的 `plugins` 数组中追加条目。
- 更新插件版本时同步修改插件自身清单与 Vali、Claude Code 市场清单的 `version`。Codex 从插件根目录的 `plugin.json` 读取版本。
