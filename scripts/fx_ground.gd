extends Sprite2D

# Coloured light pool under an explosion. Additive radial sprite that expands
# and fades; it sits above the grid but below gameplay, so blasts light the
# arena instead of floating on top of it.

var life := 0.0
var dur := 0.55
var base_scale := 2.0
var alpha0 := 0.16
var tint := Color.WHITE


func setup(tex: Texture2D, col: Color, power := 1.0, duration := 0.55) -> void:
	texture = tex
	material = _additive()
	tint = col
	alpha0 = 0.10 + 0.05 * power
	base_scale = 1.6 + 1.1 * power
	dur = duration
	modulate = Color(col.r, col.g, col.b, alpha0)
	scale = Vector2.ONE * base_scale


func _additive() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m


func _process(delta: float) -> void:
	life += delta
	var t := clampf(life / maxf(dur, 0.001), 0.0, 1.0)
	scale = Vector2.ONE * base_scale * (1.0 + 1.25 * ease(t, 0.35))
	modulate = Color(tint.r, tint.g, tint.b, alpha0 * pow(1.0 - t, 1.8))
	if life >= dur:
		queue_free()
