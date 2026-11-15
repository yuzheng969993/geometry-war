class_name ModelLibrary
extends RefCounted

# ---------------------------------------------------------------------------
# Geometry War — MODEL LIBRARY V1
#
# 代码生成的实时模型库：游戏与资产画廊共用同一套构建器。
# 所有几何只用 Line2D / Polygon2D / Node2D，零图片素材。
#
#   catalog()               条目: {id, name, category, tags, role, nodes, animated}
#   build(id, opts)         返回可直接 add_child 的 Node2D（未知 id 返回 null）
#   shape_points(id, r)     纯几何，不创建节点；可直接喂给碰撞/预览/碎片
#
# opts: radius / color / elite / animated / scale
#       + shields (player_ship 护盾环数量 0..3)
#       + letter  (pickup 中央字母)
#
# 形状来源：
#   enemy_*  ← scripts/enemy.gd::_shape_points()（含 orbiter 星形 / bomber 八尖 /
#              shielder 扁六边形 / square+penta 交替半径多边形）
#   player_ship ← scripts/player.gd::_build() 的 ship_points
#   pickup    ← scripts/pickup.gd 外菱 13px / 光晕 16px / 内菱 6.2px / 环 18.5px
#   boss      ← scripts/boss.gd 八边形（偏移 PI/8，默认半径 54）
#
# 约定：
#   · player_ship / pickup 的 radius 是"标称缩放半径"：radius = 20 时分别还原
#     游戏内 26px 战机轮廓 / 13px 拾取外菱（与 20px 默认参数对齐，便于直接替换）。
#   · 普通敌人颜色锁在 matte（<=1.0）；Bright 层（玩家/BOSS 核心/拾取/子弹）
#     由 Palette 提供，最高 1.9。
#   · opts.animated 只做旋转 / 缩放脉动，绝不逐帧重建几何。
# ---------------------------------------------------------------------------

const Fx := preload("res://scripts/fx.gd")
const AssetGeo := preload("res://scripts/library/asset_geometry.gd")
const ModelArtScript := preload("res://scripts/model_art.gd")

const PLAYER_NOMINAL_RADIUS := 20.0
const PICKUP_NOMINAL_RADIUS := 20.0
const BOSS_BASE_RADIUS := 54.0


# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

static func catalog() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append(_entry("player_ship", "Player Ship", "player",
			PackedStringArray(["hero", "ship", "blender", "playable"]), "player", 10, true))
	out.append(_entry("enemy_square", "Square", "enemy",
			PackedStringArray(["enemy", "line-art", "spiky", "rose"]), "threat", 7, true))
	out.append(_entry("enemy_tri", "Tri", "enemy",
			PackedStringArray(["enemy", "line-art", "dash", "rose"]), "threat", 7, true))
	out.append(_entry("enemy_penta", "Penta", "enemy",
			PackedStringArray(["enemy", "line-art", "tank", "rose"]), "threat", 7, true))
	out.append(_entry("enemy_gunner", "Gunner", "enemy",
			PackedStringArray(["enemy", "line-art", "ranged", "rose"]), "threat", 7, true))
	out.append(_entry("enemy_orbiter", "Orbiter", "enemy",
			PackedStringArray(["enemy", "line-art", "orbit", "rose"]), "threat", 7, true))
	out.append(_entry("enemy_splitter", "Splitter", "enemy",
			PackedStringArray(["enemy", "line-art", "split", "rose"]), "threat", 7, true))
	out.append(_entry("enemy_layer", "Layer", "enemy",
			PackedStringArray(["enemy", "line-art", "hazard", "rose"]), "threat", 7, true))
	out.append(_entry("enemy_weaver", "Weaver", "enemy",
			PackedStringArray(["enemy", "line-art", "weave", "rose"]), "threat", 7, true))
	out.append(_entry("enemy_shielder", "Shielder", "enemy",
			PackedStringArray(["enemy", "line-art", "shield", "steel"]), "threat", 9, true))
	out.append(_entry("enemy_bomber", "Bomber", "enemy",
			PackedStringArray(["enemy", "line-art", "fuse", "danger"]), "threat", 7, true))
	out.append(_entry("boss", "Boss", "boss",
			PackedStringArray(["boss", "line-art", "core", "violet"]), "boss", 9, true))
	out.append(_entry("bullet_player", "Player Bullet", "projectile",
			PackedStringArray(["bullet", "cyan", "bright", "star"]), "damage", 3, true))
	out.append(_entry("bullet_enemy", "Enemy Bullet", "projectile",
			PackedStringArray(["bullet", "red", "danger", "trail"]), "hazard", 4, true))
	out.append(_entry("pickup", "Pickup", "pickup",
			PackedStringArray(["reward", "diamond", "amber", "bright"]), "reward", 6, true))
	out.append(_entry("drone", "Orbit Drone", "support",
			PackedStringArray(["skill", "drone", "violet", "orbit"]), "support", 4, true))
	out.append(_entry("missile", "Homing Missile", "support",
			PackedStringArray(["skill", "missile", "amber", "homing"]), "support", 4, true))
	out.append(_entry("mine", "Proximity Mine", "support",
			PackedStringArray(["skill", "mine", "amber", "danger"]), "support", 4, true))
	out.append(_entry("orbital", "Orbital Lance", "support",
			PackedStringArray(["skill", "laser", "violet", "vertical"]), "support", 6, true))
	out.append(_entry("well", "Gravity Well", "support",
			PackedStringArray(["skill", "gravity", "violet", "ring"]), "support", 4, true))
	out.append(_entry("hazard", "Hazard Zone", "hazard",
			PackedStringArray(["hazard", "ground", "red", "danger"]), "hazard", 5, true))
	return out


