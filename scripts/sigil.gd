extends Node2D

# BOSS 脚下的法阵：双环 + 旋转六边形 + 刻度线，颜色随阶段变化。

var radius := 90.0
var color := Color(2.6, 0.7, 0.45)
var t := 0.0
var tick := 0


func setup(r: float, col: Color) -> void:
	radius = r
	color = col


func set_color(col: Color) -> void:
	color = col


func _process(delta: float) -> void:
	t += delta
	# 预期收益：BOSS 场景下几何重建 60Hz → 30Hz，且两条整圆弧 144 段 → 72 段，
	# 每次 _draw 的线段数约降为原来 1/4（其余是少量 draw_line）。
	tick += 1
	if tick % 2 == 0:
		queue_redraw()


func _draw() -> void:
	var base := Color(color.r, color.g, color.b, 0.30)
	var dim := Color(color.r, color.g, color.b, 0.16)

	# 整圆两条：36 段/条（合计 72 段，原先 72+72=144），1px 线宽下几乎看不出差别。
	draw_arc(Vector2.ZERO, radius * 1.35, 0.0, TAU, 36, base, 1.2, true)
	draw_arc(Vector2.ZERO, radius * 1.18, 0.0, TAU, 36, dim, 1.0, true)

	# 旋转六边形
	for i in 6:
		var a0 := t * 0.6 + TAU * float(i) / 6.0
		var a1 := a0 + TAU / 6.0
		draw_line(Vector2(cos(a0), sin(a0)) * radius,
				Vector2(cos(a1), sin(a1)) * radius, base, 1.6, true)

	# 反向刻度
	for i in 12:
		var a2 := -t * 0.9 + TAU * float(i) / 12.0
		draw_line(Vector2(cos(a2), sin(a2)) * radius * 1.20,
				Vector2(cos(a2), sin(a2)) * radius * 1.45, dim, 1.2, true)

	# 内层三角
	for i in 3:
		var a3 := -t * 1.3 + TAU * float(i) / 3.0
		var a4 := a3 + TAU / 3.0
		draw_line(Vector2(cos(a3), sin(a3)) * radius * 0.55,
				Vector2(cos(a4), sin(a4)) * radius * 0.55, dim, 1.4, true)
