param(
    [Parameter(Mandatory = $true)][string]$Path,
    [string]$Manifest = ''
)

# 背景：托盘悬浮提示（tooltip）、右键菜单及服务子菜单的文案硬编码在 Go 程序 tailscale-ipn.exe 中，
# 不在 resources.pri 或 tsgui.dll 里。本脚本按清单逐项校验原始字节后：
#   1) 等长或更短的译文原位改写，并同步更新所有 LEAQ 引用之后的长度立即数；
#   2) 更长的译文写入宿主字符串缩短后留下的尾部空闲字节，并改写所有 LEAQ 引用指向新地址；
#   3) 其余字节、文件大小、PE 结构与签名区均保持不变。
# 仅支持清单中的 Tailscale 1.106.5 tailscale-ipn.exe；版本或哈希不符时跳过且不写文件。

$ErrorActionPreference = 'Stop'

function Convert-HexBytes([string]$hex) {
    $hex = $hex.Trim()
    if ($hex.Length % 2 -ne 0) { throw "非法十六进制字节串：$hex" }
    $out = New-Object byte[] ($hex.Length / 2)
    for ($i = 0; $i -lt $out.Length; $i++) {
        $out[$i] = [Convert]::ToByte($hex.Substring($i * 2, 2), 16)
    }
    return ,$out
}

function Convert-Va([string]$s) {
    if (-not $s -or -not $s.StartsWith('0x')) { throw "非法地址：$s" }
    return [Convert]::ToInt64($s.Substring(2), 16)
}

function Test-SameBytes([byte[]]$buf, [int]$offset, [byte[]]$expected) {
    if ($offset -lt 0 -or ($offset + $expected.Length) -gt $buf.Length) { return $false }
    for ($i = 0; $i -lt $expected.Length; $i++) {
        if ($buf[$offset + $i] -ne $expected[$i]) { return $false }
    }
    return $true
}

function Get-BytesSha256([byte[]]$buf) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        return ([BitConverter]::ToString($sha.ComputeHash($buf))).Replace('-', '')
    } finally {
        $sha.Dispose()
    }
}

$script:problems = New-Object System.Collections.Generic.List[string]
function Add-Problem([string]$message) {
    if ($script:problems.Count -lt 12) { [void]$script:problems.Add($message) }
}

function Test-OriginalState([byte[]]$bytes, $entries) {
    $script:problems.Clear()
    foreach ($e in $entries) {
        $oldBytes = [Text.Encoding]::UTF8.GetBytes([string]$e.old)
        if ($oldBytes.Length -ne [int]$e.oldLen) { Add-Problem "清单原文字节数不一致：$($e.old)" }
        if (-not (Test-SameBytes $bytes ([int]$e.oldOff) $oldBytes)) {
            Add-Problem ("原字符串不匹配：'{0}' @ 0x{1:x}" -f $e.old, [int]$e.oldOff)
        }
        if (-not $e.relocated -and [int]$e.newOff -ne [int]$e.oldOff) {
            Add-Problem "非重定位条目的新位置与原位置不一致：$($e.new)"
        }
        $oldVa = Convert-Va ([string]$e.oldVa)
        foreach ($r in $e.refs) {
            $refOff = [int]$r.off
            $leaqPrefix = Convert-HexBytes ([string]$r.leaqPrefix)
            if (-not (Test-SameBytes $bytes $refOff $leaqPrefix)) {
                Add-Problem ("LEAQ 指令不匹配：'{0}' @ 0x{1:x}" -f $e.old, $refOff)
                continue
            }
            if ($refOff + 7 -gt $bytes.Length) {
                Add-Problem ("LEAQ 越界：'{0}' @ 0x{1:x}" -f $e.old, $refOff)
                continue
            }
            $refVa = Convert-Va ([string]$r.va)
            $target = $refVa + 7 + [BitConverter]::ToInt32($bytes, $refOff + 3)
            if ($target -ne $oldVa) {
                Add-Problem ("LEAQ 目标不匹配：'{0}' @ 0x{1:x}" -f $e.old, $refVa)
            }
            $lenPrefix = Convert-HexBytes ([string]$r.lenPrefix)
            if (-not (Test-SameBytes $bytes ([int]$r.lenInstrOff) $lenPrefix)) {
                Add-Problem ("长度指令前缀不匹配：'{0}' @ 0x{1:x}" -f $e.old, [int]$r.lenInstrOff)
            }
            if (([int]$r.lenOff + 4) -gt $bytes.Length) {
                Add-Problem ("长度字段越界：'{0}' @ 0x{1:x}" -f $e.old, [int]$r.lenOff)
                continue
            }
            $lenVal = [BitConverter]::ToUInt32($bytes, [int]$r.lenOff)
            if ($lenVal -ne [uint32][int]$e.oldLen) {
                Add-Problem ("长度字段不匹配：'{0}' @ 0x{1:x} = {2}" -f $e.old, [int]$r.lenOff, $lenVal)
            }
        }
    }
    return ($script:problems.Count -eq 0)
}

