extends CanvasLayer

# 暂停菜单：ESC 呼出，可继续 / 静音 / 退出 / 换装。
# 使用 PROCESS_MODE_ALWAYS，暂停时仍能接收输入。
#
# 布局（720×1280，全部绝对定位，避免任何容器在暂停时重排）：
# - PAUSED 标题 26..74，细 cyan 分隔线 82，AUDIO caption+value 96..116
# - BOSS 提醒 128..154
# - 装配面板 220..1060 × 170..566
#   - 顶栏：SKILL LOADOUT caption + 0 / 4 mono 数值 + 1px 头部横线
#   - 4 个固定槽位（每个槽 = SLOT n caption + 技能名/EMPTY/LOCKED 值）
#   - 8 行技能：ACTIVE 亮色、RESERVE 暗色，行尾 Lv x/max + 小进度条
# - 底部 mono "ESC TO RESUME" + 次级操作提示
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
const SLOT_Y := 50.0

const BAR_X := 570.0
const BAR_W := 228.0
const BAR_H := 8.0
const FLASH_TIME := 0.25

# Quiet Neon：选中/已装备行 cyan，未装备行蓝灰，锁定/弱提示 TEXT_FAINT，
# 满级与 BOSS 提醒用 amber；所有文字都是 LDR（<= 1.4 通道）。
const C_ACTIVE_TEXT := Palette.CYAN_SOFT
const C_RESERVE_TEXT := Palette.TEXT_DIM
const C_AMBER := Palette.AMBER_SOFT
const C_AMBER_HOT := Palette.AMBER_SOFT
const C_WARN := Palette.AMBER_SOFT
const C_HEADER := Palette.HUD_CYAN

var muted := false
var title: Label
var hint: Label
var boss_panel: Panel
var boss_label: Label
var loadout_title: Label
var loadout_value: Label
var rows: Array = []
var _audio_cap: Label
var _header_note: Label
var _empty: Label
var _empty_sub: Label
var _foot: Label
var _foot2: Label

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
	Loc.changed.connect(_refresh_lang)


# ---------------------------------------------------------------- 样式

func _build_styles() -> void:
	# 深蓝面板 + 1px 弱描边 + 4px 圆角；只保留很浅的落影。
	_style_panel = UITheme.panel(Palette.alpha(Palette.PANEL, 0.97),
			Palette.alpha(Palette.LINE, 0.90), 4, 1)
	_style_panel.shadow_color = Palette.alpha(Palette.SHADOW, 0.40)
	_style_panel.shadow_size = 5
	_style_panel.shadow_offset = Vector2(0, 2)

	_style_row_active = UITheme.panel(
			Palette.alpha(Palette.mix(Palette.PANEL, Palette.CYAN_SOFT, 0.06), 0.95),
			Palette.alpha(Palette.CYAN_SOFT, 0.45), 4, 1)
	_style_row_reserve = UITheme.panel(Palette.alpha(Palette.NAVY, 0.92),
			Palette.alpha(Palette.LINE, 0.70), 4, 1)
	_style_row_hot = UITheme.panel(
			Palette.alpha(Palette.mix(Palette.PANEL, Palette.AMBER_SOFT, 0.07), 0.98),
			Palette.alpha(Palette.AMBER_SOFT, 0.80), 4, 1)

	_style_key_active = UITheme.panel(
			Palette.alpha(Palette.mix(Palette.NAVY, Palette.CYAN_SOFT, 0.10), 0.95),
			Palette.alpha(Palette.CYAN_SOFT, 0.50), 3, 1)
	_style_key_reserve = UITheme.panel(Palette.alpha(Palette.NAVY, 0.95),
			Palette.alpha(Palette.LINE, 0.70), 3, 1)
	_style_key_hot = UITheme.panel(
			Palette.alpha(Palette.mix(Palette.NAVY, Palette.AMBER_SOFT, 0.12), 0.98),
			Palette.alpha(Palette.AMBER_SOFT, 0.80), 3, 1)

	_style_pill_active = UITheme.panel(
			Palette.alpha(Palette.mix(Palette.NAVY, Palette.CYAN_SOFT, 0.10), 0.95),
			Palette.alpha(Palette.CYAN_SOFT, 0.50), 3, 1)
	_style_pill_reserve = UITheme.panel(Palette.alpha(Palette.NAVY, 0.95),
			Palette.alpha(Palette.LINE, 0.65), 3, 1)

	_style_bar_bg = UITheme.panel(Palette.alpha(Palette.LINE, 0.30),
			Color(0, 0, 0, 0), 3, 0)
	_style_bar_active = UITheme.panel(Palette.alpha(Palette.CYAN_SOFT, 0.95),
			Color(0, 0, 0, 0), 3, 0)
	_style_bar_reserve = UITheme.panel(Palette.alpha(Palette.TEXT_FAINT, 0.90),
			Color(0, 0, 0, 0), 3, 0)
	_style_bar_gold = UITheme.panel(Palette.alpha(Palette.AMBER_SOFT, 0.96),
			Color(0, 0, 0, 0), 3, 0)

	_style_slot_active = UITheme.panel(
			Palette.alpha(Palette.mix(Palette.NAVY, Palette.CYAN_SOFT, 0.08), 0.96),
			Palette.alpha(Palette.CYAN_SOFT, 0.55), 4, 1)
	_style_slot_empty = UITheme.panel(Palette.alpha(Palette.NAVY, 0.80),
			Palette.alpha(Palette.LINE, 0.60), 4, 1)
	_style_slot_locked = UITheme.panel(Palette.alpha(Palette.NAVY, 0.82),
			Palette.alpha(Palette.LINE, 0.45), 4, 1)


