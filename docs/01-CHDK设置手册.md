# CHDK 1.6.1 设置手册（Canon SX220HS / fw 101b / build 6355）

**机型**：Canon PowerShot SX220 HS（P-ID 322C）　**固件**：101b

**这份手册的层级是从源码解析出来的**，不是猜的：`core\gui.c` 里的 `CMenuItem` / `CMenu` 定义 + `core\gui_lang.h` 的 id + 包里的 `english.lng`。所以章节顺序、嵌套关系、每个条目在哪个子菜单下，都和机上一一对应。

**怎么读**
- 每个 `##` 是一个顶层菜单项，`###` 是它下面的子菜单，表格里的行按源码里的先后顺序排。
- `英文` 列是相机上实际显示的标签；`中文` 列是本汉化包采用的译名（未列出的条目在机上仍显示英文）。
- `†` 标记的条目在 `#if` 条件编译块里 —— 是否真的有这一项取决于平台宏，**看不到就是没编译进来**。


---

## 0. 先搞清楚：CHDK 和原厂固件怎么切换

**本手册按 PS.FI2「固件更新」方式编排**（不是 `DISKBOOT.BIN` 引导卡方式）：

| 概念 | 含义 | 操作 |
|---|---|---|
| **ALT 模式** | CHDK 内部"接管键盘"的状态 | 按**播放键**开关（SX220HS，见 `camnotes`） |
| **CHDK 是否加载** | 正常开机 = 纯原厂固件；从相机菜单执行「固件更新」载入 `PS.FI2` 才进 CHDK | Menu → 设置/工具 → **固件更新**；回原厂 → **关机重启** |

由此带来的实际差别：

1. **每次进 CHDK 都是全新加载**，参数从卡上的 `CHDK.CFG` 恢复。`保存设置` 决定"下次进 CHDK 继承什么"；`启动时关强制` 建议开。
2. **不存在"退出 ALT 还在存 RAW"** —— 那是引导卡方式的坑。
3. `Make Card Bootable...` 只用于引导卡方式，此模式下无需使用。
4. `PS.FI2` 必须与固件匹配（101b）。**更新过程中别断电、别拔卡**。
   「固件更新」不需要也不能手动选文件：相机固定读卡根目录的 `PS.FI2`，
   屏幕显示 `Update firmware version? 1.0.1.0 → 1.1.0.0`，按 **确定** 后重启即进入 CHDK。
   （右侧 `1.1.0.0` 是 CHDK 包内固定的版本标识，不是相机版本。）
5. 卡上的 `CHDK/` 每次载入重新读取，换汉化包只要换卡上文件。

---

---

## 1. Enhanced Photo Operations 「增强照片操作」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 342 | Disable Overrides | 「关强制」 | 枚举 · No / Yes |
| 343 | Include AutoIso & Bracketing? | 「  含自动ISO和包围？」 | 开关 |
| 298 | Override Tv     type -> | 「强制Tv     类型 ->」 | — |
| 240 | Ev Step Value | 「  EV步长」 | 开关+数值 |
| 242 | Override Av † | 「强制Av」 | 开关+数值 |
| 243 | Override ISO | 「强制ISO」 | 开关+数值 |
| 245 | Override Subj. Dist. | 「强制主体距离」 | 开关+数值 |
| 350 | Enable Fast Ev switch? | 「开快速EV切换？」 | 开关+数值 |
| 438 | Auto Flash + Exp. Comp. | 「自动闪光加曝光补偿」 | 开关+数值 |
| 453 | Manual Flash + Power | 「手动闪光加强度」 | 开关+数值 |
| 437 | ONLY in video † | 「   仅录像」 | 开关 |
| 423 | Rear curtain flash sync † | 「后帘闪光同步」 | 开关 |
| 626 | Hotshoe override † | 「热靴强制」 | 枚举 |
| 284 | ND filter state † | 「减光镜状态」 | 枚举 · Off / In / Out |
| 206 | Dark Frame Subtraction | 「暗帧扣除」 | 枚举 · Auto / Off / On |
| 454 | Override JPEG Quality † | 「强制JPEG画质」 | 枚举 · Sup.Fine / Fine / Normal / Off |
| 248 | Bracketing in Continuous Mode | 「连拍模式包围曝光」 | 子菜单 |
| 322 | Custom Auto ISO | 「自定义自动ISO」 | 子菜单 |
| 366 | Custom curves † | 「自定义曲线」 | 子菜单 |
| 264 | Disable Overrides on Startup | 「启动时关强制」 | 开关 |
| 12 | Back | 「返回」 | 返回 |

