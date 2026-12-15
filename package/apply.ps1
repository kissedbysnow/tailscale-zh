param(
    [string]$Target = 'C:\Soft\Tailscale',
    [string]$Source = $PSScriptRoot
)

# Tailscale 界面汉化安装脚本
# 作用：把 resources.pri 替换为含简体中文的重建版本，补齐 PRI 以路径方式引用的松散资源，
#       并修补 tsgui.dll 中硬编码的导航项文字及 tailscale-ipn.exe 中硬编码的托盘提示/菜单文字。
# 说明：只停止 tailscale-ipn 界面进程，tailscaled 服务保持运行，VPN 连接不会断开。

$ErrorActionPreference = 'Stop'
$log = Join-Path $Source 'apply.log'
if (Test-Path $log) { Remove-Item $log -Force }
function Log([string]$m) {
    $line = "$(Get-Date -Format 'HH:mm:ss')  $m"
    $line | Out-File -FilePath $log -Append -Encoding utf8
    Write-Host $line
}

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($id)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host '需要管理员权限，请用“以管理员身份运行”启动 PowerShell。' -ForegroundColor Red
    exit 1
}

if (-not (Test-Path (Join-Path $Target 'tailscale-ipn.exe'))) {
    Log "错误：$Target 不是有效的 Tailscale 安装目录"
    exit 1
}
if (-not (Test-Path (Join-Path $Source 'resources.pri'))) {
    Log "错误：$Source 下缺少 resources.pri"
    exit 1
}

Log "目标目录：$Target"
Log "安装包目录：$Source"

# 1) 停止界面进程
Get-Process tailscale-ipn -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Milliseconds 800
Log '已停止 tailscale-ipn 界面进程（tailscaled 服务未受影响）'

# 2) 备份将被覆盖的原始文件
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$bk = Join-Path $Source "pre-apply-$stamp"
New-Item -ItemType Directory -Force $bk | Out-Null
foreach ($f in @('resources.pri', 'tsgui.dll', 'tailscale-ipn.exe')) {
    $p = Join-Path $Target $f
    if (Test-Path $p) { Copy-Item $p (Join-Path $bk $f) -Force }
}
Log "已备份原文件到 $bk"

# 3) 替换 resources.pri
Copy-Item (Join-Path $Source 'resources.pri') (Join-Path $Target 'resources.pri') -Force
$h1 = (Get-FileHash (Join-Path $Source 'resources.pri') -Algorithm SHA256).Hash
$h2 = (Get-FileHash (Join-Path $Target 'resources.pri') -Algorithm SHA256).Hash
if ($h1 -ne $h2) { Log '错误：resources.pri 校验失败'; exit 1 }
Log "已替换 resources.pri（SHA256 $($h1.Substring(0,16))…，$((Get-Item (Join-Path $Target 'resources.pri')).Length) 字节）"

# 4) 复制 PRI 以路径方式引用的松散资源（.xbf 界面定义、图标、字体）
$copied = 0
foreach ($d in @('tsgui', 'CommunityToolkit.WinUI.Controls.SettingsControls')) {
    $s = Join-Path $Source "files\$d"
    if (Test-Path $s) {
        Copy-Item $s (Join-Path $Target $d) -Recurse -Force
        $n = (Get-ChildItem (Join-Path $Target $d) -Recurse -File).Count
        $copied += $n
        Log "已复制目录 $d（$n 个文件）"
    } else {
        Log "警告：缺少目录 files\$d"
    }
}
foreach ($f in @('active.ico', 'icon.ico', 'tailscale_squircle_blk_rgb.svg', 'tailscale_squircle_wht_rgb.svg')) {
    $s = Join-Path $Source "files\$f"
    if (Test-Path $s) {
        Copy-Item $s (Join-Path $Target $f) -Force
        $copied++
        Log "已复制文件 $f"
    }
}
Log "松散资源合计 $copied 个文件"

# 5) 修补 tsgui.dll 中硬编码的导航项文字
$patch = Join-Path $Source 'patch-tsgui-dll.ps1'
if (Test-Path $patch) {
    & powershell -NoProfile -ExecutionPolicy Bypass -File $patch -Path (Join-Path $Target 'tsgui.dll')
    if ($LASTEXITCODE -ne 0) {
        Log '警告：tsgui.dll 修补脚本返回错误，导航项文字可能仍为英文'
    }
} else {
    Log '警告：缺少 patch-tsgui-dll.ps1，跳过 DLL 修补'
}

# 6) 修补 tailscale-ipn.exe 中硬编码的托盘提示、右键菜单与服务子菜单文字
$ipnPatch = Join-Path $Source 'patch-ipn-exe.ps1'
if (Test-Path $ipnPatch) {
    & powershell -NoProfile -ExecutionPolicy Bypass -File $ipnPatch -Path (Join-Path $Target 'tailscale-ipn.exe')
    if ($LASTEXITCODE -ne 0) {
        Log '警告：tailscale-ipn.exe 修补脚本返回错误，托盘提示与右键菜单可能仍为英文'
    } else {
        Log '已处理 tailscale-ipn.exe 托盘提示与右键菜单文字'
    }
} else {
    Log '警告：缺少 patch-ipn-exe.ps1，跳过 tailscale-ipn.exe 修补'
}

# 7) 启动界面
Start-Process (Join-Path $Target 'tailscale-ipn.exe')
Log '已重新启动 tailscale-ipn'
Log '安装完成'
