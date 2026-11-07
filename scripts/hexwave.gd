extends Node2D

# 锯齿多边形冲击环：与圆形冲击波错开，用在精英/BOSS 死亡。

var color := Color(1, 1, 1)
var radius := 120.0
var dur := 0.55
var sides := 8
var t := 0.0
var tick := 0
var jitter: Array = []


func setup(r: float, col: Color, n := 8, duration := 0.55) -> void:
	radius = r
	color = col
	sides = n
	dur = duration
	for i in sides:
		jitter.append(randf_range(-0.10, 0.10))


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
	var a := 1.0 - k
	var pts := PackedVector2Array()
	for i in sides + 1:
		var idx := i % sides
		var ang := TAU * float(idx) / float(sides) + float(jitter[idx])
		var wob := 1.0 + 0.14 * sin(float(idx) * 2.3 + t * 14.0) * (1.0 - k)
		pts.append(Vector2(cos(ang), sin(ang)) * r * wob)
	draw_polyline(pts, Color(color.r, color.g, color.b, a), 2.5, true)
