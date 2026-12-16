---
name: safe-upgrade
description: 安全升级 DeepSeek Harness（dsh）主体的标准流程。当用户要求升级/更新 dsh 核心版本（不是装插件），或升级过程中出现 npm 卡死/EPERM/符号链接报错时使用。Triggers when upgrading the dsh runtime package (e.g. to 0.3.0-rc.3), when npm install appears stuck, or when dsh web fails with "exists and is not a symlink or dsh-managed module proxy".
---

# dsh 安全升级流程（Safe Upgrade）

> 最近实测：**0.2.2-rc.1 → 0.3.0-rc.3（2026-12-16，macOS）**，见「0.3 升级实测记录」。

## 核心原则
1. **升级前必须备份** `~/.dsh/sessions`（本机 817MB；`tar -cf` 即可）以及 `runtime/package.json`、`profiles/web/{package.json,cordis.patch.yml,pnpm-lock.yaml,pnpm-workspace.yaml,compatibility.json}`、`~/.local/bin/dsh`、`dsh-safe`。当前会话格式已是 **V4**（`session.v4.jsonl.zstd`），0.3 仍是 V4；备份是回滚的唯一保障。
2. **只升级 runtime 的 `@deepseek-ai/dsh`**；`~/.dsh/profiles/node_modules/@deepseek-ai/*` 是指向 runtime 的符号链接，禁止在 profiles 根目录 `npm install @deepseek-ai/dsh`（会把链接覆盖成真实目录，启动报 `exists and is not a symlink or dsh-managed module proxy`）。
3. **先核对 Node engines**：0.3.0 要求 `^24.22.3 || >=26.13.1`。本机用用户级 Node **v26.15.0**（`~/.local/node-v26.15.0`，`~/.local/bin/node` 软链；`~/.local/bin/dsh` 启动器已改用该 Node，设置 `DSH_NODE` 或改回 `/usr/local/bin/node` 可回退）。Windows 上同理先升级 Node。
4. **pnpm 主版本必须匹配 profile 的 node_modules**：本机是 **pnpm 12.14.0**（`~/tools/npm-global/bin/pnpm`，store `~/Library/pnpm/store/v11`）。用 9.x 会报 `node_modules was installed with a different major version`。执行 `dsh plugin`/`dsh-safe plugin` 时确保 PATH 中 pnpm 12 优先，并且**不要改 `--store-dir`**。
5. **慢网络**：官方 registry 偶发很慢/SSL 失败；镜像 `https://registry.npmmirror.com` 通常更快，但新版本 RC 的 tarball 可能尚未同步（报 ETARGET）—— 此时用官方 registry `--prefer-offline`（本地缓存命中后很快），或先 `npm view <pkg> versions --registry=...` 确认。
6. 安装脚本**分两步**：先 `npm install`，再 `npm install-scripts approve <pkg>` + `npm rebuild`；`allowScripts` 要写进 runtime package.json（0.3 为 `@deepseek-ai/dsh-subprocess-local@0.3.0-rc.3`、`koffi@3.1.1`、`node-pty@1.2.0-beta.15`、`protobufjs@7.6.6`）。
7. **先升插件，再换 runtime**：把插件先升到同时兼容旧/新 dsh 的最新版（经 `dsh-safe plugin add` 在当前 dsh 上冒烟通过），再升级 runtime，失败面最小。
8. **换 runtime 前先停旧 GUI**（用户终端 Ctrl+C）：不要一边跑旧进程一边替换 runtime / node_modules —— 旧进程懒加载被替换的模块、旧页面连新服务会 WebUI 中断/显示乱码（2026-12-16 实测现象）；换完用 `dsh-safe boot` 重启并刷新页面。
9. **在 `/tmp` 做隔离预演**（推荐）：装一份新 runtime 到 `/tmp/dshXX-runtime`，复制 profile 清单到临时 `DSH_HOME`（`node_modules` 软链指向正式 profile、`profiles/node_modules` 软链指向新 runtime），先 `--dump-config` 再 `--port 0 --no-open` 真实启动；通过后才替换正式 runtime。

## 执行清单（0.3 实测流程）
1. 备份（见上）；检查无残留 `npm install`。
2. 读目标版本 `engines`（`node`）、`dist-tags` 与 release notes（GitHub releases），确认 Node/pnpm 要求与破坏性变更。
3. 插件先行升级（`dsh-safe plugin add pkg@ver -w`）：本次为 `dsh-context@0.96.0`、`dsh-media-desk@2.7.2`、`dsh-notify-plugin@1.5.4`；**通知插件升级后重跑** `bash scripts/patch-notify-fulltext.sh` → `bash scripts/patch-notify-source.sh`。
4. `/tmp` 预演通过 → 改 `runtime/package.json`（版本 + `allowScripts`）→ `npm install --prefer-offline` → `npm install-scripts approve ...` → `npm rebuild`。
5. 版本校验 `dsh --version`；**冒烟** `dsh-safe check`（0.3 新诊断：`did not activate` / `waiting for services` / `startup failed`；守护已适配）。
6. 让用户 `Ctrl+C` 停旧 GUI → `dsh-safe boot`；验证模型、插件界面、通知（微信/系统）、记忆 MCP。
7. 回滚：`~/.local/bin/dsh-safe rollback`（profile 清单）；runtime 改回旧版本重装；会话解压 `sessions.tar`；Node 可用 `DSH_NODE=/usr/local/bin/node` 回退。

## 兼容性判定与红线（2026-10-18 事故复盘）
- **事故**：0.2.1-rc.2 上用 `allow-version --accept-risk` 强装 `picturereader@3.3.3`/`dsh-better@0.5.5` 并手改 bundles → `web boot: 1 entry did not activate / picturereader: pending（waiting for service: settingsScope）` → GUI 卡死。
- **判定规则变了**：0.3 起兼容检查用 `semver.satisfies(version, range, {includePrerelease:true})`（`@deepseek-ai/dsh-app-boot` 的 `evaluatePluginCompatibility`）；`engines.dsh` 优先，否则看 `@deepseek-ai/dsh*` peers。因此 `>=0.2.2-rc.1`、`<0.3.0` 等声明都会放行 `0.3.0-rc.*` —— **闸门通过 ≠ 运行时 API 兼容**，客户端插槽/会话/工具 API 破坏仍需实测（用 `dsh-upgrade-plugin` 内置技能辅助修复；0.3 还提供 `dsh rescue --from-default-profile web` 重建 rescue profile）。
- **红线**：不绕过兼容闸门；不手改 `dsh.profile.bundles`；任何变更后先真实冒烟再重启；`--dump-config` 通过 ≠ 可启动；一次只改一项并备份；`compatibility.json` 里的旧豁免只对精确旧版本有效（守护快照已包含该文件）。
- `pending（waiting for service: …）`：移除该插件 deps+bundles 后重启，别反复重启碰运气。

## 本仓库脚本
`scripts/safe-upgrade.sh <版本>` 封装了核心步骤（macOS/Linux；Windows 见 README 平台差异）。通知补丁与守护脚本见 README「启动守护」「通知内容长度」。