static func build(id: String, opts := {}) -> Node2D:
	var o: Dictionary = opts
	var cid := _canonical_id(id)
	if cid.begins_with("enemy_"):
		var kind := cid.substr(6)
		if not _is_enemy_kind(kind):
			return null
		return _build_enemy(kind, o)
	match cid:
		"player_ship":
			return _build_player(o)
		"boss":
			return _build_boss(o)
		"bullet_player":
			return _build_bullet_player(o)
		"bullet_enemy":
			return _build_bullet_enemy(o)
		"pickup":
			return _build_pickup(o)
		"drone":
			return _build_drone(o)
		"missile":
			return _build_missile(o)
		"mine":
			return _build_mine(o)
		"orbital":
			return _build_orbital(o)
		"well":
			return _build_well(o)
		"hazard":
			return _build_hazard(o)
	return null


## 纯几何轮廓。id 同时接受规范 id（enemy_square）和 enemy.gd 的原始 kind（square）。
## player_ship / pickup 在默认 radius = 20 时精确还原游戏内几何。
static func shape_points(id: String, radius := 20.0) -> PackedVector2Array:
	var cid := _canonical_id(id)
	if cid.begins_with("enemy_"):
		var kind := cid.substr(6)
		if _is_enemy_kind(kind):
			return _enemy_shape(kind, radius)
		return PackedVector2Array()
	match cid:
		"player_ship":
			return _player_shape(radius)
		"pickup":
			return _pickup_shape(radius)
		"boss":
			return _ngon(radius, 8, PI / 8.0)
		"bullet_player":
			return _star(radius, radius * (1.5 / 5.4), 8, 0.0)
		"bullet_enemy":
			return PackedVector2Array([
				Vector2(0.0, -radius),
				Vector2(radius * 0.75, 0.0),
				Vector2(0.0, radius),
				Vector2(-radius * 0.75, 0.0),
			])
		"drone":
			return _scaled(PackedVector2Array([
				Vector2(7.0, 0.0), Vector2(-5.0, 5.0),
				Vector2(-3.0, 0.0), Vector2(-5.0, -5.0),
			]), radius / 7.0)
		"missile":
			return _scaled(PackedVector2Array([
				Vector2(8.0, 0.0), Vector2(-4.0, 3.2),
				Vector2(-2.0, 0.0), Vector2(-4.0, -3.2),
			]), radius / 8.0)
		"mine":
			return _scaled(PackedVector2Array([
				Vector2(0.0, -7.0), Vector2(6.0, 0.0),
				Vector2(0.0, 7.0), Vector2(-6.0, 0.0),
			]), radius / 7.0)
		"orbital":
			return _circle(radius, 24)
		"well":
			return _circle(radius, 32)
		"hazard":
			return _ngon(radius, 6, 0.0)
	return PackedVector2Array()


# ---------------------------------------------------------------------------
# Builders — Enemies
# ---------------------------------------------------------------------------

static func _build_enemy(kind: String, opts: Dictionary) -> Node2D:
	var radius := _opt_float(opts, "radius", _enemy_default_radius(kind))
	var base_color := _opt_color(opts, _enemy_default_color(kind))
	var elite := _opt_bool(opts, "elite", false)
	var animated := _opt_bool(opts, "animated", false)
	# 精英：本体只提亮约 10%，身份主要由体型 + 分段琥珀环表达（见 enemy.gd）。
	var color := Palette.scale(base_color, 1.10) if elite else base_color
	if not _opt_bool(opts, "no_assets", false) and AssetGeo.has("enemy_" + kind):
		return _build_enemy_asset(kind, radius, color, elite, animated, opts)
	var pts := _enemy_shape(kind, radius)

	var root := AnimRoot.new()
	root.scale = _opt_scale(opts)

	# 外层柔光
	var halo := _mk_line(pts, Palette.alpha(color, 0.14), 3.8, true)
	halo.z_index = -1
	root.add_child(halo)

	# 暗色填充（约 22% 本体色）
	var fill := _mk_poly(pts, Color(color.r * 0.22, color.g * 0.22, color.b * 0.22, 0.30))
	root.add_child(fill)

	# 主轮廓
	root.add_child(_mk_line(pts, color, 1.9, true))

	# 内构：缓慢旋转的细节线 + 明亮内芯
	var detail := Node2D.new()
	detail.z_index = 1
	root.add_child(detail)
	var detail_line := _mk_line(
			_enemy_detail_points(kind, radius),
			Palette.alpha(Palette.mix(color, Palette.TEXT, 0.16), 0.72),
			1.15, kind == "bomber")
	detail.add_child(detail_line)
	var core := _mk_poly(
			_enemy_core_points(kind, radius),
			Palette.alpha(Palette.mix(color, Palette.ROSE_HOT, 0.55), 0.85))
	detail.add_child(core)

	# Shielder 的正面护盾弧：保留方向性识别的两笔（辉光 + 亮弧），不建扇形填充。
	var shield_glow: Line2D = null
	var shield_line: Line2D = null
	if kind == "shielder":
		var tint := Palette.mix(color, Palette.CYAN_SOFT, 0.30)
		var arc := _arc(radius * 1.45, 1.0, 16)
		shield_glow = _mk_line(arc, Palette.alpha(tint, 0.20), 7.0, false)
		shield_glow.z_index = 1
		root.add_child(shield_glow)
		shield_line = _mk_line(arc, Palette.alpha(tint, 0.95), 2.6, false)
		shield_line.z_index = 2
		root.add_child(shield_line)

	# 精英：分段琥珀环（14 段 + 刻度）
	var aura: Polygon2D = null
	if elite:
		aura = _elite_ring(radius)
		root.add_child(aura)

	if animated:
		root.track_spin(detail, 0.9)
		root.track_pulse(core, 0.10, 2.6)
		if aura != null:
			root.track_spin(aura, -1.7)
		if shield_line != null:
			root.track_spin(shield_glow, 0.9)
			root.track_spin(shield_line, 0.9)
	root.configure(animated)
	return root


# ---------------------------------------------------------------------------
# Builders — Player
# ---------------------------------------------------------------------------

