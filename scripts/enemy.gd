extends Area2D
class_name Enemy

# 三种几何敌人：
#   square — 直线逼近，转得欢
#   tri    — 慢速游走 + 周期性冲刺
#   penta  — 慢、厚、会绕圈，价值高

signal killed(enemy: Node, pos: Vector2, points: int, color: Color)

const Fx := preload("res://scripts/fx.gd")
const ARENA := Rect2(0.0, 0.0, 1280.0, 720.0)

var kind := "square"
var target: Node2D
var game: Node
var hp := 3
var speed := 110.0
var radius := 15.0
var color := Color(2.0, 0.35, 1.6)
var points := 10
var velocity := Vector2.ZERO
var t := 0.0
var flash := 0.0
var dash_cd := 1.4
var shot_cd := 1.6
var wave_level := 1
var spin := 0.0
var alive := true
var elite := false
var aura: Line2D
var detail: Node2D
var wake_line: Line2D
var outline: Line2D
var detail_angle := 0.0
var redraw_tick := 0
var wake: PackedVector2Array = []
var wake_t := 0.0
var phase := 0.0
static var lod_cut := 64
static var lod_redraw := 40
var move_pattern := 0        # 0 直冲 1 游走 2 绕圈 3 分裂 4 绕行 5 炮台 6 织网
var keep_dist := 0.0          # >0 时保持距离
var layer_cd := 2.0
var layer_interval := 3.6
var art_off := false
var no_aa := false


func setup(k: String, target_node: Node2D, g: Node, wave_no := 1,
		is_elite := false) -> void:
	kind = k
	target = target_node
	game = g
	elite = is_elite
	wave_level = wave_no
	phase = randf() * TAU
	match kind:
		"square":
			hp = 4
			speed = 132.0
			radius = 15.0
			points = 10
			color = Color(2.0, 0.35, 1.55)
			spin = 1.4
		"tri":
			hp = 3
			speed = 178.0
			radius = 14.0
			points = 15
			color = Color(0.5, 2.2, 0.85)
			spin = 2.2
		"penta":
			hp = 12
			speed = 68.0
			radius = 27.0
			points = 40
			color = Color(2.3, 1.25, 0.3)
			spin = 0.5
		"gunner":
			hp = 5
			speed = 100.0
			radius = 16.0
			points = 25
			color = Color(0.55, 1.15, 2.6)
			spin = 0.8
		"orbiter":
			hp = 5
			speed = 150.0
			radius = 15.0
			points = 20
			color = Color(0.4, 1.9, 1.7)
			spin = 1.6
		"splitter":
			hp = 8
			speed = 105.0
			radius = 21.0
			points = 30
			color = Color(1.75, 0.65, 2.55)
			spin = 0.9
		"layer":
			hp = 6
			speed = 88.0
			radius = 17.0
			points = 22
			color = Color(2.5, 1.5, 0.45)
			spin = 1.1
		"weaver":
			hp = 7
			speed = 120.0
			radius = 16.0
			points = 28
			color = Color(1.3, 2.4, 2.4)
			spin = 1.3

	match kind:
		"square":
			move_pattern = 0
		"tri":
			move_pattern = 1
		"penta":
			move_pattern = 2
		"splitter":
			move_pattern = 3
		"orbiter":
			move_pattern = 4
		"gunner":
			move_pattern = 5
			keep_dist = 250.0
		"layer":
			move_pattern = 4
			keep_dist = 200.0
		"weaver":
			move_pattern = 6
			keep_dist = 0.0

	# —— 随波次成长（指数） ——
	# 30 波之后把指数从 1.15 放缓到 1.10：满配玩家的 DPS 在 20~25 波见顶，
	# 继续按 1.15 增长会让 35 波以后每波拖到 20 秒以上
	var wv := maxi(wave_no - 1, 0)
	# 20 波后开始平滑换挡：玩家主炮在第 20 波封顶，继续按 1.15 增长会让
	# 24 波起清波时间失控（审计：30 波 11.5s、40 波 25.7s）
	var hp_mult := pow(1.15, float(mini(wv, 19))) * pow(1.09, float(maxi(wv - 19, 0)))
	var spd_mult := minf(1.0 + 0.045 * float(maxi(wave_no - 1, 0)), 1.75)
	var size_mult := minf(1.0 + 0.020 * float(maxi(wave_no - 1, 0)), 1.40)
	hp = int(round(float(hp) * hp_mult))
	speed *= spd_mult
	radius *= size_mult
	if elite:
		hp = int(round(float(hp) * 2.6))
		speed *= 0.90
		radius *= 1.30
		points = int(points * 3)
		color = Color(color.r * 1.35, color.g * 1.35, color.b * 1.35, 1.0)

	# 同种敌人色相微差 + 随波次整体偏移
	var scale_c := maxf(color.r, maxf(color.g, color.b))
	var nh := fposmod(color.h + float(wave_no) * 0.035 + randf_range(-0.06, 0.06), 1.0)
	var ns := clampf(color.s * randf_range(0.90, 1.15), 0.0, 1.0)
	var nv := clampf(color.v * randf_range(0.90, 1.10), 0.0, 1.0)
	var c2 := Color.from_hsv(nh, ns, nv)
	var m2 := maxf(c2.r, maxf(c2.g, c2.b))
	if m2 > 0.001 and scale_c > 0.001:
		c2 = Color(c2.r * scale_c / m2, c2.g * scale_c / m2,
				c2.b * scale_c / m2, 1.0)
	color = c2


