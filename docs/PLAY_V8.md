# GEOMETRY WAR — V8 读感修正

本轮针对试玩反馈的 5 条问题。核心是「画面能不能读懂」与「帧时间稳不稳」。

## 1. 字体不好看

`scripts/ui_theme.gd` + `assets/fonts/`

V7 的中文全靠 `SystemFont` 的系统兜底：西文命中 Bahnschrift，汉字落到微软雅黑，
并且由 TextServer 合成 600 字重——小字号的横竖笔画糊成灰块。

| | V7 | V8 |
|---|---|---|
| 中文正文 | 微软雅黑（系统兜底） | **Noto Sans SC Regular**（随包） |
| 中文标题/强调 | 雅黑 + 合成加粗 | **Noto Sans SC Bold**（随包） |
| 西文 | Bahnschrift 600 | Bahnschrift **500**（600 在 720p 下过重） |
| 系统兜底 | 开启（雅黑可能插队） | **关闭**，Noto 是唯一 fallback |

工程里的 `.otf` 没有走 Godot 导入器（OTF 不被识别为可导入资源，`--import` 会跳过），
所以 `UITheme._noto()` 直接读字节喂 `FontFile.set_data()`：不需要 `.import` 边车，
导出后 pck 里的字节与源文件一致。文件缺失时自动退回旧系统字体栈，不会崩。

行距也按中文调：`UITheme.line_spacing(size)` 在中文下给 16px 正文 2+2px 行距。

## 2. 卡面文字压到隔壁卡片

`scripts/upgrade_ui.gd:261`

根因是**属性赋值顺序**：`d.size` 在 `autowrap_mode` 之前设置。Label 在没有换行
模式时会把 width 撑到整串文字的宽度（345px），而卡片内宽只有 280px；之后即使
打开 `AUTOWRAP_WORD_SMART` 也不会把宽度缩回，于是单行直接压到右边卡片上。

修复：先开 `autowrap_mode` 再设 `size`，并加 `clip_text = true` 兜底。
标题同样加裁切与 Noto Bold。

## 3. 小怪弹幕太密集

`scripts/game.gd` + `scripts/enemy.gd`

原先每只 gunner/weaver 各自独立冷却，弹幕量随**同屏枪手数**线性上涨：
波 18 的刷怪池里 gunner 出现 3 次、weaver 也射击，同时 100+ 颗弹很常见，
且完全取决于"这一波抽到几只枪手"，难度随机跳变。

新增 `game.try_shoot(wave)` 齐射闸门：250ms 窗口内放行 `2 + wave/4` 次（上限 8）。

| 波次 | 每秒放行 | 常见同屏弹数 |
|---|---|---|
| 4 | 12 | ~10 |
| 12 | 20 | ~25 |
| 20 | 28 | ~40 |

Boss 不走闸门（它的弹幕节奏是设计好的）。实测波 8 同屏弹 2–9 颗、波 14 为
1–15 颗（原先 25–30 颗），波末能自然清场。

同时把 `_spawn_enemy` 的刷怪池收敛：gunner 权重不再每 9/14 波各加一份，
单波总生成量封顶 56 → **40**。

## 4. 弹幕多时卡顿

`scripts/enemy_bullet.gd` + `scripts/enemy.gd` + `scripts/boss.gd` + `scripts/model_art.gd`

三处叠加开销：

**a) 敌弹节点爆炸。** 每颗弹在 `_ready` 里新建 5 个子节点（glow / outline / halo /
line / core）+ 2 个 `Gradient`。100 颗弹 = 500 个节点 + 200 次 Gradient 构造。
现在整颗弹是 **1 个节点、0 子节点**，弹体（白描边+红主体+亮白弹芯）在首次
发射时烘焙成一张 96×32 贴图，运行时只有 2 次 draw（贴图 + 加法光晕）。

**b) 敌人不必要的物理体。** 每只敌人/ Boss 都挂一个 `CircleShape2D` 的 Area2D，
而重叠判定本来就在 `player.gd` 和 `game.gd` 的手动距离循环里。`collision_layer`
归零后不再进入 broadphase。

**c) 高密度绘制。** 降 LOD 阈值 28 → 22；dense 档再省一层：内构 hatch 与 AO
都不画，只留填充 + 外轮廓。

**d) `hit_stop` 节流。** 每只敌人死亡都改写 `Engine.time_scale`，连杀时时间
忽快忽慢，观感也是卡顿。90ms 内的小停顿直接合并。

实测（窗口 1600×900，`--startwave=18 --god --autoplay`，40–56 敌人）：

| | V7 | V8 |
|---|---|---|
| avg | 24.0 ms | **16.6 ms** |
| p95 | 41.8 ms | **17.8 ms** |
| p99 | 53.7 ms | **22.2 ms** |
| over33 | 12.6% | **0.4%** |
| draw calls | 880–1000 | **560–660** |

顺带修掉一个观感 bug：`EnemyBullet` 的 `z_index` 在 `_spawn_enemy_bullet` 里先设 1，
`_ready` 里又设 3——后者生效，但每次生成都要多走一次属性写入，已随重写移除。

## 5. 未选奖励就自动下一波

`scripts/game.gd:2708`

协议卡原先带 `auto_seconds = 10.0`，10 秒后自动选**第一张**。协议会改写整波
规则（敌人血量 / 精英概率 / 掉落上限 / 分数倍率），玩家没读完就被替自己做了
决定，读起来就是"没选就自动下一波了"。

现在协议卡没有倒计时，一直停到玩家点击或按 1/2。`upgrade_ui` 的倒计时机制保留
（传 0 即关闭），供将来需要限时的场景使用。

## 验证

截图：`_metrics/v22_proto.png`、`v22_proto_noto.png`、`v22_combat.png`、
`v22_combat18.png`。

headless 回归（均无脚本错误）：
- `--startwave=1 --autoplay --al=20`：波 1–4 正常，前期无枪手（符合设计）。
- `--startwave=8/14 --god --autoplay`：同屏弹数 2–15，波末清场正常。
- `--bosstest --god --autoplay`：Boss 弹幕 5–40 颗，阶段切换正常。
- `--pausetest --drafttest`：卡面/暂停菜单正常。
