<#
  make_psfi2.ps1 -- 把 CHDK 的 main.bin 打包成相机的 PS.FI2 (固件更新包)

  完全按 tools/packfi2/fi2enc.c 的格式实现, 不依赖 fi2enc.exe:
    字节 0..31   fi2_hdr_t  { hlen_be, hwid, unk1, id, ch, unk2, nblk, datacs }
    字节 32..63  fi2_rec_s  { offset, upklen, len, addr, uf1, fmain, fboot, uf2 }
    字节 64..    4 字节大端压缩长度 + zlib 流, 用 0xFF 补齐到 16 的倍数
  header 和数据块各自从 IV 开始做 AES-128-CBC。

  fi2enc.c 的怪癖已复刻: -key 的 hex 每 4 字节组翻转后才作为 AES 密钥, -iv 不翻转。
  这里 KEY 参数就填 ROM 原始顺序 (0xFFFF3610 处的 16 字节)。

  用法:
    powershell -File make_psfi2.ps1 -InputFile ..\build\main.bin -Output ..\build\PS.FI2
#>
param(
    [Parameter(Mandatory=$true)][string]$InputFile,
    [Parameter(Mandatory=$true)][string]$Output,
    [string]$KeyHex = '',
    [string]$IvHex  = '',
    [int]$ProductId = 12844,
    [int]$Dryos     = 47
)
$ErrorActionPreference = 'Stop'

# 密钥不随仓库分发（CHDK 官方也不把密钥放进源码树）。
# 从本目录的 keys.local.txt 读取，格式见 keys.example.txt。
if ((-not $KeyHex) -or (-not $IvHex)) {
    $kf = Join-Path (Get-Location) 'keys.local.txt'
    if (Test-Path -LiteralPath $kf) {
        foreach ($line in [System.IO.File]::ReadAllLines($kf)) {
            if ($line -match '^\s*KEY\s*=\s*([0-9A-Fa-f]{32})' -and -not $KeyHex) { $KeyHex = $Matches[1].ToUpper() }
            if ($line -match '^\s*IV\s*=\s*([0-9A-Fa-f]{32})'  -and -not $IvHex)  { $IvHex  = $Matches[1].ToUpper() }
        }
    }
}

function HexToBytes([string]$h) {
    $h = $h -replace '[^0-9A-Fa-f]',''
    if ($h.Length -ne 32) { throw "KEY/IV 必须是 32 位 hex (16 字节), 实际 '$h'" }
    $b = New-Object byte[] 16
    for ($i=0;$i -lt 16;$i++) { $b[$i] = [Convert]::ToByte($h.Substring($i*2,2),16) }
    return ,$b
}
function B2H([byte[]]$b) { -join ($b | ForEach-Object { $_.ToString('x2') }) }
function RevWords([byte[]]$b) {
    $r = New-Object byte[] $b.Length
    for ($w=0;$w -lt $b.Length/4;$w++) { for ($j=0;$j -lt 4;$j++) { $r[$w*4+$j] = $b[$w*4+(3-$j)] } }
    return ,$r
}
function AesCbc([byte[]]$key,[byte[]]$iv,[byte[]]$data,[bool]$enc) {
    $aes = [System.Security.Cryptography.Aes]::Create()
    try {
        $aes.Mode='CBC'; $aes.Padding='None'; $aes.Key=$key; $aes.IV=$iv
        if ($enc) { $t = $aes.CreateEncryptor() } else { $t = $aes.CreateDecryptor() }
        try { return ,($t.TransformFinalBlock($data,0,$data.Length)) } finally { $t.Dispose() }
    } finally { $aes.Dispose() }
}
function Adler32([byte[]]$b) {
    $a = 1; $s = 0
    for ($i=0;$i -lt $b.Length;$i++) {
        $a = ($a + $b[$i]) % 65521
        $s = ($s + $a) % 65521
    }
    return [uint32]((([uint64]$s -shl 16) -bor [uint64]$a) -band 0xFFFFFFFF)
}
function SetU32LE([byte[]]$b,[int]$o,[uint32]$v) {
    $b[$o]   = [byte]($v -band 0xFF)
    $b[$o+1] = [byte](($v -shr 8)  -band 0xFF)
    $b[$o+2] = [byte](($v -shr 16) -band 0xFF)
    $b[$o+3] = [byte](($v -shr 24) -band 0xFF)
}
function SetU32BE([byte[]]$b,[int]$o,[uint32]$v) {
    $b[$o]   = [byte](($v -shr 24) -band 0xFF)
    $b[$o+1] = [byte](($v -shr 16) -band 0xFF)
    $b[$o+2] = [byte](($v -shr 8)  -band 0xFF)
    $b[$o+3] = [byte]($v -band 0xFF)
}
function Align128([int]$v) { [int]([math]::Ceiling($v / 16.0) * 16) }

