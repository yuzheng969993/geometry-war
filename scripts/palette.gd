class_name Palette
extends RefCounted

# ---------------------------------------------------------------------------
# Geometry War — VISUAL V7 "Cyberpunk Neon" palette
#
# V3 "Quiet Neon" 的色相纪律保留，亮度纪律放开：
#  1. 仍然只有 3 个主色相：cyan（我方）/ 品红 magenta（敌方）/ amber（奖励）。
#     red 只给"会伤害你的东西"，mint 只给回血/加命。
#  2. 背景仍是深海军蓝，但允许霓虹氛围层（星云/天际线）叠加。
#  3. **敌人不再强制 matte**：轮廓描边允许 HDR 1.0–1.35 的霓虹发光，
#     但**填充保持暗色**——90 个敌人同屏时靠描边发光读形状，不靠整体发亮。
#     这是赛博朋克观感与战场可读性的平衡点。
#  4. 所有 FX 颜色从本文件取，禁止再写裸 Color(2.6, ...) 这类高 HDR 字面量。
# ---------------------------------------------------------------------------

# —— 表面 / 中性色 ——
const VOID := Color(0.012, 0.018, 0.031, 1.0)        # #030508 最底层
const BG := Color(0.027, 0.043, 0.075, 1.0)          # #070B13 竞技场底色
const NAVY := Color(0.043, 0.067, 0.125, 1.0)        # #0B1120 面板
const PANEL := Color(0.067, 0.094, 0.153, 1.0)       # #111827 卡片
const LINE := Color(0.118, 0.227, 0.373, 1.0)        # #1E3A5F 分隔线
const TEXT := Color(0.910, 0.941, 0.996, 1.0)        # #E8F0FE 主文字
const TEXT_DIM := Color(0.545, 0.639, 0.780, 1.0)    # #8BA3C7 次级文字
const TEXT_FAINT := Color(0.290, 0.376, 0.502, 1.0)  # #4A6080 弱文字

# —— 我方：cyan ——
const CYAN := Color(0.40, 1.45, 1.75, 1.0)           # 飞船 / 我方核心（轻微 bloom）
const CYAN_SOFT := Color(0.28, 0.95, 1.20, 1.0)      # 次级描边 / 尾迹
const CYAN_FAINT := Color(0.18, 0.52, 0.66, 1.0)     # 极弱辅助线
const BULLET := Color(0.78, 1.52, 1.70, 1.0)         # 玩家子弹核心（Bright）
const BULLET_HOT := Color(1.35, 1.85, 1.95, 1.0)     # 暴击 / 穿透高亮
const HUD_CYAN := Color(0.42, 1.05, 1.22, 1.0)       # HUD 主数据（轻微 bloom，不刺眼）
const HUD_TEXT := Color(0.82, 0.88, 0.96, 1.0)       # HUD 中性文字（LDR）

# —— 敌方：霓虹紫品红（V7）—— 轮廓 HDR 1.15，填充仍走暗色（fill 由 model_art 压到 0.22×）
#
# Playtest: "dense bullet patterns make my eyes swim". Root cause was hue
# collision, not density: enemies, enemy bullets and the nebula backdrop were
# all magenta/red, so 40 bolts read as one pink fog.
# Enemies shift toward violet (more blue, less red) so the RED bullet tier stays
# a distinct "this will hurt you" signal. Still neon, still saturated.
const ROSE := Color(1.08, 0.16, 0.92, 1.0)           # 霓虹紫品红 · 普通敌人描边
const ROSE_DIM := Color(0.58, 0.10, 0.52, 1.0)       # 敌人内构 / 远层（暗档，仍偏品红）
const ROSE_HOT := Color(1.70, 0.55, 1.30, 1.0)       # 受击闪 / 精英提亮（HDR，允许 bloom）
const VIOLET := Color(0.85, 0.36, 1.60, 1.0)         # 区域技能 / 引力 / 无人机（品红-紫过渡）
const VIOLET_DIM := Color(0.52, 0.20, 0.88, 1.0)

# —— 奖励 / 警告：amber ——
const AMBER := Color(1.55, 1.10, 0.32, 1.0)          # 拾取 / 精英环 / 协议（Bright）
const AMBER_SOFT := Color(1.05, 0.76, 0.26, 1.0)     # 次级提示
const AMBER_DIM := Color(0.62, 0.45, 0.16, 1.0)      # 弱化版本

# —— 危险：red（只给伤害来源） ——
const RED := Color(1.85, 0.30, 0.32, 1.0)            # 敌方子弹 / BOSS 核心
const RED_SOFT := Color(1.15, 0.24, 0.28, 1.0)       # 预警 / 受伤闪屏
const RED_DIM := Color(0.58, 0.14, 0.16, 1.0)

# —— 功能色（极少用） ——
const MINT := Color(0.35, 1.05, 0.65, 1.0)           # 回血 / 加命
const WHITE := Color(1.20, 1.28, 1.35, 1.0)          # 纯白高光 / 顿帧闪白
const SHADOW := Color(0.0, 0.012, 0.024, 1.0)        # 文字描边 / 底衬


static func alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)


static func scale(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, c.a)


static func mix(a: Color, b: Color, t: float) -> Color:
	return a.lerp(b, t)


## 普通敌人色：霓虹品红色阶（V7）。同种敌人固定一档，靠**亮度**而非色相区分；
## 描边允许轻微 HDR（1.1–1.4），填充由 model_art.gd 压到 0.22× 保持暗面。
static func enemy_shade(index: int) -> Color:
	# V7.1: shifted from magenta (R>B) to violet-magenta (B>=R) so the RED
	# bullet tier remains the only warm, high-saturation signal on screen.
	var shades := [
		Color(1.05, 0.18, 0.95),   # 基准霓虹紫品红
		Color(0.88, 0.15, 0.82),   # 更深一档
		Color(1.18, 0.24, 1.05),   # 稍亮一档
		Color(0.76, 0.13, 0.72),   # 暗层
		Color(1.30, 0.32, 1.15),   # 亮层（接近 HDR 上限）
		Color(0.98, 0.17, 0.90),   # 中性
		Color(0.66, 0.11, 0.64),   # 最暗
		Color(1.42, 0.40, 1.25),   # 精英（偏紫，允许 bloom）
		Color(0.98, 0.17, 0.90),   # 预留
		Color(1.45, 0.22, 0.62),   # 危险偏红（bomber，保留"会炸"的辨识）
	]
	return shades[index % shades.size()]
