param(
    [string]$TreePath = 'data\extract\menu-structure.tsv',
    [string]$ReviewPath = 'data\extract\review.tsv',
    [string]$LngPath = 'data\hand\chinese-full.lng',
    [string]$OutPath = 'docs\01-CHDK设置手册.md'
)

$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)

# ---------- 数据 ----------
$tree = @()
foreach ($line in (Get-Content -Path $TreePath -Encoding utf8)) {
    if ($line -match '^\s*$' -or $line -match '^MenuPath') { continue }
    $p = $line -split "`t"
    if ($p.Count -lt 8) { continue }
    $tree += [pscustomobject]@{ MenuPath = $p[0]; Id = [int]$p[1]; En = $p[2]; Cond = ($p[3] -eq 'True'); SubTitle = [int]$p[4]; Mac = $p[5]; Inner = $p[6]; Options = $p[7] }
}

$zhById = @{}
foreach ($line in (Get-Content -Path $ReviewPath -Encoding utf8)) {
    if ($line -match '^\s*$') { continue }
    $p = $line -split "`t"
    if ($p.Count -lt 3) { continue }
    $zhById[[int]$p[0]] = $p[2]
}
# 译名取自当前发布用的中文语言文件（与机上显示一致），不再用旧的 v3 词表
$ma = @{}
foreach ($line in (Get-Content -Path $LngPath -Encoding utf8)) {
    if ($line -match '^\s*(\d+)\s+"(.*)"\s*$') { $ma[[int]$Matches[1]] = $Matches[2] }
}

function Get-Control($it) {
    $mac = $it.Mac; $inner = $it.Inner
    if ($mac -eq 'MENU_ENUM2' -or $mac -eq 'MENU_ENUM2a') { return '枚举' }
    if ($inner -match 'MENUITEM_STATE_VAL_PAIR') { return '开关+数值' }
    if ($inner -match 'MENUITEM_SUBMENU') { return '子菜单' }
    if ($inner -match 'MENUITEM_BOOL') { return '开关' }
    if ($inner -match 'MENUITEM_INT') {
        if ($inner -match 'MENU_MINMAX\(\s*(-?\w+)\s*,\s*(-?\w+)\s*\)') { return ("整数 {0}–{1}" -f $Matches[1], $Matches[2]) }
        return '整数'
    }
    if ($inner -match 'MENUITEM_PROC') { return '命令' }
    if ($inner -match 'MENUITEM_UP') { return '返回' }
    if ($inner -match 'MENUITEM_TEXT') { return '文本' }
    return '—'
}
function Ctrl-Cell($it) {
    $c = Get-Control $it
    if ($it.Options -and $it.Options.Trim() -ne '') {
        $o = $it.Options.Trim()
        if ($o.Length -gt 72) { $o = $o.Substring(0, 72) + '…' }
        $c = $c + ' · ' + $o
    }
    return $c
}

$zhFix = @{ 16 = '仅存首张'; 206 = '暗帧减除'; 336 = '手动坏点移除'; 459 = '生成坏点文件'; 34 = '忽略边界峰值' }
function Get-Zh([int]$id, [string]$fallback) { if ($zhFix.ContainsKey($id)) { return $zhFix[$id] } else { return $fallback } }

# 解析路径段 "[238] Enhanced Photo Operations" -> @{Id; En}
function Split-PathSegments([string]$path) {
    $segs = @()
    foreach ($s in ($path -split ' > ')) {
        if ($s -match '^\[(\d+)\]\s*(.*)$') { $segs += [pscustomobject]@{ Id = [int]$Matches[1]; En = $Matches[2].Trim() } }
    }
    return $segs
}
function Path-Label([string]$path) {
    $segs = Split-PathSegments $path
    if ($segs.Count -le 1) { return '' }
    $parts = @()
    foreach ($s in ($segs | Select-Object -Skip 1)) {
        if ($ma.ContainsKey($s.Id)) { $parts += ('{0}「{1}」' -f $s.En, $ma[$s.Id]) }
        else { $parts += $s.En }
    }
    return ($parts -join ' › ')
}

$head = @'
# CHDK 1.6.1 设置手册（Canon SX220HS / fw 101b / build 6355）

