# CHDK 简体中文汉化 · Canon SX220 HS / 固件 101b

> **菜单 99.7% 中文**（350 个界面单元里 349 个），含 521 条语言条目 + 29 组枚举值，单字库方案，一套语言文件。
> 附完整的**字库生成 / 固件编译 / 固件包加密打包**工具链，以及改造渲染层的**源码补丁**。

![字库预览](docs/images/预览-字体-主用.png)

*上图是从字库里逐像素还原的 4 倍放大图（`tools/render_full_font.ps1` 生成），不是效果图。*

---

## ⚠️ 兼容性 —— 刷机前先看这一节

**只适用于 Canon PowerShot SX220 HS，固件版本 101b。**

| 情况 | 结果 |
|---|---|
| SX220HS + 固件 **101b** | ✅ 可用（本项目就是在这台机器上验证的） |
| SX220HS + 101a / 101c / 其它子版本 | ❌ **不要刷**：`PS.FI2` 包头只记录机型 PID，**没有固件版本字段**，相机会"接受"这个包并执行错版本的代码，结果通常是黑屏死机 |
| 其它机型 | ❌ 密钥组（KEYSYS）不同，相机直接拒收 |

### 怎么查自己的固件版本（不需要先装 CHDK）

这是 Canon 的服务模式，直接用相机就能看：

1. 在 SD 卡**根目录**新建一个空文件，命名为 **`ver.req`**（全小写，扩展名 `req`，内容为空）
2. 卡插回相机，**以播放模式**开机
3. **按住 `FUNC/SET` 不放**，再按一下 **`DISP`**
4. 屏幕上会显示固件版本等信息，形如 `Firmware Ver GM1.01B` → 对应的就是 **101b**
5. 看完把 `ver.req` 删掉即可

> 部分机型需要把文件命名成 `vers.req`（多个 s）才会显示更完整的信息，两个都试一下即可。

屏幕会显示类似这样的信息：

![固件版本核对](docs/images/固件版本核对.jpg)

读法：

| 屏幕上的字段 | 含义 |
|---|---|
| `P-ID:322C` | 十六进制 0x322C = **12844**，就是 `PS.FI2` 包头里的 `hwid`（机型 ID） |
| `Firmware Ver GM1.01B` | 固件子版本 —— 这里是 **101b** |

**这两行的区别就是风险的来源**：相机屏幕同时给出了机型 ID 和固件版本，
但 `PS.FI2` 包头**只有 P-ID**。所以同一机型的不同固件版本之间，包会被"接受"、不会报错，
却会执行错版本的代码。CHDK 官方对每个固件子版本单独出包，正是因为这个限制。

确认是 `1.01B`（101b）再用本项目的固件包。

> 自建固件包的风险请自行承担：它是**载入内存执行**的（不写相机 flash），
> 出错时重启即可回原厂固件；但不要在**不确定版本**的机器上试。
## 为什么这个汉化包和别的不一样

CHDK 的渲染层是**逐字节**的：一个字节 = 一个字形槽，所以一个字体文件最多 224 个字形；
扣掉 ASCII 就只剩 **128 个汉字位**。所有现成的 CHDK 汉化包都受这个限制，
只能挑最重要的菜单项翻译，其余保持英文。

本项目改掉了这个限制：

| | 常规汉化包 | 本项目 |
|---|---|---|
| 字形上限 | 224（`wTable[256]` 硬限制） | **1024** |
| 汉字数 | 128 | **531** |
| 覆盖 | 挑 100 多条目 | **521 条 + 枚举值**（机上菜单 99.7%） |
| 语言文件格式 | 单字节槽位映射 | **UTF-8** |
| 包的数量 | 双包互斥切换 | **一套，不用切** |

做法是给 RBF 字库加了 **v4 格式**（码点表 + 二分查找）并让渲染层解码 UTF-8，
补丁见 [`patches/`](patches/)。老 v3 字库仍然完全兼容。

---

## 快速使用（不需要编译）

到本仓库的 **Releases** 页面下载最新的 `CHDK-zh-sx220hs-101b-v*.zip`，
**整个解压到 SD 卡根目录**即可 —— 包里是**原版 CHDK 1.6.1 完整发行包 + 中文覆盖**，
不用再单独下载原版来合并：

```
PS.FI2                        替换原版（带 UTF-8 渲染引擎）
CHDK/FONTS/Menu-ZHFull.rbf    新增：字库（629 字形）
CHDK/LANG/chinese-full.lng    新增：语言文件（520 条中文）
CHDK/MODULES/fselect.flt      替换：文件浏览器（中文标题栏）
CHDK/MODULES/_osd_le.flt      替换：OSD 布局编辑器（中文信息条）
CHDK/SCRIPTS、SYMBOLS、…      原版其余文件（脚本/符号/其他字体，未改动）
README-zh.txt                 中文安装说明（官方 readme.txt 也保留）
```

