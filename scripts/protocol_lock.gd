extends Node2D

# 协议/换装"锁定盖章"：多边形从 1.6R 快速收拢到 0.6R，带顶点抖动 + 反向内环，
# 收拢途中中心十字闪一下。和 ring.gd 的向外扩散相反——这是"往里扣"，
# 读作确认/盖章，而不是爆炸。
# 生命周期 0.35s；几何每 2 帧重建一次；draw <= 6 次；单节点无子节点。
# process_mode = ALWAYS：暂停菜单里换装时也能播放。
# 并发由 Fx.protocol_lock() 的 fx_lock 预算控制。

const BASE_R := 44.0

var color := Color(1, 1, 1)
var sides := 6
var dur := 0.35
var life := 0.0
var tick := 0
var rot := 0.0
var jitter: Array[float] = []


func setup(col: Color, n := 6) -> void:
	color = col
	sides = maxi(n, 3)
	for i in sides:
		jitter.append(randf_range(0.94, 1.06))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	life += delta
	tick += 1
	# 转速随收拢一起衰减，停下来时正好"落印"
	rot += 3.0 * (1.0 - clampf(life / maxf(dur, 0.001), 0.0, 1.0)) * delta
	if tick % 2 == 0:
		queue_redraw()
	if life >= dur:
		queue_free()


func _draw() -> void:
	var t := clampf(life / maxf(dur, 0.001), 0.0, 1.0)
	# 前段收得快、尾段阻尼，末端再回弹一丝，像印章压下去又弹起
	var lock := 1.0 - pow(1.0 - t, 3.4)
	var r := BASE_R * lerpf(1.6, 0.6, lock)
	if t > 0.58:
		r *= 1.0 - 0.055 * sin((t - 0.58) / 0.42 * PI)
	var fade := 1.0 - t * t * t
	# HDR 提亮但不越过 2.6 上限
	var hot := Color(
		minf(color.r * 1.22, 2.6),
		minf(color.g * 1.22, 2.6),
		minf(color.b * 1.22, 2.6), fade)

	var n := sides
	var outer := PackedVector2Array()
	for i in n:
		var ang := TAU * float(i) / float(n) + rot
		outer.append(Vector2(cos(ang), sin(ang)) * r * jitter[i])
	outer.append(outer[0])
	# 外圈：宽柔光 + 细亮线（2 draw）
	draw_polyline(outer, Color(hot.r, hot.g, hot.b, fade * 0.30), 6.0 * fade + 1.5, false)
	draw_polyline(outer, hot, 1.4 + 1.6 * fade, false)

	# 反向内环，和 ring.gd 的形状语言保持一致（1 draw）
	var inner := PackedVector2Array()
	for i in n:
		var ang := -TAU * float(i) / float(n) - rot * 1.7 + 0.35
		inner.append(Vector2(cos(ang), sin(ang)) * r * 0.60 * jitter[(i + 2) % n])
	inner.append(inner[0])
	draw_polyline(inner, Color(color.r, color.g, color.b, fade * 0.50), 1.2, false)

	# 中心十字闪：峰值落在收缩后段，确认"扣上了"（1 draw）
	var ct := clampf(t / 0.45, 0.0, 1.0)
	var ca := ct * pow(1.0 - t, 1.2) * 0.95
	var cross := lerpf(26.0, 8.0, lock)
	draw_multiline(PackedVector2Array([
		Vector2(-cross, 0.0), Vector2(cross, 0.0),
		Vector2(0.0, -cross), Vector2(0.0, cross),
	]), Color(1.0, 1.0, 1.0, ca), 2.0, false)

	# 45° 短十字，让十字更像一个"印记"（1 draw）
	var d := cross * 0.55
	draw_multiline(PackedVector2Array([
		Vector2(-d, -d), Vector2(d, d),
		Vector2(-d, d), Vector2(d, -d),
	]), Color(hot.r, hot.g, hot.b, ca * 0.55), 1.2, false)

	# 中心余晖（1 draw）
	draw_circle(Vector2.ZERO, 2.0 + 3.5 * ca, Color(1.0, 1.0, 1.0, ca * 0.85))
