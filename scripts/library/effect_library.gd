class_name EffectLibrary
extends RefCounted

# ---------------------------------------------------------------------------
# Geometry War - EffectLibrary (LIBRARY_V1, section 3).
#
# A typed front door to the existing scripts/fx.gd factories. This file owns
# NO particle/draw implementation: every effect is a composition of public Fx
# static calls, so the FX budgets (concurrency + per-second gates) stay in one
# place and the game and the gallery share the same code path.
#
# Tiers follow the VISUAL_V4 brightness hierarchy:
#   BRIGHT - white-hot anchors, rewards, boss/elite punctuation.
#   MID    - energy effects, UI stamps, weapon blasts.
#   MATTE  - enemy debris, warnings, exhaust; stays at or below 1.2.
#
# play() opts (all optional):
#   color  Color   override the main accent (defaults from Palette)
#   power  float   0.2..3.0 intensity multiplier
#   dir    Vector2 aim / travel direction (lightning, laser, muzzle, thruster)
#   radius float   world-space radius in px (shockwave, nova, well, lightning)
#   sides  int     3..24 polygon/ring edge count
#   count  int     1..48 particle / shard budget
#   points PackedVector2Array  exact outline for shatter (enemy/boss death)
#   from/to Vector2            explicit endpoints for lightning / laser
#   duration float             override lifetime for shockwave / glitch
# ---------------------------------------------------------------------------

const Fx := preload("res://scripts/fx.gd")

const DEFAULT_LIGHTNING_RANGE := 380.0
const DEFAULT_LASER_RANGE := 520.0


# ---------------------------------------------------------------- catalog

static func catalog() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append({
		"id": "impact", "name": "IMPACT", "tier": "BRIGHT", "duration": 0.20,
		"description": "White-hot hit spark + 4-side ring; default bullet feedback.",
	})
	out.append({
		"id": "impact_crit", "name": "CRIT IMPACT", "tier": "BRIGHT",
		"duration": 0.28,
		"description": "Hotter crit spark, amber crack and a tight ring.",
	})
	out.append({
		"id": "enemy_death", "name": "ENEMY DEATH", "tier": "MATTE",
		"duration": 0.55,
		"description": "Matte burst, outline shatter and a shape-matched ring.",
	})
	out.append({
		"id": "elite_death", "name": "ELITE DEATH", "tier": "BRIGHT",
		"duration": 0.70,
		"description": "Elite shatter + starburst + hexwave + inward vortex.",
	})
	out.append({
		"id": "boss_death", "name": "BOSS DEATH", "tier": "BRIGHT",
		"duration": 1.00,
		"description": "Full-screen shock, 24-side ring, glitch and white burst.",
	})
	out.append({
		"id": "pickup", "name": "PICKUP", "tier": "BRIGHT", "duration": 0.30,
		"description": "Small bright impact and a 4-side pickup ring.",
	})
	out.append({
		"id": "shield_break", "name": "SHIELD BREAK", "tier": "BRIGHT",
		"duration": 0.55,
		"description": "Cyan shell burst, ripple shockwave and a short glitch.",
	})
	out.append({
		"id": "wave_clear", "name": "WAVE CLEAR", "tier": "BRIGHT",
		"duration": 0.65,
		"description": "Layered 6/12/18 rings, amber starburst and shockwave.",
	})
	out.append({
		"id": "lightning", "name": "LIGHTNING", "tier": "MID", "duration": 0.22,
		"description": "Jagged arc from pos along dir; impact at the endpoint.",
	})
	out.append({
		"id": "shockwave", "name": "SHOCKWAVE", "tier": "MID", "duration": 0.45,
		"description": "Screen-space refraction ring with a thin color echo.",
	})
	out.append({
		"id": "glitch", "name": "GLITCH", "tier": "MID", "duration": 0.16,
		"description": "Horizontal band displacement plus RGB split.",
	})
	out.append({
		"id": "protocol_lock", "name": "PROTOCOL LOCK", "tier": "MID",
		"duration": 0.35,
		"description": "Inward stamping polygon with a center cross flash.",
	})
	out.append({
		"id": "slot_pulse", "name": "SLOT PULSE", "tier": "MID", "duration": 0.30,
		"description": "Three staggered octagon pulses for skill slots.",
	})
	out.append({
		"id": "laser_warning", "name": "LASER WARNING", "tier": "MATTE",
		"duration": 0.25,
		"description": "Dim red warning arc and an aimed bolt toward dir.",
	})
	out.append({
		"id": "muzzle", "name": "MUZZLE", "tier": "BRIGHT", "duration": 0.20,
		"description": "Tiny bullet-colored flash plus a 3-side ring.",
	})
	out.append({
		"id": "thruster", "name": "THRUSTER", "tier": "MATTE", "duration": 0.55,
		"description": "Low-count cyan exhaust puff opposite dir.",
	})
	out.append({
		"id": "mine_blast", "name": "MINE BLAST", "tier": "MID", "duration": 0.75,
		"description": "Amber burst, shards, ring and a small shockwave.",
	})
	out.append({
		"id": "missile_blast", "name": "MISSILE BLAST", "tier": "MID",
		"duration": 0.55,
		"description": "Compact amber burst and a fast 4-side ring.",
	})
	out.append({
		"id": "nova", "name": "NOVA", "tier": "BRIGHT", "duration": 0.80,
		"description": "Large 16-side nova: rings, starburst, shockwave, shards.",
	})
	out.append({
		"id": "well_pulse", "name": "WELL PULSE", "tier": "MID", "duration": 0.50,
		"description": "Violet vortex pulse with an inner and outer ring.",
	})
	return out


