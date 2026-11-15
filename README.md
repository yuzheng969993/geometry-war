# Geometry War

霓虹矢量风双摇杆射击原型（Godot 4.7）。致敬 Geometry Wars：HDR 发光描边、
深海军蓝场域与程序化特效；战斗机体由 Blender 生成自定义机械线稿，
其余视觉与全部音效仍由代码实时生成。

视觉采用 **VISUAL V6「Lit Hulls + Hot-Core FX」**：在 V3–V5 的深海军蓝、
低饱和紫灰、cyan/amber/red 色板与 HUD 层级之上，加入 Blender 机体轮廓的
全 loop 实心填充、对角光渐变、轮廓受光、环境遮蔽带与内层装甲板；
爆炸由暖白热核心、噪声火球/烟雾、上升余烬、实心装甲碎片、彩色地面光池、
冲击环和屏幕 shockwave 组成。色板统一在 `scripts/palette.gd`，
规则见 `docs/VISUAL_V3.md`、`docs/VISUAL_V4.md`、`docs/VISUAL_V5.md`
与 `docs/VISUAL_V6.md`。

**V7 可玩性修正**（见 `docs/PLAY_V7.md`）：更利落的起停手感、加长加亮的敌方弹幕、
清波自动吸附全场掉落、**中英双语切换（L 键，默认中文）**、舰体/护盾分段血条与
受击提示，以及每 15 秒空投的「随身无人机 / 连锁弹 / 闪电弹」补给。

**V9 玩法转型（2026-11-15）——竖版 · 病毒清场**：玩法整体转向《消灭病毒》式的
**竖版纯碰撞清场**：战场改为 720×1280 竖屏、敌人只从顶部压入、**敌方弹幕全部移除**
（唯一死法是撞击），大型怪死亡后**分裂出 4~7 只小体**（小而快），血量随波次指数成长
并整体上调 1.4×（文字血条改为怪物头顶 `K/M` 缩写数字，见 `scripts/hp_format.gd`）。

- **怪物全部重做为「机械病毒」造型**：11 张剪影（齿轮胞体 / 六角装甲环 / 新月护盾 /
  三瓣萌发体 / 环刃刺球 / 箭头镖 / 楔形冲撞 / 蛇形 / 引信爆弹 / 三段节肢 / 病毒王），
  经生图 → 轮廓追踪（`tools/trace_virus_batch.py`）→ Blender 重建（`VIRUS_PURGE`
  清掉旧飞船内构、统一补质心发光细胞核）。
- **元素弹**：主炮可在普通 / **闪电**（命中连锁电弧）/ **火球**（命中范围爆炸）/
  **冰霜**（命中减速）之间切换，配色与弹体尺寸随元素变化。
- **手感**：子弹命中把怪物**沿命中方向击退**；所有怪物带缓慢的**伸缩呼吸**；
  掉落物不再定时消失，改为**重力下坠**、落到屏幕底才消失。
- **奖励扩展**：新增元素卡、**无限叠加成长卡**（射速/伤害/移速/暴击，40 波后池不枯竭）
  与两个新技能——**烈焰环**（扩散灼烧）、**时缓力场**（全场减速）。
- **技能特效重制**：光矛 / 新星 / 引力场 / 地雷 / 无人机 / 光环 / 电弧全部从
  `Line2D` 线框升级为发光纹理 + 粒子 + ADD 混合材质。
- **Shift 冲刺**：0.16s 高速位移 + 0.2s 无敌帧 + 1.1s 冷却，HUD 左下角圆环显示冷却。


## 运行

```bash
godot --path .
```

或用编辑器打开 `project.godot` 后按 F5。

