extends Area2D
class_name Enemy

const ModelLib := preload("res://scripts/library/model_library.gd")
const AssetGeo := preload("res://scripts/library/asset_geometry.gd")
const ModelArtScript := preload("res://scripts/model_art.gd")
const HpFmt := preload("res://scripts/hp_format.gd")

# 几何敌人：
#   square — 直线逼近，转得欢
#   tri    — 慢速游走 + 周期性冲刺
#   penta  — 慢、厚、会绕圈，价值高
#   shielder — 慢速高血，旋转护盾弧正面减伤 50%
#   bomber   — 靠近玩家后闪烁 0.8s，自爆造成范围伤害

signal killed(enemy: Node, pos: Vector2, points: int, color: Color)

const Fx := preload("res://scripts/fx.gd")
const ARENA := Rect2(0.0, 0.0, 720.0, 1280.0)

# —— 热路径常量（避免每帧构造 Color / 魔法数） ——
const WAKE_INTERVAL := 0.06    # 尾迹采样间隔（原 0.035，视觉差异可忽略）
const WAKE_MAX := 4            # 尾迹最多保留的采样点数
# Quiet Neon：每个 kind 固定一个 enemy_shade 索引（同种敌人永远同色）。
# shielder 走钢紫特例，bomber 走 shade 9（危险玫瑰）。
const KIND_SHADE := {
	"square": 0,
	"tri": 1,
	"penta": 2,
	"gunner": 3,
	"orbiter": 4,
	"splitter": 5,
	"layer": 6,
	"weaver": 7,
	"bomber": 9,
}

var kind := "square"
var target: Node2D
var game: Node
var hp := 3
var speed := 110.0
var radius := 15.0
var color := Palette.ROSE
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
var aura: Polygon2D
var halo: Line2D
var body_fill: Polygon2D
var asset_art: Node2D
var asset_line := Color()
var asset_core: Polygon2D
var hit_dot: Polygon2D
var hp_label: Label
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
# 消灭病毒式分裂标记：true = 本体是分裂后代，死亡不再继续裂
var is_split_child := false
# 冰霜减速（playtest #4）：剩余时间 + 速度倍率。>0 时 _physics_process 里乘算速度。
var slow_t := 0.0
var slow_mul := 1.0
# 呼吸感（playtest #5）：缓慢的 scale 脉动相位与幅度。与受击 flash 的 scale 分开，
# 用 breathe_scale 叠加，避免互相覆盖。
var breathe_phase := 0.0
var breathe_amp := 0.04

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
var flash_color := Palette.ROSE_HOT
var speed_cap := 0.0
var speed_cap_sq := 0.0

# —— 波次行为差异 ——
var dash_gap_min := 0.9        # tri 冲刺间隔（第 20 波后缩短）
var dash_gap_max := 1.6
var dash_speed := 600.0
var shot_speed := 260.0        # gunner 子弹速度（随波次提升）

