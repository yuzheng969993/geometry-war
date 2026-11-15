# VISUAL V6 — 实心机身光照 + 热核心爆炸

V5.1 把机体做成"实心填充 + 线稿"，但在 1600×900 实战截图里仍然偏平：
机身只有单色凸包填充、外轮廓和内部线亮度接近，读起来还是线框；爆炸是一团
低对比度的灰紫雾。V6 不再增加线条，而是给机身补光照层次、给爆炸补热核心。

## 1. ModelArt 机身光照

`scripts/model_art.gd`：

- **精确轮廓填充**：不再用 Blender 导出的 convex hull（会跨过机翼/分叉的凹口，
  只能保持低 alpha），改用最外层 loop 本身。凸包桥接消失了，填充可以做到 96% 不透明。
- **全 loop 填充**：外轮廓之外，所有面积 ≥ 最大 loop 5% 的闭合 loop 也参与填充
  （机翼、短舱、装甲板）。之前只填最大 loop，玩家和分体敌人剩下的部件仍是裸线，
  这是"线稿感"的主要来源。
- **对角光**：顶点色按"左上受光、右下入影"计算，默认提升系数 1.34 → 0.40；
  每个模型可用 `lift_lo` / `lift_hi` 覆盖。
- **轮廓受光**：外轮廓用 `draw_polyline_colors` 按顶点法线做受光着色
  （0.08 + 0.62 × N·L）。之前是"再画一条内偏移亮线"，会在直线边上产生平行的
  第二条轮廓，看起来像重影；改为轮廓自身变色后不再有双线。
- **环境遮蔽带**：外轮廓下先画一条加宽 2.6px 的深色 polyline，亮轮廓压在上面，
  留下内侧暗边，机体在 30px 尺度也有体积。
- **内层装甲板**：最大 loop 缩到 0.52，提亮 1.10；内构线 alpha 0.62、
  `detail_lift × 0.72`，让亮轮廓重新成为视觉主层。

各机体的填充分档：

| 对象 | fill 基色 | lift_lo / lift_hi |
|---|---|---|
| 玩家 | `CYAN_FAINT` | 1.52 / 0.70 |
| 普通敌人 | 敌人色 × 0.90 | 1.34 / 0.40 |
| BOSS | 紫色 × 0.76 | 1.32 / 0.50 |

`set_color()` 会重算轮廓受光色，所以受击闪白 / BOSS 阶段换色仍然覆盖整条轮廓。

## 2. 爆炸热核心

- `fx_cloud.gd`：新增中心 hot core sprite（前 0.15s 主导，`pow(1-t, 3.4)` 快速淡出）；
  additive 烟团 alpha 0.16–0.38 → 0.26–0.50；烟层改为压向 `Palette.SHADOW`
  而不是 `TEXT_DIM`，不再发灰发奶。hot 色向 `Palette.AMBER` 混 32%，火心是暖白，
  外圈仍是阵营色。
- `Fx._ember_drift()`：慢速上升的暖色余烬（5–18 颗，dot 贴图，0.10–0.30 缩放），
  给爆炸尾部留一条可读的运动轨迹。
- `Fx.explosion()`：`power ≥ 1.30` 追加一圈 8 边实心环；`power ≥ 1.65`
  追加屏幕空间 shockwave（折射 + 色散）。普通兵不加，保持画面干净。
- 预算：`fx_embers` 进入 `_BUDGET_GROUPS`，并发 6 / 24 次每秒。

## 3. 背景与残影

- `parallax_backdrop.gd`：星云缩放从 0.70 / 0.82 提到 1.02 / 1.16。旧缩放小于
  1600×900 视野，左右边缘会露出黑带；现在两层覆盖整个窗口，背景有连续的星云
  层次（alpha 0.34 / 0.24，仍然只做加色）。
- `ghost.gd`：残影 alpha 0.34 → 0.18、寿命 0.34 → 0.22。玩家高速移动时不会再
  叠出十几层轮廓组成的"青色蛛网"，残影只保留方向提示。

## 4. 验证

```bash
godot --path . -- --fxdemo --metabest=0 --shot=0.95
godot --path . -- --startwave=1 --autoplay --metabest=0 --shot=4
godot --path . -- --startwave=8 --autoplay --metabest=0 --shot=7.2
godot --path . -- --bosstest --metabest=0 --shot=5
godot --path . -- --title --shot=2
godot --path . -- --pausetest --shot=2
```

截图：`_metrics/v20-fx-demo.png`、`v20-wave1.png`、`v20-wave8.png`、
`v20-boss.png`、`v20-title.png`、`v20-pause.png`。

性能（1600×900，第 21 波，34 敌人）：稳态 avg 17.7–19.9ms、over33 0–2%，
draw calls ~620–670。逐个 loop 填充比 V5 的单凸包多约 200–300 个 draw call，
但换来了不透明的机身；高密度 LOD 仍然只关闭 halo/glow，不关闭填充。
