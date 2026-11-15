extends Area2D

# 每 5 波出现的 BOSS：八边形本体 + 旋转光环 + 三段攻击模式。
# 66% / 33% 血量进入下一阶段：更快、弹更多、召唤小怪。

signal killed(enemy: Node, pos: Vector2, points: int, color: Color)

const Fx := preload("res://scripts/fx.gd")
const SigilScript := preload("res://scripts/sigil.gd")
const AssetGeo := preload("res://scripts/library/asset_geometry.gd")
const ModelArtScript := preload("res://scripts/model_art.gd")
const ARENA := Rect2(0.0, 0.0, 720.0, 1280.0)

var game: Node
var target: Node2D
var level := 1
var max_hp := 160
var hp := 160
var radius := 54.0
# Quiet Neon：本体 violet（阶段只提亮度），核心/危险攻击走 red
var color := Palette.VIOLET
var points := 500
var boss := true
var alive := true

var t := 0.0
var flash := 0.0
var phase := 1
var attack_cd := 1.8
var spiral_t := 0.0
var spiral_cd := 0.0
var spiral_angle := 0.0
var body: Line2D
var body_fill: Polygon2D
var halo: Line2D
var asset_art: Node2D
var asset_line := Color()
var inner_ring: Line2D
var core_dot: Polygon2D
var aura: Line2D
var sigil: Node2D
var _arg_log := false
var _arg_wall := false
var _arg_charge := false
var _arg_field := false
var charge_state := 0
var charge_t := 0.0
var charge_windup := 0.65
var charge_dir := Vector2.DOWN
var charge_rush := 760.0
var wall_state := 0
var wall_t := 0.0
var wall_gap := 4
var field_state := 0
var field_t := 0.0
var field_cd := 4.0
var field_axis := 0


func setup(p: Node2D, g: Node, n: int) -> void:
	target = p
	game = g
	level = n
	max_hp = 160 + 110 * (n - 1)
	hp = max_hp
	points = 500 * n
	radius = 54.0 + 4.0 * float(n - 1)


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_arg_log = "--bosslog" in args
	_arg_wall = "--bosswall" in args
	_arg_charge = "--bosscharge" in args
	_arg_field = "--bossfield" in args
	add_to_group("enemy")
	# V8：与 enemy.gd 同理，Boss 的重叠/碰撞全部在手动循环里做，
	# 不注册到物理服务器（collision_layer 归零后不进 broadphase）。
	collision_layer = 0
	collision_mask = 0
	monitorable = false

	var pts := PackedVector2Array()
	for i in 8:
		var a := TAU * float(i) / 8.0 + PI / 8.0
		pts.append(Vector2(cos(a), sin(a)) * radius)

	# 外层柔光 + 暗色填充：BOSS 本体也有层次，不再只是一圈紫线
	halo = Line2D.new()
	halo.points = pts
	halo.closed = true
	halo.width = 7.0
	halo.default_color = Palette.alpha(color, 0.16)
	halo.antialiased = true
	halo.joint_mode = Line2D.LINE_JOINT_ROUND
	halo.z_index = -1
	add_child(halo)

	body_fill = Polygon2D.new()
	body_fill.polygon = pts
	body_fill.color = Palette.alpha(Palette.scale(color, 0.30), 0.30)
	body_fill.z_index = -1
	add_child(body_fill)

	body = Line2D.new()
	body.points = pts
	body.closed = true
	body.width = 3.2
	body.default_color = color
	body.antialiased = true
	body.joint_mode = Line2D.LINE_JOINT_ROUND
	add_child(body)

	aura = Line2D.new()
	var apts := PackedVector2Array()
	for i in 48:
		var a2 := TAU * float(i) / 48.0
		apts.append(Vector2(cos(a2), sin(a2)) * radius * 1.35)
	aura.points = apts
	aura.closed = true
	aura.width = 1.6
	aura.default_color = Palette.alpha(color, 0.35)
	aura.antialiased = true
	add_child(aura)

	var inner := Line2D.new()
	var ipts := PackedVector2Array()
	for i in 3:
		var a3 := -PI / 2.0 + TAU * float(i) / 3.0
		ipts.append(Vector2(cos(a3), sin(a3)) * radius * 0.45)
	inner.points = ipts
	inner.closed = true
	inner.width = 2.0
	inner.default_color = Palette.RED
	inner.antialiased = true
	add_child(inner)

	# 一圈带缺口的紫色内环：缓慢反向旋转，给本体再补一层深度
	inner_ring = Line2D.new()
	var rpts := PackedVector2Array()
	for i in 41:
		var ra := TAU * 0.84 * float(i) / 40.0
		rpts.append(Vector2(cos(ra), sin(ra)) * radius * 0.72)
	inner_ring.points = rpts
	inner_ring.width = 1.1
	inner_ring.default_color = Palette.alpha(Palette.VIOLET, 0.34)
	inner_ring.antialiased = true
	inner_ring.z_index = 1
	add_child(inner_ring)

	# 白红核心点：BOSS 的唯一 Bright 中心
	core_dot = Polygon2D.new()
	var cpts := PackedVector2Array()
	for i in 10:
		var ca := TAU * float(i) / 10.0
		cpts.append(Vector2(cos(ca), sin(ca)) * 5.5)
	core_dot.polygon = cpts
	core_dot.color = Palette.alpha(Palette.mix(Palette.RED, Palette.WHITE, 0.55), 0.95)
	core_dot.z_index = 2
	add_child(core_dot)

	sigil = SigilScript.new()
	sigil.setup(radius * 1.35, Palette.VIOLET_DIM)
	sigil.z_index = -1
	add_child(sigil)

	_build_asset_art()
	attack_cd = 1.8


