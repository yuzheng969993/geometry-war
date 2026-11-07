extends Area2D

# 掉落道具：在场上漂浮旋转，靠近玩家会被吸附，碰到即拾取。
# 种类：rapid 射速 / multi 多重弹 / shield 护盾 / mult 倍率 / life 额外命

const Fx := preload("res://scripts/fx.gd")

var kind := "rapid"
var game: Node
var player
var color := Color(1, 1, 1)
var letter := "?"
var visual: Node2D
var label: Label
var vel := Vector2.ZERO
var t := 0.0
var life := 15.0
var taken := false


func setup(k: String, g: Node, p: Node2D) -> void:
	kind = k
	game = g
	player = p
	match kind:
		"rapid":
			color = Color(0.4, 2.6, 2.2)
			letter = "R"
		"multi":
			color = Color(2.6, 2.2, 0.4)
			letter = "M"
		"shield":
			color = Color(0.6, 1.4, 2.8)
			letter = "S"
		"life":
			color = Color(2.6, 0.5, 0.9)
			letter = "+"
		"mult":
			color = Color(2.2, 0.8, 2.8)
			letter = "x"
		"damage":
			color = Color(2.6, 1.2, 0.4)
			letter = "D"
		"pierce":
			color = Color(2.2, 0.8, 2.8)
			letter = "P"
		"velocity":
			color = Color(1.6, 2.2, 2.8)
			letter = "V"
		"skill":
			color = Color(1.6, 2.4, 1.2)
			letter = "K"
		"bomb":
			color = Color(2.8, 1.4, 0.4)
			letter = "B"


func _ready() -> void:
	collision_layer = 8
	collision_mask = 1
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 16.0
	cs.shape = sh
	add_child(cs)
	area_entered.connect(_on_area_entered)

	visual = Node2D.new()
	add_child(visual)

	var pts := PackedVector2Array()
	for i in 4:
		var a := PI * 0.5 * float(i) - PI * 0.5
		pts.append(Vector2(cos(a), sin(a)) * 13.0)
	var line := Line2D.new()
	line.points = pts
	line.closed = true
	line.width = 2.2
	line.default_color = color
	line.antialiased = true
	visual.add_child(line)

	label = Label.new()
	label.text = letter
	label.position = Vector2(-12.0, -13.0)
	label.size = Vector2(24.0, 26.0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.02, 0.04, 1.0))
	label.add_theme_constant_override("outline_size", 4)
	add_child(label)

	scale = Vector2(0.2, 0.2)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE, 0.22) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Fx.ring(game, position, color, 30.0, 0.35, 4, 3.4)


func _process(delta: float) -> void:
	t += delta
	life -= delta
	visual.rotation += delta * 1.6
	var pulse := 1.0 + 0.08 * sin(t * 5.0)
	visual.scale = Vector2(pulse, pulse)

	if life < 3.0:
		visible = fmod(life, 0.24) > 0.10

	if taken:
		return

	if player != null and is_instance_valid(player):
		var to: Vector2 = player.position - position
		var magnet: float = player.magnet_range
		if to.length() < magnet:
			vel = vel.move_toward(to.normalized() * 430.0, 1100.0 * delta)
		else:
			vel = vel.move_toward(Vector2.ZERO, 400.0 * delta)
		position += vel * delta

	if life <= 0.0:
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	if taken or not area.is_in_group("player"):
		return
	taken = true
	game.collect_pickup.call_deferred(kind, position)
	queue_free.call_deferred()
