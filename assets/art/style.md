# Geometry War · CYBERPUNK ART V1 — 风格样板

所有生图提示词都必须以本文件为准。改这里，不改每张图的措辞。

## 0. 一句话定调

**深夜霓虹几何竞技场**：近黑海军蓝底、品红 / 青 / 琥珀三色霓虹、
镀铬与拉丝钢结构、全息面板、扫描线与轻微色散。
**矢量描边是主角，位图只做氛围与材质**——任何一眼看上去像"贴图游戏"的方案都不合格。

## 1. 色相预算（硬规则，沿用 VISUAL V3 的三色相纪律）

| 角色 | 色值 | 用途 | 亮度层 |
|---|---|---|---|
| 底 | `#05080F` → `#0B1120` | 场域 / 面板 / 暗角 | 永远最暗 |
| 品红 NEON MAGENTA | `#FF2E97` | 敌方轮廓、危险弹幕、故障 | Matte（靠形状区分） |
| 青 CYAN | `#38E8FF` | 我方、玩家弹、HUD 主数据 | Bright（允许 HDR 1.4–1.9） |
| 琥珀 AMBER | `#FFB020` | 拾取、精英环、协议、奖励 | Bright |
| 铬 CHROME | `#8FA6C4` | 结构 / 边框 / 金属高光 | Mid（低饱和） |
| 危险红 | `#FF4B4B` | 只给"会伤害你的东西" | Bright，稀少 |

**禁止**出现第四种高饱和色相（紫罗兰只在全息雾里以低 alpha 露面）。
赛博朋克的"脏亮"来自**材质密度与光污染层次**，不是加色相。

## 2. 材质与光

- 结构：拉丝钢 / 镀铬 / 哑光黑塑料 / 半透明全息玻璃；一律**低饱和**。
- 光：品红与青双主光，琥珀只作点缀；湿面反射与体积雾允许，但不得盖住网格。
- 纹理：细密扫描线、噪点、色散边缘、全息抖动、管线与缆线、贴纸式警示条。
- 禁止：写实人脸、血色、血肉、品牌标识、可辨认的影视/游戏 IP 造型。

## 3. 提示词模板（每张图都必须带这段）

```
<SUBJECT>, cyberpunk neon arena-shooter game art,
deep navy-black base (#060A12), neon magenta (#FF2E97) and cyan (#38E8FF) as the only
saturated hues, amber (#FFB020) only as reward/warning accent, polished chrome and
brushed-steel structure, thin glowing vector-like edges, holographic panels, fine scanlines,
subtle chromatic aberration, volumetric haze, cinematic high contrast,
no text, no letters, no numbers, no logo, no watermark, no signature,
no faces, no humans, no gore, no copyrighted characters or branded designs
```

## 4. 技术约束（写进每次调用）

1. 一张图只出一个元件 / 一个用途；不做"整屏 UI 截图"（切不开，包体爆炸）。
2. 需要透明的地方用 `background: transparent`，生成后用 PIL 去边。
3. 尺寸按用途固定：氛围 16:9、九宫框 3:4、图标方形。2 的幂优先。
4. 加色混合层（星云 / 全息条）必须是**近黑背景**，否则加色会糊成灰雾。
5. 图内**绝不出现文字**：所有文案留在 Godot `Label`。
6. 单张成品 ≤ 1.5MB，全部新增贴图 ≤ 15MB。
7. AIGC 合规：每张图在 `prompts/<名>.md` 留提示词、模型、日期、原始文件名的记录。

## 5. 与矢量层的分工

| 层 | 归属 | 生图可否替代 |
|---|---|---|
| 机体轮廓 / 内构线 / 受击染色 / 死亡碎裂 | `model_art.gd` + `model_edges.json` | **否**（方案 C 才动，见 docs/ART_C_FULL_SPRITE_PLAN.md） |
| 装甲板纹理（填充材质） | `model_art.gd` 的 `fill_texture` 钩子 | 是（方案 B 批次 3） |
| 网格地面 / 涟漪 / 扫描光带 | `grid.gdshader` | 否（shader 更强且零带宽） |
| 星云 / 天际线 / 全息条 | `parallax_backdrop.gd` | 是（方案 B 批次 1） |
| 卡片框 / 面板 / 图标 / 徽记 | `upgrade_ui.gd` 等 | 是（方案 B 批次 2） |
| 粒子 / 爆炸 / 火花 | `fx.gd` 程序化纹理 | 否（实时生成已足够，且省包体） |

## 6. 验收（每批都跑）

```bash
# 标题页 + 实战 + BOSS 三张对比
godot --path . -- --title --shot=2
godot --path . -- --startwave=8 --autoplay --shot=6
godot --path . -- --bosstest --shot=4
```

用 PIL 量化检查（沿用 `REFERENCE.md` 的方法）：
平均亮度 ≤ 55、高亮像素占比 3%–7%、画面显著色相 ≤ 3 个。
截图存 `_metrics/cyber-<批次>-*.png`，不改 V3–V6 的历史基准。
