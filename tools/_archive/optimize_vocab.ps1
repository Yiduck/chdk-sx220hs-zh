param(
    [string]$CandidatesPath = 'data\hand\candidates.tsv',
    [string]$OutMapPath = 'data\hand\map.tsv',
    [int]$Budget = 128,
    [int]$Restarts = 400,
    [string]$Profile = 'a',
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

# Pack B（拍摄参数专包）专用权重：覆盖 Get-Weight 主表
$weightB = @{
    238=200; 242=195; 243=195; 244=185; 245=185; 249=180; 250=180; 251=180;
    247=170; 240=160; 241=160; 255=150; 257=155; 256=145; 264=155; 265=130;
    13=170; 14=165; 17=150; 18=145; 19=145; 16=140; 206=150; 424=150; 425=130; 427=125; 358=120;
    321=170; 323=165; 324=160; 325=150; 326=150; 327=145; 328=145; 329=145;
    233=175; 235=170; 236=150; 237=165; 395=130;
    50=180; 52=185; 7=185; 49=170; 68=40; 67=150;
    28=140; 86=130; 87=125; 88=125; 90=130; 91=120; 92=120;
    3=160; 20=150; 21=145; 23=140; 24=135; 36=150; 39=140; 40=140; 45=140; 47=130; 48=135;
    96=110; 97=105; 98=100; 99=100; 100=100; 101=105;
    137=185; 138=175; 139=175; 140=180; 69=40; 71=45; 76=45; 77=45; 78=45; 80=40
}

$cands = @()
foreach ($line in (Get-Content -Path $CandidatesPath -Encoding utf8)) {
    if ($line -match '^\s*#' -or $line -match '^\s*$') { continue }
    $p = $line -split "`t", 2
    if ($p.Count -lt 2) { continue }
    $c = [pscustomobject]@{ Id = [int]$p[0].Trim(); Zh = $p[1].Trim() }
    $c | Add-Member -NotePropertyName Weight -NotePropertyValue 0
    $c | Add-Member -NotePropertyName Chars -NotePropertyValue @()
    $cands += $c
}

function Get-Weight([int]$id) {
    if ($Profile -eq 'b' -and $weightB.ContainsKey($id)) { return $weightB[$id] }
    $table = @{
        1=200; 2=190; 4=185; 5=185; 6=185; 233=190; 238=195; 370=180; 557=200; 8=175; 12=170;
        3=165; 7=165; 9=150; 10=150; 11=150; 137=160; 138=150; 139=150; 140=155;
        20=140; 33=120; 36=130; 50=145; 51=120; 52=145; 53=130;
        68=135; 71=105; 299=140; 301=135; 340=150; 352=140;
        242=155; 243=155; 249=125; 250=125; 251=125;
        235=130; 237=125; 236=110; 21=125; 22=115; 23=115; 30=120; 32=105; 39=120; 40=120;
        45=115; 47=100; 72=90; 69=80; 70=80; 76=75; 77=70; 78=70; 80=65; 85=70;
        200=80; 203=75; 312=75; 313=70; 396=70; 401=60; 451=65; 455=65; 459=70; 461=55; 473=90;
        25=130; 210=130; 41=120; 73=110; 16=105; 17=105; 18=100; 19=100; 14=115; 15=100;
        24=110; 26=110; 27=110; 28=105; 31=105; 35=100; 37=115; 38=110; 42=105; 43=95;
        46=95; 48=100; 54=100; 55=100; 57=95; 58=95; 60=100; 61=100; 62=100; 63=100; 64=100;
        67=150; 92=90; 206=90; 219=100; 222=95; 223=95; 224=95; 240=100; 241=100;
        244=100; 245=95; 246=80; 247=95; 255=90; 256=85; 257=90; 264=100; 272=95;
        280=85; 281=85; 282=85; 284=85; 290=85; 311=95; 321=95; 323=90; 324=95; 327=85; 329=85;
        334=80; 342=115; 360=80; 362=75; 365=80; 367=75; 372=80; 375=80; 382=85;
        395=70; 424=90; 427=75
    }
    if ($table.ContainsKey($id)) { return $table[$id] }
    if ($id -le 12) { return 140 }
    if ($id -le 111) { return 100 }
    if ($id -le 200) { return 85 }
    if ($id -le 400) { return 60 }
    if ($id -le 500) { return 40 }
    return 30
}

foreach ($c in $cands) {
    $c.Weight = Get-Weight $c.Id
    $u = @()
    foreach ($ch in $c.Zh.ToCharArray()) { if ([int][char]$ch -ge 128 -and ($u -notcontains $ch)) { $u += $ch } }
    $c.Chars = $u
}

function Measure-Set([int[]]$ids) {
    $v = @()
    foreach ($id in $ids) {
        $c = $cands | Where-Object { $_.Id -eq $id }
        foreach ($ch in $c.Chars) { if ($v -notcontains $ch) { $v += $ch } }
    }
    return $v
}

function Fill-Greedy([int[]]$ids) {
    $sel = @($ids)
    $vocab = @(Measure-Set $sel)
    while ($true) {
        $best = $null; $bestScore = 0
        foreach ($c in $cands) {
            if ($sel -contains $c.Id) { continue }
            $newChars = @($c.Chars | Where-Object { $vocab -notcontains $_ })
            if (($vocab.Count + $newChars.Count) -gt $Budget) { continue }
            $score = $c.Weight / [math]::Max(1, $newChars.Count)
            if ($score -gt $bestScore) { $bestScore = $score; $best = $c }
        }
        if ($null -eq $best) { break }
        $sel += $best.Id
        foreach ($ch in $best.Chars) { if ($vocab -notcontains $ch) { $vocab += $ch } }
    }
    return $sel
}

if ($Profile -eq 'b') { $forced = @(1,2,4,5,6,8,12,233,238,370,557,7,50,52) }
else { $forced = @(1,2,4,5,6,8,12,233,238,370,557) }
$best = Fill-Greedy $forced
$bestWeight = 0
foreach ($id in $best) { $bestWeight += ($cands | Where-Object { $_.Id -eq $id }).Weight }
Write-Output ("初始贪心: {0} 条, 权重 {1}, 汉字 {2}" -f $best.Count, $bestWeight, @(Measure-Set $best).Count)

$rand = New-Object System.Random 20261128
for ($iter = 0; $iter -lt $Restarts; $iter++) {
    $seed = @($forced)
    $nonForced = @($best | Where-Object { $forced -notcontains $_ })
    if ($nonForced.Count -gt 1) {
        $drop = $rand.Next(1, [math]::Min(6, $nonForced.Count))
        $seed = @($forced) + @($nonForced | Sort-Object { $rand.Next() } | Select-Object -Skip $drop)
    }
    $cand = Fill-Greedy $seed
    $w = 0
    foreach ($id in $cand) { $w += ($cands | Where-Object { $_.Id -eq $id }).Weight }
    if ($w -gt $bestWeight -or ($w -eq $bestWeight -and $cand.Count -gt $best.Count)) {
        $best = $cand; $bestWeight = $w
    }
}

$best = $best | Sort-Object
$vocab = @(Measure-Set $best)
Write-Output ("局部搜索后: {0} 条, 权重 {1}, 汉字 {2}/{3}" -f $best.Count, $bestWeight, $vocab.Count, $Budget)

$skipped = $cands | Where-Object { $best -notcontains $_.Id } | Sort-Object { - $_.Weight }
Write-Output ""
Write-Output "== 未入选 =="
foreach ($s in $skipped) { Write-Output ("  {0,4} w={1,3} 需{2}字  {3}" -f $s.Id, $s.Weight, $s.Chars.Count, $s.Zh) }

Write-Output ""
Write-Output ("== 已用 {0} 字 ==" -f $vocab.Count)
Write-Output ($vocab -join '')

if (-not $DryRun) {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('# CHDK 设置菜单汉化词表（由 optimize_vocab.ps1 生成，勿手改后忘记重跑 build.ps1）')
    [void]$sb.AppendLine('# 格式: <lng id><TAB><中文译文>')
    [void]$sb.AppendLine('# 约束: 不同汉字总数 <= 128（字体槽位 0x80-0xFF）')
    [void]$sb.AppendLine('# 未列出的 id 保持英文原文，功能不受影响。')
    foreach ($id in $best) {
        $c = $cands | Where-Object { $_.Id -eq $id }
        [void]$sb.AppendLine("$($c.Id)`t$($c.Zh)")
    }
    [System.IO.File]::WriteAllText((Join-Path (Get-Location) $OutMapPath), $sb.ToString(), (New-Object System.Text.UTF8Encoding($false)))
    Write-Output ("写出 {0}: {1} 条" -f $OutMapPath, $best.Count)
}
