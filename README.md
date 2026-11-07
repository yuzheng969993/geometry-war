# Geometry War

霓虹矢量风双摇杆射击原型（Godot 4.7）。致敬 Geometry Wars：纯几何图形 + HDR 发光描边，
没有贴图资源，所有视觉和音效都由代码生成。

## 运行

```bash
godot --path D:/code/game/geometry-war
```

或用编辑器打开 `project.godot` 后按 F5。

## 操作

| 操作 | 按键 |
|---|---|
| 移动 | WASD / 方向键 |
| 开火 | 自动（无需按键） |
| 重开 | 死亡后按 R |

**只用一个手就能玩**：飞船自动锁定最近敌人、平滑转向，对准后自动开火。你只需要走位。

## 玩法（肉鸽循环）

- **标题界面**：显示历史最高分（存在 `user://geometry_war.cfg`），按 `SPACE` 开始；带调试参数时自动跳过。
- **每波清完 → 三选一强化**：点卡片或按 `1/2/3`，游戏暂停等选择；死亡即结束本局，按 R 重开。
- **属性强化**（可叠加）：射速 / 多重弹 / 伤害 / 穿透 / 移速 / 护盾 / 磁力 / 弹速 / 额外命 /
  暴击（双倍伤害） / 幸运（掉落率）。
- **技能强化**（自带冷却的自动武器，升级缩短冷却/加伤）：
  - `ORBITAL LANCE` 轨道激光炮：每 10 秒锁定敌人最密的一列开炮
  - `NOVA BOMB` 新星炸弹：每 30 秒在自身周围范围爆炸 + 击退
  - `TESLA ARC` 连锁闪电：每 4 秒电击最近的 3~6 只敌人
  - `ORBIT SENTRY` 环绕无人机：绕玩家转并自动开火，每级 +1 台
  - `HOMING SWARM` 追踪导弹：每 3.5 秒锁定最近的敌人发射追踪弹
  - `PLASMA AURA` 等离子光环：身边常驻灼烧圈，持续伤害靠近的敌人
  - `GRAVITY WELL` 引力场：每 12 秒在敌群中心吸附并持续伤害
  - `MINE FIELD` 地雷：每 2.5 秒在脚下布感应雷，敌人靠近即爆
- HUD 左下角实时显示各技能剩余冷却。
- **连杀**：1.6 秒内连续击杀累计 CHAIN，每 10 连触发一次全屏环 + 震屏提示；CHAIN ≥20 时进入**雷暴**，每 0.3 秒随机落雷。
- **旋转激光**：第 10 波起周期性出现，先细线预警再高亮扫过全场，命中扣一条命；第 15 波起同时两束，BOSS 战也会出现。
- **敌人**：9 种造型与行为——切角方块（直冲）、箭形冲刺兵（游走+突进）、带刺五边形（重甲绕圈）、
  炮管枪兵（保持 250~320px 预判射击）、带裂缝分裂怪（死亡分裂 2~3 只）、星形绕行体、
  布场者（脚下生成 5 秒灼烧区）、织网者（边绕边点射）、
  **重甲护卫**（正面 115° 护盾，朝向玩家时减伤 50%）、**自爆雷**（贴近后 0.8 秒自爆 + 留灼烧区）。
  所有敌人带旋转内构与核心，并有摆动/绕圈/半径呼吸。
- **地图**：网格默认保持直线；子弹命中与爆炸的冲击波会把网格压出**临时凹陷/涟漪**，随后自动恢复，没有固定空洞。
- **BOSS**：血量按玩家**主炮 + 技能总 DPS** 自适应，目标 8~12 秒；每 5 波出现，三阶段。
  攻击：环形弹幕 / 瞄准扇形 / 冲刺突进（P2+）/ 横向弹幕墙（P2+）/ 场地分割危险带（P3）。
  三阶段身份：P1 慢而密、P2 冲锋更快、P3 场地分割期间本体锚定。击败后下一次强化 4 选 1。