# ---------------------------------------------------------------- 构建

func _build() -> void:
	var dim := ColorRect.new()
	# 深海军蓝暗幕，不是纯黑。
	dim.color = Palette.alpha(Palette.mix(Palette.VOID, Palette.BG, 0.5), 0.86)
	dim.size = Vector2(1280, 720)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	title = Label.new()
	title.text = Loc.t("paused")
	title.position = Vector2(0, 26)
	title.size = Vector2(1280, 48)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_label(title, 36, Palette.HUD_CYAN, 3)
	add_child(title)

	var title_rule := ColorRect.new()
	title_rule.color = Palette.alpha(Palette.CYAN_SOFT, 0.35)
	title_rule.position = Vector2(530, 82)
	title_rule.size = Vector2(220, 1)
	title_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title_rule)

	# AUDIO 状态：caption + mono value。
	_audio_cap = Label.new()
	_audio_cap.text = Loc.t("audio")
	_audio_cap.position = Vector2(520, 96)
	_audio_cap.size = Vector2(110, 18)
	_audio_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_audio_cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_label(_audio_cap, 10, Palette.alpha(Palette.TEXT_DIM, 0.92))
	add_child(_audio_cap)

	hint = Label.new()
	hint.position = Vector2(638, 96)
	hint.size = Vector2(130, 18)
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_data(hint, 11, Palette.TEXT_DIM)
	add_child(hint)
	_refresh_hint()

	# BOSS 前提醒：由 game.gd 在打开菜单时调用 set_boss_warning() 控制。
	boss_panel = Panel.new()
	boss_panel.position = Vector2(340, 128)
	boss_panel.size = Vector2(600, 26)
	boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_panel.add_theme_stylebox_override("panel", UITheme.panel(
			Palette.alpha(Palette.mix(Palette.NAVY, Palette.AMBER_DIM, 0.12), 0.92),
			Palette.alpha(Palette.AMBER_SOFT, 0.70), 4, 1))
	boss_panel.visible = false
	add_child(boss_panel)

	boss_label = Label.new()
	boss_label.text = Loc.t("boss_next")
	boss_label.position = Vector2.ZERO
	boss_label.size = Vector2(600, 26)
	boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	boss_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_label(boss_label, 10, C_WARN)
	boss_panel.add_child(boss_label)

	var panel := Panel.new()
	panel.position = Vector2(PANEL_X, PANEL_Y)
	panel.size = Vector2(PANEL_W, PANEL_H)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _style_panel)
	add_child(panel)

	# 面板顶部 1px cyan 强调线（覆盖顶部边框，形成"选中态"表面）。
	var edge := ColorRect.new()
	edge.color = Palette.alpha(Palette.CYAN_SOFT, 0.50)
	edge.position = Vector2.ZERO
	edge.size = Vector2(PANEL_W, 1)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(edge)

	# 顶栏：caption + mono 数值，下方 1px 头部横线。
	loadout_title = Label.new()
	loadout_title.position = Vector2(20, 6)
	loadout_title.size = Vector2(320, 13)
	loadout_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	loadout_title.text = Loc.t("skill_loadout")
	UITheme.apply_label(loadout_title, 10, Palette.alpha(Palette.TEXT_DIM, 0.95))
	panel.add_child(loadout_title)

	loadout_value = Label.new()
	loadout_value.position = Vector2(20, 19)
	loadout_value.size = Vector2(320, 22)
	loadout_value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	loadout_value.text = "0 / %d" % MAX_SLOTS
	UITheme.apply_data(loadout_value, 16, C_HEADER)
	panel.add_child(loadout_value)

	_header_note = Label.new()
	_header_note.position = Vector2(PANEL_W - 240.0, 12)
	_header_note.size = Vector2(220, 16)
	_header_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_header_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_header_note.text = Loc.t("equip_hint")
	UITheme.apply_label(_header_note, 10, Palette.alpha(Palette.TEXT_DIM, 0.85))
	panel.add_child(_header_note)

	var header_rule := ColorRect.new()
	header_rule.color = Palette.alpha(Palette.LINE, 0.85)
	header_rule.position = Vector2(16, 44)
	header_rule.size = Vector2(PANEL_W - 32.0, 1)
	header_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(header_rule)

	# 4 个固定槽位格：每格 = SLOT n caption + 技能名 / EMPTY / LOCKED 值。
	for i in MAX_SLOTS:
		var sp := Panel.new()
		sp.position = Vector2(SLOT_X + i * (SLOT_W + SLOT_GAP), SLOT_Y)
		sp.size = Vector2(SLOT_W, SLOT_H)
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sp.add_theme_stylebox_override("panel", _style_slot_empty)

		var sc := Label.new()
		sc.text = Loc.t("slot_n", [i + 1])
		sc.position = Vector2(10, 3)
		sc.size = Vector2(SLOT_W - 20.0, 12)
		sc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UITheme.apply_label(sc, 10, Palette.alpha(Palette.TEXT_DIM, 0.85))
		sp.add_child(sc)

		var sl := Label.new()
		sl.position = Vector2(10, 16)
		sl.size = Vector2(SLOT_W - 20.0, 18)
		sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UITheme.apply_label(sl, 13, Palette.TEXT_DIM)
		sp.add_child(sl)

		panel.add_child(sp)
		_slot_nodes.append({"panel": sp, "caption": sc, "value": sl})

	# 8 行技能（节点只建一次，换装时只改文字 / 尺寸 / 样式）。
	for i in MAX_ROWS:
		_row_nodes.append(_make_row(panel, i))

	# 没有已获得技能时的占位提示。
	_empty = Label.new()
	_empty.name = "RowEmpty"
	_empty.text = Loc.t("no_skills")
	_empty.position = Vector2(ROW_X, ROW_TOP + 40)
	_empty.size = Vector2(ROW_W, 22)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_label(_empty, 11, Palette.TEXT_DIM)
	panel.add_child(_empty)

	_empty_sub = Label.new()
	_empty_sub.name = "RowEmptySub"
	_empty_sub.text = Loc.t("clear_first")
	_empty_sub.position = Vector2(ROW_X, ROW_TOP + 64)
	_empty_sub.size = Vector2(ROW_W, 18)
	_empty_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_label(_empty_sub, 10, Palette.alpha(Palette.TEXT_DIM, 0.75))
	panel.add_child(_empty_sub)
	_row_nodes.append({"empty": _empty, "empty_sub": _empty_sub})

	var foot_rule := ColorRect.new()
	foot_rule.color = Palette.alpha(Palette.LINE, 0.55)
	foot_rule.position = Vector2(520, 582)
	foot_rule.size = Vector2(240, 1)
	foot_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(foot_rule)

	_foot = Label.new()
	_foot.text = Loc.t("resume")
	_foot.position = Vector2(0, 590)
	_foot.size = Vector2(720, 20)
	_foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_foot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_data(_foot, 12, Palette.TEXT_DIM, 2)
	add_child(_foot)

	_foot2 = Label.new()
	_foot2.text = Loc.t("pause_foot")
	_foot2.position = Vector2(0, 616)
	_foot2.size = Vector2(720, 18)
	_foot2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_foot2.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_label(_foot2, 10, Palette.alpha(Palette.TEXT_DIM, 0.85))
	add_child(_foot2)

	# 首帧就有完整的空槽位文字，不依赖 game.gd 先调用 set_loadout()。
	_refresh_loadout()