# ---------------------------------------------------------------- play

static func play(id: String, parent: Node, pos: Vector2, opts := {}) -> void:
	if parent == null:
		return
	match id:
		"impact": _fx_impact(parent, pos, opts)
		"impact_crit": _fx_impact_crit(parent, pos, opts)
		"enemy_death": _fx_enemy_death(parent, pos, opts)
		"elite_death": _fx_elite_death(parent, pos, opts)
		"boss_death": _fx_boss_death(parent, pos, opts)
		"pickup": _fx_pickup(parent, pos, opts)
		"shield_break": _fx_shield_break(parent, pos, opts)
		"wave_clear": _fx_wave_clear(parent, pos, opts)
		"lightning": _fx_lightning(parent, pos, opts)
		"shockwave": _fx_shockwave(parent, pos, opts)
		"glitch": _fx_glitch(parent, pos, opts)
		"protocol_lock": _fx_protocol_lock(parent, pos, opts)
		"slot_pulse": _fx_slot_pulse(parent, pos, opts)
		"laser_warning": _fx_laser_warning(parent, pos, opts)
		"muzzle": _fx_muzzle(parent, pos, opts)
		"thruster": _fx_thruster(parent, pos, opts)
		"mine_blast": _fx_mine_blast(parent, pos, opts)
		"missile_blast": _fx_missile_blast(parent, pos, opts)
		"nova": _fx_nova(parent, pos, opts)
		"well_pulse": _fx_well_pulse(parent, pos, opts)


# ---------------------------------------------------------------- effects

static func _fx_impact(parent: Node, pos: Vector2, opts: Dictionary) -> void:
	var c := _color(opts, Palette.BULLET)
	var p := _power(opts)
	Fx.impact(parent, pos, c, p, _dir(opts))
	if p > 1.35:
		Fx.ring(parent, pos, c, 26.0 + 8.0 * p, 0.24, 4, 3.0)


static func _fx_impact_crit(parent: Node, pos: Vector2, opts: Dictionary) -> void:
	var c := _color(opts, Palette.BULLET_HOT)
	var p := _power(opts, 1.25)
	var accent := c if opts.has("color") else Palette.AMBER
	Fx.impact(parent, pos, c, p, _dir(opts))
	Fx.crack(parent, pos, accent, 0.85)
	Fx.ring(parent, pos, c, 34.0 + 6.0 * p, 0.26, 4, 4.0)