static func _build_player(opts: Dictionary) -> Node2D:
	var radius := _opt_float(opts, "radius", PLAYER_NOMINAL_RADIUS)
	var k := radius / PLAYER_NOMINAL_RADIUS
	var color := _opt_color(opts, Palette.CYAN)
	var custom_color := opts.has("color")
	var shields := clampi(_opt_int(opts, "shields", 0), 0, 3)
	var animated := _opt_bool(opts, "animated", false)
	if not _opt_bool(opts, "no_assets", false) and AssetGeo.has("player_ship"):
		return _build_player_asset(radius, color, custom_color, shields, animated, opts)
	var pts := _player_shape(radius)

	var root := AnimRoot.new()
	root.scale = _opt_scale(opts)

	# 第 1 层：外层柔光
	var glow := _mk_line(pts, Palette.alpha(color, 0.22), 4.6, true)
	glow.z_index = -1
	root.add_child(glow)

	# 暗青填充
	var fill_col := Palette.alpha(color, 0.18) if custom_color \
			else Palette.alpha(Palette.CYAN_FAINT, 0.34)
	var fill := _mk_poly(pts, fill_col)
	fill.z_index = -1
	root.add_child(fill)

	# 第 2 层：主轮廓
	root.add_child(_mk_line(pts, color, 2.1, true))

	# 第 3 层：白青内芯（最亮的一条闭合折线）
	var core_pts := _scaled(PackedVector2Array([
		Vector2(10.0, 0.0), Vector2(3.0, 4.5),
		Vector2(-5.0, 0.0), Vector2(3.0, -4.5),
	]), k)
	root.add_child(_mk_line(
			core_pts,
			Palette.alpha(Palette.mix(Palette.BULLET, Palette.WHITE, 0.50), 0.95),
			1.2, true))

	# 座舱线
	var cockpit_col := Palette.mix(color, Palette.WHITE, 0.30) if custom_color \
			else Palette.CYAN_SOFT
	root.add_child(_mk_line(
			_scaled(PackedVector2Array([Vector2(2.0, 0.0), Vector2(16.0, 0.0)]), k),
			Palette.alpha(cockpit_col, 0.90), 1.3, false))

	# 两个引擎喷口合成一个 Polygon2D（多 face + 顶点色渐变）
	var flames := _player_flames(k)
	root.add_child(flames)

	# 3 层护盾环：默认隐藏，opts.shields 为 1..3 时逐层显示
	var rings: Array[Line2D] = []
	for i in 3:
		var ring := _mk_line(
				_arc((28.0 + 3.0 * float(i)) * k, TAU * 0.43, 36),
				Palette.alpha(Palette.CYAN, 0.55 - 0.12 * float(i)),
				1.15 - 0.15 * float(i), false)
		ring.rotation = float(i) * 1.4
		ring.visible = i < shields
		root.add_child(ring)
		rings.append(ring)

	if animated:
		for i in rings.size():
			if rings[i].visible:
				var dir := 1.0 if i % 2 == 0 else -1.0
				root.track_spin(rings[i], (0.55 + 0.30 * float(i)) * dir)
		root.track_pulse(flames, 0.08, 6.0)
	root.configure(animated)
	return root


# ---------------------------------------------------------------------------
# Builders — Boss
# ---------------------------------------------------------------------------

static func _build_boss(opts: Dictionary) -> Node2D:
	var radius := _opt_float(opts, "radius", BOSS_BASE_RADIUS)
	var k := radius / BOSS_BASE_RADIUS
	var color := _opt_color(opts, Palette.VIOLET)
	var animated := _opt_bool(opts, "animated", false)
	if not _opt_bool(opts, "no_assets", false) and AssetGeo.has("boss"):
		return _build_boss_asset(radius, color, animated, opts)
	var pts := _ngon(radius, 8, PI / 8.0)

	var root := AnimRoot.new()
	root.scale = _opt_scale(opts)

	var halo := _mk_line(pts, Palette.alpha(color, 0.16), 7.0, true)
	halo.z_index = -1
	root.add_child(halo)

	var fill := _mk_poly(pts, Palette.alpha(Palette.scale(color, 0.30), 0.30))
	fill.z_index = -1
	root.add_child(fill)

	root.add_child(_mk_line(pts, color, 3.2, true))

	# 外圈法阵环 + 带缺口的印记环
	var aura := _mk_line(_circle(radius * 1.35, 48), Palette.alpha(color, 0.35), 1.6, true)
	root.add_child(aura)
	var sigil_ring := _mk_line(
			_arc(radius * 1.18, TAU * 0.43, 40),
			Palette.alpha(Palette.VIOLET_DIM, 0.28), 1.0, false)
	root.add_child(sigil_ring)

	# 反向旋转的内环
	var inner_ring := _mk_line(
			_arc(radius * 0.72, TAU * 0.42, 40),
			Palette.alpha(Palette.VIOLET, 0.34), 1.1, false)
	inner_ring.z_index = 1
	root.add_child(inner_ring)

	# 红色内三角 + 白红核心
	root.add_child(_mk_line(_ngon(radius * 0.45, 3, -PI * 0.5), Palette.RED, 2.0, true))
	var core := _mk_poly(
			_ngon(maxf(5.5 * k, 2.0), 10, 0.0),
			Palette.alpha(Palette.mix(Palette.RED, Palette.WHITE, 0.55), 0.95))
	core.z_index = 2
	root.add_child(core)

	if animated:
		root.track_spin(inner_ring, -0.85)
		root.track_spin(sigil_ring, 0.55)
		root.track_pulse(core, 0.10, 2.0)
		root.track_pulse(aura, 0.02, 1.4)
	root.configure(animated)
	return root


# ---------------------------------------------------------------------------
# Builders — Projectiles
# ---------------------------------------------------------------------------

