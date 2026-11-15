# GEOMETRY WAR — V7 可玩性修正

本轮针对试玩反馈的 6 条问题逐条处理。所有改动都不依赖新的美术资源。

## 1. 移动太灵活、有"飘逸"感

`scripts/player.gd`

| 参数 | V6 | V7 |
|---|---|---|
| `ACCEL` | 3400 | **6200** |
| `DECEL`（松键制动） | （与加速同值） | **9000** |
| `STOP_EPS` | — | **18**（低于该速度直接归零） |

起停时间从约 0.13s 降到约 0.07s，松键不再有滑行尾巴。速度上限 `SPEED` 未改，
长距离移动手感与之前一致。

## 2. 敌方弹幕不明显

`scripts/enemy_bullet.gd`

- 弹体从 22px 尾迹 / 1.7px 芯 加长到 **34px 尾迹 / 2.4px 芯**，菱形本体放大约 22%。
- 新增白色外描边（4.4px, 60% 白）与 6px 红色柔晕，弹体在任何背景上都有清晰轮廓。
- 弹芯改为 88% 白 + 红色主体，并叠加 **18Hz 呼吸闪烁**：静态画面里也能靠时间维度跳出来。
- `z_index = 3` 固定画在敌人之上，不再被机体遮挡。
- 判定半径 `radius` 7 → **9.5**（判定与可见体积一致，避免"看着擦过去却中弹"）。

## 3. 掉落捡不完

`scripts/game.gd`

- 新增 `_vacuum_pickups()`：波次清空时把全场拾取物在 0.18–0.55s 内吸向玩家并逐颗结算，
  每颗之间 35ms 错峰，附带一圈 cyan 环与 pickup 音。
- 吸附用 `tween_method` **每帧重算落点**，玩家在过场里继续移动也不会吸偏。
- tween 设为 `TWEEN_PAUSE_PROCESS` + `ignore_time_scale`，清波后立刻弹强化卡（暂停场景树）
  也能吸完。
- 拾取节点加入 `pickup` 组，便于一次性取全场。

## 4. 全英文 / 中英混杂

新增 `scripts/loc.gd`（autoload `Loc`），约 150 条词条，覆盖 HUD、标题页、暂停菜单、
强化卡、协议、波次播报、掉落、受击、结算、局外成长。

- 默认 **中文**；标题页与暂停菜单按 **L** 切换，选择写入 `user://geometry_war.cfg`。
- 数据表（`UPGRADES` / `PROTOCOLS` / META）同时带 `title`+`title_zh`、`desc`+`desc_zh`，
  `Loc.card_title()` / `Loc.card_desc()` 按当前语言取值。
- 自动化可用 `--lang=en` / `--lang=zh` 强制语言，不写回存档。
- `UITheme.apply()` 在中文下把 ≤11px 的字号 +1，并把 `TEXT_FAINT` 提到 `TEXT_DIM`：
  汉字笔画密，小字号原来会糊成灰块。

## 5. 被击中反馈不明显

`scripts/game.gd` / HUD

- 舰体从一排 `▲` 改为 **5 格实体血条 + `n / 5` 数字**，护盾另有一条 3 格 amber 条。
- 掉舰体时：中央 `HULL BREACH -1` 提示 + 玩家处 `-1` 浮字 + 舰体数字变红回弹。
- 掉舰体不再播放 `death`（整局结束）音效，改为降调 `explode`，不再与死亡混淆。
- 护盾吸收有独立 `SHIELD ABSORBED` 提示。

## 6. 定时掉落奖励看不到 / 短波次触发不了

- 新增 **补给空投**：每局开局 8s 首次，之后每 15s 在玩家附近落一个补给。
- 每波清空额外保底一个，并在三种"随身/弹道"奖励间轮换。
- 三种新奖励（`scripts/game.gd` + `scripts/player.gd`）：
  - **随身无人机 ESCORT DRONE**：环绕无人机 +1（与技能无人机叠加，总数封顶 4）。
  - **连锁弹 CHAIN ROUNDS**：命中后向最近的未命中敌人连锁跳 1/2/3 次，伤害 55% 递减。
  - **闪电弹 ARC ROUNDS**：命中时 15%/30%/45%/60% 概率落一道额外电弧，伤害 80%。
- HUD 右下统计行新增 `连锁 +n` / `电弧 n%`，左下技能行显示无人机总数。

## 验证

截图：`_metrics/v21-title.png`、`v21-title-en.png`、`v21-draft-zh.png`、
`v21-pause-zh.png`、`v21-pause-en.png`、`v21-combat-zh.png`、`v21-exe-zh.png`、`v21-exe-en.png`。

headless 回归：`--startwave=1 --autoplay --bonustest --picklog` 跑到第 3 波，
`--god --startwave=6` 跑到 25 敌人同屏，均无脚本错误。

导出：`build/GeometryWar.exe`（128 MB，embed_pck），桌面快捷方式已刷新，
导出构建自截图确认中文 HUD、舰体条、补给统计均正常。

自动化参数：`--bonustest` 直接把连锁弹 / 闪电弹 / 3 台随身无人机拉满。
