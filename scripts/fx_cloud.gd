extends Node2D

# Volumetric explosion body: a cluster of noise-textured quads, not a ring or
# a smooth radial disc. Half are additive (fire/plasma light), half are normal
# alpha (tinted smoke mass), so the result has both colour and occlusion.
# One node per explosion; sprites grow/drift/fade together.

var puffs: Array = []
var life := 0.0
var dur := 0.70


func setup(texture: Texture2D, col: Color, power := 1.0, duration := 0.70) -> void:
	dur = duration
	var hot := Color(
			minf(1.9, col.r * 1.28 + 0.58),
			minf(1.9, col.g * 1.28 + 0.50),
			minf(1.9, col.b * 1.28 + 0.50), 1.0)
	# V7 Cyberpunk：热核不再是"暖白火焰"，而是**等离子放电核心**——
	# 向青白偏移（等离子体的高温端），外圈烟团仍保留召唤方阵营色。
	# 这比原来的琥珀更贴合赛博朋克，也让我方爆炸（青）与敌方爆炸（品红）
	# 都读得出来源。
	hot = hot.lerp(Palette.BULLET_HOT, 0.30)
	# Bright core first: one small, very hot sprite anchors the first 0.15 s
	# before the puffs expand over it. Without this the cloud only ever reads
	# as coloured haze.
	var core := Sprite2D.new()
	core.texture = texture
	var cm := CanvasItemMaterial.new()
	cm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	core.material = cm
	core.modulate = Color(hot.r, hot.g, hot.b, 0.85)
	core.scale = Vector2.ONE * (0.55 + 0.22 * power)
	core.z_index = 1
	add_child(core)
	puffs.append({
		"s": core,
		"v": Vector2.ZERO,
		"grow": 2.4,
		"spin": 0.0,
		"base": core.scale.x,
		"alpha": 0.85,
		"add": true,
		"core": true,
	})
	var count := clampi(int(round(5.0 + 3.0 * power)), 5, 12)
	for i in count:
		var spr := Sprite2D.new()
		spr.texture = texture
		var additive := i % 3 != 0
		if additive:
			var am := CanvasItemMaterial.new()
			am.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			spr.material = am
			# Additive layers are brighter and slightly smaller; they carry the
			# hot core and the coloured flare.
			spr.modulate = Color(
					lerpf(hot.r, col.r * 1.25, randf()),
					lerpf(hot.g, col.g * 1.25, randf()),
					lerpf(hot.b, col.b * 1.25, randf()),
					randf_range(0.26, 0.50))
			spr.scale = Vector2.ONE * randf_range(0.60, 1.10) * (0.8 + 0.25 * power)
		else:
			# Smoke stays darker than the fire so the additive layer has
			# something to occlude. Mixing toward SHADOW instead of TEXT_DIM
			# keeps it from turning milky purple.
			spr.modulate = Color(
					col.r * 0.46 + Palette.SHADOW.r * 0.5,
					col.g * 0.46 + Palette.SHADOW.g * 0.5,
					col.b * 0.46 + Palette.SHADOW.b * 0.5,
					randf_range(0.30, 0.48))
			spr.scale = Vector2.ONE * randf_range(0.90, 1.50) * (0.8 + 0.25 * power)
		spr.z_index = 0 if additive else -1
		var ang := randf() * TAU
		var dist := randf_range(0.0, 22.0 + 18.0 * power)
		spr.position = Vector2(cos(ang), sin(ang)) * dist
		spr.rotation = randf() * TAU
		add_child(spr)
		puffs.append({
			"s": spr,
			"v": Vector2(cos(ang), sin(ang)) * randf_range(18.0, 95.0) * power,
			"grow": randf_range(1.35, 2.15),
			"spin": randf_range(-0.7, 0.7),
			"base": spr.scale.x,
			"alpha": spr.modulate.a,
			"add": additive,
			"core": false,
		})


func _process(delta: float) -> void:
	life += delta
	var t := clampf(life / maxf(dur, 0.001), 0.0, 1.0)
	var fade := pow(1.0 - t, 1.45)
	for p in puffs:
		var spr: Sprite2D = p["s"]
		if not is_instance_valid(spr):
			continue
		spr.position += (p["v"] as Vector2) * delta
		spr.rotation += float(p["spin"]) * delta
		var k := 1.0 + (float(p["grow"]) - 1.0) * ease(t, 0.3)
		spr.scale = Vector2.ONE * float(p["base"]) * k
		var f := fade
		if bool(p.get("core", false)):
			f = pow(1.0 - t, 3.4)
		spr.modulate.a = float(p["alpha"]) * f
	if life >= dur:
		queue_free()
