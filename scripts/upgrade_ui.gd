extends CanvasLayer

# 波次之间的「三选一」强化卡面。
# 显示时由 game.gd 暂停场景树；本节点 process_mode = ALWAYS 所以仍能接收输入。

signal chosen(id: String)

var cards: Array = []
var buttons: Array[Button] = []
var title: Label
var hint: Label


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
	title.position = Vector2(0, 128)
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
	hint.position = Vector2(0, 636)
	hint.size = Vector2(1280, 30)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.text = "CLICK A CARD   /   PRESS  1   2   3"
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color(0.4, 1.2, 1.5, 0.9))
	add_child(hint)


func show_cards(list: Array, title_text := "WAVE CLEARED — CHOOSE AN UPGRADE") -> void:
	title.text = title_text
	cards = list
	for b in buttons:
		b.queue_free()
	buttons.clear()

	var n := list.size()
	# 4 选 1 时整体缩放卡片，保证不超出 1280
	var k := 1.0 if n <= 3 else 0.85
	var w := 320.0 * k
	var gap := 40.0 if n <= 3 else 26.0
	var total := n * w + maxf(n - 1, 0) * gap
	var x0 := (1280.0 - total) * 0.5
	var keys: Array[String] = []
	for i in n:
		keys.append(str(i + 1))
	hint.text = "CLICK A CARD   /   PRESS  " + "  ".join(keys)
	for i in n:
		var data: Dictionary = list[i]
		var b := _make_card(data, i)
		b.scale = Vector2(k, k)
		b.position = Vector2(x0 + i * (w + gap), 238.0 + (1.0 - k) * 60.0)
		add_child(b)
		buttons.append(b)
	visible = true


func _make_card(data: Dictionary, idx: int) -> Button:
	var col: Color = data["color"]
	var b := Button.new()
	b.size = Vector2(320, 232)
	b.custom_minimum_size = Vector2(320, 232)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.015, 0.035, 0.060, 0.96)
	normal.set_border_width_all(2)
	normal.border_color = Color(col.r, col.g, col.b, 0.85)
	normal.set_corner_radius_all(12)
	b.add_theme_stylebox_override("normal", normal)

	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = Color(0.03, 0.075, 0.12, 1.0)
	hover.set_border_width_all(3)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	var t := Label.new()
	t.text = str(data["title"])
	t.position = Vector2(18, 20)
	t.size = Vector2(284, 34)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_theme_font_size_override("font_size", 23)
	t.add_theme_color_override("font_color", col)
	t.add_theme_color_override("font_outline_color", Color(0.0, 0.02, 0.04, 1.0))
	t.add_theme_constant_override("outline_size", 4)
	b.add_child(t)

	var d := Label.new()
	d.text = str(data["desc"])
	d.position = Vector2(18, 66)
	d.size = Vector2(284, 96)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.add_theme_font_size_override("font_size", 17)
	d.add_theme_color_override("font_color", Color(0.75, 0.85, 0.92))
	b.add_child(d)

	var is_skill := str(data.get("kind", "")) == "skill"
	var tag := Label.new()
	if str(data.get("kind", "")) == "meta":
		tag.text = "META"
	elif is_skill:
		tag.text = "SKILL"
	else:
		tag.text = "STAT"
	tag.position = Vector2(18, 152)
	tag.size = Vector2(120, 22)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_theme_font_size_override("font_size", 14)
	tag.add_theme_color_override("font_color",
			Color(0.6, 2.0, 1.2) if is_skill else Color(0.5, 1.0, 1.6))
	b.add_child(tag)

	# 等级格：已有点亮，未拥有为暗格
	var lvl_now := int(data.get("level", 0))
	var max_lvl := int(data.get("max", 3))
	for i in max_lvl:
		var pip := ColorRect.new()
		pip.size = Vector2(15, 6)
		pip.position = Vector2(18 + i * 19, 180)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if i < lvl_now:
			pip.color = Color(col.r, col.g, col.b, 0.95)
		elif i == lvl_now:
			pip.color = Color(col.r * 0.6, col.g * 0.6, col.b * 0.6, 0.85)
		else:
			pip.color = Color(0.16, 0.24, 0.32, 0.75)
		b.add_child(pip)

	var lv := Label.new()
	lv.text = "Lv %d  →  %d" % [int(data.get("level", 0)), int(data.get("level", 0)) + 1]
	lv.position = Vector2(140, 150)
	lv.size = Vector2(160, 22)
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lv.add_theme_font_size_override("font_size", 14)
	lv.add_theme_color_override("font_color", Color(0.45, 0.65, 0.75))
	b.add_child(lv)

	var key := Label.new()
	key.text = str(idx + 1)
	key.position = Vector2(276, 176)
	key.size = Vector2(28, 32)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key.add_theme_font_size_override("font_size", 22)
	key.add_theme_color_override("font_color", col)
	b.add_child(key)

	b.pressed.connect(_choose.bind(str(data["id"])))
	return b


func _input(event: InputEvent) -> void:
	if not visible:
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
		if idx >= 0 and idx < cards.size():
			_choose(str(cards[idx]["id"]))


func _choose(id: String) -> void:
	if not visible:
		return
	visible = false
	chosen.emit(id)
