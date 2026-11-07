extends Node2D

# 飞船残影：高速移动时留下的轮廓，快速淡出。
# 用一次性构建的 Line2D 只改 modulate.a，不再每帧重建几何。

var pts := PackedVector2Array()
var color := Color(0.45, 1.7, 2.2)
var life := 0.0
var dur := 0.42


func setup(points: PackedVector2Array, col: Color) -> void:
	pts = points
	color = col


func _ready() -> void:
	var line := Line2D.new()
	var closed := PackedVector2Array(pts)
	if pts.size() > 0:
		closed.append(pts[0])
	line.points = closed
	line.width = 2.0
	line.default_color = Color(color.r, color.g, color.b, 0.55)
	line.antialiased = true
	add_child(line)


func _process(delta: float) -> void:
	life += delta
	if life >= dur:
		queue_free()
		return
	modulate.a = 1.0 - life / dur
