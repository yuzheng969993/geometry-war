extends Area2D
class_name Enemy

# 几何敌人：
#   square — 直线逼近，转得欢
#   tri    — 慢速游走 + 周期性冲刺
#   penta  — 慢、厚、会绕圈，价值高
#   shielder — 慢速高血，旋转护盾弧正面减伤 50%
#   bomber   — 靠近玩家后闪烁 0.8s，自爆造成范围伤害

signal killed(enemy: Node, pos: Vector2, points: int, color: Color)

const Fx := preload("res://scripts/fx.gd")
const ARENA := Rect2(0.0, 0.0, 1280.0, 720.0)

# —— 热路径常量（避免每帧构造 Color / 魔法数） ——
const WAKE_INTERVAL := 0.06    # 尾迹采样间隔（原 0.035，视觉差异可忽略）
const WAKE_MAX := 4            # 尾迹最多保留的采样点数
const SHIELD_FLASH_COLOR := Color(2.4, 2.4, 2.4)
const BOMBER_FLASH_COLOR := Color(2.6, 1.1, 0.7)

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
var affix := ""                # 精英词缀：armored / swift / volatile
var affix_cd_mult := 1.0       # swift：冲刺/射击冷却倍率
var affix_accum := 0.0         # armored：25% 减伤的小数余量
var armor_ring: Line2D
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

# —— 热路径预计算（setup/_ready 一次性写入，避免每帧字符串比较与重复构造） ——
var is_shielder := false
var is_bomber := false
var is_layer := false
var is_weaver := false
var is_splitter := false
var is_penta := false
var is_armored := false
var is_swift := false
var is_volatile := false
var flash_color := Color.WHITE
var speed_cap := 0.0
var speed_cap_sq := 0.0

# —— 波次行为差异 ——
var dash_gap_min := 0.9        # tri 冲刺间隔（第 20 波后缩短）
var dash_gap_max := 1.6
var dash_speed := 600.0
var shot_speed := 260.0        # gunner 子弹速度（随波次提升）

# —— shielder 护盾 ——
const SHIELD_HALF := 1.0       # 护盾弧半角（弧度，全弧 ≈115°）
var shield_angle := 0.0        # 世界空间朝向
var shield_spin := 1.1         # 旋转角速度 rad/s（每只方向随机）
var shield_flash := 0.0
var shield_accum := 0.0        # 被减伤的小数余量，保证长期恰好 50%
var shield_line: Line2D
var shield_glow: Line2D