# —— Tri 蓄力冲刺：charge_cd 倒计时结束后朝玩家直线冲刺，持续 0.4s ——
var charge_cd := 3.5
var charge_active := false
const CHARGE_DUR := 0.40
const CHARGE_SPEED := 750.0
const CHARGE_PREP_TIME := 0.8    # 蓄力前摇，视觉提示期
var charge_prep_t := 0.0
# —— Orbiter 追踪射击：在保持距离的同时周期性朝玩家当前位置开火 ——
var orbit_shot_cd := 2.2
const ORBIT_SHOT_SPEED := 310.0
# —— Shielder 破裂震波：死亡时向外释放冲击环，击退附近敌人并造成伤害 ——
var rupture_radius := 140.0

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
			spin = 1.4
		"tri":
			hp = 3
			speed = 178.0
			radius = 14.0
			points = 15
			spin = 2.2
		"penta":
			hp = 12
			speed = 68.0
			radius = 27.0
			points = 40
			spin = 0.5
		"gunner":
			hp = 5
			speed = 100.0
			radius = 16.0
			points = 25
			spin = 0.8
		"orbiter":
			hp = 5
			speed = 150.0
			radius = 15.0
			points = 20
			spin = 1.6
		"splitter":
			hp = 8
			speed = 105.0
			radius = 21.0
			points = 30
			spin = 0.9
		"layer":
			hp = 6
			speed = 88.0
			radius = 17.0
			points = 22
			spin = 1.1
		"weaver":
			hp = 7
			speed = 120.0
			radius = 16.0
			points = 28
			spin = 1.3
		"shielder":
			hp = 15
			speed = 55.0
			radius = 20.0
			points = 42
			spin = 0.35
		"bomber":
			hp = 5
			speed = 112.0
			radius = 15.0
			points = 18
			spin = 2.6

	# Quiet Neon：整族敌人共用 rose-violet 色相，只靠形状与稳定色阶区分。
	# shielder 例外：Palette.VIOLET × 0.7 的钢紫；bomber 取 shade 9（危险玫瑰）。
	if kind == "shielder":
		color = Color(0.478, 0.498, 0.612)  # #7A7F9C 钢紫，和普通紫灰区分
	else:
		color = Palette.enemy_shade(int(KIND_SHADE.get(kind, 0)))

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
			# Tri 蓄力冲刺：准备一次向玩家的直线冲锋，视觉上闪烁提示
			charge_cd = randf_range(2.5, 4.5)
			charge_active = false
		"penta":
			move_pattern = 2
		"splitter":
			move_pattern = 3
		"orbiter":
			move_pattern = 4
			charge_cd = randf_range(1.8, 2.6)   # orbiter 专属射击间隔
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
	# playtest #1：基础血量整体上调 40%——元素弹与技能让玩家清怪太快，
	# 怪物读起来"血薄"。这里乘 1.4 再走原有指数曲线。
	var hp_mult := pow(1.15, float(mini(wv, 19)))
	hp_mult *= pow(1.09, float(clampi(wv - 19, 0, 10)))    # 20~30 波
	hp_mult *= pow(1.06, float(maxi(wv - 29, 0)))          # 31 波起再放缓
	hp_mult *= 1.4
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
		# 精英本体只提亮约 10%，仍保持同色相；身份由体型 + 分段琥珀环表达
		color = Palette.scale(color, 1.10)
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

	# 受击闪色固定为 ROSE_HOT 家族：不再按 2.1× 提亮，峰值也不会推到纯白；
	# 精英本体已提亮 10%，闪色同步提一档，保证受击仍是"变亮"而不是变暗
	flash_color = Palette.scale(Palette.ROSE_HOT, 1.10) if elite else Palette.ROSE_HOT


func _ready() -> void:
	add_to_group("enemy")
	art_off = Fx.flag("--noenemyart")
	no_aa = Fx.flag("--noaa")
	# V8 性能：敌人不再注册到物理服务器。跑到第 18 波时有 50+ 只敌人，
	# 每只都带一个 CircleShape2D 的 Area2D 意味着玩家每物理帧都要做一次
	# 50 路宽相查询；而实际的重叠/受击判定本来就在 player.gd 和 game.gd 的
	# 手动距离循环里做完了，这个物理体纯粹是重复开销。
	# 保留 Area2D 继承只是为了让既有 signal/类型引用不破，collision_layer 归零后
	# 它不会进入任何 broadphase。
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	monitorable = false

	# speed 可能在 setup 之后被 game 调整（proto_speed_mul），所以入树时再缓存上限
	speed_cap = speed * 2.2 + 60.0
	speed_cap_sq = speed_cap * speed_cap

	if art_off:
		return
	var pts := _shape_points()

	# 外层柔光：给单线轮廓一层低 alpha 的"厚度"
	halo = Line2D.new()
	halo.points = pts
	halo.closed = true
	halo.width = 3.8
	halo.default_color = Palette.alpha(color, 0.14)
	halo.antialiased = not no_aa
	halo.joint_mode = Line2D.LINE_JOINT_ROUND
	halo.z_index = -1
	add_child(halo)

	# 暗色填充：约 24% 本体色，alpha 0.34，让线框内部不再是空的
	body_fill = Polygon2D.new()
	body_fill.polygon = pts
	body_fill.color = Color(color.r * 0.24, color.g * 0.24, color.b * 0.24, 0.34)
	add_child(body_fill)

	var line := Line2D.new()
	outline = line
	line.points = pts
	line.closed = true
	line.width = 1.9
	line.default_color = color
	line.antialiased = not no_aa
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	add_child(line)

	wake_line = Line2D.new()
	wake_line.width = 1.6
	wake_line.default_color = Color(color.r, color.g, color.b, 0.12)
	wake_line.antialiased = not no_aa
	wake_line.z_index = -2
	wake_line.top_level = true
	add_child(wake_line)

	# 受击白点：只在 0.08s 内出现，复用同一个节点
	hit_dot = Polygon2D.new()
	hit_dot.polygon = PackedVector2Array([
		Vector2(3.4, 0.0), Vector2(1.1, 1.1), Vector2(0.0, 3.4), Vector2(-1.1, 1.1),
		Vector2(-3.4, 0.0), Vector2(-1.1, -1.1), Vector2(0.0, -3.4), Vector2(1.1, -1.1),
	])
	hit_dot.color = Palette.alpha(Palette.WHITE, 0.95)
	hit_dot.visible = false
	hit_dot.z_index = 3
	add_child(hit_dot)

	# 血量数字标签（playtest #10）：直接在怪物身上显示当前 HP。
	# 缩写规则见 HpFormat：87 / 42K / 3M / 1G，后缀分层配色。
	# 只在 HP 变化时更新文本，静态帧零开销。
	hp_label = Label.new()
	hp_label.position = Vector2(-40.0, radius + 4.0)
	hp_label.size = Vector2(80, 14)
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# 小字不用 HDR 色（会被 bloom 糊掉），用 LDR 阶的颜色
	var hc := HpFormat.tier_color(hp)
	hp_label.add_theme_color_override("font_color",
			Color(minf(hc.r, 1.0), minf(hc.g, 1.0), minf(hc.b, 1.0)))
	hp_label.add_theme_font_size_override("font_size", 11)
	hp_label.text = HpFormat.format(hp)
	hp_label.z_index = 4
	add_child(hp_label)

	_build_details()
	_build_asset_art()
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
		trail.color = Color(color.r * 0.7, color.g * 0.7, color.b * 0.7, 0.45)
		trail.texture = Fx.dot_texture()
		trail.z_index = -1
		add_child(trail)

	if elite:
		_build_elite_ring()

	dash_cd = randf_range(dash_gap_min, dash_gap_max) * affix_cd_mult


