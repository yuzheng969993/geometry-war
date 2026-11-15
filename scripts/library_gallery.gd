extends Node2D

# ===========================================================================
# Geometry War — LIBRARY GALLERY
#
# A real-time, code-generated asset browser for the four library modules:
#   ModelLibrary · MaterialLibrary · EffectLibrary · SoundLibrary
#
# Nothing is loaded from disk: fonts are SystemFont, previews are SubViewports
# fed by ModelLibrary.build(), material samples come from MaterialLibrary,
# effects replay into tiny stages and sounds are synthesized on demand.
#
# Layout (logical 1280x720, window 1600x900 via project stretch):
#   header tabs / status line
#   section header + content per tab
#   architecture strip
#   keyboard hints
#
# CLI:
#   --section=models|materials|effects|sounds
#   --shot=<sec>       wait <sec> (default 1.5) then save res://_shot.png + quit
# ===========================================================================

# ---------------------------------------------------------------- layout
const VIEW_W := 1280.0
const VIEW_H := 720.0
const MARGIN := 40.0
const CONTENT_W := 1200.0

const HEADER_H := 74.0
const SECTION_TOP := 78.0
const CONTENT_TOP := 130.0
const CONTENT_H := 422.0
const CONTENT_BOTTOM := 552.0
const ARCH_Y := 574.0
const ARCH_H := 62.0
const FOOTER_RULE_Y := 644.0
const FOOTER_Y := 650.0

const DETAIL_X := 904.0
const DETAIL_W := 336.0
const GRID_W := 844.0

const MODEL_COLS := 3
const MODEL_ROWS := 2
const MODEL_PAGE := MODEL_COLS * MODEL_ROWS
const MODEL_CARD_H := 206.0
const CARD_GAP := 10.0

const FX_COLS := 6
const FX_GAP := 8.0
const FX_MAX_CARD_H := 70.0
const FX_MIN_CARD_H := 48.0
const FX_STAGE_SCALE := 0.34

const MAT_TOKEN_COLS := 4
const MAT_TOKEN_ROWS := 3
const MAT_TOKEN_H := 44.0
const MAT_TOKEN_GAP := 6.0
const MAT_RECIPE_COLS := 6
const MAT_RECIPE_ROWS := 2
const MAT_RECIPE_H := 116.0
const MAT_GAP := 8.0
const MAT_PREVIEW_SCALE := 0.80

const SOUND_PAGE := 15
const SOUND_ROW_H := 26.0

const TAB_NAMES := ["MODELS", "MATERIALS", "EFFECTS", "SOUNDS"]
const TIERS := ["BRIGHT", "MID", "MATTE"]

# ---------------------------------------------------------------- contracts
const MODEL_IDS := [
	"player_ship",
	"enemy_square", "enemy_tri", "enemy_penta", "enemy_gunner", "enemy_orbiter",
	"enemy_splitter", "enemy_layer", "enemy_weaver", "enemy_shielder", "enemy_bomber",
	"boss",
	"bullet_player", "bullet_enemy",
	"pickup",
	"drone", "missile", "mine", "orbital", "well", "hazard",
]

const MATERIAL_IDS := [
	"neon_line", "matte_fill", "soft_halo", "shield_arc", "elite_dash",
	"bullet_tail", "grid_surface", "vignette", "glitch", "shockwave",
]

const EFFECT_IDS := [
	"impact", "impact_crit", "enemy_death", "elite_death", "boss_death", "pickup",
	"shield_break", "wave_clear", "lightning", "shockwave", "glitch",
	"protocol_lock", "slot_pulse", "laser_warning", "muzzle", "thruster",
	"mine_blast", "missile_blast", "nova", "well_pulse",
]

const SOUND_IDS := [
	"shoot", "hit", "explode", "wave", "pickup", "shield", "laser", "missile",
	"mine", "well", "boss_phase", "last_stand", "ui_move", "ui_confirm", "ui_back",
]

const TOKEN_ROLES := [
	"surface", "panel", "line", "text", "text-dim", "cyan", "amber", "violet",
	"red", "enemy", "elite", "mint",
]

# Presentation-only shape names (the real outline comes from shape_points()).
const SHAPE_LABELS := {
	"player_ship": "swept fighter",
	"enemy_square": "antenna drifter",
	"enemy_tri": "swept dart",
	"enemy_penta": "turret tank",
	"enemy_gunner": "three-leg gunner",
	"enemy_orbiter": "satellite ring",
	"enemy_splitter": "shard cluster",
	"enemy_layer": "shell stack",
	"enemy_weaver": "zigzag blade",
	"enemy_shielder": "shield hull",
	"enemy_bomber": "fuse mine",
	"boss": "fortress core",
	"bullet_player": "streak",
	"bullet_enemy": "line",
	"pickup": "diamond",
	"drone": "chevron",
	"missile": "dart",
	"mine": "spikes",
	"orbital": "circle",
	"well": "rings",
	"hazard": "chevron",
}

# Effects that use screen-space shaders or the global glitch overlay; they are
# not auto-looped in the small stages (clicking their card still plays them).
# Every stage keeps a static tier-colored sigil so it never looks empty.
const FX_NO_AUTODEMO := [
	"glitch", "boss_death", "shield_break", "wave_clear", "shockwave", "nova",
	"mine_blast",
]

# ---------------------------------------------------------------- state
var _ui: Control
var _bg_mat: ShaderMaterial = null
var _bg_has_time := false
var _fallback_grid := false
var _time := 0.0
var _fps_tick := 0.0
var _status_label: Label
var _status_dot: ColorRect
var _counts_label: Label

var _tab := -1
var _tab_views: Array = [null, null, null, null]
var _tab_built: Array = [false, false, false, false]
var _tab_buttons: Array = []
var _tab_underlines: Array = []
var _page := [0, 0, 0, 0]

var _initial_tab := 0
var _shot_sec := -1.0

# library data (catalog copies + fallback rows so missing ids still render)
var _models: Array = []
var _recipes: Array = []
var _tokens: Dictionary = {}
var _effects: Array = []
var _sounds: Array = []
var _model_list: Array = []
var _recipe_list: Array = []
var _effect_list: Array = []
var _sound_list: Array = []
var _token_list: Array = []

var _waveforms: Dictionary = {}
var _sound_specs: Dictionary = {}

var _selected_model_id := ""
var _selected_effect_id := ""
var _selected_sound_id := ""
var _playing_sound_id := ""
var _sound_play_left := 0.0

# models tab
var _model_grid_root: Control
var _model_page_cards: Array = []
var _page_model_previews: Array = []
var _detail_model_preview: Dictionary = {}
var _model_detail_holder: Control
var _detail_id: Label
var _detail_role: Label
var _detail_tags: Label
var _detail_shape: Label
var _detail_layers: Label
var _detail_nodes: Label
var _detail_usage: Label
var _model_page_label: Label
var _model_prev: Button
var _model_next: Button

# sounds tab
var _sound_rows_root: Control
var _sound_rows: Array = []
var _sound_page_label: Label
var _sound_prev: Button
var _sound_next: Button

# effects tab
var _effect_cards: Array = []
var _fx_cleanup_tick := 0.0

# styles
var _style_card: StyleBoxFlat
var _style_card_hover: StyleBoxFlat
var _style_card_sel: StyleBoxFlat
var _style_preview: StyleBoxFlat
var _style_stage: StyleBoxFlat
var _style_detail: StyleBoxFlat
var _style_chip: StyleBoxFlat
var _style_arch: StyleBoxFlat
var _style_tab_active: StyleBoxFlat
var _style_tab_idle: StyleBoxFlat
var _style_tab_hover: StyleBoxFlat
var _style_btn: StyleBoxFlat
var _style_btn_hover: StyleBoxFlat
var _style_btn_pressed: StyleBoxFlat
var _style_btn_disabled: StyleBoxFlat
var _style_row_a: StyleBoxFlat
var _style_row_b: StyleBoxFlat
var _style_row_sel: StyleBoxFlat


# ===========================================================================
# Tiny self-drawn helpers (inner classes keep this file self-contained)
# ===========================================================================

class DotField extends Control:
	var dot_color := Color(0.2, 0.3, 0.45, 0.25)
	var step := 14.0

	func _draw() -> void:
		var y := step * 0.5
		while y < size.y:
			var x := step * 0.5
			while x < size.x:
				draw_circle(Vector2(x, y), 0.7, dot_color)
				x += step
			y += step


class StageGlyph extends Control:
	var tint := Color(0.40, 1.00, 1.10, 0.22)
	var mode := "poly"
	var sides := 5

	func _draw() -> void:
		if size.x <= 4.0 or size.y <= 4.0:
			return
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.26
		var faint := Color(tint.r, tint.g, tint.b, tint.a * 0.55)
		match mode:
			"rings":
				draw_arc(c, r * 0.55, 0.0, TAU, 24, tint, 1.0, true)
				draw_arc(c, r, 0.0, TAU, 32, faint, 1.0, true)
			"bars":
				for i in 3:
					var yy := c.y + (float(i) - 1.0) * r * 0.55
					draw_line(Vector2(c.x - r, yy), Vector2(c.x + r, yy), tint, 1.0)
				draw_line(Vector2(c.x, c.y - r), Vector2(c.x, c.y + r), faint, 1.0)
			"zigzag":
				var pts := PackedVector2Array([
					Vector2(c.x - r, c.y + r * 0.4),
					Vector2(c.x - r * 0.4, c.y - r * 0.6),
					Vector2(c.x, c.y + r * 0.4),
					Vector2(c.x + r * 0.5, c.y - r * 0.5),
					Vector2(c.x + r, c.y + r * 0.2),
				])
				draw_polyline(pts, tint, 1.0, true)
			"beam":
				draw_line(Vector2(c.x - r, c.y), Vector2(c.x + r, c.y), tint, 1.0)
				draw_line(Vector2(c.x, c.y - r * 0.7), Vector2(c.x, c.y + r * 0.7),
						faint, 1.0)
			_:
				var poly := PackedVector2Array()
				var n := maxi(sides, 3)
				for i in n:
					var a := -PI * 0.5 + TAU * float(i) / float(n)
					poly.append(c + Vector2(cos(a), sin(a)) * r)
				poly.append(poly[0])
				draw_polyline(poly, tint, 1.0, true)
		draw_circle(c, 1.1, Color(tint.r, tint.g, tint.b, minf(tint.a * 1.8, 0.55)))


class WaveformView extends Control:
	var samples := PackedFloat32Array()
	var idle_color := Color(0.30, 0.80, 0.90, 0.75)
	var hot_color := Color(0.55, 1.20, 1.35, 1.0)
	var base_color := Color(0.12, 0.20, 0.32, 0.70)
	var active := false

	func set_active(v: bool) -> void:
		active = v
		queue_redraw()

	func _draw() -> void:
		if size.x <= 2.0 or size.y <= 2.0:
			return
		var mid := size.y * 0.5
		draw_line(Vector2(1.0, mid), Vector2(size.x - 1.0, mid), base_color, 1.0)
		if samples.is_empty():
			return
		var col := hot_color if active else idle_color
		var n := samples.size()
		var stride := maxi(1, int(ceil(float(n) / maxf(size.x - 2.0, 1.0))))
		var pts := PackedVector2Array()
		var i := 0
		while i < n:
			var x := 1.0 + (float(i) / float(maxi(n - 1, 1))) * (size.x - 2.0)
			var v := clampf(samples[i], -1.0, 1.0)
			pts.append(Vector2(x, mid - v * (mid - 2.0)))
			i += stride
		if pts.size() >= 2:
			draw_polyline(pts, col, 1.0, true)
		if active:
			draw_rect(Rect2(Vector2.ZERO, size), Color(col.r, col.g, col.b, 0.05), true)


