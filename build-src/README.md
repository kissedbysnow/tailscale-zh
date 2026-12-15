# build-src 说明

| 文件 | 作用 |
|---|---|
| `app.en.json` | 170 条英文原文清单，按资源名排列；`gen2.js` 的输入 |
| `zh.named.json` | 160 条中文译文（资源名 → 中文）；未包含的条目回退英文 |
| `review.tsv` | 译文对照表（资源名 / 英文 / 中文），供校对与翻译参考 |
| `gen2.js` | 生成 `build\Resources.resw`（170 条，默认资源块）与 `priconfig2.xml`；`node gen2.js zh.named.json default` |
| `addbom.js` | 给 `dist\` 下的 `.ps1` 补 UTF-8 BOM（PowerShell 5.1 识别中文所需） |
| `extract-official.ps1` | 从官方原始 `resources.pri` 还原 36 个内嵌资源，并从安装目录复制 `Assets\Twemoji.ttf` 到 `tree\` |
| `build.ps1` | 一键还原 + 生成 + `makepri new` + 组装 `dist\`（含 `package\` 下的脚本、`patch-ipn-exe.ps1` 与 `ipn-exe-strings.json`） |

## 依赖

- Node.js
- Windows SDK 的 `makepri.exe`
- 官方原始 `resources.pri`（约 404 KB）与对应版本的 Tailscale 安装目录（取其 `Assets\Twemoji.ttf`）

## 编码约定

- `.md`、`.tsv`、`.resw` 存为 **UTF-8 带 BOM**，避免记事本/Excel 等按 ANSI 猜测编码导致乱码。
- `.json`、`.js` 保持无 BOM；`gen2.js` 读取 JSON 时会忽略可能存在的 BOM。`package\ipn-exe-strings.json` 同样无 BOM，由 `patch-ipn-exe.ps1` 按 UTF-8 读取。
- `.ps1` 使用 **UTF-8 带 BOM**（脚本内含中文提示）。

## 未提交的文件

`tree\`、`build\`、`pri.dump.xml`、`priconfig2.xml` 均由 `build.ps1` 在本地生成，已在 `.gitignore` 中排除。