func _build_asset_art() -> void:
	# V5: the Blender fortress replaces the code octagon. Energy rings, sigil
	# and red core stay on top as readable telegraphs.
	if Fx.flag("--noassets"):
		return
	if not AssetGeo.has("boss"):
		return
	asset_line = Palette.mix(color, Palette.TEXT, 0.18)
	asset_art = ModelArtScript.new()
	asset_art.setup("boss", radius * 1.02, asset_line, {
		"width": 1.35,
		"glow_width": 1.0,
		"glow_color": Palette.alpha(asset_line, 0.16),
		"fill_color": Color(color.r * 0.76, color.g * 0.76, color.b * 0.76, 0.96),
		"inner_fill": 0.05,
		"lift_lo": 1.32,
		"lift_hi": 0.50,
		"halo_alpha": 0.14,
		"shadow_alpha": 0.34,
		"outer_scale": 1.5,
		"detail_scale": 0.68,
		"glow_pulse": 0.20,
	})
	asset_art.z_index = 0
	add_child(asset_art)
	if body != null:
		body.visible = false
	if body_fill != null:
		body_fill.visible = false
	if halo != null:
		halo.visible = false


func _spin_body(amount: float) -> void:
	body.rotation += amount
	if asset_art != null:
		asset_art.rotation += amount


