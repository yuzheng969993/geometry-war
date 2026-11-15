# VISUAL V5 · Asset Line Art + Deep FX

> V4 解决了"精致"的基础层，但机体仍然是由 `cos/sin` 拼出来的规则多边形，
> 特效也停在"细线 + 点粒子"的调试感。V5 的目标是**资产级轮廓**和**有体积、有层次的特效**：
> 轮廓来自 Blender，特效由多层真实渲染组成，而不是更多同色线框。

## 1. Blender 资产管线

生成器：`tools/blender/gen_library_assets.py`（Blender 4.5.10，headless `bpy`）。

```bash
"C:/Users/zhuyq/dev/tools/blender-4.5.10/blender-4.5.10-windows-x64/blender.exe" \
  -b --factory-startup -P tools/blender/gen_library_assets.py
```

输出（`assets/generated/`）：

| 文件 | 内容 |
|---|---|
| `model_edges.json` | 12 个模型的归一化特征边 loop + 凸包 fill，供运行时读取 |
| `model_library.blend` | `GW_MODELS/MODEL_<id>` 源网格，方便继续编辑 |
| `nebula_far.png` / `nebula_near.png` | 2048×1152 加色星云，近黑背景 |
| `starfield.png` | 备用星场 |

模型采用俯视 2.5D 挤出 + 特征边提取，不导出贴图，也不导出三角面：
Godot 端只消费**闭合折线**，所以运行时仍然是纯矢量绘制，可以任意缩放、变色、闪烁。

12 个模型：玩家战机、9 种敌人、BOSS、以及全部带自定义细节的机械外轮廓。
玩家 20 条 loop / 179 点，BOSS 32 条 / 248 点。

## 2. 运行时重建

- `scripts/library/asset_geometry.gd` — 加载 JSON，提供 `has()/loops()/fill()/bounds()`。
- `scripts/model_art.gd` — 单个 CanvasItem 绘制全部 loop：
  - 凸包填充使用**顶点色纵向渐变** + 向内收缩 42% 的内层面板，形成受光面；
  - 细线主描边 + 55% 宽的柔光描边；
  - 玩家/BOSS/精英/自爆雷支持 `glow_pulse`，只让重要单位呼吸。
- `scripts/player.gd` — 40px 半径的 Blender 战机，暗色机腹让青色细节线可读。
- `scripts/enemy.gd` — 9 种敌人全部走 Blender 线稿；无资产时自动回退 `ModelLibrary` 代码轮廓。
- `scripts/boss.gd` — 八边形代码外壳隐藏，改用 32-loop 堡垒线稿；能量环 / 红色核心 / 印记保留为可读 telegraph。
- 死亡碎裂：优先取 Blender 外轮廓（`outline_points()`），碎屑沿真实机体边缘炸开；
  debris 上限 24 段，shatter 上限 14 段，避免 BOSS 248 点生成几百个节点。

画廊 `MODEL LIBRARY` 同步展示 Blender 线稿，并使用更大的世界半径 + 更细线宽，
避免 SubViewport 放大后线条糊成实心块。

## 3. 背景与取景框

- `scripts/parallax_backdrop.gd` 叠加两层加色星云（far 0.42 / near 0.28 alpha），
  随玩家位置产生 4px / 9px 级视差，并缓慢正弦漂移。
- `_setup_dust()` 增加 14 颗大尺度散景光斑（additive glow，z=-6），
  在星云和网格之间补一层景深。
- `scripts/hud_frame.gd`：18px 内缩 1px 取景框 + 38px 四角括号 + 80px 刻度 + 慢扫描线。
- `scripts/transition_fx.gd` + `assets/transition.gdshader`：scan / iris / glitch 三种全屏转场，
  接入标题开始、暂停、强化选卡、BOSS 入场、Last Stand。
- 暂停菜单次级文字从 `TEXT_FAINT` 提到 `TEXT_DIM`，在暗幕上可读。

