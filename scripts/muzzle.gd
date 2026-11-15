extends Node2D

# Short-lived directional muzzle flash. One node, drawn in a single pass:
# a hot cone at the barrel, a cross glare and two side sparks. 0.11s.

var color := Palette.BULLET
var white := Color(1.7, 1.9, 2.0, 1.0)
var power := 1.0
var dur := 0.09
var life := 0.0
var len := 22.0


func setup(col: Color, p := 1.0, aim := Vector2.RIGHT) -> void:
	color = col
	power = clampf(p, 0.4, 2.0)
	len = 14.0 + 8.0 * power
	if aim.length_squared() > 0.0001:
		rotation = aim.angle()
	var m := maxf(col.r, maxf(col.g, col.b))
	if m > 0.0:
		var k := 1.75 / m
		white = Color(col.r * k * 0.45 + 0.55, col.g * k * 0.45 + 0.55,
				col.b * k * 0.45 + 0.55, 1.0)


func _process(delta: float) -> void:
	life += delta
	queue_redraw()
	if life >= dur:
		queue_free()


func _draw() -> void:
	var t := clampf(life / maxf(dur, 0.001), 0.0, 1.0)
	var fade := pow(1.0 - t, 1.7)
	var l := len * (0.55 + 0.45 * ease(t, 0.25))
	var w := (2.6 + 1.3 * power) * (1.0 - 0.55 * t)
	# Cone: hot at the barrel, fading toward the tip.
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, -w), Vector2(l, 0.0), Vector2(0.0, w),
	]), Color(color.r, color.g, color.b, fade * 0.78))
	draw_colored_polygon(PackedVector2Array([
		Vector2(1.0, -w * 0.45), Vector2(l * 0.62, 0.0),
		Vector2(1.0, w * 0.45),
	]), Color(white.r, white.g, white.b, fade * 0.85))
	# Cross glare.
	var c := Color(white.r, white.g, white.b, fade * 0.70)
	draw_line(Vector2(-l * 0.20, 0.0), Vector2(l * 0.92, 0.0), c, 1.6, true)
	draw_line(Vector2(0.0, -w * 2.1), Vector2(0.0, w * 2.1),
			Color(c.r, c.g, c.b, c.a * 0.45), 1.0, true)
	draw_circle(Vector2.ZERO, 2.6 * (1.0 - t) + 0.5,
			Color(white.r, white.g, white.b, fade * 0.95))
