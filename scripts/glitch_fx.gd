extends ColorRect

# 一次屏幕故障：全屏切片位移 + 色散，短促衰减。

const SHADER := preload("res://assets/glitch.gdshader")

var dur := 0.30
var power := 0.7
var t := 0.0
var mat: ShaderMaterial


func setup(strength: float, duration: float) -> void:
	power = strength
	dur = duration
	position = Vector2.ZERO
	size = Vector2(1280.0, 720.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 10
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("strength", strength)
	mat.set_shader_parameter("time", 0.0)
	material = mat


func _process(delta: float) -> void:
	t += delta
	var k := clampf(t / maxf(dur, 0.001), 0.0, 1.0)
	if mat != null:
		mat.set_shader_parameter("strength", power * pow(1.0 - k, 1.5))
		mat.set_shader_parameter("time", t)
	if t >= dur:
		queue_free()