## 打包（每个版本都要做）

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools/build_exe.ps1
```

脚本会：

1. `--import` 刷新资源导入（`icon.png`、生成的星云/模型）；
2. 用 `Windows Desktop` preset 导出 `build/GeometryWar.exe`（单文件，embed pck）；
3. 刷新桌面快捷方式 `Geometry War.lnk`（图标取 exe 内嵌图标）。

导出配置在 `export_presets.cfg`（x86_64、Release、嵌入 pck）。
`build/` 不纳入版本管理。图标源由 `tools/make_icon.py` 从 Blender 机体预览生成。

## 资产库（LIBRARY V1 + BLENDER）

战斗机体轮廓由 Blender 生成并归一化为折线，Godot 端实时重建为矢量线稿；
材质 / 特效 / 音效仍由代码生成，背景是两张加色星云贴图：

- `assets/generated/model_edges.json` — 12 个 Blender 模型的闭合轮廓 + 凸包填充
- `scripts/library/asset_geometry.gd` + `scripts/model_art.gd` — 运行时线稿重建
- `scripts/library/model_library.gd` — 21 个模型（Blender 机体 + 子弹/拾取/支援实体）
- `scripts/library/material_library.gd` — 12 个 token + 11 个材质 recipe（neon line / matte fill / halo / shield / grid / vignette / glitch / shockwave …）
- `scripts/library/effect_library.gd` — 20 个特效 recipe（按 BRIGHT / MID / MATTE 分级）
- `scripts/library/sound_library.gd` — 15 个 PCM 合成音效（扫频 + 噪声 + 包络，按需渲染并缓存）

实时画廊（不进入游戏逻辑，直接预览四套库）：

```bash
godot --path . scenes/library_gallery.tscn
# 指定 tab / 自动截图
godot --path . scenes/library_gallery.tscn -- --section=models --shot=2
```

游戏已经接入同一套库：敌人/玩家轮廓来自 `ModelLibrary`，网格材质来自 `MaterialLibrary`，
命中/拾取特效走 `EffectLibrary`，BOSS 阶段 / Last Stand / UI 音效由 `SoundLibrary` 合成。
契约与清单见 `docs/LIBRARY_V1.md`，V5 美术/特效规则见 `docs/VISUAL_V5.md`。

### 重新生成 Blender 资产

需要 Blender 4.5 LTS（`blender.exe` 在 PATH 或改成绝对路径）：

```bash
blender -b --factory-startup -P tools/blender/gen_library_assets.py
```

会重写 `assets/generated/model_edges.json`、`model_library.blend` 与两张星云 PNG。

### V5 视觉验收

```bash
godot --path . -- --fxdemo --autoplay --idle --shot=0.85   # 三档爆炸并排
godot --path . -- --startwave=8 --autoplay --shot=6        # 战斗 + 线稿机体
godot --path . -- --bosstest --autoplay --idle --shot=4    # BOSS 堡垒线稿
godot --path . -- --title --shot=2                         # 标题页
```

## 操作

| 操作 | 按键 |
|---|---|
| 移动 | WASD / 方向键 |
| 冲刺闪避 | **SHIFT**（0.16s 高速位移 + 0.2s 无敌帧，1.1s 冷却） |
| 开火 | 自动（无需按键） |
| 重开 | 死亡后按 R |

**只用一个手就能玩**：飞船自动锁定最近敌人、平滑转向，对准后自动开火。你只需要走位。

## 玩法（肉鸽循环）

- **标题界面**：显示历史最高分（存在 `user://geometry_war.cfg`），按 `SPACE` 开始；带调试参数时自动跳过。
- **每波清完 → 三选一强化**：点卡片或按 `1/2/3`，游戏暂停等选择；死亡即结束本局，按 R 重开。
- **属性强化**（可叠加）：射速 / 多重弹 / 伤害 / 穿透 / 移速 / 护盾 / 磁力 / 弹速 / 额外命 /
  暴击（双倍伤害） / 幸运（掉落率）。
- **元素弹**（选一次即切换主炮）：`LIGHTNING` 闪电（连锁电弧） / `FIREBALL` 火球（范围爆炸） /
  `FROST` 冰霜（减速）。
- **无限成长卡**：`OVERDRIVE` 射速 +5% / `OVERCHARGE` 伤害 +5% / `AFTERBURNER` 移速 +4% /
  `DEADEYE` 暴击 +3%，可无限叠加——40 波后奖励池不会枯竭。
