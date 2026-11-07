extends CanvasLayer

# 暂停菜单：ESC 呼出，可继续 / 静音 / 退出 / 换装。
# 使用 PROCESS_MODE_ALWAYS，暂停时仍能接收输入。
#
# 布局（1280×720，全部绝对定位，避免任何容器在暂停时重排）：
# - 标题 34..96，BOSS 提醒 102..132，音频状态 140..162
# - 装配面板 220..1060 × 170..566
#   - 顶栏 LOADOUT n / 4，下面 4 个固定槽位格（已装备 / 空槽 / 未解锁）
#   - 8 行技能：ACTIVE 亮色、RESERVE 暗色，行尾 Lv x/max + 小进度条
# - 底部两行操作提示 582..628
# 换装反馈只用 _process 计时器切换已有 StyleBox，不建节点、不用 Tween。

signal resumed
signal quit_requested
signal toggle_skill(id: String)

const MAX_SLOTS := 4
const MAX_ROWS := 8
# 槽位解锁波次：1/2 槽开局；第 3 槽清完第 3 波；第 4 槽清完第 8 波。
const SLOT_UNLOCK_WAVE := [0, 0, 3, 8]

# game.gd 的 entries 只带 id/title/lvl/active；等级上限在这里按 id 兜底。
# 若未来 entries 带 "max" 字段，会优先使用 entries 的值。
const SKILL_MAX := {
	"skill_lance": 4,
	"skill_nova": 3,
	"skill_tesla": 4,
	"skill_drone": 3,
	"skill_missile": 4,
	"skill_aura": 4,
	"skill_well": 3,
	"skill_mine": 4,
}

const PANEL_X := 220.0
const PANEL_Y := 170.0
const PANEL_W := 840.0
const PANEL_H := 396.0

const ROW_X := 14.0
const ROW_W := 812.0
const ROW_H := 32.0
const ROW_GAP := 4.0
const ROW_TOP := 100.0

const SLOT_W := 194.0
const SLOT_H := 38.0
const SLOT_GAP := 10.0
const SLOT_X := 16.0
const SLOT_Y := 46.0

const BAR_X := 570.0
const BAR_W := 228.0
const BAR_H := 8.0
const FLASH_TIME := 0.25

const C_ACTIVE_TEXT := Color(0.64, 1.0, 1.0)
const C_RESERVE_TEXT := Color(0.50, 0.58, 0.66)
const C_GOLD := Color(1.0, 0.82, 0.35)
const C_GOLD_HOT := Color(1.0, 0.90, 0.55)
const C_WARN := Color(1.0, 0.74, 0.28)
const C_HEADER := Color(0.60, 0.96, 1.0)

var muted := false
var title: Label
var hint: Label
var boss_panel: Panel
var boss_label: Label
var loadout_title: Label
var rows: Array = []

var _row_nodes: Array = []
var _slot_nodes: Array = []
var _cap := 2
var _used := 0
var _loadout_seen := false
var _boss_warning := false
var _flash_idx := -1
var _flash_left := 0.0

var _style_panel: StyleBoxFlat
var _style_row_active: StyleBoxFlat
var _style_row_reserve: StyleBoxFlat
var _style_row_hot: StyleBoxFlat
var _style_key_active: StyleBoxFlat
var _style_key_reserve: StyleBoxFlat
var _style_key_hot: StyleBoxFlat
var _style_pill_active: StyleBoxFlat
var _style_pill_reserve: StyleBoxFlat
var _style_bar_bg: StyleBoxFlat
var _style_bar_active: StyleBoxFlat
var _style_bar_reserve: StyleBoxFlat
var _style_bar_gold: StyleBoxFlat
var _style_slot_active: StyleBoxFlat
var _style_slot_empty: StyleBoxFlat
var _style_slot_locked: StyleBoxFlat


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_styles()
	_build()


# ---------------------------------------------------------------- 样式

