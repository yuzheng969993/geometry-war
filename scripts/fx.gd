extends RefCounted

# 特效工厂：一次性爆炸粒子、扩散圆环、生成闪光。
# 全部用代码构造，不依赖美术资源；颜色传 HDR 值（>1）才能被 glow 晕开。
#
# 新增：
#   Fx.crack(parent, pos, color, size := 1.0)       命中/死亡时从中心炸开的折线裂纹，~0.26s
#   Fx.shatter(parent, pos, points, color)          把多边形轮廓拆边向外甩飞的高亮碎片，0.35s
#   Fx.protocol_lock(parent, pos, color, sides := 6) 协议/换装锁定：收拢多边形 + 中心十字闪，0.35s
#   Fx.slot_pulse(parent, pos, color)               技能槽换装：三个同心八边形错峰亮起，0.30s
# 前两者各自限制同屏 10 个，后两者为 4 / 6 个，均同一帧即时计数，密集调用不会堆积。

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

const _BUDGET_GROUPS := [
	"fx_burst", "fx_debris", "fx_bolt", "fx_ring", "fx_crack", "fx_shatter",
	"fx_lock", "fx_slot",
]

static var _dot: Texture2D = null
static var _shard: Texture2D = null
static var _bullet: Texture2D = null
static var _off := -1
static var _budget := {}
static var _budget_stale := 0


static var _args := {}
static var _args_loaded := false
static var _bolt_next := 0
# 新特效共用每秒生成速率上限：并发各 10 个，但 0.26~0.35s 的生命周期叠加
# 仍可能到 60+/s。用一个 1s 窗口把总量压回红线（40 节点/秒）。
static var _spawn_ms := 0
static var _spawn_count := 0
# 换装/协议两类 UI 特效各自的 1s 速率窗口（与并发上限叠加）：
# 都是玩家主动触发的低频事件，12 次/秒已远超真实需要。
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
	# 标记进组，game.gd 里的 Fx.budget("fx_ring") 门槛才真正生效
	r.add_to_group("fx_ring")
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


static func crack(parent: Node, pos: Vector2, color: Color, size := 1.0) -> void:
	# 命中/死亡裂纹：6~10 条折线从中心炸开。并发上限 10，
	# 同一帧重复调用靠 _take_budget 的即时计数挡住。
	if disabled():
		return
	if flag("--nocrack"):
		return
	if not _spawn_allowed():
		return
	if not _take_budget(parent, "fx_crack", 10):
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
	if not _take_budget(parent, "fx_shatter", 10):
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
	if not _rate_allowed("fx_lock", 12):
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
	if not _rate_allowed("fx_slot", 12):
		return
	if not _take_budget(parent, "fx_slot", 6):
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
	# crack / shatter 共用的生成速率闸门（40 次/秒），支持同一帧批量调用。
	var now_ms := Time.get_ticks_msec()
	if now_ms - _spawn_ms >= 1000:
		_spawn_ms = now_ms
		_spawn_count = 0
	if _spawn_count >= 40:
		return false
	_spawn_count += 1
	return true


static func _rate_allowed(key: String, cap: int) -> bool:
	# 每个 key 独立 1s 窗口；与 _take_budget 的并发上限叠加，
	# 同帧批量调用时先撞速率上限、再撞并发上限，两层都不会失效。
	var now_ms := Time.get_ticks_msec()
	var rec: Dictionary = _rate.get(key, {})
	if rec.is_empty() or now_ms - int(rec.get("ms", 0)) >= 1000:
		rec = {"ms": now_ms, "n": 0}
	var n := int(rec.get("n", 0))
	if n >= cap:
		_rate[key] = rec
		return false
	rec["n"] = n + 1
	_rate[key] = rec
	return true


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



