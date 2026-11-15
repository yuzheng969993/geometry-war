extends Node2D

# 追踪导弹：锁定一个敌人，转向追踪并在接触时小范围爆炸。
# 由技能 HOMING SWARM 提供。

const GameScript := preload("res://scripts/game.gd")
const BossScript := preload("res://scripts/boss.gd")
const Fx := preload("res://scripts/fx.gd")

var game: GameScript
var target: Node2D = null
# 预期收益：每发导弹每帧省 2 次动态属性 get（alive / radius）。
# 目标类型在锁定/换目标时缓存一次：普通敌人走 Enemy 静态属性，
# BOSS 没有 class_name，用 preload 出来的脚本类型做静态访问。
# radius 在锁定时缓存（敌我半径在 setup 后不再变化），热路径零属性查找。
var target_enemy: Enemy = null
var target_boss: BossScript = null
var target_radius := 15.0
var dmg := 8
var velocity := Vector2.ZERO
var speed := 560.0
var life := 2.4
var color := Palette.AMBER_SOFT


func setup(g: GameScript, from: Vector2, tgt: Node, damage: int) -> void:
	game = g
	position = from
	_set_target(tgt)
	dmg = damage
	velocity = Vector2.RIGHT.rotated(randf() * TAU) * speed * 0.45
	rotation = velocity.angle()
	z_index = 2


func _set_target(t: Node) -> void:
	target = t as Node2D
	target_enemy = t as Enemy
	target_boss = t as BossScript
	if target_enemy != null:
		target_radius = target_enemy.radius
	elif target_boss != null:
		target_radius = target_boss.radius
	else:
		target_radius = 15.0


func _target_alive() -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if target_enemy != null:
		return target_enemy.alive
	if target_boss != null:
		return target_boss.alive
	return true


func _ready() -> void:
	var body_pts := PackedVector2Array([
		Vector2(8.0, 0.0), Vector2(-4.0, 3.2), Vector2(-2.0, 0.0), Vector2(-4.0, -3.2),
	])

	# 外层柔光：导弹本体的一层深度
	var halo := Line2D.new()
	halo.points = body_pts
	halo.closed = true
	halo.width = 3.4
	halo.default_color = Palette.alpha(color, 0.16)
	halo.antialiased = true
	halo.z_index = -1
	add_child(halo)

	var trail := Line2D.new()
	trail.points = PackedVector2Array([Vector2(-10.0, 0.0), Vector2(6.0, 0.0)])
	trail.width = 3.2
	trail.default_color = Palette.alpha(color, 0.90)
	trail.antialiased = true
	add_child(trail)
	var core := Polygon2D.new()
	core.polygon = body_pts
	core.color = Palette.AMBER
	add_child(core)

	# Small additive exhaust motes; local_coords=false so the trail stays behind.
	var exhaust := CPUParticles2D.new()
	exhaust.position = Vector2(-5.0, 0.0)
	exhaust.amount = 10
	exhaust.lifetime = 0.28
	exhaust.local_coords = false
	exhaust.direction = Vector2.LEFT
	exhaust.spread = 24.0
	exhaust.gravity = Vector2.ZERO
	exhaust.initial_velocity_min = 12.0
	exhaust.initial_velocity_max = 46.0
	exhaust.scale_amount_min = 0.035
	exhaust.scale_amount_max = 0.085
	exhaust.color = Palette.alpha(Palette.AMBER_SOFT, 0.48)
	exhaust.texture = Fx.dot_texture()
	exhaust.z_index = -2
	add_child(exhaust)


func _process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		_boom()
		return
	if not _target_alive():
		_set_target(game.nearest_enemy(position, 720.0))
		if target == null:
			_boom()
			return
	var to: Vector2 = target.position - position
	var want := to.normalized() * speed
	velocity = velocity.move_toward(want, 900.0 * delta)
	position += velocity * delta
	rotation = velocity.angle()
	if to.length() < target_radius + 10.0:
		_boom()


func _boom() -> void:
	if game != null and is_instance_valid(game):
		game.missile_boom(position, dmg)
	queue_free()
