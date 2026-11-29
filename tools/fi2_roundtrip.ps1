<#
  fi2_roundtrip.ps1 -- 用已知 KEY/IV 重新加密, 验证能否逐字节复现官方 PS.FI2
  并调用 fi2enc.exe 真正打包一次做对照
#>
param(
    [string]$Release = '',
    [string]$KeyHex  = '',
    [string]$IvHex   = '',
    [int]$ProductId  = 12844,
    [int]$Dryos      = 47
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
$here = $PSScriptRoot
$ws   = Split-Path -Parent (Split-Path -Parent $here)
if (-not $Release) { $Release = Join-Path $ws 'CHDK\sx220hs-101b-1.6.1-6355-full' }

$fi2 = [System.IO.File]::ReadAllBytes((Join-Path $Release 'PS.FI2'))
$db  = [System.IO.File]::ReadAllBytes((Join-Path $Release 'DISKBOOT.BIN'))

function HexToBytes([string]$h) {
    $h = $h -replace '[^0-9A-Fa-f]',''
    $b = New-Object byte[] ($h.Length/2)
    for ($i=0;$i -lt $b.Length;$i++) { $b[$i] = [Convert]::ToByte($h.Substring($i*2,2),16) }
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
function Slice([byte[]]$b,[int]$off,[int]$len) {
    $r = New-Object byte[] $len
    [Array]::Copy($b,$off,$r,0,$len)
    return ,$r
}

$key = RevWords (HexToBytes $KeyHex)
$iv  = HexToBytes $IvHex

Write-Host ''
Write-Host '===== 1) 解密官方 PS.FI2, 再重新加密 =====' -ForegroundColor Cyan
$hdrCt = Slice $fi2 0 64
$datCt = Slice $fi2 64 ($fi2.Length - 64)
$hdrPt = AesCbc $key $iv $hdrCt $false
$datPt = AesCbc $key $iv $datCt $false

Write-Host ("  数据块明文前 16 字节: {0}" -f (B2H (Slice $datPt 0 16)))
Write-Host ("  数据块明文末  8 字节: {0}" -f (B2H (Slice $datPt ($datPt.Length-8) 8)))

$hdrRe = AesCbc $key $iv $hdrPt $true
$datRe = AesCbc $key $iv $datPt $true
$sameHdr = (B2H $hdrRe) -eq (B2H $hdrCt)
$sameDat = (B2H $datRe) -eq (B2H $datCt)
Write-Host ("  header 重新加密一致: {0}" -f $sameHdr) -ForegroundColor $(if($sameHdr){'Green'}else{'Red'})
Write-Host ("  数据块 重新加密一致: {0}" -f $sameDat) -ForegroundColor $(if($sameDat){'Green'}else{'Red'})

# 解出原始 payload: 4 字节大端长度 + zlib 流
$clen = ([uint32]$datPt[0] -shl 24) -bor ([uint32]$datPt[1] -shl 16) -bor ([uint32]$datPt[2] -shl 8) -bor [uint32]$datPt[3]
Write-Host ("  clen = {0}" -f $clen)
$deflate = Slice $datPt 6 ($clen - 2)          # 跳过 4 字节长度 + 2 字节 zlib 头
$ms = New-Object System.IO.MemoryStream -ArgumentList @(, $deflate)
$zs = New-Object System.IO.Compression.DeflateStream -ArgumentList $ms, ([System.IO.Compression.CompressionMode]::Decompress)
$out = New-Object System.IO.MemoryStream
try { $zs.CopyTo($out) } finally { $zs.Dispose(); $ms.Dispose() }
$payload = $out.ToArray(); $out.Dispose()

$kd = [System.IO.Path]::GetFullPath((Join-Path $here '..\probe'))
if (-not (Test-Path -LiteralPath $kd)) { New-Item -ItemType Directory -Path $kd -Force | Out-Null }
$payloadPath = Join-Path $kd 'payload.bin'
[System.IO.File]::WriteAllBytes($payloadPath, $payload)

Write-Host ''
Write-Host '===== 2) 解压内容 vs 发行版 DISKBOOT.BIN =====' -ForegroundColor Cyan
Write-Host ("  解压 = {0} bytes -> {1}" -f $payload.Length, $payloadPath)
Write-Host ("  DISKBOOT.BIN = {0} bytes" -f $db.Length)
$n = [Math]::Min($payload.Length, $db.Length)
$firstDiff = -1
for ($i=0;$i -lt $n;$i++) { if ($payload[$i] -ne $db[$i]) { $firstDiff = $i; break } }
if ($firstDiff -lt 0) {
    Write-Host ("  前 {0} 字节完全一致 (DISKBOOT.BIN 尾部多 {1} 字节)" -f $n, ($db.Length - $payload.Length)) -ForegroundColor Green
    if ($db.Length -gt $payload.Length) {
        Write-Host ("    DISKBOOT 多出的字节: {0}" -f (B2H (Slice $db $payload.Length ($db.Length - $payload.Length))))
    }
} else {
    Write-Host ("  第一个差异在 0x{0:X}" -f $firstDiff) -ForegroundColor Yellow
    $e = [Math]::Min($firstDiff+15, $n-1)
    Write-Host ("    payload : {0}" -f (B2H (Slice $payload $firstDiff ($e-$firstDiff+1))))
    Write-Host ("    diskboot: {0}" -f (B2H (Slice $db $firstDiff ($e-$firstDiff+1))))
}

Write-Host ''
Write-Host '===== 3) fi2enc.exe 重新打包, 与原文件逐字节对比 =====' -ForegroundColor Cyan
$fi2enc = Join-Path $ws 'chdk-src\CHDK-master\tools\packfi2\fi2enc.exe'
if (-not (Test-Path -LiteralPath $fi2enc)) { Write-Host '  找不到 fi2enc.exe, 跳过' -ForegroundColor Yellow; return }
$outFile = Join-Path $kd 'repack-test.FI2'
if (Test-Path -LiteralPath $outFile) { Remove-Item -LiteralPath $outFile -Force }
& $fi2enc $payloadPath -p $ProductId -pv $Dryos -key $KeyHex -iv $IvHex $outFile | Out-Null
if (-not (Test-Path -LiteralPath $outFile)) { Write-Host '  打包失败' -ForegroundColor Red; return }
$rep = [System.IO.File]::ReadAllBytes($outFile)
Write-Host ("  重新打包 = {0} bytes, 官方 = {1} bytes" -f $rep.Length, $fi2.Length)

$ident = ($rep.Length -eq $fi2.Length) -and ((B2H $rep) -eq (B2H $fi2))
Write-Host ''
if ($ident) {
    Write-Host '  #### 逐字节完全一致: 打包管线 100% 可用 ####' -ForegroundColor Green
} else {
    $diffCount = 0; $firstD = -1
    $m = [Math]::Min($rep.Length,$fi2.Length)
    for ($i=0;$i -lt $m;$i++) { if ($rep[$i] -ne $fi2[$i]) { $diffCount++; if ($firstD -lt 0) { $firstD = $i } } }
    Write-Host ("  差异字节数 = {0} / {1}, 首处在 0x{2:X}" -f $diffCount, $m, $firstD) -ForegroundColor Yellow
    $r1 = AesCbc $key $iv (Slice $rep 0 64) $false
    Write-Host ("  重打包 header: {0}" -f (B2H $r1))
    Write-Host ("  官方   header: {0}" -f (B2H $hdrPt))
    # 逐字段
    function U32([byte[]]$b,[int]$o) { [uint32]$b[$o] -bor ([uint32]$b[$o+1] -shl 8) -bor ([uint32]$b[$o+2] -shl 16) -bor ([uint32]$b[$o+3] -shl 24) }
    Write-Host ("  rep : ch={0} unk2={1} nblk={2} datacs=0x{3:X8} upklen={4} len={5}" -f (U32 $r1 16),(U32 $r1 20),(U32 $r1 24),(U32 $r1 28),(U32 $r1 36),(U32 $r1 40))
    Write-Host ("  orig: ch={0} unk2={1} nblk={2} datacs=0x{3:X8} upklen={4} len={5}" -f (U32 $hdrPt 16),(U32 $hdrPt 20),(U32 $hdrPt 24),(U32 $hdrPt 28),(U32 $hdrPt 36),(U32 $hdrPt 40))
}
Write-Host ''
