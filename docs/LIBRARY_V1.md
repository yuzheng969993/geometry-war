# LIBRARY V1 · 程序化资产库契约

> 目标：把 Geometry War 的模型、材质、特效、音效从各脚本里的内联实现，收敛成四套
> **代码生成、实时渲染/合成、可预览、可复用** 的库；游戏和资产画廊共用同一套 API。
> 全部内容零外部素材：没有 png / wav / 字体文件（UI 字体用 SystemFont）。

## 0. 目录

```
scripts/library/
  model_library.gd
  material_library.gd
  effect_library.gd
  sound_library.gd
scripts/library_gallery.gd
scenes/library_gallery.tscn
```

所有库使用 `class_name` 暴露；不依赖场景树，构建函数把节点返回给调用方（由调用方 add_child）。

## 1. ModelLibrary

```gdscript
class_name ModelLibrary
extends RefCounted

static func catalog() -> Array[Dictionary]
# 每条: {id, name, category, tags: PackedStringArray, role, nodes, animated}

static func build(id: String, opts := {}) -> Node2D
# 返回一个可直接 add_child 的 Node2D；未知 id 返回 null。
# opts 支持: radius, color, elite, animated, scale

static func shape_points(id: String, radius := 20.0) -> PackedVector2Array
# 只返回轮廓点，供游戏/碰撞/资产卡预览复用。
```

必须覆盖的 id：

- `player_ship`
- `enemy_square` / `enemy_tri` / `enemy_penta` / `enemy_gunner` / `enemy_orbiter`
- `enemy_splitter` / `enemy_layer` / `enemy_weaver` / `enemy_shielder` / `enemy_bomber`
- `boss`
- `bullet_player` / `bullet_enemy`
- `pickup`
- `drone` / `missile` / `mine` / `orbital` / `well` / `hazard`

要求：

- 形状与当前游戏一致：敌人轮廓取自 `scripts/enemy.gd` 的 `_shape_points()`，玩家取自
  `scripts/player.gd` 的 `ship_points`，BOSS/拾取/子弹按当前视觉语言重建。
- 敌人：暗填充 + 外晕 + 主轮廓 + 内芯；`opts.elite` 加分段琥珀环。
- 玩家：柔光/主轮廓/白青内芯/喷口/护盾环。
- `opts.animated` 时加轻量旋转/脉动（画廊实时预览用）；默认静态。
- 每个 builder 的节点数尽量 <= 10；不要创建 CollisionShape / 玩法逻辑。

## 2. MaterialLibrary

```gdscript
class_name MaterialLibrary
extends RefCounted

static func tokens() -> Dictionary
# role -> {color: Color, usage: String, ldr: bool}

static func catalog() -> Array[Dictionary]
# 每条: {id, name, kind, spec, usage}
# kind: line / fill / halo / shader / panel / texture

static func line(parent: Node, color: Color, width := 2.0, alpha := 1.0,
        closed := false) -> Line2D
static func fill(parent: Node, points: PackedVector2Array, color: Color,
        alpha := 0.3) -> Polygon2D
static func halo(parent: Node, points: PackedVector2Array, color: Color,
        width := 4.0, alpha := 0.14) -> Line2D

static func grid_material() -> ShaderMaterial
static func vignette_material() -> ShaderMaterial
static func glitch_material() -> ShaderMaterial
static func shockwave_material() -> ShaderMaterial
static func panel_style(bg: Color, border: Color, radius := 4) -> StyleBoxFlat

static func preview(id: String, size := 96.0) -> Control
# 给画廊用：返回一个自绘材质样本（线/填充/光晕/渐变/StyleBox 示意）。
```

必须覆盖的 token：surface / panel / line / text / text-dim / cyan / amber / violet /
red / enemy / elite / mint。

必须覆盖的材质 recipe：`neon_line` / `matte_fill` / `soft_halo` / `shield_arc` /
`elite_dash` / `bullet_tail` / `grid_surface` / `vignette` / `glitch` / `shockwave`。

shader material 统一从 `assets/*.gdshader` 加载，参数给出安全默认值。

## 3. EffectLibrary

```gdscript
class_name EffectLibrary
extends RefCounted

static func catalog() -> Array[Dictionary]
# 每条: {id, name, tier, duration, description}
# tier: BRIGHT / MID / MATTE

static func play(id: String, parent: Node, pos: Vector2, opts := {}) -> void
# opts: color, power, dir, radius, sides, count
```

必须覆盖的 id：

`impact` / `impact_crit` / `enemy_death` / `elite_death` / `boss_death` / `pickup` /
`shield_break` / `wave_clear` / `lightning` / `shockwave` / `glitch` /
`protocol_lock` / `slot_pulse` / `laser_warning` / `muzzle` / `thruster` /
`mine_blast` / `missile_blast` / `nova` / `well_pulse`。

要求：内部调用现有 `scripts/fx.gd` 的公开静态方法；不复制粒子实现；不新增未受预算
控制的每帧节点。颜色默认取 `Palette`，调用方可用 `opts.color` 覆盖。

## 4. SoundLibrary

```gdscript
class_name SoundLibrary
extends RefCounted

static func catalog() -> Array[Dictionary]
# 每条: {id, name, wave, dur, use}

static func spec(id: String) -> Dictionary
# {wave: "sine|triangle|square|noise|mixed", f0, f1, dur, vol, noise,
#  attack, release, pitch_jitter}

static func render(id: String, seed := 0) -> AudioStreamWAV
# 22050Hz / 16-bit / mono；纯代码 PCM 合成，不读文件。

static func play(parent: Node, id: String, pitch := 1.0) -> AudioStreamPlayer
# 创建一次性 player，播放完 queue_free；画廊和集成都可用。
```

