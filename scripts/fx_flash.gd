extends Node2D

# Additive explosion core used by Fx.explosion().
# A soft radial sprite (not a hard draw_circle) gives the bloom something
# organic to catch, plus a four-point glare that reads as a camera flash.

var color := Palette.AMBER
var white := Color(1.6, 1.7, 1.8, 1.0)
var power := 1.0
var dur := 0.30
var life := 0.0
var texture: Texture2D = null
var noise_texture: Texture2D = null
var _spr: Sprite2D
var _wide: Sprite2D
var _noise: Sprite2D
var _noise_rot := 0.0
var _core: Sprite2D


func setup(col: Color, p := 1.0, duration := 0.30, tex: Texture2D = null,
		noise_tex: Texture2D = null) -> void:
	power = clampf(p, 0.4, 3.0)
	color = col
	dur = duration
	texture = tex
	noise_texture = noise_tex
	var m := maxf(col.r, maxf(col.g, col.b))
	if m > 0.0:
		var k := 1.65 / m
		white = Color(col.r * k * 0.55 + 0.55, col.g * k * 0.55 + 0.55,
				col.b * k * 0.55 + 0.55, 1.0)


func _ready() -> void:
	_spr = Sprite2D.new()
	_spr.texture = texture
	_spr.material = _additive()
	_spr.modulate = Color(color.r, color.g, color.b, 0.95)
	_spr.scale = Vector2.ONE * (0.35 + 0.30 * power)
	add_child(_spr)

	if noise_texture != null:
		_noise = Sprite2D.new()
		_noise.texture = noise_texture
		_noise.material = _additive()
		_noise.modulate = Color(color.r, color.g, color.b, 0.50)
		_noise.scale = Vector2.ONE * (1.5 + 1.2 * power)
		_noise_rot = randf() * TAU
		_noise.rotation = _noise_rot
		add_child(_noise)

	_wide = Sprite2D.new()
	_wide.texture = texture
	_wide.material = _additive()
	_wide.modulate = Color(color.r, color.g, color.b, 0.16)
	_wide.scale = Vector2.ONE * (1.1 + 0.9 * power)
	add_child(_wide)

	_core = Sprite2D.new()
	_core.texture = texture
	_core.material = _additive()
	_core.modulate = Color(white.r, white.g, white.b, 0.95)
	_core.scale = Vector2.ONE * (0.18 + 0.35 * power)
	add_child(_core)


func _additive() -> CanvasItemMaterial:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return mat


func _process(delta: float) -> void:
	life += delta
	var t := clampf(life / maxf(dur, 0.001), 0.0, 1.0)
	var grow := 0.90 + 1.20 * ease(t, 0.35)
	var base := 0.35 + 0.30 * power
	if _spr != null:
		_spr.scale = Vector2.ONE * (base * grow)
		_spr.modulate.a = pow(1.0 - t, 2.0)
	if _wide != null:
		_wide.scale = Vector2.ONE * ((1.1 + 0.9 * power) * (0.9 + 1.8 * ease(t, 0.35)))
		_wide.modulate.a = pow(1.0 - t, 1.4) * 0.08
	if _noise != null:
		_noise_rot += delta * 0.55
		_noise.rotation = _noise_rot
		_noise.scale = Vector2.ONE * ((1.5 + 1.2 * power) * (1.0 + 1.5 * ease(t, 0.4)))
		_noise.modulate.a = pow(1.0 - t, 1.5) * 0.50
	if _core != null:
		_core.scale = Vector2.ONE * ((0.18 + 0.35 * power) * (0.85 + 1.15 * ease(t, 0.25)))
		_core.modulate.a = pow(1.0 - t, 2.7)
	queue_redraw()
	if life >= dur:
		queue_free()


func _draw() -> void:
	var t := clampf(life / maxf(dur, 0.001), 0.0, 1.0)
	var fade := pow(1.0 - t, 1.8)
	var long := (12.0 + 16.0 * power) * (0.35 + 0.65 * ease(t, 0.3))
	var short := long * 0.24
	var c := Color(white.r, white.g, white.b, fade * 0.62)
	# Four-point glare: two elongated diamonds crossed at the core.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-long, 0.0), Vector2(0.0, -short),
		Vector2(long, 0.0), Vector2(0.0, short),
	]), c)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, -long * 0.55), Vector2(short, 0.0),
		Vector2(0.0, long * 0.55), Vector2(-short, 0.0),
	]), Color(c.r, c.g, c.b, c.a * 0.55))