# —— bomber 自爆 ——
const FUSE_TIME := 0.8
const FUSE_TRIGGER := 120.0
var fuse := -1.0               # <0 未点燃
var blast_radius := 150.0
var fuse_ring: Line2D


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
		"shielder":
			hp = 15
			speed = 55.0
			radius = 20.0
			points = 42
			color = Color(1.65, 2.45, 1.35)
			spin = 0.35
		"bomber":
			hp = 5
			speed = 112.0
			radius = 15.0
			points = 18
			color = Color(2.6, 0.6, 0.22)
			spin = 2.6

	match kind:
		"square":
			move_pattern = 0
		"tri":
			move_pattern = 1
			# 第 20 波后的"chirp"：冲刺间隔缩短、冲刺更快
			if wave_no >= 20:
				dash_gap_min = 0.5
				dash_gap_max = 0.9
				dash_speed = 700.0
		"penta":
			move_pattern = 2
		"splitter":
			move_pattern = 3
		"orbiter":
			move_pattern = 4
		"gunner":
			move_pattern = 5
			# 波次越晚越保持距离，但射速略降、弹速提升（对应"火力压制"）
			keep_dist = 250.0 + clampf(4.0 * float(maxi(wave_no - 1, 0)), 0.0, 70.0)
			shot_speed = 260.0 + minf(5.0 * float(wave_no), 140.0)
		"layer":
			move_pattern = 4
			keep_dist = 200.0
		"weaver":
			move_pattern = 6
			keep_dist = 0.0
		"shielder":
			move_pattern = 0
			# 护盾旋转方向随机；波次越高转得略快
			shield_angle = randf() * TAU
			shield_spin = (1.05 + minf(0.025 * float(wave_no), 0.5)) \
					* (-1.0 if randf() < 0.5 else 1.0)
		"bomber":
			move_pattern = 0
			# 自爆半径随波次缓慢增长，10 波内固定 150
			blast_radius = 150.0 + minf(2.0 * float(maxi(wave_no - 10, 0)), 40.0)

	# 把每帧要用的 kind 判定预计算成 bool（game 仍读 kind 字段，保持兼容）
	is_shielder = kind == "shielder"
	is_bomber = kind == "bomber"
	is_layer = kind == "layer"
	is_weaver = kind == "weaver"
	is_splitter = kind == "splitter"
	is_penta = kind == "penta"

	# —— 随波次成长（指数） ——
	# 30 波之后把指数从 1.15 放缓到 1.10：满配玩家的 DPS 在 20~25 波见顶，
	# 继续按 1.15 增长会让 35 波以后每波拖到 20 秒以上
	var wv := maxi(wave_no - 1, 0)
	# 20 波后开始平滑换挡：玩家主炮在第 20 波封顶，继续按 1.15 增长会让
	# 24 波起清波时间失控（审计：30 波 11.5s、40 波 25.7s）
	var hp_mult := pow(1.15, float(mini(wv, 19)))
	hp_mult *= pow(1.09, float(clampi(wv - 19, 0, 10)))    # 20~30 波
	hp_mult *= pow(1.06, float(maxi(wv - 29, 0)))          # 31 波起再放缓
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
		blast_radius *= 1.15
		color = Color(color.r * 1.35, color.g * 1.35, color.b * 1.35, 1.0)
		# —— 精英词缀：每只精英随机 1 种，塑造明确的威胁类型 ——
		affix = _roll_affix()
		is_armored = affix == "armored"
		is_swift = affix == "swift"
		is_volatile = affix == "volatile"
		match affix:
			"armored":
				# 更慢更硬：额外 25% 减伤，分数 +20%
				speed *= 0.85
				points = int(round(float(points) * 1.20))
			"swift":
				# 更快更脆：速度 +35%，冲刺/射击冷却 -25%，HP -20%，分数 +10%
				speed *= 1.35
				hp = int(round(float(hp) * 0.80))
				affix_cd_mult = 0.75
				points = int(round(float(points) * 1.10))
			"volatile":
				# 死亡时八方向弹幕 + 六边爆裂环，分数 +25%
				points = int(round(float(points) * 1.25))
		shot_cd *= affix_cd_mult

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
	# 受击白闪目标色在颜色最终确定后算一次，每帧只做 color.lerp(flash_color, k)
	flash_color = Color(color.r * 2.1, color.g * 2.1, color.b * 2.1)


func _ready() -> void:
	add_to_group("enemy")
	art_off = Fx.flag("--noenemyart")
	no_aa = Fx.flag("--noaa")
	collision_layer = 2
	collision_mask = 0
	monitoring = false

	# speed 可能在 setup 之后被 game 调整（proto_speed_mul），所以入树时再缓存上限
	speed_cap = speed * 2.2 + 60.0
	speed_cap_sq = speed_cap * speed_cap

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
	if is_shielder:
		_build_shield()
	elif is_bomber:
		_build_fuse_ring()
	_build_affix_visuals()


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

	dash_cd = randf_range(dash_gap_min, dash_gap_max) * affix_cd_mult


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
		"shielder":
			# 内层"面甲"：两道斜线汇聚到正面尖端
			_add_line(detail, Vector2(-radius * 0.40, -radius * 0.52),
					Vector2(radius * 0.22, 0.0), col)
			_add_line(detail, Vector2(-radius * 0.40, radius * 0.52),
					Vector2(radius * 0.22, 0.0), col)
			_add_line(detail, Vector2(-radius * 0.14, -radius * 0.42),
					Vector2(-radius * 0.14, radius * 0.42), col)
		"bomber":
			# 引信十字 + 内圈，像一颗会走路的雷
			_add_poly(detail, 6, radius * 0.38, 0.0, col)
			_add_line(detail, Vector2(-radius * 0.72, 0.0),
					Vector2(radius * 0.72, 0.0), col)
			_add_line(detail, Vector2(0.0, -radius * 0.72),
					Vector2(0.0, radius * 0.72), col)
	var core := Polygon2D.new()
	var cp := PackedVector2Array()
	for i in 10:
		cp.append(Vector2(cos(TAU * float(i) / 10.0), sin(TAU * float(i) / 10.0)) * radius * 0.10)
	core.polygon = cp
	core.color = Color(1.8, 1.8, 2.0, 0.9)
	detail.add_child(core)


