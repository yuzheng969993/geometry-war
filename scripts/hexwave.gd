extends Node2D

# 锯齿多边形冲击环：与圆形冲击波错开，用在精英/BOSS 死亡。
#
# VISUAL V4 "Refined Neon"：
#   - 细核心线 1.5px + 一圈极淡外回声，替代 V3 的粗单线；
#   - 大半径环按 clamp(240/radius, 0.35, 1.0) 衰减 alpha，避免 300px 环抢焦点；
#   - 顶点写进复用的数组，_draw 只更新数值。

const PEAK_BRIGHT := 1.9
const PEAK_MATTE := 1.2

var color := Palette.ROSE
var radius := 120.0
var dur := 0.55
var sides := 8
var t := 0.0
var tick := 0
var jitter: Array = []

var _core := Color()
var _echo_col := Color()
var _rk := 1.0
var _pts := PackedVector2Array()
var _echo := PackedVector2Array()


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


static func _hot(c: Color, peak: float) -> Color:
	var h := c.lerp(Palette.WHITE, 0.22)
	var m := _max_channel(h)
	if m <= 0.0:
		return h
	var target := minf(peak, maxf(m * 1.25, _max_channel(c) * 1.15))
	var k := target / m
	return Color(h.r * k, h.g * k, h.b * k, 1.0)


func setup(r: float, col: Color, n := 8, duration := 0.55) -> void:
	radius = r
	var peak := _peak_for(col)
	var base := _fit(col, peak)
	color = base
	_core = _hot(base, peak)
	_echo_col = base
	_rk = clampf(240.0 / maxf(radius, 1.0), 0.35, 1.0)
	sides = maxi(n, 3)
	dur = duration
	for i in sides:
		jitter.append(randf_range(-0.10, 0.10))
	_pts.resize(sides + 1)
	_echo.resize(sides + 1)


func _process(delta: float) -> void:
	t += delta
	tick += 1
	if tick % 2 == 0:
		queue_redraw()
	if t >= dur:
		queue_free()


func _draw() -> void:
	var k := clampf(t / maxf(dur, 0.001), 0.0, 1.0)
	var r := radius * ease(k, 0.40)
	var a := (1.0 - k) * 0.85 * _rk
	var n := sides
	for i in n + 1:
		var idx := i % n
		var ang := TAU * float(idx) / float(n) + float(jitter[idx])
		var wob := 1.0 + 0.10 * sin(float(idx) * 2.3 + t * 14.0) * (1.0 - k)
		var p := Vector2(cos(ang), sin(ang)) * r * wob
		_pts[i] = p
		_echo[i] = p * 1.045
	draw_polyline(_echo, Color(_echo_col.r, _echo_col.g, _echo_col.b, a * 0.20),
			3.2, true)
	draw_polyline(_pts, Color(_core.r, _core.g, _core.b, a), 1.5, true)