static func _build_bullet_player(opts: Dictionary) -> Node2D:
	var radius := _opt_float(opts, "radius", 5.4)
	var k := radius / 5.4
	var color := _opt_color(opts, Palette.BULLET)
	var custom_color := opts.has("color")
	var animated := _opt_bool(opts, "animated", false)

	var root := AnimRoot.new()
	root.scale = _opt_scale(opts)

	# 锥形尾迹：复用 Fx 的彗星纹理（无环形依赖：fx.gd 不引用 ModelLibrary）
	var tail := Sprite2D.new()
	tail.texture = Fx.bullet_texture()
	tail.scale = Vector2.ONE * (0.72 * k)
	tail.modulate = Palette.alpha(Palette.CYAN_SOFT if not custom_color else color, 0.92)
	root.add_child(tail)

	# 白青亮头：八尖星，生成瞬间的过冲由游戏侧 tween 负责，库内保持静态
	var head := _mk_poly(_star(radius, radius * (1.5 / 5.4), 8, 0.0), color)
	head.position = Vector2(7.0 * k, 0.0)
	root.add_child(head)

	if animated:
		root.track_pulse(head, 0.12, 8.0)
	root.configure(animated)
	return root


static func _build_bullet_enemy(opts: Dictionary) -> Node2D:
	var radius := _opt_float(opts, "radius", 8.0)
	var k := radius / 8.0
	var color := _opt_color(opts, Palette.scale(Palette.RED, 0.95))
	var animated := _opt_bool(opts, "animated", false)
	var pts := _scaled(PackedVector2Array([
		Vector2(-15.0, 0.0), Vector2(-6.0, 0.0), Vector2(0.0, -8.0),
		Vector2(6.0, 0.0), Vector2(0.0, 8.0), Vector2(-6.0, 0.0),
	]), k)

	var root := AnimRoot.new()
	root.scale = _opt_scale(opts)

	var halo := _mk_line(pts, Palette.alpha(Palette.RED_SOFT, 0.15), 4.2, false)
	halo.z_index = -1
	root.add_child(halo)

	# 一条折线同时画 trail 与菱形本体，梯度让尾迹从透明红淡出
	var main := _mk_line(pts, color, 2.2, false)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.12, 0.20, 1.0])
	grad.colors = PackedColorArray([
		Palette.alpha(Palette.RED_SOFT, 0.0),
		Palette.alpha(Palette.RED_SOFT, 0.35),
		color,
		color,
	])
	main.gradient = grad
	root.add_child(main)

	var dot := Sprite2D.new()
	dot.texture = Fx.dot_texture()
	dot.scale = Vector2.ONE * (0.20 * k)
	dot.modulate = Palette.mix(color, Palette.WHITE, 0.72)
	root.add_child(dot)

	if animated:
		root.track_pulse(dot, 0.15, 6.0)
	root.configure(animated)
	return root


# ---------------------------------------------------------------------------
# Builders — Pickup
# ---------------------------------------------------------------------------

static func _build_pickup(opts: Dictionary) -> Node2D:
	var radius := _opt_float(opts, "radius", PICKUP_NOMINAL_RADIUS)
	var k := radius / PICKUP_NOMINAL_RADIUS
	var color := _opt_color(opts, Palette.AMBER)
	var animated := _opt_bool(opts, "animated", false)
	var outer := _pickup_shape(radius)
	var glow_pts := _scaled(outer, 16.0 / 13.0)
	var inner_pts := _scaled(outer, 6.2 / 13.0)

	var root := AnimRoot.new()
	root.scale = _opt_scale(opts)

	var art := Node2D.new()
	root.add_child(art)

	var glow := _mk_line(glow_pts, Palette.alpha(color, 0.12), 4.4, true)
	glow.z_index = -1
	art.add_child(glow)

	art.add_child(_mk_line(outer, Palette.alpha(color, 0.95), 2.0, true))

	var inner := _mk_line(
			inner_pts,
			Palette.alpha(Palette.mix(color, Palette.TEXT, 0.35), 0.65), 1.2, true)
	inner.rotation = PI * 0.25
	art.add_child(inner)

	# 细环脉冲：缓慢呼吸，不抢菱形本体
	var ring := _mk_line(_circle(18.5 * k, 40), Palette.alpha(color, 0.30), 1.0, true)
	art.add_child(ring)

	# 可选字母（不随 art 旋转）
	var letter := _opt_string(opts, "letter", "")
	if letter != "":
		var label := Label.new()
		label.text = letter
		label.position = Vector2(-12.0, -13.0) * k
		label.size = Vector2(24.0, 26.0) * k
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var font_size := maxi(int(round(16.0 * k)), 8)
		label.add_theme_font_size_override("font_size", font_size)
		label.add_theme_color_override("font_color", Palette.TEXT)
		label.add_theme_color_override("font_outline_color", Palette.SHADOW)
		label.add_theme_constant_override("outline_size", maxi(int(round(4.0 * k)), 2))
		root.add_child(label)

	if animated:
		root.track_spin(art, 0.85)
		root.track_pulse(ring, 0.16, 2.6)
	root.configure(animated)
	return root


# ---------------------------------------------------------------------------
# Builders — Support / hazard
# ---------------------------------------------------------------------------

static func _build_drone(opts: Dictionary) -> Node2D:
	var radius := _opt_float(opts, "radius", 7.0)
	var k := radius / 7.0
	var color := _opt_color(opts, Palette.VIOLET)
	var animated := _opt_bool(opts, "animated", false)
	var pts := _scaled(PackedVector2Array([
		Vector2(7.0, 0.0), Vector2(-5.0, 5.0),
		Vector2(-3.0, 0.0), Vector2(-5.0, -5.0),
	]), k)

	var root := AnimRoot.new()
	root.scale = _opt_scale(opts)

	var halo := _mk_line(pts, Palette.alpha(color, 0.14), 3.2, true)
	halo.z_index = -1
	root.add_child(halo)
	root.add_child(_mk_line(pts, Palette.alpha(color, 0.92), 1.6, true))
	var core := _mk_poly(_ngon(1.6 * k, 8, 0.0), Palette.mix(color, Palette.WHITE, 0.30))
	root.add_child(core)

	if animated:
		root.track_pulse(core, 0.15, 4.2)
	root.configure(animated)
	return root


