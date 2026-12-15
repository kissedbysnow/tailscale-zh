# 安装包说明

本目录说明安装包的组成与用法。仓库中的 `package\` 只含脚本与补丁清单；可直接使用的完整包由 GitHub **Releases** 提供（`tailscale-zh-v1.106.5.zip`），或由 `build-src\build.ps1` 从源码构建到 `dist\`。Release / `dist\` 中即「本目录脚本与清单 + `resources.pri` + `files\`」。历史 Release 压缩包不包含 `tailscale-ipn.exe` 文案修补，需重新构建发布。

## 目录内容

| 文件 | 说明 |
|---|---|
| `apply.ps1` | 安装汉化（需管理员），只停止 `tailscale-ipn` 界面进程，`tailscaled` 服务保持运行 |
| `restore.ps1` | 从 `pre-apply-<时间戳>\` 备份还原英文界面 |
| `patch-tsgui-dll.ps1` | 单独修补 `tsgui.dll` 中的硬编码导航文字，由 `apply.ps1` 调用 |
| `patch-ipn-exe.ps1` | 按清单修补 `tailscale-ipn.exe` 中硬编码的托盘悬浮提示、右键菜单、「关于」弹窗与服务子菜单文字（90 条字符串、106 处引用，其中 10 条超长译文重定位到 8 个宿主字符串尾部空间中）；版本或 SHA256 不符时跳过且不写文件，由 `apply.ps1` 调用 |
| `ipn-exe-strings.json` | `tailscale-ipn.exe` 补丁清单：原始/汉化后 SHA256、90 条原文与译文、原位置与新位置、各 `LEAQ` 指令地址及长度立即数地址（无 BOM） |
| `resources.pri` | 含 160 条简体中文的重建资源包（19,504 字节，Release / dist 中提供） |
| `files\` | 37 个松散资源：32 个 `.xbf`、`tsgui\Assets\Twemoji.ttf`、4 个图标/矢量图（Release / dist 中提供） |
| `pre-apply-<时间戳>\` | 运行 `apply.ps1` 时自动生成的原始 `resources.pri`、`tsgui.dll` 与 `tailscale-ipn.exe` 备份 |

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
- `tailscale-ipn.exe` 补丁已通过临时副本的离线校验（90 条字符串、106 处引用，二次运行幂等，文件不符时跳过），并已在本机真实安装目录验证托盘提示、右键菜单（含 `位置`、`Mullvad 节点`、`我的设备`）与「关于」弹窗显示中文；其他机器需在管理员安装后确认。
- Tailscale 自动更新会覆盖汉化；建议关闭自动更新，升级后重新运行。
- 由管理员脚本启动的 `tailscale-ipn` 会继承管理员令牌；建议安装完成后关闭窗口，再从开始菜单正常打开。
- 修改后的 `tsgui.dll` 与 `tailscale-ipn.exe` 不再有有效数字签名，不影响运行。
- `restore.ps1` 会一并还原并校验 `tailscale-ipn.exe`；如使用旧版备份目录（其中没有该文件），会打印警告并跳过，此时需重新安装或修复安装 Tailscale 1.106.5 恢复原 exe。
- 仅 `patch-ipn-exe.ps1` 的单文件测试：`powershell -NoProfile -ExecutionPolicy Bypass -File .\patch-ipn-exe.ps1 -Path "C:\Soft\Tailscale\tailscale-ipn.exe"`（已汉化时会识别并跳过）。
- 非官方项目，详见仓库根目录 `NOTICE.md` 与 `LICENSE`。
