extends Node2D

# Fx.impact() 的绘制节点：一次命中反馈，单节点、无粒子系统。
#   - 白热中心（Bright 层可到 HDR 1.8，matte 层 <=1.2）
#   - 3~5 根带方向的彩色火花
#   - 一圈 4 边细环
# draw 次数 6~8（环 1 + 火花 3~5 + 中心 2），寿命 0.19~0.22s。
# 由 Fx.impact() 的 fx_impact 预算（并发 12 / 60 次每秒）控制。

const PEAK_BRIGHT := 1.9
const PEAK_MATTE := 1.2

var color := Palette.BULLET
var power := 1.0
var dur := 0.20
var life := 0.0

var _core := Color()
var _white := Color()
var _spark_col := Color()
var _ring_col := Color()
var _ring_r := 19.0
var _unit := PackedVector2Array()
var _ring := PackedVector2Array()
var _sparks: Array = []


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
	var target := minf(peak, maxf(m * 1.25, _max_channel(c) * 1.18))
	var k := target / m
	return Color(h.r * k, h.g * k, h.b * k, 1.0)


static func _white_hot(peak: float) -> Color:
	var m := _max_channel(Palette.WHITE)
	var k := peak / m
	return Color(Palette.WHITE.r * k, Palette.WHITE.g * k, Palette.WHITE.b * k, 1.0)


func setup(col: Color, p := 1.0, aim := Vector2.ZERO) -> void:
	power = clampf(p, 0.5, 2.0)
	var peak := _peak_for(col)
	color = _fit(col, peak)
	_core = _hot(color, peak, 0.30)
	_white = _white_hot(peak)
	_spark_col = _hot(color, peak, 0.08)
	_ring_col = _hot(color, peak, 0.18)
	_ring_r = 13.0 + 6.0 * power
	dur = 0.14 + 0.015 * power

	# 4 边环的顶点缓存；_draw 里只缩放，不重新分配数组。
	_unit = PackedVector2Array([
		Vector2(1.0, 0.0), Vector2(0.0, 1.0),
		Vector2(-1.0, 0.0), Vector2(0.0, -1.0), Vector2(1.0, 0.0),
	])
	_ring = _unit.duplicate()

	# 火花朝向：有射击方向时向前方锥形散开，否则均匀散射。
	var aimed := aim.length_squared() > 0.0001
	var base := aim.angle() if aimed else randf() * TAU
	var n := randi_range(3, 5)
	for i in n:
		var ang := (base + randf_range(-0.95, 0.95)) if aimed \
				else (TAU * float(i) / float(n) + randf_range(-0.35, 0.35))
		_sparks.append({
			"d": Vector2(cos(ang), sin(ang)),
			"speed": randf_range(55.0, 110.0) * power,
			"len": randf_range(4.0, 8.0) * power,
			"w": randf_range(1.0, 1.5),
		})


func _process(delta: float) -> void:
	life += delta
	queue_redraw()
	if life >= dur:
		queue_free()


func _draw() -> void:
	var t := clampf(life / maxf(dur, 0.001), 0.0, 1.0)
	var fade := pow(1.0 - t, 1.6)
	var travel := pow(t, 0.55)

	var rr := _ring_r * (0.30 + 0.70 * ease(t, 0.40))
	for i in _unit.size():
		_ring[i] = _unit[i] * rr
	draw_polyline(_ring, Color(_ring_col.r, _ring_col.g, _ring_col.b, fade * 0.80),
			1.3, false)

	for s in _sparks:
		var d: Vector2 = s["d"]
		var dist: float = float(s["speed"]) * travel
		var p0 := d * (dist * 0.55)
		var p1 := d * (dist + float(s["len"]) * (1.0 - 0.35 * t))
		if power >= 0.9:
			draw_line(p0, p1, Color(_spark_col.r, _spark_col.g, _spark_col.b,
					fade * 0.16), float(s["w"]) + 2.2, true)
		draw_line(p0, p1, Color(_spark_col.r, _spark_col.g, _spark_col.b, fade * 0.90),
				float(s["w"]), true)

	var cr := (1.6 + 2.8 * power) * (1.0 - t) + 0.4
	var glare := (9.0 + 8.0 * power) * (1.0 - t * 0.55)
	var gc := Color(_white.r, _white.g, _white.b, fade * 0.46)
	draw_line(Vector2(-glare, 0.0), Vector2(glare, 0.0), gc, 1.0, true)
	draw_line(Vector2(0.0, -glare * 0.58), Vector2(0.0, glare * 0.58),
			Color(gc.r, gc.g, gc.b, gc.a * 0.45), 1.0, true)
	draw_circle(Vector2.ZERO, cr * 3.1, Color(_core.r, _core.g, _core.b, fade * 0.10))
	draw_circle(Vector2.ZERO, cr * 2.1, Color(_core.r, _core.g, _core.b, fade * 0.22))
	draw_circle(Vector2.ZERO, cr, Color(_white.r, _white.g, _white.b, fade * 0.96))
