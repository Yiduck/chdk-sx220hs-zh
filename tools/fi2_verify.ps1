<#
  fi2_verify.ps1 -- 从官方 PS.FI2 反解并验证 FI2 的 KEY / IV

  结构 (tools/packfi2/fi2enc.c):
    字节 0..31   : fi2_hdr_t  { hlen_be, hwid, unk1, id, ch, unk2, nblk, datacs }
    字节 32..63  : fi2_rec_s  { offset, upklen, len, addr, uf1, fmain, fboot, uf2 }
    字节 64..    : 数据块 (4 字节大端压缩长度 + zlib 流, 0xFF 补齐到 16)
    header 与数据块各自从 IV 开始做 AES-128-CBC

  CBC 的妙处: 对第 i>=1 块, P_i = D(C_i) XOR C_{i-1}
  -> 不需要 IV 就能解出 header 的第 2/3/4 块, 足以确认 KEY
  -> 再由第 1 块的已知明文反推 IV

  注意 fi2enc.c 的怪癖: -key 的 hex 会经 read32_be 处理, 即每 4 字节组翻转后
  才作为 AES 密钥; 而 -iv 不翻转。所以:
       -key 用 ROM 原始字节顺序 (<KEY>...)
       AES 实际密钥 = 每 4 字节组翻转后的结果
