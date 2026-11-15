class_name EnemyBullet
extends Node2D

# 敌方弹幕：Boss / gunner / weaver 发射，命中玩家造成一次伤害。
#
# V8 性能两连改：
#  1) 原先每颗弹在 _ready 里新建 5 个 CanvasItem 子节点 + 2 个 Gradient。
#     波 18 同时 100+ 颗弹时就是上千个节点，是"弹幕一多就卡一下"的主因。
#     现在整颗弹是一个节点、零子节点。
#  2) 弹体（白色描边 + 红色主体 + 亮白弹芯）在首次使用时烘焙成一张 96x32
#     贴图，运行时只有 2 次 draw（贴图 + 加法光晕）。原先描边/柔晕/主体
#     各是一条抗锯齿 polyline，单颗就是 5 次 draw；100 颗 = 500 draw calls。
#
# 伤害判定本来就在 game.gd 的物理循环里手动做，所以不需要 Area2D 与 hazard 组。

const Fx := preload("res://scripts/fx.gd")
const ARENA := Rect2(0.0, 0.0, 720.0, 1280.0)

# 贴图坐标系：像素 (PAD_X, PAD_Y) 对应弹体局部原点 (0, 0)。
const TEX_W := 96
const TEX_H := 32
const PAD_X := 56.0
const PAD_Y := 16.0

static var _bolt_tex: Texture2D = null
static var _pts: PackedVector2Array = PackedVector2Array()
static var _glow_tex: Texture2D = null
static var _glow_col := Color()

var velocity := Vector2.ZERO
var game: Node
var life := 4.0
var radius := 9.5
var t := 0.0
var phase := 0.0
# 呼吸闪烁每 2 帧更新一次：alpha 变化幅度小，人眼看不出 30Hz 的差值，
# 但省掉一半的 sin() + Color 构造（100 颗弹时这是每帧 100 次 float 运算）。
var _pulse_accum := 0.0


static func _ensure_shared() -> void:
	if _bolt_tex != null:
		return
	# 弹体比 V5 更长、更宽：22px 的尾迹在 1600×900 下只相当于一根细针，
	# 现在 34px 尾迹 + 亮白弹芯，余光也能捕捉到红色危险点。
	_pts = PackedVector2Array([
		Vector2(-34.0, 0.0), Vector2(-10.0, 0.0), Vector2(0.0, -7.6),
		Vector2(8.2, 0.0), Vector2(0.0, 7.6), Vector2(-10.0, 0.0),
	])
	# 敌弹配色（playtest：原纯红在密集弹幕下扎眼，与敌人品红机体色相打架）。
	# 改为暖橙：在红与琥珀之间，既保持"危险=暖色"的直觉，又与品红机体
	# 和我方青色弹丸形成清晰的三色分离。HDR 上限压到 1.4，避免密集时叠加成
	# 一片白。光晕 alpha 从 0.50 降到 0.36，减小"红雾"的体积感。
	var danger := Color(1.25, 0.42, 0.16, 1.0)
	_glow_col = Color(danger.r, danger.g, danger.b, 0.36)
	_glow_tex = Fx.glow_texture()
	_bolt_tex = _bake_bolt(danger)