func _ready() -> void:
	add_to_group("enemy")
	art_off = Fx.flag("--noenemyart")
	no_aa = Fx.flag("--noaa")
	collision_layer = 2
	collision_mask = 0
	monitoring = false

	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = radius * 0.85
	cs.shape = sh
	add_child(cs)

	if art_off:
		return
	var pts := _shape_points()
	var line := Line2D.new()
	outline = line
	line.points = pts
	line.closed = true
	line.width = 1.9
	line.default_color = color
	line.antialiased = not no_aa
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	add_child(line)

	var fill := Polygon2D.new()
	fill.polygon = pts
	fill.color = Color(color.r * 0.20, color.g * 0.20, color.b * 0.20, 0.28)
	add_child(fill)

	wake_line = Line2D.new()
	wake_line.width = 1.6
	wake_line.default_color = Color(color.r, color.g, color.b, 0.12)
	wake_line.antialiased = not no_aa
	wake_line.z_index = -1
	wake_line.top_level = true
	add_child(wake_line)

	_build_details()


	var trail: CPUParticles2D = null
	if elite:
		trail = CPUParticles2D.new()
		trail.amount = 4
		trail.lifetime = 0.30
		trail.local_coords = false
		trail.direction = Vector2(-1.0, 0.0)
		trail.spread = 28.0
		trail.initial_velocity_min = 10.0
		trail.initial_velocity_max = 45.0
		trail.scale_amount_min = 0.02
		trail.scale_amount_max = 0.05
		trail.color = Color(color.r * 0.6, color.g * 0.6, color.b * 0.6, 0.65)
		trail.texture = Fx.dot_texture()
		trail.z_index = -1
		add_child(trail)

	if elite:
		aura = Line2D.new()
		var apts := PackedVector2Array()
		for p2 in pts:
			apts.append(p2 * 1.30)
		aura.points = apts
		aura.closed = true
		aura.width = 1.4
		aura.default_color = Color(color.r, color.g, color.b, 0.55)
		aura.antialiased = true
		aura.z_index = -1
		add_child(aura)

	dash_cd = randf_range(0.6, 1.6)


func _star_points() -> PackedVector2Array:
	var sp := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + TAU * float(i) / 10.0
		var r := radius if i % 2 == 0 else radius * 0.5
		sp.append(Vector2(cos(a), sin(a)) * r)
	return sp


