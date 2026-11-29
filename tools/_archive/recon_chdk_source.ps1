param(
    [string]$SourcePath = '.',
    [switch]$Json
)

# CHDK 源码侦察：回答"能不能不改内核就吃 UTF-8 大字体"这个关键问题
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path $SourcePath).Path

function Find-Files([string[]]$patterns) {
    $out = @()
    foreach ($p in $patterns) {
        $out += Get-ChildItem -Path (Join-Path $root $p) -Recurse -File -ErrorAction SilentlyContinue
    }
    return $out
}

$cFiles = Find-Files @('core\*.c','core\*.h','lib\*.c','lib\*.h','platform\sx220hs\*.c','platform\sx220hs\*.h')
if ($cFiles.Count -eq 0) {
    Write-Output "× $root 看起来不是 CHDK 源码树（core/ 和 lib/ 下没有 .c/.h）"
    Write-Output "  请把仓库根目录（里面有 core\、lib\、platform\、trunk\ 的那一层）指给我。-SourcePath <路径>"
    exit 1
}
Write-Output ("扫描目录: $root")
Write-Output ("源码文件: {0} 个（core/lib/platform·sx220hs）" -f $cFiles.Count)
Write-Output ''

$report = [ordered]@{}

# ---- Q1: 菜单渲染走哪条函数 ----
$hit = Select-String -Path $cFiles.FullName -Pattern 'rbf_draw_string' -ErrorAction SilentlyContinue
$def = Select-String -Path $cFiles.FullName -Pattern 'void\s+rbf_draw_string|rbf_draw_string\s*\(.*\)\s*\{' -ErrorAction SilentlyContinue
$plain = Select-String -Path $cFiles.FullName -Pattern '\bdraw_string\s*\(' -ErrorAction SilentlyContinue
$report.Q1 = [pscustomobject]@{
    问题 = '菜单是否已经在用 rbf_draw_string'
    命中 = $hit.Count
    定义 = ($def | ForEach-Object { "$(Split-Path $_.Path -Leaf):$($_.LineNumber)" }) -join ', '
    draw_string调用 = $plain.Count
}
Write-Output "== Q1 渲染函数 =="
Write-Output ("  rbf_draw_string 出现 {0} 次；定义在: {1}" -f $hit.Count, $report.Q1.定义)
Write-Output ("  普通 draw_string( 调用 {0} 处" -f $plain.Count)
if ($hit.Count -gt 0) { Write-Output '  → 菜单已有 UTF-8 通道候选，Q2/Q3 变得关键' } else { Write-Output '  → 只有逐字节绘制，渲染层要新增' }
Write-Output ''

# ---- Q2: UTF-8 解码证据 ----
$utf = Select-String -Path $cFiles.FullName -Pattern '0xC0|0xE0|utf8|UTF-8|utf_8|decode_utf' -ErrorAction SilentlyContinue
$utfMasks = Select-String -Path $cFiles.FullName -Pattern '0xE0|0xC0' -ErrorAction SilentlyContinue
$report.Q2 = [pscustomobject]@{ 问题 = '是否有 UTF-8 解码'; 命中 = $utf.Count; 位掩码 = $utfMasks.Count }
Write-Output "== Q2 UTF-8 解码 =="
Write-Output ("  相关标识/掩码命中 {0} 处（其中 0xC0/0xE0 掩码 {1} 处）" -f $utf.Count, $utfMasks.Count)
if ($utf.Count -gt 0) { ($utf | Select-Object -First 6) | ForEach-Object { Write-Output ("    {0}:{1}  {2}" -f (Split-Path $_.Path -Leaf), $_.LineNumber, $_.Line.Trim()) } }
Write-Output ''

# ---- Q3: 字体格式是否支持码表 / 超过 224 字 ----
$font = @()
$font += Select-String -Path $cFiles.FullName -Pattern 'first_char|last_char|firstChar|lastChar' -ErrorAction SilentlyContinue
$cmap = Select-String -Path $cFiles.FullName -Pattern 'char_map|charmap|codepoint|unicode' -ErrorAction SilentlyContinue
$rbf  = Select-String -Path $cFiles.FullName -Pattern 'rbf' -ErrorAction SilentlyContinue
$report.Q3 = [pscustomobject]@{ 问题 = '字体结构'; firstLast = $font.Count; 码表 = $cmap.Count; rbf = $rbf.Count }
Write-Output "== Q3 字体结构 =="
Write-Output ("  first_char/last_char 字段 {0} 处；char_map/codepoint/unicode 标识 {1} 处；rbf 命中 {2} 处" -f $font.Count, $cmap.Count, $rbf.Count)
$fontFiles = ($font | ForEach-Object { Split-Path $_.Path -Leaf } | Sort-Object -Unique) -join ', '
Write-Output ("  字体相关文件: {0}" -f $fontFiles)
if ($cmap.Count -gt 0) { Write-Output '  → 已有码表概念，可能支持 >256 字' } else { Write-Output '  → 大概率是首末字符各 1 字节的旧结构（最多 256）' }
Write-Output ''

