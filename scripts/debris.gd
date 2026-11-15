extends Node2D

# 多边形碎裂：把敌人的轮廓拆成一条条边，向外飞散并旋转、淡出。
#
# VISUAL V4 "Refined Neon"：
#   - 残骸主体仍是中性 Matte 层：TEXT_DIM 打底、保留 30% 原色亮度线索；
#   - 出生第一帧描边闪白热（1 帧，Bright 色 1.9 / matte 1.2），
#     让 6~10 块碎片在击杀瞬间有清晰的"断口"，之后回到灰蓝残骸；
#   - 峰值/颜色在 setup() 缓存；前 50ms 每帧重绘，之后 30Hz，控制 draw。

const PEAK_BRIGHT := 1.9
const PEAK_MATTE := 1.2

var edges: Array = []
var color := Palette.ROSE_DIM
var life := 0.0
var dur := 0.75
var tick := 0

var _edge := Color()
var _first_draw := true


static func _max_channel(c: Color) -> float:
	return maxf(c.r, maxf(c.g, c.b))


static func _peak_for(c: Color) -> float:
	return PEAK_BRIGHT if _max_channel(c) > 0.9 else PEAK_MATTE


static func _fit(c: Color, peak: float) -> Color:
	var m := _max_channel(c)
	if m > peak and m > 0.0:
		var k := peak / m
		return Color(c.r * k, c.g * k, c.b * k, c.a)
	return c


static func _white_at(peak: float) -> Color:
	var m := _max_channel(Palette.WHITE)
	if m <= 0.0:
		return Palette.WHITE
	var k := peak / m
	return Color(Palette.WHITE.r * k, Palette.WHITE.g * k, Palette.WHITE.b * k, 1.0)


func setup(points: PackedVector2Array, col: Color, center_pos: Vector2, power := 1.0) -> void:
	position = center_pos
	var peak := _peak_for(col)
	# 中性残骸：TEXT_DIM 为底，保留 30% 原色亮度线索，不再整块敌我色。
	color = _fit(Palette.TEXT_DIM.lerp(_fit(col, peak), 0.30), peak)
	color.a = 0.65
	_edge = _white_at(peak)
	# Blender hulls can carry 200+ points; cap debris edges so a boss death
	# does not spawn hundreds of line fragments. Sampling keeps the silhouette.
	var n := points.size()
	var count := mini(n, 24)
	var stride := float(n) / float(maxi(count, 1))
	for j in count:
		var i := int(j * stride) % n
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + int(stride)) % n] if n > count else points[(i + 1) % n]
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
	if life < 0.05 or tick % 2 == 0:
		queue_redraw()
	if life >= dur:
		queue_free()


func _draw() -> void:
	var first := _first_draw
	_first_draw = false
	if first:
		# 白热断口：只存在一帧，宽度略粗于常态线，给碎片一个清晰的出生边。
		for e in edges:
			var a: Vector2 = (e["a"] as Vector2).rotated(float(e["rot"])) + (e["off"] as Vector2)
			var b: Vector2 = (e["b"] as Vector2).rotated(float(e["rot"])) + (e["off"] as Vector2)
			draw_line(a, b, Color(_edge.r, _edge.g, _edge.b, 0.95), 2.0, false)
		return
	for e in edges:
		var a: Vector2 = (e["a"] as Vector2).rotated(float(e["rot"])) + (e["off"] as Vector2)
		var b: Vector2 = (e["b"] as Vector2).rotated(float(e["rot"])) + (e["off"] as Vector2)
		draw_line(a, b, color, 1.6, false)
