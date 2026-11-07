extends Area2D
class_name Player

# 极简操作：只用 WASD / 方向键移动。
# 飞船自动锁定最近的敌人、平滑转向、朝向对准后自动开火。
# 成长全部来自肉鸽强化：射速 / 多重弹 / 伤害 / 穿透 / 移速 / 护盾 / 磁力 / 弹速。

const Fx := preload("res://scripts/fx.gd")
const ReticleScript := preload("res://scripts/reticle.gd")
const GhostScript := preload("res://scripts/ghost.gd")

const SPEED := 430.0
const ACCEL := 3400.0
const FIRE_INTERVAL := 0.10
const TURN_LERP := 14.0
const AIM_TOLERANCE := 0.28
const ARENA := Rect2(0.0, 0.0, 1280.0, 720.0)
const BOUND := 22.0

var game: Node
var velocity := Vector2.ZERO
var alive := true
var invuln := 0.0
var fire_cd := 0.0
var auto_fire := true
var bot := false
var target: Node2D = null
var retarget_cd := 0.0

# —— 强化属性 ——
var speed_scale := 1.0
var fire_interval_scale := 1.0
var extra_bullets := 0
var bullet_damage := 1
var pierce := 0
var bullet_speed_scale := 1.0
var shields := 0
var magnet_range := 150.0
var crit_chance := 0.0
var luck := 0.0

var visuals: Node2D
var trail: CPUParticles2D
var shield_ring: Line2D
var aura: Line2D
var reticle: Node2D
var ship_points := PackedVector2Array()
var ghost_cd := 0.0
var blink_t := 0.0


func setup(g: Node) -> void:
	game = g


func _ready() -> void:
	add_to_group("player")
	collision_layer = 1
	collision_mask = 2
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 11.0
	cs.shape = sh
	add_child(cs)
	area_entered.connect(_on_area_entered)
	_build()
	reticle = ReticleScript.new()
	reticle.z_index = 3
	get_parent().add_child(reticle)
	reticle.hide()


func _build() -> void:
	visuals = Node2D.new()
	add_child(visuals)

	# 暗色底衬：满屏爆光时保证飞船轮廓可读
	var disc := Polygon2D.new()
	var dp := PackedVector2Array()
	for i in 20:
		var da := TAU * float(i) / 20.0
		dp.append(Vector2(cos(da), sin(da)) * 20.0)
	disc.polygon = dp
	disc.color = Color(0.004, 0.010, 0.022, 0.88)
	disc.z_index = -1
	visuals.add_child(disc)

	var pts := PackedVector2Array([
		Vector2(26.0, 0.0), Vector2(10.0, 5.0), Vector2(2.0, 15.0),
		Vector2(-8.0, 18.0), Vector2(-12.0, 8.0), Vector2(-10.0, 3.0),
		Vector2(-10.0, -3.0), Vector2(-12.0, -8.0), Vector2(-8.0, -18.0),
		Vector2(2.0, -15.0), Vector2(10.0, -5.0),
	])
	ship_points = pts
	var line := Line2D.new()
	line.points = pts
	line.closed = true
	line.width = 2.2
	line.default_color = Color(0.45, 1.6, 1.9)
	line.antialiased = true
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	visuals.add_child(line)

	var fill := Polygon2D.new()
	fill.polygon = pts
	fill.color = Color(0.04, 0.35, 0.50, 0.35)
	visuals.add_child(fill)

	var core_line := Line2D.new()
	core_line.points = PackedVector2Array([
		Vector2(10.0, 0.0), Vector2(3.0, 4.5),
		Vector2(-5.0, 0.0), Vector2(3.0, -4.5),
	])
	core_line.closed = true
	core_line.width = 1.4
	core_line.default_color = Color(1.4, 2.6, 3.0, 0.9)
	core_line.antialiased = true
	visuals.add_child(core_line)

	var cockpit := Line2D.new()
	cockpit.points = PackedVector2Array([Vector2(2.0, 0.0), Vector2(16.0, 0.0)])
	cockpit.width = 1.3
	cockpit.default_color = Color(1.8, 2.4, 2.8, 0.9)
	cockpit.antialiased = true
	visuals.add_child(cockpit)

	for side in [-1.0, 1.0]:
		var accent := Line2D.new()
		accent.points = PackedVector2Array([
			Vector2(2.0, 15.0 * side), Vector2(-2.0, 9.0 * side),
		])
		accent.width = 1.2
		accent.default_color = Color(0.5, 1.8, 2.2, 0.8)
		accent.antialiased = true
		visuals.add_child(accent)

		var eng := Polygon2D.new()
		var ep := PackedVector2Array()
		for i in 8:
			var ea := TAU * float(i) / 8.0
			ep.append(Vector2(cos(ea), sin(ea)) * 2.2)
		eng.polygon = ep
		eng.position = Vector2(-9.0, 6.0 * side)
		eng.color = Color(0.6, 1.8, 2.4, 0.9)
		visuals.add_child(eng)

	shield_ring = Line2D.new()
	var sp := PackedVector2Array()
	for i in 40:
		var a := TAU * float(i) / 40.0
		sp.append(Vector2(cos(a), sin(a)) * 28.0)
	shield_ring.points = sp
	shield_ring.closed = true
	shield_ring.width = 1.0
	shield_ring.default_color = Color(0.5, 1.6, 2.8, 0.12)
	shield_ring.visible = false
	visuals.add_child(shield_ring)

	aura = Line2D.new()
	var ap := PackedVector2Array()
	for i in 36:
		var aa := TAU * float(i) / 36.0
		ap.append(Vector2(cos(aa), sin(aa)) * 32.0)
	aura.points = ap
	aura.closed = true
	aura.width = 1.2
	aura.default_color = Color(2.2, 0.9, 0.4, 0.28)
	aura.visible = false
	visuals.add_child(aura)

	trail = CPUParticles2D.new()
	trail.position = Vector2(-10.0, 0.0)
	trail.amount = 40
	trail.lifetime = 0.35
	trail.local_coords = false
	trail.direction = Vector2(-1.0, 0.0)
	trail.spread = 16.0
	trail.initial_velocity_min = 90.0
	trail.initial_velocity_max = 170.0
	trail.scale_amount_min = 0.05
	trail.scale_amount_max = 0.14
	trail.color = Color(0.5, 1.8, 2.4, 0.9)
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0)])
	trail.color_ramp = ramp
	trail.texture = Fx.dot_texture()
	visuals.add_child(trail)

	var core := CPUParticles2D.new()
	core.position = Vector2(-8.0, 0.0)
	core.amount = 10
	core.lifetime = 0.18
	core.local_coords = false
	core.direction = Vector2(-1.0, 0.0)
	core.spread = 8.0
	core.initial_velocity_min = 60.0
	core.initial_velocity_max = 120.0
	core.scale_amount_min = 0.03
	core.scale_amount_max = 0.07
	core.color = Color(1.0, 1.9, 2.3, 1.0)
	core.texture = Fx.dot_texture()
	visuals.add_child(core)


