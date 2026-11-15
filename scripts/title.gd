extends CanvasLayer

# 标题界面：显示游戏名与最高分，按空格开始。
# 只在没有调试参数时出现，保证 --autoplay / --perf 等自动化流程不受影响。
#
# 视觉全部用 draw_* / 生成纹理 / modulate 完成，不依赖任何图片素材：
# - 一层缓慢漂移的几何点阵（单个 Node2D，20 个低 alpha 点，每帧只更新坐标）；
# - Atmosphere：极淡的水平扫描线 + 缓慢下移的扫描带 + 四边渐晕 + 1px 取景框；
# - 标题为暖白 Bahnschrift 大字（4px 字距）+ 细 cyan 分隔线；
# - 最高分 / 最高波次为 caption + amber mono 数值的双列结构；
# - 提示文字用较慢的呼吸（周期约 4.2s），不再急促闪烁。
#
# 颜色全部取自 Palette（Quiet Neon）：标题暖白、最高分 amber、提示蓝灰。

signal started

const SAVE_PATH := "user://geometry_war.cfg"
const SCREEN := Vector2(720, 1280)
const KEY_ART := "res://assets/art/bg/bg_title_key.png"

var best := 0
var best_wave := 0
var perks_text := ""
var prompt: Label
var title_label: Label
var t := 0.0

var _title_font: FontVariation
var _prompt_holder: Control
var _eyebrow: Label
var _sub: Label
var _perk_label: Label
var _hint: Label
var _runs_cap: Label
var _lang_hint: Label
var _stat_caps: Array[Label] = []


func setup(best_score: int, wave_no := 0, perks := "") -> void:
	best = best_score
	best_wave = wave_no
	perks_text = perks


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	Loc.changed.connect(_refresh_lang)

	# 标题专用字距：UITheme 只缓存 1/2px 两档，这里按 V4 规格单独做 4px。
	_title_font = FontVariation.new()
	_title_font.base_font = UITheme.sans()
	_title_font.spacing_glyph = 4

	# CYBERPUNK ART V1：标题主视觉垫底（生图，上中三分之一刻意留空给文字）。
	# 缺失时不报错，直接退回纯程序化标题页。
	var key_art := _make_key_art()
	if key_art != null:
		add_child(key_art)

	var dim := ColorRect.new()
	# 主视觉已在下面垫了一层，暗幕降到 0.46：够压住霓虹、又不把图糊死。
	var dim_a := 0.46 if key_art != null else 0.82
	dim.color = Palette.alpha(Palette.mix(Palette.VOID, Palette.BG, 0.5), dim_a)
	dim.size = SCREEN
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	# 背景几何徽记 + 点阵画在暗幕之上、文字之下；扫描线/渐晕再压一层，最后是四角括号。
	add_child(TitleGlyph.new())
	add_child(DotField.new())
	add_child(Atmosphere.new())
	add_child(CornerFrame.new())

	_eyebrow = Label.new()
	_eyebrow.text = Loc.t("title_eyebrow")
	_eyebrow.position = Vector2(0, 112)
	_eyebrow.size = Vector2(720, 18)
	_eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label(_eyebrow, 10, Palette.alpha(Palette.TEXT_DIM, 0.92))
	add_child(_eyebrow)

	title_label = Label.new()
	title_label.text = "GEOMETRY WAR"
	title_label.position = Vector2(0, 140)
	title_label.size = Vector2(720, 92)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply(title_label, _title_font, 68,
			Palette.mix(Palette.TEXT, Palette.AMBER_SOFT, 0.12), 4)
	add_child(title_label)

	add_child(TitleRule.new())

	_sub = Label.new()
	_sub.text = Loc.t("title_tagline")
	_sub.position = Vector2(0, 256)
	_sub.size = Vector2(720, 24)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_label(_sub, 12, Palette.TEXT_DIM)
	add_child(_sub)

	# 双列 caption + value：BEST SCORE / BEST WAVE。
	# 竖版布局：tagline（256..280）之下并排两列，y=330 起，中缝分隔线。
	_add_stat(240.0, 330.0, Loc.t("best_score"), "%06d" % best)
	_add_stat(480.0, 330.0, Loc.t("best_wave"), "%02d" % best_wave)

	var sep := ColorRect.new()
	sep.color = Palette.alpha(Palette.LINE, 0.80)
	sep.position = Vector2(359, 330)
	sep.size = Vector2(1, 54)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sep)

	if perks_text != "":
		_perk_label = Label.new()
		_perk_label.text = Loc.t("meta_prefix") + "  ·  " + perks_text
		_perk_label.position = Vector2(0, 410)
		_perk_label.size = Vector2(720, 22)
		_perk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UITheme.apply_label(_perk_label, 11, Palette.alpha(Palette.AMBER_SOFT, 0.82))
		add_child(_perk_label)

	# 呼吸提示：整组（文字 + 细线）一起以约 4.2s 周期缓慢起伏。
	_prompt_holder = Control.new()
	_prompt_holder.position = Vector2(0, 560)
	_prompt_holder.size = Vector2(720, 48)
	_prompt_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_prompt_holder)

	prompt = Label.new()
	prompt.text = Loc.t("press_start")
	prompt.position = Vector2(0, 0)
	prompt.size = Vector2(720, 38)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_label(prompt, 20, Palette.HUD_CYAN, 3)
	_prompt_holder.add_child(prompt)

	var prompt_rule := ColorRect.new()
	prompt_rule.color = Palette.alpha(Palette.CYAN_SOFT, 0.30)
	prompt_rule.position = Vector2(240, 40)
	prompt_rule.size = Vector2(240, 1)
	prompt_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_holder.add_child(prompt_rule)

	_hint = Label.new()
	_hint.text = Loc.t("title_hint")
	_hint.position = Vector2(0, 1146)
	_hint.size = Vector2(720, 20)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label(_hint, 11, Palette.alpha(Palette.TEXT_DIM, 0.88))
	add_child(_hint)

	_lang_hint = Label.new()
	_lang_hint.text = Loc.t("lang_hint")
	_lang_hint.position = Vector2(0, 1172)
	_lang_hint.size = Vector2(720, 18)
	_lang_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label(_lang_hint, 10, Palette.alpha(Palette.CYAN_FAINT, 0.95))
	add_child(_lang_hint)

	_add_runs()