# ===========================================================================
# Boot
# ===========================================================================

func _ready() -> void:
	_parse_cli()
	_setup_environment()
	_build_styles()
	_load_data()
	_prime_selection()
	_build_shell()
	_set_tab(_initial_tab)
	if _shot_sec >= 0.0:
		_capture_shot()


func _setup_environment() -> void:
	# Same glow contract as the game (VISUAL V3): only Bright-layer HDR blooms.
	var we := WorldEnvironment.new()
	we.name = "GalleryEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_intensity = 0.26
	env.glow_strength = 0.60
	env.glow_bloom = 0.020
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 1.24
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)


func _parse_cli() -> void:
	var args: Array = []
	args.append_array(OS.get_cmdline_args())
	for a in OS.get_cmdline_user_args():
		if not args.has(a):
			args.append(a)
	for i in args.size():
		var s := str(args[i])
		if s.begins_with("--section="):
			var t := _section_to_tab(s.substr(10))
			if t >= 0:
				_initial_tab = t
		elif s == "--section" and i + 1 < args.size():
			var t2 := _section_to_tab(str(args[i + 1]))
			if t2 >= 0:
				_initial_tab = t2
		elif s.begins_with("--shot="):
			_shot_sec = maxf(0.0, s.substr(7).to_float())
		elif s == "--shot":
			_shot_sec = 1.5


func _section_to_tab(value: String) -> int:
	match value.to_lower():
		"models", "model":
			return 0
		"materials", "material", "mat":
			return 1
		"effects", "effect", "fx":
			return 2
		"sounds", "sound", "audio", "sfx":
			return 3
	return -1


func _capture_shot() -> void:
	var wait := _shot_sec
	if wait < 0.0:
		wait = 1.5
	await get_tree().create_timer(maxf(wait, 0.05)).timeout
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	if img == null:
		push_error("[gallery] screenshot: viewport image unavailable")
	else:
		var err := img.save_png("res://_shot.png")
		if err != OK:
			push_error("[gallery] screenshot save failed (%s)" % str(err))
		else:
			print("[gallery] screenshot saved: res://_shot.png (%dx%d)" % [
				img.get_width(), img.get_height()])
	get_tree().quit()


# ===========================================================================
# Styles
# ===========================================================================

func _build_styles() -> void:
	_style_card = UITheme.panel(
			Palette.alpha(Palette.NAVY, 0.72),
			Palette.alpha(Palette.LINE, 0.85), 3, 1)
	_style_card_hover = UITheme.panel(
			Palette.alpha(Palette.mix(Palette.NAVY, Palette.CYAN_FAINT, 0.06), 0.84),
			Palette.alpha(Palette.CYAN_FAINT, 0.55), 3, 1)
	_style_card_sel = UITheme.panel(
			Palette.alpha(Palette.mix(Palette.NAVY, Palette.CYAN_SOFT, 0.08), 0.92),
			Palette.alpha(Palette.CYAN_SOFT, 0.75), 3, 1)
	_style_preview = UITheme.panel(
			Palette.alpha(Palette.VOID, 0.62),
			Palette.alpha(Palette.LINE, 0.55), 2, 1)
	_style_stage = UITheme.panel(
			Palette.alpha(Palette.VOID, 0.58),
			Palette.alpha(Palette.LINE, 0.45), 2, 1)
	_style_detail = UITheme.panel(
			Palette.alpha(Palette.PANEL, 0.42),
			Palette.alpha(Palette.LINE, 0.75), 3, 1)
	_style_chip = UITheme.panel(
			Palette.alpha(Palette.NAVY, 0.55),
			Palette.alpha(Palette.LINE, 0.70), 3, 1)
	_style_arch = UITheme.panel(
			Palette.alpha(Palette.VOID, 0.45),
			Palette.alpha(Palette.LINE, 0.55), 3, 1)

	_style_tab_active = UITheme.panel(
			Palette.alpha(Palette.mix(Palette.PANEL, Palette.CYAN_SOFT, 0.05), 0.72),
			Palette.alpha(Palette.CYAN_SOFT, 0.35), 3, 1)
	_style_tab_idle = UITheme.panel(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 3, 0)
	_style_tab_hover = UITheme.panel(
			Palette.alpha(Palette.NAVY, 0.55),
			Palette.alpha(Palette.LINE, 0.40), 3, 1)

	_style_btn = UITheme.panel(
			Palette.alpha(Palette.NAVY, 0.82),
			Palette.alpha(Palette.LINE, 0.75), 2, 1)
	_style_btn_hover = UITheme.panel(
			Palette.alpha(Palette.mix(Palette.NAVY, Palette.CYAN_SOFT, 0.08), 0.92),
			Palette.alpha(Palette.CYAN_SOFT, 0.55), 2, 1)
	_style_btn_pressed = UITheme.panel(
			Palette.alpha(Palette.mix(Palette.NAVY, Palette.CYAN_SOFT, 0.14), 0.95),
			Palette.alpha(Palette.CYAN_SOFT, 0.75), 2, 1)
	_style_btn_disabled = UITheme.panel(
			Palette.alpha(Palette.NAVY, 0.45),
			Palette.alpha(Palette.LINE, 0.35), 2, 1)

	_style_row_a = UITheme.panel(
			Palette.alpha(Palette.NAVY, 0.55),
			Palette.alpha(Palette.LINE, 0.30), 2, 1)
	_style_row_b = UITheme.panel(
			Palette.alpha(Palette.PANEL, 0.30),
			Palette.alpha(Palette.LINE, 0.24), 2, 1)
	_style_row_sel = UITheme.panel(
			Palette.alpha(Palette.mix(Palette.NAVY, Palette.CYAN_SOFT, 0.09), 0.92),
			Palette.alpha(Palette.CYAN_SOFT, 0.55), 2, 1)


# ===========================================================================
# Data
# ===========================================================================

func _load_data() -> void:
	# Each library call is isolated in a raw helper: a runtime error inside a
	# library aborts only that helper, and the gallery falls back to MISSING rows.
	_models = _dict_array(_raw_models_catalog())
	var token_dict = _raw_material_tokens()
	_tokens = token_dict if token_dict is Dictionary else {}
	_recipes = _dict_array(_raw_materials_catalog())
	_effects = _dict_array(_raw_effects_catalog())
	_sounds = _dict_array(_raw_sounds_catalog())
	_build_display_lists()


func _raw_models_catalog():
	return ModelLibrary.catalog()


func _raw_material_tokens():
	return MaterialLibrary.tokens()


func _raw_materials_catalog():
	return MaterialLibrary.catalog()


func _raw_effects_catalog():
	return EffectLibrary.catalog()


func _raw_sounds_catalog():
	return SoundLibrary.catalog()


func _dict_array(v) -> Array:
	var out: Array = []
	if v is Array:
		for item in v:
			if item is Dictionary:
				out.append(item)
	return out


func _build_display_lists() -> void:
	_model_list = _merge_catalog(_models, MODEL_IDS)
	_recipe_list = _merge_catalog(_recipes, MATERIAL_IDS)
	_effect_list = _merge_catalog(_effects, EFFECT_IDS)
	_sound_list = _merge_catalog(_sounds, SOUND_IDS)

	_token_list = []
	var roles: Array = []
	for r in TOKEN_ROLES:
		roles.append(str(r))
	for key in _tokens.keys():
		var k := str(key)
		if not roles.has(k):
			roles.append(k)
	for role in roles:
		var tv = _tokens.get(role, null)
		if tv is Dictionary:
			var col = tv.get("color", Palette.RED)
			if not (col is Color):
				col = Palette.RED
			_token_list.append({
				"role": str(role),
				"color": col,
				"usage": str(tv.get("usage", "")),
				"ldr": bool(tv.get("ldr", true)),
				"missing": false,
			})
		else:
			_token_list.append({
				"role": str(role),
				"color": Palette.RED_DIM,
				"usage": "token not returned by MaterialLibrary.tokens()",
				"ldr": true,
				"missing": true,
			})


func _merge_catalog(catalog: Array, expected: Array) -> Array:
	var out: Array = []
	var seen := {}
	for e in catalog:
		if not (e is Dictionary):
			continue
		var id := str(e.get("id", ""))
		if id == "" or seen.has(id):
			continue
		seen[id] = true
		var copy: Dictionary = e.duplicate(true)
		copy["_missing"] = false
		out.append(copy)
	var miss := 0
	for id in expected:
		var sid := str(id)
		if seen.has(sid):
			continue
		out.append({
			"id": sid,
			"name": sid.replace("_", " ").to_upper(),
			"category": "MISSING",
			"tags": PackedStringArray(),
			"role": "",
			"nodes": 0,
			"animated": false,
			"description": "",
			"tier": TIERS[miss % TIERS.size()],
			"duration": 0.0,
			"wave": "",
			"dur": 0.0,
			"use": "",
			"spec": "",
			"usage": "",
			"_missing": true,
		})
		miss += 1
	return out


func _prime_selection() -> void:
	if _selected_model_id == "" and not _model_list.is_empty():
		_selected_model_id = str(_model_list[0].get("id", ""))
	if _selected_effect_id == "" and not _effect_list.is_empty():
		_selected_effect_id = str(_effect_list[0].get("id", ""))
	if _selected_sound_id == "" and not _sound_list.is_empty():
		_selected_sound_id = str(_sound_list[0].get("id", ""))


func _find_entry(list: Array, id: String) -> Dictionary:
	for e in list:
		if e is Dictionary and str(e.get("id", "")) == id:
			return e
	return {}


func _index_of(list: Array, id: String) -> int:
	for i in list.size():
		var e = list[i]
		if e is Dictionary and str(e.get("id", "")) == id:
			return i
	return -1


func _entry_name(e: Dictionary) -> String:
	var n := str(e.get("name", ""))
	if n == "":
		n = str(e.get("id", "?"))
	return n


func _tags_text(v) -> String:
	var parts := PackedStringArray()
	if v is PackedStringArray:
		for t in v:
			parts.append(str(t))
	elif v is Array:
		for t in v:
			parts.append(str(t))
	elif v is String:
		return v
	if parts.is_empty():
		return "—"
	return "  ·  ".join(parts)


func _tags_lower(e: Dictionary) -> String:
	return _tags_text(e.get("tags", [])).to_lower()


func _counts_text() -> String:
	return "%d MODELS  ·  %d RECIPES  ·  %d EFFECTS  ·  %d SOUNDS" % [
		_model_list.size(), _recipe_list.size(), _effect_list.size(), _sound_list.size()]


# ===========================================================================
# Shell: background, header, architecture, footer
# ===========================================================================