func _flat(bg: Color, border := Color(0, 0, 0, 0), width := 1,
		radius := 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	return sb


func _build_styles() -> void:
	_style_panel = _flat(Color(0.005, 0.019, 0.032, 0.84),
			Color(0.08, 0.34, 0.42, 0.60), 1, 10)
	_style_panel.shadow_color = Color(0, 0, 0, 0.45)
	_style_panel.shadow_size = 10

	_style_row_active = _flat(Color(0.016, 0.078, 0.105, 0.94),
			Color(0.20, 0.72, 0.82, 0.82), 1, 5)
	_style_row_reserve = _flat(Color(0.011, 0.019, 0.030, 0.90),
			Color(0.10, 0.16, 0.22, 0.85), 1, 5)
	_style_row_hot = _flat(Color(0.105, 0.078, 0.016, 0.98),
			Color(1.9, 1.45, 0.45, 1.0), 2, 5)

	_style_key_active = _flat(Color(0.030, 0.20, 0.24, 0.95),
			Color(0.25, 0.85, 0.95, 0.80), 1, 4)
	_style_key_reserve = _flat(Color(0.026, 0.040, 0.054, 0.95),
			Color(0.16, 0.22, 0.28, 0.80), 1, 4)
	_style_key_hot = _flat(Color(0.22, 0.15, 0.035, 1.0),
			Color(1.9, 1.45, 0.45, 1.0), 1, 4)

	_style_pill_active = _flat(Color(0.030, 0.26, 0.31, 0.95),
			Color(0.25, 0.85, 0.95, 0.85), 1, 5)
	_style_pill_reserve = _flat(Color(0.050, 0.060, 0.078, 0.95),
			Color(0.15, 0.20, 0.26, 0.85), 1, 5)

	_style_bar_bg = _flat(Color(0.035, 0.060, 0.080, 0.95), Color(0, 0, 0, 0), 0, 3)
	_style_bar_active = _flat(Color(0.18, 0.82, 0.92, 0.95), Color(0, 0, 0, 0), 0, 3)
	_style_bar_reserve = _flat(Color(0.26, 0.36, 0.46, 0.90), Color(0, 0, 0, 0), 0, 3)
	_style_bar_gold = _flat(Color(1.0, 0.80, 0.34, 0.96), Color(0, 0, 0, 0), 0, 3)

	_style_slot_active = _flat(Color(0.028, 0.155, 0.195, 0.96),
			Color(0.25, 0.88, 0.98, 0.90), 1, 6)
	_style_slot_empty = _flat(Color(0.010, 0.022, 0.034, 0.72),
			Color(0.11, 0.24, 0.30, 0.85), 1, 6)
	_style_slot_locked = _flat(Color(0.014, 0.013, 0.012, 0.80),
			Color(0.17, 0.13, 0.07, 0.85), 1, 6)


# ---------------------------------------------------------------- 构建

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.01, 0.03, 0.80)
	dim.size = Vector2(1280, 720)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	title = Label.new()
	title.text = "PAUSED"
	title.position = Vector2(0, 34)
	title.size = Vector2(1280, 62)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color(0.6, 2.2, 2.6))
	title.add_theme_color_override("font_outline_color", Color(0.0, 0.03, 0.06, 1.0))
	title.add_theme_constant_override("outline_size", 7)
	add_child(title)

	# BOSS 前提醒：由 game.gd 在打开菜单时调用 set_boss_warning() 控制。
	boss_panel = Panel.new()
	boss_panel.position = Vector2(290, 102)
	boss_panel.size = Vector2(700, 30)
	boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_panel.add_theme_stylebox_override("panel", _flat(
			Color(0.14, 0.085, 0.015, 0.88), Color(1.0, 0.66, 0.20, 0.90), 1, 6))
	boss_panel.visible = false
	add_child(boss_panel)

	boss_label = Label.new()
	boss_label.text = "NEXT WAVE IS A BOSS — SWAP BEFORE FIGHT"
	boss_label.position = Vector2.ZERO
	boss_label.size = Vector2(700, 30)
	boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	boss_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_label.add_theme_font_size_override("font_size", 17)
	boss_label.add_theme_color_override("font_color", C_WARN)
	boss_label.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.0, 1.0))
	boss_label.add_theme_constant_override("outline_size", 3)
	boss_panel.add_child(boss_label)

	hint = Label.new()
	hint.position = Vector2(0, 140)
	hint.size = Vector2(1280, 22)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 15)
	add_child(hint)
	_refresh_hint()

	var panel := Panel.new()
	panel.position = Vector2(PANEL_X, PANEL_Y)
	panel.size = Vector2(PANEL_W, PANEL_H)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _style_panel)
	add_child(panel)

	# 面板顶部细线
	var edge := ColorRect.new()
	edge.color = Color(0.20, 0.75, 0.85, 0.35)
	edge.position = Vector2(0, 0)
	edge.size = Vector2(PANEL_W, 2)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(edge)

	loadout_title = Label.new()
	loadout_title.position = Vector2(20, 9)
	loadout_title.size = Vector2(500, 30)
	loadout_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	loadout_title.text = "LOADOUT  0 / %d" % MAX_SLOTS
	loadout_title.add_theme_font_size_override("font_size", 24)
	loadout_title.add_theme_color_override("font_color", C_HEADER)
	loadout_title.add_theme_color_override("font_outline_color", Color(0.0, 0.03, 0.06, 1.0))
	loadout_title.add_theme_constant_override("outline_size", 4)
	panel.add_child(loadout_title)

	# 4 个固定槽位格：已装备 / 空槽 / 未解锁。
	for i in MAX_SLOTS:
		var sp := Panel.new()
		sp.position = Vector2(SLOT_X + i * (SLOT_W + SLOT_GAP), SLOT_Y)
		sp.size = Vector2(SLOT_W, SLOT_H)
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sp.add_theme_stylebox_override("panel", _style_slot_empty)
		var sl := Label.new()
		sl.position = Vector2.ZERO
		sl.size = Vector2(SLOT_W, SLOT_H)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sl.add_theme_font_size_override("font_size", 14)
		sl.add_theme_color_override("font_outline_color", Color(0.0, 0.02, 0.04, 1.0))
		sl.add_theme_constant_override("outline_size", 2)
		sp.add_child(sl)
		panel.add_child(sp)
		_slot_nodes.append({"panel": sp, "label": sl})

	# 8 行技能（节点只建一次，换装时只改文字 / 尺寸 / 样式）。
	for i in MAX_ROWS:
		_row_nodes.append(_make_row(panel, i))

	# 没有已获得技能时的占位提示。
	var empty := Label.new()
	empty.name = "RowEmpty"
	empty.text = "NO SKILLS DRAFTED YET"
	empty.position = Vector2(ROW_X, ROW_TOP + 40)
	empty.size = Vector2(ROW_W, 30)
	empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	empty.add_theme_font_size_override("font_size", 15)
	empty.add_theme_color_override("font_color", Color(0.30, 0.42, 0.50))
	panel.add_child(empty)
	_row_nodes.append({"empty": empty})

	var foot1 := Label.new()
	foot1.text = "1-8  EQUIP / RESERVE"
	foot1.position = Vector2(0, 582)
	foot1.size = Vector2(1280, 22)
	foot1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot1.add_theme_font_size_override("font_size", 16)
	foot1.add_theme_color_override("font_color", Color(0.55, 0.90, 1.0, 0.95))
	add_child(foot1)

	var foot2 := Label.new()
	foot2.text = "ESC  RESUME   ·   M  MUTE   ·   Q  QUIT"
	foot2.position = Vector2(0, 606)
	foot2.size = Vector2(1280, 22)
	foot2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot2.add_theme_font_size_override("font_size", 16)
	foot2.add_theme_color_override("font_color", Color(0.36, 0.62, 0.72, 0.90))
	add_child(foot2)