# ---- Q4: 语言文件加载方式 ----
$lang = Select-String -Path $cFiles.FullName -Pattern 'lang_load|lang_get_translation|\.lng' -ErrorAction SilentlyContinue
$conv = Select-String -Path $cFiles.FullName -Pattern 'codepage|cp1251|cp1252|mbstowcs' -ErrorAction SilentlyContinue
$report.Q4 = [pscustomobject]@{ 问题 = '语言文件'; 命中 = $lang.Count; 码页转换 = $conv.Count }
Write-Output "== Q4 语言文件加载 =="
Write-Output ("  lang_load/.lng 命中 {0} 处；码页转换迹象 {1} 处" -f $lang.Count, $conv.Count)
$langFiles = ($lang | ForEach-Object { Split-Path $_.Path -Leaf } | Sort-Object -Unique) -join ', '
Write-Output ("  相关文件: {0}" -f $langFiles)
Write-Output ''

# ---- Q5: 缓冲区风险（语言字符串长度上限）----
$buf = Select-String -Path $cFiles.FullName -Pattern 'LANGSIZE|LANG_BUFFER|\b128\b.*char|char\s+\w+\s*\[\s*(32|64|128)\s*\]' -ErrorAction SilentlyContinue
$report.Q5 = [pscustomobject]@{ 问题 = '缓冲区'; 命中 = $buf.Count }
Write-Output "== Q5 缓冲区 =="
Write-Output ("  长度上限/固定缓冲迹象 {0} 处" -f $buf.Count)
if ($buf.Count -gt 0) { ($buf | Select-Object -First 5) | ForEach-Object { Write-Output ("    {0}:{1}  {2}" -f (Split-Path $_.Path -Leaf), $_.LineNumber, $_.Line.Trim()) } }
Write-Output ''

# ---- Q6: 平台目录 ----
$plat = Get-ChildItem -Path (Join-Path $root 'platform\sx220hs') -Recurse -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -like '101*' }
$sub = Test-Path (Join-Path $root 'platform\sx220hs\sub\101b')
Write-Output "== Q6 平台目录 =="
Write-Output ("  platform\sx220hs 存在: {0}；sub\101b 存在: {1}" -f (Test-Path (Join-Path $root 'platform\sx220hs')), $sub)
if ($plat) { Write-Output ("  找到固件子目录: {0}" -f (($plat | ForEach-Object { $_.Name }) -join ', ')) }
Write-Output ''

# ---- 结论 ----
Write-Output '================ 结论 ================'
if ($hit.Count -gt 0 -and $utf.Count -gt 0 -and $cmap.Count -eq 0) {
    Write-Output '分支 A（乐观）：菜单已有 UTF-8 渲染通道，但字体还是首末字符旧结构。'
    Write-Output '  → 需要：带 Unicode 码表的字体 + 字体加载器支持码表 + 语言文件改 UTF-8 + 缓冲区放大。'
    Write-Output '  → 渲染层可能不用大改，补丁量中等。'
} elseif ($hit.Count -gt 0 -and $cmap.Count -gt 0) {
    Write-Output '分支 A+（更好）：渲染和字体码表都已存在，可能只差字体资源 + 语言文件。'
    Write-Output '  → 先做字体和 .lng 试一次，可能不用重编。'
} elseif ($hit.Count -eq 0) {
    Write-Output '分支 C（悲观）：只有逐字节 draw_string。'
    Write-Output '  → 需要新增 UTF-8 解码 + 码表字体 + 换掉所有调用点，补丁量最大。'
} else {
    Write-Output '分支 B（待人工确认）：有 rbf_draw_string 但没找到 UTF-8 迹象，需要读实现。'
}
Write-Output ("曲线数字: rbf={0} utf8={1} cmap={2} draw_string={3}" -f $hit.Count, $utf.Count, $cmap.Count, $plain.Count)
