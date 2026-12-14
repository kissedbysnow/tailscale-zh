# 安装包说明

本目录说明安装包的组成与用法。仓库中的 `package\` 只含脚本；可直接使用的完整包由 GitHub **Releases** 提供（`tailscale-zh-v1.106.5.zip`），或由 `build-src\build.ps1` 从源码构建到 `dist\`。Release / `dist\` 中即「本目录脚本 + `resources.pri` + `files\`」。

## 目录内容

| 文件 | 说明 |
|---|---|
| `apply.ps1` | 安装汉化（需管理员），只停止 `tailscale-ipn` 界面进程，`tailscaled` 服务保持运行 |
| `restore.ps1` | 从 `pre-apply-<时间戳>\` 备份还原英文界面 |
| `patch-tsgui-dll.ps1` | 单独修补 `tsgui.dll` 中的硬编码导航文字，由 `apply.ps1` 调用 |
| `resources.pri` | 含 160 条简体中文的重建资源包（19,504 字节，Release / dist 中提供） |
| `files\` | 37 个松散资源：32 个 `.xbf`、`tsgui\Assets\Twemoji.ttf`、4 个图标/矢量图（Release / dist 中提供） |
| `pre-apply-<时间戳>\` | 运行 `apply.ps1` 时自动生成的原始 `resources.pri` 与 `tsgui.dll` 备份 |

## 使用

管理员 PowerShell：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\apply.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\restore.ps1
```

- 非默认安装路径：`-Target "D:\Apps\Tailscale"`
- 还原时指定备份：`-Backup ".\pre-apply-20261214-230831"`

## 注意事项

- 仅验证 Tailscale **1.106.5**（MSI 版）。
- Tailscale 自动更新会覆盖汉化；建议关闭自动更新，升级后重新运行。
- 由管理员脚本启动的 `tailscale-ipn` 会继承管理员令牌；建议安装完成后关闭窗口，再从开始菜单正常打开。
- 修改后的 `tsgui.dll` 不再有有效数字签名，不影响运行。
- 非官方项目，详见仓库根目录 `NOTICE.md` 与 `LICENSE`。
