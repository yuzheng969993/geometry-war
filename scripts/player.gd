extends Area2D
class_name Player

# 极简操作：只用 WASD / 方向键移动。
# 飞船自动锁定最近的敌人、平滑转向、朝向对准后自动开火。
# 成长全部来自肉鸽强化：射速 / 多重弹 / 伤害 / 穿透 / 移速 / 护盾 / 磁力 / 弹速。

const Fx := preload("res://scripts/fx.gd")
const ReticleScript := preload("res://scripts/reticle.gd")
const GhostScript := preload("res://scripts/ghost.gd")
const ModelLib := preload("res://scripts/library/model_library.gd")
const AssetGeo := preload("res://scripts/library/asset_geometry.gd")
const ModelArtScript := preload("res://scripts/model_art.gd")

const SPEED := 430.0
# 操控手感：加速更快、松键后制动更强，并在低速时直接归零。
# 原先统一 3400 的 move_toward 让起停都拖 0.13s，读起来像"飘"。
const ACCEL := 6200.0
const DECEL := 9000.0
const STOP_EPS := 18.0
const FIRE_INTERVAL := 0.10
const TURN_LERP := 14.0
const AIM_TOLERANCE := 0.28
const ARENA := Rect2(0.0, 0.0, 720.0, 1280.0)
const BOUND := 60.0
# —— 冲刺闪避（playtest：高波次弹幕 + 撞击怪把走位空间挤满，"基本没法躲"）——
# Shift 短冲刺：0.16s 的高速位移 + 无敌帧，1.1s 冷却。无敌走独立计时器，
# 与受击/复活的 invuln 分开，避免视觉闪烁逻辑互相打架。
const DASH_SPEED := 1180.0
const DASH_TIME := 0.16
const DASH_CD := 1.10
const DASH_IFRAME := 0.20

var game: Node
var velocity := Vector2.ZERO
var alive := true
var invuln := 0.0
var fire_cd := 0.0
var auto_fire := true
var bot := false
var target: Node2D = null
var retarget_cd := 0.0
var dash_cd := 0.0
var dash_t := 0.0
var dash_dir := Vector2.ZERO
var iframe_t := 0.0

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
# 补给掉落专属：连锁弹跳过几个目标 / 命中时触发闪电的概率。
var chain_hits := 0
var zap_chance := 0.0
# 元素弹（playtest #4）：主炮弹种。normal / lightning / fire / frost。
# 由元素强化卡切换，_shoot 传给 spawn_bullet。
var element := "normal"
# 无限成长卡的伤害乘数（playtest #3）：inf_damage 每次 ×1.05，随无限叠加。
var dmg_bonus := 1.0

var visuals: Node2D
var trail: CPUParticles2D
var shield_root: Node2D
var code_root: Node2D
var asset_art: Node2D
var plume: Sprite2D
var shield_fill: Polygon2D
var shield_layers: Array[Line2D] = []
var shadow: Polygon2D
var flames: Array[Polygon2D] = []
var aura: Line2D
var aura_glow: Sprite2D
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
	reticle.color = Palette.alpha(Palette.CYAN_SOFT, 0.85)
	reticle.z_index = 3
	get_parent().add_child(reticle)
	reticle.hide()


