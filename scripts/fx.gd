extends RefCounted

# 特效工厂：一次性爆炸粒子、扩散圆环、生成闪光。
# 全部用代码构造，不依赖美术资源。
#
# VISUAL V4 "Refined Neon"：
#   - 颜色纪律不变：色相只由调用方传 Palette 值决定。工厂入口把单通道硬上限
#     压到 1.9；Bright 层（玩家子弹/拾取/BOSS 核心/精英环）允许 1.6~1.9 的
#     HDR 核心负责 bloom，普通敌人色（max <=0.9）仍锁在 1.2 以内。
#   - 粒子/碎片数量沿用 V3 的 -30%~-35% 预算，不再加密度；V4 靠更亮的
#     白热核心、更细的线和更短的寿命找回"打击感"，而不是堆粒子。
#   - 新增 Fx.impact()：白热中心 + 3~5 火花 + 4 边细环，单节点、无粒子系统。
#
#   Fx.impact(parent, pos, color, power := 1.0, dir := Vector2.ZERO)  命中火花，~0.2s
#   Fx.crack(parent, pos, color, size := 1.0)       命中/死亡时从中心炸开的折线裂纹，~0.26s
#   Fx.shatter(parent, pos, points, color)          把多边形轮廓拆边向外甩飞的高亮碎片，0.35s
#   Fx.protocol_lock(parent, pos, color, sides := 6) 协议/换装锁定：收拢多边形 + 中心十字闪，0.35s
#   Fx.slot_pulse(parent, pos, color)               技能槽换装：三个同心八边形错峰亮起，0.30s
# 并发上限：burst 12 / ring 12 / bolt 8 / debris 9 / crack 8 / shatter 8 /
# lock 4 / slot 5 / impact 12；impact 另加 60 次/秒速率闸门。

const RingScript := preload("res://scripts/ring.gd")
const ShockwaveScript := preload("res://scripts/shockwave.gd")
const DebrisScript := preload("res://scripts/debris.gd")
const LightningScript := preload("res://scripts/lightning.gd")
const VortexScript := preload("res://scripts/vortex.gd")
const GlitchScript := preload("res://scripts/glitch_fx.gd")
const HexwaveScript := preload("res://scripts/hexwave.gd")
const StarburstScript := preload("res://scripts/starburst.gd")
const CrackScript := preload("res://scripts/crack.gd")
const ShatterScript := preload("res://scripts/shatter.gd")
const ProtocolLockScript := preload("res://scripts/protocol_lock.gd")
const SlotPulseScript := preload("res://scripts/slot_pulse.gd")
const ImpactScript := preload("res://scripts/impact.gd")
const FlashScript := preload("res://scripts/fx_flash.gd")
const MuzzleScript := preload("res://scripts/muzzle.gd")
const PlatesScript := preload("res://scripts/fx_plates.gd")
const CloudScript := preload("res://scripts/fx_cloud.gd")
const FlareScript := preload("res://scripts/fx_flare.gd")
const GroundScript := preload("res://scripts/fx_ground.gd")

# 亮度分层（VISUAL_V4）：Bright 层上限 1.9，matte 敌人层上限 1.2。
const PEAK_BRIGHT := 1.9
const PEAK_MATTE := 1.2

const _BUDGET_GROUPS := [
	"fx_burst", "fx_debris", "fx_bolt", "fx_ring", "fx_crack", "fx_shatter",
	"fx_lock", "fx_slot", "fx_impact", "fx_flash", "fx_smoke", "fx_fire",
	"fx_plates", "fx_cloud", "fx_flare", "fx_ground", "fx_embers",
]

static var _dot: Texture2D = null
static var _shard: Texture2D = null
static var _bullet: Texture2D = null
static var _glow: Texture2D = null
static var _smoke: Texture2D = null
static var _spark: Texture2D = null
static var _off := -1
static var _budget := {}
static var _budget_stale := 0