func _physics_process(delta: float) -> void:
	if not alive:
		return

	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.y += 1.0
	dir = dir.normalized()

	# 自动试玩 bot：躲子弹、躲敌人、远离边界
	if bot:
		var move := Vector2.ZERO
		if position.x < 80.0 or position.x > 1200.0 or position.y < 80.0 or position.y > 640.0:
			move += (ARENA.get_center() - position).normalized() * 1.2
		for node in game.enemies:
			if not is_instance_valid(node):
				continue
			var d: Vector2 = position - node.position
			var dist := d.length()
			if dist < 240.0 and dist > 1.0:
				move += d.normalized() * (1.0 - dist / 240.0) * 1.8
		for hz in game.ebullets:
			if not is_instance_valid(hz):
				continue
			var d2: Vector2 = position - hz.position
			var dist2 := d2.length()
			if dist2 < 170.0 and dist2 > 1.0:
				move += d2.normalized() * (1.0 - dist2 / 170.0) * 2.6
		for hz in game.hazards:
			if not is_instance_valid(hz):
				continue
			var d3: Vector2 = position - hz.position
			var dist3 := d3.length()
			if dist3 < 150.0 and dist3 > 1.0:
				move += d3.normalized() * (1.0 - dist3 / 150.0) * 2.2
		if move.length() > 0.01:
			dir = move.normalized()

	var move_mul: float = game.proto_move_mul if game != null else 1.0
	velocity = velocity.move_toward(dir * SPEED * speed_scale * move_mul, ACCEL * delta)
	position += velocity * delta
	position.x = clampf(position.x, ARENA.position.x + BOUND, ARENA.end.x - BOUND)
	position.y = clampf(position.y, ARENA.position.y + BOUND, ARENA.end.y - BOUND)

	_update_target(delta)
	if target != null and is_instance_valid(target):
		reticle.show()
		reticle.position = target.position
		reticle.radius = 26.0
	else:
		reticle.hide()

	var desired := rotation
	if target != null:
		desired = (target.position - position).angle()
	elif velocity.length() > 20.0:
		desired = velocity.angle()
	rotation = lerp_angle(rotation, desired, clampf(TURN_LERP * delta, 0.0, 1.0))

	if velocity.length() > 110.0:
		ghost_cd -= delta
		if ghost_cd <= 0.0:
			ghost_cd = 0.04
			_spawn_ghost()
	else:
		ghost_cd = 0.0

	fire_cd -= delta
	if auto_fire and target != null and fire_cd <= 0.0:
		if absf(angle_difference(rotation, desired)) < AIM_TOLERANCE:
			_shoot()

	# 与敌人重叠判定：直接量敌人列表，比每帧向物理服务器查询 Area2D 重叠便宜
	if invuln <= 0.0 and game != null:
		for e in game.enemies:
			if not is_instance_valid(e):
				continue
			var rr: float = float(e.get("radius")) * 0.85 + 13.0
			if position.distance_squared_to(e.position) < rr * rr:
				game.player_hit()
				break


