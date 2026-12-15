param(
    [string]$PriPath = '',
    [string]$InstallDir = 'C:\Soft\Tailscale',
    [string]$MakePri = '',
    [string]$OutDir = '',
    [switch]$SkipExtract
)

# 从源码构建可直接使用的汉化安装包（dist\）：
#   1) 从官方原始 resources.pri 还原 .xbf / 图标 / Twemoji.ttf 到 build-src\tree
#   2) 用 node gen2.js 由 app.en.json + zh.named.json 生成 Resources.resw 与 priconfig2.xml
#   3) makepri new 生成 resources.pri，并组装脚本与松散资源到 OutDir
# 需要：Node.js、Windows SDK 的 makepri.exe、一份官方原始 resources.pri（约 404 KB）。

$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot

function Resolve-MakePri([string]$given) {
    if ($given) {
        if (-not (Test-Path -LiteralPath $given)) { throw "找不到 makepri.exe：$given" }
        return (Resolve-Path -LiteralPath $given).Path
    }
    $cmd = Get-Command makepri.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $roots = @(
        (Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\bin'),
        (Join-Path $env:ProgramFiles 'Windows Kits\10\bin')
    ) | Where-Object { $_ -and (Test-Path -LiteralPath $_) }
    foreach ($r in $roots) {
        $hit = Get-ChildItem -LiteralPath $r -Directory -ErrorAction SilentlyContinue |
            Sort-Object Name -Descending |
            ForEach-Object { Join-Path $_.FullName 'x64\makepri.exe' } |
            Where-Object { Test-Path -LiteralPath $_ } |
            Select-Object -First 1
        if ($hit) { return $hit }
    }
    throw '找不到 makepri.exe，请安装 Windows SDK 并通过 -MakePri 指定路径。'
}

if (-not (Get-Command node -ErrorAction SilentlyContinue)) { throw '找不到 node，请先安装 Node.js。' }
$makepri = Resolve-MakePri $MakePri
if (-not $OutDir) { $OutDir = Join-Path $here '..\dist' }
$OutDir = [IO.Path]::GetFullPath($OutDir)
$tree = Join-Path $here 'tree'

if (-not $SkipExtract) {
    if (-not $PriPath) { $PriPath = Join-Path $InstallDir 'resources.pri' }
    if (-not (Test-Path -LiteralPath $PriPath)) { throw "找不到官方原始 PRI：$PriPath，请通过 -PriPath 指定。" }
    $len = (Get-Item -LiteralPath $PriPath).Length
    if ($len -lt 100000) {
        throw "$PriPath 仅 $len 字节，看起来是已汉化的 PRI；请改用官方原始 resources.pri（约 404 KB），或用 -SkipExtract 复用已还原的 tree。"
    }
    & (Join-Path $here 'extract-official.ps1') -PriPath $PriPath -InstallDir $InstallDir -OutTree $tree -MakePri $makepri
}

if (-not (Test-Path -LiteralPath $tree)) { throw '缺少 build-src\tree，请先运行资源还原（不要使用 -SkipExtract）。' }

Push-Location $here
try {
    & node gen2.js zh.named.json default
    if ($LASTEXITCODE -ne 0) { throw 'gen2.js 执行失败' }
} finally {
    Pop-Location
}
Copy-Item -LiteralPath (Join-Path $here 'build\Resources.resw') -Destination (Join-Path $tree 'Resources.resw') -Force

New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
$priOut = Join-Path $OutDir 'resources.pri'
& $makepri new /pr $tree /cf (Join-Path $here 'priconfig2.xml') /of $priOut /in tsgui /o | Out-Null
if (-not (Test-Path -LiteralPath $priOut)) { throw 'makepri new 未生成 resources.pri' }

$filesOut = Join-Path $OutDir 'files'
New-Item -ItemType Directory -Path $filesOut -Force | Out-Null
Get-ChildItem -LiteralPath $tree -Force | Where-Object { $_.Name -ne 'Resources.resw' } | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination $filesOut -Recurse -Force
}

$pkg = Join-Path $here '..\package'
foreach ($f in @('apply.ps1', 'restore.ps1', 'patch-tsgui-dll.ps1', 'patch-ipn-exe.ps1', 'ipn-exe-strings.json', 'README.md')) {
    Copy-Item -LiteralPath (Join-Path $pkg $f) -Destination $OutDir -Force
}
foreach ($f in @('LICENSE', 'NOTICE.md')) {
    $p = Join-Path $here "..\$f"
    if (Test-Path -LiteralPath $p) { Copy-Item -LiteralPath $p -Destination $OutDir -Force }
}
& node (Join-Path $here 'addbom.js') $OutDir | Out-Null

$hash = (Get-FileHash -LiteralPath $priOut -Algorithm SHA256).Hash
$count = (Get-ChildItem -LiteralPath $filesOut -Recurse -File).Count
Write-Host "构建完成：$OutDir"
Write-Host "resources.pri：$((Get-Item -LiteralPath $priOut).Length) 字节，SHA256 $hash"
Write-Host "松散资源：$count 个文件"
