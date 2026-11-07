extends CanvasLayer

# 波次之间的「三选一 / 四选一」强化卡面。
# 显示时由 game.gd 暂停场景树；本节点 process_mode = ALWAYS 所以仍能接收输入。
#
# 布局要点：
# - 3 张：卡宽 320 / 间距 40，总宽 1040，左右各 120。
# - 4 张：卡宽 292 / 间距 20，总宽 1228，左右各 26。
# - 不整体缩放卡片；内部元素按卡片宽度自适应，所有字号 >= 15。
# - 悬停反馈：mouse_entered 立刻上浮 + 换亮边框，mouse_exited 立刻复位；
#   另用 _process 按鼠标位置做状态对齐（含 6px 迟滞），防止上浮后底边
#   离开鼠标造成 enter/exit 抖动。全程只换已有 StyleBox，无 Tween、无重建。

signal chosen(id: String)
signal reroll_requested

const CARD_Y := 214.0
const CARD_H := 292.0
const HOVER_LIFT := 6.0
const GOLD := Color(2.05, 1.62, 0.48, 0.95)
const GOLD_HOT := Color(2.7, 2.25, 0.85, 1.0)
const GOLD_TEXT := Color(1.0, 0.82, 0.35)

var cards: Array = []
var reroll_left := 0
var buttons: Array[Button] = []
var title: Label
var hint: Label
var _mouse_pos := Vector2(-9999, -9999)
var _mouse_seen := false
var auto_after := 0.0
var auto_left := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	visible = false
	_build()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.01, 0.03, 0.82)
	dim.size = Vector2(1280, 720)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	title = Label.new()
	title.position = Vector2(0, 118)
	title.size = Vector2(1280, 64)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.text = "WAVE CLEARED — CHOOSE AN UPGRADE"
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", Color(0.6, 2.2, 2.6))
	title.add_theme_color_override("font_outline_color", Color(0.0, 0.03, 0.06, 1.0))
	title.add_theme_constant_override("outline_size", 6)
	add_child(title)

	hint = Label.new()
	hint.position = Vector2(0, 640)
	hint.size = Vector2(1280, 30)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.text = "CLICK A CARD   /   PRESS  1   2   3"
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color(0.4, 1.05, 1.3, 0.9))
	add_child(hint)


func show_cards(list: Array, title_text := "WAVE CLEARED — CHOOSE AN UPGRADE",
		rerolls := 0, auto_seconds := 0.0) -> void:
	title.text = title_text
	reroll_left = rerolls
	auto_after = auto_seconds
	auto_left = auto_seconds
	cards = list
	for b in buttons:
		if is_instance_valid(b):
			remove_child(b)
			b.queue_free()
	buttons.clear()
	# 面板隐藏期间不追踪鼠标，重新显示时改回用 viewport 的真实位置
	_mouse_seen = false

	var n := list.size()
	# 不做整体缩放：4 张时改用 292 宽 + 20 间距，内部布局自适应。
	var w := 320.0 if n <= 3 else 292.0
	var gap := 40.0 if n <= 3 else 20.0
	var total := n * w + maxf(n - 1, 0) * gap
	# 兜底：现有流程只会给 3/4 张；若外部传入更多，按 1228 总宽等比压窄
	if total > 1228.0 and n > 1:
		w = (1228.0 - (n - 1) * gap) / float(n)
		total = 1228.0
	var x0 := (1280.0 - total) * 0.5
	var keys: Array[String] = []
	for i in n:
		keys.append(str(i + 1))
	hint.text = "CLICK A CARD   /   PRESS  " + "  ".join(keys)
	if reroll_left > 0:
		hint.text += "      ·      [R]  REROLL  %d" % reroll_left
	for i in n:
		var data: Dictionary = list[i]
		var b := _make_card(data, i, w)
		b.position = Vector2(x0 + i * (w + gap), CARD_Y)
		b.set_meta("base_y", CARD_Y)
		add_child(b)
		buttons.append(b)
	visible = true