**机型**：Canon PowerShot SX220 HS（P-ID 322C）　**固件**：101b

**这份手册的层级是从源码解析出来的**，不是猜的：`core\gui.c` 里的 `CMenuItem` / `CMenu` 定义 + `core\gui_lang.h` 的 id + 包里的 `english.lng`。所以章节顺序、嵌套关系、每个条目在哪个子菜单下，都和机上一一对应。

**怎么读**
- 每个 `##` 是一个顶层菜单项，`###` 是它下面的子菜单，表格里的行按源码里的先后顺序排。
- `英文` 列是相机上实际显示的标签；`中文` 列是本汉化包采用的译名（未列出的条目在机上仍显示英文）。
- `†` 标记的条目在 `#if` 条件编译块里 —— 是否真的有这一项取决于平台宏，**看不到就是没编译进来**。


---

## 0. 先搞清楚：CHDK 和原厂固件怎么切换

**本手册按 PS.FI2「固件更新」方式编排**（不是 `DISKBOOT.BIN` 引导卡方式）：

| 概念 | 含义 | 操作 |
|---|---|---|
| **ALT 模式** | CHDK 内部"接管键盘"的状态 | 按**播放键**开关（SX220HS，见 `camnotes`） |
| **CHDK 是否加载** | 正常开机 = 纯原厂固件；从相机菜单执行「固件更新」载入 `PS.FI2` 才进 CHDK | Menu → 设置/工具 → **固件更新**；回原厂 → **关机重启** |

由此带来的实际差别：

1. **每次进 CHDK 都是全新加载**，参数从卡上的 `CHDK.CFG` 恢复。`保存设置` 决定"下次进 CHDK 继承什么"；`启动时关强制` 建议开。
2. **不存在"退出 ALT 还在存 RAW"** —— 那是引导卡方式的坑。
3. `Make Card Bootable...` 只用于引导卡方式，此模式下无需使用。
4. `PS.FI2` 必须与固件匹配（101b）。**更新过程中别断电、别拔卡**。
   「固件更新」不需要也不能手动选文件：相机固定读卡根目录的 `PS.FI2`，
   屏幕显示 `Update firmware version? 1.0.1.0 → 1.1.0.0`，按 **确定** 后重启即进入 CHDK。
   （右侧 `1.1.0.0` 是 CHDK 包内固定的版本标识，不是相机版本。）
5. 卡上的 `CHDK/` 每次载入重新读取，换汉化包只要换卡上文件。

---

'@

$tail = @'
---

## 危险区（不要动）

| 项 | 后果 |
|---|---|
| `调试参数` / `Debug data display` / `Memory Browser` | 调试用，疯狂刷新屏显、拖慢相机 |
| `Enable Lua Native Calls?` / `Enable Unsafe IO?` | 给脚本开越权能力，可能死机或损坏文件 |
| `Create card with two partitions` / `Swap partitions` | 重新分区，**会清空整张卡** |
| `Make Card Bootable...` | 把卡改成引导卡，会与 PS.FI2 的切换方式冲突 |
| `Reset Options to Default...` | 全部参数回默认 |
| `RAM Dump Settings` / `Save ROM crash log` | 调试用 |

---

## 快捷键（SX220HS，来自 camnotes）

| 状态 | 按键 | 作用 |
|---|---|---|
| 半按快门 | `DOWN` | 切换直方图 |
| 半按快门 | `MENU` | 切换斑马线 |
| 半按快门 | `RIGHT` | 切换屏显（OSD） |
| 半按快门 | `LEFT` | **临时禁用所有强制值** |
| ALT 模式 | `DISPLAY` | 切换保存 RAW |
| 任意 | 播放键 | 进/出 ALT 模式 |

---

## 常见坑

| 现象 | 原因 | 解决 |
|---|---|---|
| 拍完没有 DNG | `保存RAW` 没开，或这次没载入 CHDK | 确认是从「固件更新」进的；检查 ALT 下 `RAW` 为 `开` |
| DNG 打不开/偏色 | 坏点表不对，或暗帧没减 | 重跑 `Create badpixel.bin` |
| 曝光突然变成奇怪的值 | 强制值残留在 `CHDK.CFG` | 开 `启动时关强制`；或按 `LEFT` |
| 菜单变方块/乱码 | 字体和语言不成套 | `菜单设置 → 语言与字体` 里两项一起换；或 `重置菜单字体` |
| 设置改了不生效 | 没执行 `保存设置` | 每次改完执行一次 |
| 连拍卡顿 | 每张都存 RAW | 开 `仅存首张` |
| 长曝要等两倍时间 | `Dark Frame Subtraction` 开着 | 关掉 |