func _build_shell() -> void:
	var layer := CanvasLayer.new()
	layer.name = "GalleryUI"
	add_child(layer)

	_ui = Control.new()
	_ui.name = "UI"
	_ui.position = Vector2.ZERO
	_ui.size = Vector2(VIEW_W, VIEW_H)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_ui)

	_build_background()
	_build_header()
	_build_architecture()
	_build_footer()


func _build_background() -> void:
	var bg := ColorRect.new()
	bg.name = "GridBackground"
	bg.position = Vector2.ZERO
	bg.size = Vector2(VIEW_W, VIEW_H)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.color = Palette.BG
	_ui.add_child(bg)

	var mat = _raw_grid_material()
	if mat is ShaderMaterial and mat.shader != null:
		_bg_mat = mat
		var uniforms := {}
		for u in mat.shader.get_shader_uniform_list():
			if u is Dictionary:
				uniforms[str(u.get("name", ""))] = true
		if uniforms.has("arena_size"):
			mat.set_shader_parameter("arena_size", Vector2(VIEW_W, VIEW_H))
		if uniforms.has("step_px"):
			mat.set_shader_parameter("step_px", 40.0)
		if uniforms.has("heat"):
			mat.set_shader_parameter("heat", 0.0)
		if uniforms.has("ripples"):
			var rb := PackedVector4Array()
			rb.resize(10)
			for i in 10:
				rb[i] = Vector4(0.0, 0.0, -1.0, 0.0)
			mat.set_shader_parameter("ripples", rb)
		if uniforms.has("time"):
			mat.set_shader_parameter("time", 0.0)
			_bg_has_time = true
		bg.material = mat
	else:
		# No material library yet: fall back to a quiet hand-drawn grid.
		_fallback_grid = true
		bg.color = Color(0, 0, 0, 0)
		queue_redraw()


func _raw_grid_material():
	return MaterialLibrary.grid_material()


func _draw() -> void:
	if not _fallback_grid:
		return
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Palette.BG, true)
	var step := 40.0
	var y := 0.0
	while y <= VIEW_H:
		var major := int(round(y / step)) % 4 == 0
		var col := Palette.alpha(Palette.LINE, 0.16 if major else 0.08)
		draw_line(Vector2(0, y), Vector2(VIEW_W, y), col, 1.0)
		y += step
	var x := 0.0
	while x <= VIEW_W:
		var major2 := int(round(x / step)) % 4 == 0
		var col2 := Palette.alpha(Palette.LINE, 0.16 if major2 else 0.08)
		draw_line(Vector2(x, 0), Vector2(x, VIEW_H), col2, 1.0)
		x += step


func _build_header() -> void:
	var band := ColorRect.new()
	band.position = Vector2.ZERO
	band.size = Vector2(VIEW_W, HEADER_H)
	band.color = Palette.alpha(Palette.mix(Palette.VOID, Palette.BG, 0.35), 0.90)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(band)

	var title := _label(_ui, "GEOMETRY WAR / ASSET SYSTEM",
			Vector2(MARGIN, 14), Vector2(460, 26), 17, Palette.TEXT, false)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var chip := _panel_node(_ui, Vector2(340, 18), Vector2(64, 18), _style_chip)
	var chip_lbl := _label(chip, "V1 · LIB",
			Vector2(0, 0), Vector2(64, 18), 7, Palette.TEXT_DIM, true)
	chip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	_status_dot = ColorRect.new()
	_status_dot.position = Vector2(MARGIN, 58)
	_status_dot.size = Vector2(5, 5)
	_status_dot.color = Palette.CYAN_SOFT
	_status_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_status_dot)

	_status_label = _label(_ui,
			"Blender-authored edge loops · generated JSON + nebula textures · live in-engine · 60 FPS",
			Vector2(52, 52), Vector2(760, 16), 8.5, Palette.TEXT_DIM, true)
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	_counts_label = _label(_ui, _counts_text(),
			Vector2(820, 52), Vector2(420, 16), 7.5, Palette.TEXT_FAINT, true)
	_counts_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_counts_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var rule := ColorRect.new()
	rule.position = Vector2(MARGIN, HEADER_H - 1.0)
	rule.size = Vector2(CONTENT_W, 1)
	rule.color = Palette.alpha(Palette.LINE, 0.60)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(rule)

	var tab_w := 112.0
	var tab_gap := 8.0
	var tabs_x := VIEW_W - MARGIN - (TAB_NAMES.size() * tab_w + (TAB_NAMES.size() - 1) * tab_gap)
	for i in TAB_NAMES.size():
		var x := tabs_x + i * (tab_w + tab_gap)
		var b := _button_node(_ui, TAB_NAMES[i], Vector2(x, 12),
				Vector2(tab_w, 28), _set_tab.bind(i), 9)
		b.add_theme_color_override("font_color", Palette.TEXT_DIM)
		b.add_theme_color_override("font_hover_color", Palette.TEXT)
		b.add_theme_stylebox_override("normal", _style_tab_idle)
		b.add_theme_stylebox_override("hover", _style_tab_hover)
		b.add_theme_stylebox_override("pressed", _style_tab_active)
		_tab_buttons.append(b)

		var underline := ColorRect.new()
		underline.position = Vector2(x + 20, 41)
		underline.size = Vector2(tab_w - 40, 1)
		underline.color = Palette.alpha(Palette.CYAN_SOFT, 0.85)
		underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
		underline.visible = false
		_ui.add_child(underline)
		_tab_underlines.append(underline)


func _build_architecture() -> void:
	var band := ColorRect.new()
	band.position = Vector2(0, CONTENT_BOTTOM)
	band.size = Vector2(VIEW_W, VIEW_H - CONTENT_BOTTOM)
	band.color = Palette.alpha(Palette.VOID, 0.52)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(band)

	var cap := _label(_ui, "ARCHITECTURE",
			Vector2(MARGIN, 558), Vector2(300, 12), 7.5, Palette.TEXT_FAINT, true)
	cap.add_theme_constant_override("outline_size", 0)

	var left := _panel_node(_ui, Vector2(MARGIN, ARCH_Y), Vector2(296, ARCH_H), _style_arch)
	_label(left, "ModelLibrary", Vector2(10, 6), Vector2(276, 14), 9.5, Palette.TEXT, true)
	var left_desc := _label(left,
			_wrap_text("Ships, enemies, bosses, bullets and pickups. Outputs Node2D builds, shape points and stroke roles.",
					7, 276, false, 2),
			Vector2(10, 21), Vector2(276, 34), 7, Palette.TEXT_DIM, false)
	left_desc.autowrap_mode = TextServer.AUTOWRAP_OFF
	left_desc.max_lines_visible = 2
	left_desc.clip_text = true

	_arch_arrow(Vector2(342, ARCH_Y + ARCH_H * 0.5 - 8))

	var mid := Control.new()
	mid.position = Vector2(360, ARCH_Y)
	mid.size = Vector2(476, ARCH_H)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(mid)
	var mid_rows := [
		["MaterialLibrary", "tokens · line / fill / halo · grid & panel recipes"],
		["EffectLibrary", "tiered impact, death, pickup and UI effects"],
		["SoundLibrary", "PCM synth recipes rendered on demand"],
	]
	var row_h := (ARCH_H - 2.0 * 3.0) / 3.0
	for i in mid_rows.size():
		var row := _panel_node(mid, Vector2(0, i * (row_h + 3.0)), Vector2(476, row_h), _style_arch)
		var nm := _label(row, str(mid_rows[i][0]), Vector2(8, 2), Vector2(112, row_h - 4), 8.5,
				Palette.TEXT, true)
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var ds := _label(row, _clip_text(str(mid_rows[i][1]), 7, 346, false),
				Vector2(122, 2), Vector2(346, row_h - 4), 7,
				Palette.TEXT_DIM, false)
		ds.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ds.clip_text = true

	_arch_arrow(Vector2(842, ARCH_Y + ARCH_H * 0.5 - 8))

	var right := Control.new()
	right.position = Vector2(860, ARCH_Y)
	right.size = Vector2(380, ARCH_H)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(right)
	var right_rows := [
		["GAME RUNTIME", "reads the same builds, recipes and synth specs in play"],
		["REAL-TIME GALLERY", "this screen: same public APIs, no game loop"],
	]
	var rrow_h := (ARCH_H - 4.0) * 0.5
	for i in right_rows.size():
		var row2 := _panel_node(right, Vector2(0, i * (rrow_h + 4.0)), Vector2(380, rrow_h),
				_style_arch)
		var nm2 := _label(row2, str(right_rows[i][0]), Vector2(10, 3), Vector2(360, 12), 8,
				Palette.TEXT, true)
		nm2.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var ds2 := _label(row2, _clip_text(str(right_rows[i][1]), 7, 360, false),
				Vector2(10, 14), Vector2(360, 12), 7,
				Palette.TEXT_DIM, false)
		ds2.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ds2.clip_text = true


func _arch_arrow(pos: Vector2) -> void:
	var line := ColorRect.new()
	line.position = pos + Vector2(2, 7)
	line.size = Vector2(12, 1)
	line.color = Palette.alpha(Palette.CYAN_FAINT, 0.55)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(line)
	var arrow := _label(_ui, ">", pos + Vector2(10, -2), Vector2(12, 16), 10,
			Palette.CYAN_FAINT, true)
	arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _build_footer() -> void:
	var rule := ColorRect.new()
	rule.position = Vector2(MARGIN, FOOTER_RULE_Y)
	rule.size = Vector2(CONTENT_W, 1)
	rule.color = Palette.alpha(Palette.LINE, 0.45)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(rule)

	var hints := _label(_ui,
			"1-4  TABS   ·   LEFT/RIGHT OR PGUP/PGDN  PAGE   ·   ENTER  REPLAY   ·   CLICK  SELECT / PLAY",
			Vector2(MARGIN, FOOTER_Y), Vector2(900, 14), 7.5, Palette.TEXT_FAINT, true)
	hints.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var right := _label(_ui, "GEOMETRY WAR · ASSET SYSTEM · LIBRARY V1",
			Vector2(760, FOOTER_Y), Vector2(480, 14), 7.5, Palette.TEXT_DIM, true)
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


# ===========================================================================
# Shared widget helpers
# ===========================================================================

func _label(parent: Node, text: String, pos: Vector2, sz: Vector2,
		font_size: int, color: Color, mono := false) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = sz
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	if mono:
		UITheme.apply_data(l, font_size, color)
	else:
		UITheme.apply_label(l, font_size, color)
	parent.add_child(l)
	return l


func _panel_node(parent: Node, pos: Vector2, sz: Vector2, style: StyleBoxFlat) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", style)
	parent.add_child(p)
	return p


func _button_node(parent: Node, text: String, pos: Vector2, sz: Vector2,
		cb: Callable, font_size := 8) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", UITheme.mono_tracked(1))
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Palette.TEXT_DIM)
	b.add_theme_color_override("font_hover_color", Palette.TEXT)
	b.add_theme_color_override("font_pressed_color", Palette.CYAN_SOFT)
	b.add_theme_color_override("font_disabled_color", Palette.alpha(Palette.TEXT_FAINT, 0.65))
	b.add_theme_stylebox_override("normal", _style_btn)
	b.add_theme_stylebox_override("hover", _style_btn_hover)
	b.add_theme_stylebox_override("pressed", _style_btn_pressed)
	b.add_theme_stylebox_override("disabled", _style_btn_disabled)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if cb.is_valid():
		b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _clear_children(parent: Node) -> void:
	if parent == null:
		return
	for c in parent.get_children():
		c.visible = false
		c.queue_free()