func _update_target(delta: float) -> void:
	if target != null and (not is_instance_valid(target) or not target.is_inside_tree()):
		target = null
	retarget_cd -= delta
	if retarget_cd > 0.0 and target != null:
		return
	retarget_cd = 0.2
	var best: Node2D = null
	var best_d := INF
	for e in game.enemies:
		if not is_instance_valid(e):
			continue
		var d: float = position.distance_squared_to(e.position)
		if d < best_d:
			best_d = d
			best = e
	target = best


func _process(delta: float) -> void:
	if invuln > 0.0:
		invuln -= delta
		blink_t += delta
		visuals.modulate.a = 0.35 if fmod(blink_t, 0.12) < 0.06 else 1.0
	else:
		visuals.modulate.a = 1.0

	if shields > 0 and shield_ring != null:
		shield_ring.modulate.a = 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.006)
	if aura != null and aura.visible:
		aura.rotation += delta * 1.4


func set_aura(level: float) -> void:
	if aura == null:
		return
	# 倍率光环只在很高倍率时淡淡出现，避免战机身上一直套着多边形
	var k := clampf((level - 6.0) / 3.9, 0.0, 1.0)
	aura.visible = k > 0.01
	aura.modulate.a = 0.10 + 0.18 * k
	aura.scale = Vector2.ONE * (1.0 + 0.18 * k)


func _spawn_ghost() -> void:
	if Fx.flag("--noghost"):
		return
	var g: Node2D = GhostScript.new()
	g.position = position
	g.rotation = rotation
	g.setup(ship_points, Color(0.35, 1.4, 2.0))
	get_parent().add_child(g)


func _shoot() -> void:
	var fire_mul: float = game.proto_fire_mul if game != null else 1.0
	fire_cd = FIRE_INTERVAL * fire_interval_scale / maxf(fire_mul, 0.01)
	var count := 1 + extra_bullets
	for i in count:
		var off := (float(i) - (count - 1) * 0.5) * 0.10
		var d := Vector2.RIGHT.rotated(rotation + off + randf_range(-0.015, 0.015))
		game.spawn_bullet(position + d * 22.0, d)
	var back := Vector2.RIGHT.rotated(rotation)
	velocity -= back * 12.0
	Fx.burst(get_parent(), position + back * 24.0, Color(0.5, 1.4, 1.8), 2, 80.0, 1.5)
	Sfx.play("shoot")


func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("enemy"):
		game.player_hit()


# ---------------------------------------------------------------- 强化

func apply_upgrade(id: String) -> void:
	match id:
		"rapid":
			fire_interval_scale = maxf(0.52, fire_interval_scale * 0.82)
		"multi":
			extra_bullets = mini(extra_bullets + 1, 3)
		"damage":
			bullet_damage = mini(bullet_damage + 1, 4)
		"pierce":
			pierce = mini(pierce + 1, 3)
		"speed":
			speed_scale = minf(1.6, speed_scale * 1.10)
		"shield":
			add_shield()
		"magnet":
			magnet_range = minf(420.0, magnet_range * 1.5)
		"velocity":
			bullet_speed_scale = minf(bullet_speed_scale + 0.2, 1.8)
		"crit":
			crit_chance = minf(crit_chance + 0.12, 0.60)
		"luck":
			luck = minf(luck + 0.25, 0.75)


func add_shield() -> void:
	shields = mini(shields + 1, 3)
	_update_shield()


func consume_shield() -> void:
	shields = maxi(shields - 1, 0)
	invuln = maxf(invuln, 0.9)
	_update_shield()


func _update_shield() -> void:
	if shield_ring != null:
		shield_ring.visible = shields > 0


# ---------------------------------------------------------------- 生死

func respawn() -> void:
	position = ARENA.get_center()
	velocity = Vector2.ZERO
	alive = true
	invuln = 2.0
	blink_t = 0.0
	target = null
	show()
	set_deferred("monitoring", true)


func die() -> void:
	alive = false
	velocity = Vector2.ZERO
	target = null
	if reticle != null:
		reticle.hide()
	hide()
	set_deferred("monitoring", false)
