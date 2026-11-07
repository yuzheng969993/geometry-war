extends Node2D

# 敌方弹幕：Boss 发射，命中玩家造成一次伤害。

const Fx := preload("res://scripts/fx.gd")
const ARENA := Rect2(0.0, 0.0, 1280.0, 720.0)

var velocity := Vector2.ZERO
var game: Node
var life := 4.0
var radius := 7.0


func _ready() -> void:
	add_to_group("hazard")

	var pts := PackedVector2Array([
		Vector2(0.0, -8.0), Vector2(6.0, 0.0),
		Vector2(0.0, 8.0), Vector2(-6.0, 0.0),
	])
	var line := Line2D.new()
	line.points = pts
	line.closed = true
	line.width = 2.2
	line.default_color = Color(2.6, 0.55, 1.1)
	line.antialiased = true
	add_child(line)

	var dot := Sprite2D.new()
	dot.texture = Fx.dot_texture()
	dot.scale = Vector2(0.18, 0.18)
	dot.modulate = Color(2.6, 0.7, 1.4, 1.0)
	add_child(dot)

	rotation = velocity.angle()


func _physics_process(delta: float) -> void:
	position += velocity * delta * (game.slow_mul if game != null else 1.0)
	life -= delta
	if life <= 0.0 or not ARENA.grow(40.0).has_point(position):
		queue_free()


func _exit_tree() -> void:
	if game != null and game.has_method("remove_enemy_bullet"):
		game.call("remove_enemy_bullet", self)