func _make_row(parent: Control, i: int) -> Dictionary:
	var rp := Panel.new()
	rp.position = Vector2(ROW_X, ROW_TOP + i * (ROW_H + ROW_GAP))
	rp.size = Vector2(ROW_W, ROW_H)
	rp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rp.add_theme_stylebox_override("panel", _style_row_reserve)
	rp.visible = false
	parent.add_child(rp)

	var kb := Panel.new()
	kb.position = Vector2(6, 5)
	kb.size = Vector2(26, 22)
	kb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kb.add_theme_stylebox_override("panel", _style_key_reserve)
	rp.add_child(kb)

	var kl := Label.new()
	kl.position = Vector2.ZERO
	kl.size = Vector2(26, 22)
	kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kl.add_theme_font_size_override("font_size", 14)
	kl.add_theme_color_override("font_outline_color", Color(0.0, 0.02, 0.04, 1.0))
	kl.add_theme_constant_override("outline_size", 2)
	kb.add_child(kl)

	var tl := Label.new()
	tl.position = Vector2(40, 0)
	tl.size = Vector2(318, ROW_H)
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_theme_font_size_override("font_size", 17)
	tl.add_theme_color_override("font_outline_color", Color(0.0, 0.02, 0.04, 1.0))
	tl.add_theme_constant_override("outline_size", 3)
	rp.add_child(tl)

	var pill := Panel.new()
	pill.position = Vector2(370, 6)
	pill.size = Vector2(90, 20)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", _style_pill_reserve)
	rp.add_child(pill)

	var pl := Label.new()
	pl.position = Vector2.ZERO
	pl.size = Vector2(90, 20)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pl.add_theme_font_size_override("font_size", 14)
	pl.add_theme_color_override("font_outline_color", Color(0.0, 0.02, 0.04, 1.0))
	pl.add_theme_constant_override("outline_size", 2)
	pill.add_child(pl)

	var lv := Label.new()
	lv.position = Vector2(472, 0)
	lv.size = Vector2(86, ROW_H)
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lv.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lv.add_theme_font_size_override("font_size", 15)
	lv.add_theme_color_override("font_outline_color", Color(0.0, 0.02, 0.04, 1.0))
	lv.add_theme_constant_override("outline_size", 2)
	rp.add_child(lv)

	var bb := Panel.new()
	bb.position = Vector2(BAR_X, 12)
	bb.size = Vector2(BAR_W, BAR_H)
	bb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bb.add_theme_stylebox_override("panel", _style_bar_bg)
	rp.add_child(bb)

	var bf := Panel.new()
	bf.position = Vector2.ZERO
	bf.size = Vector2(BAR_W, BAR_H)
	bf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bf.add_theme_stylebox_override("panel", _style_bar_reserve)
	bb.add_child(bf)

	return {
		"panel": rp, "key_bg": kb, "key_label": kl, "title": tl,
		"pill": pill, "pill_label": pl, "lv": lv,
		"bar_fill": bf, "used": false, "active": false, "lvl": 0, "max": 1,
	}


