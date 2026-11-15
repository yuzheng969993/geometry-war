extends Node2D

# 感应地雷：布下后短暂待机，敌人靠近即引爆。
# 由技能 MINE FIELD 提供。
#
# VISUAL V9（playtest #7）：从 Line2D 菱形重制为发光感应场。
# 三层叠加：外层呼吸感应场（glow 脉冲）+ 菱形警示框（保留读形）+ 炽热核心。

# 预期收益：每颗地雷每 0.1s 一次动态 call("nearest_enemy") 的字符串查找 +
# Variant 打包改为静态绑定调用；最多 12 颗雷时每秒省下约 120 次动态派发。
# （全敌人扫描本身仍在 game.nearest_enemy 内，邻域索引需要 game.gd 支持。）
const GameScript := preload("res://scripts/game.gd")
const Fx := preload("res://scripts/fx.gd")

var game: GameScript
var dmg := 10
var arm := 0.45
var life := 16.0
var color := Palette.AMBER
var t := 0.0
var check_t := 0.0

var field: Sprite2D
var core_glow: Sprite2D
var armed := false


@warning_ignore("unused_parameter")
func setup(g: GameScript, pos: Vector2, damage: int, col: Color) -> void:
	game = g
	position = pos
	dmg = damage
	# 预警色由色板固定为 amber（col 参数保留以兼容现有调用）
	color = Palette.AMBER
	z_index = 1


func _glow_add(col: Color, a: float, sc: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Fx.glow_texture()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	s.material = m
	s.modulate = Color(col.r, col.g, col.b, a)
	s.scale = Vector2.ONE * sc
	add_child(s)
	return s


func _ready() -> void:
	var pts := PackedVector2Array([
		Vector2(0.0, -7.0), Vector2(6.0, 0.0), Vector2(0.0, 7.0), Vector2(-6.0, 0.0),
	])

	# 外层发光感应场：布下时从 0 展开，待机时呼吸脉冲（读作"感应范围"）
	field = _glow_add(Palette.alpha(color, 1.0), 0.0, 0.4)
	var tw := field.create_tween()
	tw.tween_property(field, "scale", Vector2.ONE * 2.6, 0.30) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# 菱形警示框：保留读形（这是"地雷"的符号），细线 + 暗填充
	var line := Line2D.new()
	line.points = pts
	line.closed = true
	line.width = 1.6
	line.default_color = color
	line.antialiased = true
	add_child(line)
	var core := Polygon2D.new()
	core.polygon = pts
	core.color = Palette.alpha(Palette.scale(color, 0.5), 0.55)
	add_child(core)

	# 炽热核心：中央亮斑，武装完成时点亮
	core_glow = _glow_add(Palette.mix(color, Palette.WHITE, 0.4), 0.0, 0.55)


func _process(delta: float) -> void:
	t += delta
	life -= delta
	arm -= delta
	scale = Vector2.ONE * (1.0 + 0.06 * sin(t * 7.0))
	# 感应场呼吸：武装前后频率不同（武装后更急促 = 危险）
	var pulse := 0.5 + 0.5 * sin(t * (14.0 if armed else 5.0))
	if field != null:
		field.modulate.a = 0.10 + 0.10 * pulse
		field.scale = Vector2.ONE * (2.4 + 0.35 * pulse)
	if core_glow != null:
		core_glow.modulate.a = 0.55 + 0.35 * pulse
	if arm > 0.0:
		return
	if not armed:
		armed = true
	if life <= 0.0:
		# 超时自毁：小型自爆，视觉上有"哑火熄灭"的收尾
		Fx.burst(game, position, color, 8, 180.0, 2.5)
		queue_free()
		return
	check_t -= delta
	if check_t > 0.0:
		return
	check_t = 0.1
	var e: Node = game.nearest_enemy(position, 48.0)
	if e != null:
		game.mine_boom(position, dmg)
		queue_free()