func _add_stat(cx: float, y: float, caption: String, value: String) -> void:
	var cap := Label.new()
	cap.text = caption
	cap.position = Vector2(cx - 110.0, y)
	cap.size = Vector2(220, 14)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label(cap, 10, Palette.alpha(Palette.TEXT_DIM, 0.95))
	_stat_caps.append(cap)
	add_child(cap)

	var val := Label.new()
	val.text = value
	val.position = Vector2(cx - 110.0, y + 16.0)
	val.size = Vector2(220, 38)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_data(val, 32, Palette.AMBER_SOFT, 2)
	add_child(val)


func _add_runs() -> void:
	_runs_cap = Label.new()
	_runs_cap.text = Loc.t("runs")
	_runs_cap.position = Vector2(480, 1204)
	_runs_cap.size = Vector2(90, 18)
	_runs_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_runs_cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_label(_runs_cap, 10, Palette.alpha(Palette.TEXT_DIM, 0.82))
	add_child(_runs_cap)

	var runs_val := Label.new()
	runs_val.text = "%d" % _load_runs()
	runs_val.position = Vector2(580, 1204)
	runs_val.size = Vector2(70, 18)
	runs_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	runs_val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_data(runs_val, 12, Palette.alpha(Palette.TEXT_DIM, 0.95))
	add_child(runs_val)


func _load_runs() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return 0
	return int(cfg.get_value("progress", "runs", 0))


func _refresh_lang() -> void:
	if _eyebrow == null:
		return
	_eyebrow.text = Loc.t("title_eyebrow")
	_sub.text = Loc.t("title_tagline")
	_hint.text = Loc.t("title_hint")
	_lang_hint.text = Loc.t("lang_hint")
	_runs_cap.text = Loc.t("runs")
	prompt.text = Loc.t("press_start")
	if _stat_caps.size() >= 2:
		_stat_caps[0].text = Loc.t("best_score")
		_stat_caps[1].text = Loc.t("best_wave")
	if _perk_label != null:
		_perk_label.text = Loc.t("meta_prefix") + "  ·  " + perks_text


