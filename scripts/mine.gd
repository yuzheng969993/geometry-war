extends Node2D

# 感应地雷：布下后短暂待机，敌人靠近即引爆。
# 由技能 MINE FIELD 提供。

# 预期收益：每颗地雷每 0.1s 一次动态 call("nearest_enemy") 的字符串查找 +
# Variant 打包改为静态绑定调用；最多 12 颗雷时每秒省下约 120 次动态派发。
# （全敌人扫描本身仍在 game.nearest_enemy 内，邻域索引需要 game.gd 支持。）
const GameScript := preload("res://scripts/game.gd")

var game: GameScript
var dmg := 10
var arm := 0.45
var life := 16.0
var color := Color(2.4, 1.6, 0.5)
var t := 0.0
var check_t := 0.0


func setup(g: GameScript, pos: Vector2, damage: int, col: Color) -> void:
	game = g
	position = pos
	dmg = damage
	color = col
	z_index = 1


func _ready() -> void:
	var line := Line2D.new()
	line.points = PackedVector2Array([
		Vector2(0.0, -7.0), Vector2(6.0, 0.0), Vector2(0.0, 7.0), Vector2(-6.0, 0.0),
	])
	line.closed = true
	line.width = 1.6
	line.default_color = color
	line.antialiased = true
	add_child(line)
	var core := Polygon2D.new()
	var cp := PackedVector2Array()
	for i in 8:
		var a := TAU * float(i) / 8.0
		cp.append(Vector2(cos(a), sin(a)) * 1.8)
	core.polygon = cp
	core.color = Color(1.8, 1.4, 0.8)
	add_child(core)


func _process(delta: float) -> void:
	t += delta
	life -= delta
	arm -= delta
	scale = Vector2.ONE * (1.0 + 0.12 * sin(t * 9.0))
	if arm > 0.0:
		return
	if life <= 0.0:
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