static func _build_missile(opts: Dictionary) -> Node2D:
	var radius := _opt_float(opts, "radius", 8.0)
	var k := radius / 8.0
	var color := _opt_color(opts, Palette.AMBER_SOFT)
	var custom_color := opts.has("color")
	var animated := _opt_bool(opts, "animated", false)
	var pts := _scaled(PackedVector2Array([
		Vector2(8.0, 0.0), Vector2(-4.0, 3.2),
		Vector2(-2.0, 0.0), Vector2(-4.0, -3.2),
	]), k)

	var root := AnimRoot.new()
	root.scale = _opt_scale(opts)

	var halo := _mk_line(pts, Palette.alpha(color, 0.16), 3.4, true)
	halo.z_index = -1
	root.add_child(halo)

	root.add_child(_mk_line(
			_scaled(PackedVector2Array([Vector2(-10.0, 0.0), Vector2(6.0, 0.0)]), k),
			Palette.alpha(color, 0.90), 3.2, false))

	var body := _mk_poly(pts, color if custom_color else Palette.AMBER)
	root.add_child(body)

	if animated:
		root.track_pulse(body, 0.12, 5.0)
	root.configure(animated)
	return root


static func _build_mine(opts: Dictionary) -> Node2D:
	var radius := _opt_float(opts, "radius", 7.0)
	var k := radius / 7.0
	var color := _opt_color(opts, Palette.AMBER)
	var animated := _opt_bool(opts, "animated", false)
	var pts := _scaled(PackedVector2Array([
		Vector2(0.0, -7.0), Vector2(6.0, 0.0),
		Vector2(0.0, 7.0), Vector2(-6.0, 0.0),
	]), k)

	var root := AnimRoot.new()
	root.scale = _opt_scale(opts)

	var halo := _mk_line(pts, Palette.alpha(color, 0.14), 3.6, true)
	halo.z_index = -1
	root.add_child(halo)
	root.add_child(_mk_line(pts, color, 1.6, true))
	root.add_child(_mk_poly(
			_ngon(1.8 * k, 8, 0.0),
			Palette.scale(Palette.RED, 0.95)))

	if animated:
		root.track_pulse(root, 0.12, 9.0)
	root.configure(animated)
	return root


static func _build_orbital(opts: Dictionary) -> Node2D:
	var radius := _opt_float(opts, "radius", 18.0)
	var color := _opt_color(opts, Palette.VIOLET)
	var animated := _opt_bool(opts, "animated", false)

	var root := AnimRoot.new()
	root.scale = _opt_scale(opts)

	var halo := _mk_line(_circle(radius, 32), Palette.alpha(color, 0.12), 4.0, true)
	halo.z_index = -1
	root.add_child(halo)

	# 垂直光柱：辉光 + 白核
	var beam := _mk_line(
			PackedVector2Array([
				Vector2(0.0, -radius * 1.55), Vector2(0.0, radius * 1.55),
			]),
			Palette.alpha(color, 0.50), 2.0, false)
	root.add_child(beam)
	root.add_child(_mk_line(
			PackedVector2Array([
				Vector2(0.0, -radius * 1.15), Vector2(0.0, radius * 1.15),
			]),
			Palette.alpha(Palette.WHITE, 0.55), 1.0, false))

	# 锁定弧 + 中心核心
	var ring := _mk_line(
			_arc(radius * 0.82, TAU * 0.38, 28),
			Palette.alpha(color, 0.75), 1.8, false)
	root.add_child(ring)
	var core := _mk_poly(
			_ngon(maxf(radius * 0.18, 2.0), 8, 0.0),
			Palette.alpha(Palette.mix(color, Palette.WHITE, 0.35), 0.90))
	root.add_child(core)

	if animated:
		root.track_spin(ring, 1.6)
		root.track_pulse(core, 0.15, 4.0)
	root.configure(animated)
	return root


static func _build_well(opts: Dictionary) -> Node2D:
	var radius := _opt_float(opts, "radius", 26.0)
	var color := _opt_color(opts, Palette.VIOLET)
	var animated := _opt_bool(opts, "animated", false)

	var root := AnimRoot.new()
	root.scale = _opt_scale(opts)

	var halo := _mk_line(_circle(radius, 36), Palette.alpha(color, 0.10), 3.8, true)
	halo.z_index = -1
	root.add_child(halo)

	# 带缺口的细环：缓慢旋转，让引力场边界可读
	var ring := _mk_line(
			_arc(radius * 0.92, TAU * 0.41, 40),
			Palette.alpha(color, 0.32), 1.4, false)
	root.add_child(ring)

	var core := _mk_poly(
			_ngon(maxf(radius * 0.17, 2.0), 8, 0.0),
			Palette.alpha(Palette.mix(color, Palette.WHITE, 0.30), 0.85))
	root.add_child(core)

	if animated:
		root.track_spin(ring, 0.85)
		root.track_pulse(core, 0.10, 4.4)
	root.configure(animated)
	return root


static func _build_hazard(opts: Dictionary) -> Node2D:
	var radius := _opt_float(opts, "radius", 30.0)
	var color := _opt_color(opts, Palette.RED_SOFT)
	var animated := _opt_bool(opts, "animated", false)
	var pts := _ngon(radius, 6, 0.0)

	var root := AnimRoot.new()
	root.scale = _opt_scale(opts)

	var halo := _mk_line(pts, Palette.alpha(color, 0.12), 4.2, true)
	halo.z_index = -2
	root.add_child(halo)

	var fill := _mk_poly(pts, Palette.alpha(Palette.RED_DIM, 0.30))
	fill.z_index = -1
	root.add_child(fill)

	root.add_child(_mk_line(pts, Palette.alpha(color, 0.75), 2.0, true))
	var core := _mk_poly(
			_ngon(maxf(radius * (4.0 / 30.0), 2.0), 8, 0.0),
			Palette.alpha(Palette.RED_SOFT, 0.65))
	core.z_index = 1
	root.add_child(core)

	if animated:
		root.track_spin(root, 0.6)
		root.track_pulse(root, 0.05, 6.0)
	root.configure(animated)
	return root


