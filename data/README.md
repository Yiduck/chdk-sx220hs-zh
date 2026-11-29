# data/ — 数据分层

按**来源**分三层，改东西前先确认自己在改哪一层：

| 目录 | 谁产生 | 能不能手改 | 内容 |
|---|---|---|---|
| `hand/` | 人 | **能**，这是唯一真源 | 全量译文、逐项推荐值、旧方案的词表 |
| `extract/` | 脚本解析源码/发行包 | 不能 | 菜单树、审阅表、CHDK 语言 id 表 |
| `out/` | 脚本生成 | 不能 | 发布版 `.lng` |

改译文的正确姿势：动 `hand/chinese-full.lng` → 跑 `tools/make_lng_release.ps1`
→ 跑 `tools/build_full_font.ps1`（字库要覆盖新用字）→ `tools/stage.ps1 -Check`。

---

## hand/

| 文件 | 说明 |
|---|---|
| **`chinese-full.lng`** | **全量译文（660 条，UTF-8）—— 唯一真源**。改这里 |
| `recs.tsv` | 逐项推荐值，手册用。格式 `<lng id><TAB><推荐值><TAB><说明>` |
| `map.tsv` / `map-b.tsv` | 旧双包方案的词表（112/98 条，单字节槽位映射），已停用，留作历史 |
| `candidates.tsv` / `candidates-b.tsv` | 旧方案的候选译文池，同上 |

`chinese-full.lng` 的格式与 CHDK 的 `.lng` 一致：

```
// 注释
<id> "<文本>"
```

但**文本是 UTF-8**（一个汉字 3 字节），由打了 `patches/0001` 的渲染层解码。
发布前会被 `make_lng_release.ps1` 剔除 140 条（对话框/调色板/游戏等走 8x16 排版的界面）。

---

## extract/

| 文件 | 行数 | 来源 | 用途 |
|---|---|---|---|
| `menu-structure.tsv` | 386 | `parse_chdk_menu.ps1` 解析 CHDK 源码的 `CMenuItem` 表 | 生成手册的骨架；列 `MenuPath, Id, En, Cond, SubTitle, Mac, Inner, Options` |
| `review.tsv` | 660 | 同上 + `english.lng` | 全部语言条目的中英对照 |
| `gui_lang_ids.tsv` | 653 | 从 `core/gui_lang.h` 固化 | **名字 → id** 映射。没有 CHDK 源码时 `make_lng_release.ps1` 用它 |

---

## out/

| 文件 | 谁用 | 说明 |
|---|---|---|
| `chinese-full.lng` | 相机 | 发布版：**520 条中文**，其余 140 条回退英文。约 14.8 KB（语言缓冲上限 32767） |

`out/` 是生成物，已加入 `.gitignore`（删掉也能重跑脚本生成）。