- **技能强化**（自带冷却的自动武器，升级缩短冷却/加伤）：
  - `ORBITAL LANCE` 轨道光矛：每 10 秒锁定敌人最密的一列垂直轰击
  - `NOVA BOMB` 新星炸弹：每 30 秒在自身周围范围爆炸 + 击退
  - `TESLA ARC` 连锁闪电：每 4 秒电击最近的 3~6 只敌人
  - `ORBIT SENTRY` 环绕无人机：绕玩家转并自动开火，每级 +1 台
  - `HOMING SWARM` 追踪导弹：每 3.5 秒锁定最近的敌人发射追踪弹
  - `PLASMA AURA` 等离子光环：身边常驻灼烧圈，持续伤害靠近的敌人
  - `GRAVITY WELL` 引力场：每 12 秒在敌群中心吸附并持续伤害
  - `MINE FIELD` 地雷：每 2.5 秒在脚下布感应雷，敌人靠近即爆
  - `FLAME RING` 烈焰环：每 8 秒向四周扩散三波灼烧环
  - `CHRONO FIELD` 时缓力场：每 15 秒使全场敌人减速 3 秒
- HUD 左下角用**圆环**实时显示各技能剩余冷却。
- **连杀**：1.6 秒内连续击杀累计 CHAIN，每 10 连触发一次全屏环 + 震屏提示；CHAIN ≥20 时进入**雷暴**，每 0.3 秒随机落雷。
- **旋转激光**：第 10 波起周期性出现，先细线预警再高亮扫过全场，命中扣一条命；第 15 波起同时两束，BOSS 战也会出现。
- **敌人（机械病毒，纯碰撞）**：全部从**顶部生成**、没有弹幕——唯一死法是撞上机体。
  大型族（齿轮胞体 / 六角装甲环 / 新月护盾 / 三瓣萌发 / 环刃刺球）死亡后**分裂出 4~7 只小体**；
  小型族（箭头镖冲刺 / 楔形冲撞 / 蛇形游走 / 引信自爆 / 三段节肢）快速围剿。
  血量数字直接显示在机体头顶（`K/M` 缩写，随体型与波次变大）。
- **地图**：网格默认保持直线；子弹命中与爆炸的冲击波会把网格压出**临时凹陷/涟漪**，随后自动恢复，没有固定空洞。
- **BOSS**：血量按玩家**主炮 + 技能总 DPS** 自适应；每 5 波出现，三阶段。
  纯碰撞版攻击：**冲锋撞击**（P2+）/ **召唤小怪**（全程）/ **场地分割危险带**（P3）。
  击败后下一次强化 4 选 1。
- **掉落道具**：敌人有概率掉落 `R/M/S/K/B/x/+` 道具，靠近自动吸附，拾取即生效：
  `R` 射速、`M` 多重弹、`S` 护盾、`K` 随机技能 +1 级、`B` 立即引爆清场炸弹、
  `x` 倍率、`+` 额外命。掉落物**重力下坠**，未拾取时落到屏幕底才消失。
- **清波奖励**：`+50 × 波次` 分数；整波未受伤触发 `PERFECT WAVE`，奖励翻倍。
- **护盾**：抵挡一次伤害，最多 3 层；生命上限 5。
- **倍率**：击杀 +0.06（上限 x9.9），停火 2.2 秒后以 0.5/s 回落；每 25 连掉一个道具。
  倍率驱动辉光、音高与飞船光环。
- **局外成长**：历史最高波次解锁 META 加成（8 波 +1 命 / 15 波 +10% 射速 / 22 波免费技能），
  每局开局三选一；历史最高分与波次存在 `user://geometry_war.cfg`。
- **特殊波次**：每 7 波**精英波**（50% 精英、数量 62%）、每 11 波**宝箱波**（开局掉 3 个道具）。
- **难度曲线**：血量 `1.15^(波次-1)`（20 波后换挡）再整体 ×1.4；每波 `12 + 3×波次` 只（上限 56），开局先空投一批、批次随波次最多 4 只；大型怪死亡分裂 4~7 只小体——清场压力来自分裂与围剿，而不是弹幕。
- **击退**：子弹命中会沿命中方向击退敌人（小体推得多、精英与大型推得少）；撞墙反弹，不会被钉在角落。
- **回血**：额外命掉落概率降到 3%，且生命 ≥4 时不再掉落生命。
- **BOSS 战**：每 5 波（5 / 10 / 15…）替换普通波次。顶部有分段血条 + 延迟白条，击杀掉 3 个道具并给大额分数。
- **冲击波**：击杀 / 受击 / 清波都会触发屏幕空间折射波（带 RGB 色散与发光波峰）；受击时还会把周围敌人推开。
- **音乐**：启动时程序化合成 8 秒循环（120BPM），音量与音高随倍率上升。

