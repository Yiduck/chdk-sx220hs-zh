# make_release.ps1 -- 打"解压到卡根目录即用"的完整包（GitHub Release 附件）
#
# = 原版 CHDK 发行包（sx220hs 101b）完整内容
#   + 我们的 PS.FI2（带 UTF-8 渲染引擎）
#   + 字库 / 语言文件 / 两个模块
#   + README-zh.txt
#
# 用法（在仓库根目录）：
#   powershell -File tools\make_release.ps1
#   powershell -File tools\make_release.ps1 -Version 1.1 -BasePackage '..\CHDK\sx220hs-101b-1.6.1-6355-full'
#
# -BasePackage 指向原版 CHDK 发行包目录（里面有 PS.FI2 与 CHDK\）。
# 它不入库（2 MB 第三方内容），需要自己从 CHDK 官方下载解压。

param(
    [string]$Version     = '1.0',
    [string]$OutDir      = 'release',
    [string]$BasePackage = '..\CHDK\sx220hs-101b-1.6.1-6355-full'
)
$ErrorActionPreference = 'Stop'

$root = (Get-Location).Path
function Abs([string]$p) { [System.IO.Path]::GetFullPath((Join-Path $root $p)) }

# ---------- 原版包检查 ----------
$baseAbs = Abs $BasePackage
if (-not (Test-Path -LiteralPath $baseAbs)) {
    Write-Host '找不到原版 CHDK 发行包。' -ForegroundColor Yellow
    Write-Host ("  期望位置: {0}" -f $baseAbs)
    Write-Host '  请从 CHDK 官方下载 sx220hs 101b 1.6.1 发行包并解压，' -ForegroundColor Yellow
    Write-Host '  然后用 -BasePackage <目录> 指定它。' -ForegroundColor Yellow
    throw '缺少原版发行包'
}
foreach ($must in @('PS.FI2', 'CHDK')) {
    if (-not (Test-Path -LiteralPath (Join-Path $baseAbs $must))) {
        throw ("原版包里缺少 {0}，目录不对: {1}" -f $must, $baseAbs)
    }
}

# ---------- 我们的覆盖文件 ----------
$need = [ordered]@{
    'PS.FI2'                     = 'dist\firmware\cn-1.6.1\PS.FI2'
    'CHDK\FONTS\Menu-ZHFull.rbf' = 'dist\CHDK\FONTS\Menu-ZHFull.rbf'
    'CHDK\LANG\chinese-full.lng' = 'dist\CHDK\LANG\chinese-full.lng'
    'CHDK\MODULES\fselect.flt'   = 'dist\CHDK\MODULES\fselect.flt'
    'CHDK\MODULES\_osd_le.flt'   = 'dist\CHDK\MODULES\_osd_le.flt'
}
$missing = @()
foreach ($k in $need.Keys) { if (-not (Test-Path -LiteralPath (Abs $need[$k]))) { $missing += $need[$k] } }
if ($missing.Count -gt 0) {
    Write-Host '缺少生成产物，先跑生成链：' -ForegroundColor Yellow
    $missing | ForEach-Object { Write-Host "  - $_" -ForegroundColor Yellow }
    Write-Host '  powershell -File tools\make_lng_release.ps1'
    Write-Host '  powershell -File tools\build_full_font.ps1'
    Write-Host '  powershell -File tools\stage.ps1'
    throw '发布包未能生成'
}

