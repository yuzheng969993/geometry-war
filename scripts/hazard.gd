extends Node2D

# 地面危险区：会布场的敌人留下的一块灼热几何，站在里面会扣血。
# 属于 "hazard" 组，自动试玩的躲避 bot 会主动绕开。
#
# V5 FX pass: the old bright rotating hexagon read as another enemy outline
# when several overlapped. It is now a planted heat patch: soft additive glow,
# low-alpha fill, one thin broken ring and rising embers. The silhouette is a
# circle, so three patches no longer turn into a stack of hard polygons.

const Fx := preload("res://scripts/fx.gd")

var game: Node
var radius := 30.0
var color := Palette.RED_SOFT
var life := 5.0
var t := 0.0
var line: Line2D
var outer: Line2D
var glow: Sprite2D
var core: Polygon2D


@warning_ignore("unused_parameter")
func setup(g: Node, col: Color, duration := 5.0) -> void:
	game = g
	# 危险区统一 RED_SOFT 低 alpha；col 参数保留以兼容现有调用
	color = Palette.RED_SOFT
	life = duration


func _ready() -> void:
	add_to_group("hazard")

	# Additive heat haze under the patch.
	glow = Sprite2D.new()
	glow.texture = Fx.glow_texture()
	var gm := CanvasItemMaterial.new()
	gm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = gm
	glow.scale = Vector2.ONE * 1.15
	glow.modulate = Color(color.r, color.g, color.b, 0.16)
	glow.z_index = -3
	add_child(glow)

	var pts := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 6:
		var a := TAU * float(i) / 6.0
		pts.append(Vector2(cos(a), sin(a)) * radius)
		inner.append(Vector2(cos(a), sin(a)) * radius * 0.62)

	var fill := Polygon2D.new()
	fill.polygon = pts
	fill.color = Palette.alpha(Palette.RED_DIM, 0.20)
	fill.z_index = -2
	add_child(fill)

	# One thin broken ring (not a closed hex): reads as a containment field.
	outer = Line2D.new()
	var rpts := PackedVector2Array()
	var steps := 30
	for i in steps + 1:
		var a := TAU * 0.80 * float(i) / float(steps)
		rpts.append(Vector2(cos(a), sin(a)) * (radius + 5.0))
	outer.points = rpts
	outer.width = 1.0
	outer.default_color = Palette.alpha(color, 0.28)
	outer.antialiased = true
	outer.z_index = -1
	add_child(outer)

	line = Line2D.new()
	line.points = inner
	line.closed = true
	line.width = 1.1
	line.default_color = Palette.alpha(color, 0.42)
	line.antialiased = true
	add_child(line)

	core = Polygon2D.new()
	var cp := PackedVector2Array()
	for i in 8:
		var ca := TAU * float(i) / 8.0
		cp.append(Vector2(cos(ca), sin(ca)) * 3.2)
	core.polygon = cp
	core.color = Palette.alpha(Palette.RED_SOFT, 0.55)
	core.z_index = 1
	add_child(core)

	# A few embers rising out of the patch; one particle system per hazard is
	# cheap because hazard count is low and the budget is capped at 6.
	var embers := CPUParticles2D.new()
	embers.amount = 5
	embers.lifetime = 0.75
	embers.preprocess = 0.7
	embers.local_coords = false
	embers.direction = Vector2.UP
	embers.spread = 26.0
	embers.gravity = Vector2(0.0, -14.0)
	embers.initial_velocity_min = 6.0
	embers.initial_velocity_max = 24.0
	embers.scale_amount_min = 0.03
	embers.scale_amount_max = 0.07
	embers.color = Palette.alpha(Palette.RED_SOFT, 0.36)
	embers.texture = Fx.dot_texture()
	embers.z_index = 1
	add_child(embers)

	z_index = -1


func _process(delta: float) -> void:
	t += delta
	life -= delta
	if Engine.get_process_frames() % 2 == 1:
		return

	var k := clampf(life / 1.0, 0.0, 1.0)
	modulate.a = 0.35 + 0.65 * k
	rotation += delta * 0.22
	scale = Vector2.ONE * (1.0 + 0.035 * sin(t * 5.2))
	if glow != null:
		glow.modulate.a = 0.10 + 0.09 * (0.5 + 0.5 * sin(t * 4.0))
	if core != null:
		core.scale = Vector2.ONE * (0.85 + 0.35 * absf(sin(t * 6.0)))
	if life <= 0.0:
		queue_free()


func _exit_tree() -> void:
	if game != null and game.has_method("remove_hazard"):
		game.call("remove_hazard", self)