### Bracketing in Continuous Mode 「连拍模式包围曝光」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 249 | TV Bracketing | 「快门包围曝光」 | 枚举 · Off / 1/3 Ev / 2/3 Ev / 1 Ev / 1 1/3Ev / 1 2/3Ev / 2 Ev / 2 1/3Ev / 2 2/… |
| 250 | AV Bracketing † | 「光圈包围曝光」 | 枚举 · Off / 1/3 Ev / 2/3 Ev / 1 Ev / 1 1/3Ev / 1 2/3Ev / 2 Ev / 2 1/3Ev / 2 2/… |
| 253 | Subj. Dist. Bracket (mm) | 「主体距离包围(mm)」 | 开关+数值 |
| 251 | ISO Bracketing | 「ISO包围曝光」 | 开关+数值 |
| 255 | Bracketing Type | 「包围曝光类型」 | 枚举 · +/- / - / + / -/+ |
| 275 | Disable Bracketing on Startup | 「启动时关包围曝光」 | 开关 |
| 415 | Add RAW suffix | 「加RAW后缀」 | 开关 |
| 12 | Back | 「返回」 | 返回 |

### Custom Auto ISO 「自定义自动ISO」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 323 | Enable Custom Auto ISO | 「开自定义自动ISO」 | 开关 |
| 324 | Minimum Shutter speed | 「最低快门速度」 | 枚举 · Auto / 1/2 / 1/4 / 1/6 / 1/8 / 1/15 / 1/30 / 1/60 / 1/125 / 1/250 / 1/50… |
| 325 | User Factor (1/FL/factor) | 「用户系数(1/FL/系数)」 | 整数 1–8 |
| 326 | IS Factor (Tv*factor) † | 「IS系数(Tv*系数)」 | 整数 1–8 |
| 329 | Min ISO | 「最小ISO」 | 整数 10–200 |
| 328 | Max ISO AUTO | 「最大ISO AUTO」 | 整数 10–3200 |
| 327 | Max ISO HI † | 「最大ISO HI」 | 整数 200–3200 |
| 546 | Fallback Min. Shutter Speed | 「回退最低快门速度」 | 枚举 · Off / 1 / 1/2 / 1/4 / 1/6 / 1/8 / 1/12 / 1/15 / 1/20 / 1/25 / 1/30 / 1/4… |
| 547 | Fallback Max ISO | 「回退最大ISO」 | 整数 100–3200 |
| 548 | OverExposure Compensation | 「过曝补偿」 | 枚举 · Off / -1/3 Ev / -2/3 Ev / -1 Ev / -1 1/3Ev / -1 2/3Ev / -2 Ev |
| 40 | OverExposure Threshold | 「过曝阈值」 | 整数 0–32 |
| 549 | OverExposed Pixel Percentage | 「过曝像素百分比」 | 整数 1–20 |
| 12 | Back | 「返回」 | 返回 |

### Custom curves 「自定义曲线」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 368 | Enable curve † | 「开曲线」 | — |
| 367 | Load curve profile... † | 「载入曲线配置...」 | 命令 |
| 12 | Back † | 「返回」 | 返回 |

---

## 2. Video Parameters 「视频参数」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 235 | Video Mode † | 「视频模式」 | 枚举 · Default / Quality |
| 236 | Video Bitrate † | 「视频码率」 | — |
| 237 | Video Quality † | 「视频画质」 | 整数 1–99 |
| 485 | Video without time limit † | 「录像不限时」 | 开关 |
| 349 | Clear videoparams on Start? † | 「启动时清空视频参数？」 | 开关 |
| 395 | Fast Video Control? † | 「快速视频控制？」 | 开关 |
| 398 | Video Quality Control? † | 「视频画质控制？」 | 开关 |
| 310 | Enable Optical Zoom † | 「开光学变焦」 | 开关 |
| 335 | Mute during zooming † | 「变焦时静音」 | 开关 |
| 382 | AF key † | 「AF键」 | — |
| 346 | Show remaining videotime? | 「显示剩余录像时间？」 | 枚举 · Don't / hh:mm:ss / KB/s / both |
| 347 | Refreshrate (~sec) | 「  刷新率（约秒）」 | 整数 1–20 |
| 12 | Back | 「返回」 | 返回 |

---

