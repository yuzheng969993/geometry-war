extends Area2D

# 掉落道具：在场上漂浮旋转，靠近玩家会被吸附，碰到即拾取。
# 种类：rapid 射速 / multi 多重弹 / shield 护盾 / mult 倍率 / life 额外命

const Fx := preload("res://scripts/fx.gd")
const ARENA := Rect2(0.0, 0.0, 720.0, 1280.0)

var kind := "rapid"
var game: Node
var player
var color := Palette.TEXT
var letter := "?"
var visual: Node2D
var ring: Line2D
var label: Label
var glyph: Control = null   # 图标或字母的载体：浮动动画统一作用于它，避免 null 访问
var glow: Sprite2D
var orbits: Array[Sprite2D] = []
var vel := Vector2.ZERO
var t := 0.0
# 掉落物不再定时消失（playtest #6）：改成缓慢下坠，未拾取时一直落到
# 屏幕最底才消失。不再用 life 倒计时。
var vy := 0.0          # 下落垂直速度
var taken := false
const FALL_GRAVITY := 90.0
const FALL_TERMINAL := 150.0


func setup(k: String, g: Node, p: Node2D) -> void:
	kind = k
	game = g
	player = p
	# Quiet Neon：拾取只在 cyan / amber / violet / mint 四色内编码，不再彩虹
	match kind:
		"rapid":
			color = Palette.CYAN
			letter = "R"
		"multi":
			color = Palette.AMBER
			letter = "M"
		"shield":
			color = Palette.CYAN_SOFT
			letter = "S"
		"life":
			color = Palette.MINT
			letter = "+"
		"mult":
			color = Palette.VIOLET
			letter = "x"
		"damage":
			color = Palette.AMBER
			letter = "D"
		"pierce":
			color = Palette.VIOLET
			letter = "P"
		"velocity":
			color = Palette.CYAN_SOFT
			letter = "V"
		"skill":
			color = Palette.VIOLET
			letter = "K"
		"bomb":
			color = Palette.AMBER
			letter = "B"
		"drone":
			color = Palette.VIOLET
			letter = "D"
		"chain":
			color = Palette.CYAN
			letter = "C"
		"lightning":
			color = Palette.AMBER_SOFT
			letter = "L"


