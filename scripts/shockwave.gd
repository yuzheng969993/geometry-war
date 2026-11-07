extends ColorRect

# 一次冲击波：全屏 ColorRect + 屏幕折射 shader，短促扩张后自动销毁。
# center 用世界坐标换算成视口 UV（本作相机固定在竞技场中心）。

const SHADER := preload("res://assets/shockwave.gdshader")

var dur := 0.45
var max_radius := 0.6
var power := 0.02
var t := 0.0
var mat: ShaderMaterial


func setup(world_pos: Vector2, strength: float, radius_uv: float, duration: float) -> void:
	power = strength
	max_radius = radius_uv
	dur = duration
	position = Vector2.ZERO
	size = Vector2(1280.0, 720.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 1
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("center", Vector2(world_pos.x / 1280.0, world_pos.y / 720.0))
	mat.set_shader_parameter("radius", 0.0)
	mat.set_shader_parameter("strength", strength)
	material = mat


func _process(delta: float) -> void:
	t += delta
	var k := clampf(t / maxf(dur, 0.001), 0.0, 1.0)
	if mat != null:
		mat.set_shader_parameter("radius", max_radius * ease(k, 0.35))
		mat.set_shader_parameter("strength", power * pow(1.0 - k, 2.0))
	if t >= dur:
		queue_free()
