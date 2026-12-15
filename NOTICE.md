# NOTICE

## 非官方声明

本项目是社区制作的第三方汉化方案，**与 Tailscale Inc. 没有任何关联，也未获得 Tailscale Inc. 的认可、授权或支持**。「Tailscale」名称及相关商标、图标归 Tailscale Inc. 所有。

## 第三方权利归属

- **Tailscale**：Tailscale 客户端、界面资源（包括 `.xbf` 编译后的 XAML、`resources.pri` 的结构与原始字符串、图标、`Twemoji.ttf`）的版权归 Tailscale Inc. 及其许可方所有。本仓库不提交这些官方二进制文件。
- **Release 安装包**：Release 附件中的安装包包含从 Tailscale 官方安装目录提取或基于其重建的资源文件（`.xbf`、图标、字体、重建的 `resources.pri`），仅用于在已合法安装的 Tailscale 上切换界面语言。其版权与许可仍归原权利人所有，本项目未主张任何权利。
- **Twemoji**：Twemoji 图形/字体由 Twitter/X 及其贡献者制作，采用 CC-BY 4.0 许可（详见 Twemoji 项目）。`Twemoji.ttf` 来自 Tailscale 官方安装目录。
- **makepri.exe**：属于 Microsoft Windows SDK，受 Microsoft 许可约束。本仓库与 Release 均**不包含**该工具，需使用者自行从 Windows SDK 获取。
- **译文**：`build-src/zh.named.json`、`review.tsv` 与 `package/ipn-exe-strings.json` 中的中文翻译为本项目贡献者原创（对官方英文界面的非官方翻译），并非 Tailscale 官方文案。

## 许可范围

根目录 `LICENSE`（MIT）仅适用于本仓库原创的脚本、文档与译文。任何第三方组件不因出现在本仓库文档或 Release 中而改变其原有许可。

## 使用提示

- 修改 `tsgui.dll` 或 `tailscale-ipn.exe` 后其 Authenticode 数字签名将失效，这是可预期的副作用。
- Tailscale 升级后会自动覆盖汉化，建议关闭自动更新并在升级后重新评估兼容性。
- 如权利人认为本项目或其发布物侵犯了您的权利，请通过 Issue 联系，我们会及时处理。