- **掉落道具**：敌人有概率掉落 `R/M/S/K/B/x/+` 道具，靠近自动吸附，拾取即生效：
  `R` 射速、`M` 多重弹、`S` 护盾、`K` 随机技能 +1 级、`B` 立即引爆清场炸弹、
  `x` 倍率、`+` 额外命。
- **清波奖励**：`+50 × 波次` 分数；整波未受伤触发 `PERFECT WAVE`，奖励翻倍。
- **护盾**：抵挡一次伤害，最多 3 层；生命上限 5。
- **倍率**：击杀 +0.06（上限 x9.9），停火 2.2 秒后以 0.5/s 回落；每 25 连掉一个道具。
  倍率驱动辉光、音高与飞船光环。
- **局外成长**：历史最高波次解锁 META 加成（8 波 +1 命 / 15 波 +10% 射速 / 22 波免费技能），
  每局开局三选一；历史最高分与波次存在 `user://geometry_war.cfg`。
- **特殊波次**：每 7 波**精英波**（50% 精英、数量 62%）、每 11 波**宝箱波**（开局掉 3 个道具）。
- **难度曲线**：血量 `1.15^(波次-1)`（20 波后换挡 `1.09`）指数成长；每波 `12 + 3×波次` 只（上限 56），开局先空投 `6+波次` 只，批次随波次最多 4 只；第 4 波起出现会预判射击的**枪兵**，第 6 波起敌人死亡有概率炸出环形弹幕——站桩会死。
- **击退**：子弹命中不再累积击退；撞墙反弹，不会被钉在角落。
- **回血**：额外命掉落概率降到 3%，且生命 ≥4 时不再掉落生命。
- **BOSS 战**：每 5 波（5 / 10 / 15…）替换普通波次。BOSS 有三种攻击：环形弹幕、瞄准散射、旋转螺旋；66% / 33% 血量进入下一阶段——更快、弹更多、召唤小怪。顶部有血条，击杀掉 3 个道具并给大额分数。
- **冲击波**：击杀 / 受击 / 清波都会触发屏幕空间折射波（带 RGB 色散与发光波峰）；受击时还会把周围敌人推开。
- **音乐**：启动时程序化合成 8 秒循环（120BPM），音量与音高随倍率上升。
- 敌人从四边刷入：第 1 波方块，第 2 波三角冲刺兵，第 4 波五边形重甲。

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
- 子弹寿命 0.8s、同屏上限 56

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
│   └── glitch.gdshader
└── scripts/
    ├── game.gd             # 波次 / 计分 / HUD / 奖励 / 镜头 / 顿帧
    ├── player.gd           # 玩家飞船（自动索敌 + 自动开火 + 强化属性）
    ├── enemy.gd            # 三种几何敌人（随波次成长 + 精英变体）
    ├── boss.gd             # 每 5 波的 BOSS（三阶段 / 三种弹幕）
    ├── enemy_bullet.gd     # BOSS / 枪兵弹幕
    ├── laser.gd            # 旋转激光（预警 + 扫射）
    ├── bullet.gd           # 弹丸（伤害 / 穿透）
    ├── pickup.gd           # 掉落道具
    ├── upgrade_ui.gd       # 波间三选一强化卡面
    ├── orbital.gd          # 轨道激光炮（技能）
    ├── drone.gd            # 环绕无人机（技能）
    ├── missile.gd          # 追踪导弹（技能）
    ├── mine.gd             # 感应地雷（技能）
    ├── well.gd             # 引力场（技能）
    ├── arena.gd            # 动态网格（漂移/扫描光带/涟漪）
    ├── reticle.gd          # 目标锁定框
    ├── ghost.gd            # 玩家残影
    ├── debris.gd           # 多边形碎裂
    ├── lightning.gd        # 分叉闪电
    ├── vortex.gd           # 黑洞内爆
    ├── hexwave.gd          # 锯齿六边冲击环
    ├── sigil.gd            # BOSS 法阵
    ├── fx.gd / ring.gd     # 粒子、碎片、扩散环与冲击波
    └── sfx.gd              # 程序化音效（autoload: Sfx）
```
