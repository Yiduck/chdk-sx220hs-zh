# build_chdk.ps1 -- 编译 CHDK 固件（Canon SX220HS / 101b）
#
# 这个脚本处理了四个坑，别绕过它直接 make：
#   1. 工具链不在系统 PATH 里（在 chdk-src\toolchain\ 下）
#   2. GNU make 的 sh -c 遇到含空格的路径会散架 → 自动用 subst 建个无空格盘符
#   3. make 还会把 $(MAKE) 设成自己的完整路径写进递归命令行 → make 本身也得从映射盘启动
#   4. GCC 11 需要 OPT_USE_GCC_EABI=1，否则报 arm-elf-gcc: No such file
#
# 用法（在仓库根目录）：
#   powershell -File tools\build_chdk.ps1
#   powershell -File tools\build_chdk.ps1 -Clean
#
# 产物：
#   chdk-src\CHDK-master\loader\sx220hs\main.bin    ← 打 PS.FI2 用的就是这个
#   chdk-src\CHDK-master\bin\DISKBOOT.BIN           ← 已经 dancingbits 编码，不能拿去打 PS.FI2
#   日志：chdk-src\logs\build-latest.log（成功后另存一份带时间戳的）

param(
    [string]$SrcDir     = 'chdk-src\CHDK-master',
    [string]$Target     = 'fir',
    [string]$Platform   = 'sx220hs',
    [string]$PlatformSub= '101b',
    [string]$DriveLetter= 'P',
    [switch]$Clean
)
$ErrorActionPreference = 'Stop'

$ws = (Get-Location).Path

# ---------- 定位工具（兼容新旧布局）----------
function Find-ToolchainBin([string]$root) {
    $patterns = @(
        (Join-Path $root 'chdk-src\toolchain\*\bin\arm-none-eabi-gcc.exe'),
        (Join-Path $root 'toolchain\*\bin\arm-none-eabi-gcc.exe'),
        (Join-Path $root 'chdk-src\toolchain\bin\arm-none-eabi-gcc.exe'),
        (Join-Path $root 'toolchain\bin\arm-none-eabi-gcc.exe')
    )
    foreach ($p in $patterns) {
        $f = Get-ChildItem -Path $p -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($f) { return (Split-Path -Parent $f.FullName) }
    }
    return $null
}
function Find-MakeDir([string]$root) {
    foreach ($p in @(
        (Join-Path $root 'chdk-src\.tools\make\usr\bin\make.exe'),
        (Join-Path $root '.tools\make\usr\bin\make.exe'),
        (Join-Path $root 'chdk-src\.tools\make\bin\make.exe'),
        (Join-Path $root '.tools\make\bin\make.exe')
    )) {
        if (Test-Path -LiteralPath $p) { return (Split-Path -Parent $p) }
    }
    return $null
}

$toolchain = Find-ToolchainBin $ws
if (-not $toolchain) { throw '找不到 arm-none-eabi 工具链（chdk-src\toolchain\gcc-arm-*\bin）' }
$makeDir = Find-MakeDir $ws
if (-not $makeDir)   { throw '找不到 make.exe（chdk-src\.tools\make\usr\bin）' }

$shDir = $null
foreach ($p in @('D:\msys64\usr\bin', (Join-Path $ws 'chdk-src\.tools\msys\usr\bin'))) {
    if (Test-Path (Join-Path $p 'sh.exe')) { $shDir = $p; break }
}
if (-not $shDir) { throw '找不到 sh.exe（需要 MSYS2 的 usr\bin）' }

$env:PATH = "$toolchain;$makeDir;$shDir;$env:PATH"

Write-Host '== 工具链 ==' -ForegroundColor Cyan
Write-Host ("  gcc  {0}" -f (& (Join-Path $toolchain 'arm-none-eabi-gcc.exe') -dumpversion))
Write-Host ("  make {0}" -f ((& (Join-Path $makeDir 'make.exe') --version) | Select-Object -First 1))
Write-Host ("  sh   {0}" -f (& (Join-Path $shDir 'sh.exe') -c 'echo ok'))

# ---------- 处理含空格路径 ----------
$srcAbs = [System.IO.Path]::GetFullPath((Join-Path $ws $SrcDir))
if (-not (Test-Path -LiteralPath $srcAbs)) { throw "找不到源码目录: $srcAbs" }