func _physics_process(delta: float) -> void:
	if not alive:
		return
	t += delta
	if flash > 0.0:
		flash -= delta
		# 只把本体轮廓提亮一档，不再整只 BOSS 刷白
		var fk := clampf(flash / 0.06, 0.0, 1.0)
		if asset_art != null:
			asset_art.set_color(asset_line.lerp(Palette.WHITE, 0.45 * fk))
		else:
			body.default_color = color.lerp(Palette.WHITE, 0.45 * fk)
		if core_dot != null:
			core_dot.scale = Vector2.ONE * (1.0 + 0.25 * fk)
		if flash <= 0.0:
			if asset_art != null:
				asset_art.set_color(asset_line)
			else:
				body.default_color = color
			if core_dot != null:
				core_dot.scale = Vector2.ONE

	if charge_state == 1:
		# 蓄力：原地抖动并锁定方向（阶段 2 的蓄力更短，给玩家的反应窗口更紧）
		charge_t -= delta
		queue_redraw()
		modulate = Palette.WHITE if fmod(t, 0.12) < 0.06 else Color.WHITE
		_spin_body(delta * 4.0)
		if charge_t <= 0.0:
			charge_state = 2
			charge_t = 0.42
			modulate = Color.WHITE
		return
	if phase >= 3:
		field_cd -= delta
		if _arg_field:
			field_cd = minf(field_cd, 0.05)
		if field_state == 1:
			field_t -= delta
			_update_field(delta)
			if field_t <= 0.0:
				field_state = 0
				field_cd = 7.0
				queue_redraw()
		elif field_cd <= 0.0 and charge_state == 0:
			field_axis = randi() % 2
			field_state = 1
			field_t = 4.2
			Sfx.play("laser")
			if _arg_log:
				print("BOSS FIELD axis=%d" % field_axis)
			queue_redraw()

	# 纯碰撞版：弹幕墙已移除（消灭病毒玩法），wall 预警状态保留但永不触发

	if charge_state == 2:
		# 冲锋：高速突进，撞到玩家造成伤害
		charge_t -= delta
		position += charge_dir * charge_rush * delta
		_spin_body(delta * 8.0)
		if Engine.get_physics_frames() % 2 == 0:
			Fx.burst(game, position, Palette.RED_SOFT, 3, 70.0, 2.2)
		if target != null and is_instance_valid(target):
			if position.distance_to(target.position) < radius * 0.9 + 16.0:
				game.player_hit()
		if charge_t <= 0.0 or not ARENA.has_point(position):
			charge_state = 0
		return

	# 阶段 3 的"封锁"身份：场地分割期间本体锚定，只靠弹幕施压
	var field_locked := phase >= 3 and field_state == 1
	if not field_locked:
		var sway := 250.0 if phase < 3 else 130.0
		var hover := Vector2(360.0 + sin(t * 0.45) * sway, 150.0 + sin(t * 0.8) * 45.0)
		position = position.move_toward(hover, 95.0 * delta)

	_spin_body(delta * 0.55)
	aura.rotation -= delta * 1.10
	if inner_ring != null:
		inner_ring.rotation -= delta * 0.85

	# 纯碰撞版 BOSS（消灭病毒玩法）：弹幕攻击（radial/aimed/spiral）全部移除，
	# 只保留三种身体威胁：①冲锋撞击 ②召唤小怪 ③（阶段3）火力增幅场。
	# 攻击选择：冲锋与召唤交替，节奏由 attack_cd 控制。
	attack_cd -= delta
	if attack_cd <= 0.0:
		attack_cd = maxf(1.20, 2.6 - 0.18 * float(phase) - 0.05 * float(level))
		if _arg_charge:
			_start_charge()
		elif phase >= 2 and not field_locked:
			# 阶段 2+：冲锋与召唤交替
			if randf() < 0.55:
				_start_charge()
			else:
				game.spawn_minions_near.call_deferred(position, 2 + phase)
				Fx.ring(game, position, color, radius * 2.0, 0.5, 8, 3.0)
		else:
			# 阶段 1：只会召唤
			game.spawn_minions_near.call_deferred(position, 2)
			Fx.ring(game, position, color, radius * 2.0, 0.5, 8, 3.0)


func _update_field(delta: float) -> void:
	if field_state != 1:
		return
	if target == null or not is_instance_valid(target) or not target.alive:
		return
	var p: Vector2 = target.position
	var hit := false
	if field_axis == 0:
		hit = absf(p.x - 640.0) < 52.0
	else:
		hit = absf(p.y - 375.0) < 52.0
	if hit and target.invuln <= 0.0:
		game.player_hit()


