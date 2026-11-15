extends Node2D

# 放射尖刺：从中心向外炸开的锐利光线，尖端带亮点。
# 用于 BOSS 死亡、大招、波次清场——给"爆炸"一个方向性的、几何化的轮廓，
# 而不是又一层圆。
#
# VISUAL V4 "Refined Neon"：
#   - 细光线 1.35px + 更亮的白热尖端，靠方向和对比取胜，不靠加粗；
#   - 颜色按亮度层缓存（Bright 峰值 1.9，matte 1.2），setup 后不再计算；
#   - 线段写进复用的 PackedVector2Array，_draw 不分配数组；
#   - 射线数量仍由工厂层 ×0.72，保持 V3 的密度预算。

const PEAK_BRIGHT := 1.9
const PEAK_MATTE := 1.2

var color := Palette.AMBER
var rays := 9
var max_len := 160.0
var dur := 0.45
var life := 0.0
var tick := 0
var angles: Array[float] = []
var lens: Array[float] = []

var _core := Color()
var _tip := Color()
var _seg := PackedVector2Array()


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


static func _hot(c: Color, peak: float, mix: float) -> Color:
	var h := c.lerp(Palette.WHITE, mix)
	var m := _max_channel(h)
	if m <= 0.0:
		return h
	var target := minf(peak, maxf(m * 1.25, _max_channel(c) * 1.15))
	var k := target / m
	return Color(h.r * k, h.g * k, h.b * k, 1.0)


func setup(col: Color, n := 9, length := 160.0, duration := 0.45) -> void:
	var peak := _peak_for(col)
	var base := _fit(col, peak)
	color = base
	_core = _hot(base, peak, 0.20)
	_tip = _hot(base, peak, 0.62)
	rays = maxi(4, n)
	max_len = length
	dur = duration
	angles.clear()
	lens.clear()
	for i in rays:
		angles.append(TAU * float(i) / float(rays) + randf_range(-0.10, 0.10))
		lens.append(randf_range(0.62, 1.0))
	_seg.resize(rays * 2)


func _process(delta: float) -> void:
	life += delta
	tick += 1
	if tick % 2 == 0:
		queue_redraw()
	if life >= dur:
		queue_free()


func _draw() -> void:
	var t := clampf(life / maxf(dur, 0.001), 0.0, 1.0)
	var k := 1.0 - pow(1.0 - t, 2.6)
	var fade := 1.0 - t
	# 所有射线的颜色/宽度一致 → 一次 draw_multiline，取代逐根 draw_line。
	for i in rays:
		var dir := Vector2(cos(angles[i]), sin(angles[i]))
		var l := max_len * lens[i] * k
		_seg[i * 2] = dir * (l * 0.42)
		_seg[i * 2 + 1] = dir * l
	draw_multiline(_seg, Color(_core.r, _core.g, _core.b, fade * 0.55), 1.35, false)
	if rays <= 16:
		var tip_a := fade * 0.92
		for i in rays:
			var dir := Vector2(cos(angles[i]), sin(angles[i]))
			draw_circle(dir * max_len * lens[i] * k, 1.5 * fade + 0.35,
					Color(_tip.r, _tip.g, _tip.b, tip_a))
