# CONTENT V2 · 三个可开工的系统设计

> 项目：`D:/code/game/geometry-war`（Godot 4.7，幸存者类弹幕）
> 本轮范围：从 `docs/BALANCE_V2.md` §3 剩余提案中选 3 条，做到可直接开工：
> **WAVE PROTOCOL 波次协议（原 #7）**、**SKILL SLOTS 技能槽（原 #9）**、**LAST STAND 最后一搏（原 #10）**。
> 只做设计，不改代码。曲线、技能基础平衡、经济闭环、Top 5 落地的完整记录见 `docs/BALANCE_V2.md`，本文不重复。
> 数值口径：以 2026-11-08 当前工作树为准；行号会随并行迭代漂移，检索时优先用函数名。
> 当前工作树约：`game.gd` 2575 行、`enemy.gd` 807 行、`player.gd` 426 行、`boss.gd` 390 行（写入时）。

---

## 0. 本轮基线：三个设计会用到的当前值

> 这一节只列“设计时必须对齐”的现状，不重复 BALANCE_V2 的完整曲线。

### 0.1 波次、精英、宝箱、BOSS

| 项 | 当前值 | 代码位置 |
|---|---|---|
| BOSS 波 | 每 5 波（`wave % 5 == 0`） | `game.gd:start_wave` |
| 精英波 | 每 7 波，且不是 BOSS 波（`wave % 7 == 0 and wave % 5 != 0`） | `game.gd:start_wave` |
| 宝箱波 | 每 11 波（`wave % 11 == 0`），不覆盖 BOSS 波 | `game.gd:start_wave` |
| 普通波生成数 | `min(12 + wave * 3, 56)` | `game.gd:start_wave` |
| 精英波生成数 | 普通值 × `0.62` | `game.gd:start_wave` |
| 精英概率（普通波） | `clamp(0.05 + 0.025 * (wave - 3), 0, 0.28)` | `game.gd:_spawn_enemy` |
| 精英概率（精英波） | 每次生成 50% | `game.gd:_spawn_enemy` |
| 精英基础倍率 | HP ×2.6、速度 ×0.9、体积 ×1.3 | `enemy.gd:setup` |
| 精英词缀 | 已实现：`armored`（额外 25% 减伤）/ `swift`（速度 +35%、冲刺/射击冷却 -25%、HP -20%）/ `volatile`（死亡八方向弹幕） | `enemy.gd:_roll_affix`、`enemy.gd:damage`、`enemy.gd:_die` |
| BOSS 血量 | `max(300, int(_total_dps_est() * 0.45 * (6.0 + 0.7 * (n - 1))))`，`n = wave / 5` | `game.gd:_spawn_boss` |
| BOSS 奖励 | 3 个拾取 + 4 选 1 + `rerolls += 1` | `game.gd:_on_enemy_killed` |

### 0.2 掉落与分数

| 项 | 当前值 | 代码位置 |
|---|---|---|
| 每波掉落上限 | **8 个**；超出直接 `score += 150` | `game.gd:spawn_pickup` |
| 精英掉落 | 必掉 1 个 | `game.gd:_on_enemy_killed` |
| `big`（penta/BOSS/精英） | 50% 掉落 | `game.gd:_on_enemy_killed` |
| 普通敌人 | 12% 掉落 | `game.gd:_on_enemy_killed` |
| 清波 | 固定 +1 个 | `game.gd:_check_wave_clear` |
| 宝箱波 | 开波 +3 个 | `game.gd:start_wave` |
| 连杀里程碑 | 每 25 连 +1 个 | `game.gd:_on_enemy_killed` |
| 连杀超载 | 每 30 连触发 `_overload_blast`（半径 280、伤害 30×波次、击退） | `game.gd:_overload_blast` |
| 掉落权重 | rapid 24% / multi 20% / shield 16% / skill 14% / bomb 12% / mult 11% / life 3% | `game.gd:spawn_pickup` |
| 分数 | 击杀分 × 当前倍率（上限 9.9）；清波 `wave*50`，完美 `+wave*100` | `game.gd:_on_enemy_killed`、`_check_wave_clear` |
| RECALL 重抽 | 每局 3 次；每次 BOSS +1 | `game.gd:rerolls`、`_on_enemy_killed` |

### 0.3 玩家生存

| 项 | 当前值 | 代码位置 |
|---|---|---|
| 起始命数 | 3；卡牌/拾取上限 5 | `game.gd:lives`、`_apply_upgrade` |
| 护盾 | 最多 3 层；每层抵挡一次伤害；消耗后 0.9s 无敌 | `player.gd:add_shield`、`consume_shield` |
| 复活 | 原地复活到竞技场中心；2.0s 无敌 | `player.gd:respawn` |
| 主炮 | 基础间隔 0.10s；射速下限 0.52；弹数上限 3；伤害上限 4；暴击上限 0.60 | `player.gd:FIRE_INTERVAL`、`apply_upgrade` |
| 当前 Last Stand | 迭代 59 已落地第一版：`lives<=0` 后触发、`lives=1`、5s 无敌、射速 ×2；无减速、无伤害倍率、无存活判定/无成功结算 | `game.gd:_start_last_stand`、`_tick_last_stand` |

### 0.4 技能

| 项 | 当前值 | 代码位置 |
|---|---|---|
| 技能总数 | 8：LANCE / NOVA / TESLA / DRONE / MISSILE / AURA / WELL / MINE | `game.gd:UPGRADES` |
| 技能等级上限 | 4/3/4/3/4/4/3/4，合计 29 级 | `game.gd:UPGRADES` |
| 技能冷却 ID | `SKILL_CD_IDS` 只含 LANCE/NOVA/TESLA/MISSILE/WELL/MINE；DRONE/AURA 是常驻 | `game.gd:SKILL_CD_IDS` |
| 技能伤害波次成长 | `_wave_scale() = 1 + 0.06*(wave-1)` | `game.gd:_wave_scale` |
| 当前满级群体 DPS 合计 | **471.6**（无联动，波次系数 1；已按无人机修正重算） | 由 `game.gd` 公式与 BALANCE_V2 §2 口径推导 |
| 无人机满级 | 3 台 × 伤害 8 × 连发 2 / 0.63s = 76.2；子弹不吃暴击；AURA 在场时间隔 ×0.85 → 89.6 | `game.gd:_sync_drones`、`drone.gd` |
| 现有联动 | AURA→DRONE 射速 +18%；TESLA→MINE 爆炸后 3 目标电弧；WELL→NOVA 伤害 ×1.35 + 引力场 | `game.gd:_sync_drones`、`mine_boom`、`_cast_nova` |

### 0.5 暂停与 UI

| 项 | 当前值 | 代码位置 |
|---|---|---|
| 暂停 | ESC 呼出 `pause_menu.gd`；`get_tree().paused = true` | `game.gd:_toggle_pause`、`pause_menu.gd` |
| 抽卡 | `upgrade_ui.gd`，暂停场景树，`process_mode = ALWAYS`，1/2/3/4 选择，R 重抽 | `upgrade_ui.gd` |
| HUD 技能行 | 左下角单行 Label：`skills_label`，显示所有已拥有技能的冷却 | `game.gd:_update_skills_hud` |
| 提示命名 | “OVERLOAD” 已被 30 连的 `_overload_blast` 占用 | `game.gd:_overload_blast` |

> **命名约束**：Last Stand 的 toast/announce 使用 `LAST STAND`，不要用 `OVERLOAD`，避免与连杀超载混淆。

---

## 1. WAVE PROTOCOL 波次协议

### 1.1 一句话概念

**每隔 4 个非 BOSS 波，在开波前让玩家二选一：接受一个“本波风险 + 本波回报”的临时协议，用一波的难度换取资源、分数或 build 速度。**

### 1.2 问题与目标

现状的决策点只有“清波后的 3 选 1”，波次本身是固定脚本：普通/精英/宝箱/BOSS 按 5/7/11 轮转，玩家在第 1 波就知道第 50 波会发生什么。BALANCE_V2 #7 原提案是“每 10 波随机 1 个协议”，但 10/20/30/40/50 全是 BOSS 波，按“BOSS 波除外”会永远不触发，必须修正节奏。

设计目标：

1. 每局约 10 次“有代价的选择”，但不增加永久数值膨胀。
2. 复用现有敌人、掉落、分数、精英词缀系统，不新增敌人类型。
3. 单波生效，清波即复位；失败不会追加惩罚。
4. 卡面 2 秒内可读：风险一行、回报一行、本波有效。
5. 与精英波、宝箱波、BOSS 波有明确的叠加/排除规则，不能出现“协议把 BOSS 波变成普通波”的漏洞。

### 1.3 触发条件与节奏

**触发条件**

```text
wave % 4 == 0 and wave % 5 != 0
```

- 每 4 波一次；BOSS 波（5 的倍数）不触发。
- 第一次在第 4 波；此时玩家约有 3 次抽卡，能理解风险/回报。
- 50 波内触发波次：**4, 8, 12, 16, 24, 28, 32, 36, 44, 48**（共 10 次）。
- 跳过 20/40 两个 BOSS 波，所以 16→24、36→44 之间各有一个 8 波空档；这是有意的“BOSS 前喘息”。
- 第 28 波同时是精英波；第 44 波同时是宝箱波。叠加规则见 1.7。

**触发时机**

在 `start_wave()` 中：

1. `wave += 1`；
2. 若是 BOSS 波，走现有 BOSS 流程，不弹协议；
3. 计算基础波型（精英/宝箱/普通）和基础 `spawn_left`；
4. 若是协议波，暂停场景树，显示 2 张协议卡；
5. 玩家选择后应用修饰符，解除暂停；
6. 继续播报波次、生成敌人。

协议选择发生在“敌人尚未生成”时，所以不会出现“选完协议后场上已经有一半敌人”的情况。

**选择规则**

- 严格二选一：2 张卡，无“跳过”按钮。
- 10 秒倒计时；超时自动选左卡，toast `AUTO-SELECTED`。
- 不可重抽（RECALL 只用于强化卡，不用于协议）。
- 同一局内不连续出现同一个协议（`last_protocol_id`）；如果可选池只剩 1 条，允许重复。
- 如果可选池不足 2 条，用 `SAFE PASS` 补位：`+500 分`，无修饰符。

### 1.4 选项池

> 首版建议先上 6 条核心协议；扩展 4 条可随后续小版本加入。所有协议只持续本波，清波/死亡即复位。
> “分数 ×”同时作用于本波击杀分和清波/完美奖励；“掉落上限”是在当前 8 的基础上加，不是替换。

#### 首版 6 条（核心池）

| # | 名称 | 风险（本波） | 回报（本波） | 适用条件 | 设计意图 |
|---:|---|---|---|---|---|
| 1 | **OVERCLOCK 超频** | 敌人 HP ×1.25 | 掉落上限 8→12；分数 ×1.25 | 任意 | 用更多 HP 换更多 build 资源；缺卡时的高风险补给 |
| 2 | **BLITZ 闪击** | 敌人移速 ×1.30 | 敌人 HP ×0.85；玩家射速 ×1.15；分数 ×1.20 | `wave >= 3` | 更快更脆；适合近身/AoE；对 bomber、volatile 精英更危险 |
| 3 | **TRUCE 休战** | 下一只 BOSS 最大 HP ×1.20（不叠加） | 本波无精英（取消精英波与 0.62 数量惩罚）；立即 +1 重抽 | `wave >= 4` | 安全阀；把风险推迟到 BOSS，适合残血或 build 未成型 |
| 4 | **TREASURE HUNT 寻宝** | 敌人 HP ×1.15 | 额外 +3 个拾取；掉落上限 8→10；分数 ×1.10 | 任意 | 加速 build；与宝箱波叠为 +6 |
| 5 | **SWARM 虫潮** | 生成数 +8（上限 64） | 敌人 HP ×0.75；掉落上限 +1；分数 ×1.25 | `wave >= 4` | 更多击杀、更多连杀/超载；适合 AURA/NOVA/TESLA |
| 6 | **SKILL SURGE 技能涌动** | 敌人 HP ×1.15 | 技能冷却 ×0.70；技能伤害 ×1.15；分数 ×1.15 | 至少拥有 1 个主动技能 | 技能 build 的高光波；与技能槽的 4 主动位联动 |

