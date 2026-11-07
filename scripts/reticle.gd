extends Node2D

# 自动索敌的锁定框：四个旋转的弧段 + 中心点。

var radius := 26.0
var color := Color(0.6, 2.2, 2.6, 0.85)
var t := 0.0
var tick := 0


func _process(delta: float) -> void:
	t += delta
	rotation += delta * 0.9
	# 预期收益：queue_redraw 从 60Hz 降到 30Hz，几何重建次数减半；
	# 旋转由节点变换每帧完成，视觉无差别。
	tick += 1
	if tick % 2 == 0:
		queue_redraw()


func _draw() -> void:
	for i in 4:
		var a0 := TAU * float(i) / 4.0
		draw_arc(Vector2.ZERO, radius, a0, a0 + 0.55, 10, color, 2.0, true)
	draw_circle(Vector2.ZERO, 1.6, Color(color.r, color.g, color.b, 0.9))