# ---------- 组装：先整包拷原版，再用我们的覆盖 ----------
$tmp = Join-Path $env:TEMP ('chdk-release-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $tmp | Out-Null
try {
    # 逐个子项复制（-LiteralPath 下 '*' 不是通配符）
    Get-ChildItem -LiteralPath $baseAbs -Force | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination $tmp -Recurse -Force
    }

    foreach ($k in $need.Keys) {
        $dst = Join-Path $tmp $k
        $dir = Split-Path -Parent $dst
        if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        Copy-Item -LiteralPath (Abs $need[$k]) -Destination $dst -Force
    }

    $readme = @"
CHDK 简体中文汉化 · Canon PowerShot SX220 HS / 固件 101b
========================================================
本包 = 原版 CHDK 1.6.1（sx220hs 101b）完整发行包 + 中文覆盖
     解压到 SD 卡根目录即可用，不需要再单独下载合并。

⚠️ 只适用于 SX220HS + 固件 101b。
   PS.FI2 包头只带机型 ID(322C)，不带固件版本；101a/101c 或其它机型刷了会黑屏死机。
   查版本：卡根目录有 vers.req → 播放模式开机 → 按住 FUNC/SET 再按 DISP
           → 屏幕显示 Firmware Ver GM1.01B（即 101b）。看完删掉 vers.req。

安装
----
真正必须的只有三个：CHDK/ 文件夹、DISKBOOT.BIN、PS.FI2
（其余 camnotes.txt / changelog.txt / readme.txt / README-zh.txt / vers.req 是文档，可留可删）

1. 备份你卡上原有的 CHDK 设置（如果有）；然后把这个包解压到卡根目录
   （PS.FI2、CHDK 文件夹、DISKBOOT.BIN 同级即可）
2. 相机 Menu → 设置/工具页 → Firm Upd（固件更新）
   —— 不用选文件，相机自动读卡根目录的 PS.FI2；
   屏幕显示 "Update firmware version? 1.0.1.0 → 1.1.0.0"（右侧是包内标识，不是相机版本）
   按「确定」，等相机重启进入 CHDK
3. 进 CHDK 后**界面还是英文**，按英文菜单找：CHDK Settings → Menu Settings → Language & Fonts
   3a. 先选字体：Menu RBF Font... → Menu-ZHFull
   3b. 再选语言：Language...      → chinese-full
   （顺序不能反，否则会看到乱码方块；选完立刻变中文，路径显示为
     CHDK设置 → 菜单设置 → 语言与字体）
4. 退出 <ALT> 模式时配置自动写入 CHDK.CFG（没有单独的"保存设置"菜单项）

相对原版包，改了这些
--------------------
替换  PS.FI2                       带 UTF-8 渲染引擎的固件（payload 134,292 B）
新增  CHDK/FONTS/Menu-ZHFull.rbf   字库 v4：629 字形（531 汉字 + 98 ASCII/符号）
新增  CHDK/LANG/chinese-full.lng   语言文件：520 条中文
替换  CHDK/MODULES/fselect.flt     文件浏览器（中文标题栏）
替换  CHDK/MODULES/_osd_le.flt     OSD 布局编辑器（中文信息条）
其余文件与原版发行包完全一致（DISKBOOT.BIN、SCRIPTS、SYMBOLS、其他字体、官方 readme.txt 等）。

中文范围
--------
菜单、设置项、枚举值全中文；对话框/调色板/跑分/游戏仍是英文
（它们用内置 8×16 点阵排版，换 24px 汉字会挤坏，属有意保留）。

回滚
----
- 只换资源：CHDK设置 → 菜单设置 → 语言与字体，把字体/语言选回英文
- 换固件：删掉卡根目录的 PS.FI2，或放回官方 PS.FI2，重启即回原厂固件
  （本包载入内存执行，不写相机 flash）

版本与许可
----------
CHDK 1.6.1（版本串显示 1.6.1；官方发行版是 1.6.1-6355）

本包是 GPL-2.0-or-later 作品（与 CHDK 一致）。
对应源码：CHDK 上游源码（https://chdk.fandom.com/）+ 本项目仓库 patches/ 里的 4 个补丁，
按 docs/05 的步骤即可完整重现本包中的 PS.FI2 与两个模块。
原版 CHDK 文件版权归 CHDK 项目所有。

与 Canon Inc. 无关；Canon / PowerShot 为其商标，此处仅用于说明适用机型。
"@
    [System.IO.File]::WriteAllText((Join-Path $tmp 'README-zh.txt'), $readme, (New-Object System.Text.UTF8Encoding($true)))

    # ---------- 压缩（条目强制正斜杠）----------
    $outDirAbs = Abs $OutDir
    if (-not (Test-Path -LiteralPath $outDirAbs)) { New-Item -ItemType Directory -Path $outDirAbs -Force | Out-Null }
    $zip = Join-Path $outDirAbs ("CHDK-zh-sx220hs-101b-v{0}.zip" -f $Version)
    if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }

    # .NET Framework 的 CreateFromDirectory 用反斜杠做条目分隔符，不符合 ZIP 规范
    # （Linux/macOS 解压会得到怪文件名），这里逐条写入并强制正斜杠。
    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $fs = [System.IO.File]::Open($zip, [System.IO.FileMode]::Create)
    try {
        $archive = New-Object System.IO.Compression.ZipArchive($fs, [System.IO.Compression.ZipArchiveMode]::Create)
        try {
            $tmpLen = $tmp.TrimEnd('\').Length + 1
            foreach ($f in (Get-ChildItem -LiteralPath $tmp -Recurse -File | Sort-Object FullName)) {
                $rel = $f.FullName.Substring($tmpLen).Replace('\', '/')
                $entry = $archive.CreateEntry($rel, [System.IO.Compression.CompressionLevel]::Optimal)
                $s = $entry.Open()
                try {
                    $bytes = [System.IO.File]::ReadAllBytes($f.FullName)
                    $s.Write($bytes, 0, $bytes.Length)
                } finally { $s.Dispose() }
            }
        } finally { $archive.Dispose() }
    } finally { $fs.Dispose() }

    # ---------- 报告 ----------
    $n = (Get-ChildItem -LiteralPath $tmp -Recurse -File).Count
    Write-Host ''
    Write-Host ('发布包: {0}' -f $zip) -ForegroundColor Green
    Write-Host ('  大小: {0:N0} 字节 ({1:N2} MB)' -f (Get-Item -LiteralPath $zip).Length, ((Get-Item -LiteralPath $zip).Length/1MB))
    Write-Host ('  文件: {0} 个（原版整包 + 覆盖）' -f $n)
    Write-Host '  我们的覆盖:'
    $need.Keys | ForEach-Object {
        Write-Host ('    {0,-28} {1,8:N0} B' -f $_, (Get-Item -LiteralPath (Abs $need[$_])).Length)
    }
}
finally {
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
}