func _fill_missing_label(parent: Control, text: String, pos: Vector2, sz: Vector2,
		font_size := 8) -> Label:
	var l := _label(parent, text, pos, sz, font_size, Palette.AMBER_SOFT, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


# ---------------------------------------------------------------- text fit
# UI labels are drawn without containers, so the gallery measures text itself.
# This keeps every card self-contained even if a library adds longer copy.

func _font_for(mono: bool) -> Font:
	return UITheme.mono_tracked(1) if mono else UITheme.sans_tracked(2)


func _text_width(text: String, font_size: int, mono: bool) -> float:
	return _font_for(mono).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			font_size).x


func _clip_text(text: String, font_size: int, width: float, mono: bool) -> String:
	if text == "":
		return ""
	if _text_width(text, font_size, mono) <= width:
		return text
	var out := text
	var ell := "…"
	while out.length() > 1 and _text_width(out + ell, font_size, mono) > width:
		out = out.substr(0, out.length() - 1)
	return out + ell


func _wrap_text(text: String, font_size: int, width: float, mono: bool,
		max_lines: int) -> String:
	if text == "" or max_lines <= 0:
		return ""
	var raw_words := text.split(" ", false)
	if raw_words.is_empty():
		return ""
	# Hard-break unbreakable tokens (shader paths, long ids) so a single word
	# can never bleed into the next card.
	var words := PackedStringArray()
	for wi in raw_words.size():
		var raw := str(raw_words[wi])
		if _text_width(raw, font_size, mono) <= width:
			words.append(raw)
			continue
		var chunk := ""
		for ci in raw.length():
			var ch := raw.substr(ci, 1)
			if chunk != "" and _text_width(chunk + ch, font_size, mono) > width:
				words.append(chunk)
				chunk = ch
			else:
				chunk += ch
		if chunk != "":
			words.append(chunk)
	var lines := PackedStringArray()
	var cur := ""
	var overflow := false
	for wi in words.size():
		var word := str(words[wi])
		var test := word if cur == "" else cur + " " + word
		if cur == "" or _text_width(test, font_size, mono) <= width:
			cur = test
		else:
			lines.append(cur)
			cur = word
			if lines.size() >= max_lines:
				overflow = true
				break
	if not overflow and cur != "":
		if lines.size() < max_lines:
			lines.append(cur)
		else:
			overflow = true
	if overflow:
		if lines.is_empty():
			lines.append(cur)
		var last := lines[lines.size() - 1]
		var ell := "…"
		while last.length() > 1 and _text_width(last + ell, font_size, mono) > width:
			last = last.substr(0, last.length() - 1)
		lines[lines.size() - 1] = last + ell
	return "\n".join(lines)


# ===========================================================================
# Tabs
# ===========================================================================

func _set_tab(index: int) -> void:
	if index < 0 or index >= TAB_NAMES.size():
		return
	if index == _tab and _tab_built[index]:
		return
	_tab = index
	_ensure_tab(index)

	for i in TAB_NAMES.size():
		var active := i == index
		var view = _tab_views[i]
		if view is Control:
			view.visible = active
		if i < _tab_buttons.size():
			var b: Button = _tab_buttons[i]
			b.add_theme_stylebox_override("normal",
					_style_tab_active if active else _style_tab_idle)
			b.add_theme_stylebox_override("hover",
					_style_tab_active if active else _style_tab_hover)
			b.add_theme_color_override("font_color",
					Palette.TEXT if active else Palette.TEXT_DIM)
		if i < _tab_underlines.size():
			_tab_underlines[i].visible = active

	_set_model_previews_active(index == 0)
	if index == 2:
		_prime_effect_loops()


func _ensure_tab(index: int) -> void:
	if _tab_built[index]:
		return
	_tab_built[index] = true
	var root := Control.new()
	root.name = "Tab%s" % TAB_NAMES[index]
	root.position = Vector2.ZERO
	root.size = Vector2(VIEW_W, VIEW_H)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.visible = false
	_ui.add_child(root)
	_tab_views[index] = root
	match index:
		0:
			_build_models_tab(root)
		1:
			_build_materials_tab(root)
		2:
			_build_effects_tab(root)
		3:
			_build_sounds_tab(root)


func _build_section_header(root: Control, title_text: String, desc: String,
		chip_text: String, summary: String, paged: bool) -> Dictionary:
	var title := _label(root, title_text, Vector2(MARGIN, SECTION_TOP),
			Vector2(700, 34), 24, Palette.TEXT, false)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var d := _label(root, _clip_text(desc, 8, 950, false),
			Vector2(MARGIN, 110), Vector2(950, 14),
			8, Palette.TEXT_DIM, false)
	d.clip_text = true
	d.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var chip := _panel_node(root, Vector2(1020, 80), Vector2(220, 18), _style_chip)
	var chip_lbl := _label(chip, chip_text, Vector2.ZERO, Vector2(220, 18),
			7, Palette.TEXT_DIM, true)
	chip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var out := {}
	if paged:
		var pl := _label(root, "", Vector2(1020, 102), Vector2(94, 20),
				7.5, Palette.TEXT_DIM, true)
		pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var prev := _button_node(root, "PREV", Vector2(1118, 102), Vector2(56, 20),
				_on_prev_page, 7)
		var next := _button_node(root, "NEXT", Vector2(1184, 102), Vector2(56, 20),
				_on_next_page, 7)
		out = {"page_label": pl, "prev": prev, "next": next}
	else:
		var info := _label(root, summary, Vector2(1020, 102), Vector2(220, 18),
				7.5, Palette.TEXT_FAINT, true)
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var rule := ColorRect.new()
	rule.position = Vector2(MARGIN, 124)
	rule.size = Vector2(CONTENT_W, 1)
	rule.color = Palette.alpha(Palette.LINE, 0.55)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(rule)
	return out


func _on_prev_page() -> void:
	_change_page(-1)


func _on_next_page() -> void:
	_change_page(1)


func _change_page(delta: int) -> void:
	var pages := 1
	if _tab == 0:
		pages = _model_page_count()
	elif _tab == 3:
		pages = _sound_page_count()
	else:
		return
	if pages <= 1:
		return
	var p: int = _page[_tab] + delta
	while p < 0:
		p += pages
	while p >= pages:
		p -= pages
	if p == _page[_tab]:
		return
	_page[_tab] = p
	if _tab == 0:
		_rebuild_model_page()
	else:
		_rebuild_sound_page()
	_refresh_counts()


func _refresh_counts() -> void:
	if _counts_label != null:
		_counts_label.text = _counts_text()


# ===========================================================================
# MODELS tab
# ===========================================================================

func _model_page_count() -> int:
	return maxi(1, int(ceil(float(_model_list.size()) / float(MODEL_PAGE))))


func _build_models_tab(root: Control) -> void:
	var count := _model_list.size()
	var total := maxi(MODEL_IDS.size(), count)
	var head := _build_section_header(root, "Models",
			"Blender hulls and detail loops, normalized into edge loops and rebuilt as live line art. Code primitives remain the fallback.",
			"MODEL LIBRARY · %d / %d" % [count, total], "", true)
	_model_page_label = head.get("page_label")
	_model_prev = head.get("prev")
	_model_next = head.get("next")

	_model_grid_root = Control.new()
	_model_grid_root.position = Vector2(MARGIN, CONTENT_TOP)
	_model_grid_root.size = Vector2(GRID_W, CONTENT_H)
	_model_grid_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_model_grid_root)

	_build_detail_panel(root)
	_rebuild_model_page()


func _build_detail_panel(root: Control) -> void:
	var panel := _panel_node(root, Vector2(DETAIL_X, CONTENT_TOP),
			Vector2(DETAIL_W, CONTENT_H), _style_detail)
	_label(panel, "SELECTED MODEL", Vector2(12, 8), Vector2(220, 12), 7.5,
			Palette.TEXT_FAINT, true)

	_model_detail_holder = Control.new()
	_model_detail_holder.position = Vector2(10, 22)
	_model_detail_holder.size = Vector2(DETAIL_W - 20.0, 146)
	_model_detail_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_model_detail_holder)

	_detail_id = _label(panel, "—", Vector2(12, 172), Vector2(DETAIL_W - 24, 16),
			11.5, Palette.CYAN_SOFT, true)
	_detail_id.clip_text = true

	_detail_role = _label(panel, "", Vector2(12, 190), Vector2(DETAIL_W - 24, 24),
			8, Palette.TEXT_DIM, false)
	_detail_role.autowrap_mode = TextServer.AUTOWRAP_OFF
	_detail_role.max_lines_visible = 2
	_detail_role.clip_text = true

	_detail_tags = _label(panel, "", Vector2(12, 216), Vector2(DETAIL_W - 24, 24),
			7.5, Palette.TEXT_FAINT, true)
	_detail_tags.autowrap_mode = TextServer.AUTOWRAP_OFF
	_detail_tags.max_lines_visible = 2
	_detail_tags.clip_text = true

	var div1 := ColorRect.new()
	div1.position = Vector2(12, 242)
	div1.size = Vector2(DETAIL_W - 24, 1)
	div1.color = Palette.alpha(Palette.LINE, 0.55)
	div1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(div1)

	var cell_w := (DETAIL_W - 24.0) / 3.0
	var stats := [
		["SHAPE PTS", "_detail_shape"],
		["LAYERS", "_detail_layers"],
		["NODES", "_detail_nodes"],
	]
	for i in stats.size():
		var cx := 12.0 + i * cell_w
		_label(panel, str(stats[i][0]), Vector2(cx, 250), Vector2(cell_w - 4, 10),
				6.5, Palette.TEXT_FAINT, true)
		var val := _label(panel, "—", Vector2(cx, 260), Vector2(cell_w - 4, 20),
				11, Palette.TEXT, true)
		match i:
			0:
				_detail_shape = val
			1:
				_detail_layers = val
			2:
				_detail_nodes = val

	var div2 := ColorRect.new()
	div2.position = Vector2(12, 288)
	div2.size = Vector2(DETAIL_W - 24, 1)
	div2.color = Palette.alpha(Palette.LINE, 0.55)
	div2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(div2)

	_label(panel, "USAGE", Vector2(12, 296), Vector2(120, 10), 6.5,
			Palette.TEXT_FAINT, true)
	_detail_usage = _label(panel, "", Vector2(12, 308), Vector2(DETAIL_W - 24, 56),
			8, Palette.TEXT_DIM, false)
	_detail_usage.autowrap_mode = TextServer.AUTOWRAP_OFF
	_detail_usage.max_lines_visible = 4
	_detail_usage.clip_text = true

	var note := _label(panel,
			_wrap_text("ModelLibrary.build(id, {animated=true})  ·  live SubViewport",
					7, DETAIL_W - 24, true, 2),
			Vector2(12, 382), Vector2(DETAIL_W - 24, 26), 7, Palette.TEXT_FAINT, true)
	note.autowrap_mode = TextServer.AUTOWRAP_OFF
	note.max_lines_visible = 2
	note.clip_text = true


