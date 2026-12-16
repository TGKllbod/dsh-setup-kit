---
name: screen-capture-guide
description: 查看屏幕/桌面/浏览器页面或 WebUI 界面时使用（确认按钮、布局、改动是否生效、界面有没有报错）：先看 CUA 是否可用，权限被拒就用系统截屏（macOS screencapture）→ PIL 裁剪 → read_image 看图；文字用 dsh-ocr。禁止 Chrome/无头浏览器自动化截屏；禁止云端截图/OCR。Triggers when the user asks to look at the screen/desktop/browser page/WebUI, "看看界面/截个图/改了没/检查一下界面效果", or asks what is on screen. Cross-platform (macOS verified 2026-12-16).
---

# 屏幕 / 浏览器页面查看指引（Screen Capture Guide）

> 先在 `~/.dsh/skills/` 里全局可用；任何新会话都会进入技能目录，可复用。

## 0. 先试 CUA（如果环境可用）
1. `cua.getCapabilities()` 看 `permissions.accessibility` / `permissions.screenRecording`。
2. 都为 true → 用 CUA 的 window screenshot / accessibility tree（更精准）。
3. **本机 2026-12-16 实测：cua helper 的 accessibility=false、screenRecording=false**，`getScreenshot()` / `getAccessibilityTree()` 都返回 `PERMISSION_DENIED`。**不要反复重试**，直接走系统截屏。想长期用 CUA，需要用户在 系统设置 → 隐私与安全性 → 屏幕录制/辅助功能 里给宿主/helper 授权。

## 1. macOS 系统截屏（已验证可用）
```bash
mkdir -p /tmp/ws-shots
screencapture -x /tmp/ws-shots/full.png
ls -lh /tmp/ws-shots/full.png
```
- 报 `could not create image from display` → 屏幕录制权限没给运行 dsh 的终端/宿主：请用户在系统设置授权后重试一次，不要死循环。
- 报 `cannot write file` → 写 `/tmp` 再复制回目标。
- 屏幕是 Retina 2x：Chrome 窗口约 1470×857，全屏截图是 **2940×1912**。
- 只想截窗口：`screencapture -x -l <windowID>`（ID 可以从 CUA 的 window 列表拿；权限不足时整屏最省事）。

## 2. 裁剪 → read_image（核心）
全屏太大/字太小，先把关心的区域用 PIL 裁出来，再用 **`read_image`** 读绝对路径：
```bash
python3 - <<'PY'
from PIL import Image
im = Image.open('/tmp/ws-shots/full.png'); w, h = im.size
im.crop((int(w*0.25), int(h*0.78), w, h)).save('/tmp/ws-shots/bottom.png')
print(im.size)
PY
```
然后 `read_image /tmp/ws-shots/bottom.png`。
- **WebUI 底部小字**（`N 轮 M 步 · tok/s … 缓存命中 … ◯ %`、余额等）在底部条带：约 crop `(0.25w, 0.78h) → (w, h)` 就能看到（如要更细可再裁）。
- 不要用 bash `cat`/`head` 去"看"图片；用 `read_image`。
- 文字精确/模型看不到图时：`dsh-ocr <图片路径>`（macOS Vision OCR，长图自动分片，已装 `~/.local/bin/dsh-ocr`）；`dsh-ocr --json` 可带坐标。
- **旧工具名 `image_scan` / `image_ocr` / `vision_analyze` 已不存在**（picturereader 已卸载）——不要再调用它们。
- 图片格式：`read_image` 支持 PNG/JPG/WebP 等；若 OCR 不接受 WebP/HEIC，先 `sips -s format png in.webp --out out.png`。

## 3. WebUI 专用检查要点
- 刚重启/升级服务后，浏览器旧 tab 可能还是旧前端 → 请用户 `Cmd+Shift+R` 强刷后再截图。升级后第一次切换版本可能出现旧页面连新服务的**中断/乱码**（2026-12-16 实测），重启 + 刷新即恢复；无数据丢失。
- 验证改动生效：截「改前/改后」对比，例如底部小字旁是否出现「余额 ¥xx」、右下角按钮是否消失。
- 不要开 Chrome 无头/自动化截屏；本机读页面用截图 + `read_image` 即可。

## 4. Windows / Linux（简要）
- Windows PowerShell：`System.Drawing.Bitmap` + `CopyFromScreen` 存 PNG；或 `nircmd savescreenshot`。
- Linux：`gnome-screenshot -f out.png` / `import -window root out.png` / `grim out.png`。
- OCR：Windows 可用系统 OCR；跨平台可用 `dsh-ocr` 的实现思路（本机只有 macOS 二进制）。

## 5. 隐私与清理
- 屏幕内容只在本机处理，**不上传任何外部服务**；需要外发先按 `upload-consent-guard` 征得同意。
- 用完删掉 `/tmp/ws-shots/` 等临时截图。
- 不要用 Chrome/无头浏览器自动化"截屏"；不要在用户不知情时反复重试同一失败命令。

## 6. 一键模板
```bash
mkdir -p /tmp/ws-shots && screencapture -x /tmp/ws-shots/full.png
python3 -c "from PIL import Image; im=Image.open('/tmp/ws-shots/full.png'); w,h=im.size; im.crop((int(w*0.25),int(h*0.78),w,h)).save('/tmp/ws-shots/bottom.png')"
# 然后： read_image /tmp/ws-shots/bottom.png
# 或：   dsh-ocr /tmp/ws-shots/bottom.png | head -30
```