## 把「描边 + 渐变弹体 + 弹芯」烘焙成一张 RGBA 贴图。只在首次发射时执行一次。
static func _bake_bolt(danger: Color) -> Texture2D:
	var outline := Palette.mix(Palette.RED_SOFT, Palette.WHITE, 0.60)
	var img := Image.create(TEX_W, TEX_H, false, Image.FORMAT_RGBA8)
	for py in TEX_H:
		for px in TEX_W:
			var p := Vector2(float(px) - PAD_X, float(py) - PAD_Y)
			# 与多边形边界的距离：决定描边带
			var d := _poly_distance(p, _pts)
			var inside := _point_in_poly(p, _pts)
			var col := Color(0.0, 0.0, 0.0, 0.0)
			if inside:
				# 主体：沿 -x 方向衰减成尾迹（与旧的 Gradient 同构）
				var k := clampf((p.x + 34.0) / 26.0, 0.0, 1.0)
				var body := Palette.alpha(Palette.RED_SOFT, 0.10 + 0.62 * k)
				col = danger.lerp(body, 0.35)
			# 描边带：距离边界 3.0px 内的外侧 + 内侧一半。
			# Playtest feedback: "dense bullet patterns make my eyes swim". The
			# bolts were red-on-magenta with a thin rim, so at 40+ on screen they
			# merged into the enemy glow and the background nebula. A wider, near
			# white rim gives every bolt a hard edge that separates it from any
			# hue behind it, whatever the theme.
			if d < 3.0:
				var w := clampf(1.0 - d / 3.0, 0.0, 1.0)
				col = col.lerp(Palette.alpha(outline, 0.52),
						w * (0.62 if inside else 0.95))
			# 弹芯：更大更亮的白点，读作"这是会伤害你的东西"
			var core := clampf(1.0 - p.length() / 7.0, 0.0, 1.0)
			if core > 0.0:
				col = col.lerp(Palette.mix(danger, Palette.WHITE, 0.94),
						core * core)
			img.set_pixel(px, py, col)
	# 线性过滤让旋转后的边缘不发锯齿（贴图本身就是 1x，不需要 mipmap）
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _point_in_poly(p: Vector2, poly: PackedVector2Array) -> bool:
	var inside := false
	var n := poly.size()
	var j := n - 1
	for i in n:
		var a := poly[i]
		var b := poly[j]
		if (a.y > p.y) != (b.y > p.y):
			var x_cross := a.x + (p.y - a.y) / (b.y - a.y) * (b.x - a.x)
			if p.x < x_cross:
				inside = not inside
		j = i
	return inside


static func _poly_distance(p: Vector2, poly: PackedVector2Array) -> float:
	var best := INF
	var n := poly.size()
	for i in n:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var ab := b - a
		var len_sq := ab.length_squared()
		var t := 0.0
		if len_sq > 0.0001:
			t = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
		best = minf(best, p.distance_squared_to(a + ab * t))
	return sqrt(best)


func _ready() -> void:
	# 敌弹永远画在敌人与背景之上，避免密集战斗里被机体遮住。
	z_index = 3
	_ensure_shared()
	rotation = velocity.angle()
	# 每颗弹错开呼吸相位：整屏弹幕不会同频闪烁成一片。
	phase = randf() * TAU


func _physics_process(delta: float) -> void:
	position += velocity * delta * (game.slow_mul if game != null else 1.0)
	life -= delta
	# 呼吸闪烁：静止画面里也能靠时间维度把敌弹从背景噪点里拉出来。
	# 只改 modulate，不重建任何几何。30Hz 更新（隔帧）——见 _pulse_accum。
	t += delta
	_pulse_accum += delta
	if _pulse_accum >= 0.033:
		_pulse_accum = 0.0
		var pulse := 0.90 + 0.16 * sin(t * 18.0 + phase)
		modulate = Color(1.0, 1.0, 1.0, pulse)
	if life <= 0.0 or not ARENA.grow(40.0).has_point(position):
		queue_free()


func _draw() -> void:
	# 加法光晕：一个 draw_texture_rect 代替 Sprite2D 子节点。
	# Tighter halo: the old 92x58 wash was the main source of the "red fog"
	# when dozens of bolts overlapped.
	draw_texture_rect(_glow_tex, Rect2(-34.0, -21.0, 68.0, 42.0), false, _glow_col)
	# 烘焙好的弹体（描边/主体/弹芯都在里面）。
	draw_texture_rect(_bolt_tex, Rect2(-PAD_X, -PAD_Y, TEX_W, TEX_H), false, Color.WHITE)


func _exit_tree() -> void:
	if game != null and game.has_method("remove_enemy_bullet"):
		game.call("remove_enemy_bullet", self)