## 3. RAW (digital negative) 「RAW」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 14 | Save RAW | 「保存RAW」 | 开关 |
| 389 | Exceptions | 「例外」 | 子菜单 |
| 16 | Only First RAW in Series | 「仅连拍首张RAW」 | 开关 |
| 17 | RAW File Folder | 「RAW文件夹」 | 枚举 |
| 18 | RAW File Prefix | 「RAW文件名前缀」 | 枚举 |
| 19 | RAW File Extension | 「RAW扩展名」 | 枚举 |
| 402 | RAW operations prefix | 「RAW操作前缀」 | 枚举 |
| 403 | RAW operations extension | 「RAW操作扩展名」 | 枚举 |
| 266 | RAW develop | 「RAW显影」 | 命令 |
| 336 | Manual bad pixel removal | 「手动坏点去除」 | 枚举 |
| 425 | RAW buffer cached | 「RAW缓冲已缓存」 | 开关 |
| 427 | Show raw saving time † | 「显示RAW保存时间」 | 开关 |
| 0 |  |  | — |
| 424 | DNG format | 「DNG格式」 | 开关 |
| 439 | 'DNG' file extension | 「'DNG'文件扩展名」 | 开关 |
| 553 | DNG version | 「DNG版本」 | — |
| 625 | DNG Crop Size | 「DNG裁切尺寸」 | — |
| 459 | Create badpixel.bin | 「创建badpixel.bin」 | 命令 |
| 440 | DNG visible via USB † | 「DNG经USB可见」 | 开关 |
| 12 | Back | 「返回」 | 返回 |

### RAW Exceptions Menu 「RAW例外菜单」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 345 | Disable @ Video Rec? † | 「录像时关@？」 | 开关 |
| 385 | Disable Raw @ Sports † | 「运动模式关RAW」 | 开关 |
| 386 | Disable Raw @ Burst | 「连拍模式关RAW」 | 开关 |
| 388 | Disable Raw @ Timer | 「定时模式关RAW」 | 开关 |
| 435 | Disable Raw @ EdgerOverlay | 「边缘叠加时关RAW」 | 开关 |
| 436 | Disable Raw @ Auto Mode | 「自动模式关RAW」 | 开关 |
| 387 | Disable Raw @ EV Bracketing † | 「EV包围时关RAW」 | 开关 |
| 391 | Warn when Exception? | 「例外时警告？」 | 开关 |
| 12 | Back | 「返回」 | 返回 |

---

## 4. Edge overlay (panorama tool) 「边缘叠加」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 372 | Enable edge overlay | 「开边缘叠加」 | 开关 |
| 456 | Filter edges | 「边缘滤波」 | 开关 |
| 422 | Panorama Mode | 「全景模式」 | 枚举 · Off / Right / Down / Left / Up / Free |
| 458 | Pano overlap (%) | 「   全景重叠（%）」 | 整数 0–100 |
| 457 | Always show | 「总是显示」 | 开关 |
| 373 | Edge overlay threshold | 「边缘叠加阈值」 | 整数 0–255 |
| 419 | Enable in Play | 「回放时开」 | 开关 |
| 418 | Save Edge Overlay | 「保存边缘叠加」 | 命令 |
| 421 | Load+Set Zoom | 「载入并设变焦」 | 开关 |
| 417 | Load Edge Overlay | 「载入边缘叠加」 | 命令 |
| 12 | Back | 「返回」 | 返回 |

---

## 5. Histogram (exposure graph) 「直方图」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 30 | Show Live Histogram | 「显示实时直方图」 | 枚举 · Don't / Always / Rec / Shoot |
| 31 | Histogram Layout | 「直方图布局」 | 枚举 · RGB / Y / RGB Y / R G B / RGB all / Y all / Blend / Blend Y |
| 32 | Histogram Mode | 「直方图模式」 | 枚举 · Linear / Log |
| 33 | Show Histogram Over/Under EXP | 「直方图显示过/欠曝」 | 开关 |
| 34 | Ignore Boundary Peaks | 「忽略边界峰值」 | 整数 0–32 |
| 35 | Auto Magnify | 「自动放大」 | 开关 |
| 285 | Show Histo Ev Grid | 「显示直方图EV网格」 | 开关 |
| 12 | Back | 「返回」 | 返回 |

---

## 6. Zebra (show over & under exposure) 「斑马线」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 37 | Draw Zebra | 「绘制斑马线」 | 开关 |
| 38 | Zebra Mode | 「斑马线模式」 | 枚举 · Blink 1 / Blink 2 / Blink 3 / Solid / Zebra 1 / Zebra 2 |
| 39 | UnderExposure Threshold | 「欠曝阈值」 | 整数 0–32 |
| 40 | OverExposure Threshold | 「过曝阈值」 | 整数 0–32 |
| 41 | Restore Original Screen | 「恢复原屏幕」 | 开关 |
| 42 | Restore OSD | 「恢复屏显」 | 开关 |
| 43 | Draw Over Zebra | 「叠加斑马线」 | 枚举 · Nothing / Histo / OSD |
| 283 | RGB zebra (overexp. only) | 「RGB斑马线（仅过曝）」 | 开关 |
| 12 | Back | 「返回」 | 返回 |

---

## 7. Script (program your camera) 

*(此菜单由代码动态生成，条目取决于运行时状态)*

---