func _make_row(parent: Control, i: int) -> Dictionary:
	var rp := Panel.new()
	rp.position = Vector2(ROW_X, ROW_TOP + i * (ROW_H + ROW_GAP))
	rp.size = Vector2(ROW_W, ROW_H)
	rp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rp.add_theme_stylebox_override("panel", _style_row_reserve)
	rp.visible = false
	parent.add_child(rp)

	var kb := Panel.new()
	kb.position = Vector2(7, 6)
	kb.size = Vector2(24, 20)
	kb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kb.add_theme_stylebox_override("panel", _style_key_reserve)
	rp.add_child(kb)

	var kl := Label.new()
	kl.position = Vector2.ZERO
	kl.size = Vector2(24, 20)
	kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_data(kl, 11, Palette.TEXT_DIM)
	kb.add_child(kl)

	var tl := Label.new()
	tl.position = Vector2(38, 0)
	tl.size = Vector2(320, ROW_H)
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_label(tl, 14, Palette.TEXT_DIM)
	rp.add_child(tl)

	var pill := Panel.new()
	pill.position = Vector2(368, 6)
	pill.size = Vector2(88, 20)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", _style_pill_reserve)
	rp.add_child(pill)

	var pl := Label.new()
	pl.position = Vector2.ZERO
	pl.size = Vector2(88, 20)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_label(pl, 10, Palette.TEXT_DIM)
	pill.add_child(pl)

	var lv := Label.new()
	lv.position = Vector2(468, 0)
	lv.size = Vector2(90, ROW_H)
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lv.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_data(lv, 11, Palette.TEXT_DIM)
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
	hint.text = Loc.t("muted") if muted else Loc.t("on")
	hint.add_theme_color_override("font_color",
			C_WARN if muted else Palette.HUD_TEXT)


