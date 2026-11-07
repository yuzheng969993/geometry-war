extends Node2D

# 追踪导弹：锁定一个敌人，转向追踪并在接触时小范围爆炸。
# 由技能 HOMING SWARM 提供。

var game: Node
var target: Node = null
var dmg := 8
var velocity := Vector2.ZERO
var speed := 560.0
var life := 2.4
var color := Color(2.6, 1.0, 1.5)


func setup(g: Node, from: Vector2, tgt: Node, damage: int) -> void:
	game = g
	position = from
	target = tgt
	dmg = damage
	velocity = Vector2.RIGHT.rotated(randf() * TAU) * speed * 0.45
	rotation = velocity.angle()
	z_index = 2


func _ready() -> void:
	var trail := Line2D.new()
	trail.points = PackedVector2Array([Vector2(-10.0, 0.0), Vector2(6.0, 0.0)])
	trail.width = 3.2
	trail.default_color = color
	trail.antialiased = true
	add_child(trail)
	var core := Polygon2D.new()
	core.polygon = PackedVector2Array([
		Vector2(8.0, 0.0), Vector2(-4.0, 3.2), Vector2(-2.0, 0.0), Vector2(-4.0, -3.2),
	])
	core.color = Color(1.6, 1.3, 1.5)
	add_child(core)


func _process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		_boom()
		return
	if target == null or not is_instance_valid(target) or not bool(target.get("alive")):
		target = game.call("nearest_enemy", position, 720.0)
		if target == null:
			_boom()
			return
	var to: Vector2 = target.position - position
	var want := to.normalized() * speed
	velocity = velocity.move_toward(want, 900.0 * delta)
	position += velocity * delta
	rotation = velocity.angle()
	if to.length() < float(target.get("radius")) + 10.0:
		_boom()


func _boom() -> void:
	if game != null and is_instance_valid(game):
		game.call("missile_boom", position, dmg)
	queue_free()
