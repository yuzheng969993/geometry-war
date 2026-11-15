# 批次 04 · 机械病毒风怪物剪影（VIRUS MODELS）

**日期**：2026-11-15
**模型**：gptfree-pool/gpt-image-2.6（备选 minimax-code-global/MiniMax-Image）
**规格**：1024×1024，quality=high，白底纯黑剪影，俯视，前端朝上

## 定调

玩法已改为《消灭病毒》式纯碰撞 + 大型怪死亡分裂。怪物全部重做成
**机械病毒风**：几何核心 + 冠状刺突，机械感与生物感混合，沿用赛博朋克
霓虹描边纪律（剪影阶段只有形状，上色在 model_art.gd）。

## 造型语言（每种怪物一句）

| 模型 | 玩法角色 | 造型关键词 |
|---|---|---|
| enemy_square | 基础大怪（分裂源） | 圆角方胞体 + 8 钝刺 + 中心六角核孔 |
| enemy_penta | 厚甲母体（分裂源） | 五段装甲环 + 12 长刺 + 大核心孔 |
| enemy_shielder | 护盾载体（分裂源） | 正面新月护盾弧 + 后背冠状刺 |
| enemy_splitter | 分裂母巢（分裂源） | 底部三瓣萌发叶 + 顶部冠状刺 |
| enemy_orbiter | 环绕突袭（分裂源） | 中心刺球 + 6 刃轨道环（辐条连接） |
| enemy_tri | 快速穿刺（小型族/分裂后代模板） | 细长箭头镖 + 尾鳍 + 尾刺，缩半仍可读 |
| enemy_gunner | 扑击猎手（小型族） | 钝头楔形撞角 + 尾部推进鳍（无炮管） |
| enemy_weaver | 蛇形游走（小型族） | S 形纺锤体，两端收尖 |
| enemy_bomber | 自爆体（小型族） | 圆爆弹 + 顶部引信 + 赤道危刺 + 内核孔 |
| enemy_layer | 增殖载体（小型族） | 三段纵置胶囊体 + 节间小刺 |
| boss | 机械病毒王 | 16 外刺 + 六角装甲中环 + 内核大孔 |

## 提示词模板（实际调用统一模板）

```
Top-down orthographic silhouette of a mechanical virus creature for a neon
arcade shooter game. Pure solid black shape on a pure white background.
Sharp crisp vector-like edges, no gray tones, no gradients, no shading,
no text, no letters, no watermark. One single connected shape (internal
holes allowed), centered composition, generous white margin around the
shape. Nose/front pointing toward the top of the image. <造型关键词>
```

## 原始文件名（assets/art/raw/）

model_enemy_square_virus.png / model_enemy_penta_virus.png /
model_enemy_shielder_virus.png / model_enemy_splitter_virus.png /
model_enemy_orbiter_virus.png / model_enemy_tri_virus.png /
model_enemy_gunner_virus.png / model_enemy_weaver_virus.png /
model_enemy_bomber_virus.png / model_enemy_layer_virus.png /
model_boss_virus.png

玩家战机（model_player_*）本批不动。
