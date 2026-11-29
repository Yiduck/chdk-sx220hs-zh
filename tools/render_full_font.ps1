# render_full_font.ps1 -- 把 v4 字库里的真实字模渲染成 PNG，用于肉眼验收观感
#
# 用法（在仓库根目录）：
#   powershell -File tools\render_full_font.ps1 `
#       -Font fonts\Menu-ZHFull.rbf -Out docs\images\预览-全量字模.png
#   -Text "..." 可指定样本文本；-Scale 放大倍数（最近邻，保持像素阶梯）

param(
    [string]$Font  = 'dist\CHDK\FONTS\Menu-ZHFull.rbf',
    [string]$Out   = 'docs\images\预览-全量字模.png',
    [string[]]$Text = @(
        '保存RAW [关]    直方图模式 [线性]',
        '斑马线 [斑马1]  绘制时机 [拍摄]',
        '温度显示 [光学]  图片质量 [超精细]',
        '强制开关 [否]   半按快门 + 快捷键',
        '屏显 [关]  时钟 [普通]  秒 [完整]',
        '<ALT>快捷键   SET=脚本设置',
        '半按快门 + 对焦 ±1/3   温度 25°',
        'ABCDEFGHIJKLM abcdefghijklm 0123456789'
    ),
    [int]$Scale = 4,
    [int]$Pad   = 6
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$fontAbs = [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $Font))
$b = [System.IO.File]::ReadAllBytes($fontAbs)
$u32 = { param($o) [BitConverter]::ToUInt32($b, $o) }
$magic2 = & $u32 4
if ($magic2 -ne 4) { throw "不是 v4 字库（magic2=$magic2）" }

$cs = & $u32 72; $h = & $u32 80; $mw = & $u32 84
$cf = & $u32 88; $cl = & $u32 92; $cpOff = & $u32 96
$wOff = & $u32 100; $cOff = & $u32 104
$N = $cl - $cf + 1
$bpr = [int][math]::Ceiling($mw / 8.0)
$cellPx = $bpr * 8

function Find-Glyph([int]$cpv) {
    $lo = 0; $hi = $N - 1
    while ($lo -le $hi) {
        $mid = [int](($lo + $hi) / 2)
        $c = [BitConverter]::ToUInt16($b, $cpOff + $mid*2)
        if ($c -eq $cpv) { return $mid }
        if ($c -lt $cpv) { $lo = $mid + 1 } else { $hi = $mid - 1 }
    }
    return -1
}

# 计算画布尺寸
$widths = @()
foreach ($line in $Text) {
    $w = 0
    foreach ($ch in $line.ToCharArray()) {
        $idx = Find-Glyph ([int]$ch)
        $w += if ($idx -ge 0) { $b[$wOff + $idx] } else { $mw }
    }
    $widths += $w
}
$maxW = ($widths | Measure-Object -Maximum).Maximum
$imgW = [int]($maxW + $Pad*2)
$imgH = [int]($Text.Count * $h + $Pad*2)

$bmp = New-Object System.Drawing.Bitmap ([int]$imgW), ([int]$imgH)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::White)
$ink = [System.Drawing.Brushes]::Black
$bg  = [System.Drawing.Brushes]::White

$y = $Pad
foreach ($line in $Text) {
    $x = $Pad
    foreach ($ch in $line.ToCharArray()) {
        $cpv = [int]$ch
        $idx = Find-Glyph $cpv
        if ($idx -lt 0) { $x += $mw; continue }
        $adv = $b[$wOff + $idx]
        $go = $cOff + $idx*$cs
        for ($gy = 0; $gy -lt $h; $gy++) {
            for ($gx = 0; $gx -lt $adv; $gx++) {
                $bit = ($b[$go + $gy*$bpr + [int][math]::Floor($gx/8)] -shr ($gx % 8)) -band 1
                $g.FillRectangle($(if ($bit) { $ink } else { $bg }), $x+$gx, $y+$gy, 1, 1)
            }
        }
        $x += $adv
    }
    $y += $h
}
$g.Dispose()

$big = New-Object System.Drawing.Bitmap ([int]($imgW*$Scale)), ([int]($imgH*$Scale))
$gb = [System.Drawing.Graphics]::FromImage($big)
$gb.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$gb.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$gb.DrawImage($bmp, 0, 0, $big.Width, $big.Height)
$gb.Dispose()

$outAbs = [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $Out))
$dir = Split-Path -Parent $outAbs
if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
$big.Save($outAbs, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose(); $big.Dispose()
Write-Output ("渲染完成: {0}  ({1}x{2}, 放大 {3}x)" -f $Out, ($imgW*$Scale), ($imgH*$Scale), $Scale)