# ---------------------------------------------------------------------------
# Shape helpers (pure geometry)
# ---------------------------------------------------------------------------

static func _enemy_shape(kind: String, radius: float) -> PackedVector2Array:
	match kind:
		"tri":
			return PackedVector2Array([
				Vector2(radius, 0.0),
				Vector2(-radius * 0.62, radius * 0.78),
				Vector2(-radius * 0.18, 0.0),
				Vector2(-radius * 0.62, -radius * 0.78),
			])
		"shielder":
			# 扁平六边形重甲：正面是一条平边
			return PackedVector2Array([
				Vector2(radius * 0.92, radius * 0.50),
				Vector2(0.0, radius * 0.92),
				Vector2(-radius * 0.92, radius * 0.55),
				Vector2(-radius * 0.92, -radius * 0.55),
				Vector2(0.0, -radius * 0.92),
				Vector2(radius * 0.92, -radius * 0.50),
			])
		"bomber":
			# 八尖雷：正反半径交替
			var bp := PackedVector2Array()
			for i in 8:
				var ba := TAU * float(i) / 8.0
				var br := radius if i % 2 == 0 else radius * 0.58
				bp.append(Vector2(cos(ba), sin(ba)) * br)
			return bp
		"orbiter":
			return _star(radius, radius * 0.5, 10, -PI * 0.5)
		"square", "penta":
			var n := 8 if kind == "square" else 10
			var spiky := PackedVector2Array()
			for i in n:
				var a := PI * 0.25 + TAU * float(i) / float(n)
				var r := radius if i % 2 == 0 else radius * 0.72
				spiky.append(Vector2(cos(a), sin(a)) * r)
			return spiky
		"splitter":
			return _ngon(radius, 8, -PI / 8.0)
		"gunner", "layer", "weaver":
			return _ngon(radius, 6, 0.0)
		_:
			return _ngon(radius, 6, 0.0)


static func _player_shape(radius: float) -> PackedVector2Array:
	var k := radius / PLAYER_NOMINAL_RADIUS
	return PackedVector2Array([
		Vector2(26.0, 0.0) * k, Vector2(10.0, 5.0) * k, Vector2(2.0, 15.0) * k,
		Vector2(-8.0, 18.0) * k, Vector2(-12.0, 8.0) * k, Vector2(-10.0, 3.0) * k,
		Vector2(-10.0, -3.0) * k, Vector2(-12.0, -8.0) * k, Vector2(-8.0, -18.0) * k,
		Vector2(2.0, -15.0) * k, Vector2(10.0, -5.0) * k,
	])


static func _pickup_shape(radius: float) -> PackedVector2Array:
	# 游戏内外菱半径 13；标称半径 20 → 13/20 = 0.65。
	var r := radius * 0.65
	var pts := PackedVector2Array()
	for i in 4:
		var a := -PI * 0.5 + PI * 0.5 * float(i)
		pts.append(Vector2(cos(a), sin(a)) * r)
	return pts


static func _enemy_detail_points(kind: String, radius: float) -> PackedVector2Array:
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


static func _enemy_core_points(kind: String, radius: float) -> PackedVector2Array:
	var r := maxf(radius * 0.12, 2.0)
	if kind == "tri" or kind == "bomber":
		return PackedVector2Array([
			Vector2(r * 1.3, 0.0), Vector2(-r * 0.7, r * 0.9), Vector2(-r * 0.7, -r * 0.9),
		])
	return _ngon(r, 8, 0.0)


static func _elite_ring(radius: float) -> Polygon2D:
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

	var aura := Polygon2D.new()
	aura.polygon = verts
	aura.polygons = polys
	aura.color = Palette.alpha(Palette.AMBER_SOFT, 0.30)
	aura.z_index = -1
	return aura


static func _player_flames(k: float) -> Polygon2D:
	var verts := PackedVector2Array()
	var cols := PackedColorArray()
	var polys: Array[PackedInt32Array] = []
	var flame_col := Palette.alpha(Palette.mix(Palette.BULLET, Palette.WHITE, 0.50), 0.95)
	var clear := Palette.alpha(Palette.CYAN_SOFT, 0.0)
	for side in [-1.0, 1.0]:
		var base := Vector2(-10.0, 6.0 * side) * k
		var vi := verts.size()
		verts.append(base + Vector2(0.0, -2.2 * k))
		verts.append(base + Vector2(-9.0 * k, 0.0))
		verts.append(base + Vector2(0.0, 2.2 * k))
		cols.append(flame_col)
		cols.append(clear)
		cols.append(flame_col)
		polys.append(PackedInt32Array([vi, vi + 1, vi + 2]))

	var poly := Polygon2D.new()
	poly.polygon = verts
	poly.polygons = polys
	poly.vertex_colors = cols
	poly.z_index = -1
	return poly


# ---------------------------------------------------------------------------
# Small constructors
# ---------------------------------------------------------------------------

static func _mk_line(points: PackedVector2Array, color: Color, width: float,
		closed := false) -> Line2D:
	var line := Line2D.new()
	line.points = points
	line.closed = closed
	line.width = width
	line.default_color = color
	line.antialiased = true
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	return line


static func _mk_poly(points: PackedVector2Array, color: Color) -> Polygon2D:
	var poly := Polygon2D.new()
	poly.polygon = points
	poly.color = color
	return poly