#### 扩展 4 条（条件池）

| # | 名称 | 风险（本波） | 回报（本波） | 适用条件 | 设计意图 |
|---:|---|---|---|---|---|
| 7 | **SIEGE 围攻** | 敌人 HP ×1.40；精英概率 +5 个百分点 | 生成数 ×0.75；分数 ×1.30 | `wave >= 5`，非精英波 | 少而硬；MISSILE/LANCE/MINE 等单体 build 的优势波 |
| 8 | **GLASS ENGINE 玻璃引擎** | 玩家移速 ×0.80；护盾失效（清空现有护盾，护盾拾取转 +250 分） | 玩家伤害 ×1.30；分数 ×1.40 | `wave >= 4` | 高风险高回报；适合无伤/远程玩家 |
| 9 | **DROUGHT 干旱** | 本波不产生任何掉落（不转分数） | 玩家伤害 ×1.40；分数 ×2.00 | `wave >= 6`，非宝箱波 | 用一局的 build 成长换分数；冲分/冲刺用 |
| 10 | **ELITE HUNT 猎杀** | 精英概率 +15 个百分点（上限 0.43） | 每只精英击杀 +0.10 倍率（本波最多 +0.50）且 +1 拾取（计入上限）；分数 ×1.30 | `wave >= 7`，非精英波 | 利用精英词缀的高风险波；奖励连杀/倍率 |

**权重**

| 名称 | 权重 | 说明 |
|---|---:|---|
| OVERCLOCK | 1.2 | 通用资源型，默认高一点 |
| BLITZ | 1.0 | 通用 |
| TRUCE | 1.0 | 安全阀，保证每轮至少有一个“稳”选项的概率 |
| TREASURE HUNT | 1.0 | 通用 |
| SWARM | 1.0 | 通用 |
| SKILL SURGE | 0.9 | 无技能时过滤 |
| SIEGE | 0.9 | 非精英波才出现 |
| GLASS ENGINE | 0.8 | 高风险 |
| DROUGHT | 0.5 | 极端冲分 |
| ELITE HUNT | 0.8 | 非精英波才出现 |

**候选池生成顺序**

1. 过滤 `min_wave` 不满足的选项；
2. 过滤 `requires_skill` 不满足的选项；
3. 过滤与当前波型冲突的选项（如 SIEGE/ELITE HUNT 不在精英波出现；DROUGHT 不在宝箱波出现）；
4. 去掉 `last_protocol_id`；
5. 按权重无放回抽 2 条；
6. 若不足 2 条，用 `SAFE PASS` 补位。

### 1.5 数值与结算顺序

#### 修饰符字段

| 字段 | 默认 | 作用 | 复位 |
|---|---:|---|---|
| `wave_hp_mult` | 1.0 | 敌人 HP 乘区（在基础 HP、精英 ×2.6 之后） | 清波/死亡 |
| `wave_speed_mult` | 1.0 | 敌人移速乘区 | 清波/死亡 |
| `wave_spawn_mult` | 1.0 | 生成数乘区 | 清波/死亡 |
| `wave_spawn_add` | 0 | 生成数加值 | 清波/死亡 |
| `wave_elite_bonus` | 0.0 | 精英概率加成（绝对值，不是百分比） | 清波/死亡 |
| `wave_elite_disable` | false | 本波不生成精英 | 清波/死亡 |
| `wave_drop_cap` | 8 | 本波掉落上限 | 清波/死亡 |
| `wave_drop_chance_mult` | 1.0 | 普通/big 掉落概率乘区 | 清波/死亡 |
| `wave_drop_suppress` | false | 本波完全不产生拾取（含清波/宝箱/连杀） | 清波/死亡 |
| `wave_score_mult` | 1.0 | 本波击杀分/清波分乘区 | 清波/死亡 |
| `wave_player_damage_mult` | 1.0 | 玩家伤害乘区（与 Last Stand 乘算，上限 3.0×） | 清波/死亡 |
| `wave_player_speed_mult` | 1.0 | 玩家移速乘区 | 清波/死亡 |
| `wave_fire_rate_mult` | 1.0 | 玩家射速乘区 | 清波/死亡 |
| `wave_skill_cd_mult` | 1.0 | 主动技能冷却乘区 | 清波/死亡 |
| `wave_skill_damage_mult` | 1.0 | 主动技能伤害乘区 | 清波/死亡 |
| `wave_shield_disable` | false | 护盾失效 | 清波/死亡 |
| `next_boss_hp_mult` | 1.0 | 下一只 BOSS 最大 HP 乘区；不叠加，最高 1.2 | 该 BOSS 生成后 |

#### 结算顺序（必须按这个顺序）

1. **基础波型**：按 5/7/11 规则算出 BOSS/精英/宝箱/普通，以及基础 `spawn_left`。
2. **协议生成修正**：
   - 若 `TRUCE` 取消精英波：先去掉 `elite_wave` 与 `0.62` 数量惩罚，再应用其他生成修正。
   - `spawn_left = clamp(round(base * wave_spawn_mult) + wave_spawn_add, 1, 64)`。
3. **精英概率**：
   - 若 `wave_elite_disable`：`elite_chance = 0`；
   - 否则 `elite_chance = clamp(base + wave_elite_bonus, 0, 0.43)`。
   - 精英波基础 50% 不在 ELITE HUNT 的适用条件内，避免 65% 精英。
4. **敌人 HP/速度**：在 `Enemy.setup()` 内，先算基础 HP/速度，再乘精英 ×2.6/×0.9，最后乘 `wave_hp_mult`/`wave_speed_mult`；最终速度不超过该敌人 `setup` 初始 `speed` 的 2.4×（包含波次/精英/协议/词缀）。
5. **掉落**：
   - `wave_drop_suppress` 为真：本波 `spawn_pickup` 直接返回，不给溢出分；
   - 否则 `cap = wave_drop_cap`；普通/big 概率 × `wave_drop_chance_mult`，上限 100%；
   - 溢出仍按当前代码 `score += 150`。
6. **分数**：
   - 击杀：`gain = int(round(points * multiplier * wave_score_mult))`；
   - 清波：`bonus = int(round((wave * 50 + (perfect ? wave * 100 : 0)) * wave_score_mult))`。
7. **玩家侧**：
   - 伤害：`wave_player_damage_mult` 在伤害入口乘算；
   - 射速：`fire_cd = FIRE_INTERVAL * fire_interval_scale / wave_fire_rate_mult`；
   - 技能冷却：`_skill_cooldown()` 返回值 × `wave_skill_cd_mult`；
   - 技能伤害：主动技能伤害 × `wave_skill_damage_mult`；
   - 护盾失效：选协议时 `player.shields = 0`，护盾拾取转 +250 分。
8. **延迟 BOSS 税**：`TRUCE` 选完后 `next_boss_hp_mult = 1.2`；在 `_spawn_boss()` 里 `target_hp = int(target_hp * next_boss_hp_mult)`，生成后复位 1.0。重复选 TRUCE 只刷新，不叠加。

#### 具体公式对照

| 协议 | 公式/落点 |
|---|---|
| OVERCLOCK | `wave_hp_mult = 1.25`；`wave_drop_cap = 12`；`wave_score_mult = 1.25` |
| BLITZ | `wave_speed_mult = 1.30`；`wave_hp_mult = 0.85`；`wave_fire_rate_mult = 1.15`；`wave_score_mult = 1.20` |
| TRUCE | `wave_elite_disable = true`；若当前是精英波则 `elite_wave = false` 且 `spawn_left` 去掉 0.62；`rerolls += 1`；`next_boss_hp_mult = 1.2` |
| TREASURE HUNT | `wave_hp_mult = 1.15`；`wave_drop_cap = 10`；`wave_score_mult = 1.10`；开波额外 3 次 `spawn_pickup` |
| SWARM | `wave_spawn_add = 8`，上限 64；`wave_hp_mult = 0.75`；`wave_drop_cap = 9`；`wave_score_mult = 1.25` |
| SKILL SURGE | `wave_hp_mult = 1.15`；`wave_skill_cd_mult = 0.70`；`wave_skill_damage_mult = 1.15`；`wave_score_mult = 1.15` |
| SIEGE | `wave_hp_mult = 1.40`；`wave_spawn_mult = 0.75`；`wave_elite_bonus = 0.05`；`wave_score_mult = 1.30` |
| GLASS ENGINE | `wave_player_speed_mult = 0.80`；`wave_shield_disable = true`；`wave_player_damage_mult = 1.30`；`wave_score_mult = 1.40` |
| DROUGHT | `wave_drop_suppress = true`；`wave_player_damage_mult = 1.40`；`wave_score_mult = 2.00` |
| ELITE HUNT | `wave_elite_bonus = 0.15`；精英击杀 +0.10 倍率（本波最多 +0.50）且 +1 拾取；`wave_score_mult = 1.30` |

### 1.6 如何显示

#### 开波选择界面

沿用 `upgrade_ui.gd` 的深色遮罩、描边、胶囊标签视觉，但使用一个新的 `protocol_ui.gd`（CanvasLayer，`process_mode = ALWAYS`，layer 22，位于 HUD 之上、强化卡 layer 20 之上但不遮暂停菜单 layer 40）。

- 标题：`WAVE %d  ·  WAVE PROTOCOL`
- 副标题：`CHOOSE ONE — THIS WAVE ONLY`
- 2 张卡，每张 420×300，左右各 200 边距。
- 卡面内容：
  1. 顶部：`WAVE 28 · ELITE WAVE` 或 `WAVE 12 · NORMAL`；
  2. 名称：`OVERCLOCK`（28px）；
  3. `RISK` 行：红色 `ENEMY HP +25%`；
  4. `REWARD` 行：金色 `DROP CAP 8 → 12 · SCORE ×1.25`；
  5. 角标：`THIS WAVE`；TRUCE 额外显示 `NEXT BOSS +20%`；
  6. 底部键帽 `1` / `2`。
- 10 秒倒计时环/数字在标题右侧；最后 3 秒变红并加速闪烁。
- 点击卡片或按 1/2 选择；无 R 重抽。

#### 波内 HUD 横幅

在 `wave_label` 下方（约 `(440, 52)`，400×22）显示一条协议横幅：

```text
PROTOCOL  OVERCLOCK  ·  HP +25%  ·  DROPS 12
```

- 风险词红色，回报词金色，协议名青色。
- 持续整波；清波时随 `announce(WAVE CLEAR)` 一起淡出。
- `TRUCE` 的延迟税单独在 BOSS 血条左侧显示小标记：`BOSS +20%`，直到 BOSS 生成。

#### 与抽卡/播报的衔接

- 协议选择发生在“WAVE CLEAR → 抽卡 → 下一波”的抽卡之后；不要在抽卡界面叠加协议卡。
- 选择后播报：`announce("PROTOCOL\nOVERCLOCK", 协议色, 0.8)`，再播报 `WAVE %d`。
- 协议奖励的分数/掉落在该波内即时结算，不需要在清波后再弹一次面板。

### 1.7 与精英波 / 宝箱波 / BOSS 波的关系