func _star_points() -> PackedVector2Array:
	var sp := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + TAU * float(i) / 10.0
		var r := radius if i % 2 == 0 else radius * 0.5
		sp.append(Vector2(cos(a), sin(a)) * r)
	return sp


func _build_asset_art() -> void:
	if Fx.flag("--noassets"):
		return
	var id := "enemy_" + kind
	if not AssetGeo.has(id):
		return
	asset_art = ModelArtScript.new()
	# Lift the line colour toward TEXT (not white) so the fine hatching reads
	# at gameplay scale without breaking the matte enemy tier.
	# Bright edge + dark hull: value contrast is what makes the solid fill read
	# as a body instead of a black blob or a wireframe.
	# V7 Cyberpunk：描边保留霓虹品红（HDR 1.3 刚好越过 glow_hdr_threshold 1.20，
	# 于是轮廓会真的发光），但**填充压到 0.22×**——90 个敌人同屏时靠发光描边读形状，
	# 不靠整体发亮。这是赛博朋克观感与战场可读性的平衡点（见 scripts/palette.gd 头注）。
	var line_col := color
	asset_line = line_col
	# Draw slightly larger than the collision radius so the hull detail reads
	# at 1600x900; collision stays at the gameplay radius.
	asset_art.setup(id, radius * 1.18, line_col, {
		"width": 1.25,
		"glow_width": 1.35,
		"glow_color": Palette.alpha(line_col, 0.28),
		"fill_color": Color(color.r * 0.22, color.g * 0.22, color.b * 0.22, 0.94),
		# 装甲板纹理（可缺失）。用 1.0 以外的 alpha 让板材细节压在阵营色之下，
		# 不抢霓虹描边。
		"fill_texture": ArtLibrary.hull_plate(),
		"fill_tex_alpha": 0.85,
		"inner_fill": 0.06,
		"halo_alpha": 0.10,
		"shadow_alpha": 0.30,
		"outer_scale": 1.45,
		"detail_scale": 0.68,
		"glow_pulse": 0.24 if (elite or kind == "bomber") else 0.0,
	})
	asset_art.z_index = 0
	add_child(asset_art)
	if halo != null:
		halo.visible = false
	if outline != null:
		outline.visible = false
	if detail != null:
		detail.visible = false
	if body_fill != null:
		body_fill.visible = false
	# asset line art has no bright core by itself; keep a small code core.
	asset_core = Polygon2D.new()
	asset_core.polygon = _core_points()
	asset_core.color = Palette.alpha(Palette.mix(color, Palette.ROSE_HOT, 0.32), 0.80)
	asset_core.z_index = 1
	add_child(asset_core)


func set_art_lod(dense: bool) -> void:
	# 高密度时只保留主轮廓/填充/精英环，隐藏内构、外晕和尾迹。
	# 由 game.gd 在敌人数变化时调用，不需要每帧遍历。
	if detail != null:
		detail.visible = not dense
	if halo != null:
		halo.visible = not dense
	if wake_line != null:
		wake_line.visible = not dense
	if aura != null:
		# 精英仍靠体型辨认；高密度时收起琥珀虚线环，减少满屏黄圈。
		aura.visible = not dense
	if asset_art != null:
		asset_art.glow_width = 0.0 if dense else 0.75
		asset_art.set_lod(dense)


