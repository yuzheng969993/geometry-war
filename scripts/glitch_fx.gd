extends ColorRect

# 一次屏幕故障：全屏切片位移 + 色散，短促衰减。
# Quiet Neon：幅度减半、时长减半，只保留受击 / BOSS 阶段切换的短促"顿挫"。

const SHADER := preload("res://assets/glitch.gdshader")
const MAX_STRENGTH := 0.5
const MIN_DUR := 0.08

var dur := 0.16
var power := 0.35
var t := 0.0
var mat: ShaderMaterial


func setup(strength: float, duration: float) -> void:
	# 旧调用点仍会传 0.9 / 1.2 这类大值：统一砍半，并设上限。
	power = clampf(strength * 0.5, 0.0, MAX_STRENGTH)
	dur = maxf(MIN_DUR, duration * 0.5)
	position = Vector2.ZERO
	size = Vector2(1280.0, 720.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 10
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("strength", power)
	mat.set_shader_parameter("time", 0.0)
	material = mat


func _process(delta: float) -> void:
	t += delta
	var k := clampf(t / maxf(dur, 0.001), 0.0, 1.0)
	if mat != null:
		mat.set_shader_parameter("strength", power * pow(1.0 - k, 2.0))
		mat.set_shader_parameter("time", t)
	if t >= dur:
		queue_free()