| 波类型 | 基础规则 | 与协议叠加 |
|---|---|---|
| 普通波 | 无特殊 | 全部协议可用 |
| 精英波（7 的倍数，非 5） | 生成数 ×0.62；每次生成 50% 精英；精英带词缀 | 先应用基础精英波，再应用协议。`TRUCE` 取消精英波并去掉 0.62；`SIEGE`/`ELITE HUNT` 不在精英波候选池 |
| 宝箱波（11 的倍数） | 开波 +3 拾取 | 基础 +3 先出，协议 +3 后出；都计入本波上限（TREASURE HUNT 时上限 10，合计最多 6 个宝箱拾取） |
| BOSS 波（5 的倍数） | 无协议；4 选 1 +1 重抽 | 不触发协议；`TRUCE` 的 `next_boss_hp_mult` 保留到下一只 BOSS；BOSS 波本身不受任何本波协议影响 |
| 协议波（4 的倍数，非 5） | 2 选 1 | 可与精英波（28）、宝箱波（44）重叠；按“基础波型 → 协议”顺序结算 |

**叠加原则**

- 生成数：先乘基础精英波 0.62，再乘协议 `wave_spawn_mult`，最后加 `wave_spawn_add`，clamp 到 1~64。
- HP：基础 × 波次曲线 × 精英 2.6 × 协议 `wave_hp_mult`；精英词缀的 HP 修正（swift -20%）在最后。
- 掉落：基础掉落规则 → 协议上限/概率 → 溢出 +150。
- 分数：基础分数 × 倍率 × 协议 `wave_score_mult`；倍率仍上限 9.9。

**为什么 BOSS 波不弹协议**

- BOSS 波已经有 4 选 1 +1 重抽 + 3 拾取，决策密度足够；
- 协议在 BOSS 波会干扰 BOSS TTK 目标（12s），而 BOSS 血量公式基于 `_total_dps_est()`，不适合再乘一层；
- 如果以后要加“BOSS 协议”，应单独设计，并让 BOSS 血量公式读取协议修正。

### 1.8 失败处理

| 场景 | 处理 |
|---|---|
| 10 秒未选择 | 自动选左卡；toast `AUTO-SELECTED`；不扣任何资源 |
| 可选池 < 2 条 | 用 `SAFE PASS` 补位：`+500 分`，无修饰符；卡面写 `NO MODIFIER` |
| 选项引用的系统不存在（如 SKILL SURGE 但玩家 0 技能） | 候选池过滤；不会出现 |
| 本波是 BOSS 波 | 不触发；`next_boss_hp_mult` 保留到下一只 BOSS |
| 玩家在协议波死亡 | 协议立即结束；修饰符清零；无额外惩罚；Last Stand 仍可触发 |
| 清波时 | 先算清波分（含 `wave_score_mult`），再复位修饰符；已生成的拾取不回收 |
| 玩家重开 | 所有协议状态、`next_boss_hp_mult`、`last_protocol_id` 清零 |
| 同一协议连续出现 | 禁止；若池中只剩它，允许 |
| 多次选择 TRUCE | `next_boss_hp_mult` 不叠加，保持 1.2；每次仍给 +1 重抽 |
| 协议加怪但 `spawn_left` 提前归零 | 协议加值在生成前写入 `spawn_left`；`_check_wave_clear` 仍检查 `enemies.is_empty()`，不会提前清波 |
| 宝箱波 + TREASURE HUNT 达到上限 | 超出部分每个 +150 分（沿用当前掉落上限逻辑） |
| DROUGHT + 宝箱波 | 候选池排除 DROUGHT；若未来放开，则宝箱拾取也被抑制，且不转分数 |
| 协议选择时暂停菜单/抽卡界面已打开 | 不允许同时打开；协议优先级低于抽卡、高于普通暂停 |

### 1.9 与现有系统的联动

| 系统 | 联动 |
|---|---|
| `start_wave` | 协议在基础波型计算后、生成前插入；BOSS 分支提前返回 |
| `_spawn_enemy` | 读取 `wave_hp_mult`/`wave_speed_mult`/`wave_elite_bonus`/`wave_elite_disable` |
| `Enemy.setup` | HP/速度乘区；精英词缀在协议之后结算（armored/swift/volatile 仍生效） |
| `spawn_pickup` | 读取 `wave_drop_cap`/`wave_drop_chance_mult`/`wave_drop_suppress`；溢出 +150 不变 |
| `_on_enemy_killed` | 击杀分 × `wave_score_mult`；ELITE HUNT 的 +0.10 倍率/上限 +0.50；精英必掉/50%/12% 仍按原规则 |
| `_check_wave_clear` | 清波分 × `wave_score_mult`；清波后 `_reset_protocol()`；清波 +1 拾取受 `wave_drop_suppress` 影响 |
| `_spawn_boss` | `next_boss_hp_mult` 乘到 `target_hp`；生成后复位；BOSS 奖励不变 |
| `_skill_cooldown` | 主动技能冷却 × `wave_skill_cd_mult`；DRONE/AURA 不受冷却影响 |
| `Player._shoot` | `wave_fire_rate_mult`；不要直接改 `fire_interval_scale`，避免永久属性污染 |
| `collect_pickup` | GLASS ENGINE 时护盾拾取转 +250 分；DROUGHT 时不会生成拾取 |
| 精英词缀 | SIEGE/ELITE HUNT 增加精英数量 → 更多 armored/swift/volatile；TRUCE 取消精英 → 本波无词缀 |
| 连杀超载 | SWARM/BLITZ 增加击杀 → 更多 30 连 `_overload_blast`；协议分数乘区不改变超载伤害 |
| Last Stand | `wave_player_damage_mult` 与 Last Stand 的 2.0× 乘算，上限 3.0×；DROUGHT/GLASS ENGINE 可在 Last Stand 中叠加 |
| 技能槽 | SKILL SURGE 只影响 4 个主动槽；储备技能不吃冷却/伤害加成；储备联动不受影响 |
| 暂停菜单 | 协议选择时 `get_tree().paused = true`；`protocol_ui` 必须 `PROCESS_MODE_ALWAYS`；ESC 不关闭协议卡 |

### 1.10 实现难度：中

**为什么是中**

- 不需要新敌人、新掉落类型、新存档字段；
- 大部分是“读一个全局修饰符 + 在一处入口乘算”；
- 主要成本在协议 UI、候选池过滤、与精英/宝箱的叠加顺序、测试矩阵。

**工作拆分**

1. `scripts/wave_protocol.gd`：协议常量池、权重、eligibility、`apply(id)`/`reset()`。
2. `game.gd`：`start_wave()` 插入协议流程；新增 `wave_*` 字段；`_reset_protocol()`。
3. `enemy.gd:setup`：HP/速度乘区；`_spawn_enemy` 精英概率修正。
4. `spawn_pickup`/`_on_enemy_killed`/`_check_wave_clear`：掉落上限、概率、分数、清波复位。
5. `_spawn_boss`：`next_boss_hp_mult`。
6. `_skill_cooldown`、`Player._shoot`、`collect_pickup`：玩家侧修正。
7. `scripts/protocol_ui.gd`：2 卡选择、10 秒倒计时、自动选择；复用 `upgrade_ui` 的卡面组件或复制其 StyleBox。
8. HUD：协议横幅、倒计时、BOSS 税标记。
9. `game._input`：ESC 的 guard 加入 `protocol_ui.visible`，协议选择期间不能打开暂停菜单；抽卡/暂停期间不能打开协议。
10. 调试参数：`--protocoltest`、`--protocol=overclock`、`--protocollog`、`--seed=` 复现。

**估时**：程序 2~3 天；UI 1~2 天；测试/调参 1~2 天。

### 1.11 风险与备选方案

| 风险 | 说明 | 缓解 |
|---|---|---|
| 选项太复杂，玩家不读 | 10 条协议、每条两行数值 | 首版只上 6 条；卡面只显示“风险/回报”各一行；HUD 横幅只保留 2 个关键词 |
| 风险选项没人选 | 玩家倾向安全 | 每轮至少保证 1 条安全/资源型（TRUCE/TREASURE/OVERCLOCK）；记录选择率，单选项 >65% 就调权重 |
| 风险选项过强 | 高玩滚雪球 | 所有协议单波生效；分数乘区不加到 BOSS；DROUGHT/GLASS 高风险 |
| 与精英波叠加过难 | 28 波精英 + OVERCLOCK/SWARM | 精英波排除 SIEGE/ELITE HUNT；TRUCE 可取消；卡面标注 `ELITE WAVE` |
| 掉落上限被协议绕过 | OVERCLOCK 12、TREASURE 10 | 仍受硬上限；溢出 +150；不引入永久掉落上限 |
| 延迟 BOSS 税被遗忘 | 玩家忘了下一只 BOSS +20% | BOSS 血条旁常驻 `BOSS +20%` 标记；BOSS 生成后消失 |
| 暂停/抽卡状态冲突 | 协议卡与抽卡/暂停同时打开 | 协议优先级明确；`process_mode = ALWAYS`；ESC 不可关闭协议卡 |

**备选方案**

- **A（更轻）**：不做 2 选 1，开波随机 1 个协议，只显示“本波协议”；实现成本减半，但失去“选择”的核心价值。不推荐。
- **B（更重）**：协议做成 3 选 1，并允许花费重抽；决策更丰富，但卡面更挤、节奏更慢。首版不推荐。
- **C（更稳）**：只做“风险/回报”两类各 3 条，共 6 条；去掉 DROUGHT/GLASS/ELITE HUNT。适合小版本。
- **D（BOSS 协议）**：BOSS 波也弹协议，但只给“BOSS 弱点/额外阶段”类选项；需要单独调 BOSS 血量公式，放到下一版。

### 1.12 验收标准

- 50 波内触发 10 次协议；不出现 BOSS 波触发。
- 28 波（精英）和 44 波（宝箱）能正确叠加；TRUCE 在 28 波能取消 0.62 惩罚并恢复普通生成数。
- 协议选择超时 10s 自动选左卡；无死锁、无暂停残留。
- 每个协议的数值与 1.5 表一致；清波后所有 `wave_*` 复位。
- 同一局不连续出现同一协议；候选池不足 2 条时 SAFE PASS 生效。
- 自动试玩 60 分钟无报错；协议波清波时间相对普通波不超过 +35%（模型/实测）。

---

## 2. SKILL SLOTS 技能槽

### 2.1 一句话概念

**8 个技能最多装备 4 个，其余进入“储备”；局内暂停可随时换装，用 4 个主动位换取 build 选择、协同取舍和针对波型的适应性。**

### 2.2 为什么这样设计：从“全都要”到“选 4 个”

**现状**

- 8 个技能全部自动施放：LANCE/NOVA/TESLA/MISSILE/WELL/MINE 走冷却，DRONE/AURA 常驻；
- 按 BALANCE_V2 的理想 build 口径，技能 29 级 + 主炮 17 级 = 46 级；按“每波 1 张卡”，第 47 波左右可以拿满这套 46 级 build（卡池名义 66 级，P6 指出实际 64 级，但不会在一局内拿完）；
- 技能伤害随 `_wave_scale()` 线性成长，主炮在第 17 波封顶；BALANCE_V2 §1 显示第 50 波技能贡献约占总 DPS 的 75%；
- 结果：每局的最终形态都是“8 技能全开”，抽卡只决定顺序，不决定身份；玩家的操作只剩走位。

**4 槽后的变化**