func _rebuild_model_page() -> void:
	if _model_grid_root == null:
		return
	var pages := _model_page_count()
	_page[0] = clampi(_page[0], 0, pages - 1)
	var start: int = _page[0] * MODEL_PAGE

	# Keep the detail panel in sync with the visible page.
	var selection_here := false
	for i in MODEL_PAGE:
		var idx: int = start + i
		if idx >= _model_list.size():
			break
		if str(_model_list[idx].get("id", "")) == _selected_model_id:
			selection_here = true
			break
	if not selection_here and start < _model_list.size():
		_selected_model_id = str(_model_list[start].get("id", ""))

	_clear_children(_model_grid_root)
	_model_page_cards.clear()
	_page_model_previews.clear()

	var card_w := (GRID_W - CARD_GAP * float(MODEL_COLS - 1)) / float(MODEL_COLS)
	for i in MODEL_PAGE:
		var idx: int = start + i
		if idx >= _model_list.size():
			break
		var entry: Dictionary = _model_list[idx]
		var col := i % MODEL_COLS
		var row := i / MODEL_COLS
		var pos := Vector2(col * (card_w + CARD_GAP), row * (MODEL_CARD_H + CARD_GAP))
		_build_model_card(entry, pos, Vector2(card_w, MODEL_CARD_H))

	_refresh_model_pager()
	_update_model_detail()


func _build_model_card(entry: Dictionary, pos: Vector2, sz: Vector2) -> void:
	var id := str(entry.get("id", "?"))
	var missing := bool(entry.get("_missing", false))
	var card := _panel_node(_model_grid_root, pos, sz, _style_card)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(_on_model_card_input.bind(id))
	card.mouse_entered.connect(_on_model_card_hover.bind(card, id, true))
	card.mouse_exited.connect(_on_model_card_hover.bind(card, id, false))
	_model_page_cards.append({"id": id, "panel": card})

	var view_size := Vector2(sz.x - 12.0, 104.0)
	var pv = _add_model_preview(card, id, Vector2(6, 6), view_size, 2.6)
	if not (pv is Dictionary):
		pv = {}
	_page_model_previews.append(pv)
	var layers := int(pv.get("layers", 0))
	var nodes := int(entry.get("nodes", 0))
	if nodes <= 0:
		nodes = int(pv.get("count", 0))
	var pts := _shape_point_count(id)

	var category := str(entry.get("category", "")).to_upper()
	if missing or category == "":
		category = "MISSING"
	var cat_color := Palette.AMBER_SOFT if category == "MISSING" else Palette.CYAN_FAINT
	var cat_lbl := _label(card, _clip_text(category, 7, sz.x - 16, true),
			Vector2(8, 115), Vector2(sz.x - 16, 10), 7, cat_color, true)
	cat_lbl.clip_text = true

	var name_lbl := _label(card,
			_clip_text(_entry_name(entry), 12, sz.x - 16, false),
			Vector2(8, 125), Vector2(sz.x - 16, 18), 12, Palette.TEXT, false)
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lbl.clip_text = true

	var role_color := _model_role_color(entry)
	var tags_text := _tags_text(entry.get("tags", [])).to_upper()
	var tags_lbl := _label(card, _clip_text(tags_text, 7, sz.x - 16, true),
			Vector2(8, 144), Vector2(sz.x - 16, 11), 7, role_color, true)
	tags_lbl.clip_text = true

	var role_lbl := _label(card,
			_clip_text(str(entry.get("role", "")), 8, sz.x - 16, false),
			Vector2(8, 157), Vector2(sz.x - 16, 12), 8, Palette.TEXT_FAINT, false)
	role_lbl.clip_text = true

	_build_spec_row(card, 8, 176, sz.x - 16, entry, layers, pts, nodes,
			role_color, missing)


func _build_spec_row(card: Panel, x: float, y: float, w: float,
		entry: Dictionary, layers: int, pts: int, nodes: int,
		role_color: Color, missing: bool) -> void:
	var caps := ["SHAPE", "LAYERS", "COLOR", "NODES"]
	var vals := [
		_shape_label(entry, pts),
		str(layers) if layers > 0 else "—",
		_model_color_role(entry),
		str(nodes),
	]
	var col_w := w / 4.0
	for i in caps.size():
		var cx := x + i * col_w
		_label(card, caps[i], Vector2(cx, y), Vector2(col_w - 2, 8), 6.5,
				Palette.TEXT_FAINT, true)
		var col := role_color if i == 2 else Palette.TEXT
		if missing:
			col = Palette.AMBER_SOFT
		var val := _label(card, _clip_text(vals[i], 8, col_w - 2, true),
				Vector2(cx, y + 9), Vector2(col_w - 2, 13), 8, col, true)
		val.clip_text = true


func _shape_label(entry: Dictionary, pts: int) -> String:
	var id := str(entry.get("id", ""))
	if SHAPE_LABELS.has(id):
		return str(SHAPE_LABELS[id])
	if pts > 0:
		return "%d pts" % pts
	return "—"


func _shape_point_count(id: String) -> int:
	var pts = _raw_shape_points(id)
	if pts is PackedVector2Array:
		return pts.size()
	if pts is Array:
		return pts.size()
	return 0


func _model_color_role(entry: Dictionary) -> String:
	var id := str(entry.get("id", ""))
	var tags := _tags_lower(entry)
	if tags.contains("elite") or id == "boss":
		return "elite"
	if id.begins_with("enemy_"):
		return "enemy"
	if id == "bullet_enemy" or id == "hazard" or id == "mine":
		return "red"
	if id == "pickup":
		return "amber"
	if id == "well":
		return "violet"
	return "cyan"


func _model_role_color(entry: Dictionary) -> Color:
	match _model_color_role(entry):
		"enemy":
			return Palette.ROSE_HOT
		"elite":
			return Palette.AMBER_SOFT
		"red":
			return Palette.RED_SOFT
		"amber":
			return Palette.AMBER_SOFT
		"violet":
			return Palette.VIOLET
		"mint":
			return Palette.MINT
	return Palette.CYAN_SOFT


func _model_usage(entry: Dictionary) -> String:
	var custom := str(entry.get("usage", ""))
	if custom != "":
		return custom
	var id := str(entry.get("id", ""))
	if id == "player_ship":
		return "Player silhouette, thruster and shield rings; rebuilt every spawn from code."
	if id == "pickup":
		return "Pickup beacon; amber pulse and collection FX anchor."
	if id.begins_with("enemy_"):
		return "Wave spawn; outline and collision share shape_points(); elite ring optional."
	if id == "boss":
		return "Boss body and layered core; death FX, HUD anchor and shockwave source."
	if id.begins_with("bullet_"):
		return "Projectile visual; bright core plus additive halo, no texture atlas."
	if id == "well":
		return "Gravity well visual; violet rings drive the pull telegraph."
	if id == "mine" or id == "hazard":
		return "Hazard marker; red-only palette use, detonation FX hook."
	return "Realtime preview from ModelLibrary.build(id, { animated = true })."


func _add_model_preview(parent: Control, id: String, pos: Vector2,
		view_size: Vector2, max_fit: float) -> Dictionary:
	var frame := _panel_node(parent, pos, view_size, _style_preview)

	var dots := DotField.new()
	dots.position = Vector2(1, 1)
	dots.size = view_size - Vector2(2, 2)
	dots.step = 14.0
	dots.dot_color = Palette.alpha(Palette.LINE, 0.30)
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(dots)

	var model = _raw_model_build(id, {"animated": true, "scale": 1.0})
	var svp: SubViewport = null
	var count := 0
	var layers := 0
	if model == null:
		_fill_missing_label(frame, "MISSING", Vector2(0, view_size.y * 0.5 - 8),
				Vector2(view_size.x, 16), 8)
	else:
		var svc := SubViewportContainer.new()
		svc.position = Vector2(1, 1)
		svc.size = view_size - Vector2(2, 2)
		svc.stretch = true
		svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(svc)
		svp = SubViewport.new()
		svp.size = Vector2i(maxi(1, int(view_size.x - 2.0)),
				maxi(1, int(view_size.y - 2.0)))
		svp.transparent_bg = true
		svp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		svp.msaa_2d = Viewport.MSAA_2X
		svp.use_hdr_2d = true
		svc.add_child(svp)
		model.position = Vector2.ZERO
		svp.add_child(model)
		_fit_model_in_view(model, Vector2(svp.size), 12.0, max_fit)
		count = _count_nodes(model)
		layers = maxi(1, model.get_child_count())

	var id_lbl := _label(frame, _clip_text(id, 7, view_size.x - 16, true),
			Vector2(8, 4), Vector2(view_size.x - 16, 11), 7,
			Palette.TEXT_FAINT, true)
	id_lbl.clip_text = true
	var node_lbl := _label(frame, "%d nodes" % count,
			Vector2(view_size.x - 96, view_size.y - 15), Vector2(88, 11),
			7, Palette.TEXT_FAINT, true)
	node_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	return {"frame": frame, "viewport": svp, "model": model,
			"count": count, "layers": layers}


func _count_nodes(n: Node) -> int:
	var total := 1
	for c in n.get_children():
		total += _count_nodes(c)
	return total


func _raw_model_build(id: String, opts: Dictionary):
	return ModelLibrary.build(id, opts)


func _raw_shape_points(id: String):
	return ModelLibrary.shape_points(id)


# Fit the built model inside its preview viewport. Model radii vary from 5px
# bullets to a 73px boss aura; bounds-based fitting keeps every card readable
# without clipping and without baking any size table into the gallery.
func _fit_model_in_view(model: Node2D, view_size: Vector2,
		margin: float, max_scale: float) -> void:
	var bounds := _model_bounds(model)
	if bounds.size.x <= 0.01 and bounds.size.y <= 0.01:
		model.position = view_size * 0.5
		return
	var avail := Vector2(maxf(view_size.x - margin * 2.0, 8.0),
			maxf(view_size.y - margin * 2.0, 8.0))
	var factor := minf(avail.x / bounds.size.x, avail.y / bounds.size.y)
	factor = clampf(factor, 0.05, max_scale)
	var center := bounds.position + bounds.size * 0.5
	model.scale = model.scale * factor
	model.position = view_size * 0.5 - center * factor


func _model_bounds(root: Node) -> Rect2:
	var acc: Array = [false, Vector2(INF, INF), Vector2(-INF, -INF)]
	_collect_model_bounds(root, acc)
	if not bool(acc[0]):
		return Rect2()
	var mn: Vector2 = acc[1]
	var mx: Vector2 = acc[2]
	return Rect2(mn, mx - mn)


func _collect_model_bounds(node: Node, acc: Array) -> void:
	if node is Line2D:
		var line := node as Line2D
		var xf := line.get_global_transform()
		for p in line.points:
			_add_bounds_point(acc, xf * p)
	elif node is Polygon2D:
		var poly := node as Polygon2D
		var xf2 := poly.get_global_transform()
		for p in poly.polygon:
			_add_bounds_point(acc, xf2 * p)
	for c in node.get_children():
		_collect_model_bounds(c, acc)


func _add_bounds_point(acc: Array, p: Vector2) -> void:
	acc[0] = true
	var mn: Vector2 = acc[1]
	var mx: Vector2 = acc[2]
	acc[1] = Vector2(minf(mn.x, p.x), minf(mn.y, p.y))
	acc[2] = Vector2(maxf(mx.x, p.x), maxf(mx.y, p.y))


