extends Node2D

# 引力场：持续吸附范围内的敌人并造成周期伤害。
# 由技能 GRAVITY WELL 提供。
#
# VISUAL V9（playtest #7）：从 Line2D 缺口环重制为三层发光漩涡 + 内吸粒子。
# 外光/中光/内核三层 glow 拉伸旋转，速度不同速度形成"引力拖拽"感；
# CPUParticles2D 从场缘向中心内吸，读作"被吸进去"而不是"画了个圈"。

const Fx := preload("res://scripts/fx.gd")
const GameScript := preload("res://scripts/game.gd")
const TICK := 0.25

var game: GameScript
var dmg := 10
var radius := 260.0
var dur := 1.4
var t := 0.0
var tick := 0.0
var color := Palette.VIOLET

var swirl_outer: Sprite2D
var swirl_mid: Sprite2D
var swirl_core: Sprite2D
var inhale: CPUParticles2D


func setup(g: GameScript, pos: Vector2, damage: int, r: float, d: float) -> void:
	game = g
	position = pos
	dmg = damage
	radius = r
	dur = d
	z_index = 1


func _glow_add(col: Color, a: float, sc: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Fx.glow_texture()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	s.material = m
	s.modulate = Color(col.r, col.g, col.b, a)
	s.scale = sc
	add_child(s)
	return s


func _ready() -> void:
	add_to_group("skill_well")
	# 三层漩涡：外光最大最淡（场域），中光中速（拖拽），内核最亮（奇点）
	swirl_outer = _glow_add(color, 0.10, Vector2.ONE * (radius / 26.0))
	swirl_mid = _glow_add(color, 0.16, Vector2.ONE * (radius / 34.0))
	swirl_core = _glow_add(Palette.mix(color, Palette.WHITE, 0.35), 0.5,
			Vector2.ONE * (radius / 52.0))
	# 内吸粒子：从场缘向中心飞，边飞边缩，读作"被吸进去"
	inhale = CPUParticles2D.new()
	inhale.amount = 26
	inhale.lifetime = 1.1
	inhale.local_coords = false
	inhale.texture = Fx.spark_texture()
	inhale.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	inhale.emission_sphere_radius = radius
	# 粒子朝中心：direction 固定向外 + 负初速，或用 tangential+radial 组合。
	# CPUParticles2D 的 radial_acceleration 负值即是向心吸力。
	inhale.radial_acceleration = -radius * 1.5
	inhale.initial_velocity_min = 30.0
	inhale.initial_velocity_max = 80.0
	inhale.scale_amount_min = 0.08
	inhale.scale_amount_max = 0.28
	inhale.color = Palette.alpha(color, 0.6)
	inhale.z_index = 2
	add_child(inhale)


func _process(delta: float) -> void:
	t += delta
	# 三层不同速旋转：外层慢、内层快，形成"引力拖拽"的差速
	if swirl_outer != null:
		swirl_outer.rotation += delta * 0.5
		swirl_outer.modulate.a = 0.08 + 0.05 * sin(t * 2.6)
	if swirl_mid != null:
		swirl_mid.rotation -= delta * 1.1
		swirl_mid.modulate.a = 0.13 + 0.06 * sin(t * 3.4 + 1.0)
	if swirl_core != null:
		swirl_core.rotation += delta * 2.2
		var cs := radius / 52.0 * (1.0 + 0.12 * sin(t * 4.4))
		swirl_core.scale = Vector2.ONE * cs
		swirl_core.modulate.a = 0.42 + 0.16 * sin(t * 5.2)
	tick -= delta
	if tick <= 0.0:
		# game.well_tick 单趟遍历同时做吸附与伤害：0.25s 节奏下总遍历次数
		# 与原来 0.5s 调两个接口相同，但引力场 DPS 回到原值。
		tick = TICK
		game.well_tick(position, radius, dmg, 240.0)
	if t >= dur:
		# 收尾：三层快速收缩淡出
		var tw := create_tween()
		tw.set_parallel(true)
		for s in [swirl_outer, swirl_mid, swirl_core]:
			tw.tween_property(s, "scale", s.scale * 0.2, 0.22)
			tw.tween_property(s, "modulate:a", 0.0, 0.24)
		if inhale != null:
			inhale.emitting = false
		tw.chain().tween_callback(queue_free)
		set_process(false)