func _draw() -> void:
	# 场地分割预警（阶段 3）：一条穿过场地的"安全线"带，带内会扣血
	if field_state == 1:
		# 场地伤害带：RED_SOFT 低 alpha（唯一会持续扣血的区域）
		var k := clampf(field_t / 4.2, 0.0, 1.0)
		var fill_col := Palette.alpha(Palette.RED_SOFT, 0.10 + 0.22 * (1.0 - k))
		var edge_col := Palette.alpha(Palette.RED_SOFT, 0.18 + 0.26 * (1.0 - k))
		if field_axis == 0:
			draw_rect(Rect2(360.0 - 52.0, -20.0, 104.0, 760.0), fill_col, true)
			draw_line(Vector2(360.0 - 52.0, -20.0), Vector2(360.0 - 52.0, 740.0),
					edge_col, 2.0, true)
			draw_line(Vector2(360.0 + 52.0, -20.0), Vector2(360.0 + 52.0, 740.0),
					edge_col, 2.0, true)
		else:
			draw_rect(Rect2(-20.0, 640.0 - 52.0, 760.0, 104.0), fill_col, true)
			draw_line(Vector2(-20.0, 640.0 - 52.0), Vector2(740.0, 640.0 - 52.0),
					edge_col, 2.0, true)
			draw_line(Vector2(-20.0, 640.0 + 52.0), Vector2(740.0, 640.0 + 52.0),
					edge_col, 2.0, true)
	# 冲锋预警：violet 系的 telegraph，一条指向冲锋方向的粗线 + 终点圆
	if charge_state == 1:
		var k := 1.0 - charge_t / charge_windup
		var d := charge_dir * 640.0
		draw_line(Vector2.ZERO, d, Palette.alpha(Palette.VIOLET, 0.16 + 0.30 * k), 4.0, true)
		draw_circle(d, 10.0 + 6.0 * k, Palette.alpha(Palette.VIOLET, 0.20 + 0.38 * k))
	# 弹幕墙预警：每一列亮一根竖条，缺口处留空
	if wall_state == 1:
		var k2 := 1.0 - wall_t / 0.55
		var col := Palette.alpha(Palette.VIOLET_DIM, 0.14 + 0.32 * k2)
		for i in 9:
			if i == wall_gap or i == wall_gap + 1:
				continue
			var lx := (80.0 + 140.0 * float(i)) - position.x
			draw_rect(Rect2(lx - 5.0, 8.0, 10.0, 70.0 + 70.0 * k2), col, true)


func _start_charge() -> void:
	if target == null or not is_instance_valid(target):
		return
	# 阶段身份：阶段 2 是"追击"，预警更短、冲刺更快；阶段 3 回归常规速度，
	# 把压力交给场地封锁
	if phase == 2:
		charge_windup = 0.50
		charge_rush = 880.0
	else:
		charge_windup = 0.65
		charge_rush = 760.0
	charge_dir = (target.position - position).normalized()
	charge_state = 1
	charge_t = charge_windup
	if _arg_log:
		print("BOSS CHARGE at t=%.1f windup=%.2f" % [t, charge_windup])
	Fx.ring(game, position, color, radius * 1.9, 0.55, 6, 3.4)
	Fx.starburst(game, position, color, 10, radius * 1.6, 0.4)
	Sfx.play("laser")


func _wall() -> void:
	# 先亮 0.55 秒的列预警，再真正生成弹幕墙
	wall_gap = 1 + randi() % 6
	wall_state = 1
	wall_t = 0.55
	if _arg_log:
		print("BOSS WALL WARN gap=%d" % wall_gap)
	Sfx.play("laser")


func _wall_fire() -> void:
	var cols := 9
	for i in cols:
		if i == wall_gap or i == wall_gap + 1:
			continue
		var x := 80.0 + 140.0 * float(i)
		game.spawn_enemy_bullet(Vector2(x, position.y + 30.0),
				Vector2.DOWN.rotated(randf_range(-0.05, 0.05)), 210.0)
	Fx.ring(game, position, Palette.RED_SOFT, radius * 1.6, 0.42, 6, 2.0)
	queue_redraw()


func _shot_speed(base: float) -> float:
	# 阶段身份：阶段 1 弹速更慢（换取更高的弹幕密度），阶段 2/3 恢复原速
	return base * 0.86 if phase == 1 else base


