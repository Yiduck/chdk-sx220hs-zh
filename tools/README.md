# tools/ — 脚本索引

全部脚本**在仓库根目录运行**（`param` 默认值已按此约定写死）。
含中文的 `.ps1` 必须存成 UTF-8 **with BOM**，改动后跑一次 `check_encoding.ps1`
（Windows PowerShell 5.1 无 BOM 时会按 GBK 解析，中文变乱码并报语法错）。

## 生成链（改译文/字库时按顺序跑）

| 脚本 | 作用 | 读 | 写 |
|---|---|---|---|
| `make_lng_release.ps1` | 由手写全量译文生成发布版语言文件（剔除 8x16 界面用的 140 条） | `data/hand/chinese-full.lng` | `data/out/chinese-full.lng` |
| `build_full_font.ps1` | 栅格化汉字生成 **RBF v4** 字库（码点表 + 位图） | `data/hand/chinese-full.lng`、`assets/Tahoma20b.rbf` | `dist/CHDK/FONTS/Menu-ZHFull.rbf` |
| `stage.ps1` | 把生成物组装成可拷进卡的 `dist/CHDK`；`-Check` 只校验是否过期 | `data/out`、`dist` | `dist/CHDK` |
| `make_release.ps1` | 打成"解压到卡根目录即用"的完整 zip：**原版 CHDK 发行包 + 我们的覆盖**（GitHub Release 附件）。需要 `-BasePackage` 指向原版包目录 | `dist/` + 原版包 | `release/*.zip` |

## 预览与校验

| 脚本 | 作用 |
|---|---|
| `render_full_font.ps1` | 把 v4 字库逐像素还原成 PNG（放大看字模，不用刷机） |
| `check_encoding.ps1` | 检查/修复 `.ps1` 的 UTF-8 BOM（`-Fix` 自动补） |

## 编译与打包

| 脚本 | 作用 |
|---|---|
| `build_chdk.ps1` | 调 `make` 编译 CHDK（自动处理工具链 PATH、`subst` 无空格路径、`OPT_USE_GCC_EABI`） |
| `make_psfi2.ps1` | 把 `loader/<机型>/main.bin` 打包成相机认可的 `PS.FI2`（自带解密自检） |
| `fi2_verify.ps1` | 从官方 `PS.FI2` 反解并验证 KEY/IV（CBC 第 2 块起与 IV 无关，可独立确认密钥） |
| `fi2_roundtrip.ps1` | 解密 → 重新加密，验证能否逐字节复现官方 `PS.FI2` |

> `build_chdk.ps1` 需要本机具备 CHDK 源码树和 ARM 工具链，路径见
> `docs/05-编译环境与补丁.md`。仓库本身不含 CHDK 源码与工具链。
>
> `make_psfi2.ps1` / `fi2_verify.ps1` / `fi2_roundtrip.ps1` 默认从
> **`keys.local.txt`** 读密钥（格式见 `keys.example.txt`）。仓库不提供密钥值。

## 文档生成（可选）

| 脚本 | 作用 |
|---|---|
| `parse_chdk_menu.ps1` | 解析 CHDK 源码的 `CMenuItem` 表 + `english.lng` → `data/extract/menu-structure.tsv` |
| `make_manual.ps1` | 生成 `docs/01-CHDK设置手册.md` |
| `make_manual_parts.ps1` | 生成 `docs/02-附录-全部条目对照表.md` 与 `docs/04-词汇对照.md` |

`parse_chdk_menu.ps1` 需要 CHDK 源码树；其余两个只用仓库内已有数据。

## `_archive/` — 历史脚本（双包时代，不再维护）

| 脚本 | 说明 |
|---|---|
| `build.ps1` | 旧方案：把汉字塞进 v3 字库的 128 个槽位（单包上限 128 字） |
| `optimize_vocab.ps1` / `check_vocab.ps1` | 旧方案的选字优化与槽位校验 |
| `make_tables.ps1` | 旧方案的对照表生成 |
| `render_mock.ps1` / `render_font.ps1` / `render_preview.ps1` | 旧方案的预览渲染 |
| `fix_recs.ps1` | 一次性修正推荐值 |
| `recon_chdk_source.ps1` | 一次性摸底 CHDK 源码结构 |
| `_patch_enums*.ps1` / `_patch_fselect.ps1` | 已合入 `patches/` 的一次性打补丁脚本 |

保留它们只是为了复现历史；正常使用不需要。
