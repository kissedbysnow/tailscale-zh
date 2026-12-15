# Tailscale Windows 简体中文界面（非官方）

把 Tailscale 1.106.5（Windows MSI 版）的图形界面替换为简体中文。

Tailscale 官方目前没有中文界面。本项目不修改网络组件，只重建界面资源包 `resources.pri`，并补齐它引用的松散 XAML 资源（`.xbf`），另外对 `tsgui.dll` 中一处硬编码的导航文字做等长字节替换，并对 `tailscale-ipn.exe` 中硬编码的托盘悬浮提示、右键菜单、「关于」弹窗与服务子菜单文案做等价改写（90 条字符串、106 处引用，文件大小不变）。`tailscaled` 服务不受影响，VPN 连接不会断开，并可随时还原为英文。

> **非官方项目**：与 Tailscale Inc. 无关联，未获其认可或授权。详见 [NOTICE.md](NOTICE.md)。

## 下载使用（推荐）

本仓库**只保存脚本、翻译源文件和文档**，不包含 Tailscale 官方二进制文件，也不包含 Windows SDK 工具 `makepri.exe`。可直接下载安装包：[tailscale-zh-v1.106.5.zip](https://github.com/kissedbysnow/tailscale-zh/releases/download/v1.106.5/tailscale-zh-v1.106.5.zip)

SHA256：`C80C469E6794017929EC90FE7962AD0A1566DEE36C25A378C30FFE9F4952EE4B`（873,197 字节）

> 说明：该发布包已包含 `tailscale-ipn.exe` 文案修补所需的 `patch-ipn-exe.ps1` 与 `ipn-exe-strings.json`（90 条字符串），安装时会一并处理托盘提示、右键菜单、子菜单与「关于」弹窗。

1. 确认已安装 **Tailscale 1.106.5**（MSI 版）。本项目验证环境安装在 `C:\Soft\Tailscale`；MSI 默认目录通常为 `C:\Program Files\Tailscale`，路径不同时用 `-Target` 指定。
2. 解压 zip，右键 `apply.ps1` →「以管理员身份运行」，或在管理员 PowerShell 中执行：

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\apply.ps1
   ```

   也可以指定非默认安装目录或单个文件：

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\apply.ps1 -Target "D:\Apps\Tailscale"
   ```

3. 脚本会：停止 `tailscale-ipn` 界面进程（`tailscaled` 服务不动）→ 备份原始 `resources.pri`、`tsgui.dll` 和 `tailscale-ipn.exe` 到 `pre-apply-<时间戳>\` → 替换 `resources.pri` → 复制松散资源 → 修补 `tsgui.dll` → 修补 `tailscale-ipn.exe` → 重新启动界面。
4. 打开 Tailscale 窗口，左侧导航应显示「设备 / 出口节点 / 疑难解答 / 设置」；托盘图标悬浮提示与右键菜单中的对应文案也由 `tailscale-ipn.exe` 补丁改为中文。

还原英文界面（管理员 PowerShell）：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\restore.ps1
```

还原脚本默认使用同目录最新的 `pre-apply-*` 备份，也可以用 `-Backup <目录>` 显式指定。

## 从源码构建

需要：

- Windows 10/11 x64，PowerShell 5.1+，[Node.js](https://nodejs.org/)
- **Windows SDK** 中的 `makepri.exe`（脚本会自动在 `Windows Kits\10\bin` 下查找，也可用 `-MakePri` 指定）
- 一份**官方原始 `resources.pri`**（约 404,384 字节）。可从尚未汉化的安装目录获取，或重新安装/修复安装 Tailscale 1.106.5 后取得。已汉化的 PRI 只有约 19 KB，不能用来还原 `.xbf`。
- 官方安装目录下的 `Assets\Twemoji.ttf`

在仓库根目录执行：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\build-src\build.ps1 `
  -PriPath "C:\path\to\official\resources.pri" `
  -InstallDir "C:\Soft\Tailscale"
```

脚本会：

1. `makepri dump` 原始 PRI，把内嵌的 36 个资源（32 个 `.xbf` + 4 个图标/矢量图）还原到 `build-src\tree\`，并从安装目录复制 `Assets\Twemoji.ttf`；
2. 用 `node build-src\gen2.js zh.named.json default` 从 `app.en.json` + `zh.named.json` 生成 `Resources.resw` 与 `priconfig2.xml`；
3. `makepri new` 生成新的 `resources.pri`；
4. 把脚本、新 PRI 与 37 个松散资源组装到 `dist\`。

构建产物与已验证的发布包一致：`resources.pri` 为 19,504 字节，SHA256 `A272D418C0674510353E85C8FDB40C95F7765EF2BF87180FDCFC9C98F0CC11F4`。得到 `dist\` 后可管理员运行其中的 `apply.ps1`。

## 仓库结构

```text
tailscale-zh/
├─ README.md                 本文件
├─ NOTICE.md                 非官方声明与第三方权利归属
├─ LICENSE                   MIT（仅覆盖本项目原创脚本、文档与译文）
├─ .gitignore
├─ package/                  安装/还原脚本（Release 包与 dist 共用）
│  ├─ apply.ps1
│  ├─ restore.ps1
│  ├─ patch-tsgui-dll.ps1
│  ├─ patch-ipn-exe.ps1       修补 tailscale-ipn.exe 中的托盘提示与菜单文案
│  ├─ ipn-exe-strings.json    tailscale-ipn.exe 补丁清单（90 条字符串、地址与校验值）
│  └─ README.md
├─ build-src/                构建源
│  ├─ app.en.json            170 条英文原文清单（资源名 → 英文）
│  ├─ zh.named.json          160 条中文译文（资源名 → 中文）
│  ├─ review.tsv             译文对照表（资源名 / 英文 / 中文）
│  ├─ gen2.js                由 JSON 生成 Resources.resw 与 priconfig2.xml
│  ├─ addbom.js              给 .ps1 补 UTF-8 BOM 的小工具
│  ├─ extract-official.ps1   从官方原始 PRI 还原 .xbf / 图标 / Twemoji.ttf
│  ├─ build.ps1              一键构建 dist 安装包
│  └─ README.md              构建源文件说明
├─ docs/
│  ├─ 实现说明.md            原理、技术依据、构建与验证细节
│  └─ verify-summary.md      验证摘要（已脱敏）
└─ tools/
   └─ README.md              说明如何自备 makepri.exe
```

以下内容**不进仓库**，由 `.gitignore` 排除：本机备份 `pre-apply-*/`、`apply.log`、还原出的 `build-src\tree\`、生成的 `build-src\build\`、`build-src\pri.dump.xml`、构建输出 `dist\`。历史验证日志含个人账户与设备信息，也未发布。

## 原理摘要

Tailscale 的 Windows 界面基于 WinUI 3，界面文字存在 `resources.pri` 中。原始 PRI 有 12 个语言块，但简体中文块只有少量字符串，界面实际回退到英文。

汉化的关键点：

1. **重建 PRI**：`makepri new` 无法把 `.xbf` 再以 `EmbeddedData` 嵌入，只能生成 `Path` 候选，所以新 PRI 以相对路径引用 `.xbf`，需要把 37 个松散资源放到安装目录对应位置（缺失 `CommunityToolkit.WinUI.Controls.SettingsControls\` 时「疑难解答」页会崩溃）。
2. **中文写入默认资源块**：资源不带语言限定符，任何系统语言下都显示中文；构建配置 `priconfig2.xml` 中移除了按语言拆包的 `packaging` 节点。
3. **`tsgui.dll` 等长补丁**：左侧导航「疑难解答」来自 DLL 内硬编码的 `Troubleshoot`，不在 PRI 中。补丁在固定 48 字节步长的字符串表项中改写长度字段与 UTF-16 内容，文件大小与偏移不变。修改后该 DLL 的数字签名失效，但不影响运行。
4. **`tailscale-ipn.exe` 文案补丁**：托盘悬浮提示（如 `Tailscale: Connected. Click for options.`）、右键菜单、「关于」弹窗与服务子菜单的文案硬编码在 Go 程序 `tailscale-ipn.exe` 的只读字符串区中，也不在 PRI 或 DLL 里。补丁在核对文件大小、SHA256 与 90 条原字符串/106 处指令后，原位改写等长或更短的译文，并更新对应的长度立即数；其中 10 条译文更长，写入 8 个宿主字符串缩短后留下的尾部空闲字节，同时改写相应的 `LEAQ` 相对地址。文件大小与 PE 结构不变，修改后该 exe 同样不再有有效的 Authenticode 签名。

完整原理、踩坑记录和构建细节见 [docs/实现说明.md](docs/实现说明.md)。

## 已知限制

- **升级会覆盖汉化**：Tailscale 自动更新会重写官方文件，建议在设置中关闭自动更新；升级后需重新运行 `apply.ps1`，且新版本未必适用本版本的 PRI / `.xbf`。
- **仅验证 Tailscale 1.106.5（MSI 版）**。`patch-tsgui-dll.ps1` 会校验表项头与长度字段，`patch-ipn-exe.ps1` 会校验文件大小、SHA256、原字符串字节、`LEAQ` 指令与长度立即数；版本不符时自动跳过而不是写坏文件。
- `tsgui.dll` 与 `tailscale-ipn.exe` 修改后不再有有效 Authenticode 签名。
- `tailscale-ipn.exe` 补丁已在临时副本完成离线校验（补丁结果、二次运行幂等、错误文件跳过），并已在本机真实安装目录确认托盘悬浮提示、右键菜单（含「出口节点」子菜单的 `位置`、`Mullvad 节点`，网络设备子菜单的 `我的设备`）与「关于」弹窗显示中文；其他机器需以管理员运行 `apply.ps1` 后确认。
- 由管理员脚本启动的界面进程会继承管理员令牌；建议安装完成后关闭窗口，再从开始菜单正常打开。
- 10 条字符串有意保留原文：4 个 URL、`{0} - {1}` 格式串、`IPv4`、`IPv6`、产品名「Tailscale DNS」2 条等。
- 不翻译日志、命令行输出和诊断报告。
- 15 条 `Microsoft.Xaml.Interactivity/Strings/*`（XAML 行为库异常提示，正常界面不显示）未包含在新 PRI 中。

## 版权与免责声明

- Tailscale 名称、图标、程序及随本项目 Release 分发的从官方安装中提取的资源，版权归 Tailscale Inc. 所有。
- Twemoji 字体/图形版权归其原作者所有。
- `makepri.exe` 属于 Microsoft Windows SDK，本项目不随仓库或 Release 分发。
- 本仓库原创的脚本、文档与译文采用 MIT 许可（见 [LICENSE](LICENSE)）。使用本项目产生的任何后果由使用者自行承担；请遵守所在地区法律及软件许可协议。
