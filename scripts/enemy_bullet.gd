extends Area2D

# 敌方弹幕：Boss 发射，命中玩家造成一次伤害。

const Fx := preload("res://scripts/fx.gd")
const ARENA := Rect2(0.0, 0.0, 1280.0, 720.0)

var velocity := Vector2.ZERO
var game: Node
var life := 4.0


func _ready() -> void:
	add_to_group("hazard")
	collision_layer = 4
	collision_mask = 1
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 6.0
	cs.shape = sh
	add_child(cs)
	area_entered.connect(_on_area_entered)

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
	position += velocity * delta
	life -= delta
	if life <= 0.0 or not ARENA.grow(40.0).has_point(position):
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("player"):
		game.player_hit()
		queue_free()
