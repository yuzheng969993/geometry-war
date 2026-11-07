extends Node2D

# 黑洞内爆：旋转弧线向内收束 + 螺旋吸入的光点，用于精英/BOSS 死亡。

var color := Color(1, 1, 1)
var max_radius := 90.0
var dur := 0.55
var t := 0.0
var tick := 0


func setup(radius: float, col: Color, duration := 0.55) -> void:
	max_radius = radius
	color = col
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
	for layer in 4:
		var r := max_radius * shrink * (1.0 - 0.16 * layer) + 4.0
		var a0 := t * (6.0 + 2.0 * layer) + TAU * layer / 4.0
		var a := (0.75 - 0.12 * layer) * (1.0 - k)
		draw_arc(Vector2.ZERO, r, a0, a0 + 2.1, 24,
				Color(color.r, color.g, color.b, a), 2.0, true)
	for i in 14:
		var ang := TAU * float(i) / 14.0 + t * 5.0
		var rr := max_radius * shrink * (0.25 + 0.75 * fmod(float(i) / 14.0 + t * 1.6, 1.0))
		draw_circle(Vector2(cos(ang), sin(ang)) * rr, 2.0,
				Color(color.r, color.g, color.b, 0.85 * (1.0 - k)))
