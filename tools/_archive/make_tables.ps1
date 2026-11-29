param(
    [string]$MapPath  = 'data\hand\map.tsv',
    [string]$LngIn    = 'assets\english.lng',
    [string]$MappedTsv = 'data\extract\strings-mapped.tsv',
    [string]$VocabTsv  = 'data\extract\vocab.tsv'
)

$ErrorActionPreference = 'Stop'
$lat = [System.Text.Encoding]::GetEncoding(28591)

$rows = @()
foreach ($line in (Get-Content -Path $MapPath -Encoding utf8)) {
    if ($line -match '^\s*#' -or $line -match '^\s*$') { continue }
    $p = $line -split "`t", 2
    if ($p.Count -lt 2) { continue }
    $rows += [pscustomobject]@{ Id = [int]$p[0].Trim(); Zh = $p[1].Trim() }
}

$slotOf = [ordered]@{}
foreach ($r in $rows) {
    foreach ($c in $r.Zh.ToCharArray()) {
        if ([int][char]$c -lt 128) { continue }
        if (-not $slotOf.Contains($c)) { $slotOf[$c] = 0x80 + $slotOf.Count }
    }
}

# 英文原文
$srcText = $lat.GetString([System.IO.File]::ReadAllBytes((Resolve-Path $LngIn)))
$en = @{}
foreach ($line in ($srcText -split "`r?`n")) {
    if ($line -notmatch '^\s*(\d+)\s+"(.*)"\s*(//.*)?$') { continue }
    $en[[int]$Matches[1]] = $Matches[2]
}

$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine("id`t英文原文`t中文(已汉化)`t字节序列")
foreach ($r in $rows) {
    if (-not $en.ContainsKey($r.Id)) { Write-Output ("WARN 源文件无此 id: {0}" -f $r.Id); continue }
    $hex = ''
    foreach ($c in $r.Zh.ToCharArray()) {
        if ([int][char]$c -lt 128) { $hex += ('{0:x2} ' -f [int][char]$c) }
        else { $hex += ('{0:x2} ' -f $slotOf[$c]) }
    }
    [void]$sb.AppendLine(("{0}`t{1}`t{2}`t{3}" -f $r.Id, $en[$r.Id], $r.Zh, $hex.TrimEnd()))
}
[System.IO.File]::WriteAllText((Join-Path (Get-Location) $MappedTsv), $sb.ToString(), (New-Object System.Text.UTF8Encoding($false)))
Write-Output ("写出 {0}: {1} 行" -f $MappedTsv, $rows.Count)

$sb2 = New-Object System.Text.StringBuilder
[void]$sb2.AppendLine("汉字`t槽位`t十六进制`t使用次数")
$used = @{}
foreach ($r in $rows) { foreach ($c in $r.Zh.ToCharArray()) { if ([int][char]$c -ge 128) { if (-not $used.ContainsKey($c)) { $used[$c] = 0 }; $used[$c]++ } } }
$i = 0
foreach ($c in $slotOf.Keys) {
    $i++
    [void]$sb2.AppendLine(("{0}`t{1}`t0x{2:x2}`t{3}" -f $c, $i, $slotOf[$c], $used[$c]))
}
[System.IO.File]::WriteAllText((Join-Path (Get-Location) $VocabTsv), $sb2.ToString(), (New-Object System.Text.UTF8Encoding($false)))
Write-Output ("写出 {0}: {1} 个汉字" -f $VocabTsv, $slotOf.Count)
