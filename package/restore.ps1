param(
    [string]$Target = 'C:\Soft\Tailscale',
    [string]$Backup = '',
    [switch]$KeepIcons
)

# 还原 Tailscale 界面为原始英文版：
#   1) 停止界面进程（tailscaled 服务保持运行，VPN 不会断开）
#   2) 用备份目录中的 resources.pri / tsgui.dll / tailscale-ipn.exe 覆盖
#   3) 删除汉化时新增的松散资源目录与图标文件
#
# 备份目录优先级：
#   - 显式传入 -Backup <目录>
#   - 脚本所在目录下的 pre-apply-* 中最新一个

$ErrorActionPreference = 'Stop'

function Log([string]$m) { Write-Host $m }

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

if (-not $Backup) {
    $candidates = @()
    $candidates += Get-ChildItem -Path $PSScriptRoot -Directory -Filter 'pre-apply-*' -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending
    foreach ($c in $candidates) {
        if ((Test-Path (Join-Path $c.FullName 'resources.pri')) -and (Test-Path (Join-Path $c.FullName 'tsgui.dll'))) {
            $Backup = $c.FullName
            break
        }
    }
}

if (-not $Backup -or -not (Test-Path (Join-Path $Backup 'resources.pri'))) {
    Log '错误：找不到可用的备份目录（apply.ps1 会在同目录生成 pre-apply-<时间戳>）。'
    Log '      也可以重新安装或修复安装 Tailscale 1.106.5 以恢复官方文件。'
    exit 1
}

Log "还原来源：$Backup"

Get-Process tailscale-ipn -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Milliseconds 800
Log '已停止 tailscale-ipn 界面进程（tailscaled 服务未受影响）'

Copy-Item (Join-Path $Backup 'resources.pri') (Join-Path $Target 'resources.pri') -Force
Log '已还原 resources.pri'

$dll = Join-Path $Backup 'tsgui.dll'
if (Test-Path $dll) {
    Copy-Item $dll (Join-Path $Target 'tsgui.dll') -Force
    Log '已还原 tsgui.dll'
}

$ipn = Join-Path $Backup 'tailscale-ipn.exe'
if (Test-Path $ipn) {
    $srcHash = (Get-FileHash -LiteralPath $ipn -Algorithm SHA256).Hash
    Copy-Item -LiteralPath $ipn -Destination (Join-Path $Target 'tailscale-ipn.exe') -Force
    $dstHash = (Get-FileHash -LiteralPath (Join-Path $Target 'tailscale-ipn.exe') -Algorithm SHA256).Hash
    if ($srcHash -ne $dstHash) {
        Log '错误：tailscale-ipn.exe 还原后 SHA256 与备份不一致'
        exit 1
    }
    Log "已还原 tailscale-ipn.exe（SHA256 $($dstHash.Substring(0,16))…，与备份一致）"
} else {
    Log '警告：备份目录中没有 tailscale-ipn.exe，跳过还原；如曾运行新版安装脚本，请使用包含该文件的备份或重新安装 Tailscale 1.106.5。'
}

foreach ($d in @('tsgui', 'CommunityToolkit.WinUI.Controls.SettingsControls')) {
    $p = Join-Path $Target $d
    if (Test-Path $p) {
        Remove-Item $p -Recurse -Force
        Log "已删除新增目录 $d"
    }
}

if (-not $KeepIcons) {
    foreach ($f in @('active.ico', 'icon.ico', 'tailscale_squircle_blk_rgb.svg', 'tailscale_squircle_wht_rgb.svg')) {
        $p = Join-Path $Target $f
        if (Test-Path $p) {
            Remove-Item $p -Force
            Log "已删除新增文件 $f"
        }
    }
}

Start-Process (Join-Path $Target 'tailscale-ipn.exe')
Log '已重新启动 tailscale-ipn'
Log '还原完成'