func _refresh_lang() -> void:
	if title == null:
		return
	title.text = Loc.t("paused")
	_audio_cap.text = Loc.t("audio")
	boss_label.text = Loc.t("boss_next")
	loadout_title.text = Loc.t("skill_loadout")
	_header_note.text = Loc.t("equip_hint")
	_empty.text = Loc.t("no_skills")
	_empty_sub.text = Loc.t("clear_first")
	_foot.text = Loc.t("resume")
	_foot2.text = Loc.t("pause_foot")
	_refresh_hint()
	_refresh_loadout()


func _skill_max(r: Dictionary) -> int:
	var mx := int(r.get("max", SKILL_MAX.get(str(r["id"]), 4)))
	return maxi(mx, 1)


func _refresh_loadout() -> void:
	loadout_value.text = "%d / %d" % [_used, MAX_SLOTS]

	# 槽位格：优先显示已装备；超出 cap 的槽位显示解锁波次。
	var active_rows: Array = []
	for r in rows:
		if bool(r.get("active", false)) and active_rows.size() < MAX_SLOTS:
			active_rows.append(r)
	for i in _slot_nodes.size():
		var sp: Panel = _slot_nodes[i]["panel"]
		var sc: Label = _slot_nodes[i]["caption"]
		var sl: Label = _slot_nodes[i]["value"]
		sc.text = Loc.t("slot_n", [i + 1])
		if i < active_rows.size():
			sp.add_theme_stylebox_override("panel", _style_slot_active)
			sl.text = str(active_rows[i]["title"])
			sl.add_theme_color_override("font_color", C_ACTIVE_TEXT)
		elif i >= _cap:
			var unlock := int(SLOT_UNLOCK_WAVE[i]) if i < SLOT_UNLOCK_WAVE.size() else 8
			sp.add_theme_stylebox_override("panel", _style_slot_locked)
			sl.text = Loc.t("locked_wave", [unlock])
			sl.add_theme_color_override("font_color",
					Palette.alpha(Palette.TEXT_DIM, 0.82))
		else:
			sp.add_theme_stylebox_override("panel", _style_slot_empty)
			sl.text = Loc.t("empty")
			sl.add_theme_color_override("font_color",
					Palette.alpha(Palette.TEXT_DIM, 0.90))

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
		nd["lv"].text = Loc.t("lvl", [lvl, mx])
		nd["bar_fill"].size = Vector2(
				maxf(BAR_W * clampf(float(lvl) / float(mx), 0.0, 1.0), 2.0), BAR_H)
		_apply_row_look(i, false)

	_row_nodes[MAX_ROWS]["empty"].visible = rows.is_empty()
	_row_nodes[MAX_ROWS]["empty_sub"].visible = rows.is_empty()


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
		text_col = C_AMBER_HOT
	elif active:
		text_col = C_ACTIVE_TEXT
	nd["title"].add_theme_color_override("font_color", text_col)
	nd["key_label"].add_theme_color_override("font_color", text_col)

	nd["pill"].add_theme_stylebox_override("panel",
			_style_pill_active if active else _style_pill_reserve)
	nd["pill_label"].text = Loc.t("active") if active else Loc.t("reserve")
	nd["pill_label"].add_theme_color_override("font_color",
			C_ACTIVE_TEXT if active else C_RESERVE_TEXT)

	var lv_col: Color = text_col
	if maxed and not hot:
		lv_col = C_AMBER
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
			# Consume the event. game.gd also listens for ESC; without this the
			# same keypress resumed and then immediately re-opened the menu,
			# which read as "ESC does nothing".
			get_viewport().set_input_as_handled()
			resumed.emit()
			return
		KEY_M:
			muted = not muted
			AudioServer.set_bus_mute(0, muted)
			_refresh_hint()
		KEY_L:
			Loc.toggle()
		KEY_Q:
			quit_requested.emit()