func _build_shield() -> void:
	# 护盾弧：一段约 115° 的亮弧 + 更宽的低透明度辉光。
	# 弧的点固定在本地 -SHIELD_HALF..+SHIELD_HALF，靠 rotation 补偿实现世界空间朝向。
	var arc := PackedVector2Array()
	var r := radius * 1.55
	var steps := 16
	for i in steps + 1:
		var a := -SHIELD_HALF + (2.0 * SHIELD_HALF) * float(i) / float(steps)
		arc.append(Vector2(cos(a), sin(a)) * r)

	shield_glow = Line2D.new()
	shield_glow.points = arc
	shield_glow.width = 7.0
	shield_glow.default_color = Color(color.r, color.g, color.b, 0.16)
	shield_glow.antialiased = not no_aa
	shield_glow.z_index = 1
	add_child(shield_glow)

	shield_line = Line2D.new()
	shield_line.points = arc
	shield_line.width = 3.0
	shield_line.default_color = Color(color.r * 1.25, color.g * 1.25,
			color.b * 1.25, 0.95)
	shield_line.antialiased = not no_aa
	shield_line.joint_mode = Line2D.LINE_JOINT_ROUND
	shield_line.z_index = 2
	add_child(shield_line)


func _build_fuse_ring() -> void:
	# 自爆范围预警圈：点燃后从 35% 半径扩张到完整爆炸半径。
	var pts := PackedVector2Array()
	var steps := 44
	for i in steps:
		var a := TAU * float(i) / float(steps)
		pts.append(Vector2(cos(a), sin(a)) * blast_radius)
	fuse_ring = Line2D.new()
	fuse_ring.points = pts
	fuse_ring.closed = true
	fuse_ring.width = 2.6
	fuse_ring.default_color = Color(color.r * 1.35, color.g * 0.85, color.b * 0.55, 0.9)
	fuse_ring.antialiased = not no_aa
	fuse_ring.z_index = -1
	fuse_ring.visible = false
	add_child(fuse_ring)


func _roll_affix() -> String:
	# 仅精英调用；ELITE HUNT 协议期间精英必带爆裂词缀（协议 × 词缀联动）
	if game != null and bool(game.get("proto_affix_volatile")):
		if "--affixlog" in OS.get_cmdline_user_args():
			print("AFFIX volatile (ELITE HUNT)")
		return "volatile"
	var roll := randf()
	if roll < 0.34:
		return "armored"
	if roll < 0.67:
		return "swift"
	return "volatile"


func _build_affix_visuals() -> void:
	if not elite:
		return
	if is_armored:
		# 一次性创建的六边形护甲环（半径 1.18×，暗金属色），无逐帧开销
		var hex := PackedVector2Array()
		for i in 6:
			var a := TAU * float(i) / 6.0
			hex.append(Vector2(cos(a), sin(a)) * radius * 1.18)
		armor_ring = Line2D.new()
		armor_ring.points = hex
		armor_ring.closed = true
		armor_ring.width = 2.2
		armor_ring.default_color = Color(0.62, 0.68, 0.78, 0.88)
		armor_ring.antialiased = not no_aa
		armor_ring.joint_mode = Line2D.LINE_JOINT_ROUND
		armor_ring.z_index = 1
		add_child(armor_ring)
	elif is_swift and wake_line != null:
		# 复用 wake_line：只提亮颜色并加宽，不再挂第二条尾迹
		wake_line.width *= 1.4
		wake_line.default_color = Color(color.r * 1.6, color.g * 1.6,
				color.b * 1.6, 0.30)


func _affix_death(pos: Vector2) -> void:
	if not elite or not is_volatile or game == null:
		return
	# 八方向弹幕 + 六边爆裂环；只在死亡瞬间执行一次
	for i in 8:
		var a := TAU * float(i) / 8.0
		game.spawn_enemy_bullet(pos, Vector2.RIGHT.rotated(a), 200.0)
	Fx.ring(game, pos, color, radius * 3.0, 0.45, 6, 2.5)


