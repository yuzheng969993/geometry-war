extends Node2D
class_name RingFx

# 扩散几何环：不是圆形，而是带顶点抖动的多边形。
# 边数由调用方决定——命中 4 边、击杀 6 边、精英 8~12 边、BOSS 24 边，
# 让不同量级的事件有不同的"形状语言"，而不是清一色的圆弧。
#
# VISUAL V4 "Refined Neon"：
#   - 两层描边：亮核心线 + 一圈极淡的外侧回声（不再画反向内环，减少噪声）；
#   - 线宽 1.2~1.6，核心色只对 Bright 层提升到 HDR 1.6~1.9，敌我共用同一套
#     但按传入色的亮度分档（matte 敌人 <=1.2，不发光）；
#   - 大半径环按 clamp(240/radius, 0.35, 1.0) 同时衰减 alpha 和线宽，
#     避免 500px 级的大环抢掉子弹和 BOSS 的视觉焦点；
#   - 顶点数组在 _ready 里一次性建好，_draw 只改数值不重建容器。

const PEAK_BRIGHT := 1.9
const PEAK_MATTE := 1.2
const RADIUS_FALLOFF := 240.0

var color := Palette.CYAN_SOFT
var max_radius := 70.0
var dur := 0.35
var sides := 6
var spin := 2.0
var soft_only := false
var life := 0.0
var tick := 0

var _core := Color()
var _echo_col := Color()
var _rk := 1.0
var _unit := PackedVector2Array()
var _outer := PackedVector2Array()
var _echo := PackedVector2Array()
var _built := false
var _soft: Sprite2D
static var _soft_tex: Texture2D = null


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


## 核心线：向白偏一点，并把峰值顶到该颜色所属亮度层的上限附近。
static func _core_color(c: Color, peak: float) -> Color:
	var h := c.lerp(Palette.WHITE, 0.24)
	var m := _max_channel(h)
	if m <= 0.0:
		return h
	var target := minf(peak, maxf(m * 1.25, _max_channel(c) * 1.15))
	var k := target / m
	return Color(h.r * k, h.g * k, h.b * k, 1.0)


func _ready() -> void:
	_build()
	# A blurred additive annulus behind the crisp polygon. The line work keeps
	# the shape identity; this layer gives it the volume the old wireframe
	# ring lacked under bloom.
	_soft = Sprite2D.new()
	_soft.texture = _soft_ring_texture()
	var sm := CanvasItemMaterial.new()
	sm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_soft.material = sm
	_soft.z_index = -1
	_soft.modulate = Color(_core.r, _core.g, _core.b, 0.42)
	add_child(_soft)


static func _soft_ring_texture() -> Texture2D:
	if _soft_tex != null:
		return _soft_tex
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var dx := (float(x) + 0.5) / float(n) * 2.0 - 1.0
			var dy := (float(y) + 0.5) / float(n) * 2.0 - 1.0
			var r := sqrt(dx * dx + dy * dy)
			var band := exp(-pow((r - 0.70) / 0.085, 2.0))
			var haze := smoothstep(0.64, 0.30, r) * 0.14
			var ang := atan2(dy, dx)
			var vary := 0.90 + 0.10 * sin(ang * 7.0 + 0.7)
			var a := clampf((band * 0.86 + haze) * vary, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_soft_tex = ImageTexture.create_from_image(img)
	return _soft_tex


func _build() -> void:
	if _built:
		return
	var peak := _peak_for(color)
	var base := _fit(color, peak)
	_core = _core_color(base, peak)
	_echo_col = base
	_rk = clampf(RADIUS_FALLOFF / maxf(max_radius, 1.0), 0.35, 1.0)
	var n := maxi(sides, 3)
	var amp := 0.12 if n <= 6 else 0.065
	_unit.resize(n + 1)
	for i in n:
		var ang := TAU * float(i) / float(n)
		_unit[i] = Vector2(cos(ang), sin(ang)) * randf_range(1.0 - amp, 1.0 + amp)
	_unit[n] = _unit[0]
	_outer.resize(n + 1)
	_echo.resize(n + 1)
	_built = true


func _process(delta: float) -> void:
	life += delta
	tick += 1
	rotation += spin * delta
	if _soft != null:
		var t := clampf(life / maxf(dur, 0.001), 0.0, 1.0)
		var r := max_radius * ease(t, 0.35)
		var a := pow(1.0 - t, 1.25) * 0.92 * _rk
		_soft.scale = Vector2.ONE * (r * 2.0 / 128.0)
		# Small hit/kill rings get a broad volumetric band; 300px+ events stay
		# background punctuation so they do not swallow the play field.
		var soft_a := a * (0.62 if max_radius <= 160.0 else 0.46 * _rk)
		_soft.modulate = Color(_core.r, _core.g, _core.b, soft_a)
	if tick % 2 == 0:
		queue_redraw()
	if life >= dur:
		queue_free()


func _draw() -> void:
	if not _built:
		return
	var t := clampf(life / maxf(dur, 0.001), 0.0, 1.0)
	var r := max_radius * ease(t, 0.35)
	var a := pow(1.0 - t, 1.25) * 0.92 * _rk
	for i in _unit.size():
		var p := _unit[i] * r
		_outer[i] = p
		_echo[i] = p * 1.055
	# Explosion rings use only the soft annulus; a crisp polygon on top would
	# drag the effect back to wireframe. Impact/pickup rings keep the line.
	if soft_only:
		return
	# 外侧回声：宽而极淡，代替 V3 的反向内环，读作"辉光"而不是第二根线
	draw_polyline(_echo, Color(_echo_col.r, _echo_col.g, _echo_col.b, a * 0.20),
			lerpf(2.2, 3.4, _rk), false)
	# 核心线：细、亮、稳定，HDR 核心负责 bloom
	draw_polyline(_outer, Color(_core.r, _core.g, _core.b, a),
			lerpf(1.15, 1.55, _rk), false)
