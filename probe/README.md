# probe\ 相机端探测与密钥材料

这里放**在相机上运行**的脚本，以及从相机读出来的密钥记录。不是给人装的资源，别往 SD 卡根目录拷。

## `getkey.lua` — 读 ROM 里的 FI2 密钥

CHDK 的 Lua 有 `peek()`，可以直接读 ROM（`Debug → Memdump` 不行，它把地址限制在 RAM 范围内）。
脚本逐字节打印 `0xFFFF3610` 附近的 16 字节，按 3 页输出，每页按任意键翻页（相机控制台只有约 34 字符宽，不翻页会被滚掉）。

用法：

1. 拷到卡上 `CHDK\SCRIPTS\` 下
2. 相机进 CHDK → `<ALT>` 模式 → `Scripts` → 选 `getkey.lua` → 运行
3. 每页拍一张照片

输出形如：

```
FFFF3610
<KEY>E3B71B
ADD3C782CF725D70
```

## `fi2-key.txt` — 读出来的结果

```
PID=12844
DRYOS=47
ROMKEY=<KEY：0xFFFF3610 处的 16 字节，按 ROM 原始顺序>   # 0xFFFF3610 处，ROM 字节顺序 → 传给 packfi2 -key
AESKEY=<AES 实际密钥：ROM 字节每 4 字节组翻转>   # 实际用于 AES-128 的密钥（每 4 字节组翻转）
IV=<IV：由已知明文反推得到>
```

由 `tools\fi2_verify.ps1` 自动写入。完整推导（为什么 IV 不用猜、如何验证）见
`docs\06-FI2密钥与打包.md`。

> 这些值的作用范围是 **KEYSYS=d4c** 这一组机型，不是本机独有；但因为同一个 `KEYSYS` 共享，
> 换到别的 d4c 机型上大概率也能用。
