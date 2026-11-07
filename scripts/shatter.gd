extends Node2D

# 轮廓闪裂：把多边形轮廓拆成边，向外甩出并自转淡出（0.35s）。
# 与 debris.gd 的分工：
#   debris  —— 0.75s 长命碎片、2px 描边，负责"之后还在飘"的残骸；
#   shatter —— 0.35s 短命高亮、~1.2px 细线、360~720px/s，负责击杀瞬间的炸裂。
# 每条边绕自身中点旋转（debris 是绕原点），看起来更像独立碎片而不是整体旋转。
# draw 开销：<= 20 条边，双通道时 2 * n + 1 <= 21 次。

var color := Color(1, 1, 1)
var dur := 0.35
var life := 0.0
var tick := 0
var edges: Array = []


func setup(points: PackedVector2Array, col: Color, center_pos: Vector2,
		power := 1.0) -> void:
	position = center_pos
	color = col
	var n := points.size()
	if n < 2:
		return
	# 硬上限 20 条边，保证 draw 调用数不超过 21
	var count := mini(n, 20)
	var stride := float(n) / float(count)
	for j in count:
		var i := int(j * stride) % n
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % n]
		var mid := (a + b) * 0.5
		var dir := mid.normalized() if mid.length() > 0.01 else Vector2.RIGHT
		edges.append({
			"mid": mid,
			"half": (b - a) * 0.5,
			"off": Vector2.ZERO,
			"v": dir * randf_range(360.0, 720.0) * power,
			"rot": 0.0,
			"spin": randf_range(-10.0, 10.0),
		})


func _process(delta: float) -> void:
	life += delta
	var damp := exp(-5.0 * delta)
	for e in edges:
		e["off"] = (e["off"] as Vector2) + (e["v"] as Vector2) * delta
		e["v"] = (e["v"] as Vector2) * damp
		e["rot"] = float(e["rot"]) + float(e["spin"]) * delta
	tick += 1
	if tick % 2 == 0:
		queue_redraw()
	if life >= dur:
		queue_free()


func _draw() -> void:
	var t := clampf(life / dur, 0.0, 1.0)
	var fade := pow(1.0 - t, 1.8)
	var thin := 1.0 - 0.35 * t
	# HDR 提亮但不越过 2.6 上限
	var hot := Color(
		minf(color.r * 1.3, 2.6),
		minf(color.g * 1.3, 2.6),
		minf(color.b * 1.3, 2.6), fade)
	var glow := Color(color.r, color.g, color.b, fade * 0.45)
	# 边少时补一层柔光；边多时单通道，控制 draw 数
	var two_pass := edges.size() <= 10
	for e in edges:
		var m: Vector2 = (e["mid"] as Vector2) + (e["off"] as Vector2)
		var h: Vector2 = (e["half"] as Vector2).rotated(float(e["rot"])) * thin
		if two_pass:
			draw_line(m - h, m + h, glow, 3.0, false)
		draw_line(m - h, m + h, hot, 1.2, false)
	# 中心余晖（1 次 draw）
	draw_circle(Vector2.ZERO, 10.0 * (1.0 - t) * (1.0 - t) + 1.0,
			Color(1.0, 1.0, 1.0, fade * 0.55))