## 8. CHDK Settings 「CHDK设置」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 3 | OSD Settings | 「屏显设置」 | 子菜单 |
| 27 | OSD Layout Editor | 「屏显布局编辑」 | 命令 |
| 7 | Color Settings | 「颜色设置」 | 子菜单 |
| 554 | Menu Settings | 「菜单设置」 | 子菜单 |
| 203 | Grid | 「网格」 | 子菜单 |
| 487 | GPS Settings † | 「GPS设置」 | 子菜单 |
| 376 | Remote Parameters † | 「遥控参数」 | 子菜单 |
| 580 | Enable Half-Press Shortcut Keys | 「开半按快捷键」 | 开关 |
| 638 | Enable RAW Toggle Shortcut Key | 「开RAW切换快捷键」 | — |
| 73 | Show Splash Screen on Load | 「载入时显示启动画面」 | 开关 |
| 401 | Startup sound | 「启动声音」 | 开关 |
| 74 | Use Zoom Buttons for MF † | 「变焦键用于手动对焦」 | 开关 |
| 75 | <ALT> Mode Button † | 「<ALT>模式键」 | — |
| 575 | ON/OFF button in <ALT> mode † | 「<ALT>模式下的ON/OFF键」 | — |
| 552 | Disable Zoom Assist button † | 「关变焦辅助键」 | 开关 |
| 187 | Disable LCD Off | 「禁止LCD关闭」 | — |
| 10 | Reset Options to Default... | 「重置选项为默认...」 | 命令 |
| 12 | Back | 「返回」 | 返回 |

### OSD 「OSD」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 21 | Show OSD | 「显示屏显」 | 开关 |
| 344 | Hide in ? | 「  隐藏于？」 | 枚举 · Don't / In Playback / On Disp Press / Both |
| 101 | Rotate OSD | 「旋转屏显」 | 开关 |
| 22 | Show State Displays | 「显示状态信息」 | 开关 |
| 397 | Show temperature? | 「显示温度？」 | 枚举 · Off / Optical / CCD / Battery / all |
| 416 | in Fahrenheit | 「  华氏温度」 | 开关 |
| 466 | Show USB info | 「显示USB信息」 | 枚举 · Off / Icon / Text |
| 220 | Miscellaneous Values | 「杂项数值」 | 子菜单 |
| 211 | DOF Calculator | 「景深计算器」 | 子菜单 |
| 318 | Raw | 「RAW」 | 子菜单 |
| 28 | Battery | 「电池」 | 子菜单 |
| 320 | Filespace | 「剩余空间」 | 子菜单 |
| 311 | Clock | 「时钟」 | 子菜单 |
| 272 | Show OSD in Review Mode | 「回放模式显示屏显」 | 开关 |
| 274 | Show Hidden Files | 「显示隐藏文件」 | 开关 |
| 462 | Touchscreen overrides † | 「触摸屏强制」 | 子菜单 |
| 12 | Back | 「返回」 | 返回 |

### Miscellaneous Values 「杂项数值」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 23 | Show Misc Values | 「显示杂项数值」 | 枚举 · Don't / Always / Shoot |
| 297 | Show values in video | 「录像时显示数值」 | 开关 |
| 222 | Show Zoom | 「显示变焦」 | 开关 |
| 24 | Zoom Value | 「 变焦值」 | 枚举 · X / FL / EFL |
| 302 | Adapter Lens Scale, 100=1x | 「 转接镜倍率,100=1x」 | 整数 0–1000 |
| 223 | Show 'Real' Aperture | 「显示实际光圈」 | 开关 |
| 224 | Show 'Real' ISO | 「显示实际ISO」 | 开关 |
| 225 | Show 'Market' ISO | 「显示标称ISO」 | 开关 |
| 226 | Show ISO only in AutoISO Mode | 「 仅自动ISO模式显示ISO」 | 开关 |
| 227 | Show Set Exposure Ev (Tv+Av) | 「显示曝光设定EV(Tv+Av)」 | 开关 |
| 228 | Show Measured Ev (Bv+Sv) | 「显示实测EV(Bv+Sv)」 | 开关 |
| 229 | Show Set Bv (Brightness Value) | 「显示设定Bv（亮度值）」 | 开关 |
| 230 | Show Measured Bv | 「显示实测Bv」 | 开关 |
| 231 | Show Overexp. Value (No Flash!) | 「显示过曝值（无闪光！）」 | 开关 |
| 265 | Show Canon Overexp. Value | 「显示佳能过曝值」 | 开关 |
| 232 | Show Scene Luminance | 「显示场景亮度」 | 开关 |
| 12 | Back | 「返回」 | 返回 |