func _ready() -> void:
	add_to_group("pickup")
	collision_layer = 8
	collision_mask = 1
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 16.0
	cs.shape = sh
	add_child(cs)
	area_entered.connect(_on_area_entered)

	visual = Node2D.new()
	add_child(visual)

	# 柔光底 + 两颗环绕光点：让掉落物在密集弹幕里仍有“值得追”的视觉重量。
	glow = Sprite2D.new()
	glow.texture = Fx.glow_texture()
	var gm := CanvasItemMaterial.new()
	gm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = gm
	glow.scale = Vector2.ONE * 0.92
	glow.modulate = Color(color.r, color.g, color.b, 0.24)
	glow.z_index = -1
	visual.add_child(glow)
	for i in 2:
		var mote := Sprite2D.new()
		mote.texture = Fx.glow_texture()
		mote.material = gm
		mote.scale = Vector2.ONE * 0.13
		mote.position = Vector2(20.0, 0.0).rotated(PI * float(i))
		mote.modulate = Color(color.r, color.g, color.b, 0.80)
		visual.add_child(mote)
		orbits.append(mote)

	var pts := PackedVector2Array()
	var gpts := PackedVector2Array()
	var ipts := PackedVector2Array()
	for i in 4:
		var a := PI * 0.5 * float(i) - PI * 0.5
		pts.append(Vector2(cos(a), sin(a)) * 13.0)
		gpts.append(Vector2(cos(a), sin(a)) * 16.0)
		ipts.append(Vector2(cos(a), sin(a)) * 6.2)

	# 外层柔光菱形
	var glow := Line2D.new()
	glow.points = gpts
	glow.closed = true
	glow.width = 4.4
	glow.default_color = Palette.alpha(color, 0.12)
	glow.antialiased = true
	glow.z_index = -1
	visual.add_child(glow)

	# 外菱形 + 旋转 45° 的内菱形（内圈即 glyph 的取景框）
	var line := Line2D.new()
	line.points = pts
	line.closed = true
	line.width = 2.0
	line.default_color = Palette.alpha(color, 0.95)
	line.antialiased = true
	visual.add_child(line)

	var inner := Line2D.new()
	inner.points = ipts
	inner.closed = true
	inner.width = 1.2
	inner.default_color = Palette.alpha(Palette.mix(color, Palette.TEXT, 0.35), 0.65)
	inner.antialiased = true
	inner.rotation = PI * 0.25
	visual.add_child(inner)

	# 细环脉冲：缓慢呼吸，不抢拾取菱形本体
	ring = Line2D.new()
	var rpts := PackedVector2Array()
	for i in 40:
		var ra := TAU * float(i) / 40.0
		rpts.append(Vector2(cos(ra), sin(ra)) * 18.5)
	ring.points = rpts
	ring.closed = true
	ring.width = 1.0
	ring.default_color = Palette.alpha(color, 0.30)
	ring.antialiased = true
	visual.add_child(ring)

	# CYBERPUNK ART V1：优先用生图图标替换字母；缺图时保留字母版本。
	# 图标缩到 24px 后细节会糊，所以这里只取"轮廓可辨"的粗笔画图标，
	# 而且**替换**字母而非并列——菱形内宽只有 13px 半径，塞不下两个标记。
	var icon := ArtLibrary.pickup_icon(kind)
	if icon != null:
		var icon_rect := TextureRect.new()
		icon_rect.texture = icon
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.size = Vector2(22, 22)
		icon_rect.position = Vector2(-11.0, -11.0)
		icon_rect.set_meta("base_y", -11.0)
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# 图标本身已是霓虹色；乘上拾取物的颜色做统一身份。
		icon_rect.modulate = Palette.mix(Palette.WHITE, color, 0.55)
		add_child(icon_rect)
		glyph = icon_rect
	else:
		label = Label.new()
		label.text = letter
		label.position = Vector2(-12.0, -13.0)
		label.set_meta("base_y", -13.0)
		label.size = Vector2(24.0, 26.0)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 16)
		# 字母用近白主文字色，颜色身份交给外圈菱形，避免小字号 HDR 发光
		label.add_theme_color_override("font_color", Palette.TEXT)
		label.add_theme_color_override("font_outline_color", Palette.SHADOW)
		label.add_theme_constant_override("outline_size", 4)
		add_child(label)
		glyph = label

	scale = Vector2(0.2, 0.2)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE, 0.22) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Fx.ring(game, position, color, 30.0, 0.35, 4, 3.4)


func _process(delta: float) -> void:
	t += delta
	visual.rotation += delta * 0.85
	var pulse := 1.0 + 0.06 * sin(t * 4.0)
	visual.scale = Vector2(pulse, pulse)
	visual.position.y = sin(t * 2.0) * 2.2
	# glyph 可能是图标也可能是字母；用载体引用，避免 label 为 null 时的报错。
	if glyph != null:
		glyph.position.y = glyph.get_meta("base_y", -13.0) + sin(t * 2.0) * 1.4
	if ring != null:
		var rp := 0.5 + 0.5 * sin(t * 2.6)
		ring.scale = Vector2.ONE * (1.0 + 0.16 * rp)
		ring.modulate.a = 0.45 + 0.55 * rp
	if glow != null:
		var gp := 0.5 + 0.5 * sin(t * 3.1 + 0.4)
		glow.scale = Vector2.ONE * (0.82 + 0.20 * gp)
		glow.modulate.a = 0.18 + 0.14 * gp
	for i in orbits.size():
		var mote := orbits[i]
		var mp := 0.5 + 0.5 * sin(t * 4.2 + float(i) * PI)
		mote.scale = Vector2.ONE * (0.09 + 0.06 * mp)
		mote.modulate.a = 0.35 + 0.55 * mp

	if taken:
		return

	# 磁力吸附优先：进入范围后不再下坠，直接飞向玩家。
	if player != null and is_instance_valid(player):
		var to: Vector2 = player.position - position
		var magnet: float = player.magnet_range
		if to.length() < magnet:
			vel = vel.move_toward(to.normalized() * 430.0, 1100.0 * delta)
			position += vel * delta
			return
	# 未吸附：缓慢下坠（重力加速到终端速度），落到屏幕底才消失。
	vy = minf(vy + FALL_GRAVITY * delta, FALL_TERMINAL)
	position.y += vy * delta
	if position.y > ARENA.end.y + 40.0:
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	if taken or not area.is_in_group("player"):
		return
	taken = true
	game.collect_pickup.call_deferred(kind, position)
	queue_free.call_deferred()