$substExe = Join-Path $env:SystemRoot 'System32\subst.exe'
if ($ws -match '\s') {
    $drive = $DriveLetter.TrimEnd(':') + ':'
    $lines = & $substExe 2>$null
    $mapped = $null
    foreach ($l in $lines) {
        if ($l -match ('^' + [regex]::Escape($drive) + '\\:\s*=>\s*(.+)$')) { $mapped = $Matches[1].Trim(); break }
    }
    if ($mapped -and ($mapped.TrimEnd('\') -eq $ws.TrimEnd('\'))) {
        Write-Host ("  复用已有映射 {0} -> {1}" -f $drive, $mapped)
    }
    elseif ($mapped) {
        throw "盘符 $drive 已被占用（指向 $mapped），换一个 -DriveLetter"
    }
    else {
        & $substExe $drive $ws | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "subst $drive 失败（可能需要管理员权限？）" }
        Write-Host ("  建立映射 {0} -> {1}（路径含空格，make 需要）" -f $drive, $ws)
    }
    # make 的 $(MAKE) 会把自身路径写进递归命令行，必须走无空格路径启动
    if ($makeDir.StartsWith($ws)) { $makeDir = $drive + $makeDir.Substring($ws.Length) }
    $rel = $srcAbs.Substring($ws.Length).TrimStart('\')
    $buildDir = "$drive\$rel"
} else {
    $buildDir = $srcAbs
}

Write-Host ("`n== make PLATFORM={0} PLATFORMSUB={1} {2} ==" -f $Platform, $PlatformSub, $Target) -ForegroundColor Cyan
Write-Host ("  目录 {0}" -f $buildDir)

# platform 子目录会往 $(bin)/caminfo.txt 写东西，新树里 bin 还没被 firsub 建出来，先补上
New-Item -ItemType Directory -Force -Path (Join-Path $srcAbs 'bin') | Out-Null

$logDir = Join-Path $ws 'chdk-src\logs'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$logFile = Join-Path $logDir 'build-latest.log'
$makeExe = Join-Path $makeDir 'make.exe'

Push-Location $buildDir
# MSYS 的 sh 优先用 PWD 环境变量定位工作目录；父进程留下的是含空格的 D:\ 路径，
# 不覆盖就会在空格处切断（报 /d/A: ... binary operator expected）
$env:PWD = $buildDir
try {
    if ($Clean) {
        Write-Host '  make clean ...'
        & $makeExe clean 2>&1 | Select-Object -Last 3
    }
    # 原生命令的 stderr 在 PS 5.1 会被当成错误记录，EAP=Stop 下会直接中断；
    # 而且 make 会调 svnversion（本机没有），必然往 stderr 写一行。这里临时放宽。
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $sw = [Diagnostics.Stopwatch]::StartNew()
        & $makeExe "PLATFORM=$Platform" "PLATFORMSUB=$PlatformSub" 'OPT_USE_GCC_EABI=1' $Target 2>&1 |
            Out-File -FilePath $logFile -Encoding utf8
        $code = $LASTEXITCODE
        $sw.Stop()
    } finally {
        $ErrorActionPreference = $prevEap
    }
    Get-Content -LiteralPath $logFile -Tail 20
} finally {
    Pop-Location
}

Write-Host ''
Write-Host ("== 退出码 {0}，用时 {1:N0} 秒 ==" -f $code, $sw.Elapsed.TotalSeconds) `
    -ForegroundColor $(if ($code -eq 0) { 'Green' } else { 'Red' })

if ($code -eq 0) {
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    Copy-Item $logFile (Join-Path $logDir "build-$stamp.log") -Force
    $mainBin = Join-Path $srcAbs 'loader\sx220hs\main.bin'
    $disk    = Join-Path $srcAbs 'bin\DISKBOOT.BIN'
    if (Test-Path $mainBin) { Write-Host ("  打包用: {0} ({1} 字节)" -f $mainBin, (Get-Item $mainBin).Length) -ForegroundColor Green }
    if (Test-Path $disk)    { Write-Host ("  卡引导: {0} ({1} 字节)  ← 已编码，不要用来打 PS.FI2" -f $disk, (Get-Item $disk).Length) }
    Write-Host ''
    Write-Host '下一步：powershell -File tools\make_psfi2.ps1 -InputFile <main.bin> -Output <PS.FI2>' -ForegroundColor Green
}
exit $code