### DOF Calculator 「景深计算器」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 25 | Show DOF Calculator | 「显示景深计算器」 | 枚举 · Don't / Separate / +Separate / In Misc / +In Misc |
| 212 | Canon Subj. Dist. as Near Limit | 「用佳能主体距离作近景限」 | 开关 |
| 213 | Use EXIF Subj. Dist. (PC65) | 「用EXIF主体距离(PC65)」 | 开关 |
| 214 | Show Subj. Dist. in Misc. | 「杂项显示主体距离」 | 开关 |
| 215 | Show Near Limit in Misc. | 「杂项显示近景限」 | 开关 |
| 216 | Show Far Limit in Misc. | 「杂项显示远景限」 | 开关 |
| 217 | Show Hyperfocal Dist. in Misc. | 「杂项显示超焦距」 | 开关 |
| 218 | Show Depth of Field in Misc. | 「杂项显示景深」 | 开关 |
| 12 | Back | 「返回」 | 返回 |

### Raw showing settings 「RAW显示设置」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 296 | Show RAW state | 「显示RAW状态」 | 开关 |
| 294 | Show RAW shoot remain | 「  显示RAW可拍张数」 | 开关 |
| 309 | Warning threshold | 「  警告阈值」 | 整数 0–200 |
| 12 | Back | 「返回」 | 返回 |

### Battery showing settings 「电池显示设置」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 87 | Battery MAX Voltage (mV) | 「电池最高电压(mV)」 | 整数 |
| 88 | Battery MIN Voltage (mV) | 「电池最低电压(mV)」 | 整数 |
| 0 |  |  | — |
| 90 | Show Battery Percent | 「显示电池百分比」 | 开关 |
| 91 | Show Battery Voltage | 「显示电池电压」 | 开关 |
| 92 | Show Battery Icon | 「显示电池图标」 | 开关 |
| 12 | Back | 「返回」 | 返回 |

### Filespace showing settings 「剩余空间显示设置」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 289 | Show Filespace Icon | 「显示剩余空间图标」 | 开关 |
| 303 | Show Space Bar | 「显示空间条」 | 枚举 · Don't / Horizontal / Vertical |
| 304 | Size on screen | 「  屏幕尺寸」 | 枚举 · 1/4 / 1/2 / 1 |
| 305 | Width/Height | 「  宽/高」 | 枚举 · 1 / 2 / 3 / 4 / 5 / 6 / 7 / 8 / 9 / 10 |
| 291 | Show Filespace in Percent | 「剩余空间显示百分比」 | 开关 |
| 292 | Show Filespace in MB | 「剩余空间显示MB」 | 开关 |
| 484 | Show partition number † | 「显示分区号」 | 开关 |
| 308 | Warning Unit | 「警告单位」 | 枚举 · Percent / MB / Don't |
| 306 | Percent Threshold | 「  百分比阈值」 | 整数 1–99 |
| 307 | MB Threshold | 「  MB阈值」 | 整数 1–4000 |
| 12 | Back | 「返回」 | 返回 |

### Clock Settings 「时钟设置」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 26 | Show Clock | 「显示时钟」 | 枚举 · Don't / Normal / Seconds |
| 313 | Clock format | 「时钟格式」 | 枚举 · 24h / 12h |
| 315 | 12h clock indicator | 「12小时制标识」 | 枚举 · PM / P / . |
| 316 | @Shutter halfpress show | 「@半按快门显示」 | 枚举 · Full / Seconds / Don't |
| 12 | Back | 「返回」 | 返回 |

### Touchscreen overrides 「触摸屏强制」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 463 | Video AE Controls † | 「视频AE控制」 | 枚举 · Enable / Disable |
| 464 | <Alt> Shortcut Buttons † | 「<Alt>快捷键」 | 枚举 · Enable / Disable |
| 12 | Back † | 「返回」 | 返回 |

### Color Settings 「颜色设置」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 76 | Draw Palette | 「绘制调色板」 | 命令 |
| 630 | CHDK Color Test | 「CHDK颜色测试」 | 命令 |
| 631 | Reset All Colors | 「重置全部颜色」 | 命令 |
| 53 | Colors | 「颜色」 | — |
| 54 | OSD Text | 「屏显文字」 | — |
| 55 | OSD Background | 「屏显背景」 | — |
| 286 | OSD Warning | 「屏显警告」 | — |
| 287 | OSD Warning Background | 「屏显警告背景」 | — |
| 374 | Edge overlay color | 「边缘叠加颜色」 | — |
| 56 | Histogram | 「直方图」 | — |
| 57 | Histogram Background | 「直方图背景」 | — |
| 58 | Histogram Border | 「直方图边框」 | — |
| 59 | Histogram EXP Markers | 「直方图曝光标记」 | — |
| 60 | Zebra Underexposure | 「斑马线欠曝」 | — |
| 61 | Zebra Overexposure | 「斑马线过曝」 | — |
| 288 | Remaining Space Icon Color | 「剩余空间图标颜色」 | — |
| 314 | Remaining Space Background Color | 「剩余空间背景色」 | — |
| 63 | Menu Text | 「菜单文字」 | — |
| 64 | Menu Background | 「菜单背景」 | — |
| 330 | Menu Title Text Color | 「菜单标题文字颜色」 | — |
| 331 | Menu Title Background Color | 「菜单标题背景色」 | — |
| 332 | Cursor Text Color | 「光标文字颜色」 | — |
| 333 | Cursor Background Color | 「光标背景颜色」 | — |
| 363 | Symbol Text Color | 「符号文字颜色」 | — |
| 364 | Symbol Background Color | 「符号背景颜色」 | — |
| 65 | Text Reader Text | 「文本阅读器文字」 | — |
| 66 | Text Reader Background | 「文本阅读器背景」 | — |
| 340 | Override | 「强制」 | — |
| 341 | Override Background | 「强制背景色」 | — |
| 12 | Back | 「返回」 | 返回 |