func _build_details() -> void:
	detail = Node2D.new()
	detail.z_index = 1
	add_child(detail)
	# 高密度 LOD：只保留外层光晕/暗填充/主轮廓，省掉内构
	if game != null and game.enemies.size() > lod_cut:
		return

	# 一条缓慢旋转的内构线，按 kind 变化形状
	var line := Line2D.new()
	line.points = _detail_points()
	line.width = 1.15
	line.default_color = Palette.alpha(Palette.mix(color, Palette.TEXT, 0.16), 0.72)
	line.antialiased = not no_aa
	if kind == "bomber":
		line.closed = true
	detail.add_child(line)

	# 内芯：小亮点或小三角，让线框中心有"实体"
	var core := Polygon2D.new()
	core.polygon = _core_points()
	core.color = Palette.alpha(Palette.mix(color, Palette.ROSE_HOT, 0.55), 0.85)
	detail.add_child(core)


func _detail_points() -> PackedVector2Array:
	var r := radius
	match kind:
		"square":
			return PackedVector2Array([
				Vector2(-r * 0.34, -r * 0.34), Vector2(r * 0.34, 0.0),
				Vector2(-r * 0.34, r * 0.34),
			])
		"tri":
			return PackedVector2Array([
				Vector2(r * 0.52, 0.0), Vector2(-r * 0.18, -r * 0.30),
				Vector2(-r * 0.18, r * 0.30),
			])
		"penta", "orbiter":
			return PackedVector2Array([
				Vector2(r * 0.42, -r * 0.24), Vector2(0.0, r * 0.40),
				Vector2(-r * 0.42, -r * 0.20),
			])
		"gunner":
			return PackedVector2Array([Vector2(-r * 0.35, 0.0), Vector2(r * 0.82, 0.0)])
		"splitter":
			return PackedVector2Array([
				Vector2(-r * 0.52, -r * 0.52), Vector2(r * 0.52, r * 0.52),
			])
		"layer":
			return PackedVector2Array([Vector2(-r * 0.55, 0.0), Vector2(r * 0.55, 0.0)])
		"weaver":
			return PackedVector2Array([
				Vector2(-r * 0.55, r * 0.22), Vector2(0.0, -r * 0.26),
				Vector2(r * 0.55, r * 0.22),
			])
		"shielder":
			return PackedVector2Array([
				Vector2(-r * 0.38, -r * 0.52), Vector2(r * 0.20, 0.0),
				Vector2(-r * 0.38, r * 0.52),
			])
		"bomber":
			return PackedVector2Array([
				Vector2(0.0, -r * 0.52), Vector2(r * 0.52, 0.0),
				Vector2(0.0, r * 0.52), Vector2(-r * 0.52, 0.0),
			])
	return PackedVector2Array([Vector2(-r * 0.4, 0.0), Vector2(r * 0.4, 0.0)])


func _core_points() -> PackedVector2Array:
	var r := maxf(radius * 0.12, 2.0)
	if kind == "tri" or kind == "bomber":
		return PackedVector2Array([
			Vector2(r * 1.3, 0.0), Vector2(-r * 0.7, r * 0.9), Vector2(-r * 0.7, -r * 0.9),
		])
	var pts := PackedVector2Array()
	for i in 8:
		var a := TAU * float(i) / 8.0
		pts.append(Vector2(cos(a), sin(a)) * r)
	return pts


func _build_elite_ring() -> void:
	# 分段式琥珀环：一个 Polygon2D 内包含多段短弧 + 一根径向刻度
	var r := radius * 1.30
	var verts := PackedVector2Array()
	var polys: Array[PackedInt32Array] = []
	var dashes := 14
	var dash := 0.52
	for i in dashes:
		var a0 := TAU * (float(i) + 0.5 * (1.0 - dash)) / float(dashes)
		var a1 := a0 + TAU * dash / float(dashes)
		var vi := verts.size()
		verts.append(Vector2(cos(a0), sin(a0)) * (r - 1.8))
		verts.append(Vector2(cos(a0), sin(a0)) * (r + 1.8))
		verts.append(Vector2(cos(a1), sin(a1)) * (r + 1.8))
		verts.append(Vector2(cos(a1), sin(a1)) * (r - 1.8))
		polys.append(PackedInt32Array([vi, vi + 1, vi + 2, vi + 3]))

	var tick := verts.size()
	verts.append(Vector2(1.0, 0.0) * (r * 0.98))
	verts.append(Vector2(cos(0.045), sin(0.045)) * (r * 0.98))
	verts.append(Vector2(cos(0.045), sin(0.045)) * (r + 4.0))
	verts.append(Vector2(1.0, 0.0) * (r + 4.0))
	polys.append(PackedInt32Array([tick, tick + 1, tick + 2, tick + 3]))

	aura = Polygon2D.new()
	aura.polygon = verts
	aura.polygons = polys
	aura.color = Palette.alpha(Palette.AMBER_SOFT, 0.28)
	aura.z_index = -1
	add_child(aura)