func _shape_points() -> PackedVector2Array:
	if kind == "tri":
		return PackedVector2Array([
			Vector2(radius, 0.0),
			Vector2(-radius * 0.62, radius * 0.78),
			Vector2(-radius * 0.18, 0.0),
			Vector2(-radius * 0.62, -radius * 0.78),
		])
	if kind == "shielder":
		# 扁平六边形重甲：正面是一条平边，方向性只由外圈护盾弧提供
		return PackedVector2Array([
			Vector2(radius * 0.92, radius * 0.50),
			Vector2(0.0, radius * 0.92),
			Vector2(-radius * 0.92, radius * 0.55),
			Vector2(-radius * 0.92, -radius * 0.55),
			Vector2(0.0, -radius * 0.92),
			Vector2(radius * 0.92, -radius * 0.50),
		])
	if kind == "bomber":
		# 八尖雷：正反半径交替
		var bp := PackedVector2Array()
		for i in 8:
			var ba := TAU * float(i) / 8.0
			var br := radius if i % 2 == 0 else radius * 0.58
			bp.append(Vector2(cos(ba), sin(ba)) * br)
		return bp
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

	# 动态属性访问收敛到局部变量，每帧少几次成员查找
	var g := game

	t += delta
	if is_shielder:
		shield_angle = fposmod(shield_angle + shield_spin * delta, TAU)
		if shield_flash > 0.0:
			shield_flash -= delta
	if flash > 0.0:
		flash -= delta
		var k := clampf(flash / 0.06, 0.0, 1.0)
		var pop := 1.0 + 0.30 * k
		scale = Vector2(pop, pop)
		if outline != null:
			# flash_color 已在 setup 预计算，这里只做一次 lerp
			outline.default_color = color.lerp(flash_color, k)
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
			var spd0 := speed
			if is_bomber and fuse >= 0.0:
				spd0 *= 0.55
			var sway := dir.orthogonal() * sin(t * 1.6 + phase) * spd0 * 0.30
			velocity = velocity.move_toward(dir * spd0 + sway, 520.0 * delta)
		1:
			var sway2 := dir.orthogonal() * sin(t * 2.1 + phase) * speed * 0.25
			velocity = velocity.move_toward(dir * speed * 0.7 + sway2, 300.0 * delta)
			dash_cd -= delta
			if dash_cd <= 0.0:
				dash_cd = randf_range(dash_gap_min, dash_gap_max) * affix_cd_mult
				velocity = dir.rotated(randf_range(-0.35, 0.35)) * dash_speed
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
				shot_cd = maxf(1.6, 3.2 - 0.08 * float(wave_level)) * affix_cd_mult
				g.spawn_enemy_bullet(position, dir, 280.0)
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
				# 射速略降（相比旧曲线），但更远的保持距离 + 更快的弹速
				shot_cd = maxf(1.45, 2.9 - 0.045 * float(wave_level)) * affix_cd_mult
				var aim := dir
				if target is Player:
					var p := target as Player
					var tt := dist / shot_speed
					aim = ((p.position + p.velocity * tt * 0.45) - position).normalized()
				g.spawn_enemy_bullet(position, aim, shot_speed)

	if is_layer:
		layer_cd -= delta
		if layer_cd <= 0.0:
			layer_cd = layer_interval
			if g != null and g.has_method("spawn_hazard"):
				g.call("spawn_hazard", position, color, 5.0)

	# 靠近边界时给一个向内的修正，避免贴墙滞留
	if position.x < 46.0 or position.x > 1234.0 or position.y < 46.0 or position.y > 674.0:
		velocity += (ARENA.get_center() - position).normalized() * 600.0 * delta

	# 限制速度上限，避免累积击退把敌人钉在墙上
	# 用平方长度比较：正常帧只有一次乘加，超限时才做一次 sqrt 缩放
	var v_len_sq := velocity.length_squared()
	if v_len_sq > speed_cap_sq:
		velocity *= speed_cap / sqrt(v_len_sq)

	# slow_mul 每帧只读一次（game 是动态属性访问）
	var slow: float = g.slow_mul if g != null else 1.0
	position += velocity * delta * slow
	rotation += spin * delta
	if shield_line != null:
		# 补偿本体自转：护盾在世界空间的朝向 = shield_angle
		shield_line.rotation = shield_angle - rotation
		shield_glow.rotation = shield_line.rotation
		if shield_flash > 0.0:
			shield_line.modulate = SHIELD_FLASH_COLOR
		else:
			shield_line.modulate = Color.WHITE
		shield_glow.modulate.a = 0.72 + 0.28 * sin(t * 7.0 + phase)
	if aura != null:
		aura.rotation -= (spin + 2.0) * delta
	detail_angle += delta * 0.9

	wake_t -= delta
	if wake_t <= 0.0:
		wake_t = WAKE_INTERVAL
		# 复用同一个 PackedVector2Array：未满则 resize 扩容，满了就原地左移，
		# 不再每帧 append/remove_at 新建临时数组
		var wn := wake.size()
		if wn < WAKE_MAX:
			wake.resize(wn + 1)
			wn += 1
		else:
			for wi in range(1, WAKE_MAX):
				wake[wi - 1] = wake[wi]
		wake[wn - 1] = position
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

	if is_bomber:
		_tick_bomber(delta)