### Menu Settings 「菜单设置」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 299 | User Menu Enable | 「启用用户菜单」 | — |
| 359 | User Menu as Root | 「用户菜单作主菜单」 | 开关 |
| 301 | User Menu Edit | 「编辑用户菜单」 | 命令 |
| 334 | Center Menu | 「居中菜单」 | 开关 |
| 392 | Auto select 1st entry @ menu | 「菜单自动选首项」 | 开关 |
| 555 | Show <ALT> Help Screen | 「显示<ALT>帮助屏」 | 开关 |
| 556 | Help Screen Delay | 「  帮助屏延时」 | 整数 0–10 |
| 571 | Language & Fonts | 「语言与字体」 | 子菜单 |
| 12 | Back | 「返回」 | 返回 |

### Language & Fonts 「语言与字体」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 50 | Language... | 「语言...」 | 命令 |
| 51 | OSD Codepage | 「屏显代码页」 | — |
| 52 | Menu RBF Font... | 「菜单RBF字体...」 | 命令 |
| 362 | Enable Symbols | 「开符号」 | 开关 |
| 360 | Symbol font | 「符号字体」 | 命令 |
| 475 | Select textbox charmap | 「选择文本框字符表」 | 枚举 · Default / German / Russian |
| 451 | Reset menu fonts | 「重置菜单字体」 | 命令 |
| 12 | Back | 「返回」 | 返回 |

### Grid Lines 「网格线」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 200 | Show Grid Lines | 「显示网格线」 | 开关 |
| 201 | Load Grid from File... | 「从文件载入网格...」 | 命令 |
| 205 | Current Grid | 「当前网格」 | — |
| 0 |  |  | 文本 |
| 0 |  |  | — |
| 207 | Override Grid Colors | 「强制网格颜色」 | 开关 |
| 208 | Line Color | 「线条颜色」 | — |
| 209 | Fill Color | 「填充颜色」 | — |
| 12 | Back | 「返回」 | 返回 |

### GPS Settings 「GPS设置」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 528 | Enable CHDK GPS functions † | 「开CHDK GPS功能」 | 开关 |
| 0 |  † |  | — |
| 489 | Show Compass † | 「显示罗盘」 | 命令 |
| 488 | Navigation to current photo † | 「导航到当前照片」 | 命令 |
| 522 | Navigate to home † | 「导航到家」 | 命令 |
| 494 | Start GPX-TRACK Recording † | 「开始GPX轨迹记录」 | 命令 |
| 0 |  † |  | — |
| 503 | Common     - Settings † | 「通用   - 设置」 | 子菜单 |
| 506 | Logging    - Settings † | 「记录   - 设置」 | 子菜单 |
| 507 | Tagging    - Settings † | 「标记   - 设置」 | 子菜单 |
| 508 | Navigation - Settings † | 「导航 - 设置」 | 子菜单 |
| 0 |  † |  | — |
| 12 | Back † | 「返回」 | 返回 |

### Common     - Settings 「通用   - 设置」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 509 | Shutdown at battery % level † | 「电池电量%时关机」 | 整数 0–99 |
| 520 | Alert on low battery † | 「低电量提醒」 | 开关 |
| 527 | Audio Warnings † | 「声音警告            」 | 开关 |
| 0 |  † |  | — |
| 511 | 0 - 2D-3D Fix † | 「0 - 2D/3D定位」 | 枚举 · immer / 2D / 3D / 2D/3D |
| 0 |  † |  | — |
| 519 | Show GPS Status † | 「显示GPS状态」 | 开关 |
| 0 |  † |  | — |
| 526 | Check change of Timezone † | 「检查时区变化」 | 开关 |
| 523 | Set position as current timezone † | 「设当前位置为时区」 | 命令 |
| 0 |  † |  | — |
| 12 | Back † | 「返回」 | 返回 |

