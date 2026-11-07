extends Node2D

# 旋转激光：先细线预警，然后高亮扫过整个竞技场，命中玩家造成一次伤害。

const WARN := 1.05
const ACTIVE := 0.42
const FADE := 0.18

var game: Node
var player: Node2D
var angle := 0.0
var t := 0.0
var color := Color(2.8, 0.85, 0.65)


func setup(g: Node, p: Node2D, a: float, col := Color(2.8, 0.85, 0.65)) -> void:
	game = g
	player = p
	angle = a
	color = col
	position = Vector2(640.0, 360.0)


func _process(delta: float) -> void:
	t += delta

	if t >= WARN and t < WARN + ACTIVE and player != null and is_instance_valid(player):
		if player.alive and player.invuln <= 0.0:
			var d: Vector2 = player.position - position
			var n := Vector2(cos(angle), sin(angle))
			if absf(d.cross(n)) < 12.0:
				game.player_hit()

	queue_redraw()
	if t >= WARN + ACTIVE + FADE:
		queue_free()


func _draw() -> void:
	var n := Vector2(cos(angle), sin(angle))
	var a := -n * 920.0
	var b := n * 920.0

	if t < WARN:
		var k := t / WARN
		draw_line(a, b, Color(color.r, color.g, color.b, 0.10 + 0.22 * k), 2.0, true)
		var pulse := 0.5 + 0.5 * sin(t * 24.0)
		draw_circle(a, 4.0 + 2.0 * pulse, Color(color.r, color.g, color.b, 0.9))
		draw_circle(b, 4.0 + 2.0 * pulse, Color(color.r, color.g, color.b, 0.9))
	elif t < WARN + ACTIVE:
		var w := 5.5 * (0.75 + 0.25 * sin(t * 60.0))
		draw_line(a, b, Color(color.r, color.g, color.b, 0.72), w, true)
		draw_line(a, b, Color(1.0, 1.0, 1.0, 0.55), maxf(w * 0.26, 1.0), true)
	else:
		var k := clampf((t - WARN - ACTIVE) / FADE, 0.0, 1.0)
		var w := 7.0 * (1.0 - k)
		draw_line(a, b, Color(color.r, color.g, color.b, 0.95 * (1.0 - k)), w, true)
