extends Node2D

# 多边形碎裂：把敌人的轮廓拆成一条条边，向外飞散并旋转、淡出。

var edges: Array = []
var color := Color(1, 1, 1)
var life := 0.0
var dur := 0.75
var tick := 0


func setup(points: PackedVector2Array, col: Color, center_pos: Vector2, power := 1.0) -> void:
	position = center_pos
	color = col
	for i in points.size():
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % points.size()]
		var mid := (a + b) * 0.5
		var d := mid.normalized() if mid.length() > 0.01 else Vector2.RIGHT
		edges.append({
			"a": a,
			"b": b,
			"off": Vector2.ZERO,
			"v": d * randf_range(90.0, 260.0) * power,
			"rot": 0.0,
			"spin": randf_range(-5.0, 5.0),
		})


func _process(delta: float) -> void:
	life += delta
	for e in edges:
		e["off"] = (e["off"] as Vector2) + (e["v"] as Vector2) * delta
		e["v"] = (e["v"] as Vector2) * 0.96
		e["rot"] = float(e["rot"]) + float(e["spin"]) * delta
	var k := clampf(life / dur, 0.0, 1.0)
	modulate.a = 1.0 - k * k
	tick += 1
	if tick % 2 == 0:
		queue_redraw()
	if life >= dur:
		queue_free()


func _draw() -> void:
	for e in edges:
		var a: Vector2 = (e["a"] as Vector2).rotated(float(e["rot"])) + (e["off"] as Vector2)
		var b: Vector2 = (e["b"] as Vector2).rotated(float(e["rot"])) + (e["off"] as Vector2)
		draw_line(a, b, color, 2.0, false)