必须覆盖的 id：

`shoot` / `hit` / `explode` / `wave` / `pickup` / `shield` / `laser` / `missile` /
`mine` / `well` / `boss_phase` / `last_stand` / `ui_move` / `ui_confirm` / `ui_back`。

要求：所有声音在首次 `render` 时实时合成并缓存；支持种子；不产生削波（clamp）。

## 5. 实时画廊

`scenes/library_gallery.tscn` + `scripts/library_gallery.gd`：

- 启动后显示深蓝网格背景 + 顶部标题/四个 tab + 卡片网格。
- `1/2/3/4` 切换 MODELS / MATERIALS / EFFECTS / SOUNDS；方向键或滚轮翻页。
- MODELS：每个模型一张卡，实时旋转/浮动；点击/回车选中后右侧显示详情。
- MATERIALS：token 色块 + 材质 recipe 样本，实时绘制。
- EFFECTS：按 BRIGHT/MID/MATTE 分组，选中后循环播放该特效。
- SOUNDS：列表 + 播放按钮/回车播放，显示实时波形（用 AudioStreamWAV 数据画）。
- CLI：
  - `--section=models|materials|effects|sounds`
  - `--shot=<sec>`：1.5s 后截图 `res://_shot.png` 并退出（画廊自检）
- 使用 `Palette` + `UITheme`，不要新素材。

## 6. 集成

- `enemy.gd._shape_points()` 委托给 `ModelLibrary.shape_points(kind, radius)`；
  `player.gd` 的 `ship_points` 用 `ModelLibrary.shape_points("player_ship")`；
  `pickup.gd` 的外菱/内菱用 `ModelLibrary.shape_points("pickup")`（或等价 API）。
- `Sfx` 在 `_ready` 里注册 `SoundLibrary.render()` 生成的新音效（UI/boss 等）+ 保留现有。
- `EffectLibrary` 至少在一个游戏路径被调用（例如 BOSS 死亡/拾取），证明游戏与画廊同源。
- 文档：`docs/LIBRARY_V1.md`（本文件）+ `README.md` 的库入口 + `PLAYTEST.md` 迭代记录。

## 7. OpenDesign 迭代

用 OpenDesign 生成 `Geometry War Asset Library / Asset System` 浏览页（Models/Materials/
Effects/Sounds 四 tab、卡片网格、token 表、架构条），把它的排版/信息层级/卡片密度
反哺到 `library_gallery.gd`，并在 `docs/LIBRARY_V1.md` 记录采纳了哪些规则。

---

## 8. 实现状态（2026-11-12）

### 库

| 库 | 文件 | 条目 |
|---|---|---|
| ModelLibrary | `scripts/library/model_library.gd` | 21 models |
| MaterialLibrary | `scripts/library/material_library.gd` | 12 tokens + 11 recipes |
| EffectLibrary | `scripts/library/effect_library.gd` | 20 effects（BRIGHT 9 / MID 8 / MATTE 3） |
| SoundLibrary | `scripts/library/sound_library.gd` | 15 cues，PCM 实时合成 + 缓存 |

### 游戏接入

- `enemy.gd._shape_points()` → `ModelLibrary.shape_points(kind, radius)`
- `player.gd` 的 `ship_points` → `ModelLibrary.shape_points("player_ship", 20.0)`
- `arena.gd` 网格材质 → `MaterialLibrary.grid_material()`
- `game.gd` 命中 / 拾取 → `EffectLibrary.play("impact"/"pickup", ...)`
- `sfx.gd` 注册 `SoundLibrary.render()` 的 `ui_move/ui_confirm/ui_back/boss_phase/last_stand`
- `boss.gd._phase_up()` → `Sfx.play("boss_phase")`
- `game.gd._start_last_stand()` → `Sfx.play("last_stand")`

### 实时画廊

- 场景：`scenes/library_gallery.tscn`
- 脚本：`scripts/library_gallery.gd`
- 四 tab + 3 列卡片 + 选中详情 + 实时代理预览；`1-4` 切 tab，方向键翻页，Enter replay/play
- CLI：`--section=models|materials|effects|sounds`、`--shot=<sec>`
- 截图：`_metrics/v7-gallery-models.png`、`v7-gallery-materials.png`、
  `v7-gallery-effects.png`、`v7-gallery-sounds.png`

### 冒烟测试

- `MODELS 21/21`、`MATERIALS 11 tokens=12`、`EFFECTS 20`、`SOUNDS 15`、`LIBRARY_SMOKE_OK`
- 游戏 headless 编译/运行通过；1600×900 第 8 波截图 `_metrics/v6-integrated-wave8.png`
- 画廊运行 60 FPS（状态行实测）

### OpenDesign 迭代

- OpenDesign 项目 `Geometry War Asset Library`
- 产出：`index.html`（Asset System 浏览页），截图 `_metrics/opendesign-asset-library.png`
- 采纳规则：
  1. 卡片 = 预览 + name/category/tags + 紧凑 spec 行（SHAPE / LAYERS / COLOR / NODES）
  2. 顶部状态行 + 四 tab + 3 列网格 + 底部 architecture strip
  3. “Change tokens, not values / keep one hierarchy / reuse recipes before inventing”
- 应用到 `library_gallery.gd` 的卡片结构、token 卡、架构条和页脚文案。
