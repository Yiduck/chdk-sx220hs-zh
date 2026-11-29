# build_full_font.ps1 -- 生成 CHDK RBF v4 全量字库（ASCII + 全部汉化用字）
#
# v4 与 v3 的区别（配合 lib/font/rbf_font.c 的 RBF_HDR_MAGIC2_V4）：
#   magic2 = 4，charFirst = 0，charLast = 字形数-1
#   _unknown4 = 码点表文件偏移（每字形 uint16 LE，按码点升序，供二分查找）
#   wTable 仍为每字形 1 字节，但按【字形索引】排列，不再按字符码
#   _wmapAddr / _cmapAddr 语义不变
#
# 文件布局：
#   0     .. 115     头（116 字节）
#   116   ..          宽度表  N 字节
#   116+N ..          码点表  2N 字节（uint16 LE，升序）
#   ...   ..          位图    N*charSize 字节，行内 LSB-first
#
# 用法（在仓库根目录）：
#   powershell -File tools\build_full_font.ps1
#   powershell -File tools\build_full_font.ps1 -GlyphPx 16 -Height 20 -CellWidth 16

param(
    [string]$LngPath   = 'data\hand\chinese-full.lng',
    [string]$OutFont   = 'dist\CHDK\FONTS\Menu-ZHFull.rbf',
    [string]$FaceName  = 'SimHei',
    [string]$Template  = 'assets\Tahoma20b.rbf',
    [int[]]$SpecialCp  = @(0x95, 0xB0, 0xB1),   # 菜单/OSD 用的单字节记号：实心点、度、正负
    [bool]$TemplateAscii = $true,   # ASCII 也从模板搬（Tahoma Bold，观感与原版一致）
    [string]$TextHint = 'AntiAlias',   # AntiAlias 才有真正抗锯齿（GridFit 变体其实是单色）
    [int]$Threshold = 150,           # 灰度阈值：越高笔画越粗（150 为重排版定稿值）
    [switch]$Dilate,                 # 1px 膨胀（不推荐：细笔画会变十字、看起来有重影，改用 -Threshold）
    [int]$GlyphPx      = 20,      # 字身像素
    [int]$Height       = 24,      # 单元格高（= 行高）
    [int]$CellWidth    = 20,      # 汉字步进宽度（同时决定 bpr）
    [int]$Baseline     = 19,      # 基线所在行
    [string]$ExtraText = '',        # 额外要收进字库的文字（源码里硬编码的中文）
    [switch]$AllAscii             # 默认已包含 0x20-0x7E
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$bpr = [int][math]::Ceiling($CellWidth / 8.0)
$cellPx = $bpr * 8
$charSize = $bpr * $Height

# ---------------------------------------------------------------- 读语言文件
$lngAbs = [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $LngPath))
$bytes = [System.IO.File]::ReadAllBytes($lngAbs)
$txt = [System.Text.Encoding]::UTF8.GetString($bytes)

# 解析 <id> "text"，并反转义（与 lib/lang/lang.c 的行为一致）
$cpSet = New-Object System.Collections.Generic.HashSet[int]
$entryCount = 0
foreach ($m in [regex]::Matches($txt, '(?m)^\s*(\d+)\s+"((?:[^"\\]|\\.)*)"')) {
    $entryCount++
    $s = $m.Groups[2].Value
    $i = 0
    while ($i -lt $s.Length) {
        $c = $s[$i]
        if ($c -eq '\' -and ($i + 1) -lt $s.Length) {
            $n = $s[$i + 1]
            $v = if ($n -eq 'n') { 10 } elseif ($n -eq 't') { 9 } else { [int]$n }
            if ($v -ge 0x20) { [void]$cpSet.Add($v) }
            $i += 2
        } else {
            $v = [int]$c
            if ($v -ge 0x20) { [void]$cpSet.Add($v) }
            $i++
        }
    }
}
Write-Output ("语言文件: {0} 条, 用到 {1} 个码点" -f $entryCount, $cpSet.Count)

