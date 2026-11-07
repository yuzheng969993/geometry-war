extends Node2D

# 放射尖刺：从中心向外炸开的锐利光线，尖端带亮点。
# 用于 BOSS 死亡、大招、波次清场——给"爆炸"一个方向性的、几何化的轮廓，
# 而不是又一层圆。

var color := Color(1, 1, 1)
var rays := 12
var max_len := 160.0
var dur := 0.45
var life := 0.0
var angles: Array[float] = []
var lens: Array[float] = []


func setup(col: Color, n := 12, length := 160.0, duration := 0.45) -> void:
	color = col
	rays = n
	max_len = length
	dur = duration


func _ready() -> void:
	for i in rays:
		angles.append(TAU * float(i) / float(rays) + randf_range(-0.10, 0.10))
		lens.append(randf_range(0.62, 1.0))


func _process(delta: float) -> void:
	life += delta
	queue_redraw()
	if life >= dur:
		queue_free()


func _draw() -> void:
	var t := clampf(life / maxf(dur, 0.001), 0.0, 1.0)
	var k := 1.0 - pow(1.0 - t, 2.6)
	var fade := 1.0 - t
	for i in rays:
		var a := angles[i]
		var dir := Vector2(cos(a), sin(a))
		var l := max_len * lens[i] * k
		var inner := l * 0.42
		draw_line(dir * inner, dir * l, Color(color.r, color.g, color.b, fade * 0.55), 1.8, false)
		if rays <= 16:
			draw_circle(dir * l, 2.2 * fade + 0.4, Color(color.r, color.g, color.b, fade))
