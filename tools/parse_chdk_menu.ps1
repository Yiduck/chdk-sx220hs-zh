param(
    [string]$SrcRoot = 'chdk-src\CHDK-master',
    [string]$LngPath = 'assets\english.lng',
    [string]$OutMd = 'docs\03-菜单结构-实测.md',
    [string]$OutTsv = 'data\extract\menu-structure.tsv'
)

$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$gui = Join-Path $SrcRoot 'core\gui.c'
$langH = Join-Path $SrcRoot 'core\gui_lang.h'

$macroId = @{}
foreach ($line in (Get-Content $langH -Encoding utf8)) {
    if ($line -match '^\s*#define\s+(LANG_\w+)\s+(\d+)') { $macroId[$Matches[1]] = [int]$Matches[2] }
}

$lat = [System.Text.Encoding]::GetEncoding(28591)
$en = @{}
foreach ($l in ($lat.GetString([System.IO.File]::ReadAllBytes((Resolve-Path $LngPath))) -split "`r?`n")) {
    if ($l -match '^\s*(\d+)\s+"(.*)"') { $en[[int]$Matches[1]] = $Matches[2] }
}

$lines = Get-Content $gui -Encoding utf8
$arrays = @{}
$menus = @{}
$depth = 0
$cur = $null

for ($i = 0; $i -lt $lines.Count; $i++) {
    $l = $lines[$i]
    if ($l -match '^\s*#\s*if') { $depth++; continue }
    if ($l -match '^\s*#\s*endif') { if ($depth -gt 0) { $depth-- }; continue }

    if ($l -match 'CMenuItem\s+(\w+)\s*\[\s*\d*\s*\]\s*=\s*\{') {
        $cur = $Matches[1]
        $arrays[$cur] = New-Object System.Collections.ArrayList
        continue
    }
    if ($null -ne $cur) {
        if ($l -match '^\s*\}\s*;') { $cur = $null; continue }
        if ($l -match '^\s*(MENU_\w+)\s*\(') {
            $mac = $Matches[1]
            $open = $l.IndexOf('(')
            $close = $l.LastIndexOf(')')
            $inner = if ($close -gt $open) { $l.Substring($open + 1, $close - $open - 1) } else { '' }
            $langMacro = ''
            if ($inner -match '(LANG_\w+)') { $langMacro = $Matches[1] }
            $inner = $inner.Replace("`t", "  ")
            $sub = $null
            if ($inner -match 'MENUITEM_SUBMENU' -and $inner -match '&\s*(\w+)') { $sub = $Matches[1] }
            [void]$arrays[$cur].Add([pscustomobject]@{
                Lang = $langMacro; Mac = $mac; Inner = $inner; Sub = $sub; Cond = ($depth -gt 0)
            })
        }
        continue
    }
    if ($l -match 'CMenu\s+(\w+)\s*=\s*\{\s*0x[0-9a-fA-F]+\s*,\s*(LANG_\w+)\s*,\s*(\w+)\s*\}') {
        $menus[$Matches[1]] = @{ Title = $Matches[2]; Items = $Matches[3] }
    }
}

function IdOf([string]$macro) { if ($macro -and $macroId.ContainsKey($macro)) { return $macroId[$macro] } else { return 0 } }
function EnOf([int]$id) { if ($en.ContainsKey($id)) { return $en[$id] } else { return '' } }

# 枚举值表：static const char* NAME[] = { "a", "b", ... };
$enumLists = @{}
$allText = ($lines -join "`n")
foreach ($mm in [regex]::Matches($allText, 'static\s+const\s+char\s*\*\s*(\w+)\s*\[\s*\]\s*=\s*\{(.*?)\};', [System.Text.RegularExpressions.RegexOptions]::Singleline)) {
    $nm = $mm.Groups[1].Value
    $vals = @()
    foreach ($q in [regex]::Matches($mm.Groups[2].Value, '"([^"]*)"')) { $vals += $q.Groups[1].Value }
    if ($vals.Count -gt 0) { $enumLists[$nm] = $vals }
}

$rows = New-Object System.Collections.ArrayList
$visited = @{}

function Walk([string]$menuName, [string]$parentPath) {
    if (-not $menus.ContainsKey($menuName)) { return }
    $m = $menus[$menuName]
    $tid = IdOf $m.Title
    $title = ('[{0}] {1}' -f $tid, (EnOf $tid))
    $path = if ($parentPath) { "$parentPath > $title" } else { $title }
    if ($m.Items -eq '0' -or -not $arrays.ContainsKey($m.Items)) { return }
    foreach ($it in $arrays[$m.Items]) {
        $iid = IdOf $it.Lang
        $subTitle = 0
        if ($it.Sub -and $menus.ContainsKey($it.Sub)) { $subTitle = IdOf $menus[$it.Sub].Title }
        $opts = ''
        if ($it.Mac -eq 'MENU_ENUM2' -or $it.Mac -eq 'MENU_ENUM2a') {
            $p2 = $it.Inner.Split(',')
            $arrName = $p2[$p2.Count - 1].Trim()
            if ($enumLists.ContainsKey($arrName)) { $opts = ($enumLists[$arrName] -join ' / ') }
        }
        [void]$rows.Add([pscustomobject]@{
            MenuPath = $path; Id = $iid; En = (EnOf $iid); Cond = $it.Cond
            SubTitle = $subTitle; Mac = $it.Mac; Inner = $it.Inner; Options = $opts
        })
    }
    foreach ($it in $arrays[$m.Items]) {
        if ($it.Sub -and -not $visited.ContainsKey($it.Sub)) {
            $visited[$it.Sub] = $true
            Walk $it.Sub $path
        }
    }
}

$visited['root_menu'] = $true
Walk 'root_menu' ''

$tsv = New-Object System.Text.StringBuilder
[void]$tsv.AppendLine("MenuPath`tId`tEn`tCond`tSubTitle`tMac`tInner`tOptions")
foreach ($r in $rows) { [void]$tsv.AppendLine("$($r.MenuPath)`t$($r.Id)`t$($r.En)`t$($r.Cond)`t$($r.SubTitle)`t$($r.Mac)`t$($r.Inner)`t$($r.Options)") }
[System.IO.File]::WriteAllText((Join-Path (Get-Location) $OutTsv), $tsv.ToString(), $utf8)

$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('# CHDK 1.6.1 菜单结构（源码实测）')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('来源：`core\gui.c` 的 `CMenuItem` / `CMenu` 定义 + `core\gui_lang.h` 的 id + 包里 `english.lng`。')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('`†` = 在 `#if` 条件编译块内（本机是否编译进去取决于平台宏）。')
[void]$sb.AppendLine('')
$curMenu = $null
foreach ($r in $rows) {
    if ($r.MenuPath -ne $curMenu) {
        $curMenu = $r.MenuPath
        [void]$sb.AppendLine('')
        [void]$sb.AppendLine('### ' + $curMenu)
        [void]$sb.AppendLine('')
    }
    $tick = if ($r.Cond) { ' †' } else { '' }
    $sub = if ($r.SubTitle -gt 0) { ' → 子菜单' } else { '' }
    [void]$sb.AppendLine(('- [{0}] {1}{2}{3}' -f $r.Id, $r.En, $tick, $sub))
}
[System.IO.File]::WriteAllText((Join-Path (Get-Location) $OutMd), $sb.ToString(), $utf8)

Write-Output ("菜单条目 {0} 条（含子菜单入口）" -f $rows.Count)
