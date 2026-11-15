extends Node2D

# 电弧：主路径 + 两段分叉，抖动；用于穿透弹的连锁视觉。
# 抖动按 40Hz 重建（不是每帧），并发数量有上限。
#
# VISUAL V4 "Refined Neon"：
#   - 细白芯 + 彩色辉光：核心只 1.5px，向白偏 55%，Bright 色峰值 1.6~1.9，
#     依靠 bloom 形成"电"的亮度，而不是把整条线加粗；
#   - 分叉保持 2 条（V3 已从 3 收紧），70ms 全局节流仍在 Fx.lightning()；
#   - 颜色在 setup() 只算一次，_draw 只改 alpha，不在每帧做亮度计算。

const PEAK_BRIGHT := 1.9
const PEAK_MATTE := 1.2

var a := Vector2.ZERO
var b := Vector2.ZERO
var color := Palette.CYAN_SOFT
var life := 0.0
var dur := 0.18
var paths: Array = []
var rebuild_t := 0.0

var _core := Color()
var _glow := Color()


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
	var target := minf(peak, maxf(m * 1.25, _max_channel(c) * 1.16))
	var k := target / m
	return Color(h.r * k, h.g * k, h.b * k, 1.0)


func setup(pa: Vector2, pb: Vector2, col: Color) -> void:
	a = pa
	b = pb
	var peak := _peak_for(col)
	_glow = _fit(col, peak)
	_core = _hot(col, peak, 0.55)
	_build()


func _build() -> void:
	paths.clear()
	var main := PackedVector2Array()
	var n := 9
	var d := b - a
	var normal := d.normalized().orthogonal()
	for i in n + 1:
		var k := float(i) / float(n)
		var p := a + d * k
		if i > 0 and i < n:
			p += normal * randf_range(-22.0, 22.0)
		main.append(p)
	paths.append(main)

	# 2 条分叉是上限：再多会读成噪声，也拉高同屏 draw。
	for bi in 2:
		var idx := randi_range(2, main.size() - 3)
		var origin: Vector2 = main[idx]
		var fwd := (main[idx + 1] - main[idx]).normalized()
		var side := fwd.orthogonal() * (1.0 if randf() < 0.5 else -1.0)
		var branch := PackedVector2Array([origin])
		var p := origin
		for j in 4:
			p += fwd * randf_range(4.0, 10.0) + side * randf_range(5.0, 13.0)
			branch.append(p)
		paths.append(branch)


func _process(delta: float) -> void:
	life += delta
	if life >= dur:
		queue_free()
		return
	rebuild_t += delta
	if rebuild_t >= 0.025:
		rebuild_t = 0.0
		_build()
		queue_redraw()


func _draw() -> void:
	var fade := clampf(1.0 - life / dur, 0.0, 1.0)
	var glow_a := 0.32 * fade
	# Wide soft sheath + tighter glow + white core: reads as plasma instead of
	# a hairline scribble over the play field.
	for path in paths:
		draw_polyline(path, Color(_glow.r, _glow.g, _glow.b, glow_a * 0.28),
				13.0, true)
	for path in paths:
		draw_polyline(path, Color(_glow.r, _glow.g, _glow.b, glow_a), 4.0, true)
	for path in paths:
		draw_polyline(path, Color(_core.r, _core.g, _core.b, fade * 0.95), 1.5, true)
