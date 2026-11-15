class_name MaterialLibrary
extends RefCounted

# ---------------------------------------------------------------------------
# Geometry War - MaterialLibrary (LIBRARY_V1, section 2).
#
# One source of truth for the code-generated neon look:
#   tokens()      Palette roles + intent + LDR/HDR flag for tables and tooling.
#   catalog()     The material recipes used by the game and the gallery.
#   line/fill/halo Small builders for outlines, matte interiors and auras.
#   *_material()  ShaderMaterial from res://assets/*.gdshader with safe defaults.
#   panel_style() StyleBoxFlat for cards / HUD surfaces.
#   preview()     A static, self-drawn sample for the MATERIALS gallery tab.
#
# Builder convention: when `parent` is non-null the node is attached once and
# returned as well; pass null to build a detached node.
#
# Shader materials are NOT cached: every call returns a fresh material so the
# arena and the gallery can drive their own uniforms without stepping on each
# other. Shaders themselves are preloaded constants.
# ---------------------------------------------------------------------------

const GRID_SHADER := preload("res://assets/grid.gdshader")
const VIGNETTE_SHADER := preload("res://assets/vignette.gdshader")
const GLITCH_SHADER := preload("res://assets/glitch.gdshader")
const SHOCKWAVE_SHADER := preload("res://assets/shockwave.gdshader")

const VIEWPORT_SIZE := Vector2(1280.0, 720.0)
const GRID_STEP := 40.0

static var _bullet_tail: Texture2D = null


# ---------------------------------------------------------------- tokens

static func tokens() -> Dictionary:
	return {
		"surface": _token(Palette.BG,
				"Arena floor / full-screen backing. Never above 1.0."),
		"panel": _token(Palette.PANEL,
				"Cards, HUD panels and pause-menu surfaces."),
		"line": _token(Palette.LINE,
				"Dividers, grid rules and dim structural strokes."),
		"text": _token(Palette.TEXT,
				"Primary labels, HUD readouts, numeric data."),
		"text-dim": _token(Palette.TEXT_DIM,
				"Secondary labels, hints and inactive states."),
		"cyan": _token(Palette.CYAN,
				"Player ship, bullets and friendly abilities. HDR bloom anchor."),
		"amber": _token(Palette.AMBER,
				"Pickups, elite rings, protocols and reward warnings."),
		"violet": _token(Palette.VIOLET,
				"Enemy abilities, gravity wells, drones and the boss body."),
		"red": _token(Palette.RED,
				"Damage sources only: enemy bullets, boss core, laser warnings."),
		"enemy": _token(Palette.ROSE,
				"Standard enemy outlines. Matte; keeps hue discipline."),
		"elite": _token(Palette.ROSE_HOT,
				"Elite body lift / hit flash. Matte highlight, no bloom."),
		"mint": _token(Palette.MINT,
				"Healing and extra-life pickups only."),
	}


static func _token(color: Color, usage: String) -> Dictionary:
	return {"color": color, "usage": usage, "ldr": _is_ldr(color)}


static func _is_ldr(color: Color) -> bool:
	return maxf(color.r, maxf(color.g, color.b)) <= 1.0


# ---------------------------------------------------------------- catalog

