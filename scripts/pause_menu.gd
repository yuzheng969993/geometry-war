extends CanvasLayer

# 暂停菜单：ESC 呼出，可继续 / 静音 / 退出。
# 使用 PROCESS_MODE_ALWAYS，暂停时仍能接收输入。

signal resumed
signal quit_requested
signal toggle_skill(id: String)

var muted := false
var title: Label
var hint: Label
var loadout: Label
var rows: Array = []


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.01, 0.03, 0.80)
	dim.size = Vector2(1280, 720)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	title = Label.new()
	title.text = "PAUSED"
	title.position = Vector2(0, 150)
	title.size = Vector2(1280, 80)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", Color(0.6, 2.2, 2.6))
	title.add_theme_color_override("font_outline_color", Color(0.0, 0.03, 0.06, 1.0))
	title.add_theme_constant_override("outline_size", 7)
	add_child(title)

	hint = Label.new()
	hint.position = Vector2(0, 240)
	hint.size = Vector2(1280, 120)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 22)
	hint.add_theme_color_override("font_color", Color(0.75, 1.6, 1.9))
	add_child(hint)
	_refresh_hint()

	loadout = Label.new()
	loadout.position = Vector2(360, 300)
	loadout.size = Vector2(600, 300)
	loadout.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	loadout.add_theme_font_size_override("font_size", 17)
	loadout.add_theme_color_override("font_color", Color(0.8, 1.5, 1.9))
	add_child(loadout)

	var foot := Label.new()
	foot.text = "ESC  RESUME    ·    1-8  EQUIP / RESERVE    ·    M  MUTE    ·    Q  QUIT"
	foot.position = Vector2(0, 588)
	foot.size = Vector2(1280, 28)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_theme_font_size_override("font_size", 16)
	foot.add_theme_color_override("font_color", Color(0.4, 1.0, 1.2, 0.85))
	add_child(foot)


func _refresh_hint() -> void:
	hint.text = "AUDIO:  " + ("MUTED" if muted else "ON")


func set_loadout(entries: Array, cap: int, used: int) -> void:
	rows = entries
	var nl := String.chr(10)
	loadout.text = "LOADOUT  %d / %d%s" % [used, cap, nl]
	for i in rows.size():
		var r: Dictionary = rows[i]
		var mark := "[ACTIVE ]" if bool(r["active"]) else "[RESERVE]"
		loadout.text += "%d  %-14s Lv%d  %s%s" % [i + 1, str(r["title"]), int(r["lvl"]), mark, nl]


func open() -> void:
	visible = true
	_refresh_hint()


func close() -> void:
	visible = false


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode >= KEY_1 and event.keycode <= KEY_8:
		var idx: int = event.keycode - KEY_1
		if idx < rows.size():
			toggle_skill.emit(str(rows[idx]["id"]))
		return
	match event.keycode:
		KEY_ESCAPE:
			resumed.emit()
		KEY_M:
			muted = not muted
			AudioServer.set_bus_mute(0, muted)
			_refresh_hint()
		KEY_Q:
			quit_requested.emit()