### Logging    - Settings 「记录   - 设置」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 493 | GPX-Track - Time Interval † | 「GPX轨迹-时间间隔」 | 整数 1–60 |
| 0 |  † |  | — |
| 524 | Show track record symbol † | 「显示轨迹记录标志」 | 开关 |
| 0 |  † |  | — |
| 515 | Change to play-mode † | 「切换到回放模式」 | 开关 |
| 517 | Time to change to play-mode † | 「切换到回放模式时间」 | 整数 1–60 |
| 516 | Shutdown backlight † | 「关闭背光」 | 开关 |
| 518 | Time to deactivate backlight † | 「关闭背光等待时间」 | 整数 1–60 |
| 0 |  † |  | — |
| 12 | Back † | 「返回」 | 返回 |

### Tagging    - Settings 「标记   - 设置」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 492 | Save waypoint to each JPG † | 「每张JPG存航点」 | 开关 |
| 0 |  † |  | — |
| 498 | Waiting Time for GPS-Signal † | 「GPS信号等待时间」 | 整数 1–599 |
| 504 | GPS wait sampling interval † | 「GPS等待采样间隔」 | 整数 1–60 |
| 0 |  † |  | — |
| 513 | Change to play-mode † | 「切换到回放模式」 | 开关 |
| 501 | Time to change to play-mode † | 「切换到回放模式时间」 | 整数 1–60 |
| 514 | Shutdown backlight † | 「关闭背光」 | 开关 |
| 502 | Time to deactivate backlight † | 「关闭背光等待时间」 | 整数 1–60 |
| 0 |  † |  | — |
| 510 | Delayed Tagging - Short string † | 「延时标记-短字符串」 | 开关 |
| 0 |  † |  | — |
| 12 | Back † | 「返回」 | 返回 |

### Navigation - Settings 「导航 - 设置」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 505 | Attenuation of compass † | 「罗盘衰减」 | 整数 1–40 |
| 499 | Compass    - Sample interval † | 「罗盘   - 采样间隔」 | 整数 1–60 |
| 500 | Navigation - Sample interval † | 「导航 - 采样间隔」 | 整数 1–60 |
| 0 |  † |  | — |
| 521 | Set position as home location † | 「设当前位置为家」 | 命令 |
| 0 |  † |  | — |
| 12 | Back † | 「返回」 | 返回 |

### Remote Parameters 「遥控参数」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 257 | Enable Remote | 「开遥控」 | 开关 |
| 623 | Input channel † | 「输入通道」 | 枚举 · USB / A/D Ch |
| 471 | Switch Type | 「切换类型」 | — |
| 472 | Control Mode | 「控制模式」 | — |
| 473 | Options | 「选项」 | — |
| 378 | Enable Synch | 「开同步」 | 开关 |
| 380 | Synch Delay 0.1ms † | 「同步延时0.1ms」 | 开关+数值 |
| 551 | Enable script start | 「开脚本启动」 | 开关 |
| 248 | Bracketing in Continuous Mode | 「连拍模式包围曝光」 | 子菜单 |
| 12 | Back | 「返回」 | 返回 |

---

## 9. Miscellaneous Stuff 「杂项」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 68 | File Browser | 「文件浏览器」 | 命令 |
| 576 | Modules | 「模块」 | 子菜单 |
| 70 | Text File Reader | 「文本阅读器」 | 子菜单 |
| 71 | Games | 「游戏」 | 子菜单 |
| 15 | Tools | 「工具」 | 子菜单 |
| 582 | Console | 「控制台」 | 子菜单 |
| 72 | Flashlight † | 「屏幕照明」 | 开关 |
| 77 | Show Build Info | 「显示构建信息」 | 命令 |
| 78 | Show Memory Info | 「显示内存信息」 | 命令 |
| 259 | Enable Lua Native Calls? † | 「启用Lua原生调用？」 | 开关 |
| 262 | Enable Unsafe IO? † | 「启用不安全IO？」 | 开关 |
| 633 | Disable long filename support † | 「关长文件名支持」 | 开关 |
| 570 | SD Card | 「SD卡」 | 子菜单 |
| 9 | Debug Parameters † | 「调试参数」 | 子菜单 |
| 12 | Back | 「返回」 | 返回 |

### Modules 「模块」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 577 | Module Inspector | 「模块检查器」 | 命令 |
| 578 | Enable Logging | 「开日志记录」 | 开关 |
| 579 | Delete Module Log | 「删除模块日志」 | 命令 |
| 12 | Back | 「返回」 | 返回 |

### Text File Reader 「文本阅读器」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 94 | Open New File... | 「打开新文件...」 | 命令 |
| 95 | Open Last Opened File | 「打开上次的文件」 | 命令 |
| 96 | Select RBF Font | 「选择RBF字体」 | 命令 |
| 97 | Codepage | 「代码页」 | 枚举 · Win1251 / DOS |
| 98 | Wrap by Words | 「按词换行」 | 开关 |
| 99 | Enable Autoscroll | 「开自动滚屏」 | 开关 |
| 100 | Autoscroll Delay (sec) | 「自动滚屏延时（秒）」 | 整数 0–60 |
| 12 | Back | 「返回」 | 返回 |

