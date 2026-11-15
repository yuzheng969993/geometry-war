class_name GameOverScreen
extends CanvasLayer

# CYBERPUNK ART V1 — 正式结束画面。
#
# 旧实现只是 `announce()` 打一串文字（hold=9999 硬撑成常驻），没有遮罩、
# 没有面板、没有层级，读起来就是"一排字压在战场上"。这里改成：
#   - 深色暗幕（含品红/青双色扫描线，赛博朋克味）
#   - 中央面板：青描边 + 切角，标题用大字距
#   - 三个统计项分行（波次 / 击杀 / 峰值倍率），数值放大、meter 对齐
#   - 得分单独一行，amber 高亮
#   - 新纪录徽记（如有）
#   - 底部 [R] 提示带呼吸动画
#
# 全部程序化绘制：不新增贴图依赖，导出包大小不变。

signal restart_requested

const SCREEN := Vector2(720, 1280)
const PANEL_W := 560.0
const PANEL_H := 372.0

var _root: Control
var _dim: ColorRect
var _panel: Panel
var _title: Label
var _score: Label
var _best_badge: Label
var _prompt: Label
var _stat_rows: Array[Dictionary] = []
var _t := 0.0
var _open := false


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	_root = Control.new()
	_root.size = SCREEN
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# 暗幕：比卡面更重，因为结束画面要完全接管视线
	_dim = ColorRect.new()
	_dim.color = Palette.alpha(Palette.mix(Palette.VOID, Palette.BG, 0.4), 0.88)
	_dim.size = SCREEN
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dim)

	_root.add_child(ScanLines.new())

	var px := (SCREEN.x - PANEL_W) * 0.5
	var py := (SCREEN.y - PANEL_H) * 0.5 - 24.0
	_panel = Panel.new()
	_panel.position = Vector2(px, py)
	_panel.size = Vector2(PANEL_W, PANEL_H)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UITheme.panel(
			Palette.alpha(Palette.mix(Palette.NAVY, Palette.VOID, 0.35), 0.96),
			Palette.alpha(Palette.CYAN_SOFT, 0.55), 6, 1)
	sb.shadow_color = Palette.alpha(Palette.SHADOW, 0.55)
	sb.shadow_size = 18
	_panel.add_theme_stylebox_override("panel", sb)
	_root.add_child(_panel)

	# 顶部强调线（品红→青渐变的感觉用两段色条近似）
	var accent_l := ColorRect.new()
	accent_l.color = Palette.alpha(Palette.ROSE_HOT, 0.85)
	accent_l.position = Vector2(1, 0)
	accent_l.size = Vector2(PANEL_W * 0.42, 2)
	accent_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(accent_l)
	var accent_r := ColorRect.new()
	accent_r.color = Palette.alpha(Palette.CYAN, 0.85)
	accent_r.position = Vector2(PANEL_W * 0.42, 0)
	accent_r.size = Vector2(PANEL_W * 0.58 - 1, 2)
	accent_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(accent_r)

	var eye := Label.new()
	eye.text = "SIGNAL  LOST"
	eye.position = Vector2(0, 30)
	eye.size = Vector2(PANEL_W, 16)
	eye.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply(eye, UITheme.sans_tracked(), 11,
			Palette.alpha(Palette.TEXT_FAINT, 0.95), 2)
	_panel.add_child(eye)

	_title = Label.new()
	_title.position = Vector2(0, 52)
	_title.size = Vector2(PANEL_W, 56)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply(_title, UITheme.sans_bold(), 40, Palette.RED_SOFT, 4)
	_panel.add_child(_title)

	var rule := ColorRect.new()
	rule.color = Palette.alpha(Palette.LINE, 0.85)
	rule.position = Vector2(PANEL_W * 0.5 - 96.0, 118)
	rule.size = Vector2(192, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(rule)

	# 三列统计：波次 / 击杀 / 峰值倍率
	var cols := [
		{"key": "wave", "x": PANEL_W * 0.17},
		{"key": "kills", "x": PANEL_W * 0.50},
		{"key": "peak", "x": PANEL_W * 0.83},
	]
	for c in cols:
		var cap := Label.new()
		cap.position = Vector2(float(c["x"]) - 80.0, 142)
		cap.size = Vector2(160, 16)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UITheme.apply(cap, UITheme.sans_tracked(), 10,
				Palette.alpha(Palette.TEXT_DIM, 0.95), 2)
		_panel.add_child(cap)
		var val := Label.new()
		val.position = Vector2(float(c["x"]) - 90.0, 164)
		val.size = Vector2(180, 42)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		UITheme.apply(val, UITheme.mono(), 30, Palette.TEXT, 3)
		_panel.add_child(val)
		_stat_rows.append({"key": c["key"], "cap": cap, "val": val})

	var sep := ColorRect.new()
	sep.color = Palette.alpha(Palette.LINE, 0.60)
	sep.position = Vector2(PANEL_W * 0.5 - 96.0, 222)
	sep.size = Vector2(192, 1)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(sep)

	# 得分：单独一行，amber 高亮
	var score_cap := Label.new()
	score_cap.position = Vector2(0, 238)
	score_cap.size = Vector2(PANEL_W, 16)
	score_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply(score_cap, UITheme.sans_tracked(), 10,
			Palette.alpha(Palette.AMBER_SOFT, 0.92), 2)
	score_cap.name = "ScoreCap"
	_panel.add_child(score_cap)

	_score = Label.new()
	_score.position = Vector2(0, 258)
	_score.size = Vector2(PANEL_W, 44)
	_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply(_score, UITheme.mono(), 32, Palette.AMBER, 4)
	_panel.add_child(_score)

	_best_badge = Label.new()
	_best_badge.position = Vector2(0, 302)
	_best_badge.size = Vector2(PANEL_W, 18)
	_best_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply(_best_badge, UITheme.sans_tracked(), 11,
			Palette.MINT, 2)
	_best_badge.visible = false
	_panel.add_child(_best_badge)

	_prompt = Label.new()
	_prompt.position = Vector2(0, PANEL_H - 46.0)
	_prompt.size = Vector2(PANEL_W, 24)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply(_prompt, UITheme.sans(), 16,
			Palette.alpha(Palette.CYAN_SOFT, 0.95), 3)
	_panel.add_child(_prompt)


func open(wave: int, kills: int, peak: float, score: int,
		new_best_wave: bool, new_best_score: bool) -> void:
	_open = true
	_title.text = Loc.t("game_over")
	_prompt.text = Loc.t("restart")

	var caps := {
		"wave": Loc.t("go_wave"),
		"kills": Loc.t("go_kills"),
		"peak": Loc.t("go_peak"),
	}
	var vals := {
		"wave": "%02d" % wave,
		"kills": "%d" % kills,
		"peak": "x%.1f" % peak,
	}
	for row in _stat_rows:
		row["cap"].text = caps[row["key"]]
		row["val"].text = vals[row["key"]]

	var sc := _panel.get_node_or_null("ScoreCap")
	if sc != null:
		sc.text = Loc.t("go_score")
	_score.text = "%06d" % score

	if new_best_wave:
		_best_badge.text = Loc.t("new_best_wave")
		_best_badge.visible = true
	elif new_best_score:
		_best_badge.text = Loc.t("new_best_score")
		_best_badge.visible = true
	else:
		_best_badge.visible = false

	visible = true
	# CanvasLayer has no `modulate` property (only CanvasItem does), so the
	# fade drives the root Control instead of `self`.
	_root.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 1.0, 0.30) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_panel.scale = Vector2(0.96, 0.96)
	_panel.pivot_offset = _panel.size * 0.5
	var tw2 := create_tween()
	tw2.tween_property(_panel, "scale", Vector2.ONE, 0.34) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close() -> void:
	_open = false
	visible = false


func _input(event: InputEvent) -> void:
	if not _open:
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_R:
		get_viewport().set_input_as_handled()
		close()
		restart_requested.emit()


func _process(delta: float) -> void:
	if not _open:
		return
	_t += delta
	# [R] 提示呼吸
	_prompt.modulate.a = 0.62 + 0.38 * (0.5 + 0.5 * sin(_t * 2.6))


## 极淡的水平扫描线，压在整个结束画面上。
class ScanLines extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		position = Vector2.ZERO
		size = Vector2(720, 1280)

	func _draw() -> void:
		var c := Palette.alpha(Palette.CYAN_FAINT, 0.045)
		var y := 0.0
		while y < size.y:
			draw_line(Vector2(0, y), Vector2(size.x, y), c, 1.0, true)
			y += 3.0
