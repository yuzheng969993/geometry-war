extends CanvasLayer

# 标题界面：显示游戏名与最高分，按空格开始。
# 只在没有调试参数时出现，保证 --autoplay / --perf 等自动化流程不受影响。
#
# 视觉全部用 draw_* / modulate 生成，不依赖任何图片素材：
# - 一层缓慢漂移的几何点阵（单个 Node2D，34 个点，每帧只更新坐标）；
# - 标题文字极轻微的呼吸发光（modulate 亮度，不改字号）；
# - 底部 RUNS 计数（来自 user://geometry_war.cfg 的 progress/runs）。

signal started

const SAVE_PATH := "user://geometry_war.cfg"
const SCREEN := Vector2(1280, 720)

var best := 0
var best_wave := 0
var perks_text := ""
var prompt: Label
var title_label: Label
var t := 0.0


func setup(best_score: int, wave_no := 0, perks := "") -> void:
	best = best_score
	best_wave = wave_no
	perks_text = perks


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.01, 0.03, 0.86)
	dim.size = SCREEN
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	# 背景点阵画在暗幕之上、文字之下
	add_child(DotField.new())
	add_child(CornerFrame.new())

	title_label = Label.new()
	title_label.text = "GEOMETRY WAR"
	title_label.position = Vector2(0, 176)
	title_label.size = Vector2(1280, 90)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 72)
	title_label.add_theme_color_override("font_color", Color(0.6, 2.3, 2.6))
	title_label.add_theme_color_override("font_outline_color", Color(0.0, 0.03, 0.06, 1.0))
	title_label.add_theme_constant_override("outline_size", 8)
	add_child(title_label)

	var sub := Label.new()
	sub.text = "NEON  ·  SURVIVE  ·  ESCALATE"
	sub.position = Vector2(0, 274)
	sub.size = Vector2(1280, 30)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", Color(0.5, 1.5, 1.9, 0.9))
	add_child(sub)

	var underline := ColorRect.new()
	underline.color = Color(0.35, 1.5, 1.7, 0.35)
	underline.position = Vector2(500, 316)
	underline.size = Vector2(280, 1)
	underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(underline)

	var best_label := Label.new()
	best_label.text = "BEST   %06d        BEST WAVE   %d" % [best, best_wave]
	best_label.position = Vector2(0, 352)
	best_label.size = Vector2(1280, 34)
	best_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	best_label.add_theme_font_size_override("font_size", 24)
	best_label.add_theme_color_override("font_color", Color(2.2, 1.8, 0.7))
	best_label.add_theme_color_override("font_outline_color", Color(0.0, 0.03, 0.06, 1.0))
	best_label.add_theme_constant_override("outline_size", 4)
	add_child(best_label)

	if perks_text != "":
		var perk_label := Label.new()
		perk_label.text = "META  ·  " + perks_text
		perk_label.position = Vector2(0, 396)
		perk_label.size = Vector2(1280, 28)
		perk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		perk_label.add_theme_font_size_override("font_size", 18)
		perk_label.add_theme_color_override("font_color", Color(0.92, 0.62, 1.0))
		add_child(perk_label)

	prompt = Label.new()
	prompt.text = "PRESS  SPACE  TO START"
	prompt.position = Vector2(0, 462)
	prompt.size = Vector2(1280, 40)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 26)
	prompt.add_theme_color_override("font_color", Color(1.0, 1.75, 2.05))
	prompt.add_theme_color_override("font_outline_color", Color(0.0, 0.03, 0.06, 1.0))
	prompt.add_theme_constant_override("outline_size", 5)
	add_child(prompt)

	var hint := Label.new()
	hint.text = "WASD / ARROWS  MOVE     ·     AUTO-FIRE     ·     WAVE CLEAR → CHOOSE UPGRADE"
	hint.position = Vector2(0, 588)
	hint.size = Vector2(1280, 26)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color(0.4, 1.1, 1.4, 0.8))
	add_child(hint)

	var runs_label := Label.new()
	runs_label.text = "RUNS   %d" % _load_runs()
	runs_label.position = Vector2(0, 650)
	runs_label.size = Vector2(1280, 26)
	runs_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	runs_label.add_theme_font_size_override("font_size", 17)
	runs_label.add_theme_color_override("font_color", Color(0.5, 0.75, 0.85, 0.75))
	add_child(runs_label)


func _load_runs() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return 0
	return int(cfg.get_value("progress", "runs", 0))