static var _args := {}
static var _args_loaded := false
static var _bolt_next := 0
static var _glitch_next := 0
# 新特效共用每秒生成速率上限：并发各 10 个，但 0.26~0.35s 的生命周期叠加
# 仍可能到 60+/s。用一个 1s 窗口把总量压回红线（26 节点/秒）。
static var _spawn_ms := 0
static var _spawn_count := 0
# 换装/协议两类 UI 特效各自的 1s 速率窗口（与并发上限叠加）：
# 都是玩家主动触发的低频事件，10 次/秒已远超真实需要。
static var _rate := {}


static func flag(name: String) -> bool:
	if not _args_loaded:
		_args_loaded = true
		for a in OS.get_cmdline_user_args():
			_args[a] = true
	return _args.has(name)


static func disabled() -> bool:
	# 调试用：--nofx 关闭所有一次性特效，便于做性能消融。
	return flag("--nofx")


# 调用方可能仍传旧的 HDR 彩虹色（峰值 2.6+），在工厂入口统一压到 peak 以下。
# 只压亮度、不改色相——色相归一是调用方 Palette 值的职责。
# Bright 色（单通道 >0.9）允许 1.9；普通敌人紫灰（<=0.9）只到 1.2，保持 matte。
static func _calm(c: Color, peak := PEAK_BRIGHT) -> Color:
	var m := maxf(c.r, maxf(c.g, c.b))
	if m > peak and m > 0.0:
		var k := peak / m
		return Color(c.r * k, c.g * k, c.b * k, c.a)
	return c


static func _peak_for(c: Color) -> float:
	return PEAK_BRIGHT if maxf(c.r, maxf(c.g, c.b)) > 0.9 else PEAK_MATTE


static func _white_at(peak: float) -> Color:
	var m := maxf(Palette.WHITE.r, maxf(Palette.WHITE.g, Palette.WHITE.b))
	if m <= 0.0:
		return Palette.WHITE
	var k := peak / m
	return Color(Palette.WHITE.r * k, Palette.WHITE.g * k, Palette.WHITE.b * k, 1.0)