- 组合数：从 1 种“全都要”变成 `C(8,4)=70` 种主动组合（还不计等级和储备）；
- 角色分工：AoE（AURA/NOVA/TESLA）、单体（MISSILE/LANCE/MINE）、控场（WELL）、持续（DRONE）必须取舍；
- 协同取舍：AURA→DRONE、TESLA→MINE、WELL→NOVA 三组联动，4 槽最多容纳 2 组；玩家要决定“保哪一组”；
- 储备换装：BOSS 前换单体、虫潮前换 AoE；不需要重新练级，等级保留；
- 这不是纯削弱：主动技能 +20%、储备技能每级 +1% 联动，把“全都要”的强度部分转移到“选得对”。

**设计边界**

- 技能槽只限制“主动施放/常驻”的技能，不限制主炮、属性卡、掉落；
- 储备技能仍然可以被抽到、被技能拾取升级、被 META FREE SKILL 升级；
- 储备不是“仓库”，是“可换装的第二套牌”；换装只在暂停时发生，不增加战斗中的操作负担。

### 2.3 规则与槽位解锁

#### 槽位解锁节奏

| 槽位 | 解锁时机 | 理由 |
|---:|---|---|
| 1 | 开局 | 第一个技能立即有位置 |
| 2 | 开局 | 前 3 波保证至少 1 张技能卡，2 槽足够早期体验 |
| 3 | 清波 4 后 | 第 5 波是第一个 BOSS；让玩家在 BOSS 前多一个主动位 |
| 4 | 清波 9 后 | 第 10 波是第二个 BOSS；中期成型，开始出现“第 5 个技能进储备”的取舍 |

- 解锁时 toast：`SLOT 3 UNLOCKED — TAB TO MANAGE`，附一次 `Fx.ring`。
- 槽位 3/4 未解锁时，HUD 显示 `LOCKED @ WAVE 4` / `LOCKED @ WAVE 9`。
- 首版不做“满级技能额外 +1 槽”（BALANCE_V2 #9 的旧提案），避免 5 槽重新变成“全都要”。

#### 获取与分配

| 场景 | 规则 |
|---|---|
| 获得新技能，有空槽 | 自动装备到最左空槽 |
| 获得新技能，无空槽，储备 <4 | 自动进入储备；toast `SKILL TESLA → RESERVE` |
| 获得新技能，无空槽，储备已满（已拥有 8 个技能） | 不会出现“新技能”；已拥有但未满级的技能仍可出现在抽卡池（升级主动/储备）；技能拾取转 +400 分（沿用当前空池逻辑） |
| 获得已拥有技能 | 等级 +1；无论它在主动还是储备 |
| 技能满级 | 不再进入抽卡池；仍可装备/储备 |
| META FREE SKILL | +1 级；有空槽则装备，否则进储备；卡面显示 `EQUIP`/`RESERVE` |
| 技能拾取 | 随机一个未满级技能 +1；若该技能未拥有，按“新技能”规则分配；toast 标明 `ACTIVE`/`RESERVE` |
| 抽卡卡面 | 技能卡增加槽位徽章：`ACTIVE` / `RESERVE` / `EQUIP` / `MAX` |

#### 换装规则

| 规则 | 说明 |
|---|---|
| 换装入口 | 暂停菜单（ESC）→ `TAB` 打开 LOADOUT；或游戏中直接 `TAB` 打开 LOADOUT 并暂停 |
| 换装范围 | 主动槽 ↔ 储备；不能把两个主动互换位置（首版不做排序，减少 UI 复杂度） |
| 等级 | 保留，不降级、不重置 |
| 冷却 | 保留当前冷却；换入技能若冷却已好，设置最低 1.5s 换装锁定，防止瞬间双发 |
| 持续效果 | DRONE 换下：现有无人机立即 despawn；AURA 换下：光环立即关闭；MINE/WELL 已放置的实体保留到自然结束 |
| 协同 | 立即重算：AURA 不在主动位，DRONE 不再获得 +18% 射速；TESLA 不在主动位，MINE 不再放电；WELL 不在主动位，NOVA 不再变 GRAVITY NOVA |
| 限制 | 抽卡界面、游戏结束、Last Stand 期间禁止换装；BOSS 战中允许（暂停换装是设计的一部分） |
| 次数 | 不限次数；每次换装只受 1.5s 锁定，不消耗资源 |
| 空槽 | 允许留空；空槽不提供任何收益 |

#### 主动/储备的数据关系

- `up_levels` 仍是“拥有等级”的唯一真源；
- `active_skills: Array[String]` 最多 4 个，按槽位顺序；
- `reserve_skills: Array[String]` 最多 4 个；
- 辅助函数：
  - `owned_lvl(id)` = `up_levels[id]`；
  - `active_lvl(id)` = `active_skills.has(id) ? up_levels[id] : 0`；
  - 所有“施放/常驻/协同”判定用 `active_lvl`；
  - 所有“卡池/升级上限/储备联动”判定用 `owned_lvl`。

### 2.4 数值：补偿与储备联动

4 槽会把满配技能 DPS 砍到约 70.9%（见 2.5）。如果直接上线，第 35/50 波清波时间会显著变长，和 BALANCE_V2 P4 的“后段收敛到 ≤15s”目标冲突。因此必须带补偿：

| 补偿 | 数值 | 作用 | 备注 |
|---|---:|---|---|
| **ACTIVE SYNC** 主动同步 | 主动技能伤害 ×1.20 | 每个已装备主动技能 +20% 伤害 | 只加伤害，不加冷却/范围/控制；槽 4 解锁后生效，不要求 4 个槽都填满 |
| **RESERVE LINK** 储备联动 | 每级储备 +1% 主动技能伤害，上限 +16% | 鼓励保留/升级储备技能，而不是只练 4 个 | `min(0.16, 0.01 * sum(reserve levels))` |
| 合计满配 | ×1.20 × 1.16 = ×1.392 | 334.3 → 465.4，约为当前 8 技能的 98.7% | 模型口径，见 2.5 |

**为什么是 +20% / +1%·级**

- 4 槽最佳组合（含 AURA-DRONE）为 334.3，当前 8 技能为 471.6；缺口 29.1%；
- 只加 +20%：401.2，仍差 14.9%；再加满储备 16%：465.4，差 1.3%；
- 如果加到 +25%：334.3×1.25×1.16 = 484.7，反而比当前高 2.8%，会重新造成“4 槽就是纯加强”；
- +20%/+16% 的组合让“4 主动 + 4 储备”约等于当前强度，而“4 主动 + 0 储备”仍是 85%，保留取舍。

**储备联动的边界**

- 只加“主动技能伤害”，不加主炮、不加掉落、不加分数；
- 只计算 `reserve_skills` 中等级 >0 的技能；
- 上限 +16%，防止未来加技能上限后失控；
- 与 Wave Protocol 的 `wave_skill_damage_mult`、Last Stand 的 2.0× 乘算；全部乘区叠加时，建议总技能伤害上限 3.0×（仅 Last Stand + 协议 + 同步 + 联动同时出现的极端情况）。

### 2.5 DPS 影响估算

> 口径：BALANCE_V2 §2 的满级群体 DPS，波次系数 1，无联动；无人机按迭代 57 修正后的 76.2 重算（BALANCE_V2 表里的 114.3 是修正前）。这是模型估算，绝对值需用 `--bench`/`--autoplay` 校准。

#### 单技能满级群体 DPS（用于选 4 槽最佳）

| 技能 | 满级群体 DPS | 备注 |
|---|---:|---|
| AURA | 91.4 | 常驻，4 目标 |
| MISSILE | 84.0 | 5 发 × 1.6 命中 |
| DRONE | 76.2 | 3 台 × 8 × 2 / 0.63s；AURA 在场时 89.6 |
| WELL | 69.3 | 8 目标 × 6 tick |
| MINE | 58.8 | 2 目标；TESLA 联动额外约 44.1 |
| TESLA | 35.5 | 6 目标 |
| NOVA | 31.1 | 8 目标 |
| LANCE | 25.4 | 双列 3 命中 |

#### 4 槽方案对比

| 方案 | 4 槽内容 | 群体 DPS | 占当前 8 技能 |
|---|---|---:|---:|
| 当前全 8 | 全部 | 471.6 | 100% |
| 4 槽最佳（无联动） | AURA + MISSILE + DRONE + WELL | 320.9 | 68.0% |
| 4 槽最佳（含 AURA-DRONE） | 同上 | 334.3 | 70.9% |
| + ACTIVE SYNC +20% | 同上 | 401.2 | 85.1% |
| + SYNC + 储备联动 +16% | 同上 | 465.4 | 98.7% |
| 4 槽最差（示例） | LANCE + NOVA + TESLA + WELL | 161.3 | 34.2% |

- “最佳 4”按群体 DPS 选；如果关卡以 BOSS 为主，MISSILE/LANCE/MINE 的单体价值更高，最佳组合会变。
- 4 槽最差不是“设计目标”，只是说明选择有意义；玩家可以通过抽卡/换装避免。
- TESLA+MINE 是一组“打包”选择：TESLA 35.5 + MINE 58.8 + 电弧 44.1 = 138.4；AURA+DRONE = 181.0；两组相加 319.4，比 AURA+DRONE+MISSILE+WELL 的 334.3 略低，但更偏控场/爆发。

#### 对整条 DPS 曲线的影响

用 BALANCE_V2 §1 的总群体 DPS 拆成“主炮 + 技能”：

| 波次 | 总群体 DPS | 主炮 | 技能 | 4 槽无补偿 | 4 槽+补偿 | 变化（无补偿/补偿） |
|---:|---:|---:|---:|---:|---:|---:|
| 20 | 908.5 | 857.8 | 50.7 | 893.7 | 907.8 | -1.6% / -0.1% |
| 35 | 2103.5 | 857.8 | 1245.7 | 1741.0 | 2087.3 | -17.2% / -0.8% |
| 50 | 3444.9 | 857.8 | 2587.1 | 2692.1 | 3411.3 | -21.8% / -1.0% |

- 第 20 波前技能等级少，4 槽几乎不影响；第 35 波后技能等级接近满，影响才显现。
- 第 47 波前技能未全满，实际削减比例比表中小；表是“满配口径”的上界。
- 结论：**不做补偿的 4 槽会让第 35/50 波清波时间增加约 20%/28%，不可接受；带 +20%/+16% 补偿后回到 -1% 左右，可以上线。**
- 4 槽的收益不是 DPS，而是 build 差异、换装适应性和协同取舍；不要用“DPS 不变”当作唯一成功标准，还要看组合分布。

### 2.6 协同与特殊情况

| 场景 | 处理 |
|---|---|
| AURA + DRONE | 只有 AURA 在主动位时，DRONE 射速 +18%（间隔 ×0.85）；AURA 进储备则失效 |
| TESLA + MINE | 只有 TESLA 在主动位时，MINE 爆炸后放电；TESLA 进储备则失效 |
| WELL + NOVA | 只有 WELL 在主动位时，NOVA 变 GRAVITY NOVA（×1.35 + 引力场）；WELL 进储备则失效 |
| DRONE 在储备 | `_sync_drones()` 的 `want = active_lvl("skill_drone") = 0`，现有无人机全部 despawn |
| AURA 在储备 | `_sync_aura()` 的 `lvl = active_lvl("skill_aura") = 0`，光环隐藏、停止 tick |
| MINE 在储备 | 已放置的地雷保留；不再产生新雷 |
| WELL 在储备 | 已放置的引力场保留；不再产生新场 |
| BOSS 血量 | `_total_dps_est()` 必须改为“主动技能等级和 × ACTIVE SYNC × 储备联动”，不能把储备等级直接算进去；否则 4 槽玩家会面对按 8 技能缩放的 BOSS（TTK 变长）或按未补偿 DPS 缩放的 BOSS（TTK 变短） |
| META FREE SKILL | +1 级随机技能；若未拥有则视为新技能，按槽位规则分配 |
| 技能拾取 | 可以命中储备技能；toast 显示 `ACTIVE`/`RESERVE`；满级后不再进池 |
| 抽卡池 | 技能卡仍可出现；卡面显示 `ACTIVE`/`RESERVE`/`EQUIP`；若 8 个技能全满，技能卡移除，池子只剩属性卡/生命卡 |
| `--maxbuild`/`--bench` | 默认装备前 4 个技能、其余进储备，并应用 +20%/+16%；新增 `--slots=off` 用于对比“全 8 技能”基线 |
| 满级技能 | 仍可放在储备吃联动；不要自动转被动（旧提案的 +8%/级 不再使用） |

