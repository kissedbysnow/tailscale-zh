param(
    [Parameter(Mandatory = $true)][string]$Path,
    [string]$Text = '疑难解答'
)

# 背景：tsgui.dll 里有一张固定 48 字节步长的字符串表（12 字节头 + 最多 32 字节 UTF-16 字符串区），
# 其中 "Troubleshoot" 是左侧导航项文字的硬编码来源，无法通过 resources.pri 覆盖。
# 这里做等步长改写：替换长度字段与字符串内容，其余字节清零，不改变文件大小与任何偏移。

$ErrorActionPreference = 'Stop'

try {
    if (-not (Test-Path $Path)) { throw "文件不存在：$Path" }

    $bytes = [IO.File]::ReadAllBytes($Path)
    $chars = [Text.Encoding]::Unicode.GetString($bytes)
    $needle = 'Troubleshoot'

    # 表项头固定为：00 00 00 00 40 FE E1 80 01 00 00 00
    $header = [byte[]](0x00, 0x00, 0x00, 0x00, 0x40, 0xFE, 0xE1, 0x80, 0x01, 0x00, 0x00, 0x00)
    $newBytes = [Text.Encoding]::Unicode.GetBytes($Text)
    if ($newBytes.Length -gt 32) { throw "替换文本超过 32 字节上限：$($newBytes.Length) 字节" }

    $hits = New-Object System.Collections.Generic.List[int]
    $pos = 0
    while ($true) {
        $idx = $chars.IndexOf($needle, $pos, [StringComparison]::Ordinal)
        if ($idx -lt 0) { break }
        $hits.Add($idx * 2)
        $pos = $idx + $needle.Length
    }

    Write-Host "找到 $($hits.Count) 处 'Troubleshoot'"

    if ($hits.Count -eq 0) {
        Write-Host '未找到目标字符串（程序版本可能已变化），跳过 DLL 修补，导航项文字将保持英文。' -ForegroundColor Yellow
        exit 0
    }

    $patched = 0
    foreach ($at in $hits) {
        $lenAt = $at - 4
        if ($lenAt -lt 12) { continue }

        $len = [BitConverter]::ToUInt32($bytes, $lenAt)
        if ($len -ne 12) { Write-Host "  跳过 0x$($at.ToString('x'))：长度字段为 $len，非预期值"; continue }

        $hdrOk = $true
        for ($k = 0; $k -lt 12; $k++) {
            if ($bytes[$lenAt - 12 + $k] -ne $header[$k]) { $hdrOk = $false; break }
        }
        if (-not $hdrOk) { Write-Host "  跳过 0x$($at.ToString('x'))：表项头不匹配"; continue }

        $lenNew = [BitConverter]::GetBytes([uint32]$Text.Length)
        [Array]::Copy($lenNew, 0, $bytes, $lenAt, 4)
        for ($k = 0; $k -lt 32; $k++) { $bytes[$at + $k] = 0 }
        [Array]::Copy($newBytes, 0, $bytes, $at, $newBytes.Length)
        $patched++
        Write-Host "  已修补 0x$($at.ToString('x')) -> '$Text'"
    }

    if ($patched -gt 0) {
        [IO.File]::WriteAllBytes($Path, $bytes)
        Write-Host "DLL 修补完成（$patched 处）"
    } else {
        Write-Host '没有可修补的位置。' -ForegroundColor Yellow
    }
} catch {
    Write-Host ("错误：" + $_.Exception.Message) -ForegroundColor Red
    exit 1
}