# ---------------------------------------------------------------- 读输入
$inPath = [System.IO.Path]::GetFullPath($InputFile)
if (-not (Test-Path -LiteralPath $inPath)) { throw "找不到输入文件: $inPath" }
$raw = [System.IO.File]::ReadAllBytes($inPath)
if ($raw.Length -le 0) { throw '输入文件为空' }

Write-Host ''
Write-Host '===== 打包 PS.FI2 =====' -ForegroundColor Cyan
Write-Host ("  输入 : {0} ({1} bytes)" -f $inPath, $raw.Length)

# ---------------------------------------------------------------- 压缩 (zlib)
$comp = New-Object System.IO.MemoryStream
$ds = New-Object System.IO.Compression.DeflateStream -ArgumentList $comp, ([System.IO.Compression.CompressionMode]::Compress)
try { $ds.Write($raw, 0, $raw.Length) } finally { $ds.Dispose() }
$deflate = $comp.ToArray()
$comp.Dispose()

$adler = Adler32 $raw
$zlib = New-Object byte[] ($deflate.Length + 6)
$zlib[0] = 0x78; $zlib[1] = 0x9C
[Array]::Copy($deflate, 0, $zlib, 2, $deflate.Length)
SetU32BE $zlib (2 + $deflate.Length) $adler
$clen = $zlib.Length

$blockLen = Align128 ($clen + 4)
$dataPt = New-Object byte[] $blockLen
for ($i=0;$i -lt $blockLen;$i++) { $dataPt[$i] = 0xFF }
SetU32BE $dataPt 0 ([uint32]$clen)
[Array]::Copy($zlib, 0, $dataPt, 4, $clen)

Write-Host ("  压缩 : {0} -> {1} bytes (zlib), 数据块 {2} bytes" -f $raw.Length, $clen, $blockLen)

# ---------------------------------------------------------------- 加密数据块 + 校验和
$key = RevWords (HexToBytes $KeyHex)
$iv  = HexToBytes $IvHex
$dataCt = AesCbc $key $iv $dataPt $true

[uint32]$cs = 0
for ($i=0;$i -lt $dataCt.Length;$i++) { $cs = [uint32]($cs + $dataCt[$i]) }

# ---------------------------------------------------------------- header
$recSize = 32
if ($Dryos -ge 55) { $recSize = 40 } elseif ($Dryos -ge 50) { $recSize = 36 }
$hdrLen = Align128 (32 + $recSize)
$hdr = New-Object byte[] $hdrLen

