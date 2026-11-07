extends Area2D

# 每 5 波出现的 BOSS：八边形本体 + 旋转光环 + 三段攻击模式。
# 66% / 33% 血量进入下一阶段：更快、弹更多、召唤小怪。

signal killed(enemy: Node, pos: Vector2, points: int, color: Color)

const Fx := preload("res://scripts/fx.gd")
const SigilScript := preload("res://scripts/sigil.gd")
const ARENA := Rect2(0.0, 0.0, 1280.0, 720.0)

var game: Node
var target: Node2D
var level := 1
var max_hp := 160
var hp := 160
var radius := 54.0
var color := Color(2.4, 0.7, 0.45)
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
	collision_layer = 2
	collision_mask = 0

	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = radius * 0.78
	cs.shape = sh
	add_child(cs)

	body = Line2D.new()
	var pts := PackedVector2Array()
	for i in 8:
		var a := TAU * float(i) / 8.0 + PI / 8.0
		pts.append(Vector2(cos(a), sin(a)) * radius)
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
	aura.default_color = Color(color.r, color.g, color.b, 0.6)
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
	inner.default_color = Color(1.7, 1.4, 1.6, 0.9)
	inner.antialiased = true
	add_child(inner)

	sigil = SigilScript.new()
	sigil.setup(radius * 1.35, color)
	sigil.z_index = -1
	add_child(sigil)

	attack_cd = 1.8


func _physics_process(delta: float) -> void:
	if not alive:
		return
	t += delta
	if flash > 0.0:
		flash -= delta
		modulate = Color(2.4, 2.4, 2.4) if flash > 0.0 else Color.WHITE

	if charge_state == 1:
		# 蓄力：原地抖动并锁定方向（阶段 2 的蓄力更短，给玩家的反应窗口更紧）
		charge_t -= delta
		queue_redraw()
		modulate = Color(1.5, 1.5, 1.5) if fmod(t, 0.12) < 0.06 else Color.WHITE
		body.rotation += delta * 4.0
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

	if wall_state == 1:
		wall_t -= delta
		queue_redraw()
		if wall_t <= 0.0:
			wall_state = 0
			_wall_fire()
		return

	if charge_state == 2:
		# 冲锋：高速突进，撞到玩家造成伤害
		charge_t -= delta
		position += charge_dir * charge_rush * delta
		body.rotation += delta * 8.0
		if Engine.get_physics_frames() % 2 == 0:
			Fx.burst(game, position, color, 3, 70.0, 2.2)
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
		var hover := Vector2(640.0 + sin(t * 0.45) * sway, 150.0 + sin(t * 0.8) * 45.0)
		position = position.move_toward(hover, 95.0 * delta)

	body.rotation += delta * 0.55
	aura.rotation -= delta * 1.10

	attack_cd -= delta
	if attack_cd <= 0.0:
		attack_cd = maxf(0.90, 2.1 - 0.18 * float(phase) - 0.05 * float(level))
		var pick := randi() % 5
		if _arg_wall:
			pick = 3
		elif _arg_charge:
			pick = 2
		match pick:
			0:
				_radial()
			1:
				_aimed()
			2:
				# 封锁期间不冲锋，保证"本体停止移动"可读
				if phase >= 2 and not field_locked:
					_start_charge()
				else:
					_radial()
			3:
				if phase >= 2:
					_wall()
				else:
					_aimed()
			_:
				spiral_t = 1.6
				spiral_cd = 0.0

	if spiral_t > 0.0:
		spiral_t -= delta
		spiral_cd -= delta
		if spiral_cd <= 0.0:
			# 阶段 1：弹幕更慢但更密（间隔缩短）
			spiral_cd = 0.075 if phase == 1 else 0.085
			spiral_angle += 0.38
			game.spawn_enemy_bullet(position, Vector2.RIGHT.rotated(spiral_angle),
					_shot_speed(235.0))
			game.spawn_enemy_bullet(position, Vector2.RIGHT.rotated(spiral_angle + PI),
					_shot_speed(235.0))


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
		var k := clampf(field_t / 4.2, 0.0, 1.0)
		var a := 0.16 + 0.34 * (1.0 - k)
		if field_axis == 0:
			draw_rect(Rect2(640.0 - 52.0, -20.0, 104.0, 760.0),
					Color(color.r, color.g, color.b, a), true)
			draw_line(Vector2(640.0 - 52.0, -20.0), Vector2(640.0 - 52.0, 740.0),
					Color(color.r, color.g, color.b, a + 0.25), 2.0, true)
			draw_line(Vector2(640.0 + 52.0, -20.0), Vector2(640.0 + 52.0, 740.0),
					Color(color.r, color.g, color.b, a + 0.25), 2.0, true)
		else:
			draw_rect(Rect2(-20.0, 375.0 - 52.0, 1320.0, 104.0),
					Color(color.r, color.g, color.b, a), true)
			draw_line(Vector2(-20.0, 375.0 - 52.0), Vector2(1300.0, 375.0 - 52.0),
					Color(color.r, color.g, color.b, a + 0.25), 2.0, true)
			draw_line(Vector2(-20.0, 375.0 + 52.0), Vector2(1300.0, 375.0 + 52.0),
					Color(color.r, color.g, color.b, a + 0.25), 2.0, true)
	# 冲锋预警：一条指向冲锋方向的粗线 + 终点圆
	if charge_state == 1:
		var k := 1.0 - charge_t / charge_windup
		var d := charge_dir * 640.0
		draw_line(Vector2.ZERO, d, Color(color.r, color.g, color.b, 0.20 + 0.35 * k), 4.0, true)
		draw_circle(d, 10.0 + 6.0 * k, Color(color.r, color.g, color.b, 0.25 + 0.45 * k))
	# 弹幕墙预警：每一列亮一根竖条，缺口处留空
	if wall_state == 1:
		var k2 := 1.0 - wall_t / 0.55
		for i in 9:
			if i == wall_gap or i == wall_gap + 1:
				continue
			var lx := (80.0 + 140.0 * float(i)) - position.x
			draw_rect(Rect2(lx - 5.0, 8.0, 10.0, 70.0 + 70.0 * k2),
					Color(color.r, color.g, color.b, 0.18 + 0.42 * k2), true)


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
	Fx.ring(game, position, color, radius * 1.6, 0.42, 6, 2.0)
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
	Fx.ring(game, position, color, radius * 1.5, 0.35, 8, 2.2)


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


func _phase_up(p: int) -> void:
	phase = p
	color = Color(2.6, 0.5, 0.4) if p == 2 else Color(2.6, 0.35, 1.6)
	body.default_color = color
	aura.default_color = Color(color.r, color.g, color.b, 0.6)
	if sigil != null:
		sigil.set_color(color)
	Fx.ring(game, position, color, radius * 2.0, 0.6, 12, 1.4)
	Fx.burst(game, position, color, 30, 320.0, 6.0)
	Fx.shockwave(game, position, 0.030, 0.6, 0.5)
	Fx.glitch(game, 0.55, 0.22)
	Sfx.play("shield")
	game.toast("BOSS PHASE %d" % p, color)
	game.spawn_minions_near.call_deferred(position, 2 + p)
	game.add_trauma(0.5)


func _die() -> void:
	alive = false
	killed.emit(self, position, points, color)
	game.spawn_debris(position, body.points, color, 1.8)
	queue_free()