static func catalog() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append({
		"id": "neon_line",
		"name": "NEON LINE",
		"kind": "line",
		"spec": "Line2D | 2px antialiased core, optional 1.6x echo",
		"usage": "Enemy/player outlines, arena rules, HUD strokes",
	})
	out.append({
		"id": "matte_fill",
		"name": "MATTE FILL",
		"kind": "fill",
		"spec": "Polygon2D | 30% alpha interior, no bloom",
		"usage": "Enemy bodies, cards, dim shape backing",
	})
	out.append({
		"id": "soft_halo",
		"name": "SOFT HALO",
		"kind": "halo",
		"spec": "Line2D | 4px at 14% alpha, z=-1 behind the core",
		"usage": "Outer aura for ships, pickups and elite enemies",
	})
	out.append({
		"id": "shield_arc",
		"name": "SHIELD ARC",
		"kind": "line",
		"spec": "Arc polyline | ~115 deg, 2px core + low-alpha shell",
		"usage": "Shielder front arc, player shield feedback",
	})
	out.append({
		"id": "elite_dash",
		"name": "ELITE DASH",
		"kind": "line",
		"spec": "Segmented ring | 12 dashes, 58% duty, amber",
		"usage": "Elite marker ring, protocol countdown",
	})
	out.append({
		"id": "bullet_tail",
		"name": "BULLET TAIL",
		"kind": "texture",
		"spec": "GradientTexture2D | 64x16 white-to-clear streak",
		"usage": "Player bullet trails, thruster streaks",
	})
	out.append({
		"id": "grid_surface",
		"name": "GRID SURFACE",
		"kind": "shader",
		"spec": "assets/grid.gdshader | 40px + 160px grid, ripples, heat",
		"usage": "Arena floor; only uniforms are updated per frame",
	})
	out.append({
		"id": "vignette",
		"name": "VIGNETTE",
		"kind": "shader",
		"spec": "assets/vignette.gdshader | 0.65 edge mask + 1% grain",
		"usage": "Camera frame edge falloff above the arena",
	})
	out.append({
		"id": "glitch",
		"name": "GLITCH",
		"kind": "shader",
		"spec": "assets/glitch.gdshader | 0..0.5 band shift + RGB split",
		"usage": "Player hit and boss phase-change punctuation",
	})
	out.append({
		"id": "shockwave",
		"name": "SHOCKWAVE",
		"kind": "shader",
		"spec": "assets/shockwave.gdshader | UV ring, crest, dispersion",
		"usage": "Impact and death screen-space refraction",
	})
	out.append({
		"id": "panel_surface",
		"name": "PANEL SURFACE",
		"kind": "panel",
		"spec": "StyleBoxFlat | bg + 1px border, 4px radius, antialiased",
		"usage": "Cards, HUD plates and modal panels",
	})
	return out


# ---------------------------------------------------------------- builders

static func line(parent: Node, color: Color, width := 2.0, alpha := 1.0,
		closed := false) -> Line2D:
	var l := Line2D.new()
	l.width = width
	l.default_color = Palette.alpha(color, color.a * alpha)
	l.closed = closed
	l.antialiased = true
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	l.begin_cap_mode = Line2D.LINE_CAP_ROUND
	l.end_cap_mode = Line2D.LINE_CAP_ROUND
	_attach(parent, l)
	return l


static func fill(parent: Node, points: PackedVector2Array, color: Color,
		alpha := 0.3) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = points
	p.color = Palette.alpha(color, color.a * alpha)
	p.antialiased = true
	_attach(parent, p)
	return p


static func halo(parent: Node, points: PackedVector2Array, color: Color,
		width := 4.0, alpha := 0.14) -> Line2D:
	var l := Line2D.new()
	l.points = points
	l.width = width
	l.default_color = Palette.alpha(color, color.a * alpha)
	l.closed = true
	l.antialiased = true
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	l.z_index = -1
	_attach(parent, l)
	return l


## Shared outline for the shield_arc recipe: a single open arc, both caps flat.
static func shield_arc_points(radius := 22.0, half_angle := 1.0,
		segments := 18) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := maxi(segments, 2)
	var half := clampf(half_angle, 0.05, PI)
	for i in n + 1:
		var a := -half + 2.0 * half * float(i) / float(n)
		pts.append(Vector2(cos(a), sin(a)) * radius)
	return pts


## Shared outline for the elite_dash recipe: a ring split into dash segments.
static func dash_ring(radius := 24.0, sides := 12,
		dash_ratio := 0.58) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var n := maxi(sides, 3)
	var duty := clampf(dash_ratio, 0.1, 1.0)
	for i in n:
		var a0 := TAU * float(i) / float(n)
		var a1 := a0 + TAU / float(n) * duty
		var seg := PackedVector2Array()
		var steps := maxi(2, int(ceil(6.0 * duty)))
		for j in steps + 1:
			var a := lerpf(a0, a1, float(j) / float(steps))
			seg.append(Vector2(cos(a), sin(a)) * radius)
		out.append(seg)
	return out