## 实现要点

| 观感来源 | 做法 |
|---|---|
| 发光线条 | 颜色 HDR 值 > 1 + `WorldEnvironment` glow（需 `rendering/viewport/hdr_2d=true`） |
| 网格地面 | `arena.gd`：缓慢漂移 + 扫描光带 + 爆炸涟漪（网格被冲击波扭曲） |
| 多边形碎裂 | `debris.gd`：敌人轮廓拆成边，向外飞散旋转淡出 |
| 分叉闪电 | `lightning.gd`：穿透弹在多个敌人之间拉出主链 + 分支抖动电弧 |
| 黑洞内爆 | `vortex.gd`：精英/BOSS 死亡时的螺旋收束与吸附 |
| 残影 | `ghost.gd`：玩家高速移动留下轮廓残像 |
| BOSS 法阵 | `sigil.gd`：脚下旋转双环/六边形/刻度，颜色随阶段变化 |
| 受击故障 | `glitch.gdshader`：全屏水平切片位移 + RGB 分离 + 扫描线 |
| BOSS 场地升温 | 网格与边框在 BOSS 战期间渐变为红色，结束回落 |
| 倍率升温 | 倍率越高，全场 glow 强度、尘埃速度、玩家光环同步增强 |
| 激光预警 | `laser.gd`：细线预警 1 秒 → 高亮光束扫过，命中触发故障与冲击波 |
| 连杀雷暴 | CHAIN ≥20 后从屏幕外随机落雷，命中伤害 + 分叉电弧 |
| 六边冲击环 | `hexwave.gd`：精英/BOSS 死亡时扩张的锯齿多边形环 |
| 运动残迹 | 子弹与敌人保留 5 点位置历史，polyline 拖出尾迹（参考视频的密集 streaks） |
| 能量弹 | 41px 锥形光弹 + 两层高亮核心 + 尾迹，不再是单根线 |
| 厚闪电 | 9px 辉光 + 3.2px 白核 + 3 段分叉 |
| 命中反馈 | 每次击杀 0.03s 顿帧；命中加震屏/推镜/敌人 scale pop/更大火花 |
| 地图波动 | 网格默认直线；命中/爆炸冲击波注入涟漪与临时凹陷，平滑弯曲后恢复 |
| 常驻碎屑 | 260 条白色短光条 + 90 颗彩色微粒缓慢漂浮，填满空场 |
| 飞船底衬 | 飞船下方暗色圆盘，满屏爆光时仍能看清本体 |
| 漂浮尘埃 | `game.gd` 的 `_setup_dust()`，低透明度慢速粒子 |
| 暗角 | `assets/vignette.gdshader` 的径向渐变压暗，突出画面中心 |
| 锁定框 | `reticle.gd` 四个旋转弧段跟随最近敌人，让自动索敌可见 |
| 爆炸 | 双色粒子爆散 + 碎片条 + 双层扩散圆环（`fx.gd`） |
| 冲击波 | `assets/shockwave.gdshader`：全屏折射 + RGB 色散 + HDR 发光波峰 |
| 精英怪 | 双层反向旋转轮廓 + 更亮的 HDR 描边与更大体型 |
| 弹道 | 三段渐变线段 + 头部光点 + 命中火花与小圆环 |
| 屏幕震动 | 衰减弱 trauma 驱动 `Camera2D.offset`（不影响碰撞与瞄准） |
| 镜头冲击 | 击杀/受击时 `Camera2D.zoom` 短暂推近再回弹 |
| 全屏闪光 | HUD 上的白色 ColorRect，受击/清场时快速衰减 |
| 命中顿帧 | `Engine.time_scale` 短暂降低，用 real-time timer 恢复 |
| 飘分 | 带 pop 缩放的 `+分数` Label，上浮淡出 |
| 音效 | `sfx.gd` 启动时合成 WAV（扫频 + 噪声 + 指数包络） |

## 性能

- 网格背景是**单个全屏 shader**（`assets/grid.gdshader`）：漂移、扫描光带、涟漪扭曲、
  BOSS 红色场地、边框都在片元里算，逐帧只更新 4 个 uniform，没有逐帧几何重建
