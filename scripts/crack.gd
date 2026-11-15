extends Node2D

# 命中/死亡裂纹：5~8 条带随机折角的多段折线从中心向外炸开（每条 3~4 段）。
# 几何在 setup() 时一次性生成，绘制只做整体缩放；每 2 帧重绘。
# 生命周期 0.20~0.27s；并发由 Fx.crack() 的预算控制。
#
# VISUAL V4 "Refined Neon"：
#   - 核心折线细 1.2px、峰值按亮度层分档（Bright 1.9 / matte 1.2）；
#   - 中心改为白热小核（Bloom 的锚点），不再是低 alpha 灰点；
#   - 缩放后的点写进一个复用的 PackedVector2Array，_draw 不分配数组。

const PEAK_BRIGHT := 1.9
const PEAK_MATTE := 1.2

var color := Palette.ROSE_HOT
var size := 1.0
var dur := 0.24
var life := 0.0
var tick := 0
var lines: Array = []

var _hot := Color()
var _glow := Color()
var _white := Color()
var _tmp := PackedVector2Array()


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
	var target := minf(peak, maxf(m * 1.25, _max_channel(c) * 1.16))
	var k := target / m
	return Color(h.r * k, h.g * k, h.b * k, 1.0)


static func _white_at(peak: float) -> Color:
	var m := _max_channel(Palette.WHITE)
	if m <= 0.0:
		return Palette.WHITE
	var k := peak / m
	return Color(Palette.WHITE.r * k, Palette.WHITE.g * k, Palette.WHITE.b * k, 1.0)


func setup(col: Color, scale_size := 1.0) -> void:
	var peak := _peak_for(col)
	var base := _fit(col, peak)
	color = base
	_hot = _hot_color(base, peak)
	_glow = base
	_white = _white_at(peak)
	size = maxf(scale_size, 0.2)
	dur = randf_range(0.20, 0.27)
	var n := randi_range(5, 8)
	for i in n:
		var ang := TAU * float(i) / float(n) + randf_range(-0.32, 0.32)
		var pts := PackedVector2Array([Vector2.ZERO])
		var p := Vector2.ZERO
		var step := randf_range(15.0, 26.0) * size
		var segs := randi_range(3, 4)
		for j in segs:
			# 每段拐一个随机折角：几何霓虹的"碎裂纹"不是直线放射
			ang += randf_range(-0.5, 0.5)
			p += Vector2(cos(ang), sin(ang)) * step * randf_range(0.72, 1.3)
			pts.append(p)
		lines.append({
			"pts": pts,
			"k": randf_range(0.55, 1.0),
			"w": randf_range(0.7, 1.15),
		})


func _process(delta: float) -> void:
	life += delta
	tick += 1
	if tick % 2 == 0:
		queue_redraw()
	if life >= dur:
		queue_free()


func _draw() -> void:
	var t := clampf(life / maxf(dur, 0.001), 0.0, 1.0)
	var grow := ease(t, 0.20)
	var fade := pow(1.0 - t, 1.5)
	var hot := Color(_hot.r, _hot.g, _hot.b, fade)
	var glow := Color(_glow.r, _glow.g, _glow.b, fade * 0.20)
	for l in lines:
		var base: PackedVector2Array = l["pts"]
		if _tmp.size() != base.size():
			_tmp.resize(base.size())
		var gk: float = grow * float(l["k"])
		for i in base.size():
			_tmp[i] = base[i] * gk
		var w := float(l["w"])
		draw_polyline(_tmp, glow, 3.2 * size * w, false)
		draw_polyline(_tmp, hot, 1.2 * size * w, false)
	# 白热中心：Bloom 的锚点，半径随寿命收缩。
	draw_circle(Vector2.ZERO, (1.6 + 3.2 * (1.0 - t)) * size,
			Color(_white.r, _white.g, _white.b, fade * 0.55))
