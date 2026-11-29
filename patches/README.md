# patches/ — CHDK 1.6.1 源码改动

这些补丁把官方 CHDK 1.6.1 源码改造成"能显示 UTF-8 中文"的版本。
**汉化包本身（字库 + 语言文件）是卡上的资源，不需要改源码也能用**；
但如果要自己编译带中文支持的固件，必须打这些补丁。

## 基线

- 上游：CHDK 开发主干（`version.inc = 1.6.1`），本仓库基于 `Anda2012/CHDK` 的 Git 镜像
- 许可证：GPL-2.0-or-later（与 CHDK 一致）
- 应用目录：CHDK 源码树根（`git apply -p1` 可直接用）

```bash
cd /path/to/CHDK
git apply -p1 /path/to/patches/0001-rbf-utf8-and-format-v4.patch
git apply -p1 /path/to/patches/0002-gui-alt-helper-enums-script-guard.patch
git apply -p1 /path/to/patches/0003-fselect-utf8-title.patch
git apply -p1 /path/to/patches/0004-osd-edit-utf8-titlebar.patch
```

## 各补丁作用

### 0001 — RBF 字库支持 UTF-8 与码点映射（核心）

`lib/font/rbf_font.c`

原版渲染是**逐字节**的：一个字节 = 一个字形槽，所以一个字体最多 224 个字形，
扣掉 ASCII 只剩 128 个汉字位。本补丁：

- 新增**字库格式 v4**（`magic2 = 4`）：`hdr._unknown4` 存"码点表"文件偏移，
  表是升序 `uint16` 码点数组，查字用二分；`charFirst = 0`、`charLast = 字形数 - 1`
- `RBF_MAX_GLYPHS 1024` 取代 `wTable[256]`，宽度表改为按**字形索引**排列
- 新增 `utf8_decode()`，5 个字符串函数（`rbf_str_width` / `rbf_str_clipped_width` /
  `rbf_draw_string_c` / `rbf_draw_clipped_string` 等）改为逐码点迭代
- 缺字回退 `?` 并保持固定步进，不会把布局挤坏
- **向后兼容**：老 v3 字库仍走"连续字符区间"路径，行为不变

### 0002 — ALT 帮助面板 / 枚举值 / 脚本误触保护

`core/gui.c`

- ALT 快捷键帮助面板原来用内置 8x16 点阵（按字节画）→ 改为 RBF 字体、
  去掉字节级截断、面板占满屏宽、左列键名左对齐 / 右列描述右对齐、
  单次绘制（避免"先擦后写"造成的闪烁）、底部留出脚本名那一行
- 把 29 个硬编码枚举显示数组改成中文（`Off`→关、`Linear`→线性、`Don't`→不 …）
- 脚本运行从"快门单击即运行"改成 **600ms 内连按两下**，避免对焦后误触

### 0003 — 文件浏览器标题支持中文

`modules/gui_fselect.c`

标题是翻译过的菜单 id，原版用 8x16 画 → 乱码。改为 RBF 字体，
标题栏高度由 `FONT_HEIGHT`(16) 改为 `rbf_font_height()`(24)，
窗口高度与正文起点跟着算。

### 0004 — OSD 布局编辑器的信息条

`modules/gui_osd_edit.c`

顶部/底部那条"标题 + 坐标"信息栏改用 RBF 字体（缓冲区 64 → 96 字节）。

## 补丁之外还需要两个文件（不是补丁，需手工放置）

### 1. `platform/fi2.inc` — FI2 密钥（**本仓库不提供密钥值**）

CHDK 官方就不把密钥放进源码树（见 `platform/fi2.inc.txt` 的说明）。
要生成 `PS.FI2`（固件更新包）必须自己填：

```make
ifeq ($(KEYSYS), d4c)
FI2KEY=<16 字节，相机 ROM 0xFFFF3610 处的原始顺序>
FI2IV =<16 字节，用已知明文从官方 PS.FI2 反推>
endif
```

取值方法见仓库 `docs/06-FI2密钥与打包.md`（用自己的相机读 ROM + 反推 IV）。
模板见 `fi2.inc.example`。

> 没有密钥也能编译，只是出不了 `PS.FI2`；`bin/DISKBOOT.BIN`（引导卡方式）不需要密钥。

### 2. `localbuildconf.inc` — 用新版 GCC 编译

`arm_rules.inc` 的 GCC 版本白名单只到 10。用 GCC 11+ 时加一行即可（不改源码）：

```make
DISABLE_GCC_VERSION_CHECK=1
```

## 编译

```bash
make PLATFORM=sx220hs PLATFORMSUB=101b OPT_USE_GCC_EABI=1 fir
```

产物：
- `loader/sx220hs/main.bin` — 裸固件，**打 `PS.FI2` 用这个**
- `bin/DISKBOOT.BIN` — 已经 `dancingbits` 编码，用于引导卡，**不能**打 `PS.FI2`

打包成 `PS.FI2` 见 `tools/make_psfi2.ps1`。
