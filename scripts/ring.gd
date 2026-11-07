extends Node2D
class_name RingFx

# 扩散几何环：不是圆形，而是带顶点抖动的多边形，外加一层反向旋转的内环。
# 边数由调用方决定——命中 4 边、击杀 6 边、精英 8~12 边、BOSS 24 边，
# 让不同量级的事件有不同的"形状语言"，而不是清一色的圆弧。

var color := Color(1, 1, 1)
var max_radius := 70.0
var dur := 0.35
var sides := 6
var spin := 2.0
var life := 0.0
var tick := 0
var jitter: Array[float] = []


func _ready() -> void:
	# 边数越多越接近正多边形，少边的才允许明显碎裂感
	var amp := 0.14 if sides <= 6 else 0.07
	for i in maxi(sides, 3):
		jitter.append(randf_range(1.0 - amp, 1.0 + amp))


func _process(delta: float) -> void:
	life += delta
	tick += 1
	rotation += spin * delta
	if tick % 2 == 0:
		queue_redraw()
	if life >= dur:
		queue_free()


func _draw() -> void:
	var t := clampf(life / maxf(dur, 0.001), 0.0, 1.0)
	var r := max_radius * ease(t, 0.35)
	var a := 1.0 - t
	var c := Color(color.r, color.g, color.b, a)
	var n := maxi(sides, 3)
	var outer := PackedVector2Array()
	for i in n:
		var ang := TAU * float(i) / float(n)
		outer.append(Vector2(cos(ang), sin(ang)) * r * jitter[i])
	outer.append(outer[0])
	draw_polyline(outer, c, 2.5 * a + 0.7, false)

	if n >= 6:
		var r2 := r * 0.58
		var inner := PackedVector2Array()
		for i in n:
			var ang := -TAU * float(i) / float(n) + 0.45
			inner.append(Vector2(cos(ang), sin(ang)) * r2 * jitter[(i + 2) % n])
		inner.append(inner[0])
		draw_polyline(inner, Color(color.r, color.g, color.b, a * 0.5), 1.3, false)