func _build() -> void:
	visuals = Node2D.new()
	add_child(visuals)
	code_root = Node2D.new()
	visuals.add_child(code_root)

	# 底部柔和阴影：屏幕水平、略向下偏移，替代旧的黑色大圆盘
	shadow = Polygon2D.new()
	var spts := PackedVector2Array()
	for i in 16:
		var sa := TAU * float(i) / 16.0
		spts.append(Vector2(cos(sa) * 15.0, sin(sa) * 5.0))
	shadow.polygon = spts
	shadow.color = Palette.alpha(Palette.BG, 0.22)
	shadow.z_index = -2
	add_child(shadow)

	# LIBRARY V1：飞船轮廓与画廊共用 ModelLibrary 的 canonical shape。
	# 只用于速度残影；主视觉由 Blender 线稿接管。
	var pts := ModelLib.shape_points("player_ship", 30.0)
	ship_points = pts

	# 第 1 层：外层柔光（宽、低 alpha），给轮廓一点厚度
	var glow := Line2D.new()
	glow.points = pts
	glow.closed = true
	glow.width = 4.6
	glow.default_color = Palette.alpha(Palette.CYAN, 0.22)
	glow.antialiased = true
	glow.joint_mode = Line2D.LINE_JOINT_ROUND
	glow.z_index = -1
	code_root.add_child(glow)

	# 第 2 层：主轮廓
	var line := Line2D.new()
	line.points = pts
	line.closed = true
	line.width = 2.1
	line.default_color = Palette.CYAN
	line.antialiased = true
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	code_root.add_child(line)

	var fill := Polygon2D.new()
	fill.polygon = pts
	fill.color = Palette.alpha(Palette.CYAN_FAINT, 0.34)
	fill.z_index = -1
	code_root.add_child(fill)

	# 第 3 层：白青内芯，最亮的一条线
	var core_line := Line2D.new()
	core_line.points = PackedVector2Array([
		Vector2(10.0, 0.0), Vector2(3.0, 4.5),
		Vector2(-5.0, 0.0), Vector2(3.0, -4.5),
	])
	core_line.closed = true
	core_line.width = 1.2
	core_line.default_color = Palette.alpha(
			Palette.mix(Palette.BULLET, Palette.WHITE, 0.50), 0.95)
	core_line.antialiased = true
	code_root.add_child(core_line)

	var cockpit := Line2D.new()
	cockpit.points = PackedVector2Array([Vector2(2.0, 0.0), Vector2(16.0, 0.0)])
	cockpit.width = 1.3
	cockpit.default_color = Palette.alpha(Palette.CYAN_SOFT, 0.90)
	cockpit.antialiased = true
	code_root.add_child(cockpit)

	_build_asset_art()
	for side in [-1.0, 1.0]:
		var accent := Line2D.new()
		accent.points = PackedVector2Array([
			Vector2(2.0, 15.0 * side), Vector2(-2.0, 9.0 * side),
		])
		accent.width = 1.2
		accent.default_color = Palette.alpha(Palette.CYAN_SOFT, 0.80)
		accent.antialiased = true
		code_root.add_child(accent)

		# 引擎喷口：两个青白锥形尾焰，只沿 x 缩放，长度随速度变化
		var flame := Polygon2D.new()
		var flame_col := Palette.alpha(
				Palette.mix(Palette.BULLET, Palette.WHITE, 0.50), 0.95)
		flame.polygon = PackedVector2Array([
			Vector2(0.0, -2.2), Vector2(-9.0, 0.0), Vector2(0.0, 2.2),
		])
		flame.vertex_colors = PackedColorArray([
			flame_col, Palette.alpha(Palette.CYAN_SOFT, 0.0), flame_col,
		])
		flame.position = Vector2(-10.0, 6.0 * side)
		flame.z_index = -1
		visuals.add_child(flame)
		flames.append(flame)

	# 护盾：极低 alpha 填充 + 三层带缺口的细环，旋转/呼吸由 _process 驱动
	shield_root = Node2D.new()
	shield_root.visible = false
	visuals.add_child(shield_root)

	shield_fill = Polygon2D.new()
	var fp := PackedVector2Array()
	for i in 40:
		var fa := TAU * float(i) / 40.0
		fp.append(Vector2(cos(fa), sin(fa)) * 27.5)
	shield_fill.polygon = fp
	shield_fill.color = Palette.alpha(Palette.CYAN_FAINT, 0.07)
	shield_root.add_child(shield_fill)

	for i in 3:
		var ring := Line2D.new()
		var rpts := PackedVector2Array()
		var rr := 28.0 + 3.0 * float(i)
		var steps := 36
		for j in steps + 1:
			var ra := TAU * 0.86 * float(j) / float(steps)
			rpts.append(Vector2(cos(ra), sin(ra)) * rr)
		ring.points = rpts
		ring.width = 1.15 - 0.15 * float(i)
		ring.default_color = Palette.alpha(Palette.CYAN, 0.55 - 0.12 * float(i))
		ring.antialiased = true
		ring.rotation = float(i) * 1.4
		shield_root.add_child(ring)
		shield_layers.append(ring)

	# VISUAL V9：等离子光环改为发光能量圈（glow 拉伸成环带 + ADD 混合），
	# 不再是 1.2px 的虚线圈。aura_glow 随倍率呼吸，比线框更有"能量场"感。
	aura = Line2D.new()
	var ap := PackedVector2Array()
	for i in 36:
		var aa := TAU * float(i) / 36.0
		ap.append(Vector2(cos(aa), sin(aa)) * 32.0)
	aura.points = ap
	aura.closed = true
	aura.width = 2.4
	aura.default_color = Palette.alpha(Palette.AMBER_SOFT, 0.30)
	aura.visible = false
	visuals.add_child(aura)
	aura_glow = Sprite2D.new()
	aura_glow.texture = Fx.glow_texture()
	var agm := CanvasItemMaterial.new()
	agm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	aura_glow.material = agm
	aura_glow.modulate = Palette.alpha(Palette.AMBER_SOFT, 0.0)
	aura_glow.scale = Vector2(3.4, 3.4)
	aura_glow.z_index = -1
	aura_glow.visible = false
	visuals.add_child(aura_glow)

	# 短促的推进尾迹：粒子数比旧版略降，避免和喷口火焰叠成噪声
	trail = CPUParticles2D.new()
	trail.position = Vector2(-11.0, 0.0)
	trail.amount = 32
	trail.lifetime = 0.30
	trail.local_coords = false
	trail.direction = Vector2(-1.0, 0.0)
	trail.spread = 20.0
	trail.initial_velocity_min = 80.0
	trail.initial_velocity_max = 150.0
	trail.scale_amount_min = 0.05
	trail.scale_amount_max = 0.13
	trail.color = Palette.alpha(Palette.CYAN_SOFT, 0.85)
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0)])
	trail.color_ramp = ramp
	trail.texture = Fx.dot_texture()
	visuals.add_child(trail)

	# 引擎冷光：一张加色软光斑，随速度拉长/增亮；比再加一层多边形火焰更柔。
	plume = Sprite2D.new()
	plume.texture = Fx.glow_texture()
	var pmat := CanvasItemMaterial.new()
	pmat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	plume.material = pmat
	plume.position = Vector2(-16.0, 0.0)
	plume.scale = Vector2(0.55, 0.22)
	plume.modulate = Color(Palette.CYAN_SOFT.r, Palette.CYAN_SOFT.g,
			Palette.CYAN_SOFT.b, 0.16)
	plume.z_index = -1
	visuals.add_child(plume)


