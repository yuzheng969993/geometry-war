extends Node2D

# 轨道激光炮：先在目标 x 处亮一条预警线，随后垂直炮击整条列。
# 由技能 ORBITAL LANCE 每 10 秒召唤一次。

const WARN := 0.55
const BEAM := 0.22
const FADE := 0.18
const HALF_WIDTH := 40.0

var x := 640.0
var dmg := 12
var game: Node
var t := 0.0
var fired := false


func setup(px: float, damage: int, g: Node) -> void:
	x = px
	dmg = damage
	game = g
	z_index = 3


func _process(delta: float) -> void:
	t += delta
	if not fired and t >= WARN:
		fired = true
		if game != null and game.has_method("lance_damage"):
			game.call("lance_damage", x, dmg)
	queue_redraw()
	if t >= WARN + BEAM + FADE:
		queue_free()


func _draw() -> void:
	if t < WARN:
		var k := t / WARN
		var a := 0.15 + 0.55 * k
		draw_line(Vector2(x, -20.0), Vector2(x, 740.0), Color(1.5, 0.45, 2.0, a * 0.75), 2.0, true)
		var r := 46.0 - 10.0 * k
		draw_arc(Vector2(x, 360.0), r, 0.0, TAU, 24, Color(1.9, 0.7, 2.4, 0.75), 2.0, true)
	elif t < WARN + BEAM:
		var k := (t - WARN) / BEAM
		var w := 56.0 * (1.0 - 0.15 * k)
		draw_rect(Rect2(x - w * 0.5, -20.0, w, 760.0), Color(1.35, 0.40, 2.0, 0.34), true)
		draw_rect(Rect2(x - w * 0.15, -20.0, w * 0.30, 760.0), Color(1.0, 0.92, 1.0, 0.72), true)
	else:
		var k := clampf((t - WARN - BEAM) / FADE, 0.0, 1.0)
		var w := 56.0 * (1.0 - k)
		draw_rect(Rect2(x - w * 0.5, -20.0, w, 760.0), Color(1.35, 0.40, 2.0, 0.34 * (1.0 - k)), true)