func _process(delta: float) -> void:
	t += delta
	if _prompt_holder != null:
		# 更慢、更柔的呼吸：alpha 0.48 ~ 1.0，周期约 4.2s。
		_prompt_holder.modulate.a = 0.74 + 0.26 * sin(t * 1.5)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_L:
			Loc.toggle()
			return
		if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			TransitionFx.play(get_parent(), "scan", 0.26, 0.02, 0.28)
			visible = false
			started.emit()
			queue_free()


# ---------------------------------------------------------------- 标题几何徽记

class TitleGlyph extends Node2D:
	# 极淡的同心六边形 + 刻度环，给纯黑标题页一点"场"的纵深。
	# 只画 3 圈 + 12 条刻度，每帧 30Hz 重绘，成本可忽略。
	var t := 0.0
	var tick := 0

	func _process(delta: float) -> void:
		t += delta
		tick += 1
		if tick % 2 == 0:
			queue_redraw()

	func _draw() -> void:
		var c := Vector2(360.0, 580.0)
		var col := Palette.CYAN_FAINT
		for ring in 3:
			var r := 236.0 + float(ring) * 46.0
			var a := 0.075 - float(ring) * 0.015
			var pts := PackedVector2Array()
			var spin := t * (0.035 if ring % 2 == 0 else -0.028)
			for i in 6:
				var ang := spin + TAU * float(i) / 6.0
				pts.append(c + Vector2(cos(ang), sin(ang)) * r)
			pts.append(pts[0])
			draw_polyline(pts, Palette.alpha(col, a), 1.0, true)
		# 刻度：外环 12 条短线
		for i in 12:
			var ang := -t * 0.05 + TAU * float(i) / 12.0
			var d := Vector2(cos(ang), sin(ang))
			draw_line(c + d * 350.0, c + d * 362.0,
					Palette.alpha(col, 0.060), 1.0, true)


# ---------------------------------------------------------------- 标题分隔线

class TitleRule extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		position = Vector2.ZERO
		size = Vector2(720, 1280)

	func _draw() -> void:
		var y := 248.0
		var c := Palette.alpha(Palette.CYAN_SOFT, 0.48)
		draw_line(Vector2(316, y), Vector2(358, y), c, 1.0, true)
		draw_line(Vector2(374, y), Vector2(416, y), c, 1.0, true)
		var d := 3.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(360, y - d), Vector2(360 + d, y),
			Vector2(360, y + d), Vector2(360 - d, y),
		]), Palette.alpha(Palette.CYAN_SOFT, 0.70))


# ---------------------------------------------------------------- 背景点阵

class DotField extends Node2D:
	const COUNT := 20
	const LINK_DIST := 132.0

	var pts: PackedVector2Array = PackedVector2Array()
	var vels: PackedVector2Array = PackedVector2Array()
	var kinds: PackedInt32Array = PackedInt32Array()
	var phases: PackedFloat32Array = PackedFloat32Array()

	func _ready() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 9917
		for i in COUNT:
			pts.append(Vector2(rng.randf_range(0, 720), rng.randf_range(0, 1280)))
			var a := rng.randf_range(0.0, TAU)
			var sp := rng.randf_range(3.0, 10.0)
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
		# 极淡的星网连线：只按距离筛选，不创建额外节点。
		for i in pts.size():
			for j in range(i + 1, pts.size()):
				if pts[i].distance_squared_to(pts[j]) < LINK_DIST * LINK_DIST:
					draw_line(pts[i], pts[j],
							Palette.alpha(Palette.CYAN_FAINT, 0.022), 1.0, true)

		for i in pts.size():
			var p := pts[i]
			# 点阵只做低 alpha 的 cyan 星尘，退到标题之后。
			var a := 0.028 + 0.028 * (0.5 + 0.5 * sin(p.x * 0.011 + phases[i]))
			var c := Palette.alpha(Palette.CYAN_FAINT, a * 0.65 if kinds[i] == 2 else a)
			match kinds[i]:
				0:
					draw_circle(p, 2.2, c)
				1:
					draw_arc(p, 4.0, 0.0, TAU, 14, c, 1.0, true)
				_:
					var rot := p.x * 0.012 + phases[i]
					var s := 4.0
					var poly := PackedVector2Array([
						p + Vector2(cos(rot), sin(rot)) * s,
						p + Vector2(cos(rot + PI * 0.5), sin(rot + PI * 0.5)) * s,
						p + Vector2(cos(rot + PI), sin(rot + PI)) * s,
						p + Vector2(cos(rot + PI * 1.5), sin(rot + PI * 1.5)) * s,
					])
					draw_polyline(poly + PackedVector2Array([poly[0]]), c, 1.0, true)


