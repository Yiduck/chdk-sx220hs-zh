param(
    [string]$FontPath,
    [string]$OutPath,
    [int]$Scale = 3,
    [string]$Mode = 'A'   # A = row-major MSB-first; B = LSB-first; C = column-major
)

Add-Type -AssemblyName System.Drawing

$b = [System.IO.File]::ReadAllBytes($FontPath)
$u32 = { param($o) [BitConverter]::ToUInt32($b, $o) }
$charSize = & $u32 72
$height   = & $u32 80
$maxWidth = & $u32 84
$bpr      = [int][math]::Ceiling($maxWidth / 8.0)
$first    = & $u32 88
$last     = & $u32 92
$wOff     = & $u32 100
$dOff     = & $u32 104
$count    = $last - $first + 1
$name     = [System.Text.Encoding]::ASCII.GetString($b[8..39]).TrimEnd([char]0)

Write-Output "font=$name size=$($b.Length) charSize=$charSize h=$height maxW=$maxWidth bpr=$bpr first=$first last=$last count=$count"
Write-Output "sanity: $dOff + $count*$charSize = $($dOff + $count*$charSize) (file $($b.Length))"

$cols = 16
$cellW = $bpr * 8
$cellH = $height
$rows = [int][math]::Ceiling($count / $cols)
$pad = 2
$W = $cols * ($cellW * $Scale + $pad) + $pad
$H = $rows * ($cellH * $Scale + $pad) + $pad

$bmp = New-Object System.Drawing.Bitmap $W, $H
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::White)
$ink = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::Black)

for ($i = 0; $i -lt $count; $i++) {
    $gx = $i % $cols; $gy = [math]::Floor($i / $cols)
    $ox = [int]($pad + $gx * ($cellW * $Scale + $pad))
    $oy = [int]($pad + $gy * ($cellH * $Scale + $pad))
    $off = $dOff + $i * $charSize
    for ($y = 0; $y -lt $cellH; $y++) {
        for ($x = 0; $x -lt $cellW; $x++) {
            $on = $false
            if ($Mode -eq 'C') {
                # column-major: column x, bytes y/8, bit y%8
                $byteIdx = $off + $x * [int][math]::Ceiling($cellH / 8.0) + [int][math]::Floor($y / 8)
                if ($byteIdx -lt $b.Length) { $on = (($b[$byteIdx] -shr ($y % 8)) -band 1) -eq 1 }
            } else {
                $byteIdx = $off + $y * $bpr + [int][math]::Floor($x / 8)
                if ($byteIdx -lt $b.Length) {
                    $bit = $x % 8
                    if ($Mode -eq 'A') { $on = (($b[$byteIdx] -shr (7 - $bit)) -band 1) -eq 1 }
                    else { $on = (($b[$byteIdx] -shr $bit) -band 1) -eq 1 }
                }
            }
            if ($on) { $g.FillRectangle($ink, $ox + $x * $Scale, $oy + $y * $Scale, $Scale, $Scale) }
        }
    }
}

$g.Dispose()
$bmp.Save($OutPath, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Output "wrote $OutPath ($W x $H)"