### 2.7 UI 交互

#### HUD（战斗内）

当前 `skills_label` 是左下角单行文本（`game.gd:447` 附近），显示所有技能冷却。改成 4 个槽位芯片 + 储备计数：

- 位置：左下 `(16, 600)` 起，4 个芯片，每个 120×28，间距 8。
- 每个芯片：
  - 左边 3~4 字母缩写（LANCE/NOVA/TESLA/DRONE/MISSILE/AURA/WELL/MINE）；
  - 右上 `Lv3`；
  - 底部 2px 冷却条（从左到右填充）；
  - 颜色用技能色；冷却中整体压暗 40%；就绪时边框亮一下。
- 空槽：虚线边框 + `EMPTY`。
- 槽 3/4 未解锁：`LOCKED W4` / `LOCKED W9`，灰色。
- 芯片右侧：`RSV 3` + `[TAB] LOADOUT`，14px 暗色。
- 不要把所有 8 个技能都画在 HUD 上；储备只在暂停面板显示。

#### 暂停换装面板（LOADOUT）

以现有 `pause_menu.gd` 为入口（ESC 暂停），新增 `loadout_ui.gd`（CanvasLayer，layer 41，`process_mode = ALWAYS`）：

- 暂停菜单 foot 改为：`ESC  RESUME      TAB  LOADOUT      M  MUTE      Q  QUIT`。
- 按 TAB：暂停菜单隐藏，LOADOUT 打开；游戏仍暂停。
- LOADOUT 布局：
  - 标题：`LOADOUT — 4 ACTIVE / 4 RESERVE`
  - 上行：4 张主动卡（280×96），显示技能名、等级、角色标签、协同标签；
  - 下行：4 张储备卡（280×80），显示技能名、等级、`+1% LINK`；
  - 底部：`ACTIVE SYNC +20%`、`RESERVE LINK +12%`、`DPS 334 → 310 (-7%)`（可选预览）；
  - 操作提示：`1-4 SELECT ACTIVE · 5-8 SELECT RESERVE · ENTER SWAP · ESC BACK`。
- 交互：
  - 鼠标点击主动槽 → 点击储备技能 → 交换；
  - 键盘 1-4 选主动，5-8 选储备，Enter/Space 交换；
  - 选中的卡高亮；交换后立即刷新 HUD 和协同提示；
  - 若交换会拆散协同，卡片上显示黄色警告 `BREAKS AURA→DRONE`（v1 可选）。
- 关闭：ESC 回到暂停菜单；再 ESC 恢复游戏。TAB 也可直接关闭并恢复。
- 暂停时技能冷却冻结（`get_tree().paused`）；换入技能仍按 1.5s 最低冷却处理。

#### 抽卡卡面

在 `upgrade_ui._make_card` 增加槽位徽章（不改变现有 MAX 角标逻辑）：

| 状态 | 徽章 | 颜色 |
|---|---|---|
| 技能已装备 | `ACTIVE Lv n` | 绿色 |
| 技能在储备 | `RESERVE Lv n` | 琥珀色 |
| 新技能且有空槽 | `EQUIP` | 青色 |
| 新技能且无空槽 | `→ RESERVE` | 琥珀色 |
| 满级 | `MAX`（现有） | 金色 |

- 描述行末尾增加一句：`装备到主动槽 / 进入储备（+1% LINK）`。
- 如果 4 个主动槽都已满，卡面必须明确写 `→ RESERVE`，避免玩家以为卡没用。

#### 提示与反馈

- 新技能进储备：toast `TESLA → RESERVE`；如果是第一次，追加 `TAB TO MANAGE`。
- 换装成功：toast `SWAP  TESLA ↔ WELL`；播放 `Sfx.play("shield")`。
- 协同被拆散：toast `SYNERGY OFF  AURA→DRONE`（可选）。
- 槽位解锁：`SLOT 3 UNLOCKED` + 一次环形 FX。

### 2.8 实现难度：高

**为什么是高**

- 不是“加一个 if”，而是把“技能拥有”和“技能生效”拆成两层；现有 `_skill_lvl` 被 `_tick_skills`、`_sync_drones`、`_sync_aura`、三个联动、`_update_skills_hud`、`_total_dps_est`、`_max_build` 共同使用，必须逐个区分 `owned_lvl` 与 `active_lvl`；
- 需要新 UI（HUD 芯片 + 暂停 LOADOUT + 抽卡徽章）；
- 需要 DPS 补偿和 BOSS 血量公式同步，否则平衡会漂；
- 需要处理换装冷却、持续效果 despawn、META/拾取/满级卡池等边界。

**工作拆分**

1. 数据层：`active_skills`/`reserve_skills`、`owned_lvl`/`active_lvl`、槽位解锁、自动分配、交换函数。
2. 战斗层：`_tick_skills` 只遍历主动；`_sync_drones`/`_sync_aura` 用 `active_lvl`；三个联动用 `active_lvl`；`_update_skills_hud` 只显示主动。
3. 经济层：`_roll_upgrades`/`collect_pickup("skill")`/`_apply_upgrade`/META FREE SKILL 的分配与徽章；满级/满槽过滤。
4. BOSS 层：`_total_dps_est()` 改为“主动技能等级和 × ACTIVE SYNC × 储备联动”；`_spawn_boss` 的 TTK 目标重新校准。
5. 补偿：+20% 主动伤害、+1%/级储备联动、上限 +16%；在伤害入口统一乘算，避免每个技能重复写。
6. UI：HUD 4 芯片、`loadout_ui.gd`、暂停菜单 TAB、抽卡徽章、toast。
7. `game._input`：TAB/ESC 的 guard；抽卡、游戏结束、Last Stand 期间禁止打开 LOADOUT；LOADOUT 打开时 ESC 先回暂停菜单，再 ESC 恢复。
8. 调试：`--slottest`、`--equip=lance,nova,...`、`--slots=off`、`--maxbuild` 4+4。
9. 平衡：用 `--autoplay`/`--bench` 对比 4+4 与全 8 的第 20/35/50 波清波时间，目标 ±5%。

**估时**：程序 4~6 天；UI 2~3 天；平衡/测试 2~3 天。建议单独一个迭代，不与 Wave Protocol/Last Stand 同时改 DPS。

### 2.9 风险与备选方案

| 风险 | 说明 | 缓解 |
|---|---|---|
| 4 槽 DPS 下降 | 满配技能 -29%，第 50 波总 DPS -22% | +20% ACTIVE SYNC + 储备联动 +16%；用 `--bench` 校准；不够就提到 +25% |
| BOSS 变肉 | `_total_dps_est()` 仍按 8 技能算，BOSS HP 高估 | 改为主动技能等级和；BOSS TTK 目标 8~12s |
| 换装瞬发 | 换入冷却好的技能立即爆发 | 换入最低 1.5s 冷却；Last Stand/抽卡/结束禁止换装 |
| 协同被拆散但玩家不知道 | 换下 AURA 导致 DRONE 变慢 | HUD/LOADOUT 显示协同标签；换装 toast 警告 |
| 储备联动太强 | 玩家把 4 个满级技能放储备吃 +16% | 上限 +16%；储备技能不参与主动输出；DPS 仍低于全 8 |
| UI 认知负担 | 8 技能 + 4 槽 + 储备 | HUD 只显示 4 芯片；完整信息只在暂停 LOADOUT；首版不做拖拽 |
| 抽卡稀释 | 8 技能卡占比高，4 槽后储备卡太多 | 卡面明确 `RESERVE`；储备联动让储备卡仍有价值；不要简单删技能卡 |
| 旧存档/META | FREE SKILL 随机到储备 | 允许；卡面显示 `RESERVE`；META 说明里写清 |

**备选方案**

- **A（旧提案）**：4 主动 + 第 5 个起转被动“每级 +8% 伤害”，不换装。实现成本低（不用 LOADOUT UI），但没有“针对波型换装”的深度。如果本轮只能做小改，选 A。
- **B（3+1）**：3 个固定主动 + 1 个自由槽；更轻，但 build 差异不够大。
- **C（5 槽）**：5 个主动 + 3 储备；更接近当前强度，但“全都要”的感觉回来，取舍变弱。
- **D（无补偿）**：4 槽纯削弱，靠玩家技术弥补；不推荐，会让第 35 波后清波时间显著变长。
- **E（战斗中快捷换装）**：Q/E 切换预设，不暂停；操作更爽但会打断弹幕节奏，且实现/平衡更复杂。首版不做。

### 2.10 验收标准

- 4 个主动槽 + 4 个储备槽；槽 3/4 在清波 4/9 后解锁。
- 所有技能获取路径（抽卡、技能拾取、META FREE SKILL）都能正确分配到 `ACTIVE`/`RESERVE`。
- 换装保留等级/冷却；换入最低 1.5s 冷却；DRONE/AURA 换下立即停止。
- 三个联动只在双方都在主动位时生效。
- `_total_dps_est()` 只计算主动技能；BOSS TTK 在 8~12s。
- 4+4 满配与全 8 的第 20/35/50 波清波时间差 ≤5%；4+0 不低于全 8 的 85%。
- 抽卡/暂停/结束/Last Stand 状态下无换装死锁。

---

## 3. LAST STAND 最后一搏

### 3.1 一句话概念

**生命归零时触发一次 5 秒的“最后一搏”：玩家无敌、双倍伤害、全场敌人和敌方子弹减速；撑到 5 秒结束若还活着，给 1 条命。每局 1 次。**

### 3.2 触发与结束条件

#### 状态机

| 状态 | 条件 | 行为 |
|---|---|---|
| `IDLE` | `last_stand_used == false` | 正常游戏 |
| `ARMED` | `lives == 1` 且 `shields == 0` | 下一次致命伤触发；HUD 可给一个极淡的提示 |
| `ACTIVE` | `last_stand_active == true`，`last_stand_t > 0` | 无敌、双倍伤害、敌方减速；HUD 倒计时 |
| `SUCCESS` | `last_stand_t <= 0` 且 `player.alive` | `lives = 1`；2.0s 无敌；清弹/击退；toast `SECOND WIND` |
| `FAILED` | `player.alive == false` 或 `state == "over"` | 正常 `_game_over()`；本局不再触发 |

#### 触发点（精确）

在 `player_hit()` 中，按当前顺序：

1. `state == "over"` 或 `player == null` → return；
2. `not player.alive` 或 `player.invuln > 0` → return；
3. `wave_hits += 1`；
4. 若 `player.shields > 0`：消耗护盾、0.9s 无敌、返回（**不触发 Last Stand**）；
5. **新增**：若 `lives <= 1` 且 `not last_stand_used`：调用 `_start_last_stand()`，返回（**不执行 `lives -= 1`、不调用 `player.respawn()`**）；
6. 否则：`lives -= 1`；若 `lives <= 0` → `_game_over()`，否则 `player.respawn()`。

这样：

- 护盾永远优先；有护盾时不会触发 Last Stand；
- Last Stand 只在“最后一条命 + 无护盾”时触发；
- 触发的那一次伤害被 Last Stand 吸收，不扣命；
- 如果 `lives > 1`，正常扣命/复活，Last Stand 保留到下一次最后一条命。

