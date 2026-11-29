param(
    [string]$Template = 'assets\Tahoma20b.rbf',
    [string]$MapPath  = 'data\hand\map.tsv',
    [string]$FontOut  = 'fonts\Menu-ZH20.rbf',
    [string]$LngIn    = 'assets\english.lng',
    [string]$LngOut   = 'data\out\chinese.lng',
    [string]$FontLabel = '',          # 写进 .lng 注释里的字库名，默认取 FontOut 的文件名
    [string]$FaceName = 'SimHei',
    [int]$GlyphPx = 20,
    [int]$Advance = 20
)

Add-Type -AssemblyName System.Drawing

$ErrorActionPreference = 'Stop'
$FirstHanziSlot = 0x80
if (-not $FontLabel) { $FontLabel = Split-Path -Leaf $FontOut }

# ---------- 词表 ----------
$rows = @()
foreach ($line in (Get-Content -Path $MapPath -Encoding utf8)) {
    if ($line -match '^\s*#' -or $line -match '^\s*$') { continue }
    $p = $line -split "`t", 2
    if ($p.Count -lt 2) { continue }
    $rows += [pscustomobject]@{ Id = [int]$p[0].Trim(); Zh = $p[1].Trim() }
}

# 槽位分配：按首次出现顺序，从 0x80 开始
$slotOf = [ordered]@{}
foreach ($r in $rows) {
    foreach ($c in $r.Zh.ToCharArray()) {
        if ([int][char]$c -lt 128) { continue }
        if (-not $slotOf.Contains($c)) { $slotOf[$c] = $FirstHanziSlot + $slotOf.Count }
    }
}
if ($slotOf.Count -gt (0x100 - $FirstHanziSlot)) {
    throw "词表超出字体槽位：$($slotOf.Count) > $((0x100 - $FirstHanziSlot))"
}
Write-Output ("词表: {0} 条, 汉字 {1} 个, 槽位 0x80-0x{2:x2}" -f $rows.Count, $slotOf.Count, (0x80 + $slotOf.Count - 1))

# ---------- 模板解析 ----------
$tb = [System.IO.File]::ReadAllBytes((Resolve-Path $Template))
$u32 = { param($o) [BitConverter]::ToUInt32($tb, $o) }
$charSize = & $u32 72
$height   = & $u32 80
$maxWidth = & $u32 84
$firstCh  = & $u32 88
$lastCh   = & $u32 92
$wOff     = & $u32 100
$dOff     = & $u32 104
$bpr      = [int][math]::Ceiling($maxWidth / 8.0)
if ($bpr * $height -ne $charSize) { throw "模板几何不自洽: bpr=$bpr h=$height cs=$charSize" }
$count = $lastCh - $firstCh + 1
if ($dOff + $count * $charSize -ne $tb.Length) { throw "模板长度不自洽" }
Write-Output ("模板: {0}  cell={1}x{2} bpr={3} charSize={4} 槽位={5}" -f (Split-Path $Template -Leaf), ($bpr*8), $height, $bpr, $charSize, $count)

# ---------- 汉字栅格化 ----------
$fam  = New-Object System.Drawing.FontFamily($FaceName)
$font = New-Object System.Drawing.Font($fam, [single]$GlyphPx, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)

function Get-HanziBitmap([char]$ch) {
    $bmp = New-Object System.Drawing.Bitmap 48, 48
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.Clear([System.Drawing.Color]::White)
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::SingleBitPerPixelGridFit
    $sf = [System.Drawing.StringFormat]::GenericTypographic
    $g.DrawString([string]$ch, $font, [System.Drawing.Brushes]::Black, 4, 4, $sf)
    $g.Dispose()

    $minx = 999; $maxx = -1; $miny = 999; $maxy = -1
    for ($y = 0; $y -lt 48; $y++) {
        for ($x = 0; $x -lt 48; $x++) {
            if ($bmp.GetPixel($x, $y).R -lt 128) {
                if ($x -lt $minx) { $minx = $x }; if ($x -gt $maxx) { $maxx = $x }
                if ($y -lt $miny) { $miny = $y }; if ($y -gt $maxy) { $maxy = $y }
            }
        }
    }
    if ($maxx -lt 0) { $bmp.Dispose(); return @{ W = 0; H = 0; Bits = (New-Object 'bool[]' 1) } }

    $w = $maxx - $minx + 1; $h = $maxy - $miny + 1
    # 扁平存储：index = y * w + x（PS 5.1 下二维数组不可靠）
    $bits = New-Object 'bool[]' ($w * $h)
    for ($y = 0; $y -lt $h; $y++) {
        for ($x = 0; $x -lt $w; $x++) {
            $bits[$y * $w + $x] = ($bmp.GetPixel($minx + $x, $miny + $y).R -lt 128)
        }
    }
    $bmp.Dispose()
    return @{ W = $w; H = $h; Bits = $bits }
}