- 敌人内构/运动尾迹是**一次性构建的 `Line2D` 子节点**，靠 transform 旋转/移动；
  同屏 >64 只时才省略内构（视觉 LOD）
- 扩散圆环每 2 帧才重建一次几何并关闭抗锯齿（它曾是特效里最贵的一项）
- 闪电链抖动按 40Hz 重建、并发上限 10、随时间淡出
- 击杀特效有全局预算：爆炸 16 / 圆环 12 / 碎片 8，超出则跳过
- 普通击杀不再触发全屏冲击波 shader；仅大事件使用
- 子弹寿命 1.35s（覆盖竖版全屏射程）、同屏敌弹硬上限 64（纯碰撞版下通常为 0）
- 元素弹命中特效走节流（AOE / 连锁 / 减速均受 Fx 预算与冷却保护）

实测（第 21 波满配、`--seed=12345`、1280×720）：逐帧耗时 avg ≈ 6ms、p95 ≈ 10ms、
p99 ≈ 13ms，vsync 开启时稳定 60fps，无 33ms 掉帧。

## 调试

```bash
# 跑 2.5 秒后自动截图到 res://_shot.png 并退出（可指定时长）
godot --path D:/code/game/geometry-war -- --shot
godot --path D:/code/game/geometry-war -- --shot=12

# 帧时间报告：逐帧耗时百分位 avg/p50/p95/p99/max + 掉帧率（需窗口模式）
godot --path D:/code/game/geometry-war -- --startwave=21 --maxbuild --god --perf

# 确定性压测（48 只固定敌人 + 满配火力），A/B 用；测量前先热身一次
godot --path D:/code/game/geometry-war -- --bench --maxbuild --perf

# 直接弹出三选一卡面（卡面布局回归）
godot --path D:/code/game/geometry-war -- --drafttest --shot=1.5

# 卡池/拾取/联动/召唤日志
godot --path D:/code/game/geometry-war -- --seed=12345 --autoplay --draftlog --picklog --combolog

# BOSS 调试：直接从阶段 2 起、只打 BOSS
godot --path D:/code/game/geometry-war -- --startwave=10 --god --kill=bullets --bossphase=2 --bosslog

# 消融：逐项关掉子系统定位热点
godot --path D:/code/game/geometry-war -- --bench --perf --kill=glow,arena,sparks
godot --path D:/code/game/geometry-war -- --bench --perf --nofx --nobolt --noring --noburst
godot --path D:/code/game/geometry-war -- --startwave=21 --perf --lod=64 --noaa --noenemyart

# 自动瞄准 + 自动射击跑 20 秒，每 2 秒打印一次波次/分数/生命
godot --path D:/code/game/geometry-war -- --autoplay

# 同上但不还手，用来验证死亡与 GAME OVER 流程
godot --path D:/code/game/geometry-war -- --autoplay --idle

# 自动按下 1 选择第一张强化卡（验证暂停状态下的输入链路）
godot --path D:/code/game/geometry-war -- --autopick --shot=12

# 强制放一次冲击波 / 生成一只精英五边形，看效果
godot --path D:/code/game/geometry-war -- --shocktest --shot=1.25
godot --path D:/code/game/geometry-war -- --elitetest --shot=1.6

# 直接生成 BOSS（无敌玩家），看血条与弹幕；加 --bossquick 可快速击杀验证结算
godot --path D:/code/game/geometry-war -- --bosstest --shot=10
godot --path D:/code/game/geometry-war -- --bosstest --bossquick --autoplay

# 玩家无敌跑长局，观察难度曲线与 BOSS 波
godot --path D:/code/game/geometry-war -- --god --autoplay

# 自动试玩的三种模式：躲避 bot（默认）/ 站桩自动开火 / 完全不还手
godot --path D:/code/game/geometry-war -- --autoplay
godot --path D:/code/game/geometry-war -- --autoplay --no-move
godot --path D:/code/game/geometry-war -- --autoplay --idle

# 直接跳到第 18 波 + 满级 build（复现后期强度）
godot --path D:/code/game/geometry-war -- --startwave=18 --maxbuild --god --shot=8

# 单独看网格涟漪 / 冲击波 / 精英 / BOSS
godot --path D:/code/game/geometry-war -- --gridtest --shot=1.2
godot --path D:/code/game/geometry-war -- --shocktest --shot=1.25
godot --path D:/code/game/geometry-war -- --elitetest --shot=1.6
godot --path D:/code/game/geometry-war -- --bosstest --shot=6
```