### Console 「控制台」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 583 | Show console in | 「控制台显示位置」 | 枚举 · ALT / Always |
| 584 | Hide N secs after last change | 「最后更改后N秒隐藏」 | 整数 3–30 |
| 586 | Display last console | 「显示上次控制台」 | 命令 |
| 585 | Reset console | 「重置控制台」 | 命令 |
| 12 | Back | 「返回」 | 返回 |

### SD Card 「SD卡」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 85 | Make Card Bootable... | 「使存储卡可启动...」 | 命令 |
| 276 | Create card with two partitions † | 「创建双分区卡」 | 命令 |
| 277 | Swap partitions † | 「交换分区」 | — |
| 12 | Back | 「返回」 | 返回 |

### Debug 「调试」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 80 | Debug data display † | 「调试数据显示」 | 枚举 · None / Props / Params / Tasks / UIProps |
| 81 | PropCase/ParamsData Page † | 「PropCase/参数数据页」 | 整数 0–128 |
| 273 | Task List start † | 「任务列表启动」 | 整数 0–63 |
| 82 | Show Misc. Values † | 「显示杂项数值」 | 开关 |
| 84 | ALT +/- debug action † | 「ALT+/-调试操作」 | 枚举 · None / DmpRAM / Page / CmpProps / CmpUIP |
| 588 | RAM Dump Settings † | 「RAM转储设置」 | 子菜单 |
| 467 | Save ROM crash log † | 「保存ROM崩溃日志」 | 命令 |
| 12 | Back † | 「返回」 | 返回 |

### RAM Dump Settings 「RAM转储设置」

| id | 英文（机上显示） | 中文 | 控件 |
|---:|---|---|---|
| 589 | Start Address † | 「起始地址」 | 命令 |
| 590 | Dump Size (0 = ALL RAM) † | 「转储大小(0=全部RAM)」 | 命令 |
| 591 | Dump Delay (s) † | 「转储延时(秒)」 | 整数 0–10 |
| 12 | Back † | 「返回」 | 返回 |

---

## 10. User Menu 

*(此菜单由代码动态生成，条目取决于运行时状态)*

---

---

## 危险区（不要动）

| 项 | 后果 |
|---|---|
| `调试参数` / `Debug data display` / `Memory Browser` | 调试用，疯狂刷新屏显、拖慢相机 |
| `Enable Lua Native Calls?` / `Enable Unsafe IO?` | 给脚本开越权能力，可能死机或损坏文件 |
| `Create card with two partitions` / `Swap partitions` | 重新分区，**会清空整张卡** |
| `Make Card Bootable...` | 把卡改成引导卡，会与 PS.FI2 的切换方式冲突 |
| `Reset Options to Default...` | 全部参数回默认 |
| `RAM Dump Settings` / `Save ROM crash log` | 调试用 |

---

## 快捷键（SX220HS，来自 camnotes）

| 状态 | 按键 | 作用 |
|---|---|---|
| 半按快门 | `DOWN` | 切换直方图 |
| 半按快门 | `MENU` | 切换斑马线 |
| 半按快门 | `RIGHT` | 切换屏显（OSD） |
| 半按快门 | `LEFT` | **临时禁用所有强制值** |
| ALT 模式 | `DISPLAY` | 切换保存 RAW |
| 任意 | 播放键 | 进/出 ALT 模式 |

---

## 常见坑

| 现象 | 原因 | 解决 |
|---|---|---|
| 拍完没有 DNG | `保存RAW` 没开，或这次没载入 CHDK | 确认是从「固件更新」进的；检查 ALT 下 `RAW` 为 `开` |
| DNG 打不开/偏色 | 坏点表不对，或暗帧没减 | 重跑 `Create badpixel.bin` |
| 曝光突然变成奇怪的值 | 强制值残留在 `CHDK.CFG` | 开 `启动时关强制`；或按 `LEFT` |
| 菜单变方块/乱码 | 字体和语言不成套 | `菜单设置 → 语言与字体` 里两项一起换；或 `重置菜单字体` |
| 设置改了不生效 | 没执行 `保存设置` | 每次改完执行一次 |
| 连拍卡顿 | 每张都存 RAW | 开 `仅存首张` |
| 长曝要等两倍时间 | `Dark Frame Subtraction` 开着 | 关掉 |

---

## 附录

- 菜单树原始解析结果：`03-菜单结构-实测.md`（缩进树）与 `data\extract\menu-structure.tsv`（结构化）
- 对话框/提示文本（约 290 条，非设置项）：`02-附录-全部条目对照表.md`
- 统一译名：`04-词汇对照.md`