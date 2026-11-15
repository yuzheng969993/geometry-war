# 批次 3 · 实体贴花（1 张）

- **模型**：`gptfree-pool/gpt-image-2.6`，quality=high，1024×1024
- **日期**：2026-11-14
- **原图**：`assets/art/raw/decal_hull_plate.png`（1254×1254，不入库）

## 成品

| 成品 | 尺寸 | 用途 | 实测 | 包体 |
|---|---|---|---|---|
| `decal/hull_plate.png` | 512×512 | 机体装甲板填充纹理 | lum 均值 33 / 峰值 209 | 431 KB |

## 设计要点

- **可平铺**：提示词要求"evenly distributed detail，边缘无 seam"，但**未实测平铺接缝**。
  实际使用中每块装甲板按**自身包围盒**归一化 UV（不是整机共享），
  所以接缝问题在当前用法下不暴露；若将来改成整机 atlas 映射，需重新验证。
- **低亮度**：lum 33 略高于敌人填充色（`color × 0.22`），正好让板材纹理
  在暗面里可辨，又不抢霓虹描边。
- **可染色**：纹理不是直接贴上去，而是作为 `draw_polygon(points, colors, uvs, texture)`
  的纹理参数，逐顶点色当着色器**乘算**。所以同一张钢板能染成品红/青/暗色，
  不需要为每个阵营烘一张。

## 接入

`scripts/model_art.gd` 新增可选 `fill_texture`：

```gdscript
asset_art.setup(id, radius, line_col, {
    "fill_texture": ArtLibrary.hull_plate(),
    "fill_tex_alpha": 0.85,
    ...
})
```

- `fill_texture == null` → 走原来的逐顶点渐变（零成本回退）
- 高密度 LOD（`dense`）时也跳过纹理，避免 draw call 叠加
- UV 按**每个 loop 自身包围盒**归一化，让每块面板都"铺满"自己的纹理

## 实测

| 场景 | avg | p95 | p99 | over33 | draws |
|---|---|---|---|---|---|
| 48 敌人满配（`--bench --maxbuild --perf`） | 16.6–16.9ms | 18.1–18.8ms | 19.2–24.5ms | 0–1% | 715–759 |

对比未加纹理前（README 记录 ~570 draws），**draw call 上升约 25%**。
原因：纹理版 `draw_polygon` 每块面板是独立绘制批次，不能像纯色那样合批。
仍在 60fps，但如果后续再加特效层，这是第一个要看的地方。

## 回退验证

| 场景 | 结果 |
|---|---|
| `--noassets` | 无报错，回到代码轮廓 |
| `--noenemyart` | 无报错，回到 `ModelLibrary` 形状 |
| 移走整个 `assets/art/ui/` | 卡框/图标全部静默省略，无报错 |
| `--noparallax` | 无报错，回到纯网格背景 |