#### 结束点

- `_tick_last_stand(delta)` 在 `_process` 中每帧递减 `last_stand_t`；
- `last_stand_t <= 0`：
  - 若 `player.alive`：`_end_last_stand(true)`；
  - 否则：`_end_last_stand(false)` → `_game_over()`；
- 若 `state` 变为 `"over"`：`_end_last_stand(false)`；
- 若清波（`_check_wave_clear`）：如果 `last_stand_active`，**立即结算为成功**（`_end_last_stand(true)`），再进入清波/抽卡；避免抽卡暂停把 5 秒计时冻结；
- 暂停（ESC）：`_process` 停止，计时暂停；Last Stand 中禁止打开 LOADOUT；
- 重开：`last_stand_used=false`、`last_stand_t=0`、`last_stand_active=false`。

### 3.3 数值表

| 参数 | 值 | 说明 |
|---|---:|---|
| 持续时间 | **5.0s** | 游戏时间；暂停时暂停；hit-stop 会额外延长 <0.2s，可接受 |
| 玩家伤害 | **×2.0** | 所有玩家来源：主炮、技能、无人机、地雷、光环、连锁、连杀超载；与协议乘区乘算，总上限 3.0× |
| 敌方移速 | **×0.5** | 敌人、BOSS、敌方子弹；不影响玩家、技能、刷怪计时、波次计时 |
| 敌方攻速/弹速 | **×0.5** | 敌人/BOSS 的 `_physics_process` 使用缩放后的 delta；敌方子弹速度/寿命同比 |
| 玩家移速/射速 | **×1.0** | 不加速、不减速；只加伤害 |
| 触发冲击波 | 半径 **260**；击退 **260**；清除半径内敌方子弹 | 不造成伤害；给 5 秒一个干净的起点 |
| 成功奖励 | **+1 命**；2.0s 无敌；清除 220px 内敌方子弹；击退 200 | `lives = 1`；不传送、不重置位置 |
| 失败 | 正常 game over | 不二次触发 |
| 每局次数 | **1** | 重开重置 |
| BOSS 伤害倍率 | **×2.0（默认）**，可调 **×1.5** | 若实测 BOSS TTK <8s，改 1.5×；见 3.6 |
| 计时方式 | `_process(delta)` | 如需严格 5.000s，改用 `Time.get_ticks_msec`（hit-stop 影响 <0.2s） |

**伤害乘区的应用点**

- 统一在伤害入口乘算：
  - `Enemy.damage()`：子弹、技能、地雷、光环、连锁、超载；
  - `Boss.damage()`：BOSS 本体；
  - 不要在 `_bullet_hit_enemy`、`_cast_*`、`_sync_aura`、`drone.gd` 各写一遍，避免漏乘/双乘。
- 结算顺序：`玩家伤害乘区 → 敌人减伤（shielder 50%、armored 25%）→ 扣 HP`。
- 与 Wave Protocol 的 `wave_player_damage_mult` 乘算；总乘区上限 3.0×（例如 Last Stand 2.0 × GLASS ENGINE 1.3 = 2.6，允许；2.0 × DROUGHT 1.4 = 2.8，允许；2.0 × 技能槽补偿 1.392 × DROUGHT 1.4 = 3.90，截到 3.0）。

**减速的实现点**

- `enemy.gd:_physics_process(delta)`：`delta *= game.enemy_time_scale`；影响移动、冲刺、射击冷却、护盾旋转、自爆引信、词缀计时；
- `boss.gd:_physics_process(delta)`：同样缩放；影响移动、攻击冷却、冲锋、场地计时；
- `enemy_bullet.gd:_physics_process(delta)`：`position += velocity * delta * game.enemy_time_scale` 或速度乘 0.5；寿命也同比；
- **不要**用 `Engine.time_scale`：它会同时减速玩家、技能、UI 和 hit-stop，且和现有 `_do_hit_stop` 冲突；
- **不要**缩放 `game.gd` 的 `spawn_delay`/`wave` 计时：Last Stand 期间仍应正常刷怪/清波，否则 5 秒会被拉长成 10 秒；
- 结束恢复：`enemy_time_scale = 1.0`；建议用 0.25s 线性恢复，避免速度瞬间跳变。

### 3.4 与护盾 / 额外命 / 拾取的关系

| 系统 | 行为 |
|---|---|
| 护盾 | 护盾先于 Last Stand 消耗；触发 Last Stand 时护盾必为 0。Last Stand 中拾取的护盾保留到结束后，期间不会被消耗（`player_hit` 直接返回） |
| 额外命（META +1 / EXTRA SHIP） | 只增加“触发前的命数”，不会让 Last Stand 提前/延后到非最后一条命；有效总命数 = 当前命数 + 1（Last Stand 给的 1 条） |
| 生命拾取（+） | Last Stand 期间不增加命数，转为 `+500` 分；成功后恢复正常拾取 |
| 复活 | 不调用 `player.respawn()`；玩家留在原地，靠触发冲击波清出空间。成功后也不传送 |
| 护盾卡/护盾拾取 | 护盾拾取在 Last Stand 中可用，保留到结束后；护盾卡抽卡发生在清波后，正常生效 |
| 无敌帧 | 触发时 `player.invuln = 5.0`，但视觉上不要走普通受伤闪烁；用 `player.overload` 标记跳过闪烁，改为金白描边 |
| 连杀超载 | 30 连的 `_overload_blast` 仍可触发；其伤害吃 Last Stand 的 ×2.0；命名用 `LAST STAND`，不要用 `OVERLOAD` |
| 技能槽 | 4 槽补偿后的 DPS 作为基准；Last Stand 的 ×2.0 是独立乘区；Last Stand 中禁止换装 |
| Wave Protocol | GLASS ENGINE/DROUGHT 的玩家伤害与 ×2.0 乘算，总上限 3.0×；DROUGHT 的无掉落不影响 Last Stand 的奖励 |
| 暂停 | ESC 暂停时计时暂停；Last Stand 中禁止 LOADOUT；恢复后继续 |
| 游戏结束 | `state == "over"` 时 `player_hit` 直接返回，不会触发 Last Stand |

### 3.5 视觉与音频表现

#### 时间线

| 时间 | 视觉 | 音频 | UI |
|---|---|---|---|
| t=0.0 | 全屏白闪 0.30；`Fx.glitch(0.9, 0.8)`；屏幕震动 0.9；`hit_stop(0.16, 0.08)`；玩家位置 360/520 双环 + 尖刺；玩家金白描边、双倍残影 | `Sfx.play("death")` 低音 + `Sfx.play("shield", 0.8)`；新增 `laststand` 低频扫频 | `announce("LAST STAND\n5 SECONDS")`；HUD 倒计时 `5.0` |
| t=0~0.5 | 冲击波清弹/击退；敌方蓝色 tint；敌方子弹蓝色尾迹 | 心跳 1 次；音乐强度拉满 | 倒计时开始 |
| t=0.5~4.0 | 玩家每 0.5s 脉冲环；屏幕边缘红色 vignette 脉动；每 1.0s 一次轻微 glitch；玩家子弹金色、命中特效放大 | 心跳每 0.6s；低频 drone | 倒计时数字；`x2` 徽章在玩家旁 |
| t=4.0~5.0 | 倒计时变红、闪烁加速；vignette 加深 | 心跳每 0.25s；倒数 beep | `1.0 → 0.0` |
| t=5.0 成功 | 金色闪光；420 环；玩家周围星爆；`SECOND WIND +1 SHIP`；2.0s 无敌 | `Sfx.play("pickup")` + `Sfx.play("shield")`；音乐恢复 | 倒计时消失；HUD 命数 +1 |
| t=5.0 失败 | 正常 GAME OVER 视觉 | `Sfx.play("gameover")` | 正常结算 |

#### 视觉细节

- 玩家：`Line2D` 描边从青色改为金白色；`CPUParticles2D` 尾迹加金色；每 0.08s 生成一个 ghost（可复用 `Player._spawn_ghost`，但颜色改为金色）。
- 敌人：`modulate` 偏蓝（`Color(0.6, 0.8, 1.4)`），尾迹加长；不是冻结，仍有缓慢动作。
- 敌方子弹：蓝色、尾迹加长、速度减半；不要改碰撞半径。
- 屏幕：红色 vignette 在 `_setup_vignette` 的 shader 上做一个 `last_stand` uniform，或在 HUD 上加一个低透明度红色 `ColorRect`；后者更便宜。
- 倒计时 Label：放在屏幕上方中央 `(440, 100)`，48px，金色→红色；不要复用 `announce_label`（会被 tween 干扰），单独 `last_stand_label`。
- 成功：金环 + 白闪 + `SECOND WIND`；失败：不额外加特效，直接走 GAME OVER。

#### 音频细节

- 现有 `Sfx` 是程序化音效；新增两个 `_tone`：
  - `laststand`：80→40Hz，1.0s，低音量，噪声 0.1；
  - `heartbeat`：60→50Hz，0.15s，短促，每 0.6s/0.25s 播放。
- 如果没有新增音效，至少用 `Sfx.play("death", 0.7)` + `Sfx.play("shield", 0.8)` 组合；不要静音触发。
- 音乐：`Sfx.set_music_intensity(1.0)`；结束后恢复当前倍率对应的强度。

### 3.6 对难度曲线的影响

#### 有效命数

| 起始命数 | 无 Last Stand 有效命数 | 有 Last Stand | 生存提升 |
|---:|---:|---:|---:|
| 3（默认） | 3 | 4 | +33% |
| 4（META +1） | 4 | 5 | +25% |
| 5（META +1 + 1 张 EXTRA SHIP） | 5 | 6 | +20% |

- Last Stand 不是“额外一条命”的简单加法：它还给了 5 秒无敌 + 双倍伤害 + 减速，所以实际价值高于 1 条命；
- 但每局只有 1 次，且只在最后一条命触发；对高玩的“无伤 run”没有影响，对普通玩家的“差一点”局有明显救援作用。

#### 对波次/清波时间

- 不改变敌人 HP、生成数、掉落、经济；
- 5 秒双倍伤害的期望收益 ≈ 5s × 当前 DPS：
  - 若用在普通波（目标 10~15s），约等于多打 5 秒，清波时间 -25%~-33%；
  - 若用在 BOSS（目标 12s），约等于多打 5 秒，TTK 可能降到 7~8s；
- 这是“一次性爆发”，不会改变整条 DPS 曲线；但会让“本来会死”的 run 多活 1~2 波，分数 +10~20%。
- 与技能槽的关系：
  - 若技能槽带 +20%/+16% 补偿，Last Stand 的 2× 仍然是独立乘区，不会破坏平衡；
  - 若技能槽不带补偿，Last Stand 可以部分抵消 4 槽的 DPS 损失，但不能作为“不做补偿”的借口。

#### BOSS TTK 风险

- 当前 BOSS 血量按 `_total_dps_est()` 和 `(6.0 + 0.7(n-1))` 计算，第 20 波目标 TTK ≈12s；
- Last Stand 的 5s ×2 伤害如果全部命中，BOSS 的有效伤害窗口从 12s 变成“7s 正常 + 5s 双倍”≈ 9.5s 等效，TTK 可能到 7~8s；
- 如果实测 <8s，把 `LAST_STAND_BOSS_MULT` 从 2.0 调到 **1.5**（只影响 BOSS 本体，不影响小怪）；或给 BOSS 在 Last Stand 期间 25% 减伤；
- 建议首版先用 2.0× 上线，观察 `--bosstest --bosslog` 的 TTK；低于 8s 再调，不要一开始就砍到 1.5×，否则 Last Stand 的“爽感”不足。

