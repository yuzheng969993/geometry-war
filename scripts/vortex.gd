extends Node2D

# 黑洞内爆：旋转弧线向内收束 + 螺旋吸入的光点，用于精英/BOSS 死亡。
#
# VISUAL V4 "Refined Neon"：
#   - 3 层细弧（1.4px）+ 一个白热中心点，靠向心运动和白芯制造深度；
#   - 颜色按亮度层缓存（Bright 1.9 / matte 1.2），绘制时只改 alpha；
#   - 光点 10 个，V3 的密度预算不变。

const PEAK_BRIGHT := 1.9
const PEAK_MATTE := 1.2

var color := Palette.VIOLET
var max_radius := 90.0
var dur := 0.55
var t := 0.0
var tick := 0

var _core := Color()
var _glow := Color()
var _white := Color()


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
	var h := c.lerp(Palette.WHITE, 0.20)
	var m := _max_channel(h)
	if m <= 0.0:
		return h
	var target := minf(peak, maxf(m * 1.25, _max_channel(c) * 1.15))
	var k := target / m
	return Color(h.r * k, h.g * k, h.b * k, 1.0)


func setup(radius: float, col: Color, duration := 0.55) -> void:
	max_radius = radius
	var peak := _peak_for(col)
	_glow = _fit(col, peak)
	_core = _hot(_glow, peak)
	var wm := _max_channel(Palette.WHITE)
	_white = Color(Palette.WHITE.r * peak / wm, Palette.WHITE.g * peak / wm,
			Palette.WHITE.b * peak / wm, 1.0)
	dur = duration


func _process(delta: float) -> void:
	t += delta
	tick += 1
	if tick % 2 == 0:
		queue_redraw()
	if t >= dur:
		queue_free()


func _draw() -> void:
	var k := clampf(t / dur, 0.0, 1.0)
	var shrink := 1.0 - ease(k, 0.5)
	var inner := clampf((0.5 - k) * 2.0, 0.0, 1.0)
	for layer in 3:
		var r := max_radius * shrink * (1.0 - 0.16 * layer) + 4.0
		var a0 := t * (6.0 + 2.0 * layer) + TAU * layer / 3.0
		var a := (0.55 - 0.10 * layer) * (1.0 - k)
		# 内层弧更亮，收束时读作"中心在吸东西"
		var c := _core if layer == 2 else _glow
		draw_arc(Vector2.ZERO, r, a0, a0 + 2.1, 24,
				Color(c.r, c.g, c.b, a), 1.4, true)
	for i in 10:
		var ang := TAU * float(i) / 10.0 + t * 5.0
		var rr := max_radius * shrink * (0.25 + 0.75 * fmod(float(i) / 10.0 + t * 1.6, 1.0))
		draw_circle(Vector2(cos(ang), sin(ang)) * rr, 1.5,
				Color(_glow.r, _glow.g, _glow.b, 0.50 * (1.0 - k)))
	# 白热中心：内爆的亮度锚点（1 draw）
	draw_circle(Vector2.ZERO, 1.2 + 2.4 * (1.0 - k) * inner,
			Color(_white.r, _white.g, _white.b, 0.55 * (1.0 - k)))