func _build_asset_art() -> void:
	if Fx.flag("--noassets"):
		return
	if not AssetGeo.has("player_ship"):
		return
	asset_art = ModelArtScript.new()
	# 40px radius keeps the Blender line work readable at gameplay scale; a
	# dark hull fill stops the 20 detail loops from merging into a cyan blob.
	asset_art.setup("player_ship", 40.0, Palette.CYAN, {
		"width": 1.05,
		"glow_width": 0.75,
		"glow_color": Palette.alpha(Palette.CYAN, 0.14),
		"fill_color": Palette.alpha(
				Palette.mix(Palette.BG, Palette.CYAN_FAINT, 1.0), 0.96),
		"inner_fill": 0.0,
		"lift_lo": 1.52,
		"lift_hi": 0.70,
		"halo_alpha": 0.15,
		"shadow_alpha": 0.34,
		"outer_scale": 1.5,
		"detail_scale": 0.65,
	})
	asset_art.z_index = -1
	visuals.add_child(asset_art)
	if code_root != null:
		code_root.visible = false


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
		if position.x < 60.0 or position.x > 660.0 or position.y < 80.0 or position.y > 1200.0:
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

	# —— 冲刺闪避 ——
	dash_cd = maxf(dash_cd - delta, 0.0)
	if dash_t > 0.0:
		# 冲刺中：锁定 dash 方向高速位移，忽略常规加速曲线。
		dash_t -= delta
		velocity = dash_dir * DASH_SPEED
	elif Input.is_key_pressed(KEY_SHIFT) and dash_cd <= 0.0 and alive:
		# 冲刺方向优先用当前输入；完全静止时朝机头方向。
		dash_dir = dir if dir != Vector2.ZERO else Vector2.RIGHT.rotated(rotation)
		dash_t = DASH_TIME
		dash_cd = DASH_CD
		iframe_t = DASH_IFRAME
		if game != null:
			game.player_dash_cue(position, dash_dir)

	var target_vel := dir * SPEED * speed_scale * move_mul
	var rate := ACCEL if dir != Vector2.ZERO else DECEL
	velocity = velocity.move_toward(target_vel, rate * delta)
	if dir == Vector2.ZERO and velocity.length() < STOP_EPS:
		velocity = Vector2.ZERO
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
	if invuln <= 0.0 and iframe_t <= 0.0 and game != null:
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
	if iframe_t > 0.0:
		iframe_t -= delta
	if invuln > 0.0:
		invuln -= delta
		blink_t += delta
		visuals.modulate.a = 0.35 if fmod(blink_t, 0.12) < 0.06 else 1.0
	elif dash_t > 0.0:
		# 冲刺残影更密：把 ghost 间隔临时压到 0.02s
		visuals.modulate.a = 1.0
	else:
		visuals.modulate.a = 1.0

	var now := Time.get_ticks_msec() * 0.001
	var speed_cap := SPEED * maxf(speed_scale, 0.1)
	var speed_k := clampf(velocity.length() / speed_cap, 0.0, 1.0)

	# 横向速度 -> ±0.18rad 视觉倾斜；只转 visuals，碰撞体不受影响
	var bank := clampf(velocity.x / speed_cap, -1.0, 1.0) * 0.18
	visuals.rotation = lerp_angle(visuals.rotation, bank, clampf(12.0 * delta, 0.0, 1.0))
	# 移动时轻微呼吸；静止时几乎不动
	var pulse := 1.0 + 0.018 * speed_k * sin(now * 9.0)
	visuals.scale = Vector2(pulse, pulse)
	for flame in flames:
		flame.scale = Vector2(0.55 + 1.05 * speed_k, 1.0)
	if plume != null:
		plume.scale = Vector2(0.55 + 0.55 * speed_k, 0.22 + 0.14 * speed_k)
		plume.modulate.a = 0.16 + 0.28 * speed_k

	# 阴影保持屏幕水平并落在机身下方
	if shadow != null:
		shadow.position = Vector2(0.0, 12.0).rotated(-rotation)
		shadow.rotation = -rotation

	if shields > 0 and shield_root != null:
		shield_root.modulate.a = 0.78 + 0.22 * sin(now * 2.3)
		shield_root.scale = Vector2.ONE * (1.0 + 0.02 * sin(now * 2.3))
		for i in shield_layers.size():
			var spin_dir := 1.0 if i % 2 == 0 else -1.0
			shield_layers[i].rotation += delta * (0.55 + 0.30 * float(i)) * spin_dir
	if aura != null and aura.visible:
		aura.rotation += delta * 1.4


