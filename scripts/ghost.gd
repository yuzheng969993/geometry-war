extends Node2D

# 飞船残影：高速移动时留下的轮廓，快速淡出。
# 用一次性构建的 Line2D 只改 modulate.a，不再每帧重建几何。
# Quiet Neon：残影固定走 CYAN_SOFT，alpha 上限 0.34，线宽 1.6，存续 0.34s。

const PEAK := 1.3
const GHOST_ALPHA := 0.18

var pts := PackedVector2Array()
var color := Palette.CYAN_SOFT
var life := 0.0
var dur := 0.22


static func _calm(c: Color, peak := PEAK) -> Color:
	var m := maxf(c.r, maxf(c.g, c.b))
	if m > peak and m > 0.0:
		var k := peak / m
		return Color(c.r * k, c.g * k, c.b * k, c.a)
	return c


func setup(points: PackedVector2Array, col: Color) -> void:
	pts = points
	# 我方残影属于次级层：统一压到 CYAN_SOFT 色相，避免跟敌人抢色相。
	color = _calm(col)
	var cyan := Palette.CYAN_SOFT
	var lum := (color.r + color.g + color.b) / 3.0
	var k := clampf(lum / 1.2, 0.35, 1.0)
	color = Color(cyan.r * k, cyan.g * k, cyan.b * k, 1.0)


func _ready() -> void:
	var line := Line2D.new()
	var closed := PackedVector2Array(pts)
	if pts.size() > 0:
		closed.append(pts[0])
	line.points = closed
	line.width = 1.6
	line.default_color = Color(color.r, color.g, color.b, GHOST_ALPHA)
	line.antialiased = true
	add_child(line)


func _process(delta: float) -> void:
	life += delta
	if life >= dur:
		queue_free()
		return
	modulate.a = 1.0 - life / dur
