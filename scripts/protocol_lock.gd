extends Node2D

# 协议/换装"锁定盖章"：多边形从 1.6R 快速收拢到 0.6R，带顶点抖动 + 反向内环，
# 收拢途中中心十字闪一下。和 ring.gd 的向外扩散相反——这是"往里扣"，
# 读作确认/盖章，而不是爆炸。
# 生命周期 0.35s；几何每 2 帧重建一次；draw <= 6 次；单节点无子节点。
# process_mode = ALWAYS：暂停菜单里换装时也能播放。
# 并发由 Fx.protocol_lock() 的 fx_lock 预算控制。
#
# VISUAL V4 "Refined Neon"：单一强调色 + 细环；中心白闪压到 V3 的 ~70%，
# 取消大范围亮斑，只保留十字/中心点作为 Bloom 锚点。

const BASE_R := 44.0
const PEAK_BRIGHT := 1.9
const PEAK_MATTE := 1.2

var color := Palette.AMBER
var sides := 6
var dur := 0.35
var life := 0.0
var tick := 0
var rot := 0.0
var jitter: Array[float] = []

var _hot := Color()
var _echo_col := Color()
var _white := Color()
var _outer := PackedVector2Array()
var _inner := PackedVector2Array()
var _cross := PackedVector2Array()
var _diag := PackedVector2Array()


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
	var h := c.lerp(Palette.WHITE, 0.22)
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


func setup(col: Color, n := 6) -> void:
	var peak := _peak_for(col)
	var base := _fit(col, peak)
	color = base
	_hot = _hot_color(base, peak)
	_echo_col = base
	_white = _white_at(peak)
	sides = maxi(n, 3)
	for i in sides:
		jitter.append(randf_range(0.94, 1.06))
	_outer.resize(sides + 1)
	_inner.resize(sides + 1)
	_cross.resize(4)
	_diag.resize(4)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	life += delta
	tick += 1
	# 转速随收拢一起衰减，停下来时正好"落印"
	rot += 3.0 * (1.0 - clampf(life / maxf(dur, 0.001), 0.0, 1.0)) * delta
	if tick % 2 == 0:
		queue_redraw()
	if life >= dur:
		queue_free()


func _draw() -> void:
	var t := clampf(life / maxf(dur, 0.001), 0.0, 1.0)
	# 前段收得快、尾段阻尼，末端再回弹一丝，像印章压下去又弹起
	var lock := 1.0 - pow(1.0 - t, 3.4)
	var r := BASE_R * lerpf(1.6, 0.6, lock)
	if t > 0.58:
		r *= 1.0 - 0.055 * sin((t - 0.58) / 0.42 * PI)
	var fade := 1.0 - t * t * t
	var n := sides
	for i in n + 1:
		var idx := i % n
		var ang := TAU * float(idx) / float(n) + rot
		_outer[i] = Vector2(cos(ang), sin(ang)) * r * jitter[idx]
	# 外圈：极淡柔光 + 细亮线（2 draw）
	draw_polyline(_outer, Color(_hot.r, _hot.g, _hot.b, fade * 0.18),
			3.2 * fade + 1.0, false)
	draw_polyline(_outer, Color(_hot.r, _hot.g, _hot.b, fade),
			1.2 + 0.4 * fade, false)

	# 反向内环，和 ring.gd 的形状语言保持一致（1 draw）
	for i in n + 1:
		var idx := i % n
		var ang := -TAU * float(idx) / float(n) - rot * 1.7 + 0.35
		_inner[i] = Vector2(cos(ang), sin(ang)) * r * 0.60 * jitter[(idx + 2) % n]
	draw_polyline(_inner, Color(_echo_col.r, _echo_col.g, _echo_col.b, fade * 0.30),
			1.0, false)

	# 中心十字闪：峰值落在收缩后段，确认"扣上了"（1 draw）
	var ct := clampf(t / 0.45, 0.0, 1.0)
	var ca := ct * pow(1.0 - t, 1.2) * 0.42
	var cross := lerpf(24.0, 7.0, lock)
	_cross[0] = Vector2(-cross, 0.0)
	_cross[1] = Vector2(cross, 0.0)
	_cross[2] = Vector2(0.0, -cross)
	_cross[3] = Vector2(0.0, cross)
	draw_multiline(_cross, Color(_white.r, _white.g, _white.b, ca), 1.4, false)

	# 45° 短十字，让十字更像一个"印记"（1 draw，压得很淡）
	var d := cross * 0.55
	_diag[0] = Vector2(-d, -d)
	_diag[1] = Vector2(d, d)
	_diag[2] = Vector2(-d, d)
	_diag[3] = Vector2(d, -d)
	draw_multiline(_diag, Color(_hot.r, _hot.g, _hot.b, ca * 0.28), 1.0, false)

	# 中心余晖（1 draw）
	draw_circle(Vector2.ZERO, 1.6 + 2.2 * ca,
			Color(_white.r, _white.g, _white.b, ca * 0.42))
