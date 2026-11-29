param(
    [string]$FontPath = 'fonts\Menu-ZH20.rbf',
    [string]$MapPath = 'data\hand\map.tsv',
    [string]$OutPath = 'docs\images\预览-模拟菜单.png',
    [string]$Title = '主菜单',
    [string[]]$Items = @('增强拍摄', '视频参数', 'RAW参数', '边缘叠加', '直方图', '斑马线', '脚本', 'CHDK设置', '其他')
)

Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'

$b = [System.IO.File]::ReadAllBytes((Resolve-Path $FontPath))
$charSize = [int][BitConverter]::ToUInt32($b, 72)
$height = [int][BitConverter]::ToUInt32($b, 80)
$maxWidth = [int][BitConverter]::ToUInt32($b, 84)
$firstCh = [int][BitConverter]::ToUInt32($b, 88)
$lastCh = [int][BitConverter]::ToUInt32($b, 92)
$wOff = [int][BitConverter]::ToUInt32($b, 100)
$dOff = [int][BitConverter]::ToUInt32($b, 104)
$bpr = [int][math]::Ceiling($maxWidth / 8.0)

$rows = @()
foreach ($line in (Get-Content -Path $MapPath -Encoding utf8)) {
    if ($line -match '^\s*#' -or $line -match '^\s*$') { continue }
    $pp = $line -split "`t", 2
    if ($pp.Count -lt 2) { continue }
    $rows += [pscustomobject]@{ Id = [int]$pp[0].Trim(); Zh = $pp[1].Trim() }
}
$slotOf = [ordered]@{}
foreach ($r in $rows) {
    foreach ($c in $r.Zh.ToCharArray()) {
        if ([int][char]$c -lt 128) { continue }
        if (-not $slotOf.Contains($c)) { $slotOf[$c] = 0x80 + $slotOf.Count }
    }
}

function Get-Slot([char]$ch) {
    if ($slotOf.Contains($ch)) { return [int]$slotOf[$ch] }
    $cp = [int][char]$ch
    if ($cp -ge $firstCh -and $cp -le $lastCh) { return $cp }
    return -1
}

function Measure([string]$s) {
    $w = 0
    foreach ($ch in $s.ToCharArray()) {
        $sl = Get-Slot $ch
        if ($sl -lt 0) { $w += 8; continue }
        $w += [int]$b[$wOff + ($sl - $firstCh)]
    }
    return $w
}

$W = 480; $H = [int](48 + $Items.Count * 30 + 40)
$bmp = New-Object System.Drawing.Bitmap $W, $H
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(8, 12, 8))

$white = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(235, 235, 225))
$grey  = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(150, 150, 140))
$bar   = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(40, 60, 40))
$sel   = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(70, 100, 60))

function Draw-Text([string]$s, [int]$x, [int]$y, $brush) {
    $tx = $x
    foreach ($ch in $s.ToCharArray()) {
        $sl = Get-Slot $ch
        if ($sl -lt 0) { $tx += 8; continue }
        $idx = [int]($sl - $firstCh)
        $adv = [int]$b[$wOff + $idx]
        $gOff = [int]($dOff + $idx * $charSize)
        for ($yy = 0; $yy -lt $height; $yy++) {
            for ($xx = 0; $xx -lt ($bpr * 8); $xx++) {
                $bi = [int]($gOff + $yy * $bpr + [int][math]::Floor($xx / 8))
                if ((([int]$b[$bi] -shr ($xx % 8)) -band 1) -eq 1) {
                    $g.FillRectangle($brush, [int]($tx + $xx), [int]($y + $yy), 1, 1)
                }
            }
        }
        $tx += $adv
    }
}

# 标题栏
$g.FillRectangle($bar, 0, 0, $W, 30)
$title = $Title
Draw-Text $title 10 3 $white
$g.FillRectangle($white, 0, 30, $W, 1)

# 菜单项
$items = $Items
$selIndex = 3
$y = 40
for ($i = 0; $i -lt $items.Count; $i++) {
    if ($i -eq $selIndex) { $g.FillRectangle($sel, 4, ($y - 3), ($W - 8), ($height + 2)) }
    $br = if ($i -eq $selIndex) { $white } else { $grey }
    Draw-Text $items[$i] 16 $y $br
    $y += [int]($height + 6)
}

# 底部提示
Draw-Text 'SET=确定  MENU=返回' 10 ($H - 34) $grey

$g.Dispose()
$bmp.Save((Join-Path (Get-Location) $OutPath), [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Output ("wrote {0}" -f $OutPath)