## Shared texture for the bullet_tail recipe. Cached once, safe to reuse.
static func bullet_tail_texture() -> Texture2D:
	if _bullet_tail != null:
		return _bullet_tail
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.72, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.0),
		Color(1.0, 1.0, 1.0, 0.55),
		Color(1.0, 1.0, 1.0, 1.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 64
	tex.height = 16
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.0, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	_bullet_tail = tex
	return _bullet_tail


static func _attach(parent: Node, node: Node) -> void:
	if parent != null:
		parent.add_child(node)


# ---------------------------------------------------------------- shaders

static func grid_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GRID_SHADER
	m.set_shader_parameter("time", 0.0)
	m.set_shader_parameter("heat", 0.0)
	m.set_shader_parameter("arena_size", VIEWPORT_SIZE)
	m.set_shader_parameter("step_px", GRID_STEP)
	return m


static func vignette_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = VIGNETTE_SHADER
	m.set_shader_parameter("strength", 0.65)
	m.set_shader_parameter("inner", 0.35)
	m.set_shader_parameter("outer", 0.95)
	m.set_shader_parameter("grain", 0.010)
	return m


static func glitch_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GLITCH_SHADER
	m.set_shader_parameter("strength", 0.0)
	m.set_shader_parameter("time", 0.0)
	return m


static func shockwave_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHOCKWAVE_SHADER
	m.set_shader_parameter("center", Vector2(0.5, 0.5))
	m.set_shader_parameter("radius", 0.0)
	m.set_shader_parameter("thickness", 0.026)
	m.set_shader_parameter("strength", 0.0)
	m.set_shader_parameter("glow", 1.0)
	m.set_shader_parameter("aspect", 16.0 / 9.0)
	m.set_shader_parameter("tint", Vector3(0.34, 0.78, 0.98))
	return m


# ---------------------------------------------------------------- styles

static func panel_style(bg: Color, border: Color, radius := 4) -> StyleBoxFlat:
	var sb := UITheme.panel(bg, border, radius)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 7.0
	sb.content_margin_bottom = 7.0
	return sb


# ---------------------------------------------------------------- preview

## Cheap, static self-drawn sample for the gallery. Handles every catalog id
## and every token role. Never creates textures or per-frame work.
static func preview(id: String, size := 96.0) -> Control:
	var card := PreviewCard.new()
	card.material_id = id
	card.sample = _preview_color(id)
	card.is_token = tokens().has(id)
	var side := maxf(size, 24.0)
	card.custom_minimum_size = Vector2(side, side)
	card.size = Vector2(side, side)
	return card


static func _preview_color(id: String) -> Color:
	var toks := tokens()
	if toks.has(id):
		var entry: Dictionary = toks[id]
		var token_color: Color = entry["color"]
		return token_color
	match id:
		"neon_line":
			return Palette.CYAN
		"matte_fill":
			return Palette.ROSE
		"soft_halo":
			return Palette.CYAN_SOFT
		"shield_arc":
			return Palette.CYAN
		"elite_dash":
			return Palette.AMBER
		"bullet_tail":
			return Palette.BULLET
		"grid_surface":
			return Palette.LINE
		"vignette":
			return Palette.BG
		"glitch":
			return Palette.RED_SOFT
		"shockwave":
			return Palette.CYAN_SOFT
		"panel_surface":
			return Palette.PANEL
	return Palette.TEXT_DIM


class PreviewCard extends Control:
	var material_id := ""
	var sample := Color.WHITE
	var is_token := false

	var _panel_box: StyleBoxFlat = null

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		var s := minf(size.x, size.y)
		if s <= 2.0:
			return
		var c := size * 0.5
		draw_rect(Rect2(Vector2.ZERO, size), Palette.BG)
		draw_rect(Rect2(Vector2(1.0, 1.0), size - Vector2(2.0, 2.0)),
				Palette.alpha(Palette.LINE, 0.40), false, 1.0)
		if is_token:
			_draw_token(c, s)
			return
		match material_id:
			"neon_line":
				_draw_neon_line(c, s)
			"matte_fill":
				_draw_matte_fill(c, s)
			"soft_halo":
				_draw_soft_halo(c, s)
			"shield_arc":
				_draw_shield_arc(c, s)
			"elite_dash":
				_draw_elite_dash(c, s)
			"bullet_tail":
				_draw_bullet_tail(c, s)
			"grid_surface":
				_draw_grid_surface(c, s)
			"vignette":
				_draw_vignette(c, s)
			"glitch":
				_draw_glitch(c, s)
			"shockwave":
				_draw_shockwave(c, s)
			"panel_surface":
				_draw_panel(c, s)
			_:
				_draw_placeholder(c, s)

	# --- samples -----------------------------------------------------------

	func _draw_token(c: Vector2, s: float) -> void:
		# Mid-navy plate keeps the very dark surface/panel tokens readable.
		var plate := Rect2(c - Vector2(s * 0.33, s * 0.28),
				Vector2(s * 0.66, s * 0.52))
		draw_rect(plate, Palette.NAVY)
		var swatch := Rect2(plate.position + Vector2(s * 0.05, s * 0.05),
				plate.size - Vector2(s * 0.10, s * 0.17))
		draw_rect(swatch, sample)
		draw_rect(swatch, Palette.alpha(Palette.TEXT_FAINT, 0.85), false, 1.0)
		var bar := Rect2(c.x - s * 0.26, c.y + s * 0.22, s * 0.52, s * 0.030)
		draw_rect(bar, Palette.alpha(Palette.LINE, 0.45))
		var k := 1.0 if _max_channel(sample) <= 1.0 else 0.55
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)),
				Palette.alpha(sample, 0.90))

	func _draw_neon_line(c: Vector2, s: float) -> void:
		var pts := _poly(c, s * 0.28, 6)
		var loop := _loop(pts)
		draw_polyline(loop, Palette.alpha(Palette.CYAN, 0.16), 6.0, true)
		draw_polyline(loop, Palette.alpha(Palette.CYAN_SOFT, 0.88), 2.2, true)
		draw_polyline(loop,
				Palette.alpha(Palette.mix(Palette.CYAN, Palette.WHITE, 0.45), 0.90),
				1.0, true)
		for i in 4:
			var a := -PI * 0.5 + TAU * float(i) / 4.0
			var d := Vector2(cos(a), sin(a))
			draw_line(c + d * s * 0.34, c + d * s * 0.40,
					Palette.alpha(Palette.CYAN, 0.50), 1.0, true)

	func _draw_matte_fill(c: Vector2, s: float) -> void:
		var pts := _poly(c, s * 0.27, 5)
		draw_colored_polygon(pts, Palette.alpha(sample, 0.30))
		draw_polyline(_loop(pts), Palette.alpha(sample, 0.90), 2.0, true)
		var inner := _poly(c, s * 0.14, 5, -PI * 0.5 + 0.30)
		draw_polyline(_loop(inner), Palette.alpha(sample, 0.35), 1.0, true)

	func _draw_soft_halo(c: Vector2, s: float) -> void:
		var core := _poly(c, s * 0.24, 6)
		var aura := _poly(c, s * 0.30, 6)
		draw_colored_polygon(core, Palette.alpha(sample, 0.16))
		draw_polyline(_loop(aura), Palette.alpha(sample, 0.14), 9.0, true)
		draw_polyline(_loop(core), Palette.alpha(sample, 0.95), 2.0, true)

	func _draw_shield_arc(c: Vector2, s: float) -> void:
		var r := s * 0.30
		draw_arc(c, r, -1.05, 1.05, 28, Palette.alpha(sample, 0.14), 9.0, true)
		draw_arc(c, r, -1.05, 1.05, 28, Palette.alpha(sample, 0.95), 2.2, true)
		draw_arc(c, r, -1.05, 1.05, 28,
				Palette.alpha(Palette.mix(sample, Palette.WHITE, 0.55), 0.70),
				0.9, true)
		draw_circle(c + Vector2(cos(-1.05), sin(-1.05)) * r, 2.0,
				Palette.alpha(sample, 0.95))
		draw_circle(c + Vector2(cos(1.05), sin(1.05)) * r, 2.0,
				Palette.alpha(sample, 0.95))

	func _draw_elite_dash(c: Vector2, s: float) -> void:
		var r := s * 0.28
		var n := 12
		for i in n:
			var a0 := TAU * float(i) / float(n)
			var a1 := a0 + TAU / float(n) * 0.58
			draw_arc(c, r, a0, a1, 4, Palette.alpha(sample, 0.90), 2.2, true)
		draw_polyline(_loop(_poly(c, s * 0.19, 8)),
				Palette.alpha(Palette.ROSE_HOT, 0.35), 1.0, true)

	func _draw_bullet_tail(c: Vector2, s: float) -> void:
		var y := c.y
		var x0 := c.x - s * 0.36
		var x1 := c.x + s * 0.18
		draw_line(Vector2(x0, y), Vector2(x1, y),
				Palette.alpha(sample, 0.10), 12.0, true)
		draw_line(Vector2(x0, y), Vector2(x1, y),
				Palette.alpha(sample, 0.55), 4.0, true)
		draw_line(Vector2(x0, y), Vector2(x1, y),
				Palette.alpha(Palette.WHITE, 0.90), 1.6, true)
		draw_circle(Vector2(x1 + s * 0.06, y), s * 0.10,
				Palette.alpha(Palette.WHITE, 0.14))
		draw_circle(Vector2(x1 + s * 0.06, y), s * 0.05, Palette.WHITE)

	func _draw_grid_surface(c: Vector2, s: float) -> void:
		var area := Rect2(c - Vector2(s * 0.40, s * 0.40),
				Vector2(s * 0.80, s * 0.80))
		draw_rect(area, Palette.alpha(Palette.NAVY, 0.85))
		draw_circle(c, s * 0.24, Palette.alpha(Palette.BG, 0.55))
		for i in 9:
			var t := float(i) / 8.0
			var x := lerpf(area.position.x, area.end.x, t)
			var y := lerpf(area.position.y, area.end.y, t)
			var a := 0.55 if i % 4 == 0 else 0.26
			draw_line(Vector2(x, area.position.y), Vector2(x, area.end.y),
					Palette.alpha(Palette.LINE, a), 1.0)
			draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y),
					Palette.alpha(Palette.LINE, a), 1.0)
		draw_rect(area, Palette.alpha(Palette.LINE, 0.75), false, 1.0)
		var arm := s * 0.075
		var inset := s * 0.04
		var corners := [
			[area.position + Vector2(inset, inset), Vector2.RIGHT, Vector2.DOWN],
			[Vector2(area.end.x - inset, area.position.y + inset),
					Vector2.LEFT, Vector2.DOWN],
			[Vector2(area.position.x + inset, area.end.y - inset),
					Vector2.RIGHT, Vector2.UP],
			[area.end - Vector2(inset, inset), Vector2.LEFT, Vector2.UP],
		]
		for corner in corners:
			var p: Vector2 = corner[0]
			var dx: Vector2 = corner[1]
			var dy: Vector2 = corner[2]
			draw_line(p, p + dx * arm, Palette.alpha(Palette.LINE, 0.90), 1.2, true)
			draw_line(p, p + dy * arm, Palette.alpha(Palette.LINE, 0.90), 1.2, true)

	func _draw_vignette(c: Vector2, s: float) -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Palette.BG)
		draw_circle(c, s * 0.30, Palette.alpha(Palette.NAVY, 0.65))
		for i in 12:
			var t := float(i) / 12.0
			var inset := s * 0.5 * t
			var a := pow(t, 1.8) * 0.085
			var rect := Rect2(Vector2(inset, inset),
					size - Vector2(inset, inset) * 2.0)
			draw_rect(rect, Color(0.003, 0.007, 0.017, a), false, s * 0.055)
		draw_rect(Rect2(Vector2(1.0, 1.0), size - Vector2(2.0, 2.0)),
				Palette.alpha(Palette.LINE, 0.25), false, 1.0)

	func _draw_glitch(c: Vector2, s: float) -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Palette.BG)
		for i in 11:
			var y := s * 0.10 + s * 0.80 * float(i) / 10.0
			var off := sin(float(i) * 7.13) * s * 0.045
			draw_line(Vector2(s * 0.08 + off, y), Vector2(s * 0.92 + off, y),
					Palette.alpha(Palette.LINE, 0.45), 1.0)
		var block := Rect2(c - Vector2(s * 0.20, s * 0.11),
				Vector2(s * 0.40, s * 0.22))
		draw_rect(Rect2(block.position - Vector2(s * 0.035, 0.0), block.size),
				Palette.alpha(Palette.RED_SOFT, 0.16))
		draw_rect(block, Palette.alpha(Palette.CYAN_SOFT, 0.16))
		draw_rect(Rect2(block.position + Vector2(s * 0.035, 0.0), block.size),
				Palette.alpha(Palette.VIOLET, 0.12))
		for i in 14:
			var y2 := s * 0.12 + s * 0.72 * float(i) / 13.0
			draw_line(Vector2(s * 0.30, y2), Vector2(s * 0.70, y2),
					Palette.alpha(Palette.WHITE, 0.05), 1.0)

	func _draw_shockwave(c: Vector2, s: float) -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Palette.BG)
		var r := s * 0.29
		draw_circle(c, r * 0.88, Palette.alpha(Palette.NAVY, 0.55))
		draw_arc(c, r, 0.0, TAU, 40, Palette.alpha(Palette.CYAN_SOFT, 0.18),
				9.0, true)
		draw_arc(c, r, 0.0, TAU, 40, Palette.alpha(Palette.CYAN_SOFT, 0.88),
				2.0, true)
		draw_arc(c, r * 0.82, 0.0, TAU, 32, Palette.alpha(Palette.CYAN, 0.20),
				1.2, true)
		draw_arc(c, r, -0.65, 0.35, 20, Palette.alpha(Palette.WHITE, 0.65),
				1.2, true)

	func _draw_panel(c: Vector2, s: float) -> void:
		if _panel_box == null:
			_panel_box = StyleBoxFlat.new()
			_panel_box.bg_color = Palette.PANEL
			_panel_box.border_color = Palette.LINE
			_panel_box.set_border_width_all(1)
			_panel_box.set_corner_radius_all(4)
			_panel_box.anti_aliasing = true
		var rect := Rect2(c - Vector2(s * 0.32, s * 0.22),
				Vector2(s * 0.64, s * 0.44))
		draw_style_box(_panel_box, rect)
		draw_line(Vector2(rect.position.x + s * 0.06, rect.position.y + s * 0.11),
				Vector2(rect.end.x - s * 0.06, rect.position.y + s * 0.11),
				Palette.alpha(Palette.CYAN, 0.30), 1.0)
		draw_circle(Vector2(rect.position.x + s * 0.08, rect.end.y - s * 0.10),
				s * 0.024, Palette.AMBER)

	func _draw_placeholder(c: Vector2, s: float) -> void:
		var pts := _poly(c, s * 0.22, 4)
		draw_colored_polygon(pts, Palette.alpha(Palette.TEXT_FAINT, 0.10))
		draw_polyline(_loop(pts), Palette.alpha(Palette.TEXT_FAINT, 0.75),
				1.5, true)
		draw_line(c - Vector2(s * 0.07, 0.0), c + Vector2(s * 0.07, 0.0),
				Palette.alpha(Palette.TEXT_DIM, 0.65), 1.0)

	# --- helpers -----------------------------------------------------------

	func _poly(center: Vector2, radius: float, sides: int,
			rot := -PI * 0.5) -> PackedVector2Array:
		var pts := PackedVector2Array()
		var n := maxi(sides, 3)
		for i in n:
			var a := rot + TAU * float(i) / float(n)
			pts.append(center + Vector2(cos(a), sin(a)) * radius)
		return pts

	func _loop(pts: PackedVector2Array) -> PackedVector2Array:
		var out := pts.duplicate()
		if out.size() > 0:
			out.append(out[0])
		return out

	func _max_channel(color: Color) -> float:
		return maxf(color.r, maxf(color.g, color.b))