#### 对难度曲线的结论

- Last Stand **不改变稳态难度**，只改变失败分布的尾部：让“差一点”的 run 多一次机会；
- 它会让最高波次分布右移 1~2 波，属于可接受的“容错型”成长，和 META +1 命同一量级，但更有戏剧性；
- 不建议再加“每局 2 次”或“成功后刷新次数”；1 次是它的价值所在。

### 3.7 与迭代 59 第一版的差异

> 截至写入时，迭代 59 已落地 Last Stand 第一版（`game.gd` 的 `last_stand_used`、`last_stand_t`、`_start_last_stand`、`_tick_last_stand`）。它能跑通“5 秒无敌 + 射速翻倍 + 保留 1 命”，但不是本设计的最终版，差异如下：

| 项 | 迭代 59 第一版 | 本设计 | 原因 |
|---|---|---|---|
| 触发 | `lives -= 1` 后，`lives <= 0` 时触发 | 在 `lives -= 1` 前，`lives <= 1` 且无护盾时触发 | 不消耗最后一条命；符合“生命归零时触发” |
| 命数 | 触发时立即 `lives = 1` | 触发时 `lives = 0`，成功后 `lives = 1` | 让 5 秒有“命悬一线”的 stakes；HUD 显示 `LAST STAND` |
| 增益 | `fire_interval_scale *= 0.5`（双倍射速） | `player_damage_mult = 2.0`（双倍伤害） | 双倍伤害要覆盖技能；避免永久改 `fire_interval_scale` 导致恢复/封顶问题 |
| 减速 | 无 | `enemy_time_scale = 0.5` | 满足“全场减速”；不用 `Engine.time_scale` |
| 结束 | 只恢复射速，未检查存活 | `_end_last_stand(success)`；检查 `player.alive`；+1 命/2s 无敌/清弹 | 正确结算；处理清波/暂停/失败 |
| 清波 | 未处理 | 清波时立即结算成功，再进抽卡 | 避免抽卡暂停冻结 5 秒计时 |
| BOSS | 2× 射速对所有目标 | 2× 伤害；BOSS 可选 1.5× | 控制 BOSS TTK |
| HUD | 无倒计时 | 独立 `last_stand_label` + 金白描边 + 屏边红晕 | 可读性 |
| 音频 | 仅 `Sfx.play("shield")` | 低频扫频 + 心跳 + 成功/失败音 | 情绪峰值 |

**实现建议**：不要在迭代 59 第一版上叠第二套状态；直接按 3.2/3.3 替换。第一版的 `_start_last_stand` 入口（`player_hit` 的调用点）可以保留，但内部改为本设计的字段和结算。

### 3.8 实现难度：中

**为什么是中**

- 入口很少（`player_hit` + `_process` + `_end`），但“双倍伤害”要覆盖所有伤害入口，“全场减速”要覆盖敌人/BOSS/敌方子弹；
- 需要 HUD 倒计时、视觉/音频、清波/暂停/抽卡边界；
- 迭代 59 第一版降低了入口成本，但需要重写内部，不能直接沿用“双倍射速”方案。

**工作拆分**

1. `game.gd`：`last_stand_used`、`last_stand_active`、`last_stand_t`、`player_damage_mult`、`enemy_time_scale`；`_start_last_stand()`/`_tick_last_stand()`/`_end_last_stand(success)`。
2. `player_hit()`：在护盾之后、扣命之前插入触发；`state=="over"`/`player.invuln` 的现有 guard 保留。
3. 伤害入口：`Enemy.damage()`、`Boss.damage()` 乘 `game.player_damage_mult`；不要在技能里重复乘。
4. 减速：`enemy.gd`/`boss.gd`/`enemy_bullet.gd` 的 `_physics_process` 读取 `game.enemy_time_scale`；不要缩放 `game.gd` 的刷怪/波次计时。
5. 结束：`_end_last_stand(true/false)`；成功时 `lives=1`、`player.invuln=2.0`、清弹/击退、toast；失败时 `_game_over()`。
6. 清波/暂停/抽卡：`_check_wave_clear` 中如果 `last_stand_active` 先结算成功；`pause_menu`/`game._input` 中禁止 LOADOUT；`state=="over"` 不触发。
7. HUD/FX/Sfx：`last_stand_label`、金白描边、红色 vignette、心跳/低频音；`player.overload` 跳过普通受伤闪烁。
8. 调试：`--laststandtest`（强制在第 1 波触发）、`--laststand=force`、`--laststandlog`；`--autoplay` 观察触发/成功率。
9. 平衡：`--bosstest --maxbuild --god --bosslog` 对比有无 Last Stand 的 BOSS TTK；若 <8s，调 `LAST_STAND_BOSS_MULT=1.5`。

**估时**：程序 2~3 天；FX/音频 1~2 天；测试/调参 1 天。

### 3.9 风险与备选方案

| 风险 | 说明 | 缓解 |
|---|---|---|
| BOSS 太好杀 | 5s ×2 伤害让 12s TTK 变 7~8s | `LAST_STAND_BOSS_MULT=1.5` 或 BOSS 25% 减伤；首版先观测 |
| 5 秒无聊 | 无敌 + 减速，玩家只需走位 | 保持刷怪/弹幕；减速不是冻结；加入倒计时/心跳/金色 FX；不要清空全场敌人 |
| 触发太晚 | 玩家在最后一条命时往往已经被围死 | 触发冲击波清弹/击退 260；成功后 2s 无敌；不传送但给空间 |
| 触发太早 | 有护盾时触发，浪费 | 护盾优先；只在无护盾的最后一条命触发 |
| 与协议乘算过高 | DROUGHT/GLASS + Last Stand = 2.8× | 总乘区上限 3.0×；极端情况截断 |
| 计时被暂停/抽卡冻结 | 抽卡暂停会冻结 5s | 清波时立即结算成功；暂停时计时暂停（可接受） |
| 第一版残留 | 双倍射速、`lives=1` 与设计冲突 | 直接替换内部；不要叠加；清理 `fire_interval_scale` 的乘除 |
| “若还活着”永远为真 | 无敌导致失败条件几乎不触发 | 保留 `player.alive` 检查作为安全网；如果未来有无视无敌的机制，它能生效 |
| 与技能槽叠加过强 | 4 槽补偿后 DPS 高，Last Stand 再 ×2 | 一次性；BOSS 倍率可调；监控第 20/35/50 波 TTK |

**备选方案**

- **A（更轻）**：不做 5 秒过载，死亡时清屏一次 + 原地复活 + 1 条命（BALANCE_V2 #10 原提案）。实现最简单，但情绪峰值低。
- **B（更紧张）**：不给无敌，给 90% 减伤 + 双倍伤害 + 减速；5 秒内仍可能死，成功后 +1 命。更有“最后一搏”的感觉，但难度/挫败感更高。
- **C（更短）**：3 秒、1.5× 伤害、无减速；更保守，适合不想改变 BOSS TTK 的版本。
- **D（立即给命）**：迭代 59 第一版（`lives=1` 立即），5 秒只是输出窗口；实现简单，但没有“命悬一线”的叙事。
- **E（每局 2 次）**：容错更高，但会稀释“最后一条命”的重量；不推荐。

### 3.10 验收标准

- 每局最多触发 1 次；护盾/额外命/复活顺序正确；触发时不扣命、不传送。
- 5.0s 内玩家免疫伤害；结束后若存活 `lives=1`、2.0s 无敌；若死亡正常 game over。
- 双倍伤害覆盖主炮、6 个冷却技能、DRONE、AURA、MINE、WELL、连锁、连杀超载；不重复乘算。
- 敌方/BOSS/敌方子弹速度减半；玩家/技能/刷怪/波次计时不受影响。
- 清波时立即结算成功再抽卡；暂停时计时暂停；Last Stand 中禁止 LOADOUT。
- 第 20 波 BOSS TTK 在 8~12s；若 <8s，`LAST_STAND_BOSS_MULT` 调到 1.5 后复测。
- 自动试玩 60 分钟无报错；无“双倍射速残留”“命数重复 +1”等状态泄漏。

---

## 4. 三案联动与落地顺序

### 4.1 依赖/冲突矩阵

| 组合 | 关系 | 处理 |
|---|---|---|
| Wave Protocol × Skill Slots | SKILL SURGE 只影响主动技能；储备联动不受冷却/伤害加成 | 技能槽先定义 `active_lvl`；协议读取主动列表 |
| Wave Protocol × Last Stand | `wave_player_damage_mult` 与 `player_damage_mult` 乘算 | 总乘区上限 3.0×；协议只持续本波 |
| Skill Slots × Last Stand | 4 槽补偿后的 DPS 是 Last Stand 的基准；Last Stand 是独立乘区 | 技能槽先上线/同步上线；Last Stand 不参与技能槽补偿计算 |
| Skill Slots × BOSS HP | `_total_dps_est()` 必须只算主动技能 | 技能槽改动必须同时改 BOSS 公式，否则 TTK 漂移 |
| Wave Protocol × 精英词缀 | ELITE HUNT/SIEGE 增加精英 → 更多词缀；TRUCE 取消 | 候选池过滤 + 卡面标注 |
| Wave Protocol × 掉落上限 | OVERCLOCK/TREASURE/SWARM 提高本波上限 | 仍受硬上限；溢出 +150；不永久提高 |
| Last Stand × 连杀超载 | 30 连 `_overload_blast` 与 Last Stand 双倍伤害叠加 | 允许；命名区分 `OVERLOAD` vs `LAST STAND` |

### 4.2 优先级排序

| 设计 | 是否建议实现 | 优先级 | 理由 | 前置条件 |
|---|---|---|---|---|
| **LAST STAND 最后一搏** | **建议实现** | **P1** | 成本最低（迭代 59 已有入口）、每局都有情绪峰值、不改变经济/成长曲线；能直接改善“差一点”的挫败感 | 先替换第一版内部；确定 BOSS 倍率 |
| **WAVE PROTOCOL 波次协议** | **建议实现** | **P2** | 每 4 波一个决策，显著提升重复游玩的变化；全部单波生效，无永久 power creep；复用现有系统 | 先做 6 条核心协议；协议 UI + 叠加规则 |
| **SKILL SLOTS 技能槽** | **建议实现（有条件）** | **P3** | build 深度最大，但成本/风险最高：要拆 `owned/active`、改 BOSS 公式、做 LOADOUT UI、补 DPS；需要单独迭代和平衡测试 | 先完成 P1/P2 的遥测；DPS 补偿 + BOSS TTK 校准；`--slots=off` 对比基线 |

**结论**

- 三条都建议实现，但**不是同一迭代全上**。
- **P1 Last Stand**：先做，性价比最高；把迭代 59 第一版改成 3.2/3.3 的版本。
- **P2 Wave Protocol**：第二个做；它让每一局的中段有变化，且不会永久改数值。
- **P3 Skill Slots**：最后做；它是“从好玩到耐玩”的关键，但必须先解决 DPS 补偿、BOSS 血量公式、LOADOUT UI 三个硬问题。如果本轮只能做两条，砍掉 Skill Slots，保留 P1/P2。
- 如果团队的目标是“build 深度优先”而不是“内容量优先”，可以把 Skill Slots 提到 P1，但必须接受一个单独的平衡迭代；不要和 Wave Protocol 的数值改动同周上线。

### 4.3 共享遥测字段

无论先做哪条，建议统一记录以下字段（`--autoplay`/正常局都写）：

