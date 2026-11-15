extends Node2D

# 环绕无人机：绕着玩家转，自动朝最近的敌人开火。
# 由技能 ORBIT SENTRY 提供，等级 = 数量。

# 预期收益：每次开火省下 2 次动态 call(...) 派发（nearest_enemy / spawn_bullet），
# 目标位置改走 Node2D 静态属性；无人机数量 ≤3、开火 ≤1.3 次/s，属于稳定减量。
const GameScript := preload("res://scripts/game.gd")

var game: GameScript
var player: Node2D
var angle := 0.0
var fire_t := 0.0
var orbit_r := 64.0
var spin := 2.1
var dmg := 4
var interval := 0.75
var burst := 1
var color := Palette.VIOLET


func setup(g: GameScript, p: Node2D, a: float, r: float, damage := 4,
		fire_interval := 0.75, burst_count := 1) -> void:
	game = g
	player = p
	angle = a
	orbit_r = r
	dmg = damage
	interval = fire_interval
	burst = burst_count
	z_index = 2


func _ready() -> void:
	var pts := PackedVector2Array([
		Vector2(7.0, 0.0), Vector2(-5.0, 5.0), Vector2(-3.0, 0.0), Vector2(-5.0, -5.0),
	])
	# 外层柔光：给小型无人机一点厚度
	var halo := Line2D.new()
	halo.points = pts
	halo.closed = true
	halo.width = 3.2
	halo.default_color = Palette.alpha(color, 0.14)
	halo.antialiased = true
	halo.z_index = -1
	add_child(halo)

	var line := Line2D.new()
	line.points = pts
	line.closed = true
	line.width = 1.6
	line.default_color = Palette.alpha(color, 0.92)
	line.antialiased = true
	add_child(line)
	var core := Polygon2D.new()
	var cp := PackedVector2Array()
	for i in 8:
		var a := TAU * float(i) / 8.0
		cp.append(Vector2(cos(a), sin(a)) * 1.6)
	core.polygon = cp
	core.color = Palette.mix(Palette.VIOLET, Palette.WHITE, 0.30)
	add_child(core)

	# VISUAL V9（playtest #7）：发光机身光斑 + 引擎尾焰粒子。
	# ADD 混合的 glow 垫在多边形下面，小型无人机读作"悬浮的发光体"
	# 而不是"一个小三角线框"。
	var glow := Sprite2D.new()
	glow.texture = preload("res://scripts/fx.gd").glow_texture()
	var gm := CanvasItemMaterial.new()
	gm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = gm
	glow.modulate = Palette.alpha(color, 0.30)
	glow.scale = Vector2.ONE * 0.5
	glow.z_index = -2
	add_child(glow)
	var tw := glow.create_tween()
	tw.set_loops()
	tw.tween_property(glow, "modulate:a", 0.42, 0.7) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(glow, "modulate:a", 0.22, 0.7) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	var exhaust := CPUParticles2D.new()
	exhaust.position = Vector2(-5.0, 0.0)
	exhaust.amount = 8
	exhaust.lifetime = 0.24
	exhaust.local_coords = false
	exhaust.direction = Vector2.LEFT
	exhaust.spread = 30.0
	exhaust.gravity = Vector2.ZERO
	exhaust.initial_velocity_min = 10.0
	exhaust.initial_velocity_max = 40.0
	exhaust.scale_amount_min = 0.03
	exhaust.scale_amount_max = 0.07
	exhaust.color = Palette.alpha(color, 0.42)
	exhaust.texture = preload("res://scripts/fx.gd").dot_texture()
	exhaust.z_index = -3
	add_child(exhaust)


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	angle += delta * spin
	global_position = player.global_position + Vector2(cos(angle), sin(angle)) * orbit_r
	rotation = angle + PI * 0.5
	fire_t -= delta
	if fire_t > 0.0:
		return
	var e: Node2D = game.nearest_enemy(global_position, 520.0) as Node2D
	if e != null:
		fire_t = interval
		var d: Vector2 = (e.position - global_position).normalized()
		for k in burst:
			var off := (float(k) - float(burst - 1) * 0.5) * 0.11
			# 第 5 个参数 no_crit=true：无人机子弹不继承玩家暴击
			game.spawn_bullet(global_position + d.rotated(off) * 10.0,
					d.rotated(off), dmg, 0, true)
	else:
		fire_t = 0.2
