# 方案 C 预案 · 全精灵贴图化（保留，不执行）

> 状态：**预案**（用户于 2026-11-14 要求保留）。当前执行方案 B（分层贴图化）。
> 本文件记录方案 C 的完整前置条件、改动清单与回滚点，等 B 稳定后再评估是否启动。

## 0. 为什么要保留

方案 B 保留矢量层，赛博朋克质感来自氛围与材质；如果试玩反馈是
"机体还是几何线稿、不够赛博"，那就需要给机体换皮——这是 C 的唯一触发条件。
在此之前不动，因为 C 会同时触碰**染色、碎裂、碰撞形状、LOD** 四个玩法耦合点。

## 1. 现状（C 要推翻的东西）

| 机制 | 位置 | C 的代价 |
|---|---|---|
| 机体轮廓是 12 个 Blender 模型的闭合折线（玩家 20 loop/179 点，BOSS 32 loop/248 点） | `assets/generated/model_edges.json` | 精灵要重新画 14+ 张，且失去任意缩放清晰度 |
| 运行时 `set_color()` 染色（受击闪白 / BOSS 阶段换色 / 精英提亮） | `model_art.gd` | 必须改「灰度源图 + modulate」或每阵营烘一套色 |
| 死亡碎裂从**真实轮廓点**取边飞散 | `debris.gd` / `shatter.gd` | 精灵需要 alpha 轮廓提取（marching squares）才能继续碎裂 |
| 碰撞与索敌形状来自 `ModelLibrary.shape_points()` | `model_library.gd` | 不变（精灵只做视觉，碰撞仍走折线） |
| 高密度 LOD 关闭内构线、保留填充 | `model_art.gd` `dense` | 精灵天然无内构线，LOD 改纹理 mip / 降低 alpha |

## 2. 前置条件（不满足就不要启动 C）

1. **方案 B 已上线并通过试玩**，且反馈明确指向"机体造型"
2. `--noenemyart` 回退路径仍可用（现在就有：高密度或调试关闭 Blender 线稿）
3. 精灵必须满足：
   - 正方形画布、中心对齐、可 360° 自由旋转（俯视，无烘死的方向光）
   - 512px（小怪）/ 1024px（玩家、精英）/ 2048px（BOSS，因镜头推近）
   - 灰度/白模版本可染色；或每阵营单独烘色（包体 ×3）
   - alpha 边缘干净，无背景残留
4. 包体预算：14 个机体 × ~0.6MB ≈ 8.4MB（灰度）或 ~25MB（三阵营烘色）。

## 3. 改动清单（预估）

| 文件 | 改动 |
|---|---|
| `scripts/library/sprite_library.gd`（新） | 精灵注册、变体（常态/受击/精英）、按 kind 取纹理 |
| `assets/art/sprites/`（新） | 14+ 张成品 + `atlas.json`（尺寸/支点/缩放） |
| `scripts/model_art.gd` | 新增 `mode = "vector" \| "sprite"`；sprite 模式走 `Sprite2D` + 染色 shader |
| `assets/sprite_flash.gdshader`（新） | 受击闪白 / BOSS 换色 / 精英提亮（替身 `set_color`） |
| `scripts/debris.gd` / `shatter.gd` | 读 `assets/generated/sprite_outlines.json`（由导入脚本从 alpha 轮廓生成） |
| `tools/gen_sprite_outlines.py`（新） | PIL + marching squares 提取轮廓 → 归一化折线（与 `model_edges.json` 同格式） |
| `scripts/enemy.gd` / `boss.gd` / `player.gd` | 切换 `ModelArt` 模式；碰撞不变 |
| `docs/VISUAL_V8.md`（新） | C 上线时的视觉规则与验收 |

## 4. 实施顺序（建议）

1. 先生成**玩家**精灵 + 染色 shader，A/B 对比 `--startwave=1 --shot=4`
2. 再生成 9 种敌人（同一风格样板），逐类替换，保留矢量 fallback
3. 最后 BOSS（三阶段用同一张 + 阶段色，不烘三张）
4. 每步都跑 `--bench --maxbuild --perf`，确认 draw call 与帧时间不退化
5. `sprite_outlines.json` 必须与精灵一起生成，禁止手写

## 5. 回滚点

- `model_edges.json` 与 `model_art.gd` 的矢量路径**全程保留**，`--noenemyart` 反向开关
- 精灵目录整体删除即可回到方案 B，无其他依赖
- 不修改 `model_library.gd` 的形状与碰撞定义