func _set_model_previews_active(active: bool) -> void:
	var update := SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	var process_mode := Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	for pv in _page_model_previews:
		_apply_preview_state(pv, update, process_mode)
	_apply_preview_state(_detail_model_preview, update, process_mode)


func _apply_preview_state(pv, update: int, process_mode: int) -> void:
	if not (pv is Dictionary) or (pv as Dictionary).is_empty():
		return
	var model = pv.get("model")
	if is_instance_valid(model):
		model.process_mode = process_mode
	var vp = pv.get("viewport")
	if is_instance_valid(vp):
		vp.render_target_update_mode = update


func _on_model_card_input(event: InputEvent, id: String) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_selected_model_id = id
			_restyle_model_cards()
			_update_model_detail()


func _on_model_card_hover(card: Panel, id: String, entered: bool) -> void:
	if not is_instance_valid(card):
		return
	if id == _selected_model_id:
		card.add_theme_stylebox_override("panel", _style_card_sel)
	else:
		card.add_theme_stylebox_override("panel",
				_style_card_hover if entered else _style_card)


func _restyle_model_cards() -> void:
	for c in _model_page_cards:
		var panel = c.get("panel")
		if not is_instance_valid(panel):
			continue
		var selected := str(c.get("id", "")) == _selected_model_id
		panel.add_theme_stylebox_override("panel",
				_style_card_sel if selected else _style_card)


func _update_model_detail() -> void:
	if _model_detail_holder == null:
		return
	var entry := _find_entry(_model_list, _selected_model_id)
	if entry.is_empty() and not _model_list.is_empty():
		entry = _model_list[0]
		_selected_model_id = str(entry.get("id", ""))
	var id := str(entry.get("id", "?"))
	var missing := bool(entry.get("_missing", false)) or entry.is_empty()

	_clear_children(_model_detail_holder)
	var pv := _add_model_preview(_model_detail_holder, id, Vector2.ZERO,
			Vector2(DETAIL_W - 20.0, 146), 3.4)
	_detail_model_preview = pv

	var pts := _shape_point_count(id)
	var layers := int(pv.get("layers", 0))
	var nodes := int(entry.get("nodes", 0))
	if nodes <= 0:
		nodes = int(pv.get("count", 0))

	var detail_w := DETAIL_W - 24.0
	_detail_id.text = _clip_text(id, 11, detail_w, true)
	var category := str(entry.get("category", "")).to_upper()
	var role := str(entry.get("role", ""))
	var role_text := ""
	if missing:
		role_text = "Library entry missing — card rendered defensively."
	else:
		role_text = ("%s · %s" % [category, role]) if role != "" else category
	_detail_role.text = _wrap_text(role_text, 8, detail_w, false, 2)
	_detail_tags.text = _wrap_text(_tags_text(entry.get("tags", [])).to_upper(),
			7, detail_w, true, 2)
	_detail_shape.text = str(pts)
	_detail_layers.text = str(layers) if layers > 0 else "—"
	_detail_nodes.text = str(nodes)
	_detail_usage.text = _wrap_text(_model_usage(entry), 8, detail_w, false, 4)

	_set_model_previews_active(_tab == 0)


func _refresh_model_pager() -> void:
	if _model_page_label == null:
		return
	var pages := _model_page_count()
	_model_page_label.text = "PAGE %d / %d" % [_page[0] + 1, pages]
	if _model_prev != null:
		_model_prev.disabled = pages <= 1
	if _model_next != null:
		_model_next.disabled = pages <= 1


# ===========================================================================
# MATERIALS tab
# ===========================================================================

func _build_materials_tab(root: Control) -> void:
	_build_section_header(root, "Materials",
			"Token roles and reusable material recipes: neon lines, matte fills, soft halos, shader surfaces.",
			"MATERIAL LIBRARY · %d / %d" % [_recipe_list.size(),
				maxi(MATERIAL_IDS.size(), _recipe_list.size())],
			"TOKENS %d  ·  RECIPES %d" % [_token_list.size(), _recipe_list.size()],
			false)

	var tok_cap := _label(root, "TOKENS · hex / role / usage",
			Vector2(MARGIN, CONTENT_TOP), Vector2(500, 12), 7.5,
			Palette.TEXT_FAINT, true)
	tok_cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var tok_w := (CONTENT_W - MAT_TOKEN_GAP * float(MAT_TOKEN_COLS - 1)) \
			/ float(MAT_TOKEN_COLS)
	var tok_y := CONTENT_TOP + 14.0
	for i in _token_list.size():
		var col := i % MAT_TOKEN_COLS
		var row := i / MAT_TOKEN_COLS
		if row >= MAT_TOKEN_ROWS:
			break
		var tok: Dictionary = _token_list[i]
		var pos := Vector2(MARGIN + col * (tok_w + MAT_TOKEN_GAP),
				tok_y + row * (MAT_TOKEN_H + MAT_TOKEN_GAP))
		_build_token_chip(root, tok, pos, Vector2(tok_w, MAT_TOKEN_H))

	var rec_cap_y := tok_y + MAT_TOKEN_ROWS * MAT_TOKEN_H \
			+ (MAT_TOKEN_ROWS - 1) * MAT_TOKEN_GAP + 6.0
	var rec_cap := _label(root, "RECIPES · preview + spec",
			Vector2(MARGIN, rec_cap_y), Vector2(500, 12), 7.5,
			Palette.TEXT_FAINT, true)
	rec_cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var grid_y := rec_cap_y + 16.0
	var card_w := (CONTENT_W - MAT_GAP * float(MAT_RECIPE_COLS - 1)) \
			/ float(MAT_RECIPE_COLS)
	for i in _recipe_list.size():
		var col := i % MAT_RECIPE_COLS
		var row := i / MAT_RECIPE_COLS
		if row >= MAT_RECIPE_ROWS:
			break
		var entry: Dictionary = _recipe_list[i]
		var pos := Vector2(MARGIN + col * (card_w + MAT_GAP),
				grid_y + row * (MAT_RECIPE_H + MAT_GAP))
		_build_recipe_card(root, entry, pos, Vector2(card_w, MAT_RECIPE_H))


func _build_token_chip(root: Control, tok: Dictionary, pos: Vector2, sz: Vector2) -> void:
	var missing := bool(tok.get("missing", false))
	var chip := _panel_node(root, pos, sz, _style_card)
	var col: Color = tok.get("color", Palette.RED_DIM)
	var swatch := _panel_node(chip, Vector2(8, 9), Vector2(24, 24),
			UITheme.panel(col, Palette.alpha(Palette.WHITE, 0.18), 2, 1))
	if missing:
		swatch.add_theme_stylebox_override("panel",
				UITheme.panel(Palette.RED_DIM, Palette.alpha(Palette.RED_SOFT, 0.6), 2, 1))
	var tx := 40.0
	var tw := sz.x - tx - 6.0
	var role_text := str(tok.get("role", "?")).to_upper()
	var role_lbl := _label(chip, _clip_text(role_text, 8, tw, true),
			Vector2(tx, 3), Vector2(tw, 11), 8,
			Palette.AMBER_SOFT if missing else Palette.TEXT, true)
	role_lbl.clip_text = true
	var ldr_tag := "LDR" if bool(tok.get("ldr", true)) else "HDR"
	var hex_lbl := _label(chip,
			_clip_text("%s · %s" % [_hex_color(col), ldr_tag], 7, tw, true),
			Vector2(tx, 14), Vector2(tw, 10), 7, Palette.TEXT_DIM, true)
	hex_lbl.clip_text = true
	var usage := str(tok.get("usage", ""))
	var use_lbl := _label(chip, _wrap_text(usage, 7, tw, false, 2),
			Vector2(tx, 25), Vector2(tw, 17), 7, Palette.TEXT_FAINT, false)
	use_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	use_lbl.clip_text = true


func _hex_color(c: Color) -> String:
	return "#" + c.to_html(false).to_upper()


func _raw_material_preview(id: String, side: float):
	return MaterialLibrary.preview(id, side)


func _build_recipe_card(root: Control, entry: Dictionary, pos: Vector2, sz: Vector2) -> void:
	var missing := bool(entry.get("_missing", false))
	var id := str(entry.get("id", "?"))
	var card := _panel_node(root, pos, sz, _style_card)
	var pv_side := 96.0 * MAT_PREVIEW_SCALE
	_panel_node(card, Vector2(6, 8), Vector2(pv_side, pv_side), _style_stage)

	var made := false
	if not missing:
		var pv = _raw_material_preview(id, 96.0)
		if pv is Control:
			var ctl := pv as Control
			ctl.position = Vector2(6, 8)
			ctl.size = Vector2(96, 96)
			ctl.scale = Vector2(MAT_PREVIEW_SCALE, MAT_PREVIEW_SCALE)
			ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(ctl)
			made = true
	if not made:
		var holder := _panel_node(card, Vector2(6, 8), Vector2(pv_side, pv_side),
				_style_stage)
		_fill_missing_label(holder, "MISSING", Vector2(0, pv_side * 0.5 - 8),
				Vector2(pv_side, 16), 7)

	var tx := 90.0
	var tw := maxf(sz.x - tx - 6.0, 20.0)
	var name_lbl := _label(card, _clip_text(_entry_name(entry), 9, tw, false),
			Vector2(tx, 4), Vector2(tw, 13), 9, Palette.TEXT, false)
	name_lbl.clip_text = true
	var kind := str(entry.get("kind", "")).to_upper()
	if kind == "":
		kind = "MISSING" if missing else "RECIPE"
	var kind_lbl := _label(card, _clip_text(kind, 7, tw, true),
			Vector2(tx, 17), Vector2(tw, 9), 7,
			Palette.CYAN_FAINT if not missing else Palette.AMBER_SOFT, true)
	kind_lbl.clip_text = true

	var spec_text := _wrap_text(str(entry.get("spec", "")), 7, tw, true, 5)
	var spec_lbl := _label(card, spec_text,
			Vector2(tx, 27), Vector2(tw, 46), 7, Palette.TEXT_DIM, true)
	spec_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	spec_lbl.max_lines_visible = 5
	spec_lbl.clip_text = true

	var use_text := _wrap_text(str(entry.get("usage", "")), 7, tw, false, 4)
	var use_lbl := _label(card, use_text,
			Vector2(tx, 74), Vector2(tw, 36), 7, Palette.TEXT_FAINT, false)
	use_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	use_lbl.max_lines_visible = 4
	use_lbl.clip_text = true


# ===========================================================================
# EFFECTS tab
# ===========================================================================

