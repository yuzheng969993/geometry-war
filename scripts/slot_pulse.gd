extends Node2D

# 技能槽换装短脉冲：三个同心八边形依次亮起再熄灭，错开 0.06s。
# 错峰在单节点内完成，不生成子节点；0.30s；几何每 2 帧重建。
# draw 开销：3 环 × 2 通道 + 1 个中心点 = 7 次，低于 12 的上限。
# process_mode = ALWAYS：暂停菜单里点技能槽时也能播放。
# 并发由 Fx.slot_pulse() 的 fx_slot 预算控制。

const RADII := [15.0, 27.0, 39.0]
const STAGGER := 0.06
const RING_DUR := 0.17
const DUR := 0.30

var color := Color(1, 1, 1)
var life := 0.0
var tick := 0


func setup(col: Color) -> void:
	color = col


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	life += delta
	tick += 1
	if tick % 2 == 0:
		queue_redraw()
	if life >= DUR:
		queue_free()


func _draw() -> void:
	# HDR 提亮但不越过 2.6 上限
	var hot := Color(
		minf(color.r * 1.25, 2.6),
		minf(color.g * 1.25, 2.6),
		minf(color.b * 1.25, 2.6))
	for i in 3:
		var lt := life - STAGGER * float(i)
		if lt < 0.0 or lt >= RING_DUR:
			continue
		var k := clampf(lt / RING_DUR, 0.0, 1.0)
		# 快起亮（25ms 内到峰值）再衰减，避免"慢慢淡入"的拖沓
		var fade := clampf(lt / 0.025, 0.0, 1.0) * (1.0 - k) * (1.0 - k)
		var r := float(RADII[i]) * lerpf(0.86, 1.08, k)
		# 相邻两环反向微转，亮起时有一点"咬合"感
		var rot := 0.22 * float(i) * (1.0 - k) * (1.0 if i % 2 == 0 else -1.0)
		var pts := PackedVector2Array()
		for j in 8:
			var ang := TAU * float(j) / 8.0 + rot
			pts.append(Vector2(cos(ang), sin(ang)) * r)
		pts.append(pts[0])
		# 每环 2 通道：柔光 + 亮线
		draw_polyline(pts, Color(color.r, color.g, color.b, fade * 0.35), 4.2, false)
		draw_polyline(pts, Color(hot.r, hot.g, hot.b, fade), 1.6, false)

	# 中心余晖（1 draw）：随总时长收束
	var core := clampf(1.0 - life / DUR, 0.0, 1.0)
	if core > 0.0:
		draw_circle(Vector2.ZERO, 1.0 + 2.4 * core,
				Color(1.0, 1.0, 1.0, core * core * 0.80))