static func dot_texture() -> Texture2D:
	if _dot != null:
		return _dot
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	grad.offsets = PackedFloat32Array([0.3, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 32
	tex.height = 32
	_dot = tex
	return _dot


static func bullet_texture() -> Texture2D:
	if _bullet != null:
		return _bullet
	var img := Image.create(32, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 32:
			var dx := 24.0 - float(x)
			var dy := float(y) - 8.0
			var a := 0.0
			if dx >= 0.0:
				a = pow(clampf(1.0 - dx / 26.0, 0.0, 1.0), 1.5) * exp(-dy * dy / 16.0)
			else:
				a = exp(-(dx * dx + dy * dy) / 18.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_bullet = ImageTexture.create_from_image(img)
	return _bullet


static func shard_texture() -> Texture2D:
	if _shard != null:
		return _shard
	var img := Image.create(24, 3, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 1))
	_shard = ImageTexture.create_from_image(img)
	return _shard


## Soft radial glow, 64x64. Used by explosion flashes and ambient bokeh.
## The falloff is exponential toward the rim and has no 8-bit banding step.
static func glow_texture() -> Texture2D:
	if _glow != null:
		return _glow
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var dx := (float(x) + 0.5) / float(n) * 2.0 - 1.0
			var dy := (float(y) + 0.5) / float(n) * 2.0 - 1.0
			var r := sqrt(dx * dx + dy * dy)
			var a := pow(clampf(1.0 - r, 0.0, 1.0), 2.35)
			a *= 0.92 + 0.08 * sin(float(x) * 0.7 + float(y) * 0.35)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_glow = ImageTexture.create_from_image(img)
	return _glow


## Soft noise puff. One texture, randomized rotation/scale per particle gives
## enough variety while keeping the memory budget at one 64px RGBA image.
static func smoke_texture() -> Texture2D:
	if _smoke != null:
		return _smoke
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 7319
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.055
	noise.fractal_octaves = 4
	noise.fractal_gain = 0.55
	for y in n:
		for x in n:
			var dx := (float(x) + 0.5) / float(n) * 2.0 - 1.0
			var dy := (float(y) + 0.5) / float(n) * 2.0 - 1.0
			var r := sqrt(dx * dx + dy * dy)
			var edge := pow(clampf(1.0 - r, 0.0, 1.0), 1.55)
			var v := noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var a := edge * (0.30 + 0.70 * v)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_smoke = ImageTexture.create_from_image(img)
	return _smoke


## Thin tapered spark, long axis on X. White alpha so the particle ramp owns
## the colour; CPUParticles rotates each one independently.
static func spark_texture() -> Texture2D:
	if _spark != null:
		return _spark
	var w := 32
	var h := 4
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var dy := absf(float(y) - 2.0) / 2.0
		for x in w:
			var k := float(x) / float(w - 1)
			var a := pow(k, 1.7) * (1.0 - dy * 0.85)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_spark = ImageTexture.create_from_image(img)
	return _spark


static func burst(parent: Node, pos: Vector2, color: Color,
		amount := 13, speed := 300.0, size := 4.0, dir := Vector2.ZERO,
		spread := 180.0, shard := false) -> void:
	if disabled():
		return
	if flag("--noburst"):
		return
	if _burst_budget(parent, "fx_burst") >= 12:
		return
	# 统一 -30%~-35% 粒子数；小事件再降一档，连射时优先牺牲噪声。
	var count := float(amount) * (0.62 if amount <= 6 else 0.68)
	# V4：粒子从"near-black 残渣"提亮到 0.8×原色；Bright 层会 bloom，
	# 敌人紫灰仍被锁在 1.2 以内，不会回到满屏发光。
	var peak := _peak_for(color)
	var cc := _calm(color, peak)
	var tint := _calm(Color(cc.r * 0.80, cc.g * 0.80, cc.b * 0.80), peak)
	var edge := _white_at(peak)
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = maxi(1, int(round(count)))
	p.lifetime = 0.55
	p.one_shot = true
	p.explosiveness = 1.0
	p.local_coords = false
	p.direction = Vector2.RIGHT if dir == Vector2.ZERO else dir.normalized()
	p.spread = spread
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = speed * 0.2
	p.initial_velocity_max = speed
	p.damping_min = 140.0
	p.damping_max = 260.0
	p.scale_amount_min = size * 0.55 / 32.0
	p.scale_amount_max = size / 32.0
	p.angular_velocity_min = -200.0
	p.angular_velocity_max = 200.0
	var ramp := Gradient.new()
	if shard:
		# 碎片用短光条，并在出生 1~2 帧闪白热断口，再落回强调色。
		p.color = Color(1.0, 1.0, 1.0, cc.a * 0.90)
		ramp.colors = PackedColorArray([
			edge, tint, Color(tint.r, tint.g, tint.b, 0.0),
		])
		ramp.offsets = PackedFloat32Array([0.0, 0.035, 1.0])
		p.scale_amount_min = size * 0.55 / 24.0
		p.scale_amount_max = size / 24.0
		p.angular_velocity_min = -420.0
		p.angular_velocity_max = 420.0
	else:
		p.color = Color(tint.r, tint.g, tint.b, cc.a * 0.78)
		ramp.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	p.color_ramp = ramp
	p.texture = shard_texture() if shard else dot_texture()
	p.add_to_group("fx_burst")
	parent.add_child(p)
	p.emitting = true
	if p.is_inside_tree():
		p.get_tree().create_timer(1.2, true, false, true).timeout.connect(p.queue_free)


static func ring(parent: Node, pos: Vector2, color: Color,
		max_r := 70.0, dur := 0.35, sides := 6, spin := 2.0,
		soft_only := false) -> void:
	if disabled():
		return
	if flag("--noring"):
		return
	# 圆环是叠加最严重的一层：同屏最多 12 个，超出直接丢弃。
	if not _take_budget(parent, "fx_ring", 12):
		return
	var r: Node2D = RingScript.new()
	r.position = pos
	r.color = color
	r.max_radius = max_r
	r.dur = dur
	r.sides = sides
	r.spin = spin
	# ≥140px rings are event punctuation, not impact geometry: use the soft
	# energy band only. Small hit/pickup rings keep their crisp polygon.
	r.soft_only = soft_only or max_r >= 140.0
	# 标记进组，game.gd 里的 Fx.budget("fx_ring") 门槛才真正生效
	r.add_to_group("fx_ring")
	parent.add_child(r)


## 命中反馈（V4 新接口，可选、向后兼容）：
## 白热中心 + 3~5 根带方向火花 + 4 边细环，全部画在一个节点里（draw 6~8）。
## 用于玩家子弹命中/拾取这类高频事件；比 Fx.burst 更省（无粒子系统），
## 且自带 fx_impact 并发/速率预算，调用方不需要再查 budget。
static func impact(parent: Node, pos: Vector2, color: Color, power := 1.0,
		dir := Vector2.ZERO) -> void:
	if disabled():
		return
	if flag("--noimpact"):
		return
	# 高速连射时同屏会瞬间堆几十个命中点：并发 12 + 60/s 双闸门。
	if not _rate_allowed("fx_impact", 60):
		return
	if not _take_budget(parent, "fx_impact", 12):
		return
	var f: Node2D = ImpactScript.new()
	f.position = pos
	f.setup(color, power, dir)
	f.add_to_group("fx_impact")
	parent.add_child(f)


## V5 layered explosion: soft flash sprite (bloom anchor), tapered sparks,
## an optional noise-smoke puff, ring and outline shatter. Composition is
## driven by `power`, so one call covers a grunt, an elite and a boss.
## opts: sides:int, outline:PackedVector2Array, smoke:bool, shards:bool.
static func explosion(parent: Node, pos: Vector2, color: Color,
		power := 1.0, opts := {}) -> void:
	if disabled():
		return
	var p := clampf(power, 0.5, 3.0)
	var peak := _peak_for(color)
	var cc := _calm(color, peak)
	var hot := _white_at(peak)

	if not flag("--noflash") and _rate_allowed("fx_flash", 50) \
			and _take_budget(parent, "fx_flash", 10):
		var f: Node2D = FlashScript.new()
		f.position = pos
		f.z_index = 2
		f.setup(cc, p, 0.20 + 0.06 * p, glow_texture(), smoke_texture())
		f.add_to_group("fx_flash")
		parent.add_child(f)

	# Coloured light pool on the arena floor. One additive sprite, z below
	# gameplay, makes the blast feel like it belongs to the world.
	if not flag("--noground") and _rate_allowed("fx_ground", 30) \
			and _take_budget(parent, "fx_ground", 8):
		var g: Sprite2D = GroundScript.new()
		g.position = pos
		g.z_index = -6
		g.setup(smoke_texture(), cc, p, 0.44 + 0.10 * p)
		g.add_to_group("fx_ground")
		parent.add_child(g)

	# Volumetric body: noise-textured puffs, some additive (hot plasma) and
	# some alpha-blended (tinted smoke). This is the element that makes the
	# explosion read as a cloud instead of a stack of outlines.
	if not flag("--nocloud") and _rate_allowed("fx_cloud", 30) \
			and _take_budget(parent, "fx_cloud", 4):
		var cloud: Node2D = CloudScript.new()
		cloud.position = pos
		cloud.setup(smoke_texture(), cc, p, 0.55 + 0.15 * p)
		cloud.add_to_group("fx_cloud")
		parent.add_child(cloud)

	if not flag("--nosparkles") and _burst_budget(parent, "fx_burst") < 12:
		_spark_burst(parent, pos, cc, hot, p)
	if not flag("--noembers") and _rate_allowed("fx_embers", 24) \
			and _take_budget(parent, "fx_embers", 6):
		_ember_drift(parent, pos, cc, hot, p)

	# Wavefront punctuation. Grunt kills stay clean; elite/boss blasts get a
	# crisp expanding ring and, for the heaviest hits, a screen-space shock.
	if p >= 1.30:
		ring(parent, pos, cc, 58.0 + 46.0 * p, 0.30 + 0.04 * p, 8, 2.6)
	if p >= 1.65 and not flag("--noshockwave"):
		shockwave(parent, pos, 0.026 + 0.016 * (p - 1.65),
				0.32 + 0.24 * (p - 1.65), 0.55)

	var smoke := bool(opts.get("smoke", p >= 1.55))
	if smoke and not flag("--nosmoke") and _rate_allowed("fx_smoke", 20) \
			and _take_budget(parent, "fx_smoke", 6):
		_smoke_puff(parent, pos, cc, p)

	if bool(opts.get("shards", false)):
		shards(parent, pos, cc, int(round(6.0 + 5.0 * p)), 1.0 + 0.25 * p)

	var outline = opts.get("outline", null)
	if outline is PackedVector2Array:
		var pts: PackedVector2Array = outline
		if pts.size() >= 3:
			shatter(parent, pos, pts, cc)
			if not flag("--noplates") and _rate_allowed("fx_plates", 24) \
					and _take_budget(parent, "fx_plates", 8):
				var pl: Node2D = PlatesScript.new()
				pl.position = pos
				pl.setup(pts, cc, p)
				pl.add_to_group("fx_plates")
				parent.add_child(pl)


static func _ember_drift(parent: Node, pos: Vector2, cc: Color, _hot: Color,
		power: float) -> void:
	# Slow, bright motes that keep rising after the fireball collapses. They
	# give the eye something to follow into the smoke and make the blast feel
	# warm rather than like a flat decal.
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = clampi(int(round(5.0 + 4.0 * power)), 5, 18)
	p.lifetime = 0.65 + 0.18 * power
	p.one_shot = true
	p.explosiveness = 0.90
	p.local_coords = false
	p.direction = Vector2.UP
	p.spread = 82.0
	p.gravity = Vector2(0.0, -16.0)
	p.initial_velocity_min = 55.0
	p.initial_velocity_max = 165.0 * power
	p.damping_min = 30.0
	p.damping_max = 60.0
	p.scale_amount_min = 0.10
	p.scale_amount_max = 0.30
	var warm := Color(minf(1.55, cc.r * 1.35 + 0.16),
			minf(1.55, cc.g * 1.35 + 0.12),
			minf(1.55, cc.b * 1.35 + 0.12), 1.0)
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([
		warm, cc, Color(cc.r * 0.5, cc.g * 0.45, cc.b * 0.45, 0.0),
	])
	ramp.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	p.color_ramp = ramp
	p.texture = dot_texture()
	p.add_to_group("fx_embers")
	parent.add_child(p)
	p.emitting = true
	if p.is_inside_tree():
		p.get_tree().create_timer(1.4, true, false, true).timeout.connect(p.queue_free)


static func _spark_burst(parent: Node, pos: Vector2, cc: Color, hot: Color,
		power: float) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = clampi(int(round(7.0 + 11.0 * power)), 7, 34)
	p.lifetime = 0.42 + 0.12 * power
	p.one_shot = true
	p.explosiveness = 1.0
	p.local_coords = false
	p.direction = Vector2.RIGHT
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 160.0 * power
	p.initial_velocity_max = 520.0 * power
	p.damping_min = 180.0
	p.damping_max = 320.0
	p.scale_amount_min = 0.42
	p.scale_amount_max = 1.10
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.color = Color(1.0, 1.0, 1.0, 0.92)
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([
		hot, cc, Color(cc.r * 0.55, cc.g * 0.55, cc.b * 0.55, 0.0),
	])
	ramp.offsets = PackedFloat32Array([0.0, 0.20, 1.0])
	p.color_ramp = ramp
	p.texture = spark_texture()
	p.add_to_group("fx_burst")
	parent.add_child(p)
	p.emitting = true
	if p.is_inside_tree():
		p.get_tree().create_timer(1.2, true, false, true).timeout.connect(p.queue_free)


static func _smoke_puff(parent: Node, pos: Vector2, cc: Color,
		power: float) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = clampi(int(round(4.0 + 5.0 * power)), 4, 18)
	p.lifetime = 0.72 + 0.14 * power
	p.one_shot = true
	p.explosiveness = 0.82
	p.local_coords = false
	p.direction = Vector2.UP
	p.spread = 180.0
	p.gravity = Vector2(0.0, -10.0)
	p.initial_velocity_min = 22.0
	p.initial_velocity_max = 104.0
	p.damping_min = 40.0
	p.damping_max = 78.0
	p.scale_amount_min = 0.90
	p.scale_amount_max = 1.45
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.55))
	grow.add_point(Vector2(0.35, 0.95))
	grow.add_point(Vector2(1.0, 1.90))
	p.scale_amount_curve = grow
	p.angular_velocity_min = -50.0
	p.angular_velocity_max = 50.0
	# Normal alpha blend, not additive: the fire puffs already emit light, and
	# a second additive layer just clips to white. Mixing a dim tinted cloud
	# behind the fire keeps the explosion's hue readable.
	var smoke_col := Color(
			cc.r * 0.55 + Palette.TEXT_DIM.r * 0.45,
			cc.g * 0.55 + Palette.TEXT_DIM.g * 0.45,
			cc.b * 0.55 + Palette.TEXT_DIM.b * 0.45, 0.30)
	p.color = smoke_col
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([
		Color(smoke_col.r, smoke_col.g, smoke_col.b, smoke_col.a),
		Color(smoke_col.r, smoke_col.g, smoke_col.b, smoke_col.a * 0.55),
		Color(smoke_col.r, smoke_col.g, smoke_col.b, 0.0),
	])
	ramp.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	p.color_ramp = ramp
	p.texture = smoke_texture()
	p.add_to_group("fx_smoke")
	parent.add_child(p)
	p.emitting = true
	if p.is_inside_tree():
		p.get_tree().create_timer(1.4, true, false, true).timeout.connect(p.queue_free)


## Directional muzzle flash. Cheap enough for every shot: one node, no particles.
static func muzzle(parent: Node, pos: Vector2, dir: Vector2, color: Color,
		power := 1.0) -> void:
	if disabled():
		return
	if flag("--nomuzzle"):
		return
	if not _rate_allowed("fx_muzzle", 30):
		return
	var m: Node2D = MuzzleScript.new()
	m.position = pos
	m.setup(color, power, dir)
	parent.add_child(m)


static func shockwave(parent: Node, pos: Vector2,
		power := 0.02, radius := 0.6, dur := 0.45) -> void:
	if disabled():
		return
	var s: ColorRect = ShockwaveScript.new()
	s.setup(pos, power, radius, dur)
	parent.add_child(s)


static func debris(parent: Node, pos: Vector2, points: PackedVector2Array,
		color: Color, power := 1.0) -> void:
	if disabled():
		return
	if _burst_budget(parent, "fx_debris") >= 9:
		return
	var d: Node2D = DebrisScript.new()
	d.setup(points, color, pos, power)
	d.add_to_group("fx_debris")
	parent.add_child(d)


static func crack(parent: Node, pos: Vector2, color: Color, size := 1.0) -> void:
	# 命中/死亡裂纹：6~10 条折线从中心炸开。并发上限 10，
	# 同一帧重复调用靠 _take_budget 的即时计数挡住。
	if disabled():
		return
	if flag("--nocrack"):
		return
	if not _spawn_allowed():
		return
	if not _take_budget(parent, "fx_crack", 8):
		return
	var c: Node2D = CrackScript.new()
	c.position = pos
	c.setup(color, size)
	c.add_to_group("fx_crack")
	parent.add_child(c)


static func shatter(parent: Node, pos: Vector2, points: PackedVector2Array,
		color: Color) -> void:
	# 把敌人死亡时的轮廓拆成边，向外甩出（比 debris 更薄/快/亮，0.35s）。
	if disabled():
		return
	if flag("--noshatter"):
		return
	if points.size() < 2:
		return
	if not _spawn_allowed():
		return
	if not _take_budget(parent, "fx_shatter", 8):
		return
	var s: Node2D = ShatterScript.new()
	s.setup(points, color, pos)
	s.add_to_group("fx_shatter")
	parent.add_child(s)


static func protocol_lock(parent: Node, pos: Vector2, color: Color,
		sides := 6) -> void:
	# 选择波次协议/技能换装时的"锁定盖章"：多边形从 1.6R 收到 0.6R
	# + 中心十字闪，0.35s。并发上限 4，同帧连续调用即时截断。
	if disabled():
		return
	if flag("--nolock"):
		return
	if not _rate_allowed("fx_lock", 10):
		return
	if not _take_budget(parent, "fx_lock", 4):
		return
	var l: Node2D = ProtocolLockScript.new()
	l.position = pos
	l.setup(color, sides)
	l.add_to_group("fx_lock")
	parent.add_child(l)


static func slot_pulse(parent: Node, pos: Vector2, color: Color) -> void:
	# 技能槽换装的短脉冲：三个同心八边形错开 0.06s 亮起，0.30s，
	# 单节点内绘制（最多 7 draw）。并发上限 6。
	if disabled():
		return
	if flag("--noslot"):
		return
	if not _rate_allowed("fx_slot", 10):
		return
	if not _take_budget(parent, "fx_slot", 5):
		return
	var s: Node2D = SlotPulseScript.new()
	s.position = pos
	s.setup(color)
	s.add_to_group("fx_slot")
	parent.add_child(s)


static func lightning(parent: Node, a: Vector2, b: Vector2, color: Color,
		force := false) -> void:
	if disabled():
		return
	if flag("--nobolt"):
		return
	# 穿透弹每次连锁都会要一道电弧，密集时纯属视觉噪声又很贵：
	# 全局最小间隔 70ms，并发上限 8。技能主动召唤的电弧用 force 跳过节流。
	var now_ms := Time.get_ticks_msec()
	if not force:
		if now_ms < _bolt_next:
			return
		_bolt_next = now_ms + 70
	else:
		_bolt_next = now_ms + 70
	if _burst_budget(parent, "fx_bolt") >= 8:
		return
	var l: Node2D = LightningScript.new()
	l.setup(a, b, color)
	l.add_to_group("fx_bolt")
	parent.add_child(l)


static func vortex(parent: Node, pos: Vector2, radius: float, color: Color,
		dur := 0.55) -> void:
	if disabled():
		return
	var v: Node2D = VortexScript.new()
	v.position = pos
	v.setup(radius, color, dur)
	parent.add_child(v)


static func glitch(parent: Node, strength := 0.35, dur := 0.15) -> void:
	if disabled():
		return
	# 故障只保留给受击 / BOSS 阶段：0.35s 内重复调用直接丢弃，避免叠成常亮。
	var now_ms := Time.get_ticks_msec()
	if now_ms < _glitch_next:
		return
	_glitch_next = now_ms + 350
	var g: ColorRect = GlitchScript.new()
	g.setup(strength, dur)
	parent.add_child(g)


static func budget(g: String) -> int:
	return _budget.get(g, 0)


static func _refresh_budget(parent: Node) -> void:
	var now_ms := Time.get_ticks_msec()
	if _budget_stale >= now_ms:
		return
	var tree := parent.get_tree() if parent.is_inside_tree() else null
	if tree == null:
		return
	for key in _BUDGET_GROUPS:
		_budget[key] = tree.get_node_count_in_group(key)
	_budget_stale = now_ms + 33


static func _burst_budget(parent: Node, g: String) -> int:
	# 预算计数按批缓存 33ms（2 帧）：原来每发子弹都要往整棵树上做 group 查询，
	# 密集射击时这一项能占 1ms+
	_refresh_budget(parent)
	return _budget.get(g, 0)


static func _take_budget(parent: Node, g: String, cap: int) -> bool:
	# 与 _burst_budget 不同：抢占成功后立刻把缓存 +1。
	# 只读缓存的话，同一帧里的连续调用都会看到刷新前的旧值，并发上限形同虚设。
	_refresh_budget(parent)
	var n: int = _budget.get(g, 0)
	if n >= cap:
		return false
	_budget[g] = n + 1
	return true


static func _spawn_allowed() -> bool:
	# crack / shatter 共用的生成速率闸门（26 次/秒），支持同一帧批量调用。
	var now_ms := Time.get_ticks_msec()
	if now_ms - _spawn_ms >= 1000:
		_spawn_ms = now_ms
		_spawn_count = 0
	if _spawn_count >= 26:
		return false
	_spawn_count += 1
	return true


static func _rate_allowed(key: String, cap: int) -> bool:
	# 每个 key 独立 1s 窗口；与 _take_budget 的并发上限叠加，
	# 同帧批量调用时先撞速率上限、再撞并发上限，两层都不会失效。
	# 用 _rate[key] 直接取引用（Dictionary 是引用类型），避免 .get(key, {})
	# 在 60 次/秒的命中路径上每次都分配一个临时字典。
	var now_ms := Time.get_ticks_msec()
	if not _rate.has(key):
		_rate[key] = {"ms": now_ms, "n": 0}
	var rec: Dictionary = _rate[key]
	if now_ms - int(rec["ms"]) >= 1000:
		rec["ms"] = now_ms
		rec["n"] = 0
	var n := int(rec["n"])
	if n >= cap:
		return false
	rec["n"] = n + 1
	return true


## Soft anamorphic flares for elite/boss punctuation. Unlike starburst() this
## is built from stretched radial gradients, not drawn rays.
static func flare(parent: Node, pos: Vector2, color: Color, power := 1.0,
		count := 6, dur := 0.38) -> void:
	if disabled():
		return
	if flag("--noflare"):
		return
	if not _rate_allowed("fx_flare", 30):
		return
	if not _take_budget(parent, "fx_flare", 8):
		return
	var f: Node2D = FlareScript.new()
	f.position = pos
	f.setup(glow_texture(), color, power, count, dur)
	f.add_to_group("fx_flare")
	parent.add_child(f)


static func starburst(parent: Node, pos: Vector2, color: Color,
		rays := 9, length := 160.0, dur := 0.45) -> void:
	if disabled():
		return
	var b: Node2D = StarburstScript.new()
	b.position = pos
	b.setup(color, maxi(4, int(round(float(rays) * 0.72))), length, dur)
	parent.add_child(b)


static func hexwave(parent: Node, pos: Vector2, radius: float, color: Color,
		sides := 8, dur := 0.55) -> void:
	if disabled():
		return
	var h: Node2D = HexwaveScript.new()
	h.position = pos
	h.setup(radius, color, sides, dur)
	parent.add_child(h)


static func shards(parent: Node, pos: Vector2, color: Color,
		amount := 7, speed := 1.0) -> void:
	if disabled():
		return
	# V4：碎片出生 1~2 帧先闪白热边，再落回强调色；Bright 层峰值 1.9，
	# 敌人紫灰（matte）仍锁 1.2，避免击杀时又出现一片发光噪声。
	var peak := _peak_for(color)
	var cc := _calm(color, peak)
	var accent := _calm(Color(cc.r * 0.88, cc.g * 0.88, cc.b * 0.88), peak)
	var white := _white_at(peak)
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = maxi(1, int(round(float(amount) * 0.70)))
	p.lifetime = 0.75
	p.one_shot = true
	p.explosiveness = 1.0
	p.local_coords = false
	p.direction = Vector2.RIGHT
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 140.0 * speed
	p.initial_velocity_max = 380.0 * speed
	p.damping_min = 120.0
	p.damping_max = 220.0
	p.scale_amount_min = 0.25
	p.scale_amount_max = 0.6
	p.angular_velocity_min = -720.0
	p.angular_velocity_max = 720.0
	p.color = Color(1.0, 1.0, 1.0, 0.90)
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([
		white, accent, Color(accent.r, accent.g, accent.b, 0.0),
	])
	ramp.offsets = PackedFloat32Array([0.0, 0.035, 1.0])
	p.color_ramp = ramp
	p.texture = shard_texture()
	parent.add_child(p)
	p.emitting = true
	if p.is_inside_tree():
		p.get_tree().create_timer(1.5, true, false, true).timeout.connect(p.queue_free)



