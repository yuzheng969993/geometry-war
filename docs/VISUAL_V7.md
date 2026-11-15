# VISUAL V7 · Cyberpunk Art Layer

> V3–V6 是**矢量层**的迭代（色板纪律 → Blender 轮廓 → 体积化 → 实心机身光照）。
> V7 不动矢量层，只在其上加一层**位图氛围与材质**，把整体从"安静霓虹"推向赛博朋克。
>
> 方案见 `assets/art/style.md`；C 方案（全精灵贴图化）预案见
> `docs/ART_C_FULL_SPRITE_PLAN.md`（保留，不执行）。

## 0. 一句话

**矢量描边仍需是主角**。位图只负责：远景氛围（星云/天际线/全息条）、
UI 材质（卡框/面板/图标）、以及机体装甲的填充纹理。
任何"一眼看上去像贴图游戏"的做法都不合格。

## 1. 色相迁移（已落地，2026-11-14 第二轮）

| 角色 | V3–V6 | V7 赛博朋克 |
|---|---|---|
| 敌方轮廓 | 低饱和紫灰 `#6E6B84`（sat **19%**） | **霓虹品红 `#FF2E97` 档（sat ~82%，HDR 1.30）** |
| 敌方填充 | `color × 0.90`（≈与描边同亮） | **`color × 0.22`**（暗面，只让描边发光） |
| 我方 | cyan | cyan（不变） |
| 奖励/警告 | amber | amber（不变） |
| 爆炸热核 | 混 `AMBER` 0.32（暖白火焰） | 混 `BULLET_HOT` 0.30（**青白等离子**） |

**三色相纪律保留**（品红/青/琥珀），但**亮度纪律放开**：敌人描边允许 HDR 1.1–1.4、
允许参与 bloom。这是赛博朋克观感与 90 敌同屏可读性的平衡点。

> 用户反馈"只有封面符合赛博朋克"后的修正：第一轮我把背景压到旧基线
> （lum 15/22、sat 50/58），把生图的霓虹直接抹平了。见 §3.3。

## 2. 已落地（批次 1 + 第二轮风格修正，2026-11-14）

| 资产 | 尺寸 | 用途 | 后处理模式 | 成品 lum / sat |
|---|---|---|---|---|
| `assets/art/bg/skyline_far.png` | 2048×1024 | 远景城市剪影（视差最慢） | `bg:sky` | 28.5 / 58.9 |
| `assets/art/bg/nebula_far_cyber.png` | 2048×1152 | 远星云 | `bg:far` | 33.9 / **71.5** |
| `assets/art/bg/nebula_near_cyber.png` | 2048×1152 | 近星云 + 全息广告牌残影 | `bg:near` | 40.0 / **76.5** |
| `assets/art/bg/holo_strip.png` | 1536×1024 | 全息仪表条（上缘横向漂移） | `bg:strip` | 15.6 / 74.5 |
| `assets/art/bg/bg_title_key.png` | 1536×1024 | 标题主视觉 | `title` | 53.9 / 62.0 |

接入点：
- `scripts/parallax_backdrop.gd` — 四层加色视差；**缺失时自动回退**旧 Blender 星云。
- `scripts/title.gd` — 主视觉垫底，暗幕 alpha 0.82 → 0.46；缺失时退回纯程序化标题页。
- 均走 `FileAccess.get_file_as_bytes` + `load_png_from_buffer`，**不生成 `.import`**
  （与 `assets/generated/` 现有模式一致，避免导出包静默丢图）。

## 3. 两个实测踩到的坑（务必记住）

### 3.1 `z_as_relative` 让背景层整整低了一层

`Sprite2D` 的 `z_index` 默认 **`z_as_relative = true`**，会叠加父节点 z。
最初 `parallax` 根 `z_index = -9`、子精灵也设 `-9`，实际落到 **−18**，
被 `arena_node.z_index = -10` 的网格挡住——**画面完全看不到背景**，
而所有"alpha 调高"的尝试都无效（因为不是透明度问题）。

修法：根 `z_index = 0` + `z_as_relative = false`，子精灵各自设 `-9` / `-8`。

诊断数据（同一条件 A/B，第 18 波 `--seed=12345`）：

| 版本 | 平均亮度 | 亮度std |
|---|---|---|
| 原版（`--noparallax`） | 32.0 | 24.2 |
| 修 z 之前（alpha 0.62–0.85） | 33.7 | 27.5 |
| **修 z 之后** | **42.0** | **29.1** |

### 3.2 贴图缩放到 1.0 只能看到中间 62%

2048 宽的图铺在 1280 视口上时，`scale = 1.0` 只显示中间约 62%；
而提示词为了给标题留白，**刻意把中部做空**。于是"看起来什么都没有"。
缩到 0.62–0.72 后，视野才落到有内容的边角。改缩放前先算可见比例。

### 3.3 压到旧基线 = 抹掉赛博朋克（第二次踩坑）

第一版后处理把星云压到 lum 15.5 / 22.0、饱和压到 50/58（理由是"对齐旧 Blender 星云"）。
结果是：**生图里那层霓虹品红/青被整体抹平**，局内背景看起来完全不像赛博朋克，
只有走 `title` 模式（lum 54 / sat 52）的封面是对的。

修正：`bg:*` 目标改为**只轻度压暗、不降饱和**
（`SAT_TARGET = None` 表示保留原饱和度）。实测星云保住 71.5 / 76.5。

### 3.4 泛光被每帧覆写（第三次踩坑）

改了 `_setup_env()` 的 `glow_intensity = 0.30 → 0.62`，但**画面毫无变化**。
原因是 `_update()` 里有一行每帧覆写：

```gdscript
env_ref.glow_intensity = 0.30 + 0.02 * heat_mult   # 旧基线，把我的新值每帧抹掉
```