static func _ngon(radius: float, sides: int, offset := 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in sides:
		var a := offset + TAU * float(i) / float(sides)
		pts.append(Vector2(cos(a), sin(a)) * radius)
	return pts


static func _star(outer: float, inner: float, points: int, offset := 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in points:
		var a := offset + TAU * float(i) / float(points)
		var r := outer if i % 2 == 0 else inner
		pts.append(Vector2(cos(a), sin(a)) * r)
	return pts


static func _circle(radius: float, steps: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in steps:
		var a := TAU * float(i) / float(steps)
		pts.append(Vector2(cos(a), sin(a)) * radius)
	return pts


static func _arc(radius: float, half_angle: float, steps: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in steps + 1:
		var a := -half_angle + (2.0 * half_angle) * float(i) / float(steps)
		pts.append(Vector2(cos(a), sin(a)) * radius)
	return pts


static func _scaled(points: PackedVector2Array, k: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(points.size())
	for i in points.size():
		out[i] = points[i] * k
	return out


# ---------------------------------------------------------------------------
# Defaults
# ---------------------------------------------------------------------------

static func _canonical_id(id: String) -> String:
	if id.begins_with("enemy_"):
		return id
	match id:
		"square", "tri", "penta", "gunner", "orbiter", \
		"splitter", "layer", "weaver", "shielder", "bomber":
			return "enemy_" + id
	return id


static func _is_enemy_kind(kind: String) -> bool:
	match kind:
		"square", "tri", "penta", "gunner", "orbiter", \
		"splitter", "layer", "weaver", "shielder", "bomber":
			return true
	return false


static func _enemy_default_radius(kind: String) -> float:
	match kind:
		"square":
			return 15.0
		"tri":
			return 14.0
		"penta":
			return 27.0
		"gunner":
			return 16.0
		"orbiter":
			return 15.0
		"splitter":
			return 21.0
		"layer":
			return 17.0
		"weaver":
			return 16.0
		"shielder":
			return 20.0
		"bomber":
			return 15.0
	return 15.0


static func _enemy_default_color(kind: String) -> Color:
	if kind == "shielder":
		return Color(0.478, 0.498, 0.612)  # #7A7F9C 钢紫
	return Palette.enemy_shade(_enemy_shade_index(kind))


static func _enemy_shade_index(kind: String) -> int:
	match kind:
		"square":
			return 0
		"tri":
			return 1
		"penta":
			return 2
		"gunner":
			return 3
		"orbiter":
			return 4
		"splitter":
			return 5
		"layer":
			return 6
		"weaver":
			return 7
		"bomber":
			return 9
	return 0


static func _entry(id: String, name: String, category: String,
		tags: PackedStringArray, role: String, nodes: int, animated := true) -> Dictionary:
	return {
		"id": id,
		"name": name,
		"category": category,
		"tags": tags,
		"role": role,
		"nodes": nodes,
		"animated": animated,
	}


# ---------------------------------------------------------------------------
# opts helpers
# ---------------------------------------------------------------------------

static func _opt_float(opts: Dictionary, key: String, fallback: float) -> float:
	var v: Variant = opts.get(key, null)
	if v is float or v is int:
		return float(v)
	return fallback


static func _opt_int(opts: Dictionary, key: String, fallback: int) -> int:
	var v: Variant = opts.get(key, null)
	if v is int or v is float:
		return int(v)
	return fallback


static func _opt_bool(opts: Dictionary, key: String, fallback: bool) -> bool:
	var v: Variant = opts.get(key, fallback)
	if v is bool:
		return v
	return bool(v)


static func _opt_color(opts: Dictionary, fallback: Color) -> Color:
	var v: Variant = opts.get("color", null)
	if v is Color:
		return v
	return fallback


static func _opt_string(opts: Dictionary, key: String, fallback: String) -> String:
	var v: Variant = opts.get(key, fallback)
	if v is String:
		return v
	return fallback


static func _opt_scale(opts: Dictionary) -> Vector2:
	var v: Variant = opts.get("scale", 1.0)
	if v is Vector2:
		return v
	if v is float or v is int:
		return Vector2.ONE * float(v)
	return Vector2.ONE


# ---------------------------------------------------------------------------
# Animation root
#
# 只在 opts.animated 时启用 _process；静态模型 set_process(false)，零每帧开销。
# 动画只有两类：节点自转、均匀缩放脉动（不重建任何几何）。
# ---------------------------------------------------------------------------

class AnimRoot extends Node2D:
	var spinners: Array[Node2D] = []
	var spin_rates := PackedFloat32Array()
	var pulsers: Array[Node2D] = []
	var pulse_bases := PackedVector2Array()
	var pulse_amps := PackedFloat32Array()
	var pulse_rates := PackedFloat32Array()
	var _t := 0.0

	func track_spin(node: Node2D, rate: float) -> void:
		spinners.append(node)
		spin_rates.append(rate)

	func track_pulse(node: Node2D, amplitude: float, rate: float) -> void:
		pulsers.append(node)
		pulse_bases.append(node.scale)
		pulse_amps.append(amplitude)
		pulse_rates.append(rate)

	func configure(enabled: bool) -> void:
		set_process(enabled)

	func _process(delta: float) -> void:
		_t += delta
		for i in spinners.size():
			spinners[i].rotation += spin_rates[i] * delta
		for i in pulsers.size():
			var k := 1.0 + pulse_amps[i] * sin(_t * pulse_rates[i] + float(i) * 1.7)
			pulsers[i].scale = pulse_bases[i] * k

# ---------------------------------------------------------------------------
# Blender-authored asset builders (AssetGeometry + ModelArt)
# ---------------------------------------------------------------------------

static func _asset_fill(id: String, radius: float, color: Color, alpha: float) -> Polygon2D:
	var pts := PackedVector2Array()
	for p in AssetGeo.fill(id):
		pts.append(p * radius)
	var poly := Polygon2D.new()
	poly.polygon = pts
	poly.color = Palette.alpha(color, alpha)
	return poly


static func _asset_art(id: String, radius: float, color: Color,
		width := 1.9) -> Node2D:
	# Thin line work + a faint glow. The gallery observes these models through
	# a zoomed SubViewport, so fat lines and a wide halo merge all 20 loops into
	# a solid silhouette; 1.0-1.6px plus a 55% halo keeps the hatching readable.
	var art = ModelArtScript.new()
	art.setup(id, radius, color, {
		"width": width,
		"glow_width": width * 0.55,
		"glow_color": Palette.alpha(color, 0.10),
		"fill_color": Color(0.0, 0.0, 0.0, 0.0),
	})
	art.z_index = 0
	return art


static func _add_shield_arcs(root: Node2D, color: Color, radius: float) -> Array:
	var tint := Palette.mix(color, Palette.CYAN_SOFT, 0.30)
	var arc := _arc(radius * 1.45, 1.0, 16)
	var glow := _mk_line(arc, Palette.alpha(tint, 0.20), 7.0, false)
	glow.z_index = 1
	root.add_child(glow)
	var line := _mk_line(arc, Palette.alpha(tint, 0.95), 2.6, false)
	line.z_index = 2
	root.add_child(line)
	return [glow, line]


static func _build_enemy_asset(kind: String, radius: float, color: Color,
		elite: bool, animated: bool, opts: Dictionary) -> Node2D:
	var id := "enemy_" + kind
	# Build bigger than the gameplay radius so the gallery camera zooms out
	# instead of blowing the line widths up into a filled silhouette.
	var ar := radius * 1.45
	var root := AnimRoot.new()
	root.scale = _opt_scale(opts)
	var fill := _asset_fill(id, ar, Palette.scale(color, 0.16), 0.52)
	fill.z_index = -1
	root.add_child(fill)
	root.add_child(_asset_art(id, ar, color, 1.15))
	var core := _mk_poly(_enemy_core_points(kind, ar),
			Palette.alpha(Palette.mix(color, Palette.ROSE_HOT, 0.55), 0.85))
	core.z_index = 1
	root.add_child(core)
	var shield_parts := []
	if kind == "shielder":
		shield_parts = _add_shield_arcs(root, color, ar)
	var aura: Polygon2D = null
	if elite:
		aura = _elite_ring(ar)
		root.add_child(aura)
	if animated:
		root.track_pulse(core, 0.08, 2.6)
		if aura != null:
			root.track_spin(aura, -1.7)
		for part in shield_parts:
			root.track_spin(part as Node2D, 0.9)
	root.configure(animated)
	return root


static func _build_player_asset(radius: float, color: Color, custom_color: bool,
		shields: int, animated: bool, opts: Dictionary) -> Node2D:
	# Same reasoning as enemies: a 2x world radius keeps the gallery camera
	# honest, and a near-navy fill makes the cyan hatching the subject.
	var ar := radius * 2.0
	var k := ar / PLAYER_NOMINAL_RADIUS
	var root := AnimRoot.new()
	root.scale = _opt_scale(opts)
	var fill_col := color if custom_color else Palette.mix(Palette.BG,
			Palette.CYAN_FAINT, 0.20)
	var fill := _asset_fill("player_ship", ar, fill_col,
			0.20 if custom_color else 0.68)
	fill.z_index = -1
	root.add_child(fill)
	root.add_child(_asset_art("player_ship", ar, color, 1.0))
	var flames := _player_flames(k)
	root.add_child(flames)
	var rings: Array[Line2D] = []
	for i in 3:
		var ring := _mk_line(
				_arc((28.0 + 3.0 * float(i)) * k, TAU * 0.43, 36),
				Palette.alpha(Palette.CYAN, 0.55 - 0.12 * float(i)),
				1.15 - 0.15 * float(i), false)
		ring.rotation = float(i) * 1.4
		ring.visible = i < shields
		root.add_child(ring)
		rings.append(ring)
	if animated:
		for i in rings.size():
			if rings[i].visible:
				var dir := 1.0 if i % 2 == 0 else -1.0
				root.track_spin(rings[i], (0.55 + 0.30 * float(i)) * dir)
		root.track_pulse(flames, 0.08, 6.0)
	root.configure(animated)
	return root


static func _build_boss_asset(radius: float, color: Color, animated: bool,
		opts: Dictionary) -> Node2D:
	var ar := radius * 1.5
	var k := ar / BOSS_BASE_RADIUS
	var root := AnimRoot.new()
	root.scale = _opt_scale(opts)
	var fill := _asset_fill("boss", ar, Palette.scale(color, 0.16), 0.55)
	fill.z_index = -1
	root.add_child(fill)
	root.add_child(_asset_art("boss", ar, color, 1.7))
	var aura := _mk_line(_circle(ar * 1.35, 48),
			Palette.alpha(color, 0.35), 1.6, true)
	root.add_child(aura)
	var sigil_ring := _mk_line(_arc(ar * 1.18, TAU * 0.43, 40),
			Palette.alpha(Palette.VIOLET_DIM, 0.28), 1.0, false)
	root.add_child(sigil_ring)
	var inner_ring := _mk_line(_arc(ar * 0.72, TAU * 0.42, 40),
			Palette.alpha(Palette.VIOLET, 0.34), 1.1, false)
	inner_ring.z_index = 1
	root.add_child(inner_ring)
	var tri := _mk_line(_ngon(ar * 0.45, 3, -PI * 0.5), Palette.RED, 2.0, true)
	root.add_child(tri)
	var core := _mk_poly(_ngon(maxf(5.5 * k, 2.0), 10, 0.0),
			Palette.alpha(Palette.mix(Palette.RED, Palette.WHITE, 0.55), 0.95))
	core.z_index = 2
	root.add_child(core)
	if animated:
		root.track_spin(inner_ring, -0.85)
		root.track_spin(sigil_ring, 0.55)
		root.track_pulse(core, 0.10, 2.0)
		root.track_pulse(aura, 0.02, 1.4)
	root.configure(animated)
	return root

