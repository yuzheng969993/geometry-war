extends Node2D

# 自动索敌的锁定框：低 alpha 的细 cyan 索敌弧 + 仅在真正锁定时出现的
# amber 角标 + 一个极小的中心点。整体保持"从属"于目标，不做全屏染色。
#
# 注意：player.gd 仍会把 color 设成较高 alpha（0.85）。这里在绘制时把
# alpha 收敛到 <= 0.45（V4 要求 0.35~0.45），视觉上永远保持纤细克制。

var radius := 26.0
var color := Palette.alpha(Palette.CYAN_SOFT, 0.40)
var lock_color := Palette.alpha(Palette.AMBER_SOFT, 0.75)
# 由外部（未来可由 player.gd / game.gd）控制是否真正锁定；
# 当前 reticle 只在存在目标时显示，因此默认 true。
var locked := true
var t := 0.0
var tick := 0


func _process(delta: float) -> void:
	t += delta
	rotation += delta * 0.8
	# 30Hz 重绘即可：旋转由节点变换完成，视觉无差别。
	tick += 1
	if tick % 2 == 0:
		queue_redraw()


func _draw() -> void:
	# 索敌外弧：4 段 1px cyan 弧，alpha 上限 0.45。
	var ring := Palette.alpha(color, minf(color.a, 0.45))
	for i in 4:
		var a0 := TAU * float(i) / 4.0
		draw_arc(Vector2.ZERO, radius, a0, a0 + 0.48, 10, ring, 1.0, true)

	# 锁定角标：只有 locked 时才出现，细 amber 短弧。
	if locked:
		var la := minf(lock_color.a, 0.78)
		var lc := Palette.alpha(lock_color, la)
		for i in 4:
			var a0 := TAU * (float(i) + 0.5) / 4.0
			draw_arc(Vector2.ZERO, radius - 4.0, a0 - 0.13, a0 + 0.13, 8,
					lc, 1.0, true)

	# 中心点：极小、低 alpha，只做瞄准参照。
	draw_circle(Vector2.ZERO, 1.1, Palette.alpha(Palette.CYAN_SOFT, 0.55))
