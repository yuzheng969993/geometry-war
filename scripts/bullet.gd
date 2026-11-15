extends Node2D
class_name Bullet

# 高速发光弹丸：命中敌人扣血并爆一小簇粒子。
# 碰撞检测改由 game 的物理帧统一做（手动网格检测）——Area2D 在几十发子弹
# ×几十只敌人时，每物理帧要吃掉 3ms+，是全游戏最大的一笔物理开销。

const ARENA := Rect2(0.0, 0.0, 720.0, 1280.0)
const Fx := preload("res://scripts/fx.gd")

var game: Node
var velocity := Vector2.ZERO
# 竖版射程：玩家在底部（y≈1100），敌人从顶部（y≈-48）袭来，最远直线
# 距离约 1200px。原 0.8s×920=736px 根本够不到远端怪，弹幕在屏幕中部
# 就消失，形成"开局打不到最上排"的死区。现在 1.35s × 960 ≈ 1300px。
var life := 1.35
var damage := 1
var pierce := 0
var last_hit := Vector2.ZERO
var last_enemy: Node = null
var has_hit := false
# Quiet Neon：我方弹丸统一白青；穿透/暴击变体才允许更亮一档
var tint := Palette.BULLET
var no_crit := false
# 元素弹（playtest #4）：主炮可切换元素，每种弹有独立配色、尺寸与命中效果。
# normal 白青 / lightning 亮青白（连锁）/ fire 橙红火球（AOE）/ frost 浅蓝（减速）
var element := "normal"
# 命中附加效果由 game.gd _bullet_hit_enemy 按 element 结算；这里只负责外观。

# 元素外观表：tint=弹体主色，tail=尾迹色，size=弹头/尾迹缩放
const ELEMENT_LOOK := {
	"normal":   {"tint": Color(0.55, 0.92, 1.0), "tail": Color(0.38, 0.91, 1.0), "size": 1.0},
	"lightning": {"tint": Color(0.82, 0.98, 1.0), "tail": Color(0.55, 0.95, 1.0), "size": 0.88},
	"fire":     {"tint": Color(1.0, 0.42, 0.12), "tail": Color(1.0, 0.55, 0.18), "size": 1.28},
	"frost":    {"tint": Color(0.55, 0.85, 1.0), "tail": Color(0.48, 0.80, 1.0), "size": 1.05},
}


func _ready() -> void:
	var look: Dictionary = ELEMENT_LOOK.get(element, ELEMENT_LOOK["normal"])
	tint = look["tint"]
	var tail_col: Color = look["tail"]
	var k_size: float = look["size"]
	# 穿透弹再提亮一档（穿透读感），但保持元素色相
	if pierce > 0:
		tint = Palette.scale(tint, 1.12)
	rotation = velocity.angle()

	# 锥形尾迹：纹理本身前亮后暗，按元素上色。火球弹更大更"重"，闪电弹更细。
	var tail := Sprite2D.new()
	tail.texture = Fx.bullet_texture()
	tail.scale = Vector2(0.95, 0.95) * k_size
	tail.modulate = Palette.alpha(tail_col, 0.92)
	add_child(tail)

	# 亮头 + 生成时的四角星火花：亮头是最亮的读点，0.08s 内从 1.9 缩回 1.0。
	# 火球弹头更大（体积感），闪电弹头略小（细长感）。
	var head := Polygon2D.new()
	var hp := PackedVector2Array()
	for i in 8:
		var a := TAU * float(i) / 8.0
		var hr := (7.2 if i % 2 == 0 else 2.0) * k_size
		hp.append(Vector2(cos(a), sin(a)) * hr)
	head.polygon = hp
	head.position = Vector2(9.0, 0.0)
	head.color = tint
	head.scale = Vector2.ONE * 1.9
	add_child(head)
	var tw := create_tween()
	tw.tween_property(head, "scale", Vector2.ONE, 0.08) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _physics_process(delta: float) -> void:
	position += velocity * delta
	life -= delta
	if life <= 0.0 or not ARENA.grow(50.0).has_point(position):
		queue_free()


func _exit_tree() -> void:
	if game != null and game.has_method("remove_bullet"):
		game.call("remove_bullet", self)
