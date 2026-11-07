extends RefCounted

# 特效工厂：一次性爆炸粒子、扩散圆环、生成闪光。
# 全部用代码构造，不依赖美术资源；颜色传 HDR 值（>1）才能被 glow 晕开。

const RingScript := preload("res://scripts/ring.gd")
const ShockwaveScript := preload("res://scripts/shockwave.gd")
const DebrisScript := preload("res://scripts/debris.gd")
const LightningScript := preload("res://scripts/lightning.gd")
const VortexScript := preload("res://scripts/vortex.gd")
const GlitchScript := preload("res://scripts/glitch_fx.gd")
const HexwaveScript := preload("res://scripts/hexwave.gd")
const StarburstScript := preload("res://scripts/starburst.gd")

static var _dot: Texture2D = null
static var _shard: Texture2D = null
static var _bullet: Texture2D = null
static var _off := -1
static var _budget := {}
static var _budget_stale := 0


static var _args := {}
static var _args_loaded := false
static var _bolt_next := 0


static func flag(name: String) -> bool:
	if not _args_loaded:
		_args_loaded = true
		for a in OS.get_cmdline_user_args():
			_args[a] = true
	return _args.has(name)


static func disabled() -> bool:
	# 调试用：--nofx 关闭所有一次性特效，便于做性能消融。
	return flag("--nofx")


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


static func burst(parent: Node, pos: Vector2, color: Color,
		amount := 20, speed := 300.0, size := 4.0, dir := Vector2.ZERO,
		spread := 180.0, shard := false) -> void:
	if disabled():
		return
	if flag("--noburst"):
		return
	if _burst_budget(parent, "fx_burst") >= 16:
		return
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = amount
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
	p.color = Color(color.r * 0.22, color.g * 0.22, color.b * 0.22, color.a * 0.80)
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	p.color_ramp = ramp
	p.texture = shard_texture() if shard else dot_texture()
	if shard:
		# 碎片用短光条：在几何霓虹风格里比圆点更像"被打碎的东西"
		p.scale_amount_min = size * 0.55 / 24.0
		p.scale_amount_max = size / 24.0
		p.angular_velocity_min = -420.0
		p.angular_velocity_max = 420.0
	p.add_to_group("fx_burst")
	parent.add_child(p)
	p.emitting = true
	if p.is_inside_tree():
		p.get_tree().create_timer(1.2, true, false, true).timeout.connect(p.queue_free)


static func ring(parent: Node, pos: Vector2, color: Color,
		max_r := 70.0, dur := 0.35, sides := 6, spin := 2.0) -> void:
	if disabled():
		return
	if flag("--noring"):
		return
	var r: Node2D = RingScript.new()
	r.position = pos
	r.color = color
	r.max_radius = max_r
	r.dur = dur
	r.sides = sides
	r.spin = spin
	parent.add_child(r)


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
	if _burst_budget(parent, "fx_debris") >= 12:
		return
	var d: Node2D = DebrisScript.new()
	d.setup(points, color, pos, power)
	d.add_to_group("fx_debris")
	parent.add_child(d)


static func lightning(parent: Node, a: Vector2, b: Vector2, color: Color,
		force := false) -> void:
	if disabled():
		return
	if flag("--nobolt"):
		return
	# 穿透弹每次连锁都会要一道电弧，密集时纯属视觉噪声又很贵：
	# 全局最小间隔 50ms，并发上限 10。技能主动召唤的电弧用 force 跳过节流。
	var now_ms := Time.get_ticks_msec()
	if not force:
		if now_ms < _bolt_next:
			return
		_bolt_next = now_ms + 50
	else:
		_bolt_next = now_ms + 50
	if _burst_budget(parent, "fx_bolt") >= 10:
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


static func glitch(parent: Node, strength := 0.7, dur := 0.30) -> void:
	if disabled():
		return
	var g: ColorRect = GlitchScript.new()
	g.setup(strength, dur)
	parent.add_child(g)


static func budget(g: String) -> int:
	return _budget.get(g, 0)


static func _burst_budget(parent: Node, g: String) -> int:
	# 预算计数按批缓存 33ms（2 帧）：原来每发子弹都要往整棵树上做 group 查询，
	# 密集射击时这一项能占 1ms+
	var now_ms := Time.get_ticks_msec()
	if _budget_stale < now_ms:
		var tree := parent.get_tree() if parent.is_inside_tree() else null
		for key in ["fx_burst", "fx_debris", "fx_bolt", "fx_ring"]:
			_budget[key] = tree.get_node_count_in_group(key) if tree != null else 0
		_budget_stale = now_ms + 33
	return _budget.get(g, 0)


static func starburst(parent: Node, pos: Vector2, color: Color,
		rays := 12, length := 160.0, dur := 0.45) -> void:
	if disabled():
		return
	var b: Node2D = StarburstScript.new()
	b.position = pos
	b.setup(color, rays, length, dur)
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
		amount := 10, speed := 1.0) -> void:
	if disabled():
		return
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = amount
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
	p.color = Color(color.r * 0.22, color.g * 0.22, color.b * 0.22, color.a * 0.80)
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	p.color_ramp = ramp
	p.texture = shard_texture()
	parent.add_child(p)
	p.emitting = true
	if p.is_inside_tree():
		p.get_tree().create_timer(1.5, true, false, true).timeout.connect(p.queue_free)



