extends Control
class_name SkillCdRing

# 技能冷却环形指示器（playtest #6）：
# 每个已装备技能一个 34px 圆环。冷却剩余量用描边弧表达：
#   就绪 = 满环实色 + 中心字亮
#   冷却中 = 弧形进度 + 中心字变暗，扇形缺口闭合时回到就绪态
# 排布在 skills_label 行内，等距横排。

var cd_ratio := 0.0        # 1 = 刚触发（全空），0 = 就绪（全环）
var label_text := ""       # 简称：光矛 / 新星...
var color := Color(1, 1, 1, 1)
var flash_t := 0.0         # 就绪瞬间的闪亮

const RING_R := 13.0
const WIDTH := 3.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(34, 34)


func set_state(lb: String, col: Color, ratio: float) -> void:
	label_text = lb
	color = col
	var was := cd_ratio
	cd_ratio = clampf(ratio, 0.0, 1.0)
	# 从冷却态进入就绪态的瞬间闪一下
	if was > 0.0 and cd_ratio <= 0.0:
		flash_t = 0.30
	queue_redraw()


func _process(delta: float) -> void:
	if flash_t > 0.0:
		flash_t -= delta
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var ready := cd_ratio <= 0.0
	var base := color
	if not ready:
		base = Palette.alpha(color, 0.35)
	# 外环：就绪时全环，冷却时按剩余比例画弧
	if ready:
		draw_arc(c, RING_R, 0.0, TAU, 40, base, WIDTH, true)
	else:
		# 底环（暗）
		draw_arc(c, RING_R, 0.0, TAU, 40,
				Palette.alpha(color, 0.14), WIDTH, true)
		# 进度弧：从顶部顺时针，剩余越少弧越短
		var end := -PI * 0.5 + TAU * (1.0 - cd_ratio)
		draw_arc(c, RING_R, -PI * 0.5, end, 24, base, WIDTH, true)
	# 就绪闪光
	if flash_t > 0.0:
		var k := flash_t / 0.30
		draw_arc(c, RING_R + 3.0, 0.0, TAU, 40,
				Palette.alpha(Palette.WHITE, 0.55 * k), 1.6, true)
	# 中心字：竖版单字（取简称首字）
	if label_text.length() > 0:
		var f := UITheme.sans_bold()
		var fs := 12
		var fc := color if ready else Palette.alpha(color, 0.45)
		var font := f
		var m := font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_CENTER,
				-1, fs)
		draw_string(font, Vector2(c.x - m.x * 0.5, c.y + m.y * 0.32),
				label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, fc)
