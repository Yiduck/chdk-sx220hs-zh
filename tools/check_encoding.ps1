# check_encoding.ps1 -- 编码规范检查器
#
# 规则：含非 ASCII 字符的 .ps1 必须是「UTF-8 with BOM」。
# 原因：Windows PowerShell 5.1 在没有 BOM 时按系统 ANSI（中文环境是 GBK）解析 UTF-8 字节，
#       中文会变成乱码并导致语法错误（典型报错：Unexpected token '妯℃澘:'）。
# 注意：用编辑器/工具改过 .ps1 后 BOM 可能被去掉，跑一遍本脚本即可发现。
#
# 用法（在仓库根目录）：
#   powershell -File tools\check_encoding.ps1
#   powershell -File tools\check_encoding.ps1 -Fix

param(
    [string]$Root = '.',
    [switch]$Fix
)
$ErrorActionPreference = 'Stop'

$rootAbs = [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $Root))
$bom = [byte[]](0xEF, 0xBB, 0xBF)
$bad = 0

foreach ($f in (Get-ChildItem -LiteralPath $rootAbs -Recurse -File -Filter *.ps1)) {
    $bytes = [System.IO.File]::ReadAllBytes($f.FullName)
    $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
    $text = [System.Text.Encoding]::UTF8.GetString($bytes)
    $hasWide = $false
    foreach ($ch in $text.ToCharArray()) { if ([int]$ch -gt 127) { $hasWide = $true; break } }

    $rel = $f.FullName.Substring($rootAbs.Length + 1)
    if ($hasWide -and -not $hasBom) {
        if ($Fix) {
            [System.IO.File]::WriteAllBytes($f.FullName, [byte[]]($bom + $bytes))
            Write-Host "已补 BOM: $rel" -ForegroundColor Green
        }
        else {
            Write-Host "缺 BOM: $rel" -ForegroundColor Red
            $bad++
        }
    }
}

if ($bad) {
    Write-Host "`n共 $bad 个脚本缺 BOM；加 -Fix 自动修复。" -ForegroundColor Yellow
    exit 1
}
Write-Host "编码检查通过" -ForegroundColor Green