# 补齐可打印 ASCII（英文回退文本、数字、单位都要用）
foreach ($v in (0x20..0x7E)) { [void]$cpSet.Add($v) }
# 源码里硬编码的中文（枚举显示值等）
foreach ($ch in $ExtraText.ToCharArray()) { if ([int]$ch -ge 0x20) { [void]$cpSet.Add([int]$ch) } }
# 补齐菜单/OSD 用的单字节记号（源码里以 "\x95"、"\xb1"、"\xb0" 形式出现）
foreach ($v in $SpecialCp) { [void]$cpSet.Add($v) }

$cps = @($cpSet | Sort-Object)
$N = $cps.Count
if ($N -gt 1024) { throw "字形数 $N 超过上限 1024" }
Write-Output ("字形数: {0}  (bpr={1}, cellPx={2}, height={3}, charSize={4})" -f $N, $bpr, $cellPx, $Height, $charSize)

# ---------------------------------------------------------------- 栅格化
$fam  = New-Object System.Drawing.FontFamily($FaceName)
$font = New-Object System.Drawing.Font($fam, [single]$GlyphPx, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$sf   = [System.Drawing.StringFormat]::GenericTypographic
$CanvasW = 64; $CanvasH = 64

function Get-Ink([int]$cp) {
    $bmp = New-Object System.Drawing.Bitmap $CanvasW, $CanvasH
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.Clear([System.Drawing.Color]::White)
    $g.TextRenderingHint = [System.Enum]::Parse([System.Drawing.Text.TextRenderingHint], $TextHint)
    $g.DrawString([string][char]$cp, $font, [System.Drawing.Brushes]::Black, 8, 8, $sf)
    $g.Dispose()

    $minx = 9999; $maxx = -1; $miny = 9999; $maxy = -1
    for ($y = 0; $y -lt $CanvasH; $y++) {
        for ($x = 0; $x -lt $CanvasW; $x++) {
            if ($bmp.GetPixel($x, $y).R -lt $Threshold) {
                if ($x -lt $minx) { $minx = $x }; if ($x -gt $maxx) { $maxx = $x }
                if ($y -lt $miny) { $miny = $y }; if ($y -gt $maxy) { $maxy = $y }
            }
        }
    }
    if ($maxx -lt 0) { $bmp.Dispose(); return $null }

    $w = $maxx - $minx + 1; $h = $maxy - $miny + 1
    $bits = New-Object 'bool[]' ($w * $h)
    for ($y = 0; $y -lt $h; $y++) {
        for ($x = 0; $x -lt $w; $x++) {
            $bits[$y * $w + $x] = ($bmp.GetPixel($minx + $x, $miny + $y).R -lt $Threshold)
        }
    }
    $bmp.Dispose()
    return @{ W = $w; H = $h; Bits = $bits; MinY = $miny; MaxY = $maxy }
}

# 字模膨胀 1px（4 邻域）：让 20px 的汉字笔画更厚实、更接近相机原厂 UI 字体
function Expand-Ink($ink) {
    $nw = $ink.W + 2; $nh = $ink.H + 2
    $nb = New-Object 'bool[]' ($nw * $nh)
    for ($y = 0; $y -lt $ink.H; $y++) {
        for ($x = 0; $x -lt $ink.W; $x++) {
            if (-not $ink.Bits[$y*$ink.W + $x]) { continue }
            $cx = $x + 1; $cy = $y + 1
            $nb[$cy*$nw + $cx] = $true
            $nb[($cy-1)*$nw + $cx] = $true
            $nb[($cy+1)*$nw + $cx] = $true
            $nb[$cy*$nw + ($cx-1)] = $true
            $nb[$cy*$nw + ($cx+1)] = $true
        }
    }
    return @{ W = $nw; H = $nh; Bits = $nb; MinY = ($ink.MinY - 1); MaxY = ($ink.MaxY + 1) }
}
# 用 'H' 定基线：它的墨迹底边就是基线
$ref = Get-Ink ([int][char]'H')
if (-not $ref) { throw "无法渲染参考字形 'H'" }
$refBaseline = $ref.MaxY
Write-Output ("基线参考: 'H' 墨迹底边 = 画布第 {0} 行 -> 输出基线 {1}" -f $refBaseline, $Baseline)

# ---------------------------------------------------------------- 组装
$wMapOff  = 116
$cpMapOff = $wMapOff + $N
$dataOff  = $cpMapOff + $N * 2
$total    = $dataOff + $N * $charSize
$out = New-Object 'byte[]' $total

# 头
$hw = { param($o, $v) [BitConverter]::GetBytes([uint32]$v).CopyTo($out, $o) }
& $hw 0  0x0DF00EE0          # magic1
& $hw 4  4                   # magic2 = v4
$nameBytes = [System.Text.Encoding]::ASCII.GetBytes('ZH-Full SimHei')
[Array]::Clear($out, 8, 64)
[Array]::Copy($nameBytes, 0, $out, 8, [math]::Min(64, $nameBytes.Length))
& $hw 72 $charSize           # charSize
& $hw 76 $GlyphPx            # points
& $hw 80 $Height             # height
& $hw 84 $CellWidth          # maxWidth
& $hw 88 0                   # charFirst = 0
& $hw 92 ($N - 1)            # charLast  = N-1
& $hw 96 $cpMapOff           # _unknown4 = 码点表偏移
& $hw 100 $wMapOff           # _wmapAddr
& $hw 104 $dataOff           # _cmapAddr
& $hw 108 0                  # descent
& $hw 112 $Height            # intline

# 码点表
for ($i = 0; $i -lt $N; $i++) {
    $b2 = [BitConverter]::GetBytes([uint16]$cps[$i])
    $out[$cpMapOff + $i*2]     = $b2[0]
    $out[$cpMapOff + $i*2 + 1] = $b2[1]
}

# ---------------------------------------------------------------- 从模板字库搬运特殊符号
# 实心点(0x95)/度(0xB0)/正负(0xB1) 在 Tahoma20b 里已有现成字形，
# 直接搬比重新栅格化更保真，步进宽度也和源码里 len_bool 的假定一致。
$specialInk = @{}
$tplPath = Join-Path (Get-Location) $Template
if ((Test-Path -LiteralPath $tplPath) -and $SpecialCp.Count -gt 0) {
    $tb = [System.IO.File]::ReadAllBytes($tplPath)
    $tu = { param($o) [BitConverter]::ToUInt32($tb, $o) }
    $tCs = & $tu 72; $tH = & $tu 80; $tMw = & $tu 84; $tCf = & $tu 88; $tCl = & $tu 92
    $tWo = & $tu 100; $tCo = & $tu 104
    $tBpr = [int][math]::Ceiling($tMw / 8.0)
    if ($tH -eq $Height) {
        $copyCps = New-Object System.Collections.Generic.List[int]
        if ($TemplateAscii) { foreach ($v in (0x20..0x7E)) { $copyCps.Add($v) } }
        foreach ($v in $SpecialCp) { if (-not $copyCps.Contains($v)) { $copyCps.Add($v) } }
        foreach ($cp in $copyCps) {
            if ($cp -lt $tCf -or $cp -gt $tCl) { continue }
            $ti = $cp - $tCf
            $tg = $tCo + $ti * $tCs
            $minx = 9999; $maxx = -1; $miny = 9999; $maxy = -1
            for ($y = 0; $y -lt $Height; $y++) {
                for ($x = 0; $x -lt ($tBpr*8); $x++) {
                    if ((($tb[$tg + $y*$tBpr + [int][math]::Floor($x/8)] -shr ($x % 8)) -band 1)) {
                        if ($x -lt $minx) { $minx = $x }; if ($x -gt $maxx) { $maxx = $x }
                        if ($y -lt $miny) { $miny = $y }; if ($y -gt $maxy) { $maxy = $y }
                    }
                }
            }
            if ($maxx -lt 0) { continue }
            $spW = $maxx - $minx + 1; $spH = $maxy - $miny + 1
            $bits = New-Object 'bool[]' ($spW * $spH)
            for ($y = 0; $y -lt $spH; $y++) {
                for ($x = 0; $x -lt $spW; $x++) {
                    $bits[$y*$spW + $x] = ((($tb[$tg + ($miny+$y)*$tBpr + [int][math]::Floor(($minx+$x)/8)] -shr (($minx+$x) % 8)) -band 1) -ne 0)
                }
            }
            $specialInk[$cp] = @{ W = $spW; H = $spH; Bits = $bits; Row0 = $miny; Advance = $tb[$tWo + $ti] }
        }
    }
    Write-Output ("模板 {0}: 搬运特殊符号 {1} 个 ({2})" -f (Split-Path $Template -Leaf), $specialInk.Count, (($specialInk.Keys | Sort-Object | ForEach-Object { '0x{0:X2}' -f $_ }) -join ' '))
} else {
    Write-Output "模板不可用，特殊符号将走栅格化"
}

# 逐字形栅格化
$advanceOverride = @{ 0x20 = [int][math]::Round($GlyphPx * 0.3) }   # 空格
$empty = 0; $clipped = 0
for ($i = 0; $i -lt $N; $i++) {
    $cp = $cps[$i]

    # 特殊符号：直接按模板原位置拷贝（两边同为 24px 高、同一基线）
    if ($specialInk.ContainsKey($cp)) {
        $s0 = $specialInk[$cp]
        $gOff = $dataOff + $i * $charSize
        for ($y = 0; $y -lt $s0.H; $y++) {
            $row = $s0.Row0 + $y
            if ($row -lt 0 -or $row -ge $Height) { continue }
            for ($x = 0; $x -lt $s0.W; $x++) {
                if (-not $s0.Bits[$y * $s0.W + $x]) { continue }
                if ($x -ge $cellPx) { continue }
                $bi = $gOff + $row * $bpr + [int][math]::Floor($x / 8)
                $out[$bi] = [byte]([int]$out[$bi] -bor (1 -shl ($x % 8)))
            }
        }
        $out[$wMapOff + $i] = [byte]$s0.Advance
        continue
    }

    $ink = Get-Ink $cp
    if ($Dilate -and $ink) { $ink = Expand-Ink $ink }
    if (-not $ink) { $empty++; $out[$wMapOff + $i] = [byte]([int][math]::Round($GlyphPx/2)); continue }

    # 垂直位置：保持相对基线的偏移，让 g/y 这类下伸字母落到基线下方
    $row0 = $Baseline + ($ink.MinY - $refBaseline)
    $col0 = 0
    if ($row0 -lt 0) { $clipped++; $row0 = 0 }
    if (($row0 + $ink.H) -gt $Height) { $clipped++; }

    $gOff = $dataOff + $i * $charSize
    for ($y = 0; $y -lt $ink.H; $y++) {
        $row = $row0 + $y
        if ($row -lt 0 -or $row -ge $Height) { continue }
        for ($x = 0; $x -lt $ink.W; $x++) {
            if (-not $ink.Bits[$y * $ink.W + $x]) { continue }
            $col = $col0 + $x
            if ($col -ge $cellPx) { continue }
            $bi = $gOff + $row * $bpr + [int][math]::Floor($col / 8)
            $out[$bi] = [byte]([int]$out[$bi] -bor (1 -shl ($col % 8)))
        }
    }

    # 步进宽度：空格固定；CJK/全角占满；其余按墨迹宽度 + 1
    if ($advanceOverride.ContainsKey($cp)) {
        $adv = $advanceOverride[$cp]
    } elseif ($cp -ge 0x2E80) {
        $adv = $CellWidth
    } else {
        $adv = $ink.W + 1
        if ($adv -lt 3) { $adv = 3 }
        if ($adv -gt $cellPx) { $adv = $cellPx }
    }
    $out[$wMapOff + $i] = [byte]$adv
}

$dir = Split-Path -Parent ([System.IO.Path]::GetFullPath((Join-Path (Get-Location) $OutFont)))
if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
[System.IO.File]::WriteAllBytes((Join-Path (Get-Location) $OutFont), $out)

Write-Output ''
Write-Output ("字体已写出: {0}" -f $OutFont)
Write-Output ("  大小 {0:N0} 字节  (头 116 + 宽度 {1} + 码点 {2} + 位图 {3})" -f $total, $N, ($N*2), ($N*$charSize))
Write-Output ("  字形 {0} 个，空字形 {1} 个，超出单元格 {2} 处" -f $N, $empty, $clipped)
$cjk = @($cps | Where-Object { $_ -ge 0x2E80 }).Count
Write-Output ("  其中 CJK/全角 {0} 个，其余 {1} 个" -f $cjk, ($N - $cjk))