# ---------------------------------------------------------------- 氛围层

class Atmosphere extends Control:
	const W := 720.0
	const H := 1280.0
	const SWEEP_SPEED := 26.0
	const SWEEP_H := 96.0

	var t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		position = Vector2.ZERO
		size = Vector2(W, H)
		_add_vignette(true)
		_add_vignette(false)

	func _add_vignette(horizontal: bool) -> void:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.17, 0.83, 1.0])
		g.colors = PackedColorArray([
			Palette.alpha(Palette.VOID, 0.42), Palette.alpha(Palette.VOID, 0.0),
			Palette.alpha(Palette.VOID, 0.0), Palette.alpha(Palette.VOID, 0.42),
		])
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.width = 64
		gt.height = 64
		gt.fill_from = Vector2.ZERO
		gt.fill_to = Vector2(1.0, 0.0) if horizontal else Vector2(0.0, 1.0)
		var tex := TextureRect.new()
		tex.texture = gt
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_SCALE
		tex.position = Vector2.ZERO
		tex.size = Vector2(W, H)
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tex)

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		# 水平扫描线：4px 一条，极低 alpha，只提供一点 CRT/面板质感。
		var scan := Palette.alpha(Palette.CYAN_FAINT, 0.016)
		var y := 2.0
		while y < H:
			draw_rect(Rect2(0.0, y, W, 1.0), scan)
			y += 4.0

		# 缓慢下移的扫描带：软边、峰值 alpha 约 0.028。
		var band_y := fposmod(t * SWEEP_SPEED, H + SWEEP_H * 2.0) - SWEEP_H
		var steps := int(SWEEP_H)
		for i in steps:
			var ly := band_y + float(i)
			if ly < 0.0 or ly >= H:
				continue
			var k := 1.0 - absf(float(i) - SWEEP_H * 0.5) / (SWEEP_H * 0.5)
			draw_rect(Rect2(0.0, ly, W, 1.0),
					Palette.alpha(Palette.CYAN_FAINT, 0.028 * k * k))

		# 1px 取景框：与四角括号一起构成画面边界。
		var frame := Palette.alpha(Palette.LINE, 0.45)
		draw_line(Vector2(24, 24), Vector2(1256, 24), frame, 1.0, true)
		draw_line(Vector2(24, 696), Vector2(1256, 696), frame, 1.0, true)
		draw_line(Vector2(24, 24), Vector2(24, 696), frame, 1.0, true)
		draw_line(Vector2(1256, 24), Vector2(1256, 696), frame, 1.0, true)


# ---------------------------------------------------------------- 屏幕四角括号

class CornerFrame extends Control:
	const LEN := 40.0
	const INSET := 24.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		position = Vector2.ZERO
		size = Vector2(720, 1280)

	func _draw() -> void:
		var c := Palette.alpha(Palette.CYAN_FAINT, 0.50)
		var w := 1.0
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


## CYBERPUNK ART V1 主视觉。走 raw PNG 解码（assets/art/ 没有 .import sidecar，
## 走导入器的话导出包里会静默丢图）。文件缺失返回 null，标题页退回纯程序化。
func _make_key_art() -> TextureRect:
	var bytes := FileAccess.get_file_as_bytes(KEY_ART)
	if bytes.is_empty():
		return null
	var img := Image.new()
	if img.load_png_from_buffer(bytes) != OK:
		return null
	var tex: Texture2D = ImageTexture.create_from_image(img)
	var rect := TextureRect.new()
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rect.position = Vector2.ZERO
	rect.size = SCREEN
	rect.modulate = Color(1.0, 1.0, 1.0, 0.88)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 轻微下沉 + 放大，避免图的上缘在标题区形成硬边
	rect.pivot_offset = SCREEN * 0.5
	rect.scale = Vector2(1.06, 1.06)
	return rect
