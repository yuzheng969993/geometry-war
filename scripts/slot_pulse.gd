extends Node2D

# 技能槽换装短脉冲：三个同心八边形依次亮起再熄灭，错开 0.06s。
# 错峰在单节点内完成，不生成子节点；0.30s；几何每 2 帧重建。
# draw 开销：3 环 × 2 通道 + 1 个中心点 = 7 次，低于 12 的上限。
# process_mode = ALWAYS：暂停菜单里点技能槽时也能播放。
# 并发由 Fx.slot_pulse() 的 fx_slot 预算控制。
#
# VISUAL V4 "Refined Neon"：半径收小到 12/21/30，核心线 1.3px，
# 单一强调色；中心白点压到 0.30，避免菜单里出现"闪一下"的大亮斑。

const RADII := [12.0, 21.0, 30.0]
const STAGGER := 0.06
const RING_DUR := 0.17
const DUR := 0.30
const PEAK_BRIGHT := 1.9
const PEAK_MATTE := 1.2

var color := Palette.CYAN
var life := 0.0
var tick := 0

var _hot := Color()
var _white := Color()
var _pts := PackedVector2Array()


static func _max_channel(c: Color) -> float:
	return maxf(c.r, maxf(c.g, c.b))


static func _peak_for(c: Color) -> float:
	return PEAK_BRIGHT if _max_channel(c) > 0.9 else PEAK_MATTE


static func _fit(c: Color, peak: float) -> Color:
	var m := _max_channel(c)
	if m > peak and m > 0.0:
		var k := peak / m
		return Color(c.r * k, c.g * k, c.b * k, c.a)
	return c


static func _hot_color(c: Color, peak: float) -> Color:
	var h := c.lerp(Palette.WHITE, 0.22)
	var m := _max_channel(h)
	if m <= 0.0:
		return h
	var target := minf(peak, maxf(m * 1.25, _max_channel(c) * 1.15))
	var k := target / m
	return Color(h.r * k, h.g * k, h.b * k, 1.0)


static func _white_at(peak: float) -> Color:
	var m := _max_channel(Palette.WHITE)
	if m <= 0.0:
		return Palette.WHITE
	var k := peak / m
	return Color(Palette.WHITE.r * k, Palette.WHITE.g * k, Palette.WHITE.b * k, 1.0)


func setup(col: Color) -> void:
	var peak := _peak_for(col)
	var base := _fit(col, peak)
	color = base
	_hot = _hot_color(base, peak)
	_white = _white_at(peak)
	_pts.resize(9)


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
		for j in 8:
			var ang := TAU * float(j) / 8.0 + rot
			_pts[j] = Vector2(cos(ang), sin(ang)) * r
		_pts[8] = _pts[0]
		# 每环 2 通道：细柔光 + 亮核心线
		draw_polyline(_pts, Color(color.r, color.g, color.b, fade * 0.18), 2.6, false)
		draw_polyline(_pts, Color(_hot.r, _hot.g, _hot.b, fade), 1.3, false)

	# 中心余晖（1 draw）：只给一个很小的 Bloom 锚点
	var core := clampf(1.0 - life / DUR, 0.0, 1.0)
	if core > 0.0:
		draw_circle(Vector2.ZERO, 1.0 + 1.8 * core,
				Color(_white.r, _white.g, _white.b, core * core * 0.30))
