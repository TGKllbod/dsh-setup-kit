#!/usr/bin/env bash
# patch-balance-dock.sh — 把 dsh-deepseek-balance 的余额显示从 fixed 悬浮徽章
# 改为挂到 WebUI 底部 composer dock 那行统计小字旁边（conversation.composer.dock）。
#
# 背景：dsh-deepseek-balance 原厂把徽章用 position:fixed 悬浮在页面角落。
# 0.3.0 WebUI 的底部统计（N 轮 M 步 · tok/s … 缓存命中 …）来自
# `conversation.composer.dock` slot 的 activity / usage 两个 pill；
# 这里把余额也注入同一 slot（order 2），并改成与底部 pill 一致的小字号/三级色。
#
# 幂等；插件升级/重装后需重新运行。
# 用法：bash scripts/patch-balance-dock.sh
set -euo pipefail

DSH_HOME="${DSH_HOME:-$HOME/.dsh}"
PROFILE="${DSH_PROFILE:-web}"
CLIENT="$DSH_HOME/profiles/$PROFILE/node_modules/dsh-deepseek-balance/lib/client.js"

[ -f "$CLIENT" ] || { echo "找不到余额插件文件：$CLIENT（先 dsh-safe plugin add dsh-deepseek-balance@0.1.0 -w）" >&2; exit 2; }
[ -f "$CLIENT.bak-balance-dock" ] || cp -f "$CLIENT" "$CLIENT.bak-balance-dock"

python3 - "$CLIENT" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
if "[dsh-patch:balance-dock]" in s:
    print("already patched")
    raise SystemExit(0)

# 1) slot: shell.overlay → conversation.composer.dock，order 2（activity=0, usage=1）
pat = re.compile(r'ctx\.slots\.inject\("shell\.overlay", \(\) => ctx\.slots\.register\(\{\s*name: "shell\.overlay",\s*id: "dsh-deepseek-balance",\s*order: 100,\s*label: "DeepSeek balance"\s*\}, BalanceBadge\)\);')
new = ('/* [dsh-patch:balance-dock] 挂到底部 composer dock 的小字旁（不再是 fixed 悬浮徽章） */\n'
       '\t\tctx.slots.inject("conversation.composer.dock", () => ctx.slots.register({ name: "conversation.composer.dock", id: "dsh-deepseek-balance", order: 2, label: "DeepSeek balance" }, BalanceBadge));')
s, n = pat.subn(new, s, count=1)
if n != 1:
    raise SystemExit("slot 锚点未找到（插件版本变化）——未修改")
s = s

# 2) 样式: 去掉 fixed 悬浮样式，改为底部 pill 风格（继承字号/颜色）
pat2 = re.compile(r'style: \{\s*position: "fixed",.*?userSelect: "none"\s*\},', re.S)
new2 = '''style: {
					display: "inline-flex",
					alignItems: "center",
					gap: 6,
					padding: "1px 8px",
					borderRadius: "var(--dsw-radius-sm)",
					background: "transparent",
					border: "none",
					color: "var(--dsw-alias-label-tertiary)",
					font: "inherit",
					fontSize: "calc(var(--dsh-content-font-size-secondary, 13px) - 1px)",
					lineHeight: "calc(20px + var(--dsh-content-font-delta-secondary, 0px))",
					fontVariantNumeric: "tabular-nums",
					whiteSpace: "nowrap",
					cursor: "pointer",
					userSelect: "none"
				},'''
s, n = pat2.subn(new2, s, count=1)
if n != 1:
    raise SystemExit("style 锚点未找到——未修改")

# 3) label: 中文 + 货币符号
pat3 = re.compile(r'function label\(state\) \{.*?\n\t\t\}', re.S)
new3 = '''function label(state) {
			if (state.status === "loading") return "余额 …";
			if (state.status === "error") return "余额 获取失败";
			const symbols = { CNY: "¥", USD: "$" };
			const lines = state.balance.balance_infos.map((line) => `${symbols[line.currency] ?? line.currency + " "}${line.total_balance}`);
			return lines.length > 0 ? `余额 ${lines.join(" · ")}` : "余额 —";
		}'''
s, n = pat3.subn(new3, s, count=1)
if n != 1:
    raise SystemExit("label 锚点未找到——未修改")

open(p, "w", encoding="utf-8").write(s)
print("patched:", p)
PY

node --check "$CLIENT" && echo "JS_OK"
echo "✔ 余额现在挂在 conversation.composer.dock（order 2，底部小字旁）；重启后生效：dsh-safe boot"
echo "  提示：插件升级/重装后需重新运行本脚本。"
