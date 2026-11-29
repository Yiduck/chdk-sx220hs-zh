param(
    [string]$FontPath = 'fonts\ZH-Menu16.rbf',
    [string]$MapPath  = 'data\hand\map.tsv',
    [string]$OutPath  = 'tools\preview_zh.png',
    [int]$Scale = 2,
    [int]$BmpWidth = 460,
    [string[]]$ExtraLines = @()
)

Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'

$b = [System.IO.File]::ReadAllBytes((Resolve-Path $FontPath))
$charSize = [int][BitConverter]::ToUInt32($b, 72)
$height   = [int][BitConverter]::ToUInt32($b, 80)
$maxWidth = [int][BitConverter]::ToUInt32($b, 84)
$firstCh  = [int][BitConverter]::ToUInt32($b, 88)
$lastCh   = [int][BitConverter]::ToUInt32($b, 92)
$wOff     = [int][BitConverter]::ToUInt32($b, 100)
$dOff     = [int][BitConverter]::ToUInt32($b, 104)
$bpr      = [int][math]::Ceiling($maxWidth / 8.0)
Write-Output ("font: cs={0} h={1} bpr={2} first={3} last={4} cell={5}x{6}" -f $charSize, $height, $bpr, $firstCh, $lastCh, ($bpr * 8), $height)

# 与 build.ps1 完全相同的槽位分配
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
Write-Output ("vocab mapped: {0} chars" -f $slotOf.Count)

$samples = @(
    '主菜单', 'RAW参数', '屏显设置', '直方图', '斑马线', '脚本',
    '颜色设置', '其他', '调试', '恢复默认', '保存设置', '返回',
    '欠曝阈值', 'EV补偿', '强制光圈', '用户菜单', '确定  取消', 'Yes / No'
) + $ExtraLines

$lineH = [int]($height * $Scale + 6)
$bmpH = [int]($samples.Count * $lineH + 10)
$pv = New-Object System.Drawing.Bitmap ([int]$BmpWidth), $bmpH
$pg = [System.Drawing.Graphics]::FromImage($pv)
$pg.Clear([System.Drawing.Color]::FromArgb(20, 20, 20))
$brush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(240, 240, 240))

$ty = 3
foreach ($str in $samples) {
    $tx = 6
    foreach ($ch in $str.ToCharArray()) {
        $cp = [int][char]$ch
        $slot = -1
        if ($slotOf.Contains($ch)) { $slot = [int]$slotOf[$ch] }
        elseif ($cp -ge $firstCh -and $cp -le $lastCh) { $slot = $cp }
        if ($slot -lt 0) { $tx = [int]($tx + 6 * $Scale); continue }

        $idx = [int]($slot - $firstCh)
        $adv = [int]$b[$wOff + $idx]
        $gOff = [int]($dOff + $idx * $charSize)
        for ($y = 0; $y -lt $height; $y++) {
            for ($x = 0; $x -lt ($bpr * 8); $x++) {
                $bi = [int]($gOff + $y * $bpr + [int][math]::Floor($x / 8))
                if ((([int]$b[$bi] -shr ($x % 8)) -band 1) -eq 1) {
                    $pg.FillRectangle($brush, [int]($tx + $x * $Scale), [int]($ty + $y * $Scale), [int]$Scale, [int]$Scale)
                }
            }
        }
        $tx = [int]($tx + $adv * $Scale)
    }
    $ty = [int]($ty + $lineH)
}
$pg.Dispose()
$pv.Save((Join-Path (Get-Location) $OutPath), [System.Drawing.Imaging.ImageFormat]::Png)
$pv.Dispose()
Write-Output ("wrote {0}" -f $OutPath)