SetU32BE $hdr 0  ([uint32]($hdrLen - 4))       # hlen_be
SetU32LE $hdr 4  ([uint32]$ProductId)          # hwid
SetU32LE $hdr 8  ([uint32]0x02230000)          # unk1
SetU32LE $hdr 12 ([uint32]0x01010000)          # id
SetU32LE $hdr 16 ([uint32]0)                   # ch
SetU32LE $hdr 20 ([uint32]1)                   # unk2
SetU32LE $hdr 24 ([uint32]1)                   # nblk
SetU32LE $hdr 28 $cs                           # datacs
SetU32LE $hdr 32 ([uint32]0)                   # offset
SetU32LE $hdr 36 ([uint32]$raw.Length)         # upklen
SetU32LE $hdr 40 ([uint32]$blockLen)           # len
SetU32LE $hdr 44 ([uint32]0)                   # addr
SetU32LE $hdr 48 ([uint32]0)                   # uf1
SetU32LE $hdr 52 ([uint32]0)                   # fmain
SetU32LE $hdr 56 ([uint32]1)                   # fboot
SetU32LE $hdr 60 ([uint32]0)                   # uf2

$hdrCt = AesCbc $key $iv $hdr $true

# ---------------------------------------------------------------- 写出
$outPath = [System.IO.Path]::GetFullPath($Output)
$outDir = Split-Path -Parent $outPath
if (-not (Test-Path -LiteralPath $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
$all = New-Object byte[] ($hdrLen + $blockLen)
[Array]::Copy($hdrCt, 0, $all, 0, $hdrLen)
[Array]::Copy($dataCt, 0, $all, $hdrLen, $blockLen)
[System.IO.File]::WriteAllBytes($outPath, $all)

Write-Host ("  header: {0} bytes (hlen_be={1}, id=0x01010000, datacs=0x{2:X8})" -f $hdrLen, ($hdrLen-4), $cs)
Write-Host ("  输出 : {0} ({1} bytes)" -f $outPath, $all.Length) -ForegroundColor Green

# ---------------------------------------------------------------- 自检: 解回来比对
$ct = [System.IO.File]::ReadAllBytes($outPath)
$h2 = AesCbc $key $iv ($ct[0..($hdrLen-1)]) $false
$d2 = AesCbc $key $iv ($ct[$hdrLen..($ct.Length-1)]) $false
function U32([byte[]]$b,[int]$o) { [uint32]$b[$o] -bor ([uint32]$b[$o+1] -shl 8) -bor ([uint32]$b[$o+2] -shl 16) -bor ([uint32]$b[$o+3] -shl 24) }
$upk = U32 $h2 36; $ln = U32 $h2 40
$clen2 = ([uint32]$d2[0] -shl 24) -bor ([uint32]$d2[1] -shl 16) -bor ([uint32]$d2[2] -shl 8) -bor [uint32]$d2[3]
Write-Host ''
Write-Host '  自检:'
Write-Host ("    upklen={0} (期望 {1})  len={2} (期望 {3})  clen={4} (期望 {5})" -f $upk, $raw.Length, $ln, $blockLen, $clen2, $clen)

$slice = New-Object byte[] ($clen2 - 2)
[Array]::Copy($d2, 6, $slice, 0, $clen2 - 2)
$ms = New-Object System.IO.MemoryStream -ArgumentList @(, $slice)
$zs = New-Object System.IO.Compression.DeflateStream -ArgumentList $ms, ([System.IO.Compression.CompressionMode]::Decompress)
$o2 = New-Object System.IO.MemoryStream
try { $zs.CopyTo($o2) } finally { $zs.Dispose(); $ms.Dispose() }
$back = $o2.ToArray(); $o2.Dispose()

$ok = ($back.Length -eq $raw.Length)
if ($ok) { for ($i=0;$i -lt $raw.Length;$i++) { if ($back[$i] -ne $raw[$i]) { $ok = $false; break } } }
if ($ok) {
    Write-Host '    解压还原 = 输入文件, 逐字节一致' -ForegroundColor Green
    Write-Host ''
    Write-Host '  PS.FI2 打包成功, 可直接放到相机 SD 卡根目录做固件更新' -ForegroundColor Green
} else {
    Write-Host ("    还原不一致! 解出 {0} bytes" -f $back.Length) -ForegroundColor Red
    exit 1
}
Write-Host ''