# ---------------------------------------------------------------- 对外 API

func set_loadout(entries: Array, cap: int, used: int) -> void:
	var changed := -1
	if _loadout_seen:
		var prev: Dictionary = {}
		for r in rows:
			prev[str(r["id"])] = bool(r.get("active", false))
		for i in entries.size():
			var id := str(entries[i]["id"])
			if prev.has(id) and prev[id] != bool(entries[i].get("active", false)):
				changed = i
				break

	rows = entries
	_cap = clampi(cap, 0, MAX_SLOTS)
	_used = clampi(used, 0, MAX_SLOTS)
	_loadout_seen = true

	# 先清掉可能还在进行的旧高亮，再按新数据重绘。
	_flash_idx = -1
	_flash_left = 0.0
	_refresh_loadout()

	if changed >= 0:
		_flash_row(changed)


func set_boss_warning(active: bool) -> void:
	_boss_warning = active
	if boss_panel != null:
		boss_panel.visible = active


func open() -> void:
	visible = true
	_refresh_hint()
	if boss_panel != null:
		boss_panel.visible = _boss_warning


func close() -> void:
	visible = false


# ---------------------------------------------------------------- 刷新

func _refresh_hint() -> void:
	hint.text = "AUDIO  " + ("MUTED" if muted else "ON")
	hint.add_theme_color_override("font_color",
			C_WARN if muted else Color(0.52, 0.86, 0.95, 0.90))


func _skill_max(r: Dictionary) -> int:
	var mx := int(r.get("max", SKILL_MAX.get(str(r["id"]), 4)))
	return maxi(mx, 1)