> 首次用命令行跑之前，先让 Godot 扫描一次项目以注册 `class_name`：
> `godot --headless --editor --path D:/code/game/geometry-war --quit`

## 结构

```
geometry-war/
├── project.godot
├── scenes/main.tscn        # 只挂 game.gd，实体全部代码构造
├── assets/
│   ├── vignette.gdshader
│   ├── shockwave.gdshader
│   ├── glitch.gdshader
│   ├── fonts/              # 随包 Noto Sans SC（中文不依赖系统字体）
│   ├── art/                # 生图资产（bg / ui / decal / models/traced.json）
│   └── generated/          # Blender 输出（model_edges.json + 星云贴图）
├── tools/
│   ├── blender/gen_library_assets.py   # Blender 模型库生成器
│   ├── trace_silhouette.py             # 单张剪影追踪
│   ├── trace_virus_batch.py            # 病毒批次批量追踪
│   └── build_exe.ps1                   # 导出 exe + 刷新桌面快捷方式
└── scripts/
    ├── game.gd             # 波次 / 计分 / HUD / 奖励 / 镜头 / 顿帧
    ├── player.gd           # 玩家飞船（自动索敌 + 自动开火 + 强化 + 冲刺 + 元素弹）
    ├── enemy.gd            # 机械病毒敌人（分族 / 分裂 / 呼吸 / 减速 / 击退）
    ├── boss.gd             # 每 5 波的 BOSS（三阶段 / 冲锋+召唤+场地）
    ├── enemy_bullet.gd     # 保留的敌弹类（纯碰撞版无调用方）
    ├── laser.gd            # 旋转激光（预警 + 扫射）
    ├── bullet.gd           # 弹丸（伤害 / 穿透 / 四种元素外观）
    ├── pickup.gd           # 掉落道具（重力下坠）
    ├── upgrade_ui.gd       # 波间三选一 / 四选一强化卡面
    ├── hp_format.gd        # 怪物头顶血量缩写（K/M/G）
    ├── skill_cd_ring.gd    # HUD 技能冷却圆环
    ├── orbital.gd          # 轨道光矛（技能，纹理光柱+粒子）
    ├── drone.gd            # 环绕无人机（技能）
    ├── missile.gd          # 追踪导弹（技能）
    ├── mine.gd             # 感应地雷（技能，发光感应场）
    ├── well.gd             # 引力场（技能，多层漩涡+内吸粒子）
    ├── arena.gd            # 动态网格（漂移/扫描光带/涟漪）
    ├── reticle.gd          # 目标锁定框
    ├── ghost.gd            # 玩家残影
    ├── debris.gd           # 多边形碎裂
    ├── lightning.gd        # 分叉闪电
    ├── vortex.gd           # 黑洞内爆
    ├── hexwave.gd          # 锯齿六边冲击环
    ├── sigil.gd            # BOSS 法阵
    ├── loc.gd              # 中英双语文本层
    ├── palette.gd / ui_theme.gd / hud_frame.gd
    ├── model_art.gd        # Blender 线稿运行时重建
    ├── parallax_backdrop.gd # 视差背景
    ├── game_over_screen.gd # 结算画面
    ├── library/            # Model / Material / Art / Effect / Sound 库
    ├── fx.gd / ring.gd     # 粒子、碎片、扩散环与冲击波
    └── sfx.gd              # 程序化音效（autoload: Sfx）
```

**V8 读感修正**（见 `docs/PLAY_V8.md`）：中文改用随包的 Noto Sans SC
（`assets/fonts/`，不再依赖系统雅黑）；修复强化卡描述字压到隔壁卡片；小怪开火
改为齐射闸门，弹幕随波次而非枪手数增长；敌弹重写为单节点 + 烘焙贴图、敌人退出
物理 broadphase、LOD 阈值下调，同屏 50 敌人从 24ms 降到 16.6ms；协议卡取消
10 秒自动选择。
