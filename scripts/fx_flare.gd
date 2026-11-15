extends Node2D

# Soft anamorphic light streaks. Uses the radial glow texture stretched into
# ellipses instead of drawing thin line rays, so large explosions read as light
# rather than illustration.

var rays: Array = []
var life := 0.0
var dur := 0.38


func setup(texture: Texture2D, col: Color, power := 1.0, count := 6,
		duration := 0.38) -> void:
	dur = duration
	var n := clampi(count, 3, 10)
	for i in n:
		var spr := Sprite2D.new()
		spr.texture = texture
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		spr.material = mat
		var long := randf_range(1.8, 3.4) * (0.7 + 0.35 * power)
		var thin := randf_range(0.10, 0.20)
		spr.scale = Vector2(long, thin)
		spr.rotation = TAU * float(i) / float(n) + randf_range(-0.12, 0.12)
		spr.modulate = Color(
				minf(1.8, col.r * 0.85 + 0.25),
				minf(1.8, col.g * 0.85 + 0.20),
				minf(1.8, col.b * 0.85 + 0.20),
				randf_range(0.22, 0.38))
		add_child(spr)
		rays.append({
			"s": spr,
			"base": spr.scale,
			"alpha": spr.modulate.a,
			"grow": randf_range(1.25, 1.9),
		})


func _process(delta: float) -> void:
	life += delta
	var t := clampf(life / maxf(dur, 0.001), 0.0, 1.0)
	for r in rays:
		var spr: Sprite2D = r["s"]
		if not is_instance_valid(spr):
			continue
		var k := 1.0 + (float(r["grow"]) - 1.0) * ease(t, 0.3)
		var base: Vector2 = r["base"]
		spr.scale = Vector2(base.x * k, base.y * (1.0 - 0.5 * t))
		spr.modulate.a = float(r["alpha"]) * pow(1.0 - t, 1.5)
	if life >= dur:
		queue_free()