static func _fx_enemy_death(parent: Node, pos: Vector2, opts: Dictionary) -> void:
	var c := _color(opts, Palette.ROSE)
	var sides := _sides(opts, 4)
	var pts := _shape(opts, sides, 22.0)
	Fx.explosion(parent, pos, c, _power(opts, 0.85), {
		"sides": sides,
		"outline": pts,
	})


static func _fx_elite_death(parent: Node, pos: Vector2, opts: Dictionary) -> void:
	var c := _color(opts, Palette.ROSE_HOT)
	var sides := _sides(opts, 8)
	var pts := _shape(opts, sides, 28.0)
	Fx.explosion(parent, pos, c, _power(opts, 1.55), {
		"sides": sides,
		"outline": pts,
		"smoke": true,
		"shards": true,
	})
	Fx.flare(parent, pos, c, 1.2, 8, 0.42)
	Fx.vortex(parent, pos, 110.0, c, 0.55)
	for i in 2:
		var a := randf() * TAU
		Fx.lightning(parent, pos,
				pos + Vector2(cos(a), sin(a)) * randf_range(120.0, 210.0), c, true)


static func _fx_boss_death(parent: Node, pos: Vector2, opts: Dictionary) -> void:
	var c := _color(opts, Palette.VIOLET)
	var pts := _shape(opts, _sides(opts, 16), 56.0)
	Fx.explosion(parent, pos, c, _power(opts, 2.6), {
		"sides": 10,
		"outline": pts,
		"smoke": true,
		"shards": true,
	})
	Fx.flare(parent, pos, Palette.AMBER, 2.2, 10, 0.55)
	for i in 3:
		var a := TAU * float(i) / 3.0 + randf_range(-0.35, 0.35)
		Fx.lightning(parent, pos,
				pos + Vector2(cos(a), sin(a)) * randf_range(240.0, 380.0), c, true)
	Fx.shockwave(parent, pos, 0.075, 1.20, 0.90)
	Fx.glitch(parent, 1.00, 0.50)


static func _fx_pickup(parent: Node, pos: Vector2, opts: Dictionary) -> void:
	var c := _color(opts, Palette.AMBER)
	Fx.impact(parent, pos, c, _power(opts, 0.80))
	Fx.ring(parent, pos, c, 40.0, 0.28, 4, 3.0)
	# A few amber motes rise out of the pickup instead of falling with gravity.
	Fx.burst(parent, pos, c, 5, 170.0, 2.0, Vector2.UP, 58.0)


static func _fx_shield_break(parent: Node, pos: Vector2, opts: Dictionary) -> void:
	var c := _color(opts, Palette.CYAN_SOFT)
	Fx.impact(parent, pos, Palette.mix(c, Palette.WHITE, 0.60), 1.10)
	Fx.ring(parent, pos, c, 90.0, 0.45, _sides(opts, 8), 2.6)
	Fx.burst(parent, pos, c, _count(opts, 30), 300.0, 4.5)
	Fx.shockwave(parent, pos, 0.030, 0.62, 0.50)
	Fx.glitch(parent, 0.45, 0.22)


static func _fx_wave_clear(parent: Node, pos: Vector2, opts: Dictionary) -> void:
	var c := _color(opts, Palette.CYAN_SOFT)
	Fx.ring(parent, pos, c, 180.0, 0.42, 6, 2.2)
	Fx.ring(parent, pos, Palette.mix(c, Palette.WHITE, 0.25), 320.0, 0.52, 12, 1.5)
	Fx.ring(parent, pos, Palette.AMBER_SOFT, 430.0, 0.64, 18, 1.0)
	Fx.starburst(parent, pos, Palette.AMBER_SOFT, 16, 340.0, 0.60)
	Fx.shockwave(parent, pos, 0.040, 0.80, 0.60)


