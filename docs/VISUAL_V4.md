# VISUAL V4 · Refined Neon

> V3 把"扎眼"治好了，但矫枉过正：现在看起来像线框调试场景。V4 的目标是**精致**，
> 不是再降饱和。保留 V3 的 3 色相纪律（`scripts/palette.gd`），把层次、字体、
> 材质、辉光和 HUD 结构补回来。

## 1. 参考与判断标准

- 参考：Geometry Wars 2 / Resogun / Tetris Effect 的"克制但精致"；OpenDesign 风格稿
  `_metrics/opendesign-style-guide.png`。
- 验收问题：截图像"完成度高的商业小游戏"，还是像"程序员的调试画布"？
  如果还像后者，说明层次不够——不是颜色不够多。

## 2. 基础渲染

- `project.godot` 开启 **2D MSAA 4x**（`anti_aliasing/quality/msaa_2d=2`），消除 1px 线条锯齿。
- Bloom 允许比 V3 稍强：只让 Bright 层（玩家子弹、拾取、BOSS 核心、精英环）发光；
  敌人/网格仍然 matte。建议 intensity 0.24~0.30、threshold 1.22~1.26。
- 所有文字/线条使用抗锯齿；小字号不要用 HDR 颜色（<=1.0）。

## 3. 字体与 HUD（scripts/ui_theme.gd）

- 字体：Bahnschrift（标签/标题）+ Cascadia Mono / Consolas（数字/数据），
  全部带 1~2px 字距；`UITheme.apply_*` 统一设置。
- 结构：顶部/底部各一条 1px 弱分隔线；四角细括号；安全边距 24px。
- SCORE：小 caption（10~11px，TEXT_FAINT，tracking）+ 大数字（28px，AMBER_SOFT，mono）。
- WAVE：小 caption + 大数字（26px，TEXT）；BOSS 用独立小标签，不再拼在数字里。
- MULT：caption + `x3.4`（24~28px），下面一条 80px 细进度条。
- SHIPS：caption + 三角图标；技能：最多 4 个 chip，每个 chip 有名字 + 冷却条，
  不再是一整行 `LANCE 3.6s NOVA 10.1s` 的调试文本。
- 右下 stats：小字号 mono，值用 cyan/amber 区分，标签用 TEXT_FAINT。

## 4. 玩家飞船

- 轮廓分三层：外层柔光 cyan、主轮廓 CYAN、内芯 BULLET/白；不要黑色大圆盘。
- 加引擎喷口（两个小三角/粒子尾焰）、轻微 banking（横向移动时倾斜）、
  移动时 scale 呼吸；静止时几乎不闪。
- 护盾用细 cyan 圆环 + 极低 alpha 填充；多层护盾显示 2~3 圈。

## 5. 敌人

- 每个敌人：暗色填充（当前色的 18~25%）+ 两层描边（外层低 alpha、内层主色）+
  中心一个小核心点/内构。不要只画一根线。
- 精英：在体型 +1.3 的基础上，加**分段/虚线** amber 环（不要实心黄圈），
  并在受击时短暂提亮，不要常亮。
- 受击：scale pop 1.08 + flash_color 亮一档，0.08s 内回落。
- 死亡：保留 shatter/debris，但碎片边缘要有一帧白色高光。

## 6. 子弹与拾取

- 玩家子弹：白色亮头 + cyan 锥形尾迹 + 命中 4 边小环；穿透弹更亮一档。
- 敌弹：红色菱形 + 白红核心 + 短 trail；必须比任何敌人更显眼。
- 拾取：amber/cyan/violet/mint 外圈 + 内部字母，缓慢旋转/上下浮动；
  拾取时一圈细环 + 小粒子，不要全屏闪。

## 7. 背景与场地

- 深海军蓝不透明底 + 中心径向提亮；网格保持低 alpha，但每 4 条主网格略亮。
- 加一层很淡的星尘/尘埃（alpha 0.10~0.20）和一条缓慢扫描带；
  加四角细括号 + 1px 边框，给画面一个"取景框"。
- 受击/爆炸的网格涟漪保留，但只做亮度扰动，不染成高饱和色。

## 8. 特效

- 环形冲击：细线 + 短寿命 + 低 alpha；大半径环必须更细更暗。
- 命中：白色小火花 + 4 边环；击杀：主色碎片 + 一圈细环 + 短暂 scale pop。
- 全屏闪白只保留给 BOSS 死亡/Last Stand，alpha <= 0.25。
- 故障 shader 只给受击/BOSS 阶段，幅度保持 V3 的克制值。

## 9. 验收截图

```bash
godot --path . -- --shot=2
godot --path . -- --startwave=8 --autoplay --shot=6
godot --path . -- --startwave=21 --maxbuild --autoplay --shot=8
godot --path . -- --startwave=10 --god --zoom=1.3 --shot=5
godot --path . -- --title --shot=1.5
godot --path . -- --drafttest --shot=1.5
```

对比 `_metrics/v3g-*.png`：线条是否更平滑、HUD 是否有版面感、飞船/敌人是否有层次、
亮部是否有克制的辉光而不是一片死灰。