func _refresh_loadout() -> void:
	loadout_title.text = "LOADOUT  %d / %d" % [_used, MAX_SLOTS]

	# 槽位格：优先显示已装备；超出 cap 的槽位显示解锁波次。
	var active_rows: Array = []
	for r in rows:
		if bool(r.get("active", false)) and active_rows.size() < MAX_SLOTS:
			active_rows.append(r)
	for i in _slot_nodes.size():
		var sp: Panel = _slot_nodes[i]["panel"]
		var sl: Label = _slot_nodes[i]["label"]
		if i < active_rows.size():
			sp.add_theme_stylebox_override("panel", _style_slot_active)
			sl.text = "%d  %s" % [i + 1, str(active_rows[i]["title"])]
			sl.add_theme_color_override("font_color", C_ACTIVE_TEXT)
		elif i >= _cap:
			var unlock := int(SLOT_UNLOCK_WAVE[i]) if i < SLOT_UNLOCK_WAVE.size() else 8
			sp.add_theme_stylebox_override("panel", _style_slot_locked)
			sl.text = "%d  LOCK @ W%d" % [i + 1, unlock]
			sl.add_theme_color_override("font_color", Color(0.58, 0.44, 0.22))
		else:
			sp.add_theme_stylebox_override("panel", _style_slot_empty)
			sl.text = "%d  EMPTY" % [i + 1]
			sl.add_theme_color_override("font_color", Color(0.34, 0.46, 0.54))

	# 技能行。
	for i in MAX_ROWS:
		var nd: Dictionary = _row_nodes[i]
		if i >= rows.size():
			nd["used"] = false
			nd["panel"].visible = false
			continue
		var r: Dictionary = rows[i]
		var lvl := maxi(int(r.get("lvl", 0)), 0)
		var mx := _skill_max(r)
		var active := bool(r.get("active", false))
		nd["used"] = true
		nd["active"] = active
		nd["lvl"] = lvl
		nd["max"] = mx
		nd["panel"].visible = true
		nd["key_label"].text = str(i + 1)
		nd["title"].text = str(r["title"])
		nd["lv"].text = "Lv %d/%d" % [lvl, mx]
		nd["bar_fill"].size = Vector2(
				maxf(BAR_W * clampf(float(lvl) / float(mx), 0.0, 1.0), 2.0), BAR_H)
		_apply_row_look(i, false)

	_row_nodes[MAX_ROWS]["empty"].visible = rows.is_empty()


func _apply_row_look(i: int, hot: bool) -> void:
	if i < 0 or i >= MAX_ROWS:
		return
	var nd: Dictionary = _row_nodes[i]
	if not bool(nd["used"]):
		return
	var active: bool = bool(nd["active"])
	var maxed: bool = int(nd["lvl"]) >= int(nd["max"])

	var row_style: StyleBoxFlat = _style_row_reserve
	if hot:
		row_style = _style_row_hot
	elif active:
		row_style = _style_row_active
	nd["panel"].add_theme_stylebox_override("panel", row_style)

	var key_style: StyleBoxFlat = _style_key_reserve
	if hot:
		key_style = _style_key_hot
	elif active:
		key_style = _style_key_active
	nd["key_bg"].add_theme_stylebox_override("panel", key_style)

	var text_col: Color = C_RESERVE_TEXT
	if hot:
		text_col = C_GOLD_HOT
	elif active:
		text_col = C_ACTIVE_TEXT
	nd["title"].add_theme_color_override("font_color", text_col)
	nd["key_label"].add_theme_color_override("font_color", text_col)

	nd["pill"].add_theme_stylebox_override("panel",
			_style_pill_active if active else _style_pill_reserve)
	nd["pill_label"].text = "ACTIVE" if active else "RESERVE"
	nd["pill_label"].add_theme_color_override("font_color",
			C_ACTIVE_TEXT if active else C_RESERVE_TEXT)

	var lv_col: Color = text_col
	if maxed and not hot:
		lv_col = C_GOLD
	nd["lv"].add_theme_color_override("font_color", lv_col)

	var bar_style: StyleBoxFlat = _style_bar_gold if maxed else (
			_style_bar_active if active else _style_bar_reserve)
	nd["bar_fill"].add_theme_stylebox_override("panel", bar_style)


func _flash_row(idx: int) -> void:
	if idx < 0 or idx >= MAX_ROWS:
		return
	if not bool(_row_nodes[idx]["used"]):
		return
	_flash_idx = idx
	_flash_left = FLASH_TIME
	_apply_row_look(idx, true)


func _process(delta: float) -> void:
	if _flash_left <= 0.0:
		return
	_flash_left -= delta
	if _flash_left > 0.0:
		return
	var idx := _flash_idx
	_flash_idx = -1
	_flash_left = 0.0
	if idx >= 0:
		_apply_row_look(idx, false)


# ---------------------------------------------------------------- 输入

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