# ---------- 组装新字体 ----------
$new = New-Object 'byte[]' $tb.Length
[Array]::Copy($tb, $new, $tb.Length)

# 名字字段
$nameBytes = [System.Text.Encoding]::ASCII.GetBytes('ZH-Menu20 SimHei')
[Array]::Clear($new, 8, 32)
[Array]::Copy($nameBytes, 0, $new, 8, [math]::Min(32, $nameBytes.Length))

$stats = @()
foreach ($c in $slotOf.Keys) {
    $slot = $slotOf[$c]
    $bm = Get-HanziBitmap ([char]$c)
    if ($bm.W -eq 0) { Write-Output ("WARN 空字形: {0}" -f $c); continue }

    $w = $bm.W; $hgt = $bm.H
    if ($w -gt ($bpr * 8)) { $w = $bpr * 8 }
    if ($hgt -gt $height) {
        Write-Output ("WARN 过高裁切: {0} h={1}" -f $c, $hgt)
        $hgt = $height
    }
    # 底部对齐到基线行（拉丁大写占 rows 6..20，基线 20）
    $baseRow = 20
    $y0 = $baseRow - $hgt + 1
    if ($y0 -lt 0) { $y0 = 0 }
    $x0 = 0

    $gOff = $dOff + ($slot - $firstCh) * $charSize
    [Array]::Clear($new, $gOff, $charSize)
    $ink = 0
    for ($y = 0; $y -lt $hgt; $y++) {
        for ($x = 0; $x -lt $w; $x++) {
            if ($bm.Bits[$y * $w + $x]) {
                $col = $x0 + $x
                $row = $y0 + $y
                if ($col -ge ($bpr * 8) -or $row -ge $height) { continue }
                $bi = $gOff + $row * $bpr + [int][math]::Floor($col / 8)
                $new[$bi] = [byte]([int]$new[$bi] -bor (1 -shl ($col % 8)))
                $ink++
            }
        }
    }
    if ($ink -eq 0) { Write-Output ("WARN 零墨迹: {0}" -f $c) }
    $new[$wOff + ($slot - $firstCh)] = [byte]$Advance
    $stats += [pscustomobject]@{ Char = $c; Slot = ('0x{0:x2}' -f $slot); W = $w; H = $hgt }
}

New-Item -ItemType Directory -Force -Path (Split-Path $FontOut) | Out-Null
[System.IO.File]::WriteAllBytes((Join-Path (Get-Location) $FontOut), $new)
Write-Output ("字体已写出: {0} ({1} 字节, 覆盖 {2} 槽)" -f $FontOut, $new.Length, $stats.Count)

# ---------- 语言文件 ----------
$latin1 = [System.Text.Encoding]::GetEncoding(28591)
$srcText = $latin1.GetString([System.IO.File]::ReadAllBytes((Resolve-Path $LngIn)))
$map = @{}
foreach ($r in $rows) { $map[$r.Id] = $r.Zh }

$out = New-Object System.Collections.Generic.List[byte]
function Add-Bytes([byte[]]$bs) { foreach ($x in $bs) { $out.Add($x) } }
function Add-Text([string]$s) { Add-Bytes $latin1.GetBytes($s) }

Add-Text ("// CHDK language file - simplified Chinese (mapped font " + $FontLabel + ")`n")
Add-Text ("// Chinese text needs CHDK/FONTS/" + $FontLabel + " (hanzi mapped to slots 0x80-0xFE)`n`n")

$used = 0; $kept = 0; $missing = 0
foreach ($line in ($srcText -split "`r?`n")) {
    if ($line -notmatch '^\s*(\d+)\s+"(.*)"\s*(//.*)?$') { continue }
    $id = [int]$Matches[1]; $en = $Matches[2]; $tail = $Matches[3]
    if ($null -eq $tail) { $tail = '' }
    if ($map.ContainsKey($id)) {
        $zh = $map[$id]
        $sb = New-Object System.Text.StringBuilder
        foreach ($c in $zh.ToCharArray()) {
            if ([int][char]$c -lt 128) { [void]$sb.Append($c) }
            else {
                $slot = $slotOf[$c]
                if ($null -eq $slot) { Write-Output ("ERR 无槽位: {0}" -f $c) }
                [void]$sb.Append([char]$slot)
            }
        }
        Add-Text ("{0,4} `"{1}`"`n" -f $id, $sb.ToString())
        $used++
    } else {
        Add-Text ("{0,4} `"{1}`"{2}`n" -f $id, $en, $tail)
        $kept++
    }
}
foreach ($r in $rows) { }
$bytes = $out.ToArray()
[System.IO.File]::WriteAllBytes((Join-Path (Get-Location) $LngOut), $bytes)
Write-Output ("语言文件已写出: {0} ({1} 字节)  中文 {2} 条 / 英文保留 {3} 条" -f $LngOut, $bytes.Length, $used, $kept)

Write-Output 'build done'
