extends Node2D

# 轮廓闪裂：把多边形轮廓拆成边，向外甩出并自转淡出（0.35s）。
# 与 debris.gd 的分工：
#   debris  —— 0.75s 长命碎片、2px 描边，负责"之后还在飘"的残骸；
#   shatter —— 0.35s 短命高亮、~1px 细线、360~720px/s，负责击杀瞬间的炸裂。
# 每条边绕自身中点旋转（debris 是绕原点），看起来更像独立碎片而不是整体旋转。
#
# VISUAL V4 "Refined Neon"：
#   - 第一帧整组边闪白热（Bright 峰值 1.9，matte 峰值 1.2），随后落回强调色；
#   - 核心线 1.0px、辉光 2.4px 低 alpha，靠 bloom 而不是粗线；
#   - 边数上限保持 14，颜色在 setup() 缓存，_draw 不再做亮度运算。

const PEAK_BRIGHT := 1.9
const PEAK_MATTE := 1.2

var color := Palette.ROSE_HOT
var dur := 0.35
var life := 0.0
var tick := 0
var edges: Array = []

var _hot := Color()
var _glow := Color()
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


static func _hot_color(c: Color, peak: float) -> Color:
	var h := c.lerp(Palette.WHITE, 0.26)
	var m := _max_channel(h)
	if m <= 0.0:
		return h
	var target := minf(peak, maxf(m * 1.25, _max_channel(c) * 1.15))
	var k := target / m
	return Color(h.r * k, h.g * k, h.b * k, 1.0)


static func _white_at(peak: float) -> Color:
	var m := _max_channel(Palette.WHITE)
	if m <= 0.0:
		return Palette.WHITE
	var k := peak / m
	return Color(Palette.WHITE.r * k, Palette.WHITE.g * k, Palette.WHITE.b * k, 1.0)


func setup(points: PackedVector2Array, col: Color, center_pos: Vector2,
		power := 1.0) -> void:
	position = center_pos
	var peak := _peak_for(col)
	var base := _fit(col, peak)
	color = base
	_hot = _hot_color(base, peak)
	_glow = base
	_edge = _white_at(peak)
	var n := points.size()
	if n < 2:
		return
	# Solid plates now carry the debris read; keep only a few neon edge fragments.
	var count := mini(n, 9)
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
	# 白热边只允许存在一帧：前 50ms 每帧重绘，之后回到 30Hz。
	if life < 0.05 or tick % 2 == 0:
		queue_redraw()
	if life >= dur:
		queue_free()


func _draw() -> void:
	var t := clampf(life / dur, 0.0, 1.0)
	var fade := pow(1.0 - t, 1.8)
	var thin := 1.0 - 0.35 * t
	var first := _first_draw
	_first_draw = false

	if first:
		# 出生帧白色高光边：只画一层细线，不做辉光，读作"刚被打碎"。
		for e in edges:
			var m: Vector2 = (e["mid"] as Vector2) + (e["off"] as Vector2)
			var h: Vector2 = (e["half"] as Vector2).rotated(float(e["rot"])) * thin
			draw_line(m - h, m + h, Color(_edge.r, _edge.g, _edge.b, 0.95), 1.5, false)
		draw_circle(Vector2.ZERO, 4.0,
				Color(_edge.r, _edge.g, _edge.b, 0.85))
		return

	var hot := Color(_hot.r, _hot.g, _hot.b, fade * 0.92)
	var glow := Color(_glow.r, _glow.g, _glow.b, fade * 0.30)
	# 边少时补一层辉光；边多时单通道，控制 draw 数
	var two_pass := edges.size() <= 8
	for e in edges:
		var m: Vector2 = (e["mid"] as Vector2) + (e["off"] as Vector2)
		var h: Vector2 = (e["half"] as Vector2).rotated(float(e["rot"])) * thin
		if two_pass:
			draw_line(m - h, m + h, glow, 2.4, false)
		draw_line(m - h, m + h, hot, 1.0, false)
	# 中心余晖（1 次 draw）
	draw_circle(Vector2.ZERO, 7.0 * (1.0 - t) * (1.0 - t) + 1.0,
			Color(Palette.WHITE.r, Palette.WHITE.g, Palette.WHITE.b, fade * 0.30))