> 卡上已经有 CHDK 的话：先备份 `CHDK/` 里自己的设置（`*.CFG`），再覆盖解压。
>**真正必需的是这三个**（其余都是可选的文档）：

```
CHDK/           文件夹（字库、语言、模块、脚本、符号表…）
DISKBOOT.BIN    引导卡方式用；走「固件更新」时用不到，但留着无害
PS.FI2          固件更新包（进 CHDK 靠它）
```

`camnotes.txt` / `changelog.txt` / `readme.txt` / `README-zh.txt` / `vers.req` 是文档与版本核对用，可留可删。

### 在相机里启用中文（顺序不能反）

1. 相机 **Menu** → 「设置/工具」页 → **Firm Upd**（固件更新）
   —— 不用选文件，相机自动读卡根目录的 `PS.FI2`；
   屏幕显示 `Update firmware version? 1.0.1.0 → 1.1.0.0`，按 **确定**，等重启进入 CHDK
2. 在相机里进入 **`CHDK Settings → Menu Settings → Language & Fonts`**
   （此时界面还是英文，所以按英文找）
   - **先** `Menu RBF Font...` → 选 **`Menu-ZHFull`**
   - **再** `Language...` → 选 **`chinese-full`**
3. 选完这两个，界面立刻变中文；退出 ALT 模式时自动写进 `CHDK.CFG`
   （**没有单独的「保存设置」菜单项**，不用找）

> 先切语言会看到一排乱码方块，因为此时渲染的还是旧字体。

固件只是载入内存执行，**不写相机 flash**；想回原厂直接重启。

细节（兼容性、回滚、自己打包）见 [`docs/07-固件包与卡上资源.md`](docs/07-固件包与卡上资源.md)。

---

## 中文显示的边界

| 区域 | 语言 | 原因 |
|---|---|---|
| 所有菜单、设置项、枚举值、文件名前缀 | **中文** | 走改造过的 RBF 渲染路径 |
| 对话框 / 消息框、调色板、跑分、游戏、日历 | 英文 | 走内置 8x16 点阵，排版与 16px 深度耦合 |

第二类不是漏翻，而是**故意保持英文**：那套排版按"字符数 × 8px"折行、按钮按 `FONT_WIDTH`
定位，塞 24px 汉字会互相压掉。详见 [`docs/05`](docs/05-编译环境与补丁.md) 与
[`tools/make_lng_release.ps1`](tools/make_lng_release.ps1)。

想要 100% 连对话框都中文，需要给消息框单独做一套 16px 汉字字库（思路见 `CHANGELOG.md`）。

---

## 目录结构

```
├── release/      发布包 zip（make_release.ps1 生成，已 gitignore → 放 GitHub Releases）
├── patches/     CHDK 1.6.1 源码补丁（渲染层 / 界面 / 枚举）
├── docs/        手册与文档
│   ├── 01-CHDK设置手册.md        按源码解析出的真实菜单树（id / 英文 / 中文 / 控件类型）
│   ├── 02-附录-全部条目对照表.md
│   ├── 03-菜单结构-实测.md
│   ├── 04-词汇对照.md
│   ├── 05-编译环境与补丁.md
│   ├── 06-FI2密钥与打包.md
│   └── 07-固件包与卡上资源.md
├── data/        数据分层：hand（手写）/ extract（解析产物）/ out（生成物）
├── tools/       生成链：选字 → 字库 → 语言文件 → 打包 → 预览
├── assets/      生成字库用的参考文件（来自 CHDK 发行包，GPL）
├── probe/       相机端 Lua 脚本（读 ROM 密钥）
├── keys.example.txt   密钥模板（真实密钥请放 keys.local.txt，已 gitignore）
└── CHANGELOG.md
```

---

## 自己生成 / 重新编译（可选）

> `dist/` 是生成产物，**不入库**（已 gitignore）。想得到发布包就跑下面这条链；
> 最后 `tools/make_release.ps1` 会把**原版 CHDK 发行包整包**拷进去再覆盖
> （需要 `-BasePackage` 指向原版包目录），产出 `release/` 里的 zip。

### 只改译文或字库（无需编译固件）

