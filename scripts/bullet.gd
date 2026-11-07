extends Node2D
class_name Bullet

# 高速发光弹丸：命中敌人扣血并爆一小簇粒子。
# 碰撞检测改由 game 的物理帧统一做（手动网格检测）——Area2D 在几十发子弹
# ×几十只敌人时，每物理帧要吃掉 3ms+，是全游戏最大的一笔物理开销。

const ARENA := Rect2(0.0, 0.0, 1280.0, 720.0)
const Fx := preload("res://scripts/fx.gd")

var game: Node
var velocity := Vector2.ZERO
var life := 0.8
var damage := 1
var pierce := 0
var last_hit := Vector2.ZERO
var last_enemy: Node = null
var has_hit := false
var tint := Color(0.9, 1.8, 2.2)
var no_crit := false


func _ready() -> void:
	var spr := Sprite2D.new()
	spr.texture = Fx.bullet_texture()
	spr.scale = Vector2(0.62, 0.62)
	spr.modulate = tint
	add_child(spr)
	rotation = velocity.angle()


func _physics_process(delta: float) -> void:
	position += velocity * delta
	life -= delta
	if life <= 0.0 or not ARENA.grow(50.0).has_point(position):
		queue_free()


func _exit_tree() -> void:
	if game != null and game.has_method("remove_bullet"):
		game.call("remove_bullet", self)
