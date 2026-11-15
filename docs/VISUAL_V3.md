# VISUAL V3 · Quiet Neon

> 目标：保留 Geometry Wars 的矢量霓虹辨识度，但把"满屏彩虹 + 全屏高 HDR"改成有层次的安静霓虹。
> 参考：Open Design 本地 design system `mission-control`（深海军蓝 + amber/cyan + red 仅危险），
> 以及 OpenDesign 生成的 `GEOMETRY WAR — Visual System 01` 风格稿（截图：`_metrics/opendesign-style-guide.png`）。
> 唯一色板来源：`scripts/palette.gd`（`class_name Palette`）。

## 1. 三条硬规则

1. **全屏最多 3 个色相**：cyan（我方）、低饱和紫灰（敌方）、amber（奖励/警告）。
   red 只用于"会伤害玩家的东西"；mint 只用于回血/加命。
2. **亮度分层**：
   | 层 | 元素 | 处理 |
   |---|---|---|
   | Bright | 玩家子弹、拾取、BOSS 核心、精英环 | 允许 HDR 1.4~1.9 + 轻 bloom |
   | Mid | 玩家飞船、精英、技能核心 | HDR 1.0~1.4 |
   | Matte | 普通敌人、网格、碎片、尘埃 | HDR ≤ 1.0，不发光 |
3. **背景退后**：竞技场底色 `#070B13`；网格线 alpha 0.18~0.40，线宽 1px；
   网格不参与 glow，扫描带和涟漪只做"微光"，不做常亮霓虹。

## 2. 色板角色

| 角色 | 色值 | 用途 |
|---|---|---|
| `Palette.CYAN` | `#66E6FF` 附近 | 飞船、我方核心、HUD 主数据 |
| `Palette.BULLET` | 白青 | 玩家子弹 |
| `Palette.ROSE` | `#6E6B84` 紫灰 | 普通敌人轮廓（matte，靠形状区分，不靠色相） |
| `Palette.VIOLET` | 紫 | 区域技能、无人机、引力场 |
| `Palette.AMBER` | 琥珀 | 拾取、精英、协议、奖励 |
| `Palette.RED` | 红 | 敌方子弹、BOSS 核心、危险带 |
| `Palette.TEXT_DIM` | 蓝灰 | 次级 HUD、标签 |
| `Palette.PANEL` | 深蓝 | 卡片 / 菜单底 |

## 3. 特效预算

- 普通击杀：不再叠加全屏色散/大冲击波；粒子数量在现有基础上 **-30%~-40%**。
- 屏幕故障：RGB 分离和切片幅度减半，只保留受击 / BOSS 阶段切换。
- 冲击波 shader：峰值亮度 ≤ 1.8，波峰宽度收窄，避免整屏发白。
- 残影 / 尾迹：alpha 上限 0.45；同屏 >40 敌人时再降一档。
- 网格涟漪：保留，但强度和半径收敛，涟漪区不要亮过敌人轮廓。

## 4. HUD / 菜单

- 深蓝面板 + 1px 弱描边；主数据用 cyan，奖励/最高分用 amber，次级文字用 `TEXT_DIM`。
- 字号层级：大数字 28~34，标签 12~14（大量 tracking），正文 16~18。
- 降低文字描边（outline）到 3~4；不再用纯黑粗描边 + 高 HDR 文字的组合。
- 卡片：`PANEL` 底、`LINE` 描边、accent 只出现在边框/标题，不铺满整张卡。

## 5. 验收

```bash
godot --path . -- --shot=2
godot --path . -- --startwave=21 --maxbuild --autoplay --shot=8
```

对比 `_metrics/baseline-title.png` / `_metrics/baseline-wave21.png`：
- 画面里是否只剩 3 个色相？
- 背景网格是否明显退后，敌人轮廓是否不再"发光刺眼"？
- 玩家子弹/拾取是否仍然是第一视觉焦点？