## 4. 特效 V5

新增/重做：

- `Fx.explosion(parent, pos, color, power, opts)` — 统一死亡/爆炸合成：
  - `fx_flash.gd`：加色软光斑 + 四芒闪光（bloom 锚点）；
  - 锥形 spark 粒子（程序生成 32×4 白色渐变纹理，颜色 ramp 白→主色→暗）；
  - 噪声烟雾（FastNoiseLite 生成 64×64 puff，additive，低 alpha，向上漂移并放大）；
  - `RingFx` 新增 128×128 软环贴图，叠在折线环后方提供体积；
  - 可选轮廓 shatter / shards；按 `power` 控制规模，普通兵→精英→BOSS 同一入口。
- `Fx.muzzle()` — 方向性锥形枪口闪光 + 十字眩光，0.09s，10 发/秒也不糊。
- `impact.gd` — 增加十字眩光、宽火花辉光、三层软核。
- 敌弹：长尾等离子钉（不再是四角星贴纸），加色软光底。
- 危险区：从旋转红色六边形改为“灼热地面”——低 alpha 填充、断口圆环、余烬粒子、呼吸核心。
- 轨道激光 / 敌方旋转激光：多层宽光晕 + 白核，避免平涂矩形。
- 追踪导弹：尾部余烬粒子；拾取物：加色柔光 + 两颗环绕光点。
- 受击：`assets/damage_vignette.gdshader` 只压屏幕外缘 20% 区域，不整屏红闪。
- 音效仍由 `SoundLibrary` 实时合成，与视觉同帧触发。

## 5. V5.1 体积化修正

第一版截图仍然像"线稿 + 圆环"，因此又做了一轮从线条到体积的修正：

- **机体**：`ModelArt` 现在有清晰层级——实心暗色机腹（顶点色纵向渐变 + 内层板）、
  更亮更粗的外轮廓、更细更亮的内构线；外轮廓按**面积最大 loop** 选取，避免误选天线。
  每个机体加柔光 halo 和接触阴影，高密度 LOD 只关闭 halo/glow，**保留内构线**。
- **爆炸**：新增 `fx_cloud.gd`，用 5~12 个噪声贴图 sprite（additive 等离子 + alpha 混合烟雾）
  组成真正的火球/烟云；`fx_plates.gd` 甩出实心装甲碎片；`fx_ground.gd` 在网格上投一块
  彩色光池；`fx_flare.gd` 用拉伸径向渐变代替细线 starburst。
- **大环**：>=140px 的 ring 只保留软环带，不再叠加折线多边形；小型命中/拾取环保留几何线。
- **闪电**：三层（13px 柔鞘 + 4px 辉光 + 1.5px 白芯），读作等离子而不是细线。
- **枪口/命中/受击**：保持方向性，但增加了软光、眩光和边缘红晕。
- Bloom 阈值 1.20 / 强度 0.30，允许软光云参与泛光，同时仍只让 Bright 层发光。

最终截图（V5.1）：`_metrics/v19-fx-demo.png`、`v19-wave8.png`、
`v19-boss.png`、`v19-gallery-models.png`、`v19-title.png`、`v19-pause.png`。

## 5. 验收

```bash
godot --path . -- --fxdemo --shot=0.85          # 三档爆炸并排
godot --path . -- --startwave=1 --autoplay --shot=2.3
godot --path . -- --startwave=8 --autoplay --shot=6
godot --path . -- --bosstest --shot=4
godot --path . -- --title --shot=2
godot --path . -- --pausetest --shot=2
godot --path . scenes/library_gallery.tscn -- --section=models --shot=3
```

截图：`_metrics/v10-fx-demo.png`、`v10-wave1.png`、`v10-wave8.png`、`v10-boss.png`、
`v10-title.png`、`v10-pause.png`、`v10-gallery-models.png`。

性能基线：1600×900，正常第 8 波 autoplay（见 PLAYTEST 迭代 71）。