static func _fx_lightning(parent: Node, pos: Vector2, opts: Dictionary) -> void:
	var c := _color(opts, Palette.CYAN_SOFT)
	var span := _span(opts, pos, DEFAULT_LIGHTNING_RANGE)
	var a: Vector2 = span[0]
	var b: Vector2 = span[1]
	Fx.lightning(parent, a, b, c, true)
	Fx.impact(parent, b, c, 0.80)


static func _fx_shockwave(parent: Node, pos: Vector2, opts: Dictionary) -> void:
	var c := _color(opts, Palette.CYAN_SOFT)
	var p := _power(opts)
	var r := _radius(opts, 432.0)
	var dur := _duration(opts, 0.45)
	var uv := clampf(r / 720.0, 0.08, 1.20)
	Fx.shockwave(parent, pos, 0.032 * p, uv, dur)
	Fx.ring(parent, pos, c, r * 0.55, dur, _sides(opts, 8), 2.0)


static func _fx_glitch(parent: Node, pos: Vector2, opts: Dictionary) -> void:
	var p := _power(opts)
	var strength := clampf(0.35 * p, 0.05, 0.90)
	var dur := _duration(opts, 0.30)
	Fx.glitch(parent, strength, dur)


static func _fx_protocol_lock(parent: Node, pos: Vector2,
		opts: Dictionary) -> void:
	var c := _color(opts, Palette.AMBER)
	Fx.protocol_lock(parent, pos, c, _sides(opts, 6))


static func _fx_slot_pulse(parent: Node, pos: Vector2, opts: Dictionary) -> void:
	var c := _color(opts, Palette.CYAN_SOFT)
	Fx.slot_pulse(parent, pos, c)


static func _fx_laser_warning(parent: Node, pos: Vector2,
		opts: Dictionary) -> void:
	var c := _color(opts, Palette.RED_SOFT)
	var d := _dir(opts, Vector2.RIGHT)
	var span := _span(opts, pos, DEFAULT_LASER_RANGE)
	var a: Vector2 = span[0]
	var b: Vector2 = span[1]
	Fx.lightning(parent, a, b, c, true)
	Fx.impact(parent, a, c, 0.70, d)
	Fx.ring(parent, b, c, 28.0, 0.22, 4, 4.0)


static func _fx_muzzle(parent: Node, pos: Vector2, opts: Dictionary) -> void:
	var c := _color(opts, Palette.BULLET)
	var d := _dir(opts, Vector2.RIGHT)
	Fx.muzzle(parent, pos, d, c, _power(opts, 0.90))


static func _fx_thruster(parent: Node, pos: Vector2, opts: Dictionary) -> void:
	var c := _color(opts, Palette.CYAN_SOFT)
	var d := _dir(opts, Vector2.DOWN)
	Fx.burst(parent, pos, c, _count(opts, 2), 90.0, 1.6, -d, 30.0)


static func _fx_mine_blast(parent: Node, pos: Vector2, opts: Dictionary) -> void:
	var c := _color(opts, Palette.AMBER)
	var r := _radius(opts, 104.0)
	# 104px default maps to the 0.52 UV bomber-blast footprint.
	var uv := clampf(r / 200.0, 0.08, 0.80)
	Fx.shockwave(parent, pos, 0.030, uv, 0.45)
	Fx.explosion(parent, pos, c, _power(opts, 1.25), {
		"sides": 8, "smoke": true, "shards": true,
	})


static func _fx_missile_blast(parent: Node, pos: Vector2,
		opts: Dictionary) -> void:
	var c := _color(opts, Palette.AMBER)
	Fx.explosion(parent, pos, c, _power(opts, 0.95), {"sides": 4})
	Fx.ring(parent, pos, c, 70.0, 0.30, 4, 5.0)