func _build_shield() -> void:
	# 护盾弧：半透明扇形 + 亮弧 + 更宽的低透明度辉光。
	# 只有弧线时看起来像一根游离的灰线；扇形和青色边缘让它读成"护盾"。
	var arc := PackedVector2Array()
	var r := radius * 1.45
	var steps := 16
	for i in steps + 1:
		var a := -SHIELD_HALF + (2.0 * SHIELD_HALF) * float(i) / float(steps)
		arc.append(Vector2(cos(a), sin(a)) * r)

	var shield_tint := Palette.mix(color, Palette.CYAN_SOFT, 0.30)
	var wedge := PackedVector2Array()
	wedge.append(Vector2.ZERO)
	for p in arc:
		wedge.append(p)
	var fill := Polygon2D.new()
	fill.polygon = wedge
	fill.color = Palette.alpha(shield_tint, 0.10)
	fill.z_index = 0
	add_child(fill)

	shield_glow = Line2D.new()
	shield_glow.points = arc
	shield_glow.width = 7.0
	shield_glow.default_color = Palette.alpha(shield_tint, 0.20)
	shield_glow.antialiased = not no_aa
	shield_glow.z_index = 1
	add_child(shield_glow)

	shield_line = Line2D.new()
	shield_line.points = arc
	shield_line.width = 2.6
	shield_line.default_color = Palette.alpha(shield_tint, 0.95)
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
	fuse_ring.default_color = Palette.alpha(Palette.RED_SOFT, 0.85)
	fuse_ring.antialiased = not no_aa
	fuse_ring.z_index = -1
	fuse_ring.visible = false
	add_child(fuse_ring)

	# Soft outer haze + faint fill so the blast radius reads as danger area,
	# not a hairline circle. Children inherit the fuse ring's scale/visibility.
	var fuse_glow := Line2D.new()
	fuse_glow.points = pts
	fuse_glow.closed = true
	fuse_glow.width = 14.0
	fuse_glow.default_color = Palette.alpha(Palette.RED_SOFT, 0.14)
	fuse_glow.antialiased = not no_aa
	fuse_glow.z_index = -2
	fuse_ring.add_child(fuse_glow)
	var fuse_fill := Polygon2D.new()
	fuse_fill.polygon = pts
	fuse_fill.color = Palette.alpha(Palette.RED_DIM, 0.07)
	fuse_fill.z_index = -3
	fuse_ring.add_child(fuse_fill)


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
		armor_ring.default_color = Palette.alpha(Palette.TEXT_DIM, 0.82)
		armor_ring.antialiased = not no_aa
		armor_ring.joint_mode = Line2D.LINE_JOINT_ROUND
		armor_ring.z_index = 1
		add_child(armor_ring)
	elif is_swift and wake_line != null:
		# 复用 wake_line：只提亮颜色并加宽，不再挂第二条尾迹
		wake_line.width *= 1.4
		wake_line.default_color = Color(color.r, color.g, color.b, 0.30)


func _affix_death(pos: Vector2) -> void:
	# 纯碰撞版：volatile 精英的八方向弹幕改为八方向冲击波环（纯视觉+击退），
	# 敌方弹幕已全面移除（消灭病毒玩法）。
	if not elite or not is_volatile or game == null:
		return
	Fx.ring(game, pos, Palette.RED_SOFT, radius * 3.0, 0.45, 6, 2.5)
	Fx.starburst(game, pos, Palette.AMBER, 10, 220.0, 0.4)


func _shape_points() -> PackedVector2Array:
	# LIBRARY V1：敌人轮廓统一由 ModelLibrary 供应；游戏与画廊同源。
	return ModelLib.shape_points(kind, radius)