# ---------------------------------------------------------------- 卡面

func _make_card(data: Dictionary, idx: int, w: float) -> Button:
	var accent: Color = data["color"]
	# 强调色是 HDR 色（通道可到 2.6）。直接 clamp 到 1.0 会把洋红/品红压成纯白，
	# 所以按最大通道等比缩放到 1.0 以内：保住色相，又不会在 18×8 小色块上过曝。
	var pip_col := _ldr(accent)
	var pad := 20.0 if w >= 320.0 else 18.0
	var content_w := w - pad * 2.0

	var lvl_now := maxi(int(data.get("level", 0)), 0)
	var max_lvl := maxi(int(data.get("max", 3)), 1)
	lvl_now = mini(lvl_now, max_lvl)
	# 「选完即满级」或已经满级：金色描边 + MAX 角标。
	var is_meta := str(data.get("kind", "")) == "meta"
	# META 卡是一次性开局加成，不属于"升级到满级"，不显示 MAX 角标
	var maxed := (lvl_now >= max_lvl - 1) and not is_meta and str(data.get("kind", "")) != "proto"
	var reaches_max := lvl_now + 1 >= max_lvl
	var can_light := lvl_now < max_lvl

	var cold_border := GOLD if maxed else Color(accent.r, accent.g, accent.b, 0.88)
	var hot_border := GOLD_HOT if maxed else Color(
			minf(accent.r * 1.12 + 0.22, 2.8),
			minf(accent.g * 1.12 + 0.22, 2.8),
			minf(accent.b * 1.12 + 0.22, 2.8), 1.0)
	var cold_bg := Color(0.055, 0.040, 0.018, 0.97) if maxed else Color(0.015, 0.035, 0.060, 0.96)
	var hot_bg := Color(0.105, 0.080, 0.030, 1.0) if maxed else Color(0.030, 0.075, 0.120, 1.0)

	var b := Button.new()
	b.size = Vector2(w, CARD_H)
	b.custom_minimum_size = Vector2(w, CARD_H)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var cold := _card_style(cold_bg, cold_border, 2)
	var hot := _card_style(hot_bg, hot_border, 3)
	b.add_theme_stylebox_override("normal", cold)
	b.add_theme_stylebox_override("hover", hot)
	b.add_theme_stylebox_override("pressed", hot)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.set_meta("style_cold", cold)
	b.set_meta("style_hot", hot)
	b.mouse_entered.connect(_on_card_hover.bind(b, true))
	b.mouse_exited.connect(_on_card_hover.bind(b, false))
	# 顶部强调线
	var edge := ColorRect.new()
	edge.color = Color(GOLD.r, GOLD.g, GOLD.b, 0.45) if maxed else Color(accent.r, accent.g, accent.b, 0.55)
	edge.position = Vector2(pad, 13)
	edge.size = Vector2(content_w, 2)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(edge)

	# 标题（MAX 卡给右上角角标留位置）
	var title_w := content_w - (58.0 if maxed else 0.0)
	var t := Label.new()
	t.text = str(data["title"])
	t.position = Vector2(pad, 22)
	t.size = Vector2(title_w, 32)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_theme_font_size_override("font_size", 23)
	t.add_theme_color_override("font_color", accent if not maxed else GOLD_TEXT)
	t.add_theme_color_override("font_outline_color", Color(0.0, 0.02, 0.04, 1.0))
	t.add_theme_constant_override("outline_size", 4)
	b.add_child(t)

	if maxed:
		var badge := _make_pill("MAX", Vector2(50, 24), 15, GOLD_TEXT,
				Color(1.9, 1.45, 0.45, 0.95), Color(0.10, 0.072, 0.012, 0.96))
		badge.position = Vector2(w - pad - 50.0, 22)
		b.add_child(badge)

	var divider := ColorRect.new()
	divider.color = Color(cold_border.r, cold_border.g, cold_border.b, 0.30)
	divider.position = Vector2(pad, 60)
	divider.size = Vector2(content_w, 1)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(divider)

	# 描述（允许 4 行：技能卡自带换行 + 窄卡自动折行）
	var d := Label.new()
	d.text = str(data["desc"])
	d.position = Vector2(pad, 70)
	d.size = Vector2(content_w, 92)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.add_theme_font_size_override("font_size", 17)
	d.add_theme_constant_override("line_spacing", 2)
	d.add_theme_color_override("font_color", Color(0.76, 0.85, 0.92))
	b.add_child(d)

	# 类型标签
	var kind := str(data.get("kind", ""))
	var tag_text := "STAT"
	var tag_col := Color(0.50, 0.84, 1.0)
	if kind == "meta":
		tag_text = "META"
		tag_col = Color(0.90, 0.58, 1.0)
	elif kind == "proto":
		tag_text = "PROTOCOL"
		tag_col = Color(1.0, 0.78, 0.36)
	elif kind == "skill":
		tag_text = "SKILL"
		tag_col = Color(0.52, 1.0, 0.72)
	var tag := _make_pill(tag_text, Vector2(64, 24), 15, tag_col,
			Color(tag_col.r, tag_col.g, tag_col.b, 0.55),
			Color(tag_col.r * 0.10, tag_col.g * 0.10, tag_col.b * 0.10, 0.92))
	tag.position = Vector2(pad, 170)
	b.add_child(tag)

	# 等级文字
	var lv := Label.new()
	if kind == "proto":
		lv.text = "THIS WAVE"
	elif is_meta:
		lv.text = "START BONUS"
	elif lvl_now >= max_lvl:
		lv.text = "Lv %d  ·  MAX" % lvl_now
	elif reaches_max:
		lv.text = "Lv %d  →  MAX" % lvl_now
	else:
		lv.text = "Lv %d  →  %d" % [lvl_now, lvl_now + 1]
	lv.position = Vector2(pad + 72.0, 170)
	lv.size = Vector2(content_w - 72.0, 24)
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lv.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lv.add_theme_font_size_override("font_size", 15)
	lv.add_theme_color_override("font_color",
			GOLD_TEXT if reaches_max else Color(0.55, 0.72, 0.82))
	b.add_child(lv)

	# 等级格：已点亮 / 本次将点亮（描边高亮）/ 未点亮
	for i in max_lvl:
		var pip := Panel.new()
		pip.position = Vector2(pad + i * 22.0, 212)
		pip.size = Vector2(18, 8)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(3)
		if i < lvl_now:
			sb.bg_color = Color(pip_col.r, pip_col.g, pip_col.b, 0.95)
		elif i == lvl_now and can_light:
			# 本次会点亮的那一格：加高 + 亮描边 + 同色微光，和已点亮/未点亮都区分开
			pip.position.y -= 1.0
			pip.size = Vector2(20, 10)
			sb.bg_color = Color(pip_col.r * 0.35, pip_col.g * 0.35, pip_col.b * 0.35, 0.95)
			sb.border_color = Color(1.6, 1.8, 2.0, 1.0)
			sb.set_border_width_all(2)
			sb.shadow_color = Color(pip_col.r, pip_col.g, pip_col.b, 0.7)
			sb.shadow_size = 4
		else:
			sb.bg_color = Color(0.13, 0.20, 0.28, 0.85)
		pip.add_theme_stylebox_override("panel", sb)
		b.add_child(pip)

	# 序号键帽
	var key := _make_pill(str(idx + 1), Vector2(32, 32), 17, pip_col,
			_ldr(Color(accent.r, accent.g, accent.b, 0.75)), Color(0.02, 0.04, 0.07, 0.95))
	key.position = Vector2(w - pad - 32.0, CARD_H - pad - 32.0)
	b.add_child(key)

	b.pressed.connect(_choose.bind(str(data["id"])))
	return b