func _tick_bomber(delta: float) -> void:
	if fuse < 0.0:
		if target != null and is_instance_valid(target):
			if position.distance_to(target.position) <= FUSE_TRIGGER:
				fuse = FUSE_TIME
				if fuse_ring != null:
					fuse_ring.visible = true
					fuse_ring.scale = Vector2.ONE * 0.35
					fuse_ring.modulate.a = 0.35
				if game != null:
					Fx.ring(game, position, color, FUSE_TRIGGER, 0.30, 8, 3.2)
		return
	fuse -= delta
	var k := clampf(1.0 - fuse / FUSE_TIME, 0.0, 1.0)
	var hz := 7.0 + 14.0 * k
	var on := fmod(t * hz, 1.0) < 0.5
	modulate = BOMBER_FLASH_COLOR if on else Color.WHITE
	if fuse_ring != null:
		fuse_ring.scale = Vector2.ONE * (0.35 + 0.65 * k)
		fuse_ring.modulate.a = 0.30 + 0.70 * absf(sin(t * hz * 0.5))
	if fuse <= 0.0:
		_explode()


func _explode() -> void:
	if not alive:
		return
	alive = false
	var pos := position
	var col := color
	var br := blast_radius
	# 爆炸伤害只走现有接口；玩家在半径内且无护盾/无敌时由 game 结算
	if target != null and is_instance_valid(target):
		if target.position.distance_to(pos) <= br + 11.0:
			if game != null:
				game.player_hit()
	# 自爆不给分，但仍走 killed 信号让 game 从敌人列表移除并检查清场
	points = 0
	killed.emit(self, pos, 0, col)
	_affix_death(pos)
	if game != null:
		# 死亡碎片直接复刻已建好的轮廓，避免再用 cos/sin 重新生成一遍
		var shape_pts := outline.points if outline != null else _shape_points()
		game.spawn_debris(pos, shape_pts, col, 1.6)
		if game.has_method("spawn_hazard"):
			game.call("spawn_hazard", pos, col, 2.0)
		game.add_grid_ripple(pos, 2.0, 0.7)
		Fx.burst(game, pos, col, 36, 520.0, 7.0, Vector2.ZERO, 180.0, true)
		Fx.ring(game, pos, col, br, 0.55, 12, 2.2)
		Fx.ring(game, pos, Color(2.6, 1.8, 1.0), br * 0.6, 0.40, 8, 4.0)
		Fx.shockwave(game, pos, 0.055, 0.95, 0.65)
	queue_free()


func knockback(v: Vector2) -> void:
	if alive:
		velocity += v


func damage(amount: int, from_dir: Vector2 = Vector2.ZERO) -> void:
	if not alive:
		return
	# shielder：护盾弧朝向玩家时减伤 50%。不依赖美术节点，--noenemyart 下依然生效
	if is_shielder and target != null and is_instance_valid(target):
		var tp := target.position - position
		if tp.length_squared() > 1.0:
			var tdir := tp.normalized()
			if Vector2.RIGHT.rotated(shield_angle).dot(tdir) >= cos(SHIELD_HALF):
				# 精确 50%：小数余量跨命中累计，避免 1 点伤害取整后完全免疫
				shield_accum += float(amount) * 0.5
				var taken := int(shield_accum)
				shield_accum -= float(taken)
				amount = taken
				shield_flash = 0.10
				if game != null and Fx.budget("fx_burst") < 10:
					Fx.burst(game, position + tdir * radius * 1.3,
							Color(color.r * 1.6, color.g * 1.6, color.b * 1.6),
							5, 150.0, 2.2, tdir, 80.0)
	# armored 精英：额外 25% 减伤，与 shielder 护盾独立乘算。
	# 小数余量跨命中累计，避免 1 点伤害取整后完全免疫
	if is_armored:
		affix_accum += float(amount) * 0.25
		var blocked := int(affix_accum)
		affix_accum -= float(blocked)
		amount -= blocked
	hp -= amount
	flash = 0.06
	if hp <= 0:
		_die()


func _die() -> void:
	alive = false
	# 第 20 波后的"chirp"：分裂体多裂一只。
	# game 的击杀回调固定补 2 只，这里追加第 3 只（call_deferred 保证在清场检查前后都安全）
	if is_splitter and wave_level >= 20 and game != null:
		if game.has_method("spawn_split_child"):
			game.call_deferred("spawn_split_child", position, 2)
	killed.emit(self, position, points, color)
	_affix_death(position)
	# 所有敌人死亡都留下自己轮廓的碎片；精英/大型给更强的初速
	# 轮廓已在 _ready 建好，直接复用，避免用 cos/sin 重新生成
	var shape_pts := outline.points if outline != null else _shape_points()
	game.spawn_debris(position, shape_pts, color, 1.4 if (elite or is_penta) else 0.8)
	if is_weaver:
		game.add_grid_ripple(position, 1.2, 0.55)
	queue_free()
