class_name TransitionFx
extends RefCounted

# Code-only screen transition used by menus/pause/wave changes.
# Modes: "scan" (default), "iris", "glitch".

const SHADER := preload("res://assets/transition.gdshader")

static func _mode(kind: String) -> float:
	match kind:
		"iris":
			return 1.0
		"glitch":
			return 2.0
		_:
			return 0.0


static func play(parent: Node, kind := "scan", cover := 0.30, hold := 0.04,
		reveal := 0.34) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	if "--notransitions" in OS.get_cmdline_user_args():
		return
	var layer := CanvasLayer.new()
	layer.layer = 60
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(layer)
	var rect := ColorRect.new()
	rect.size = Vector2(720, 1280)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("mode", _mode(kind))
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("tint", Vector3(0.020, 0.031, 0.055))
	mat.set_shader_parameter("accent", Vector3(0.38, 0.95, 1.05))
	rect.material = mat
	layer.add_child(rect)

	var tw := rect.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_method(func(v: float): mat.set_shader_parameter("progress", v),
			0.0, 1.0, maxf(cover, 0.05)).set_trans(Tween.TRANS_QUAD)
	if hold > 0.0:
		tw.tween_interval(hold)
	tw.tween_method(func(v: float): mat.set_shader_parameter("progress", v),
			1.0, 0.0, maxf(reveal, 0.05)).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(layer.queue_free)