func outline_points() -> PackedVector2Array:
	# V5：有 Blender 线稿时，死亡碎屑沿真实外轮廓炸开，而不是退回规则多边形。
	# 取离原点最远的那条 loop（通常是机体外沿），没有资产时沿用代码轮廓。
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
	if outline != null:
		return outline.points
	return _shape_points()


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
	# 呼吸感（playtest #5）：缓慢的 scale 脉动，与受击 flash 叠加。
	breathe_phase += delta
	var breathe_scale := 1.0 + breathe_amp * sin(breathe_phase * 3.2)
	if flash > 0.0:
		flash -= delta
		var k := clampf(flash / 0.08, 0.0, 1.0)
		var pop := 1.0 + 0.07 * sin(k * PI)
		scale = Vector2(pop * breathe_scale, pop * breathe_scale)
		if asset_art != null:
			asset_art.set_color(asset_line.lerp(flash_color, k))
		elif outline != null:
			# flash_color 已在 setup 预计算，峰值是 ROSE_HOT 而不是纯白
			outline.default_color = color.lerp(flash_color, k)
		if halo != null:
			halo.default_color = Palette.alpha(color.lerp(flash_color, k), 0.14 + 0.10 * k)
		if hit_dot != null:
			hit_dot.scale = Vector2.ONE * (1.0 + 0.9 * k)
			hit_dot.modulate.a = k
			if k <= 0.0:
				hit_dot.visible = false
	elif scale != Vector2.ONE * breathe_scale or (hit_dot != null and hit_dot.visible):
		scale = Vector2.ONE * breathe_scale
		if asset_art != null:
			asset_art.set_color(color)
		if outline != null:
			outline.default_color = color
		if halo != null:
			halo.default_color = Palette.alpha(color, 0.14)
		if hit_dot != null:
			hit_dot.visible = false
	else:
		scale = Vector2.ONE * breathe_scale

	# 冰霜减速计时（playtest #4）：到期恢复满速
	if slow_t > 0.0:
		slow_t -= delta
		if slow_t <= 0.0:
			slow_mul = 1.0

	var to := target.position - position
	var dist := maxf(to.length(), 0.001)
	var dir := to / dist
	# 减速乘到本帧所有移动上：速度目标统一乘 slow_mul
	var slow_now: float = slow_mul if slow_t > 0.0 else 1.0

	# 按预计算的行为分支（原来是每帧对字符串做 match，50 只敌人 × 60Hz 的无效开销）
	match move_pattern:
		0:
			var spd0 := speed
			if is_bomber and fuse >= 0.0:
				spd0 *= 0.55
			var sway := dir.orthogonal() * sin(t * 1.6 + phase) * spd0 * 0.30
			velocity = velocity.move_toward(dir * spd0 + sway, 520.0 * delta)
		1:
			charge_cd -= delta
			if charge_active:
				# 冲刺中：朝玩家高速直线突进，持续固定时间后恢复常态
				velocity = velocity.move_toward(
					dir * CHARGE_SPEED, 900.0 * delta)
				charge_prep_t -= delta
				if charge_prep_t <= 0.0:
					charge_active = false
					charge_cd = randf_range(2.5, 4.5)
					charge_prep_t = CHARGE_PREP_TIME
			elif charge_cd <= 0.0:
				# 蓄力开始：闪烁提示后进入冲刺状态
				charge_active = true
				charge_prep_t = CHARGE_PREP_TIME
				charge_cd = 9999.0   # 本轮冲刺结束后重置
			else:
				var sway2 := dir.orthogonal() * sin(t * 2.1 + phase) \
						* speed * 0.25
				velocity = velocity.move_toward(
					dir * speed * 0.7 + sway2, 300.0 * delta)
				dash_cd -= delta
				if dash_cd <= 0.0:
					dash_cd = randf_range(dash_gap_min, dash_gap_max) \
							* affix_cd_mult
					velocity = dir.rotated(randf_range(-0.35, 0.35)) \
							* dash_speed
		2:
			var wobble := dir.rotated(sin(t * 2.2 + phase) * 0.7)
			var psway := dir.orthogonal() * sin(t * 0.9 + phase) * speed * 0.30
			velocity = velocity.move_toward(wobble * speed + psway, 200.0 * delta)
		3:
			var ssway := dir.orthogonal() * sin(t * 1.2 + phase) * speed * 0.35
			velocity = velocity.move_toward(dir * speed + ssway, 380.0 * delta)
		6:
			# 纯碰撞版（消灭病毒玩法）：weaver 只做蛇形逼近，不再射击
			var sway := dir.orthogonal() * sin(t * 1.3 + phase) * speed * 0.40
			velocity = velocity.move_toward(dir * speed + sway, 420.0 * delta)
		4:
			# Orbiter：围绕玩家保持距离游荡，周期性向玩家当前位置瞄准射击
			var want := 190.0 + sin(t * 1.1 + phase) * 70.0
			var oerr := dist - want
			var oradial := dir * clampf(oerr * 2.4, -speed, speed)
			var osign := 1.0 if sin(t * 0.35 + phase) >= 0.0 else -1.0
			velocity = velocity.move_toward(oradial + dir.orthogonal() * speed * osign, 520.0 * delta)
		_:
			# 纯碰撞版：gunner 不再射击，改为"保持距离 → 周期性扑击"的冲撞型。
			# 距离拉近到 170（原 250+），扑击借用 dash 系统，威胁全部来自身体。
			var err := dist - 170.0
			var radial := dir * clampf(err * 2.2, -speed, speed)
			var gsign := 1.0 if sin(t * 0.45 + phase) >= 0.0 else -1.0
			var tangent := dir.orthogonal() * speed * gsign * (0.6 + 0.4 * sin(t * 1.7 + phase))
			velocity = velocity.move_toward(radial + tangent, 460.0 * delta)
			dash_cd -= delta
			if dash_cd <= 0.0 and dist < 320.0:
				dash_cd = randf_range(1.2, 2.2) * affix_cd_mult
				velocity = dir * dash_speed

	if is_layer:
		layer_cd -= delta
		if layer_cd <= 0.0:
			layer_cd = layer_interval
			if g != null and g.has_method("spawn_hazard"):
				g.call("spawn_hazard", position, color, 5.0)

	# 靠近边界时给一个向内的修正，避免贴墙滞留
	if position.x < 46.0 or position.x > ARENA.end.x - 46.0 \
			or position.y < 46.0 or position.y > ARENA.end.y - 46.0:
		velocity += (ARENA.get_center() - position).normalized() * 600.0 * delta

	# 限制速度上限，避免累积击退把敌人钉在墙上
	# 用平方长度比较：正常帧只有一次乘加，超限时才做一次 sqrt 缩放
	var v_len_sq := velocity.length_squared()
	if v_len_sq > speed_cap_sq:
		velocity *= speed_cap / sqrt(v_len_sq)

	# slow_mul 每帧只读一次（game 是动态属性访问）；冰霜减速 slow_now 叠加。
	var slow: float = (g.slow_mul if g != null else 1.0) * slow_now
	position += velocity * delta * slow
	rotation += spin * delta
	if shield_line != null:
		# 补偿本体自转：护盾在世界空间的朝向 = shield_angle
		shield_line.rotation = shield_angle - rotation
		shield_glow.rotation = shield_line.rotation
		if shield_flash > 0.0:
			shield_line.modulate = Palette.ROSE_HOT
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
					Fx.ring(game, position, Palette.RED_SOFT, FUSE_TRIGGER, 0.30, 8, 3.2)
		return
	fuse -= delta
	var k := clampf(1.0 - fuse / FUSE_TIME, 0.0, 1.0)
	var hz := 7.0 + 14.0 * k
	var on := fmod(t * hz, 1.0) < 0.5
	modulate = Palette.RED_SOFT if on else Color.WHITE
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
		# 死亡碎片直接复刻已建好的轮廓（优先 Blender 外轮廓），
		# 避免再用 cos/sin 重新生成一遍
		var shape_pts := outline_points()
		_white_edge_frame(shape_pts)
		game.spawn_debris(pos, shape_pts, col, 1.6)
		if game.has_method("spawn_hazard"):
			game.call("spawn_hazard", pos, col, 2.0)
		game.add_grid_ripple(pos, 2.0, 0.7)
		Fx.explosion(game, pos, Palette.RED_SOFT, 1.7, {
			"sides": 12, "smoke": true, "shards": true,
		})
		Fx.ring(game, pos, Palette.AMBER_SOFT, br * 0.6, 0.40, 8, 4.0)
		# Quiet Neon：自爆只保留局部冲击，不再让全屏弧线抢走 BOSS 的戏份。
		Fx.shockwave(game, pos, 0.022, 0.52, 0.45)
	queue_free()