func _radial() -> void:
	var n := 14 + 4 * (phase - 1) + 2 * (level - 1)
	if phase == 1:
		n += 4
	for i in n:
		var a := TAU * float(i) / float(n) + t * 0.7
		game.spawn_enemy_bullet(position, Vector2.RIGHT.rotated(a), _shot_speed(205.0))
	Fx.ring(game, position, Palette.RED_SOFT, radius * 1.5, 0.35, 8, 2.2)


func _aimed() -> void:
	if target == null or not is_instance_valid(target):
		return
	var base := (target.position - position).angle()
	var n := 3 + phase
	if phase == 1:
		n += 1
	for i in n:
		var off := (float(i) - (n - 1) * 0.5) * 0.16
		game.spawn_enemy_bullet(position, Vector2.RIGHT.rotated(base + off),
				_shot_speed(290.0))


func damage(amount: int, from_dir: Vector2 = Vector2.ZERO) -> void:
	if not alive:
		return
	hp -= amount
	flash = 0.05
	if phase == 1 and hp <= max_hp * 0.66:
		_phase_up(2)
	elif phase == 2 and hp <= max_hp * 0.33:
		_phase_up(3)
	if hp <= 0:
		_die()


func outline_points() -> PackedVector2Array:
	# Blender fortress outline for death shatter/debris; code octagon fallback.
	if asset_art != null and asset_art.loops.size() > 0:
		var best: PackedVector2Array = asset_art.loops[0]
		var best_ext := 0.0
		for p in best:
			best_ext = maxf(best_ext, p.length_squared())
		for i in range(1, asset_art.loops.size()):
			var loop: PackedVector2Array = asset_art.loops[i]
			var ext := 0.0
			for p in loop:
				ext = maxf(ext, p.length_squared())
			if ext > best_ext:
				best_ext = ext
				best = loop
		return best
	return body.points


func _phase_up(p: int) -> void:
	phase = p
	Sfx.play("boss_phase")
	# 阶段只在 violet 色相内提亮度（0.78 → 1.30 → 1.40），不引入新色相
	if p == 2:
		color = Palette.scale(Palette.VIOLET, 1.12)
	else:
		color = Palette.scale(Palette.VIOLET, 1.20)
	body.default_color = color
	if asset_art != null:
		asset_line = Palette.mix(color, Palette.TEXT, 0.18)
		asset_art.set_color(asset_line)
	aura.default_color = Palette.alpha(color, 0.65 if p >= 3 else 0.45)
	if halo != null:
		halo.default_color = Palette.alpha(color, 0.18 if p >= 3 else 0.16)
	if body_fill != null:
		body_fill.color = Palette.alpha(Palette.scale(color, 0.30), 0.30)
	if core_dot != null:
		core_dot.color = Palette.alpha(
				Palette.mix(Palette.RED, Palette.WHITE, 0.50 + 0.04 * float(p)), 0.95)
	if sigil != null:
		sigil.set_color(Palette.VIOLET_DIM)
	Fx.ring(game, position, color, radius * 2.0, 0.6, 12, 1.4)
	Fx.explosion(game, position, color, 1.65, {"sides": 10, "smoke": true})
	Fx.shockwave(game, position, 0.030, 0.6, 0.5)
	Fx.glitch(game, 0.55, 0.22)
	Sfx.play("shield")
	game.toast(Loc.t("boss_phase", [p]), color)
	game.spawn_minions_near.call_deferred(position, 2 + p)
	game.add_trauma(0.5)


func _die() -> void:
	alive = false
	killed.emit(self, position, points, color)
	# 白色边缘帧：0.05s 淡出，交给碎片接管
	var shape_pts := outline_points()
	var frame := Line2D.new()
	frame.points = shape_pts
	frame.closed = true
	frame.width = 3.0
	frame.default_color = Palette.alpha(Palette.WHITE, 0.92)
	frame.antialiased = true
	frame.position = position
	frame.rotation = asset_art.rotation if asset_art != null else body.rotation
	frame.z_index = 3
	game.add_child(frame)
	var tw := frame.create_tween()
	tw.tween_property(frame, "modulate:a", 0.0, 0.05)
	tw.tween_callback(frame.queue_free)
	game.spawn_debris(position, shape_pts, color, 1.8)
	queue_free()
