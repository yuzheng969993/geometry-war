extends Node2D

# 命中/死亡裂纹：6~10 条带随机折角的多段折线从中心向外炸开（每条 3~4 段）。
# 几何在 setup() 时一次性生成，绘制只做整体缩放；和 ring.gd 一样每 2 帧重绘。
# 生命周期 0.22~0.30s；并发由 Fx.crack() 的预算控制。
# draw 开销：2 * 折线数 + 1 <= 21 次。

var color := Color(1, 1, 1)
var size := 1.0
var dur := 0.26
var life := 0.0
var tick := 0
var lines: Array = []


func setup(col: Color, scale_size := 1.0) -> void:
	color = col
	size = maxf(scale_size, 0.2)
	dur = randf_range(0.22, 0.30)
	var n := randi_range(6, 10)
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
	# HDR 提亮但不越过 2.6 上限
	var hot := Color(
		minf(color.r * 1.35, 2.6),
		minf(color.g * 1.35, 2.6),
		minf(color.b * 1.35, 2.6), fade)
	var glow := Color(color.r, color.g, color.b, fade * 0.30)
	for l in lines:
		var base: PackedVector2Array = l["pts"]
		var gk: float = grow * float(l["k"])
		var pts := PackedVector2Array()
		for p in base:
			pts.append(p * gk)
		draw_polyline(pts, glow, 4.6 * size * float(l["w"]), false)
		draw_polyline(pts, hot, 1.5 * size * float(l["w"]), false)
	# 中心余晖（1 次 draw）
	draw_circle(Vector2.ZERO, (2.5 + 4.5 * (1.0 - t)) * size,
			Color(1.0, 1.0, 1.0, fade * 0.85))