func _build_effects_tab(root: Control) -> void:
	var tiers := {}
	for tier in TIERS:
		tiers[tier] = []
	for e in _effect_list:
		var t := _norm_tier(str(e.get("tier", "")))
		tiers[t].append(e)
	var summary := "BRIGHT %d  ·  MID %d  ·  MATTE %d" % [
		tiers["BRIGHT"].size(), tiers["MID"].size(), tiers["MATTE"].size()]
	_build_section_header(root, "Effects",
			"Tiered FX recipes replayed in real time on small stages using the same EffectLibrary calls.",
			"EFFECT LIBRARY · %d / %d" % [_effect_list.size(),
				maxi(EFFECT_IDS.size(), _effect_list.size())],
			summary, false)

	# Adaptive card height so every tier always fits above the architecture strip.
	var rows_total := 0
	var row_gaps := 0
	for tier in TIERS:
		var n: int = tiers[tier].size()
		var rows := int(ceil(float(n) / float(FX_COLS)))
		rows_total += maxi(rows, 0)
		row_gaps += maxi(rows - 1, 0)
	var avail := CONTENT_H - TIERS.size() * 14.0 - (TIERS.size() - 1) * 6.0
	var card_h := FX_MAX_CARD_H
	if rows_total > 0:
		card_h = clampf(floor((avail - row_gaps * 6.0) / float(rows_total)),
				FX_MIN_CARD_H, FX_MAX_CARD_H)
	var card_w := (CONTENT_W - FX_GAP * float(FX_COLS - 1)) / float(FX_COLS)

	_effect_cards.clear()
	var y := CONTENT_TOP
	for tier in TIERS:
		var items: Array = tiers[tier]
		var tier_col := _tier_color(tier)
		var hdr := _label(root, "%s  ·  %d" % [tier, items.size()],
				Vector2(MARGIN, y), Vector2(400, 12), 7.5, tier_col, true)
		hdr.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		y += 14.0
		for i in items.size():
			var col := i % FX_COLS
			var row := i / FX_COLS
			var pos := Vector2(MARGIN + col * (card_w + FX_GAP),
					y + row * (card_h + 6.0))
			_build_effect_card(root, items[i], pos, Vector2(card_w, card_h))
		var rows := int(ceil(float(items.size()) / float(FX_COLS)))
		y += rows * card_h + maxi(0, rows - 1) * 6.0 + 6.0


func _norm_tier(t: String) -> String:
	var up := t.to_upper()
	if TIERS.has(up):
		return up
	return "MATTE"


func _tier_color(tier: String) -> Color:
	match tier:
		"BRIGHT":
			return Palette.CYAN_SOFT
		"MID":
			return Palette.ROSE_HOT
	return Palette.TEXT_DIM


func _glyph_mode(id: String) -> String:
	match id:
		"shockwave", "nova", "wave_clear", "well_pulse", "boss_death", "pickup", "shield_break", "mine_blast":
			return "rings"
		"glitch", "protocol_lock", "slot_pulse":
			return "bars"
		"lightning", "laser_warning":
			return "zigzag"
		"muzzle", "thruster", "missile_blast", "impact", "impact_crit":
			return "beam"
	return "poly"


func _string_hash(s: String) -> int:
	var h := 0
	for i in s.length():
		h = (h * 31 + s.unicode_at(i)) & 0x7fffffff
	return h


func _build_effect_card(root: Control, entry: Dictionary, pos: Vector2, sz: Vector2) -> void:
	var id := str(entry.get("id", "?"))
	var missing := bool(entry.get("_missing", false))
	var tier := _norm_tier(str(entry.get("tier", "")))
	var dur := _to_float(entry.get("duration", 0.0), 0.0)
	var card := _panel_node(root, pos, sz, _style_card)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(_on_effect_card_input.bind(id))

	var stage_sz := maxf(sz.y - 12.0, 30.0)
	var stage_panel := _panel_node(card, Vector2(6, 6), Vector2(stage_sz, stage_sz),
			_style_stage)
	stage_panel.clip_contents = true
	stage_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var auto_loop := (not missing) and not FX_NO_AUTODEMO.has(id)
	var glyph := StageGlyph.new()
	glyph.position = Vector2.ONE
	glyph.size = Vector2(stage_sz - 2.0, stage_sz - 2.0)
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.mode = _glyph_mode(id)
	glyph.sides = 3 + abs(_string_hash(id)) % 6
	var gc := _tier_color(tier)
	glyph.tint = Color(gc.r, gc.g, gc.b, 0.24 if auto_loop else 0.42)
	stage_panel.add_child(glyph)

	var pip := ColorRect.new()
	pip.position = Vector2(stage_sz * 0.5 - 1.0, stage_sz * 0.5 - 1.0)
	pip.size = Vector2(2, 2)
	pip.color = Palette.alpha(Palette.CYAN_FAINT, 0.55)
	pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_panel.add_child(pip)

	var stage := Node2D.new()
	stage.position = Vector2(stage_sz, stage_sz) * 0.5
	stage.scale = Vector2(FX_STAGE_SCALE, FX_STAGE_SCALE)
	stage_panel.add_child(stage)

	if missing:
		_fill_missing_label(stage_panel, "MISSING",
				Vector2(0, stage_sz * 0.5 - 8), Vector2(stage_sz, 16), 7)

	var tx := 6.0 + stage_sz + 8.0
	var tw := maxf(sz.x - tx - 6.0, 20.0)
	var name_lbl := _label(card, _clip_text(_entry_name(entry), 9, tw, false),
			Vector2(tx, 5), Vector2(tw, 13), 9,
			Palette.AMBER_SOFT if missing else Palette.TEXT, false)
	name_lbl.clip_text = true

	var spec_lbl := _label(card, _clip_text("%s · %.2fs" % [tier, dur], 7, tw, true),
			Vector2(tx, 19), Vector2(tw, 10), 7, _tier_color(tier), true)
	spec_lbl.clip_text = true

	var desc_lbl := _label(card,
			_clip_text(str(entry.get("description", "")), 7, tw, false),
			Vector2(tx, 31), Vector2(tw, maxf(sz.y - 54.0, 8.0)), 7,
			Palette.TEXT_FAINT, false)
	desc_lbl.clip_text = true
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF

	var replay := _button_node(card, "REPLAY", Vector2(tx, sz.y - 21.0),
			Vector2(54, 15), _on_effect_replay.bind(id), 7)
	replay.disabled = missing

	var period := clampf(dur + 0.16, 0.60, 1.20)
	period += float(abs(_string_hash(id)) % 5) * 0.035
	_effect_cards.append({
		"id": id,
		"panel": card,
		"stage": stage,
		"missing": missing,
		"tier": tier,
		"auto": auto_loop,
		"period": period,
		"timer": 0.0,
	})


func _on_effect_replay(id: String) -> void:
	_select_and_play_effect(id)


func _on_effect_card_input(event: InputEvent, id: String) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_select_and_play_effect(id)


func _select_and_play_effect(id: String) -> void:
	if id == "":
		return
	_selected_effect_id = id
	_restyle_effect_cards()
	_fire_effect_by_id(id)
	for c in _effect_cards:
		if str(c.get("id", "")) == id:
			c["timer"] = float(c.get("period", 1.0))
			break


func _restyle_effect_cards() -> void:
	for c in _effect_cards:
		var panel = c.get("panel")
		if not is_instance_valid(panel):
			continue
		var selected := str(c.get("id", "")) == _selected_effect_id
		panel.add_theme_stylebox_override("panel",
				_style_card_sel if selected else _style_card)


func _fire_effect_by_id(id: String) -> void:
	for c in _effect_cards:
		if str(c.get("id", "")) == id:
			_fire_effect_card(c)
			return


func _fire_effect_card(card: Dictionary) -> void:
	if bool(card.get("missing", false)):
		return
	var stage = card.get("stage")
	if not is_instance_valid(stage):
		return
	var id := str(card.get("id", ""))
	# The stage Node2D sits at the stage panel center; its origin is the center.
	var stage_center := Vector2.ZERO
	_raw_effect_play(id, stage, stage_center)


func _raw_effect_play(id: String, stage: Node, center: Vector2) -> void:
	EffectLibrary.play(id, stage, center, {})


# Every card owns a staggered loop timer. Cheap effects replay continuously;
# screen-space recipes keep their static glyph and only play on demand.
func _prime_effect_loops() -> void:
	for i in _effect_cards.size():
		var c: Dictionary = _effect_cards[i]
		c["timer"] = 0.04 + float(i % 12) * 0.05


func _tick_effect_loops(delta: float) -> void:
	for c in _effect_cards:
		var t := float(c.get("timer", 1.0)) - delta
		if t <= 0.0:
			t = float(c.get("period", 1.0))
			if bool(c.get("auto", false)):
				_fire_effect_card(c)
		c["timer"] = t


func _purge_stages() -> void:
	for c in _effect_cards:
		var stage = c.get("stage")
		if not is_instance_valid(stage):
			continue
		var count: int = stage.get_child_count()
		if count > 64:
			var excess: int = count - 32
			for i in excess:
				var child: Node = stage.get_child(i)
				if child != null:
					child.queue_free()


# ===========================================================================
# SOUNDS tab
# ===========================================================================

func _sound_page_count() -> int:
	return maxi(1, int(ceil(float(_sound_list.size()) / float(SOUND_PAGE))))


func _build_sounds_tab(root: Control) -> void:
	var head := _build_section_header(root, "Sounds",
			"Pure-code PCM synth recipes. Rows play the same SoundLibrary specs the game uses.",
			"SOUND LIBRARY · %d / %d" % [_sound_list.size(),
				maxi(SOUND_IDS.size(), _sound_list.size())], "", true)
	_sound_page_label = head.get("page_label")
	_sound_prev = head.get("prev")
	_sound_next = head.get("next")

	# Table header.
	var cols := [
		[8.0, "#"],
		[30.0, "PLAY"],
		[80.0, "SOUND"],
		[220.0, "WAVEFORM"],
		[406.0, "DUR"],
		[462.0, "SPEC (WAVE / F0->F1 / NOISE)"],
		[958.0, "USAGE"],
	]
	var widths := [22.0, 42.0, 132.0, 178.0, 50.0, 488.0, 234.0]
	for i in cols.size():
		var cap := _label(root, str(cols[i][1]),
				Vector2(MARGIN + float(cols[i][0]), CONTENT_TOP),
				Vector2(float(widths[i]), 12), 6.5, Palette.TEXT_FAINT, true)
		cap.clip_text = true
	var rule := ColorRect.new()
	rule.position = Vector2(MARGIN, CONTENT_TOP + 14.0)
	rule.size = Vector2(CONTENT_W, 1)
	rule.color = Palette.alpha(Palette.LINE, 0.45)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(rule)

	_sound_rows_root = Control.new()
	_sound_rows_root.position = Vector2(MARGIN, CONTENT_TOP + 18.0)
	_sound_rows_root.size = Vector2(CONTENT_W, SOUND_PAGE * SOUND_ROW_H)
	_sound_rows_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_sound_rows_root)

	_rebuild_sound_page()


func _rebuild_sound_page() -> void:
	if _sound_rows_root == null:
		return
	var pages := _sound_page_count()
	_page[3] = clampi(_page[3], 0, pages - 1)
	var start: int = _page[3] * SOUND_PAGE

	var selection_here := false
	for i in SOUND_PAGE:
		var idx: int = start + i
		if idx >= _sound_list.size():
			break
		if str(_sound_list[idx].get("id", "")) == _selected_sound_id:
			selection_here = true
			break
	if not selection_here and start < _sound_list.size():
		_selected_sound_id = str(_sound_list[start].get("id", ""))

	_clear_children(_sound_rows_root)
	_sound_rows.clear()

	for i in SOUND_PAGE:
		var idx: int = start + i
		if idx >= _sound_list.size():
			break
		var entry: Dictionary = _sound_list[idx]
		_build_sound_row(entry, i, idx)

	_refresh_sound_pager()
	_refresh_sound_styles()


