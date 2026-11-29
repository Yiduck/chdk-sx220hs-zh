param(
    [string]$ReviewPath = 'data\extract\review.tsv',
    [string]$LngPath = 'data\hand\chinese-full.lng',
    [string]$OutLngPath = 'data\out\chinese-full.lng',
    [string]$OutAppendix = 'docs\02-附录-全部条目对照表.md',
    [string]$OutGlossary = 'docs\04-词汇对照.md'
)

$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)

$rows = @()
foreach ($line in (Get-Content -Path $ReviewPath -Encoding utf8)) {
    if ($line -match '^\s*$') { continue }
    $p = $line -split "`t"
    if ($p.Count -lt 3) { continue }
    $rows += [pscustomobject]@{ Id = [int]$p[0]; En = $p[1]; Zh = $p[2] }
}

# 译文取自当前语言文件（真源）；"机上"列看该条是否在发布版里（发布版剔除 140 条）
function Load-Lng([string]$path) {
    $m = @{}
    if (-not (Test-Path $path)) { return $m }
    foreach ($line in (Get-Content -Path $path -Encoding utf8)) {
        if ($line -match '^\s*(\d+)\s+"(.*)"\s*(//.*)?$') { $m[[int]$Matches[1]] = $Matches[2] }
    }
    return $m
}
$ZhLng  = Load-Lng $LngPath
$OutLng = Load-Lng $OutLngPath

# 菜单项 vs 对话框：含格式化符/换行/过长的是对话框或提示
function Is-Menu($r) { return ($r.En -notmatch '%|\\n' -and $r.En.Length -le 42) }

$menus = $rows | Where-Object { Is-Menu $_ } | Sort-Object Id
$dialogs = $rows | Where-Object { -not (Is-Menu $_) } | Sort-Object Id

# 已汉化项显示"机上实际看到的中文"，未汉化项显示参考译名
foreach ($r in $rows) {
    if ($ZhLng.ContainsKey($r.Id)) { $r | Add-Member -NotePropertyName Shown -NotePropertyValue $ZhLng[$r.Id] -Force }
    else { $r | Add-Member -NotePropertyName Shown -NotePropertyValue $r.Zh -Force }
    $onCam = if ($OutLng.ContainsKey($r.Id)) { '✓' } else { '' }
    $r | Add-Member -NotePropertyName OnCam -NotePropertyValue $onCam -Force
}

$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('# 附录：CHDK 1.6.1 全部语言条目对照表')
[void]$sb.AppendLine('')
[void]$sb.AppendLine(('共 {0} 条：菜单项 {1} 条、对话框/提示文本 {2} 条。' -f $rows.Count, $menus.Count, $dialogs.Count))
[void]$sb.AppendLine('')
[void]$sb.AppendLine('列说明：**机上** = 相机上是否显示中文（`✓` 显示中文；空 = 保持英文，因为该项走内置 8×16 排版）。**中文** 列是译文。')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('## 一、菜单项')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('| id | 英文（机上显示） | 中文 | 机上 |')
[void]$sb.AppendLine('|---:|---|---|:-:|')
foreach ($r in $menus) {
    $en = $r.En.Replace('|', '\|')
    $zh = $r.Shown.Replace('|', '\|')
    [void]$sb.AppendLine(('| {0} | {1} | {2} | {3} |' -f $r.Id, $en, $zh, $r.OnCam))
}
[void]$sb.AppendLine('')
[void]$sb.AppendLine('## 二、对话框、提示与格式串')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('| id | 英文（机上显示） | 中文 | 机上 |')
[void]$sb.AppendLine('|---:|---|---|:-:|')
foreach ($r in $dialogs) {
    $en = $r.En.Replace('|', '\|').Replace('\n', ' ⏎ ')
    $zh = $r.Shown.Replace('|', '\|').Replace('\n', ' ⏎ ')
    [void]$sb.AppendLine(('| {0} | {1} | {2} | {3} |' -f $r.Id, $en, $zh, $r.OnCam))
}

[System.IO.File]::WriteAllText((Join-Path (Get-Location) $OutAppendix), $sb.ToString(), $utf8)
Write-Output ("写出 {0}: {1} 行（菜单 {2} / 对话 {3}）" -f $OutAppendix, $sb.ToString().Split("`n").Count, $menus.Count, $dialogs.Count)

# ---- 术语表 ----
$terms = @(
    @('Override', '强制', '覆盖相机的自动判定，强制使用指定值'),
    @('Bracketing', '包围（曝光）', '连拍多张不同参数，供后期合成/挑选'),
    @('Zebra', '斑马线', '用斜纹标出过曝/欠曝区域的屏显提示'),
    @('Histogram', '直方图', '曝光分布图'),
    @('OSD', '屏显', '叠在取景画面上的信息层'),
    @('DOF / Depth of Field', '景深', '清晰范围'),
    @('Hyperfocal', '超焦距', '对焦在此时，从一半距离到无穷远都清晰'),
    @('ND filter', '减光镜', '降低进光量，长曝或大光圈时用'),
    @('Edge overlay', '边缘叠加', '把上一张的边缘叠在取景上，接片用'),
    @('Dark frame subtraction', '暗帧减除', '长曝后拍一张全黑帧做减法降噪'),
    @('Bad pixel', '坏点', '传感器上恒定亮点，RAW 里可校正'),
    @('RAW develop', 'RAW 显影', '机内把 RAW 转成 JPEG'),
    @('Intervalometer', '间隔拍摄', '定时连拍'),
    @('Firmware', '固件', ''),
    @('Build', '构建', ''),
    @('CFG', '配置文件', 'CHDK 把设置存在 CHDK.CFG'),
    @('ALT mode', 'ALT 模式', 'CHDK 接管按键的状态'),
    @('Autostart', '自动启动', '开机直接进拍摄模式'),
    @('Codepage', '代码页', '单字节字符集编码'),
    @('RBF', 'RBF 字体', 'CHDK 的点阵字体格式'),
    @('Module', '模块', 'CHDK 的动态加载功能块（.flt）')
)
$gs = New-Object System.Text.StringBuilder
[void]$gs.AppendLine('# 词汇对照表')
[void]$gs.AppendLine('')
[void]$gs.AppendLine('这份汉化包统一使用的译名。改词表时请沿用，避免同义词混用导致菜单跳字。')
[void]$gs.AppendLine('')
[void]$gs.AppendLine('| 英文 | 中文 | 说明 |')
[void]$gs.AppendLine('|---|---|---|')
foreach ($t in ($terms | Sort-Object { $_[0] })) {
    [void]$gs.AppendLine(('| {0} | {1} | {2} |' -f $t[0], $t[1], $t[2]))
}
[System.IO.File]::WriteAllText((Join-Path (Get-Location) $OutGlossary), $gs.ToString(), $utf8)
Write-Output ("写出 {0}: {1} 个术语" -f $OutGlossary, $terms.Count)
