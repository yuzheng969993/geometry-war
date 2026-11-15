extends Node2D

# 轨道光矛：先在目标 x 处亮一条预警能量带，随后垂直炮击整条列。
# 由技能 ORBITAL LANCE 每 10 秒召唤一次。
#
# VISUAL V9（playtest #7）：从 Line2D/draw_rect 线框重制为纹理+粒子+发光材质。
# 三层叠加：发光光柱（glow 拉伸 + ADD 混合）+ 白核 + CPUParticles 上升/下落
# 火花，告别"一条紫线"的观感。

const Fx := preload("res://scripts/fx.gd")
const WARN := 0.55
const BEAM := 0.22
const FADE := 0.18
const HALF_WIDTH := 40.0

var x := 640.0
var dmg := 12
var game: Node
var t := 0.0
var fired := false

var warn_band: Sprite2D
var lock_ring: Node2D
var lock_motes: Array[Sprite2D] = []
var beam: Sprite2D
var beam_core: Sprite2D
var beam_flash: Sprite2D
var sparks: CPUParticles2D


func setup(px: float, damage: int, g: Node) -> void:
	x = px
	dmg = damage
	game = g
	z_index = 3


func _glow_add(tex: Texture2D, col: Color, a: float, sc: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	s.material = m
	s.modulate = Color(col.r, col.g, col.b, a)
	s.scale = sc
	add_child(s)
	return s


func _ready() -> void:
	var glow := Fx.glow_texture()
	var col := Palette.VIOLET
	# 预警能量带：竖直拉伸的 glow，细而"有体积"，alpha 低
	warn_band = _glow_add(glow, col, 0.0, Vector2(2.4, 26.0))
	warn_band.position = Vector2(x, ARENA_CENTER_Y())
	# 锁定能量环：8 个小 glow 点围成环，旋转 + 收缩，读作"锁定中"
	lock_ring = Node2D.new()
	lock_ring.position = Vector2(x, ARENA_CENTER_Y())
	add_child(lock_ring)
	for i in 8:
		var m := _glow_add(glow, Palette.mix(col, Palette.WHITE, 0.3), 0.0,
				Vector2.ONE * 0.5)
		lock_ring.add_child(m)
		lock_motes.append(m)
	# 光柱主体：白色热核 + 紫色外光，ADD 混合
	beam = _glow_add(glow, col, 0.0, Vector2(5.2, 30.0))
	beam.position = Vector2(x, ARENA_CENTER_Y())
	beam_core = _glow_add(glow, Palette.WHITE, 0.0, Vector2(1.8, 30.0))
	beam_core.position = Vector2(x, ARENA_CENTER_Y())
	# 顶部冲击闪光：光柱落下瞬间的大光斑
	beam_flash = _glow_add(glow, Palette.mix(col, Palette.WHITE, 0.5), 0.0,
			Vector2.ONE * 6.0)
	beam_flash.position = Vector2(x, 40.0)
	beam_flash.visible = false
	# 粒子：预警时上升、炮击时向下喷的火花
	sparks = CPUParticles2D.new()
	sparks.amount = 20
	sparks.lifetime = 0.9
	sparks.one_shot = false
	sparks.preprocess = 1.0
	sparks.local_coords = false
	sparks.direction = Vector2(0.0, -1.0)
	sparks.spread = 18.0
	sparks.gravity = Vector2(0.0, -30.0)
	sparks.initial_velocity_min = 60.0
	sparks.initial_velocity_max = 160.0
	sparks.scale_amount_min = 0.10
	sparks.scale_amount_max = 0.34
	sparks.color = Palette.alpha(Palette.VIOLET, 0.55)
	sparks.texture = Fx.spark_texture()
	sparks.z_index = 4
	sparks.position = Vector2(x, ARENA_CENTER_Y() + 180.0)
	add_child(sparks)


func ARENA_CENTER_Y() -> float:
	# 竖版战场中线略偏上（敌人从上方来，预警放在上半屏）
	return 360.0


func _process(delta: float) -> void:
	t += delta
	if not fired and t >= WARN:
		fired = true
		if game != null and game.has_method("lance_damage"):
			game.call("lance_damage", x, dmg)
		# 炮击瞬间：粒子改成向下猛喷
		if sparks != null:
			sparks.direction = Vector2(0.0, 1.0)
			sparks.gravity = Vector2(0.0, 120.0)
			sparks.initial_velocity_min = 240.0
			sparks.initial_velocity_max = 520.0
			sparks.restart()
		if beam_flash != null:
			beam_flash.visible = true
			var tw := beam_flash.create_tween()
			tw.tween_property(beam_flash, "scale", Vector2.ONE * 9.0, 0.18)
			tw.parallel().tween_property(beam_flash, "modulate:a", 0.0, 0.22)
	_update_visual()
	if t >= WARN + BEAM + FADE:
		queue_free()


func _update_visual() -> void:
	if t < WARN:
		# 预警：能量带渐入 + 锁定环旋转收缩
		var k := t / WARN
		warn_band.modulate.a = 0.16 + 0.5 * k
		warn_band.scale.x = 2.0 + 0.5 * k
		lock_ring.rotation += 2.8 * get_process_delta_time()
		var r := 70.0 * (1.0 - 0.5 * k) + 18.0
		for i in lock_motes.size():
			var a := TAU * float(i) / lock_motes.size() + lock_ring.rotation * 2.0
			lock_motes[i].position = Vector2(cos(a), sin(a)) * r
			lock_motes[i].modulate.a = 0.3 + 0.5 * k
	elif t < WARN + BEAM:
		# 光柱：白核 + 外光全亮，锁定环散去
		var k := (t - WARN) / BEAM
		warn_band.modulate.a = 0.0
		beam.modulate.a = 0.55
		beam_core.modulate.a = 0.85
		beam.scale.x = 5.2 * (1.0 - 0.2 * k)
		beam_core.scale.x = 1.8 * (1.0 - 0.2 * k)
		lock_ring.scale = Vector2.ONE * (1.0 - k)
		for m in lock_motes:
			m.modulate.a = maxf(0.0, m.modulate.a - 6.0 * get_process_delta_time())
	else:
		# 收尾：光柱收缩淡出
		var k := clampf((t - WARN - BEAM) / FADE, 0.0, 1.0)
		beam.modulate.a = 0.55 * (1.0 - k)
		beam_core.modulate.a = 0.85 * (1.0 - k)
		beam.scale.x = 5.2 * 0.8 * (1.0 - k)
		beam_core.scale.x = 1.8 * 0.8 * (1.0 - k)