try {
    if (-not (Test-Path -LiteralPath $Path)) { throw "文件不存在：$Path" }
    if (-not $Manifest) { $Manifest = Join-Path $PSScriptRoot 'ipn-exe-strings.json' }
    if (-not (Test-Path -LiteralPath $Manifest)) { throw "找不到补丁清单：$Manifest" }

    $data = Get-Content -LiteralPath $Manifest -Raw -Encoding UTF8 | ConvertFrom-Json
    $entries = @($data.entries)
    if ($entries.Count -le 0) { throw "补丁清单为空：$Manifest" }

    $bytes = [IO.File]::ReadAllBytes($Path)
    if ($bytes.Length -ne [int64]$data.originalSize) {
        Write-Host ("跳过 tailscale-ipn.exe 汉化：文件大小不符（支持 {0} 字节，实际 {1} 字节），版本可能已变化。" -f $data.originalSize, $bytes.Length) -ForegroundColor Yellow
        exit 0
    }

    $sha = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToUpperInvariant()
    if ($data.patchedSha256 -and $sha -eq ([string]$data.patchedSha256).ToUpperInvariant()) {
        Write-Host 'tailscale-ipn.exe 已处于汉化状态，跳过。'
        exit 0
    }
    if ($sha -ne ([string]$data.originalSha256).ToUpperInvariant()) {
        Write-Host '跳过 tailscale-ipn.exe 汉化：文件 SHA256 既不是支持的原始版本，也不是已汉化版本（版本不符或已被其他程序修改），未写入任何内容。' -ForegroundColor Yellow
        Write-Host ("  原始：{0}" -f $data.originalSha256)
        Write-Host ("  汉化：{0}" -f $data.patchedSha256)
        Write-Host ("  实际：{0}" -f $sha)
        exit 0
    }

    if (-not (Test-OriginalState $bytes $entries)) {
        throw ("原始文件结构校验失败（清单与文件不匹配），未写入任何内容：`n  " + ($script:problems -join "`n  "))
    }

    $buf = [byte[]]$bytes.Clone()

    # 第一遍：原位改写非重定位条目并清零其缩短后的尾部；重定位条目清零旧位置。
    foreach ($e in $entries) {
        $newBytes = [Text.Encoding]::UTF8.GetBytes([string]$e.new)
        if ($newBytes.Length -ne [int]$e.newLen) { throw "清单译文字节数不一致：$($e.new)" }
        if ($e.relocated) {
            [Array]::Clear($buf, [int]$e.oldOff, [int]$e.oldLen)
        } else {
            [Array]::Copy($newBytes, 0, $buf, [int]$e.oldOff, $newBytes.Length)
            $tailStart = [int]$e.oldOff + $newBytes.Length
            $tailLen = [int]$e.oldLen - $newBytes.Length
            if ($tailLen -gt 0) { [Array]::Clear($buf, $tailStart, $tailLen) }
        }
    }

    # 第二遍：把超长译文写入宿主字符串尾部的空闲字节。
    foreach ($e in $entries) {
        if (-not $e.relocated) { continue }
        $newBytes = [Text.Encoding]::UTF8.GetBytes([string]$e.new)
        [Array]::Copy($newBytes, 0, $buf, [int]$e.newOff, $newBytes.Length)
    }

    # 第三遍：改写重定位条目的 LEAQ rel32，并更新所有引用的长度立即数。
    foreach ($e in $entries) {
        $newVa = Convert-Va ([string]$e.newVa)
        foreach ($r in $e.refs) {
            $refOff = [int]$r.off
            if ($e.relocated) {
                $refVa = Convert-Va ([string]$r.va)
                $rel = [int]($newVa - ($refVa + 7))
                $relBytes = [BitConverter]::GetBytes($rel)
                [Array]::Copy($relBytes, 0, $buf, $refOff + 3, 4)
            }
            $lenBytes = [BitConverter]::GetBytes([uint32][int]$e.newLen)
            [Array]::Copy($lenBytes, 0, $buf, [int]$r.lenOff, 4)
        }
    }

    $newSha = Get-BytesSha256 $buf
    if ($data.patchedSha256 -and $newSha -ne ([string]$data.patchedSha256).ToUpperInvariant()) {
        throw "补丁结果 SHA256 与清单不一致（得到 $newSha），已放弃写入。"
    }

    $dir = Split-Path -Parent $Path
    $tmp = Join-Path $dir ("tailscale-ipn.exe.patch-" + [Guid]::NewGuid().ToString('N') + '.tmp')
    try {
        [IO.File]::WriteAllBytes($tmp, $buf)
        [IO.File]::Copy($tmp, $Path, $true)
    } finally {
        if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }
    }

    $actualSha = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToUpperInvariant()
    if ($actualSha -ne $newSha) {
        try { [IO.File]::WriteAllBytes($Path, $bytes) } catch { }
        throw "写入后校验失败（期望 $newSha，实际 $actualSha），已尝试还原原始内容。"
    }

    $refCount = 0
    $relocCount = 0
    foreach ($e in $entries) {
        $refCount += @($e.refs).Count
        if ($e.relocated) { $relocCount++ }
    }
    Write-Host ("tailscale-ipn.exe 修补完成：{0} 条字符串、{1} 处引用（其中 {2} 条超长译文使用宿主字符串尾部空间）。" -f $entries.Count, $refCount, $relocCount) -ForegroundColor Green
    Write-Host ("SHA256：{0}" -f $actualSha)
    exit 0
} catch {
    Write-Host ("错误：" + $_.Exception.Message) -ForegroundColor Red
    exit 1
}
