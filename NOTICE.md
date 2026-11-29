# 第三方内容与许可证声明（NOTICE）

本项目是 **CHDK** 的派生作品，全部改动以 **GPL-2.0-or-later** 发布（见 `LICENSE`）。

## 一、CHDK

- 上游：<https://chdk.fandom.com/> / 源码镜像 <https://github.com/Anda2012/CHDK>
- 许可证：**GNU GPL v2.0 or later**
- 本项目提供的内容：`patches/` 里的 4 个源码补丁 + 汉化数据（译文、字库生成脚本）
- **对应源码**：CHDK 上游源码 + 本仓库 `patches/`（应用方法与编译步骤见 `docs/05-编译环境与补丁.md`）
  即可完整重现发布包中的固件。按要求可提供书面源码包。

## 二、随仓库分发的 CHDK 素材

| 文件 | 来源 | 许可证 |
|---|---|---|
| `assets/Tahoma20b.rbf` | CHDK 官方发行包的菜单字体 | GPL-2.0-or-later（随 CHDK 分发） |
| `assets/english.lng` | CHDK 官方发行包的语言文件 | 同上 |
| `data/extract/menu-structure.tsv` | 由 CHDK 源码的 `CMenuItem` 表解析生成 | 同上（派生数据） |
| `docs/*.zh-CN.txt` | CHDK 发行包自带文档（readme / changelog / help / camnotes / scripts-readme）的中文翻译 | 同上（派生译文） |

## 三、字库（`Menu-ZHFull.rbf`）—— 请自行评估

`dist/CHDK/FONTS/Menu-ZHFull.rbf` 由 `tools/build_full_font.ps1` 生成，
默认字型是 **SimHei（黑体）**，即把 Windows 系统字体的字形**栅格化成点阵**后重新打包。

- 点阵字形属于原字体的**衍生数据**，多数商业字体的 EULA 限制再分发衍生字形
- 本项目**不包含**系统字体文件本体，只包含栅格化结果
- 若需完全规避这一风险：用 **SIL OFL** 许可的字体重新生成即可，例如
  [Noto Sans SC](https://fonts.google.com/noto/specimen/Noto+Sans+SC)（OFL-1.1）、思源黑体：

  ```powershell
  powershell -File tools\build_full_font.ps1 -FaceName 'Noto Sans SC' -Threshold 120
  ```

  ASCII 部分始终从 `assets/Tahoma20b.rbf` 复制（CHDK 素材，GPL），与 CJK 字型选择无关。

## 四、FI2 密钥

**本仓库不包含任何 FI2 密钥。** 运行时从本地 `keys.local.txt` 读取（已 gitignore），
取值方法见 `docs/06-FI2密钥与打包.md` 与 `probe/`。CHDK 上游同样不把密钥放进源码树。

## 五、免责声明

- 本项目与 **Canon Inc.** 无关，未获其授权或认可。
  `Canon`、`PowerShot` 是 Canon Inc. 的商标，此处仅用于说明适用机型。
- 刷写自建固件有风险，作者不对设备损坏、数据丢失或保修失效负责。
  `PS.FI2` 为**载入内存执行**的固件更新包，不写相机 flash。
- `probe/getkey.lua` 仅用于在**你自己的相机**上读取本机数据。
  使用者需自行确认所在司法辖区对规避技术措施的规定（如 DMCA §1201）。

## 六、贡献

欢迎提交译文修正、字体方案或补丁改进。提交即表示同意以 GPL-2.0-or-later 授权。
