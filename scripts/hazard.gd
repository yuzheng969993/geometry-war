extends Node2D

# 地面危险区：会布场的敌人留下的一块灼热几何，站在里面会扣血。
# 属于 "hazard" 组，自动试玩的躲避 bot 会主动绕开。

var game: Node
var radius := 30.0
var color := Color(2.4, 1.2, 0.5)
var life := 5.0
var t := 0.0
var line: Line2D


func setup(g: Node, col: Color, duration := 5.0) -> void:
	game = g
	color = col
	life = duration


func _ready() -> void:
	add_to_group("hazard")

	line = Line2D.new()
	var pts := PackedVector2Array()
	for i in 6:
		var a := TAU * float(i) / 6.0
		pts.append(Vector2(cos(a), sin(a)) * 30.0)
	line.points = pts
	line.closed = true
	line.width = 2.0
	line.default_color = Color(color.r, color.g, color.b, 0.8)
	line.antialiased = true
	add_child(line)

	var fill := Polygon2D.new()
	fill.polygon = pts
	fill.color = Color(color.r * 0.18, color.g * 0.18, color.b * 0.18, 0.35)
	add_child(fill)
	z_index = -1


func _process(delta: float) -> void:
	t += delta
	life -= delta
	if Engine.get_process_frames() % 2 == 1:
		return

	var k := clampf(life / 1.0, 0.0, 1.0)
	modulate.a = 0.45 + 0.55 * k
	rotation += delta * 0.6
	scale = Vector2.ONE * (1.0 + 0.05 * sin(t * 6.0))
	if life <= 0.0:
		queue_free()


func _exit_tree() -> void:
	if game != null and game.has_method("remove_hazard"):
		game.call("remove_hazard", self)
