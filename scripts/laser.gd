extends Node2D

# 旋转激光：先细线预警，然后高亮扫过整个竞技场，命中玩家造成一次伤害。
#
# VISUAL V4 "Refined Neon"：
#   - 预警 = 暗红细线 + 两端脉冲点（不闪屏）；
#   - 激活 = 红色外束 + 细白热芯，启动的 80ms 内芯线额外闪一下，
#     用"线"的亮度制造危险感，不做全屏闪白；
#   - 方向/端点在 setup() 缓存，_draw 不重复算 cos/sin。
# 1.05s 预警窗口与伤害判定保持不变。

const WARN := 1.05
const ACTIVE := 0.42
const FADE := 0.18

const PEAK_BRIGHT := 1.9
const PEAK_MATTE := 1.2

var game: Node
var player: Node2D
var angle := 0.0
var t := 0.0
# 保留 color 供外部读取；实际绘制固定用危险红（敌人伤害来源）。
var color := Palette.RED_SOFT

var _dir := Vector2.RIGHT
var _a := Vector2.ZERO
var _b := Vector2.ZERO
var _warn := Color()
var _beam := Color()
var _white := Color()


static func _max_channel(c: Color) -> float:
	return maxf(c.r, maxf(c.g, c.b))


static func _fit(c: Color, peak: float) -> Color:
	var m := _max_channel(c)
	if m > peak and m > 0.0:
		var k := peak / m
		return Color(c.r * k, c.g * k, c.b * k, c.a)
	return c


static func _white_at(peak: float) -> Color:
	var m := _max_channel(Palette.WHITE)
	if m <= 0.0:
		return Palette.WHITE
	var k := peak / m
	return Color(Palette.WHITE.r * k, Palette.WHITE.g * k, Palette.WHITE.b * k, 1.0)


func setup(g: Node, p: Node2D, a: float, col := Palette.RED_SOFT) -> void:
	game = g
	player = p
	angle = a
	color = col
	position = Vector2(640.0, 360.0)
	_dir = Vector2(cos(angle), sin(angle))
	_a = -_dir * 920.0
	_b = _dir * 920.0
	_warn = _fit(Palette.RED_SOFT, PEAK_MATTE)
	_beam = _fit(Palette.RED, PEAK_BRIGHT)
	_white = _white_at(1.75)


func _process(delta: float) -> void:
	t += delta

	if t >= WARN and t < WARN + ACTIVE and player != null and is_instance_valid(player):
		if player.alive and player.invuln <= 0.0:
			var d: Vector2 = player.position - position
			if absf(d.cross(_dir)) < 12.0:
				game.player_hit()

	queue_redraw()
	if t >= WARN + ACTIVE + FADE:
		queue_free()


func _draw() -> void:
	if t < WARN:
		var k := t / WARN
		# 预警线：宽淡光晕 + 暗红细线，1s 内渐亮
		draw_line(_a, _b, Color(_warn.r, _warn.g, _warn.b, 0.03 + 0.05 * k), 16.0, true)
		draw_line(_a, _b, Color(_warn.r, _warn.g, _warn.b, 0.10 + 0.20 * k), 1.8, true)
		var pulse := 0.5 + 0.5 * sin(t * 24.0)
		draw_circle(_a, 3.0 + 1.5 * pulse, Color(_warn.r, _warn.g, _warn.b, 0.60))
		draw_circle(_b, 3.0 + 1.5 * pulse, Color(_warn.r, _warn.g, _warn.b, 0.60))
	elif t < WARN + ACTIVE:
		# 激活光束：宽光晕 + 红色外束 + 细白芯
		var w := 3.4 * (0.80 + 0.20 * sin(t * 60.0))
		draw_line(_a, _b, Color(_beam.r, _beam.g, _beam.b, 0.06), 24.0, true)
		draw_line(_a, _b, Color(_beam.r, _beam.g, _beam.b, 0.14), 10.0, true)
		draw_line(_a, _b, Color(_beam.r, _beam.g, _beam.b, 0.50), w, true)
		var strike := clampf(1.0 - (t - WARN) / 0.08, 0.0, 1.0)
		draw_line(_a, _b, Color(_white.r, _white.g, _white.b, 0.34 * strike + 0.22),
				maxf(w * 0.30, 1.1), true)
	else:
		var k := clampf((t - WARN - ACTIVE) / FADE, 0.0, 1.0)
		var w := 4.2 * (1.0 - k)
		draw_line(_a, _b, Color(_beam.r, _beam.g, _beam.b, 0.60 * (1.0 - k)), w, true)