---

## 附录

- 菜单树原始解析结果：`03-菜单结构-实测.md`（缩进树）与 `data\extract\menu-structure.tsv`（结构化）
- 对话框/提示文本（约 290 条，非设置项）：`02-附录-全部条目对照表.md`
- 统一译名：`04-词汇对照.md`
'@

# ---------- 生成 ----------
$sb = New-Object System.Text.StringBuilder
[void]$sb.Append($head)
[void]$sb.AppendLine('')
[void]$sb.AppendLine('---')
[void]$sb.AppendLine('')

$rootPath = ($tree | Where-Object { $_.MenuPath -notlike '* > *' } | Select-Object -First 1).MenuPath
$rootRows = @($tree | Where-Object { $_.MenuPath -eq $rootPath })

$n = 0
foreach ($entry in $rootRows) {
    $n++
    $zh = if ($ma.ContainsKey($entry.Id)) { '「' + $ma[$entry.Id] + '」' } else { '' }
    $titleZh = if ($entry.SubTitle -gt 0 -and $ma.ContainsKey($entry.SubTitle)) { '「' + $ma[$entry.SubTitle] + '」' } else { '' }
    [void]$sb.AppendLine(("## {0}. {1} {2}" -f $n, $entry.En.Trim(), $titleZh))
    [void]$sb.AppendLine('')

    if ($entry.SubTitle -le 0) {
        [void]$sb.AppendLine('*(此菜单由代码动态生成，条目取决于运行时状态)*')
        [void]$sb.AppendLine('')
        [void]$sb.AppendLine('---')
        [void]$sb.AppendLine('')
        continue
    }

    # 该顶层菜单下的所有分组（含嵌套子菜单），保持源码顺序
    $prefix = "$rootPath > [$($entry.SubTitle)]"
    $children = @($tree | Where-Object { $_.MenuPath.StartsWith($prefix) })

    $paths = @()
    foreach ($c in $children) { if ($paths -notcontains $c.MenuPath) { $paths += $c.MenuPath } }

    foreach ($mp in $paths) {
        $items = @($children | Where-Object { $_.MenuPath -eq $mp })
        $segs = Split-PathSegments $mp
        $subTitleId = if ($segs.Count -ge 2) { $segs[$segs.Count - 1].Id } else { 0 }
        if ($subTitleId -ne $entry.SubTitle) {
            $subName = $segs[$segs.Count - 1].En
            $subZh = if ($ma.ContainsKey($subTitleId)) { '「' + $ma[$subTitleId] + '」' } else { '' }
            [void]$sb.AppendLine(("### {0} {1}" -f $subName, $subZh))
            [void]$sb.AppendLine('')
        }
        [void]$sb.AppendLine('| id | 英文（机上显示） | 中文 | 控件 |')
        [void]$sb.AppendLine('|---:|---|---|---|')
        foreach ($it in $items) {
            $tick = if ($it.Cond) { ' †' } else { '' }
            $izh = if ($ma.ContainsKey($it.Id)) { '「' + $ma[$it.Id] + '」' } else { Get-Zh $it.Id $zhById[$it.Id] }
            [void]$sb.AppendLine(("| $($it.Id) | $($it.En.Trim())$tick | $izh | $(Ctrl-Cell $it) |"))
        }
        [void]$sb.AppendLine('')
    }
    [void]$sb.AppendLine('---')
    [void]$sb.AppendLine('')
}

[void]$sb.Append($tail)
[System.IO.File]::WriteAllText((Join-Path (Get-Location) $OutPath), $sb.ToString(), $utf8)
Write-Output ("写出 {0}" -f $OutPath)
Write-Output ("  顶层 {0} 个 / 树中条目 {1} 条" -f $rootRows.Count, $tree.Count)
