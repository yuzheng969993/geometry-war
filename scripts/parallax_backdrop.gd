class_name ParallaxBackdrop
extends Node2D

# Additive backdrop layers above the grid, below gameplay.
#
# CYBERPUNK ART V1: four layers, farthest first —
#   skyline  (city silhouette, magenta/cyan slits, sits highest and slowest)
#   far      (nebula field, biggest parallax)
#   near     (holographic haze + billboard afterimages)
#   strip    (thin holo instrumentation band hugging the upper arena edge)
#
# Every layer is a near-black PNG blended additively, so the arena navy stays
# intact and the layers only add light. Colours are pre-graded offline by
# tools/art_postprocess.py (lum ≈ 14–22, sat ≈ 47–58); see assets/art/prompts/
# 01-batch-bg.md. Do not re-saturate them here — the grade is the reference.

const SKYLINE := "res://assets/art/bg/skyline_far.png"
const FAR := "res://assets/art/bg/nebula_far_cyber.png"
const NEAR := "res://assets/art/bg/nebula_near_cyber.png"
const STRIP := "res://assets/art/bg/holo_strip.png"

# Legacy Blender nebulae. Kept as the fallback when the art pack is missing,
# so a build without assets/art still shows a backdrop.
const LEGACY_FAR := "res://assets/generated/nebula_far.png"
const LEGACY_NEAR := "res://assets/generated/nebula_near.png"

var layers: Array[Dictionary] = []
var player_pos := Vector2(640, 360)
var t := 0.0
var _used_legacy := false


func _ready() -> void:
	# z_index 在这里设的是根节点自身；子 Sprite2D 默认 z_as_relative=true，
	# 会再叠加一次 —— 早先根=-9 + 子=-9 实际落到 -18，被 arena(-10) 挡住。
	# 现在根保持 0，由子节点各自决定层级（-9 / -8，都高于 arena 的 -10）。
	z_index = 0
	z_as_relative = false
	# Cover the full 1600x900 capture window (the arena is 1280x720, so the
	# backdrop extends into the side margins). Scales below ~0.79 left black
	# bands at the edges.
	# 两处修正（都来自实测）：
	#  1) 贴图 2048 宽铺在 1280 视口上时，scale≈1.0 只能看到中间 62%，
	#     而提示词刻意把中部留空 —— 等于只显示了空的那一块。缩到 0.6 附近，
	#     视野才落到有内容的两侧与角落。
	#  2) alpha 0.2–0.4 在近乎全黑的合成上贡献为噪声级，提到 0.55–0.85。
	_add_layer(SKYLINE, 0.78, 0.62, 2.0, Vector2(360, 900))
	_add_layer(FAR, 0.62, 0.62, 4.0, Vector2(360, 950))
	_add_layer(NEAR, 0.52, 0.70, 9.0, Vector2(360, 1000))
	_add_strip(STRIP, 0.30, 0.72, 5.0)
	if _used_legacy:
		print("[backdrop] art pack missing, using legacy Blender nebulae")


func _decode(path: String) -> Texture2D:
	# Decode the PNG bytes directly instead of going through the import system:
	# neither assets/generated/ nor assets/art/ has .import sidecars, so an
	# exported build would not find a .ctex and the layer would silently vanish.
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return null
	var img := Image.new()
	if img.load_png_from_buffer(bytes) != OK:
		return null
	return ImageTexture.create_from_image(img)


func _make_sprite(tex: Texture2D, alpha: float, scale_k: float,
		at: Vector2, z := -9) -> Sprite2D:
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.position = at
	spr.scale = Vector2.ONE * scale_k
	spr.modulate = Color(1.0, 1.0, 1.0, alpha)
	spr.z_index = z
	spr.z_as_relative = false
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	spr.material = mat
	add_child(spr)
	return spr


func _add_layer(path: String, alpha: float, scale_k: float, speed: float,
		at: Vector2) -> void:
	var tex := _decode(path)
	if tex == null:
		# Art pack absent: fall back to the Blender-generated nebulae.
		if path == FAR or path == NEAR:
			var legacy := LEGACY_FAR if path == FAR else LEGACY_NEAR
			tex = _decode(legacy)
			if tex != null:
				_used_legacy = true
		if tex == null:
			return
	var spr := _make_sprite(tex, alpha, scale_k, at)
	layers.append({"spr": spr, "speed": speed, "phase": randf() * TAU,
			"alpha": alpha, "base": at})


## The holo strip is a wide band rather than a full-frame texture: place it
## near the upper arena edge and let it drift sideways only.
func _add_strip(path: String, alpha: float, scale_k: float, speed: float) -> void:
	var tex := _decode(path)
	if tex == null:
		return
	var spr := _make_sprite(tex, alpha, scale_k, Vector2(640, 150), -8)
	layers.append({"spr": spr, "speed": speed, "phase": randf() * TAU,
			"alpha": alpha, "base": Vector2(640, 150), "drift": "x"})


func _process(delta: float) -> void:
	t += delta
	var p := (player_pos - Vector2(640, 360))
	for l in layers:
		var spr = l["spr"]
		if not is_instance_valid(spr):
			continue
		var sp: float = l["speed"]
		var par: float = sp / 320.0
		var base: Vector2 = l["base"]
		var ph: float = l["phase"]
		if str(l.get("drift", "")) == "x":
			# Horizontal band: parallax on X only, slow sinusoidal sway.
			spr.position = base + Vector2(p.x * -par + sin(t * 0.021 + ph) * sp, 0.0)
		else:
			spr.position = base + p * -par \
					+ Vector2(sin(t * 0.03 + ph) * sp,
							cos(t * 0.024 + ph) * sp * 0.6)