```powershell
# 1. 改 data/hand/chinese-full.lng 里的译文
# 2. 生成发布版语言文件（会剔除 8x16 界面用的条目）
powershell -File tools/make_lng_release.ps1

# 3. 重新生成字库（字体、字号、灰度阈值都可调）
powershell -File tools/build_full_font.ps1

# 4. 预览字模（不用刷机就能看效果）
powershell -File tools/render_full_font.ps1

# 5. 校验交付目录与源文件一致
powershell -File tools/stage.ps1 -Check
```

字模参数在 `build_full_font.ps1` 顶部：`-FaceName`（字型）、`-GlyphPx`（字身像素）、
`-Threshold`（灰度阈值，越大笔画越粗）、`-Dilate`（1px 膨胀，**不推荐**，细笔画会重影）。

### 重新编译固件

需要 CHDK 1.6.1 源码 + `arm-none-eabi-gcc`：

```bash
cd /path/to/CHDK
git apply -p1 <本仓库>/patches/0001-rbf-utf8-and-format-v4.patch
# … 0002 / 0003 / 0004
make PLATFORM=sx220hs PLATFORMSUB=101b OPT_USE_GCC_EABI=1 fir
```

然后打包成相机认可的固件更新包：

```powershell
# 需要 keys.local.txt（见 keys.example.txt；本仓库不提供密钥）
powershell -File tools/make_psfi2.ps1 -InputFile <CHDK>/loader/sx220hs/main.bin -Output PS.FI2
```

`make_psfi2.ps1` 自带自检：打包后解密解压，与输入逐字节比对。

---

## 文档

| 文档 | 内容 |
|---|---|
| [`docs/01-CHDK设置手册.md`](docs/01-CHDK设置手册.md) | **主手册**：按源码解析出的真实菜单树，385 项完整菜单参考（含条件编译标记） |
| [`docs/02-附录-全部条目对照表.md`](docs/02-附录-全部条目对照表.md) | 660 条语言条目中英对照 |
| [`docs/05-编译环境与补丁.md`](docs/05-编译环境与补丁.md) | 编译环境、坑、补丁说明 |
| [`docs/06-FI2密钥与打包.md`](docs/06-FI2密钥与打包.md) | `PS.FI2` 的结构、密钥与 IV 的推导、打包实现 |
| [`docs/07-固件包与卡上资源.md`](docs/07-固件包与卡上资源.md) | 发布包里有什么、怎么装、怎么回滚、怎么重新打包 |
### CHDK 发行包自带文档的译文

`docs/` 下另有 5 个 `.txt`，是 CHDK 发行包内原始文档的中文版（原文件在相机卡 `CHDK/` 里也有英文版）：

| 文件 | 内容 |
|---|---|
| `camnotes.zh-CN.txt` | 相机专属说明 / 构建信息 |
| `help.zh-CN.txt` | 相机内「新手指南」帮助屏 |
| `readme.zh-CN.txt` | CHDK 官方 README（安装、模式、常见问题） |
| `changelog.zh-CN.txt` | CHDK 上游 1.6 变更历史 |
| `scripts-readme.zh-CN.txt` | 内置示例脚本说明 |

---

## 常见问题

**Q：能让相机原生菜单也变中文吗？**
不能。CHDK 只替换自己的界面，相机原生菜单归 Canon 固件管。

**Q：字体看着有锯齿？**
20px 的 1-bit 汉字是这套固件的物理上限。想更清晰只能放大字号（行高和字库体积一起变），
或者给对话框单独做 16px 字库。

**Q：中文能不能再省内存？**
当前字库常驻约 44 KB（`629 × 72` 字节）。改成 16px 可降到约 20 KB。

**Q：密钥为什么不在仓库里？**
CHDK 官方也不把 FI2 密钥放进源码树。这里只保留**提取与推导方法**
（[`docs/06`](docs/06-FI2密钥与打包.md) + [`probe/getkey.lua`](probe/getkey.lua)），
实际值请放在本地的 `keys.local.txt`。

---

## 致谢与许可

- **[CHDK](https://chdk.fandom.com/)** — 本项目的全部改动都是它的派生作品，GPL-2.0-or-later
- 第三方素材来源、字库许可提示、源提供声明见 [`NOTICE.md`](NOTICE.md)
- 与 Canon Inc. 无关，未获其授权或认可；`Canon` / `PowerShot` 为其商标，此处仅用于说明适用机型
- 字库由 Windows 系统字体（SimHei / Tahoma）栅格化为点阵后重新打包；
  **派生位图的再分发可能受原字体许可约束**，商用请自行确认
- 本项目：**GPL-2.0-or-later**（见 [LICENSE](LICENSE)）

## 免责声明

改固件有风险，请自担。本项目生成的 `PS.FI2` 是**载入内存执行**的固件更新包，
不写相机 flash；出问题重启即可回原厂固件。请先备份卡上的原始文件。