static func _fx_nova(parent: Node, pos: Vector2, opts: Dictionary) -> void:
	var c := _color(opts, Palette.AMBER)
	var r := _radius(opts, 300.0)
	# The game's NOVA shockwave is full-screen at 1.0 UV for a 300px ring.
	var uv := clampf(r / 300.0, 0.15, 1.20)
	Fx.shockwave(parent, pos, 0.070, uv, 0.75)
	Fx.explosion(parent, pos, c, 2.0, {"sides": 12, "smoke": true})
	Fx.ring(parent, pos, c, r, 0.60, _sides(opts, 16), 1.1)
	Fx.ring(parent, pos, Palette.mix(c, Palette.VIOLET, 0.60), r * 0.66,
			0.45, 8, 1.8)
	Fx.starburst(parent, pos, c, 20, 380.0, 0.55)
	Fx.shards(parent, pos, c, _count(opts, 16), 1.4)


static func _fx_well_pulse(parent: Node, pos: Vector2, opts: Dictionary) -> void:
	var c := _color(opts, Palette.VIOLET)
	var r := _radius(opts, 220.0)
	Fx.vortex(parent, pos, r, c, 0.45)
	Fx.ring(parent, pos, c, r * 0.85, 0.40, _sides(opts, 8), 1.6)
	Fx.ring(parent, pos, Palette.mix(c, Palette.WHITE, 0.25), r * 0.35,
			0.28, 4, 3.0)


# ---------------------------------------------------------------- opts

static func _color(opts: Dictionary, fallback: Color) -> Color:
	var value = opts.get("color", fallback)
	if value is Color:
		var c: Color = value
		return c
	return fallback


static func _power(opts: Dictionary, fallback := 1.0) -> float:
	var value = opts.get("power", fallback)
	if value is int or value is float:
		return clampf(float(value), 0.2, 3.0)
	return fallback


static func _dir(opts: Dictionary, fallback := Vector2.ZERO) -> Vector2:
	var value = opts.get("dir", fallback)
	if value is Vector2:
		var d: Vector2 = value
		if d.length_squared() > 0.000001:
			return d.normalized()
	if fallback.length_squared() > 0.000001:
		return fallback.normalized()
	return Vector2.ZERO


static func _radius(opts: Dictionary, fallback: float) -> float:
	var value = opts.get("radius", fallback)
	if value is int or value is float:
		return clampf(float(value), 8.0, 1600.0)
	return fallback


static func _sides(opts: Dictionary, fallback: int) -> int:
	var value = opts.get("sides", fallback)
	if value is int or value is float:
		return clampi(int(value), 3, 24)
	return fallback


static func _count(opts: Dictionary, fallback: int) -> int:
	var value = opts.get("count", fallback)
	if value is int or value is float:
		return clampi(int(value), 1, 48)
	return fallback


static func _duration(opts: Dictionary, fallback: float) -> float:
	var value = opts.get("duration", fallback)
	if value is int or value is float:
		return clampf(float(value), 0.05, 3.0)
	return fallback


static func _span(opts: Dictionary, pos: Vector2,
		fallback_len: float) -> Array:
	var a := pos
	var b := pos + _dir(opts, Vector2.RIGHT) * _radius(opts, fallback_len)
	var from_value = opts.get("from", null)
	if from_value is Vector2:
		a = from_value
	var to_value = opts.get("to", null)
	if to_value is Vector2:
		b = to_value
	return [a, b]


static func _polygon(sides: int, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := maxi(sides, 3)
	for i in n:
		var a := -PI * 0.5 + TAU * float(i) / float(n)
		pts.append(Vector2(cos(a), sin(a)) * radius)
	return pts


static func _shape(opts: Dictionary, fallback_sides: int,
		fallback_radius: float) -> PackedVector2Array:
	var value = opts.get("points", null)
	if value is PackedVector2Array:
		var pts: PackedVector2Array = value
		if pts.size() >= 3:
			return pts
	return _polygon(_sides(opts, fallback_sides),
			_radius(opts, fallback_radius))
