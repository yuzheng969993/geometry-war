extends CanvasLayer

# 标题界面：显示游戏名与最高分，按空格开始。
# 只在没有调试参数时出现，保证 --autoplay / --perf 等自动化流程不受影响。

signal started

var best := 0
var best_wave := 0
var perks_text := ""
var prompt: Label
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
	dim.size = Vector2(1280, 720)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var title := Label.new()
	title.text = "GEOMETRY WAR"
	title.position = Vector2(0, 200)
	title.size = Vector2(1280, 90)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 72)
	title.add_theme_color_override("font_color", Color(0.6, 2.3, 2.6))
	title.add_theme_color_override("font_outline_color", Color(0.0, 0.03, 0.06, 1.0))
	title.add_theme_constant_override("outline_size", 8)
	add_child(title)

	var sub := Label.new()
	sub.text = "NEON  ·  SURVIVE  ·  ESCALATE"
	sub.position = Vector2(0, 296)
	sub.size = Vector2(1280, 30)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", Color(0.5, 1.5, 1.9, 0.9))
	add_child(sub)

	var best_label := Label.new()
	best_label.text = "BEST   %06d        BEST WAVE   %d" % [best, best_wave]
	best_label.position = Vector2(0, 360)
	best_label.size = Vector2(1280, 34)
	best_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	best_label.add_theme_font_size_override("font_size", 24)
	best_label.add_theme_color_override("font_color", Color(2.2, 1.8, 0.7))
	add_child(best_label)

	prompt = Label.new()
	prompt.text = "PRESS  SPACE  TO START"
	prompt.position = Vector2(0, 470)
	prompt.size = Vector2(1280, 40)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 26)
	prompt.add_theme_color_override("font_color", Color(1.4, 2.4, 2.8))
	add_child(prompt)

	if perks_text != "":
		var perk_label := Label.new()
		perk_label.text = "META  ·  " + perks_text
		perk_label.position = Vector2(0, 404)
		perk_label.size = Vector2(1280, 28)
		perk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		perk_label.add_theme_font_size_override("font_size", 18)
		perk_label.add_theme_color_override("font_color", Color(1.6, 1.2, 2.4))
		add_child(perk_label)

	var hint := Label.new()
	hint.text = "WASD / ARROWS  MOVE     ·     AUTO-FIRE     ·     WAVE CLEAR → CHOOSE UPGRADE"
	hint.position = Vector2(0, 600)
	hint.size = Vector2(1280, 26)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color(0.4, 1.1, 1.4, 0.8))
	add_child(hint)


func _process(delta: float) -> void:
	t += delta
	prompt.modulate.a = 0.55 + 0.45 * sin(t * 3.2)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			visible = false
			started.emit()
			queue_free()