修法：两处基线必须同步（`0.62 + 0.10` / `0.85 + 0.06`）。
教训：**改任何 Environment 参数前，先 grep 它是否被逐帧赋值。**

## 4. `REFERENCE.md` 的量化基准已失效（重要）

`REFERENCE.md` §"量化视觉指标"的 41.66 / 55.33 / 5.34% / 38.54 来自
**V2 时代画面**（`_metrics/baseline-wave21.png`：英语 HUD、纯霓虹线框、
品红五边形敌人），且是 **1280×720**；当前版本是中文 HUD、Blender 机体、
实体填充，截图窗口为 **1600×900**（`project.godot` 的 override）。

实测：**当前代码连"完全不加新背景"的原版也只有 32.0 / 24.2 / 0.37%**。
所以这组数字**不能**作为当前版本或 V7 的验收线。

V7 起改用**同条件 A/B**：同一命令、同一 seed、`--noparallax` 为对照，
只比较"新层的净贡献"。历史基准保留不动（不修改 `REFERENCE.md` 的旧数据），
但引用它时必须注明失效。

## 5. 验收命令

```bash
# 氛围层净贡献（A/B：带背景 vs --noparallax）
godot --path . -- --startwave=18 --maxbuild --seed=12345 --clean --autoplay --shot=9
godot --path . -- --startwave=18 --maxbuild --seed=12345 --clean --autoplay --noparallax --shot=9

# 标题页
godot --path . -- --title --shot=2

# BOSS
godot --path . -- --bosstest --shot=4
```

截图归档 `_metrics/cyber-*.png`（不改 V3–V6 历史基准图）。

## 6. 本轮已完成的代码改动（2026-11-14 第二轮）

| 文件 | 改动 | 效果 |
|---|---|---|
| `scripts/palette.gd` | 敌方色系 紫灰 → 霓虹品红阶；`enemy_shade` 10 档全部重写 | 9 敌人 + BOSS + 玩家描边全部变品红 |
| `scripts/enemy.gd` | 填充 `0.90×` → `0.22×`；描边宽 1.05→1.25、glow 0.75→1.35 | 霓虹描边 + 暗填充 |
| `scripts/game.gd` | glow 基线 0.30→0.62、阈值 1.20→1.05、bloom 0.030→0.075；**同步每帧覆写** | 泛光真正打开 |
| `assets/grid.gdshader` | 钢蓝 → 冷青细线 + **品红粗网格** + 青边框 | 全息场地而非 CAD 图纸 |
| `scripts/fx_cloud.gd` | 热核 `AMBER` → `BULLET_HOT`（青白等离子） | 爆炸读作放电而非火焰 |
| `tools/art_postprocess.py` | `bg:*` 不再降饱和 | 背景保住霓虹 |

实测色相分布（第 18 波 `--clean`）：

| 版本 | 天蓝（网格） | 紫 | 品红 | 品红系合计 |
|---|---|---|---|---|
| 第一轮 | **69%** | 11% | 5% | 16% |
| 第二轮 | 18% | 55% | 8% | **63%** |

## 7. 批次 2 / 3（已完成，2026-11-14）

### 7.1 批次 2 · UI 贴图

| 成品 | 用途 |
|---|---|
| `ui/card_frame.png` / `card_frame_max.png` | 普通卡 / 满级卡框（青 / 琥珀霓虹描边 + 切角） |
| `ui/hud_panel.png` | HUD / 暂停面板底板 |
| `ui/icon_cyber.png` → `icon.png` | 应用图标（圆角透明，256px） |
| `ui/icons/*.png` ×16 | 技能 8 + 属性 8 图标 |
| `ui/icons/proto_*.png` ×10 | 10 个协议徽记 |

**全套 UI 620 KB**。新增 `scripts/library/art_library.gd` 集中注册/缓存/回退。

### 7.2 批次 3 · 实体贴花

`decal/hull_plate.png`（512×512）→ `model_art.gd` 新增 `fill_texture` 钩子：

- 纹理作为 `draw_polygon(points, colors, uvs, texture)` 的纹参，**逐顶点色乘算**
  → 一张钢板能染成品红/青/暗色，不必为每阵营烘一张
- UV 按**每个 loop 自身包围盒**归一化，每块面板都铺满自己的纹理
- `fill_texture == null` 或高密度 LOD → 走原渐变路径（零成本回退）

### 7.3 代价：draw call +25%

| | draws | avg |
|---|---|---|
| 加纹理前（README 记录） | ~570 | — |
| 加纹理后（48 敌满配） | **715–778** | 16.7ms |

纹理版 `draw_polygon` 每块面板是独立批次，不能像纯色那样合批。
仍在 60fps（p99 18.4–18.7ms、over33 0%），但**这是以后加特效层时第一个要盯的地方**。

### 7.4 顺带修掉的既有 bug

`upgrade_ui.gd` 的 `_apply_hover` 一直有个错误：

```gdscript
var old: Tween = b.get_meta("hover_tween", null)   # Godot 4.7 会报错
```

Godot 4.7 的 `Object.get_meta(key, null)` 对对象类型**不会兜底 null**，
直接报 `does not have any meta values with the key`。改成先 `has_meta()` 判断。
这个错误在改动前就存在（实测改动前同样报 1 次），只是 UI 调试路径才触发。

## 8. 下一步

- 试玩确认：霓虹描边强度、同屏 40+ 敌人是否糊、品红敌人 vs 红色敌弹的区分度
- 若仍觉得"机体不够赛博"，评估方案 C（`ART_C_FULL_SPRITE_PLAN.md`）
- 待办：HUD 数据面板改用 `hud_panel.png` 底图；暂停菜单同款