func _build_sound_row(entry: Dictionary, slot: int, absolute_idx: int) -> void:
	var id := str(entry.get("id", "?"))
	var missing := bool(entry.get("_missing", false))
	var y := slot * SOUND_ROW_H
	var row := _panel_node(_sound_rows_root, Vector2(0, y),
			Vector2(CONTENT_W, SOUND_ROW_H - 2.0),
			_style_row_a if slot % 2 == 0 else _style_row_b)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.gui_input.connect(_on_sound_row_input.bind(id))

	var spec := _sound_spec(id)
	var dur := _snd_duration(entry, spec)

	var idx_lbl := _label(row, "%02d" % (absolute_idx + 1), Vector2(8, 6),
			Vector2(22, 12), 7, Palette.TEXT_FAINT, true)
	idx_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var play_btn := _button_node(row, "PLAY", Vector2(30, 3), Vector2(42, 18),
			_play_sound.bind(id), 7)
	play_btn.disabled = missing

	var name_lbl := _label(row, _clip_text(_entry_name(entry), 8, 132, false),
			Vector2(80, 1), Vector2(132, 12), 8, Palette.TEXT, false)
	name_lbl.clip_text = true
	var id_lbl := _label(row, _clip_text(id, 7, 132, true),
			Vector2(80, 12), Vector2(132, 10), 7, Palette.TEXT_FAINT, true)
	id_lbl.clip_text = true

	var wave := WaveformView.new()
	wave.position = Vector2(220, 3)
	wave.size = Vector2(178, 18)
	wave.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wave.idle_color = Palette.alpha(Palette.CYAN_SOFT, 0.72)
	wave.hot_color = Palette.CYAN
	wave.base_color = Palette.alpha(Palette.LINE, 0.65)
	wave.samples = _get_waveform(id)
	row.add_child(wave)

	var dur_lbl := _label(row, _clip_text(_fmt_duration(dur), 7, 50, true),
			Vector2(406, 5), Vector2(50, 12), 7, Palette.TEXT_DIM, true)
	dur_lbl.clip_text = true

	var spec_str := "MISSING · NO SYNTH" if missing else _spec_text(entry, spec)
	var spec_lbl := _label(row, _clip_text(spec_str, 7, 488, true),
			Vector2(462, 5), Vector2(488, 12), 7, Palette.TEXT_DIM, true)
	spec_lbl.clip_text = true

	var use_lbl := _label(row, _clip_text(str(entry.get("use", "")), 7, 234, false),
			Vector2(958, 5), Vector2(234, 12), 7, Palette.TEXT_FAINT, false)
	use_lbl.clip_text = true

	_sound_rows.append({
		"id": id,
		"panel": row,
		"wave": wave,
		"name": name_lbl,
		"alt": slot % 2 == 0,
	})


func _on_sound_row_input(event: InputEvent, id: String) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_play_sound(id)


func _play_sound(id: String) -> void:
	var entry := _find_entry(_sound_list, id)
	if entry.is_empty() or bool(entry.get("_missing", false)):
		_selected_sound_id = id
		_refresh_sound_styles()
		return
	var spec := _sound_spec(id)
	var dur := _snd_duration(entry, spec)
	_selected_sound_id = id
	_playing_sound_id = id
	_sound_play_left = maxf(0.25, dur + 0.08)
	_raw_sound_play(id)
	_refresh_sound_styles()


func _raw_sound_play(id: String):
	return SoundLibrary.play(self, id)


func _refresh_sound_styles() -> void:
	for r in _sound_rows:
		var id := str(r.get("id", ""))
		var playing := id == _playing_sound_id
		var selected := id == _selected_sound_id
		var style: StyleBoxFlat = _style_row_sel if selected else (
				_style_row_a if bool(r.get("alt", true)) else _style_row_b)
		var panel = r.get("panel")
		if is_instance_valid(panel):
			panel.add_theme_stylebox_override("panel", style)
		var wave = r.get("wave")
		if is_instance_valid(wave):
			wave.set_active(playing)
		var name_lbl = r.get("name")
		if is_instance_valid(name_lbl):
			name_lbl.add_theme_color_override("font_color",
					Palette.CYAN_SOFT if playing else Palette.TEXT)


func _refresh_sound_pager() -> void:
	if _sound_page_label == null:
		return
	var pages := _sound_page_count()
	_sound_page_label.text = "PAGE %d / %d" % [_page[3] + 1, pages]
	if _sound_prev != null:
		_sound_prev.disabled = pages <= 1
	if _sound_next != null:
		_sound_next.disabled = pages <= 1


func _sound_spec(id: String) -> Dictionary:
	if _sound_specs.has(id):
		return _sound_specs[id]
	var sp = _raw_sound_spec(id)
	var d: Dictionary = sp if sp is Dictionary else {}
	_sound_specs[id] = d
	return d


func _raw_sound_spec(id: String):
	return SoundLibrary.spec(id)


func _snd_duration(entry: Dictionary, spec: Dictionary) -> float:
	var d := _to_float(spec.get("dur", -1.0), -1.0)
	if d < 0.0:
		d = _to_float(entry.get("dur", 0.0), 0.0)
	return d


func _fmt_duration(d: float) -> String:
	if d <= 0.0:
		return "—"
	if d < 1.0:
		return "%.0f ms" % (d * 1000.0)
	return "%.2f s" % d


func _spec_text(entry: Dictionary, spec: Dictionary) -> String:
	var wave := str(spec.get("wave", entry.get("wave", "")))
	if wave == "":
		wave = "?"
	var f0 := _to_float(spec.get("f0", 0.0), 0.0)
	var f1 := _to_float(spec.get("f1", f0), f0)
	var noise := _to_float(spec.get("noise", 0.0), 0.0)
	var txt := wave.to_upper()
	if f0 > 0.0:
		if absf(f1 - f0) > 1.0:
			txt += "  %.0f->%.0f HZ" % [f0, f1]
		else:
			txt += "  %.0f HZ" % f0
	if noise > 0.001:
		txt += "  ·  NOISE %.2f" % noise
	return txt


func _raw_sound_waveform(id: String):
	return SoundLibrary.waveform(id)


func _raw_sound_render(id: String):
	return SoundLibrary.render(id)


func _get_waveform(id: String) -> PackedFloat32Array:
	if _waveforms.has(id):
		return _waveforms[id]
	var out := PackedFloat32Array()
	var raw = _raw_sound_waveform(id)
	if raw is PackedFloat32Array:
		out = raw
	elif raw is PackedVector2Array:
		for p in raw:
			out.append(p.y)
	elif raw is Array:
		for v in raw:
			if v is float or v is int:
				out.append(float(v))
			elif v is Vector2:
				out.append(v.y)
	if out.is_empty():
		out = _waveform_from_stream(id)
	var peak := 0.0
	for v in out:
		peak = maxf(peak, absf(v))
	if peak > 0.0001:
		var k := 0.92 / peak
		for i in out.size():
			out[i] = out[i] * k
	_waveforms[id] = out
	return out


func _waveform_from_stream(id: String) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var stream = _raw_sound_render(id)
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		var data: PackedByteArray = wav.data
		var count := data.size() / 2
		if count > 0:
			var stride := maxi(1, count / 420)
			var i := 0
			while i < count:
				out.append(float(data.decode_s16(i * 2)) / 32768.0)
				i += stride
	return out


func _to_float(v, fallback: float) -> float:
	if v is float or v is int:
		return float(v)
	return fallback


# ===========================================================================
# Input
# ===========================================================================

func _input(event: InputEvent) -> void:
	# Wheel paging works even over cards (Controls would otherwise swallow it).
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP
				or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			if _tab == 0 or _tab == 3:
				_change_page(-1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
				get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			_set_tab(0)
		KEY_2:
			_set_tab(1)
		KEY_3:
			_set_tab(2)
		KEY_4:
			_set_tab(3)
		KEY_LEFT, KEY_PAGEUP:
			_change_page(-1)
		KEY_RIGHT, KEY_PAGEDOWN:
			_change_page(1)
		KEY_UP:
			_step_selection(-1)
		KEY_DOWN:
			_step_selection(1)
		KEY_ENTER, KEY_KP_ENTER:
			_replay_selected()
		_:
			return
	get_viewport().set_input_as_handled()


func _step_selection(delta: int) -> void:
	match _tab:
		0:
			_step_model_selection(delta)
		2:
			_step_effect_selection(delta)
		3:
			_step_sound_selection(delta)


func _step_model_selection(delta: int) -> void:
	if _model_list.is_empty():
		return
	var idx := _index_of(_model_list, _selected_model_id)
	if idx < 0:
		idx = 0
	idx = posmod(idx + delta, _model_list.size())
	_selected_model_id = str(_model_list[idx].get("id", ""))
	var p := idx / MODEL_PAGE
	if p != _page[0]:
		_page[0] = p
		_rebuild_model_page()
	else:
		_restyle_model_cards()
		_update_model_detail()


func _step_effect_selection(delta: int) -> void:
	if _effect_cards.is_empty():
		return
	var idx := -1
	for i in _effect_cards.size():
		if str(_effect_cards[i].get("id", "")) == _selected_effect_id:
			idx = i
			break
	if idx < 0:
		idx = 0
	idx = posmod(idx + delta, _effect_cards.size())
	_select_and_play_effect(str(_effect_cards[idx].get("id", "")))


func _step_sound_selection(delta: int) -> void:
	if _sound_list.is_empty():
		return
	var idx := _index_of(_sound_list, _selected_sound_id)
	if idx < 0:
		idx = 0
	idx = posmod(idx + delta, _sound_list.size())
	_selected_sound_id = str(_sound_list[idx].get("id", ""))
	var p := idx / SOUND_PAGE
	if p != _page[3]:
		_page[3] = p
		_rebuild_sound_page()
	else:
		_refresh_sound_styles()


func _replay_selected() -> void:
	match _tab:
		2:
			if _selected_effect_id != "":
				_select_and_play_effect(_selected_effect_id)
		3:
			if _selected_sound_id != "":
				_play_sound(_selected_sound_id)
		_:
			pass


# ===========================================================================
# Frame loop
# ===========================================================================

func _process(delta: float) -> void:
	_time += delta
	if _bg_mat != null and _bg_has_time:
		_bg_mat.set_shader_parameter("time", _time)

	if _status_dot != null:
		var a := 0.55 + 0.45 * sin(_time * 2.4)
		_status_dot.modulate = Color(1, 1, 1, a)

	_fps_tick += delta
	if _fps_tick >= 0.5:
		_fps_tick = 0.0
		if _status_label != null:
			_status_label.text = ("Blender-authored edge loops + generated nebula textures"
					+ " · live in-engine · %d FPS"
					% Engine.get_frames_per_second())

	if _sound_play_left > 0.0:
		_sound_play_left -= delta
		if _sound_play_left <= 0.0:
			_sound_play_left = 0.0
			_playing_sound_id = ""
			_refresh_sound_styles()

	if _tab == 2 and not _effect_cards.is_empty():
		_tick_effect_loops(delta)
		_fx_cleanup_tick += delta
		if _fx_cleanup_tick >= 3.0:
			_fx_cleanup_tick = 0.0
			_purge_stages()
