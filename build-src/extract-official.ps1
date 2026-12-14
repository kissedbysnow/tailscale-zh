param(
    [Parameter(Mandatory = $true)][string]$PriPath,
    [string]$InstallDir = 'C:\Soft\Tailscale',
    [string]$OutTree = (Join-Path $PSScriptRoot 'tree'),
    [string]$MakePri = ''
)

# 从官方原始 resources.pri 还原构建所需的松散资源：
#   - PRI 中以 EmbeddedData 形式内嵌的 .xbf / .ico / .svg
#   - 安装目录 Assets\Twemoji.ttf（官方 PRI 以 Path 方式引用）
# 还原结果写入 OutTree，保持与 priconfig2.xml 中 initialPath="tsgui\" 匹配的目录结构。
# 说明：仓库不提交这些 Tailscale 编译产物，由使用者在本地从自己的官方安装副本还原。

$ErrorActionPreference = 'Stop'

function Resolve-MakePri([string]$given) {
    if ($given) {
        if (-not (Test-Path -LiteralPath $given)) { throw "找不到 makepri.exe：$given" }
        return $given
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

if (-not (Test-Path -LiteralPath $PriPath)) { throw "找不到 PRI 文件：$PriPath" }
$pri = Get-Item -LiteralPath $PriPath
if ($pri.Length -lt 100000) {
    Write-Host "警告：$PriPath 仅 $($pri.Length) 字节，看起来像已汉化的 PRI；请改用官方原始 resources.pri（约 404 KB）。" -ForegroundColor Yellow
}

$makepri = Resolve-MakePri $MakePri
$dumpPath = Join-Path $PSScriptRoot 'pri.dump.xml'
& $makepri dump /if $PriPath /of $dumpPath /dt detailed /o | Out-Null
if (-not (Test-Path -LiteralPath $dumpPath)) { throw 'makepri dump 未生成 pri.dump.xml' }

$xml = New-Object System.Xml.XmlDocument
$xml.PreserveWhitespace = $false
$xml.LoadXml([IO.File]::ReadAllText($dumpPath, [Text.Encoding]::UTF8))

New-Item -ItemType Directory -Path $OutTree -Force | Out-Null

$prefix = 'ms-resource://tsgui/Files/'
$embedded = 0
$ttfCopied = $false

foreach ($nr in $xml.SelectNodes('//NamedResource')) {
    $cand = $nr.SelectSingleNode('Candidate')
    if (-not $cand) { continue }

    if ($cand.type -eq 'EmbeddedData') {
        $uri = [string]$nr.uri
        if (-not $uri.StartsWith($prefix, [StringComparison]::Ordinal)) { continue }
        $rel = $uri.Substring($prefix.Length).Replace('/', '\')
        if ($rel.Contains('..')) { throw "非法资源路径：$uri" }
        $b64 = $cand.SelectSingleNode('Base64Value').InnerText
        $b64 = $b64 -replace '\s', ''
        $bytes = [Convert]::FromBase64String($b64)
        $dest = Join-Path $OutTree $rel
        $dir = Split-Path -Parent $dest
        if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        [IO.File]::WriteAllBytes($dest, $bytes)
        $embedded++
        continue
    }

    if ($cand.type -eq 'Path' -and [string]$nr.name -eq 'Twemoji.ttf') {
        $val = [string]$cand.SelectSingleNode('Value').InnerText
        $dest = Join-Path $OutTree $val
        $src = Join-Path $InstallDir 'Assets\Twemoji.ttf'
        if (-not (Test-Path -LiteralPath $src)) {
            Write-Host "警告：$src 不存在，无法还原 Twemoji.ttf（可从官方安装目录的 Assets\ 复制）。" -ForegroundColor Yellow
            continue
        }
        $dir = Split-Path -Parent $dest
        if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        Copy-Item -LiteralPath $src -Destination $dest -Force
        $ttfCopied = $true
    }
}

Write-Host "已还原内嵌资源：$embedded 个文件"
Write-Host ("Twemoji.ttf：" + $(if ($ttfCopied) { '已从安装目录复制' } else { '未复制' }))
Write-Host "资源树目录：$OutTree"