func knockback(v: Vector2) -> void:
	if alive:
		velocity += v


func slow(duration: float, mul: float) -> void:
	# 冰霜减速（playtest #4）：取更长的剩余时间、更强的减速倍率。
	# mul 是速度保留比例（0.55 = 减速到 55%），取 min 即"越冻越慢"。
	slow_t = maxf(slow_t, duration)
	slow_mul = minf(slow_mul, mul)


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
							Palette.ROSE_HOT,
							5, 150.0, 2.2, tdir, 80.0)
	# armored 精英：额外 25% 减伤，与 shielder 护盾独立乘算。
	# 小数余量跨命中累计，避免 1 点伤害取整后完全免疫
	if is_armored:
		affix_accum += float(amount) * 0.25
		var blocked := int(affix_accum)
		affix_accum -= float(blocked)
		amount -= blocked
	# 击中击退（playtest #5）：沿命中方向推开。小体型/普通怪推得多，
	# 精英与大型（radius>22）推得少，避免把母体轻易顶出战场。
	if from_dir != Vector2.ZERO and from_dir.length_squared() > 0.0001:
		var kb_dir := from_dir.normalized()
		var kb_strength := 140.0 if radius < 22.0 else 60.0
		if elite:
			kb_strength *= 0.55
		velocity += kb_dir * kb_strength
	hp -= amount
	flash = 0.08
	if hit_dot != null:
		hit_dot.visible = true
		hit_dot.modulate.a = 1.0
		hit_dot.scale = Vector2.ONE
	# 血量数字实时更新：只在有标签且存活时刷新文本与层级色
	if hp_label != null and alive:
		hp_label.text = HpFmt.format(hp)
		var tc := HpFmt.tier_color(hp)
		hp_label.add_theme_color_override("font_color",
				Color(minf(tc.r, 1.0), minf(tc.g, 1.0), minf(tc.b, 1.0)))
	if hp <= 0:
		_die()