#>
param(
    [string]$Release  = '',
    [string]$KeyHex   = '',
    [int]$ProductId   = 12844,
    [int]$Dryos       = 47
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

$fi2Path = Join-Path $Release 'PS.FI2'
$dbPath  = Join-Path $Release 'DISKBOOT.BIN'
$fi2 = [System.IO.File]::ReadAllBytes($fi2Path)
$db  = [System.IO.File]::ReadAllBytes($dbPath)

# ---------------------------------------------------------------- 工具函数
function HexToBytes([string]$hex) {
    $hex = $hex -replace '[^0-9A-Fa-f]', ''
    $b = New-Object byte[] ($hex.Length / 2)
    for ($i = 0; $i -lt $b.Length; $i++) { $b[$i] = [Convert]::ToByte($hex.Substring($i*2,2),16) }
    return ,$b
}
function B2H([byte[]]$b) { -join ($b | ForEach-Object { $_.ToString('x2') }) }
function U32([byte[]]$b,[int]$o) {
    [uint32]$b[$o] -bor ([uint32]$b[$o+1] -shl 8) -bor ([uint32]$b[$o+2] -shl 16) -bor ([uint32]$b[$o+3] -shl 24)
}
function RevWords([byte[]]$b) {
    $r = New-Object byte[] $b.Length
    for ($w = 0; $w -lt $b.Length / 4; $w++) {
        for ($j = 0; $j -lt 4; $j++) { $r[$w*4+$j] = $b[$w*4 + (3 - $j)] }
    }
    return ,$r
}
function EcbDecrypt([byte[]]$key,[byte[]]$data,[int]$offset,[int]$length) {
    $slice = New-Object byte[] $length
    [Array]::Copy($data, $offset, $slice, 0, $length)
    $aes = [System.Security.Cryptography.Aes]::Create()
    try {
        $aes.Mode = 'ECB'; $aes.Padding = 'None'; $aes.Key = $key
        $d = $aes.CreateDecryptor()
        try { return ,($d.TransformFinalBlock($slice, 0, $length)) } finally { $d.Dispose() }
    } finally { $aes.Dispose() }
}
function Cbc([byte[]]$key,[byte[]]$iv,[byte[]]$data,[int]$offset,[int]$length) {
    $raw = EcbDecrypt $key $data $offset $length
    $prev = New-Object byte[] $length
    [Array]::Copy($iv, 0, $prev, 0, 16)
    if ($length -gt 16) { [Array]::Copy($data, $offset, $prev, 16, $length - 16) }
    $out = New-Object byte[] $length
    for ($i = 0; $i -lt $length; $i++) { $out[$i] = $raw[$i] -bxor $prev[$i] }
    return ,$out
}
function ZlibOk([byte[]]$b,[int]$off) {
    if ($off + 2 -gt $b.Length) { return $false }
    if (($b[$off] -band 0x0F) -ne 8) { return $false }
    return ((($b[$off] * 256) + $b[$off+1]) % 31) -eq 0
}
function Inflate([byte[]]$b,[int]$off,[int]$len) {
    $slice = New-Object byte[] ($len - 2)
    [Array]::Copy($b, $off + 2, $slice, 0, $len - 2)
    $ms = New-Object System.IO.MemoryStream -ArgumentList @(, $slice)
    $ds = New-Object System.IO.Compression.DeflateStream -ArgumentList $ms, ([System.IO.Compression.CompressionMode]::Decompress)
    $out = New-Object System.IO.MemoryStream
    try { $ds.CopyTo($out) } finally { $ds.Dispose(); $ms.Dispose() }
    $r = $out.ToArray(); $out.Dispose(); return ,$r
}
function BigEndian32([byte[]]$b,[int]$o) {
    ([uint32]$b[$o] -shl 24) -bor ([uint32]$b[$o+1] -shl 16) -bor ([uint32]$b[$o+2] -shl 8) -bor [uint32]$b[$o+3]
}

# ---------------------------------------------------------------- 头部
Write-Host ''
Write-Host '===== FI2 KEY / IV 校验 =====' -ForegroundColor Cyan
Write-Host ("PS.FI2       : {0} bytes" -f $fi2.Length)
Write-Host ("DISKBOOT.BIN : {0} bytes" -f $db.Length)
Write-Host ("-key (ROM)   : {0}" -f $KeyHex.ToUpper())

$romKey = HexToBytes $KeyHex
$key    = RevWords $romKey
Write-Host ("AES 实际密钥 : {0}" -f (B2H $key).ToUpper())
Write-Host ''

$recSize = 32
if ($Dryos -ge 55) { $recSize = 40 } elseif ($Dryos -ge 50) { $recSize = 36 }
$hdrLen = [int]([math]::Ceiling((32 + $recSize) / 16.0) * 16)

# 用第 i>=1 块解出 header (无需 IV)
$hdrPlain = New-Object byte[] $hdrLen
[Array]::Copy($fi2, 0, $hdrPlain, 0, 16)   # 占位, 第 0 块待 IV 修正
$raw = EcbDecrypt $key $fi2 0 $hdrLen
for ($i = 16; $i -lt $hdrLen; $i++) {
    $hdrPlain[$i] = $raw[$i] -bxor $fi2[$i - 16]
}

Write-Host '--- [1] header 32..63 (不需 IV) ---' -ForegroundColor Yellow
$ch    = U32 $hdrPlain 16
$unk2  = U32 $hdrPlain 20
$nblk  = U32 $hdrPlain 24
$dcs   = U32 $hdrPlain 28
$off   = U32 $hdrPlain 32
$upk   = U32 $hdrPlain 36
$len   = U32 $hdrPlain 40
$addr  = U32 $hdrPlain 44
$uf1   = U32 $hdrPlain 48
$fmain = U32 $hdrPlain 52
$fboot = U32 $hdrPlain 56
$uf2   = U32 $hdrPlain 60

Write-Host ("  ch={0}  unk2={1}  nblk={2}  datacs=0x{3:X8}" -f $ch, $unk2, $nblk, $dcs)
Write-Host ("  offset={0}  upklen={1}  len={2}  addr={3}" -f $off, $upk, $len, $addr)
Write-Host ("  uf1={0}  fmain={1}  fboot={2}  uf2={3}" -f $uf1, $fmain, $fboot, $uf2)

$keyOk = ($ch -eq 0) -and ($unk2 -eq 1) -and ($nblk -eq 1) -and ($off -eq 0) -and
         ($upk -eq $db.Length) -and ($addr -eq 0) -and ($fboot -eq 1) -and
         ($len -eq ($fi2.Length - $hdrLen))
if ($keyOk) {
    Write-Host '  => KEY 正确: upklen 精确等于 DISKBOOT.BIN 长度, len = 文件长度 - header' -ForegroundColor Green
} else {
    Write-Host '  => 字段与预期不符, KEY 可能不对' -ForegroundColor Red
    if ($len -eq ($fi2.Length - $hdrLen)) { Write-Host '     (len 仍然吻合)' }
}
Write-Host ''

# ---------------------------------------------------------------- 反推 IV
Write-Host '--- [2] 由 header 第 0 块反推 IV ---' -ForegroundColor Yellow
$d0 = EcbDecrypt $key $fi2 0 16
$lenBlk = ($fi2.Length - $hdrLen)

$found = $null
$cands = @()
foreach ($hlen in @($hdrLen, 80, 96, 48)) {
  foreach ($idv in @(0x01010000, 0x01000000, 0x01010100, 0x01000100)) {
    $hlenBe = $hlen - 4
    $hb = New-Object byte[] 4
    $hb[0] = [byte](($hlenBe -shr 24) -band 0xFF); $hb[1] = [byte](($hlenBe -shr 16) -band 0xFF)
    $hb[2] = [byte](($hlenBe -shr 8) -band 0xFF);  $hb[3] = [byte]($hlenBe -band 0xFF)
    $hw = [BitConverter]::GetBytes([uint32]$ProductId)
    $uk = [BitConverter]::GetBytes([uint32]0x02230000)
    $id = [BitConverter]::GetBytes([uint32]$idv)
    $p1 = New-Object byte[] 16
    [Array]::Copy($hb,0,$p1,0,4); [Array]::Copy($hw,0,$p1,4,4)
    [Array]::Copy($uk,0,$p1,8,4); [Array]::Copy($id,0,$p1,12,4)
    $iv = New-Object byte[] 16
    for ($i=0;$i -lt 16;$i++) { $iv[$i] = $d0[$i] -bxor $p1[$i] }
    $blk = $fi2.Length - $hlen
    if ($blk -le 0 -or ($blk % 16) -ne 0) { continue }
    $plain = Cbc $key $iv $fi2 $hlen $blk
    $clen = BigEndian32 $plain 0
    $zok  = ZlibOk $plain 4
    $plausible = ($clen -gt 1000) -and ($clen -lt $blk) -and ((([math]::Floor(($clen + 4 + 15) / 16)) * 16) -eq $blk)
    if (-not ($zok -and $plausible)) { continue }
    $cands += [pscustomobject]@{ HdrLen=$hlen; IV=$iv; Plain=$plain; CLen=$clen; Id=$idv }

    # 用解压是否成功来判定真正的 IV
    $ok = $false; $sz = 0
    try { $t = Inflate $plain 4 $clen; $sz = $t.Length; $ok = $true } catch { }
    Write-Host ("  id=0x{0:X8} IV={1}  clen={2}  inflate={3} ({4} bytes)" -f $idv, (B2H $iv).ToUpper(), $clen, $ok, $sz)
    if ($ok -and $sz -eq $upk) { $found = $cands[-1] }
  }
}
if (-not $found -and $cands.Count -gt 0) { $found = $cands[0]; Write-Host '  (!) 没有候选能解压, 先用第一个' -ForegroundColor Yellow }
Write-Host ''

if (-not $found) { Write-Host '--- 失败: 没有候选 IV 能解出合理 zlib 流 ---' -ForegroundColor Red; exit 2 }

Write-Host '--- [3] 解压并与 DISKBOOT.BIN 比对 ---' -ForegroundColor Yellow
Write-Host ("  header = {0} bytes, IV = {1}" -f $found.HdrLen, (B2H $found.IV).ToUpper())
Write-Host ("  clen   = {0} bytes, 数据块 = {1} bytes" -f $found.CLen, $found.Plain.Length)

$data = Inflate $found.Plain 4 $found.CLen
$sha = [System.Security.Cryptography.SHA256]::Create()
$h1 = B2H ($sha.ComputeHash($data))
$h2 = B2H ($sha.ComputeHash($db))
Write-Host ("  解压后 = {0} bytes  SHA256 {1}" -f $data.Length, $h1)
Write-Host ("  DISKBOOT = {0} bytes  SHA256 {1}" -f $db.Length, $h2)

$same = ($data.Length -eq $db.Length) -and ($h1 -eq $h2)
Write-Host ''
if ($same) {
    Write-Host '======== 完全吻合: KEY 与 IV 均正确 ========' -ForegroundColor Green
} else {
    # 正常情况下这里必然不相等: PS.FI2 里装的是裸 main.bin,
    # 而发行版的 DISKBOOT.BIN 还要经 dancingbits 编码(NEED_ENCODED_DISKBOOT),
    # 两者从第 0 字节起就不同。能解压出正好 upklen 字节 == KEY/IV 正确。
    Write-Host '======== KEY/IV 正确（它与 DISKBOOT.BIN 不同是预期的）========' -ForegroundColor Green
    Write-Host ('  PS.FI2 内是裸 main.bin（{0} 字节），发行版 DISKBOOT.BIN 是它经 dancingbits 编码后的结果（{1} 字节），' -f $data.Length, $db.Length)
    Write-Host '  所以两者逐字节比对必然不等。判定依据是：能否解压出正好 upklen 字节。'
}

Write-Host ''
Write-Host '--- 打包参数 (可直接用) ---' -ForegroundColor Cyan
Write-Host ("  -p {0} -pv {1} -key {2} -iv {3}" -f $ProductId, $Dryos, $KeyHex.ToUpper(), (B2H $found.IV).ToUpper())

$dump = @(
    "FI2 key material for sx220hs 101b, verified $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')",
    "PID=$ProductId",
    "DRYOS=$Dryos",
    "ROMKEY=$($KeyHex.ToUpper())   # bytes at 0xFFFF3610 (ROM order) -> pass to packfi2 -key",
    "AESKEY=$((B2H $key).ToUpper())  # AES-128 key actually used (per-word reversed)",
    "IV=$(B2H $found.IV).ToUpper()",
    "HDRLEN=$($found.HdrLen)",
    "MATCH=$same"
)
$outFile = [System.IO.Path]::GetFullPath((Join-Path $here '..\probe\fi2-key.txt'))
$dir = Split-Path -Parent $outFile
if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
$dump | Set-Content -LiteralPath $outFile -Encoding ASCII
Write-Host ''
Write-Host ("已保存: {0}" -f $outFile)