func _ldr(c: Color) -> Color:
	var m := maxf(maxf(c.r, c.g), maxf(c.b, 1.0))
	return Color(c.r / m, c.g / m, c.b / m, c.a)


func _card_style(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_border_width_all(width)
	sb.border_color = border
	sb.set_corner_radius_all(12)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 7
	return sb


func _make_pill(text: String, sz: Vector2, font_size: int, fg: Color,
		border: Color, bg: Color) -> Panel:
	var p := Panel.new()
	p.size = sz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	p.add_theme_stylebox_override("panel", sb)

	var l := Label.new()
	l.text = text
	l.position = Vector2.ZERO
	l.size = sz
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", fg)
	l.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	l.add_theme_constant_override("outline_size", 2)
	p.add_child(l)
	return p


func _on_card_hover(b: Button, entered: bool) -> void:
	if not is_instance_valid(b):
		return
	if entered:
		_apply_hover(b, true)
		return
	# 上浮后卡片底边已离开鼠标，此时 exit 不算真离开：只有鼠标同时离开
	# 「未上浮矩形」才复位；否则交给 _process 在真正移出时收起。
	var base_y := float(b.get_meta("base_y", CARD_Y))
	var settled := Rect2(b.position.x, base_y, b.size.x, b.size.y)
	var mp := _mouse_pos if _mouse_seen else get_viewport().get_mouse_position()
	if not settled.has_point(mp):
		_apply_hover(b, false)


func _apply_hover(b: Button, on: bool) -> void:
	if bool(b.get_meta("hovered", false)) == on:
		return
	b.set_meta("hovered", on)
	b.position.y = float(b.get_meta("base_y", CARD_Y)) - (HOVER_LIFT if on else 0.0)
	var cold: StyleBoxFlat = b.get_meta("style_cold")
	var hot: StyleBoxFlat = b.get_meta("style_hot")
	if cold != null and hot != null:
		b.add_theme_stylebox_override("normal", hot if on else cold)


func _process(_delta: float) -> void:
	if not visible:
		return
	# 协议卡有倒计时：超时自动选第一张（避免玩家离开时卡死）
	if auto_after > 0.0 and not buttons.is_empty():
		auto_left -= _delta
		if auto_left <= 0.0:
			auto_after = 0.0
			_choose(str(cards[0]["id"]))
			return
		if hint != null:
			hint.text = "%s      ·      AUTO  %ds" % [hint.text.split("      ·      AUTO")[0], ceili(auto_left)]
	# 悬停态由鼠标位置对齐：上浮后卡片底边离开鼠标时，用未上浮矩形做迟滞，
	# 只有鼠标真正移出两张矩形才收起。只在状态变化时改样式，不是每帧重建。
	var mp := _mouse_pos if _mouse_seen else get_viewport().get_mouse_position()
	for b in buttons:
		if not is_instance_valid(b):
			continue
		var was := bool(b.get_meta("hovered", false))
		var lifted := Rect2(b.position, b.size)
		var settled := Rect2(b.position.x, float(b.get_meta("base_y", CARD_Y)),
				b.size.x, b.size.y)
		var want := lifted.has_point(mp) or (was and settled.has_point(mp))
		if want != was:
			_apply_hover(b, want)


# ---------------------------------------------------------------- 输入

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion:
		_mouse_pos = event.position
		_mouse_seen = true
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var idx := -1
		match event.keycode:
			KEY_1:
				idx = 0
			KEY_2:
				idx = 1
			KEY_3:
				idx = 2
			KEY_4:
				idx = 3
		if event.keycode == KEY_R and reroll_left > 0:
			reroll_left -= 1
			reroll_requested.emit()
			return
		if idx >= 0 and idx < cards.size():
			_choose(str(cards[idx]["id"]))


func _choose(id: String) -> void:
	if not visible:
		return
	visible = false
	chosen.emit(id)