func _white_edge_frame(pts: PackedVector2Array) -> void:
	# 死亡瞬间的白色边缘帧：0.04s 内淡出，随后只留下碎片
	if pts.size() < 2 or not is_inside_tree():
		return
	var holder := Node2D.new()
	holder.position = position
	holder.rotation = rotation
	var frame := Line2D.new()
	frame.points = pts
	frame.closed = true
	frame.width = 2.4
	frame.default_color = Palette.alpha(Palette.WHITE, 0.92)
	frame.antialiased = not no_aa
	holder.add_child(frame)
	get_parent().add_child(holder)
	var tw := holder.create_tween()
	tw.tween_property(frame, "modulate:a", 0.0, 0.04)
	tw.tween_callback(holder.queue_free)


func _die() -> void:
	alive = false
	# —— Penta 死亡散射弹（纯碰撞版改为纯视觉爆裂）：不再喷散弹 ——
	if is_penta and game != null:
		Fx.burst(self, position, color, 18, 320.0, 5.0)
		Fx.ring(self, position, color, 90.0, 0.4, 8, 2.2)
	# —— Shielder 破裂震波：死亡时在原地释放冲击环，击退附近敌人并造成伤害 ——
	if is_shielder and game != null:
		var br := rupture_radius
		# 视觉：扩散环
		Fx.ring(self, position, Palette.VIOLET, br, 0.65, 1, 0.9)
		Fx.shockwave(self, position, 0.06, br / 180.0, 0.7)
		# 推离玩家和其他敌人（利用现有接口）
		if target != null and is_instance_valid(target):
			var to_p: Vector2 = target.position - position
			var dp: float = to_p.length()
			if dp < br + 20.0:
				game.player_hit()   # 直接受伤害（不是扣血，是冲击波撞击）
		# 推开附近的敌怪，给玩家留出喘息空间
		for e in game.enemies:
			if not is_instance_valid(e) or e == self:
				continue
			var d: Vector2 = e.position - position
			var dd: float = d.length()
			if dd < br and dd > 1.0:
				e.knockback(d / dd * (1.0 - dd / br) * 400.0)
		killed.emit(self, position, points, color)
		_affix_death(position)
		var shape_pts := outline_points()
		_white_edge_frame(shape_pts)
		game.spawn_debris(position, shape_pts, color, 1.0)
		queue_free()
		return
	# 第 20 波后的"chirp"：分裂体多裂一只（旧规则已并入 virus child 系统）
	if is_splitter and wave_level >= 20 and game != null \
			and not is_split_child:
		if game.has_method("spawn_virus_child"):
			game.call_deferred("spawn_virus_child", position, 2, 3)
	killed.emit(self, position, points, color)
	_affix_death(position)
	# 所有敌人死亡都留下自己轮廓的碎片；精英/大型给更强的初速
	# 轮廓已在 _ready 建好，直接复用，避免用 cos/sin 重新生成
	var shape_pts := outline_points()
	_white_edge_frame(shape_pts)
	game.spawn_debris(position, shape_pts, color, 1.4 if (elite or is_penta) else 0.8)
	if is_weaver:
		game.add_grid_ripple(position, 1.2, 0.55)
	queue_free()