func set_aura(level: float) -> void:
	if aura == null:
		return
	# 倍率光环只在很高倍率时淡淡出现，避免战机身上一直套着多边形
	var k := clampf((level - 6.0) / 3.9, 0.0, 1.0)
	aura.visible = k > 0.01
	aura.modulate.a = 0.12 + 0.20 * k
	aura.scale = Vector2.ONE * (1.0 + 0.18 * k)
	if aura_glow != null:
		aura_glow.visible = k > 0.01
		var gp := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
		aura_glow.modulate.a = (0.10 + 0.20 * k) * (0.8 + 0.2 * gp)
		aura_glow.scale = Vector2(3.4, 3.4) * (1.0 + 0.15 * k + 0.05 * gp)


func _spawn_ghost() -> void:
	if Fx.flag("--noghost"):
		return
	var g: Node2D = GhostScript.new()
	g.position = position
	g.rotation = rotation
	g.setup(ship_points, Palette.CYAN_SOFT)
	get_parent().add_child(g)


func _shoot() -> void:
	var fire_mul: float = game.proto_fire_mul if game != null else 1.0
	fire_cd = FIRE_INTERVAL * fire_interval_scale / maxf(fire_mul, 0.01)
	var count := 1 + extra_bullets
	for i in count:
		var off := (float(i) - (count - 1) * 0.5) * 0.10
		var d := Vector2.RIGHT.rotated(rotation + off + randf_range(-0.015, 0.015))
		game.spawn_bullet(position + d * 34.0, d, -1, -1, false, element)
	var back := Vector2.RIGHT.rotated(rotation)
	velocity -= back * 12.0
	Fx.muzzle(get_parent(), position + back * 38.0, back,
			Palette.mix(Palette.CYAN_SOFT, Palette.WHITE, 0.35), 0.85)
	Sfx.play("shoot")


func _on_area_entered(area: Area2D) -> void:
	# V8：敌人与 Boss 不再各自持有一个 Area2D（几十只 × 每帧广播很贵）。
	# 玩家与机体的重叠已经由上面的直接距离循环处理，这里不会再有"enemy"组员，
	# 保留函数是为了 pickup（collision_layer 8）的既有信号接线不受影响。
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
		# —— 元素弹（playtest #4）：切换主炮弹种 ——
		"ammo_lightning":
			element = "lightning"
		"ammo_fire":
			element = "fire"
		"ammo_frost":
			element = "frost"
		# —— 无限成长卡（playtest #3） ——
		"inf_fire":
			fire_interval_scale = maxf(0.35, fire_interval_scale * 0.95)
		"inf_damage":
			dmg_bonus *= 1.05
		"inf_speed":
			speed_scale = minf(2.2, speed_scale + 0.04)
		"inf_crit":
			crit_chance = minf(0.85, crit_chance + 0.03)


func add_shield() -> void:
	shields = mini(shields + 1, 3)
	_update_shield()


func consume_shield() -> void:
	shields = maxi(shields - 1, 0)
	invuln = maxf(invuln, 0.9)
	_update_shield()


func _update_shield() -> void:
	if shield_root == null:
		return
	shield_root.visible = shields > 0
	shield_fill.visible = shields > 0
	for i in shield_layers.size():
		shield_layers[i].visible = i < shields


# ---------------------------------------------------------------- 生死

func dash_ready() -> bool:
	return dash_cd <= 0.0


func dash_cooldown() -> float:
	return dash_cd / DASH_CD


func respawn() -> void:
	position = Vector2(ARENA.get_center().x, ARENA.end.y - 180.0)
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