| 字段 | 用途 |
|---|---|
| `run_id`, `seed` | 复现 |
| `wave`, `wave_clear_s`, `dps_est` | 曲线 |
| `protocol_id`, `protocol_choice`, `protocol_timeout` | 协议选择率/强度 |
| `active_skills`, `reserve_skills`, `slot_unlock_wave` | build 分布/换装 |
| `swap_count`, `swap_wave` | 换装使用率 |
| `last_stand_triggered`, `last_stand_success`, `last_stand_wave` | 触发/成功率 |
| `boss_ttk`, `boss_hp`, `last_stand_on_boss` | BOSS 平衡 |
| `lives_left`, `shields_left`, `rerolls_used` | 生存/经济 |

**成功指标（首版）**

- 协议：每个选项选择率 5%~35%；没有单选项 >50%；协议波清波时间相对普通波 ≤+35%。
- 技能槽：4 槽组合熵 > 2.5（不是所有人都选同一组）；每个技能装备率 5%~40%；4+4 与全 8 的第 35/50 波清波时间差 ≤5%。
- Last Stand：到达第 10 波的局中 50%~80% 触发；成功率 70%~85%；BOSS TTK 8~12s；平均最高波次 +1~2。

---

## 5. 一页速查（给实现同学）

### 5.1 新增/修改字段

| 系统 | 字段/常量 | 默认值 | 文件/函数 |
|---|---|---|---|
| Protocol | `PROTOCOL_EVERY` | 4 | `game.gd:start_wave` |
| Protocol | `PROTOCOL_TIME` | 10.0s | `protocol_ui.gd` |
| Protocol | `wave_hp_mult` / `wave_speed_mult` | 1.0 | `game.gd` + `enemy.gd:setup` |
| Protocol | `wave_spawn_mult` / `wave_spawn_add` | 1.0 / 0 | `game.gd:start_wave` |
| Protocol | `wave_elite_bonus` / `wave_elite_disable` | 0.0 / false | `game.gd:_spawn_enemy` |
| Protocol | `wave_drop_cap` / `wave_drop_chance_mult` / `wave_drop_suppress` | 8 / 1.0 / false | `game.gd:spawn_pickup` |
| Protocol | `wave_score_mult` | 1.0 | `game.gd:_on_enemy_killed`、`_check_wave_clear` |
| Protocol | `wave_player_damage_mult` / `wave_fire_rate_mult` / `wave_player_speed_mult` | 1.0 | `game.gd` + `player.gd` |
| Protocol | `wave_skill_cd_mult` / `wave_skill_damage_mult` | 1.0 | `game.gd:_skill_cooldown`、`_cast_*` |
| Protocol | `next_boss_hp_mult` | 1.0（最高 1.2） | `game.gd:_spawn_boss` |
| Skill Slots | `MAX_ACTIVE` / `MAX_RESERVE` | 4 / 4 | `game.gd` |
| Skill Slots | `SLOT_UNLOCK_WAVES` | `[1, 1, 4, 9]` | `game.gd` |
| Skill Slots | `ACTIVE_SKILL_BONUS` | 0.20 | 伤害入口 |
| Skill Slots | `RESERVE_LINK_PER_LEVEL` / `RESERVE_LINK_CAP` | 0.01 / 0.16 | 伤害入口 |
| Skill Slots | `SWAP_MIN_CD` | 1.5s | `game.gd:swap_skill` |
| Skill Slots | `active_skills` / `reserve_skills` | `[]` | `game.gd` |
| Skill Slots | `owned_lvl(id)` / `active_lvl(id)` | — | `game.gd` |
| Last Stand | `LAST_STAND_DURATION` | 5.0s | `game.gd` |
| Last Stand | `LAST_STAND_DAMAGE_MULT` | 2.0 | `game.gd` |
| Last Stand | `LAST_STAND_ENEMY_SCALE` | 0.5 | `game.gd` |
| Last Stand | `LAST_STAND_BOSS_MULT` | 2.0（可调 1.5） | `Enemy.damage`/`Boss.damage` 的调用点 |
| Last Stand | `LAST_STAND_GRACE` | 2.0s | `game.gd:_end_last_stand` |
| Last Stand | `last_stand_used` / `last_stand_active` / `last_stand_t` | false / false / 0.0 | `game.gd` |
| Last Stand | `player_damage_mult` | 1.0 | `game.gd` |
| Last Stand | `enemy_time_scale` | 1.0 | `game.gd` |

### 5.2 改动落点

| 设计 | 必须改的函数 |
|---|---|
| Protocol | `start_wave`、`_spawn_enemy`、`Enemy.setup`、`spawn_pickup`、`_on_enemy_killed`、`_check_wave_clear`、`_spawn_boss`、`_skill_cooldown`、`Player._shoot`、`collect_pickup`、HUD |
| Skill Slots | `_tick_skills`、`_sync_drones`、`_sync_aura`、`_cast_skill`/`_cast_nova`/`mine_boom`、`_update_skills_hud`、`_total_dps_est`、`_roll_upgrades`、`collect_pickup`、`_apply_upgrade`、`_max_build`、`pause_menu`、`upgrade_ui` |
| Last Stand | `player_hit`、`_process`、`_check_wave_clear`、`_game_over`、`Enemy.damage`、`Boss.damage`、`enemy.gd`/`boss.gd`/`enemy_bullet.gd` 的 `_physics_process`、`Player._process`（过载视觉）、HUD、`sfx.gd` |

### 5.3 关键公式

```text
# Protocol
spawn_left = clamp(round(base_spawn * wave_spawn_mult) + wave_spawn_add, 1, 64)
elite_chance = clamp(base_elite + wave_elite_bonus, 0, 0.43)
kill_score = int(round(points * multiplier * wave_score_mult))
clear_bonus = int(round((wave * 50 + perfect * wave * 100) * wave_score_mult))
drop_cap = wave_drop_cap  # 8 / 9 / 10 / 12
overflow = 150 score

# Skill Slots
active_damage = base_skill_damage * 1.20 * (1 + min(0.16, 0.01 * reserve_level_sum))
total_skill_dps_4slot = 334.3 * 1.20 * (1 + reserve_link)
# 当前全 8 = 471.6；4+4 满配 = 465.4（98.7%）

# Last Stand
player_damage_mult = 2.0
enemy_time_scale = 0.5
total_damage_mult = min(3.0, player_damage_mult * wave_player_damage_mult)
boss_damage_mult = 1.5  # 可选
```

### 5.4 行号说明

- 本文行号基于 2026-11-08 当前工作树；项目在并行迭代（截至写入时迭代 59 已落地 Last Stand 第一版，`enemy.gd` 仍有未提交的调试清理），若行号漂移请按函数名检索。
- 关键函数名：`start_wave`、`_spawn_enemy`、`spawn_pickup`、`_on_enemy_killed`、`_check_wave_clear`、`_spawn_boss`、`_tick_skills`、`_sync_drones`、`_sync_aura`、`_total_dps_est`、`_roll_upgrades`、`collect_pickup`、`player_hit`、`_start_last_stand`、`_tick_last_stand`、`_end_last_stand`、`_toggle_pause`。

---

## 6. 测试与验收

### 6.1 验证命令

| 目的 | 命令 |
|---|---|
| 曲线/抽卡 | `godot --headless -- --autoplay --al=60 --draftlog` |
| BOSS | `godot -- --bosstest --maxbuild --god --bosslog` |
| 掉落 | `godot -- --autoplay --picklog` |
| 满配压力 | `godot -- --bench` |
| 协议（新增） | `godot -- --protocoltest --protocol=overclock --protocollog` |
| 技能槽（新增） | `godot -- --slottest --equip=lance,nova,tesla,well --slots=off` |
| Last Stand（新增） | `godot -- --laststandtest --laststand=force --laststandlog` |
| 复现 | 加 `--seed=12345` |

### 6.2 分项验收

**Wave Protocol**

- [ ] 50 波内触发 10 次；BOSS 波不触发。
- [ ] 28 波精英 + 协议、44 波宝箱 + 协议正确叠加；TRUCE 取消 0.62。
- [ ] 10s 超时自动选左卡；候选池不足 2 条时 SAFE PASS。
- [ ] 所有 `wave_*` 清波后复位；`next_boss_hp_mult` 只影响下一只 BOSS 且不叠加。
- [ ] 协议波清波时间相对普通波 ≤+35%。

**Skill Slots**

- [ ] 4 主动 + 4 储备；槽 3/4 在清波 4/9 解锁。
- [ ] 抽卡/拾取/META 分配正确；满级/满槽过滤正确。
- [ ] 三个联动只在双方主动时生效；DRONE/AURA 换下立即停止。
- [ ] 换装保留等级/冷却；换入最低 1.5s；Last Stand/抽卡/结束禁止换装。
- [ ] `_total_dps_est()` 只算主动；BOSS TTK 8~12s。
- [ ] 4+4 与全 8 的第 20/35/50 波清波时间差 ≤5%；4+0 ≥ 全 8 的 85%。

**Last Stand**

- [ ] 每局最多 1 次；护盾/额外命/复活顺序正确；触发时不扣命、不传送。
- [ ] 5.0s 无敌；结束后存活 `lives=1`、2s 无敌；死亡正常 game over。
- [ ] 双倍伤害覆盖所有玩家来源；不重复乘算。
- [ ] 敌人/BOSS/敌方子弹减速；玩家/技能/刷怪/波次计时不受影响。
- [ ] 清波立即成功再抽卡；暂停计时暂停；Last Stand 中禁止 LOADOUT。
- [ ] BOSS TTK 8~12s；必要时 `LAST_STAND_BOSS_MULT=1.5`。

### 6.3 回归风险

- 不要在 `player_hit` 里重复扣命/重复触发；
- 不要用 `Engine.time_scale` 做 Last Stand 减速（会和 `_do_hit_stop` 冲突，且会把技能/UI/刷怪一起减速）；
- 不要把 `fire_interval_scale` 作为 Last Stand 的临时倍率（会污染 rapid 封顶/恢复）；
- 不要让 `_total_dps_est()` 把储备技能算进 BOSS 血量；
- 不要让协议在 BOSS 波/抽卡界面/暂停界面叠加；
- 不要让 `spawn_pickup` 的协议上限绕过 8 的硬上限（协议是例外但仍有 12 的硬上限）；
- 不要在协议清波后忘记 `_reset_protocol()`，否则下一波继承加成。

---

## 7. 开放问题（需主程/主美/主策确认）

1. **协议首版条数**：6 条核心（OVERCLOCK/BLITZ/TRUCE/TREASURE/SWARM/SKILL SURGE）是否够？扩展 4 条是否同版本上？
2. **技能槽补偿**：+20% 主动 + 1%/级储备（上限 16%）是否足够？如果 `--bench` 显示第 50 波清波时间仍 >15s，是否提到 +25%？
3. **BOSS 血量公式**：技能槽上线时必须把 `_total_dps_est()` 改为主动技能；是否同时采用 BALANCE_V2 P3 的 `_combat_dps_single()`？建议分开迭代，不要同周改。
4. **Last Stand 的 BOSS 倍率**：首版 2.0× 还是 1.5×？建议先 2.0×，用 `--bosstest` 观测 TTK 后再定。
5. **协议与 BOSS 波**：是否未来要做“BOSS 协议”？如果做，BOSS 血量公式必须读取协议修正，不能沿用当前 `_total_dps_est()`。
6. **文本语言**：当前卡面/技能名是英文；协议卡面是否保持英文名 + 中文说明，还是全中文？本文按英文名设计，避免和现有 `UPGRADES` 风格冲突。

---

*本文与 `docs/BALANCE_V2.md` 配套使用：BALANCE_V2 负责曲线、技能基础平衡、经济闭环；CONTENT_V2 负责三个系统的可开工设计。若两者冲突，以本文的“本轮基线”（当前代码）为准，并在实现前复核。*
