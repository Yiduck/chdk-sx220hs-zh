param([string]$MapPath = 'data\hand\map.tsv')

$rows = @()
foreach ($line in (Get-Content -Path $MapPath -Encoding utf8)) {
    if ($line -match '^\s*#' -or $line -match '^\s*$') { continue }
    $p = $line -split "`t", 2
    if ($p.Count -lt 2) { Write-Output "BAD LINE: $line"; continue }
    $rows += [pscustomobject]@{ Id = [int]$p[0].Trim(); Zh = $p[1].Trim() }
}

$chars = [ordered]@{}
foreach ($r in $rows) {
    foreach ($c in $r.Zh.ToCharArray()) {
        if ([int][char]$c -lt 128) { continue }
        if (-not $chars.Contains($c)) { $chars[$c] = 0 }
        $chars[$c]++
    }
}

Write-Output ("strings = {0}" -f $rows.Count)
Write-Output ("unique non-ascii glyphs = {0}  (font slots available 0x80-0xFF = 128)" -f $chars.Count)
if ($chars.Count -gt 128) { Write-Output ("OVER BY {0}" -f ($chars.Count - 128)) }

$sorted = $chars.Keys | Sort-Object { -$chars[$_] }, { [int][char]$_ }
Write-Output ''
$i = 0
$line = ''
foreach ($c in $sorted) {
    $i++
    $line += ("{0}{1}({2}) " -f $c, $i, $chars[$c])
    if ($i % 16 -eq 0) { Write-Output $line; $line = '' }
}
if ($line) { Write-Output $line }
