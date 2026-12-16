# DSH 插件审计（2026-12-16 · dsh 0.3.0-rc.3）

> 目的：回答"每个插件是干什么的、有没有必要、当前是否真的可用"。
> 证据：`~/.dsh/profiles/web/package.json`、`dsh-safe check` 隔离冒烟日志、`/tmp` 0.3 预演 dump-config/boot、npm registry 与 GitHub release notes。

## 一、当前启用（0.3.0-rc.3 预演 + 隔离冒烟通过）

| 插件/层 | 版本 | 功能 | 0.3 兼容证据 | 必要性 | 建议 |
|---|---|---|---|---|---|
| `dsh-context` | 0.96.0 | 上下文洞察/管理：上下文仪表盘 + `/context` | engines 含 `>=0.3.0-rc.2`；由 0.83.1 升级 | 高（看上下文构成） | 保留 |
| `dsh-media-desk` | 2.7.2 | 媒体工作台：口播脚本/标题/封面/配图/分镜 | `>=0.2.1-rc.5 <0.3.0`（includePrerelease 下放行 0.3.0-rc.3）；冒烟通过 | 中 | 保留；界面需重启后确认 |
| `dsh-guizang-design` | 0.1.4 | 歸藏设计：网页 PPT/图文卡片/排版/去 AI 味 skill | `>=0.2.1-rc.2 <0.3.0` 放行；冒烟通过 | 中（设计产出） | 保留；界面需重启后确认 |
| `dsh-notify-plugin` | 1.5.4 | 跨平台桌面通知 + 微信 ClawBot 双向（批准/答题/续聊/切换会话）+ 企微/Telegram | 1.5.4（engines `>=0.2.2-rc.1`）；重打本地补丁后 0.3 冒烟通过 | 高 | 保留；升级后重跑两 patch |
| `@paicat1/dsh-screenshot` | 1.2.0 | 截图落盘（人工热键/相机按钮；agent 工具需 modlens） | 无闸门；冒烟通过 | 中 | 保留 |
| `dsh-deepseek-balance` | 0.1.0 | 余额显示（原厂为 fixed 悬浮徽章） | 0.3 冒烟通过；**本地补丁 `scripts/patch-balance-dock.sh`**：改挂 `conversation.composer.dock`（order 2，底部统计小字旁，显示「余额 ¥xx」，点击刷新） | 高 | 保留（重新安装并打补丁）；升级/重装后重跑 patch |
| 已关闭：`@deepseek-ai/dsh-experimental-inspector-profile` | — | 开发者工具（"卡顿采样"右下角按钮/NodeJS 诊断/统计页签/插槽检查） | 2026-12-16 按用户要求从 bundles 移除 | — | 已停用（想用可再装） |
| 实验 bundle | 0.3.0-rc.3 | plugin-market、voice-input、session-search、cot-translation、auto-review | 0.3 官方包中全部存在；dump-config 均在 | 按需 | 保留 |
| `memory`（MCP Reference Memory） | — | 跨会话记忆（`~/.dsh/mcp-memory/memory.jsonl`） | `@deepseek-ai/dsh-mcp-client` 仍在；配置字段兼容；启动日志 `Knowledge Graph MCP Server running on stdio` | 高 | 保留 |

## 二、已移除 / 不兼容（历史）

| 插件 | 原因 |
|---|---|
| `picturereader` 3.3.3 | 依赖 0.2 已移除的 `settingsScope`；强启 → `pending（waiting for service: settingsScope）` → GUI 卡死 |
| `dsh-better` 0.5.5 | `engines.dsh` 写死 `0.1.2-rc.1`，被兼容检查拒绝 |
| `dsh-video-understand` 0.5.2 | 0.2.1 起工具注册失败（JsonSchemaError: `upgrade_layer.type` 类型数组不支持）；已移除 |
| `dsh-notify` 0.1.7 | 仅 Windows（PowerShell Toast + 托盘）；macOS 无通知 |

## 三、0.3.0 升级影响与处理（2026-12-16）

- **兼容判定**：`@deepseek-ai/dsh-app-boot` 的 `evaluatePluginCompatibility` 用 `semver.satisfies(..., {includePrerelease:true})`；`engines.dsh` 优先，否则 `@deepseek-ai/dsh*` peers。因此 `<0.3.0`、`>=0.2.2-rc.1` 等声明均放行 `0.3.0-rc.3`。**闸门 ≠ 运行时兼容**：0.3 破坏性变更包括 Cordis 4.2、Session/Projection 重构、工具注册表、`agents` 配置移除、`ctx.deepseekAuth`、客户端插槽/样式隔离。
- **处理**：先升 `dsh-context 0.96.0`、`dsh-media-desk 2.7.2`、`dsh-notify-plugin 1.5.4`（0.2.2 下冒烟通过）→ Node 26.15.0 → `/tmp` 预演 0.3 通过 → 替换 runtime → `dsh-safe check` 零警告。`guizang-design`/`balance`/`screenshot` 无 0.3 新版本，服务端冒烟通过，**界面需重启后确认**；异常用 `dsh-safe plugin remove`。
- **配置仍合法**：`deepseek-official`/`deepseek-flash`、`deepseek-search-api`/`deepseek-fetch-api`、permission presets、`session-log-deepseek`、`llm-pi-ai`、`ui-chat.transcriptView`、`ui-settings-general.welcomeNoticeVersion`、MCP insert（0.3 客户端仍读取这两 UI 键，保留）。
- **会话格式**：当前与 0.3 均为 V4，无迁移；仍先备份 818MB `sessions.tar`。
- **技能**：`~/.dsh/skills` 4 个 `SKILL.md` 继续有效（`dsh-skill-filesystem` 仍扫 `~/.dsh/skills`）；0.3 新增内置 `dsh-upgrade-plugin` 技能；Office 统一 `/office`（与本套件无关）。
- **工具链**：Node 用户级 v26.15.0（`~/.local/node-v26.15.0`，启动器改用）；profile 必须用 **pnpm 12.14.0**（9.x 报 different major version）；0.3 新增 `dsh rescue --from-default-profile web`。

## 四、已知限制（dsh-notify-plugin 1.5.4 + 本机补丁）

- 原厂硬编码：问题 200 字 + 回复 500 字，微信单条 2000 字；本地补丁：全文 500/4000 + 微信 1800 分片；来源感知：微信来源最多 2 条（200/3800），Web 完整分片 ≤12000。**升级插件后必须重跑** `patch-notify-fulltext.sh` → `patch-notify-source.sh`。
- Web 卡片不消失：微信先答时插件只清理聊天侧待处理项，Web 端需刷新；结果不受影响。
- 微信入站仅支持文本/语音转写；图片/文件/视频被忽略（iLink 协议本身支持，插件未实现）。
- 微信 `toUserIds` 白名单已设本人；`interactive=false` 会同时禁用所有微信入站（含续聊）。

## 五、原则

- **必要性 ≠ 装上就好**：客户端插件激活失败会阻塞 GUI；老插件在 0.3 上过版本闸门也可能因 API 破坏/客户端插槽变化出问题。
- 所有变更走 `dsh-safe`：快照（含 `compatibility.json`）→ 变更 → 隔离冒烟（dump-config 预检 + bundle 全量核对 + 真实启动，覆盖 0.2/0.3 诊断文案）→ 失败自动回滚。
- 重启一律 `dsh-safe boot`（或至少确认无变更时用 `dsh web`）。
