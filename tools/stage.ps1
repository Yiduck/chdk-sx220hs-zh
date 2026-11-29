# stage.ps1 -- 把 data\out 的 .lng 和 fonts\ 的 .rbf 组装成可以直接拷进 SD 卡的 dist\CHDK
#
# dist\CHDK 是**生成物**，不要手改；改源头（data\hand\*.tsv）后重跑 build.ps1 再跑本脚本。
#
# 用法（在仓库根目录）：
#   powershell -File tools\stage.ps1
#   powershell -File tools\stage.ps1 -Check      # 只校验，不写文件

param(
    [string]$Root    = '.',
    [switch]$Check
)
$ErrorActionPreference = 'Stop'

$rootAbs = [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $Root))
if (-not (Test-Path -LiteralPath $rootAbs)) { throw "找不到目录: $rootAbs" }

# 源 -> 目标（目标均为卡根目录的相对路径）
$items = @(
    @{ Src = 'data\out\chinese-full.lng';  Dst = 'CHDK\LANG\chinese-full.lng' }
)

$stageRoot = Join-Path $rootAbs 'dist'
$fail = 0
foreach ($it in $items) {
    $s = Join-Path $rootAbs $it.Src
    $d = Join-Path $stageRoot $it.Dst
    if (-not (Test-Path -LiteralPath $s)) { Write-Host "缺源文件: $($it.Src)" -ForegroundColor Red; $fail++; continue }

    if ($Check) {
        if (-not (Test-Path -LiteralPath $d)) { Write-Host "缺: $($it.Dst)" -ForegroundColor Red; $fail++; continue }
        $hs = (Get-FileHash -LiteralPath $s -Algorithm SHA256).Hash
        $hd = (Get-FileHash -LiteralPath $d -Algorithm SHA256).Hash
        if ($hs -eq $hd) { Write-Host "OK   $($it.Dst)" -ForegroundColor Green }
        else { Write-Host "过期 $($it.Dst)（与 $($it.Src) 不一致）" -ForegroundColor Yellow; $fail++ }
    }
    else {
        $dir = Split-Path -Parent $d
        if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        Copy-Item -LiteralPath $s -Destination $d -Force
        Write-Host "拷贝 $($it.Src) -> dist\$($it.Dst)"
    }
}

if ($Check) {
    if ($fail) { Write-Host "`n有 $fail 项不一致，跑一次不带 -Check 的 stage.ps1 即可刷新" -ForegroundColor Yellow; exit 1 }
    Write-Host "`ndist\CHDK 与源文件一致" -ForegroundColor Green
}
else {
    if ($fail) { Write-Host "`n有 $fail 项失败" -ForegroundColor Red; exit 1 }
    Write-Host "`ndist\CHDK 已刷新。把 dist\CHDK 整个文件夹合并到 SD 卡根目录的 CHDK 上即可。" -ForegroundColor Green
}
