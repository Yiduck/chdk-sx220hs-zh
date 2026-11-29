# make_lng_release.ps1 -- 由手写全量译文生成发布用语言文件
#
# 背景：CHDK 里有两套绘图路径
#   1) rbf_draw_string  —— 走 RBF 字库（我们的 UTF-8 引擎），中文正常
#   2) draw_string      —— 走内置 8x16 点阵字库，**按字节画**，且布局按 FONT_WIDTH=8 /
#                          FONT_HEIGHT=16 硬算，塞 24px 的汉字会把版面挤坏
#
# 游戏（四子棋/猜颜色/数独/蛇/俄罗斯方块）、日历、错误提示、模块弹窗都走 2)。
# 那些条目若翻译成中文，画出来就是 "è„šæœ¬" 这种乱码。
#
# 所以发布版语言文件 = 手写全量译文 - 这些条目（回退到内置英文）。
#
# 用法（在仓库根目录）：
#   powershell -File tools\make_lng_release.ps1
#   powershell -File tools\make_lng_release.ps1 -WhatIf   # 只列出会被剔除的条目

param(
    [string]$LangHeader = 'chdk-src\CHDK-161\core\gui_lang.h',   # 没有源码时会退回到 data\gui_lang_ids.tsv
    [string]$Source     = 'data\hand\chinese-full.lng',
    [string]$OutFile    = 'data\out\chinese-full.lng',
    [string[]]$ExcludePattern = @(
        '^LANG_CONNECT4_',      # 四子棋
        '^LANG_MENU_GAMES_',    # 游戏菜单项（同一 id 也画在游戏画面里）
        '^LANG_SUDOKU_',        # 数独
        '^LANG_CALENDAR_',      # 日历
        '^LANG_ERROR_',         # 错误提示
        '^LANG_MSG_',           # 消息框正文（gui_mbox.c，8x16 排版耦合）
        '^LANG_MBOX_',          # 消息框按钮
        '^LANG_WARN_',          # 屏显警告
        '^LANG_PALETTE_',       # 调色板（颜色选择）
        '^LANG_BENCH_',         # 跑分工具
        '^LANG_FSELECT_',       # 文件选择器
        '^LANG_USER_MENU_',     # 用户菜单编辑器
        '^LANG_MODULE_',        # 模块相关提示
        '^LANG_BROWSER_',       # 文件浏览器的确认/删除对话框
        '^LANG_SAVE_ROMLOG_',   # 只排除崩溃日志的三个提示（467 本身是菜单项，要留）
        '^LANG_CANNOT_',        # "无法…" 提示
        '^LANG_PROBLEM_',       # 问题提示
        '^LANG_SUCCESS_',       # 成功提示
        '^LANG_FAILED$',        # "失败"
        '^LANG_INFORMATION$',   # "提示"
        '^LANG_ERROR$',         # "错误"
        '^LANG_ADD_NETWORK',    # 网络
        '^LANG_CONSOLE_TEXT_'   # 控制台结束提示
    ),
    [int[]]$ExcludeId = @(),    # 额外要保留英文的 id
    [switch]$WhatIf
)
$ErrorActionPreference = 'Stop'
$root = (Get-Location).Path

function Abs([string]$p) { [System.IO.Path]::GetFullPath((Join-Path $root $p)) }

# ---------------------------------------------------------------- 名字 -> id
$defs = @{}
$hdr = Abs $LangHeader
if (Test-Path -LiteralPath $hdr) {
    foreach ($m in [regex]::Matches([System.IO.File]::ReadAllText($hdr), '(?m)^\s*#define\s+(LANG_[A-Z0-9_]+)\s+(\d+)')) {
        $defs[$m.Groups[1].Value] = [int]$m.Groups[2].Value
    }
    Write-Host ("gui_lang.h: {0} 个 LANG_ 定义" -f $defs.Count)
} else {
    # 仓库里没有 CHDK 源码时，用固化的 id 表（名字 -> id）
    $tbl = Abs 'data\gui_lang_ids.tsv'
    if (-not (Test-Path -LiteralPath $tbl)) { throw "找不到 $LangHeader，也没有 data\gui_lang_ids.tsv" }
    foreach ($line in [System.IO.File]::ReadAllLines($tbl)) {
        $f = $line -split "`t"
        if ($f.Count -eq 2) { $defs[$f[0]] = [int]$f[1] }
    }
    Write-Host ("data\gui_lang_ids.tsv: {0} 个 id（未使用源码头文件）" -f $defs.Count)
}

# ---------------------------------------------------------------- 计算排除集合
$excludeIds = New-Object System.Collections.Generic.HashSet[int]
$names = New-Object System.Collections.Generic.List[string]
foreach ($name in $defs.Keys) {
    foreach ($pat in $ExcludePattern) {
        if ($name -match $pat) { [void]$excludeIds.Add($defs[$name]); $names.Add($name); break }
    }
}
foreach ($id in $ExcludeId) { [void]$excludeIds.Add($id) }
Write-Host ("将保持英文（由 8x16 字库绘制）: {0} 个 id" -f $excludeIds.Count)
if ($WhatIf) {
    $names | Sort-Object | ForEach-Object { "  {0,-44} {1}" -f $_, $defs[$_] }
}

# ---------------------------------------------------------------- 过滤
$src = Abs $Source
$lines = [System.IO.File]::ReadAllLines($src, [System.Text.Encoding]::UTF8)
$out = New-Object System.Collections.Generic.List[string]
$kept = 0; $dropped = 0
foreach ($line in $lines) {
    $m = [regex]::Match($line, '^\s*(\d+)\s+"')
    if ($m.Success) {
        $id = [int]$m.Groups[1].Value
        if ($excludeIds.Contains($id)) { $dropped++; continue }
        $kept++
    }
    $out.Add($line)
}
Write-Host ("条目: 源 {0} 条 -> 保留 {1} 条，剔除 {2} 条" -f ($kept + $dropped), $kept, $dropped)

if ($WhatIf) { Write-Host '(-WhatIf：未写文件)'; return }

$dst = Abs $OutFile
$dir = Split-Path -Parent $dst
if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
[System.IO.File]::WriteAllLines($dst, $out, (New-Object System.Text.UTF8Encoding($false)))
$bytes = (Get-Item $dst).Length
Write-Host ("写出: {0}  ({1:N0} 字节，语言缓冲上限 32767)" -f $OutFile, $bytes) -ForegroundColor Green
if ($bytes -ge 32000) { Write-Host '  警告：逼近 short 负偏移上限，需要精简' -ForegroundColor Yellow }