func _process(delta: float) -> void:
	t += delta
	if prompt != null:
		prompt.modulate.a = 0.55 + 0.45 * sin(t * 3.2)
	if title_label != null:
		# 亮度呼吸（0.94 ~ 1.06）：轻微越过 1.0，靠 HDR 泛光形成发光起伏
		var g := 1.0 + 0.06 * sin(t * 1.35)
		title_label.modulate = Color(g, g, g, 1.0)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			visible = false
			started.emit()
			queue_free()


# ---------------------------------------------------------------- 背景点阵

class DotField extends Node2D:
	const COUNT := 34
	const LINK_DIST := 150.0

	var pts: PackedVector2Array = PackedVector2Array()
	var vels: PackedVector2Array = PackedVector2Array()
	var kinds: PackedInt32Array = PackedInt32Array()
	var phases: PackedFloat32Array = PackedFloat32Array()

	func _ready() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 9917
		for i in COUNT:
			pts.append(Vector2(rng.randf_range(0, 1280), rng.randf_range(0, 720)))
			var a := rng.randf_range(0.0, TAU)
			var sp := rng.randf_range(4.0, 13.0)
			vels.append(Vector2(cos(a), sin(a)) * sp)
			kinds.append(i % 3)
			phases.append(rng.randf_range(0.0, TAU))

	func _process(delta: float) -> void:
		for i in pts.size():
			var p := pts[i] + vels[i] * delta
			if p.x < -20.0:
				p.x += 1320.0
			elif p.x > 1300.0:
				p.x -= 1320.0
			if p.y < -20.0:
				p.y += 760.0
			elif p.y > 740.0:
				p.y -= 760.0
			pts[i] = p
		queue_redraw()

	func _draw() -> void:
		# 淡淡的星网连线：只按距离筛选，不创建额外节点
		for i in pts.size():
			for j in range(i + 1, pts.size()):
				if pts[i].distance_squared_to(pts[j]) < LINK_DIST * LINK_DIST:
					draw_line(pts[i], pts[j], Color(0.22, 0.72, 0.88, 0.05), 1.0, true)

		for i in pts.size():
			var p := pts[i]
			var a := 0.10 + 0.10 * (0.5 + 0.5 * sin(p.x * 0.011 + phases[i]))
			var warm := kinds[i] == 2
			var c := Color(0.95, 0.45, 0.85, a * 0.85) if warm else Color(0.35, 0.95, 1.0, a)
			match kinds[i]:
				0:
					draw_circle(p, 2.4, c)
				1:
					draw_arc(p, 4.2, 0.0, TAU, 14, c, 1.0, true)
				_:
					var rot := p.x * 0.012 + phases[i]
					var s := 4.2
					var poly := PackedVector2Array([
						p + Vector2(cos(rot), sin(rot)) * s,
						p + Vector2(cos(rot + PI * 0.5), sin(rot + PI * 0.5)) * s,
						p + Vector2(cos(rot + PI), sin(rot + PI)) * s,
						p + Vector2(cos(rot + PI * 1.5), sin(rot + PI * 1.5)) * s,
					])
					draw_polyline(poly + PackedVector2Array([poly[0]]), c, 1.0, true)


# ---------------------------------------------------------------- 屏幕四角括号

class CornerFrame extends Control:
	const LEN := 40.0
	const INSET := 24.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		position = Vector2.ZERO
		size = Vector2(1280, 720)

	func _draw() -> void:
		var c := Color(0.25, 0.9, 1.0, 0.22)
		var w := 1.5
		var wd := size.x
		var ht := size.y
		# 左上
		draw_line(Vector2(INSET, INSET), Vector2(INSET + LEN, INSET), c, w, true)
		draw_line(Vector2(INSET, INSET), Vector2(INSET, INSET + LEN), c, w, true)
		# 右上
		draw_line(Vector2(wd - INSET - LEN, INSET), Vector2(wd - INSET, INSET), c, w, true)
		draw_line(Vector2(wd - INSET, INSET), Vector2(wd - INSET, INSET + LEN), c, w, true)
		# 左下
		draw_line(Vector2(INSET, ht - INSET - LEN), Vector2(INSET, ht - INSET), c, w, true)
		draw_line(Vector2(INSET, ht - INSET), Vector2(INSET + LEN, ht - INSET), c, w, true)
		# 右下
		draw_line(Vector2(wd - INSET - LEN, ht - INSET), Vector2(wd - INSET, ht - INSET), c, w, true)
		draw_line(Vector2(wd - INSET, ht - INSET - LEN), Vector2(wd - INSET, ht - INSET), c, w, true)