func _add_poly(parent: Node2D, n: int, r: float, off: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in n:
		var a := off + TAU * float(i) / float(n)
		pts.append(Vector2(cos(a), sin(a)) * r)
	var l := Line2D.new()
	l.points = pts
	l.closed = true
	l.width = 1.2
	l.default_color = col
	l.antialiased = true
	parent.add_child(l)


func _add_line(parent: Node2D, a: Vector2, b: Vector2, col: Color) -> void:
	var l := Line2D.new()
	l.points = PackedVector2Array([a, b])
	l.width = 1.2
	l.default_color = col
	l.antialiased = true
	parent.add_child(l)


func _build_details() -> void:
	detail = Node2D.new()
	detail.z_index = 1
	add_child(detail)
	if game != null and game.enemies.size() > lod_cut:
		return

	var col := Color(color.r, color.g, color.b, 0.75)
	match kind:
		"square":
			_add_poly(detail, 4, radius * 0.55, PI * 0.25, col)
			for i in 4:
				var a := PI * 0.25 + TAU * float(i) / 4.0
				_add_line(detail, Vector2(cos(a), sin(a)) * radius * 0.62,
						Vector2(cos(a), sin(a)) * radius * 0.90, col)
		"tri":
			_add_line(detail, Vector2(-radius * 0.2, 0), Vector2(radius * 0.8, 0), col)
			_add_line(detail, Vector2(-radius * 0.15, -radius * 0.25),
					Vector2(radius * 0.45, 0), col)
			_add_line(detail, Vector2(-radius * 0.15, radius * 0.25),
					Vector2(radius * 0.45, 0), col)
		"penta":
			_add_poly(detail, 5, radius * 0.45, -PI * 0.5, col)
		"gunner":
			_add_line(detail, Vector2(0, 0), Vector2(radius * 1.55, 0), col)
			_add_poly(detail, 6, radius * 0.38, 0.0, col)
		"splitter":
			_add_line(detail, Vector2(0, -radius), Vector2(0, radius), col)
			_add_line(detail, Vector2(-radius * 0.72, -radius * 0.72),
					Vector2(radius * 0.72, radius * 0.72), col)
			_add_line(detail, Vector2(-radius * 0.72, radius * 0.72),
					Vector2(radius * 0.72, -radius * 0.72), col)
		"orbiter":
			_add_poly(detail, 5, radius * 0.40, -PI * 0.5, col)
	var core := Polygon2D.new()
	var cp := PackedVector2Array()
	for i in 10:
		cp.append(Vector2(cos(TAU * float(i) / 10.0), sin(TAU * float(i) / 10.0)) * radius * 0.10)
	core.polygon = cp
	core.color = Color(1.8, 1.8, 2.0, 0.9)
	detail.add_child(core)


func _shape_points() -> PackedVector2Array:
	if kind == "tri":
		return PackedVector2Array([
			Vector2(radius, 0.0),
			Vector2(-radius * 0.62, radius * 0.78),
			Vector2(-radius * 0.18, 0.0),
			Vector2(-radius * 0.62, -radius * 0.78),
		])
	if kind == "orbiter":
		return _star_points()
	if kind == "square" or kind == "penta":
		var n := 8 if kind == "square" else 10
		var pts2 := PackedVector2Array()
		for i in n:
			var a := PI * 0.25 + TAU * float(i) / float(n)
			var r := radius if i % 2 == 0 else radius * 0.72
			pts2.append(Vector2(cos(a), sin(a)) * r)
		return pts2
	var n2 := 6
	var off := 0.0
	match kind:
		"gunner":
			n2 = 6
			off = 0.0
		"splitter":
			n2 = 8
			off = -PI / 8.0
	var pts := PackedVector2Array()
	for i in n2:
		var a := off + TAU * float(i) / float(n2)
		pts.append(Vector2(cos(a), sin(a)) * radius)
	return pts


func _physics_process(delta: float) -> void:
	if not alive or target == null or not is_instance_valid(target):
		return

	t += delta
	if flash > 0.0:
		flash -= delta
		var k := clampf(flash / 0.06, 0.0, 1.0)
		var pop := 1.0 + 0.30 * k
		scale = Vector2(pop, pop)
		if outline != null:
			outline.default_color = color.lerp(
					Color(color.r * 2.1, color.g * 2.1, color.b * 2.1), k)
	elif scale != Vector2.ONE:
		scale = Vector2.ONE
		if outline != null:
			outline.default_color = color

	var to := target.position - position
	var dist := maxf(to.length(), 0.001)
	var dir := to / dist

	# 按预计算的行为分支（原来是每帧对字符串做 match，50 只敌人 × 60Hz 的无效开销）
	match move_pattern:
		0:
			var sway := dir.orthogonal() * sin(t * 1.6 + phase) * speed * 0.30
			velocity = velocity.move_toward(dir * speed + sway, 520.0 * delta)
		1:
			var sway2 := dir.orthogonal() * sin(t * 2.1 + phase) * speed * 0.25
			velocity = velocity.move_toward(dir * speed * 0.7 + sway2, 300.0 * delta)
			dash_cd -= delta
			if dash_cd <= 0.0:
				dash_cd = randf_range(0.9, 1.6)
				velocity = dir.rotated(randf_range(-0.35, 0.35)) * 600.0
		2:
			var wobble := dir.rotated(sin(t * 2.2 + phase) * 0.7)
			var psway := dir.orthogonal() * sin(t * 0.9 + phase) * speed * 0.30
			velocity = velocity.move_toward(wobble * speed + psway, 200.0 * delta)
		3:
			var ssway := dir.orthogonal() * sin(t * 1.2 + phase) * speed * 0.35
			velocity = velocity.move_toward(dir * speed + ssway, 380.0 * delta)
		6:
			var sway := dir.orthogonal() * sin(t * 1.3 + phase) * speed * 0.40
			velocity = velocity.move_toward(dir * speed + sway, 420.0 * delta)
			shot_cd -= delta
			if shot_cd <= 0.0 and dist < 560.0:
				shot_cd = maxf(1.6, 3.2 - 0.08 * float(wave_level))
				game.spawn_enemy_bullet(position, dir, 280.0)
		4:
			var want := 190.0 + sin(t * 1.1 + phase) * 70.0
			var oerr := dist - want
			var oradial := dir * clampf(oerr * 2.4, -speed, speed)
			var osign := 1.0 if sin(t * 0.35 + phase) >= 0.0 else -1.0
			velocity = velocity.move_toward(oradial + dir.orthogonal() * speed * osign, 520.0 * delta)
		_:
			var err := dist - keep_dist
			var radial := dir * clampf(err * 2.2, -speed, speed)
			var gsign := 1.0 if sin(t * 0.45 + phase) >= 0.0 else -1.0
			var tangent := dir.orthogonal() * speed * gsign * (0.6 + 0.4 * sin(t * 1.7 + phase))
			velocity = velocity.move_toward(radial + tangent, 460.0 * delta)
			shot_cd -= delta
			if shot_cd <= 0.0 and dist < 620.0:
				shot_cd = maxf(1.3, 2.8 - 0.06 * float(wave_level))
				var aim := dir
				if target is Player:
					var p := target as Player
					var tt := dist / 240.0
					aim = ((p.position + p.velocity * tt * 0.45) - position).normalized()
				game.spawn_enemy_bullet(position, aim, 260.0)

	if kind == "layer":
		layer_cd -= delta
		if layer_cd <= 0.0:
			layer_cd = layer_interval
			if game != null and game.has_method("spawn_hazard"):
				game.call("spawn_hazard", position, color, 5.0)

	# 靠近边界时给一个向内的修正，避免贴墙滞留
	if position.x < 46.0 or position.x > 1234.0 or position.y < 46.0 or position.y > 674.0:
		velocity += (ARENA.get_center() - position).normalized() * 600.0 * delta

	# 限制速度上限，避免累积击退把敌人钉在墙上
	var cap := speed * 2.2 + 60.0
	if velocity.length() > cap:
		velocity = velocity.normalized() * cap

	position += velocity * delta
	rotation += spin * delta
	if aura != null:
		aura.rotation -= (spin + 2.0) * delta
	detail_angle += delta * 0.9

	wake_t -= delta
	if wake_t <= 0.0:
		wake_t = 0.035
		wake.append(position)
		if wake.size() > 4:
			wake.remove_at(0)
		if wake_line != null:
			# top_level：点直接用世界坐标，避免敌人旋转把尾迹甩成碎段
			wake_line.points = wake
	if detail != null:
		detail.rotation = detail_angle

	var m := radius
	var lo := ARENA.position + Vector2(m, m)
	var hi := ARENA.end - Vector2(m, m)
	# 撞墙反弹，避免被击退后贴边卡死
	if position.x < lo.x:
		position.x = lo.x
		velocity.x = absf(velocity.x) * 0.6
	elif position.x > hi.x:
		position.x = hi.x
		velocity.x = -absf(velocity.x) * 0.6
	if position.y < lo.y:
		position.y = lo.y
		velocity.y = absf(velocity.y) * 0.6
	elif position.y > hi.y:
		position.y = hi.y
		velocity.y = -absf(velocity.y) * 0.6


func knockback(v: Vector2) -> void:
	if alive:
		velocity += v


func damage(amount: int, from_dir: Vector2 = Vector2.ZERO) -> void:
	if not alive:
		return
	hp -= amount
	flash = 0.06
	if hp <= 0:
		_die()


func _die() -> void:
	alive = false
	killed.emit(self, position, points, color)
	# 所有敌人死亡都留下自己轮廓的碎片；精英/大型给更强的初速
	game.spawn_debris(position, _shape_points(), color, 1.4 if (elite or kind == "penta") else 0.8)
	if kind == "weaver":
		game.add_grid_ripple(position, 1.2, 0.55)
	queue_free()
