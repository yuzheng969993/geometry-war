extends Node2D

# 动态网格：缓慢漂移 + 周期性扫描光带 + 被爆炸扰动的涟漪。
# 默认走 GPU（assets/grid.gdshader，单次全屏绘制）；
# 加 --arena-cpu 可切回旧的逐帧 polyline 版本做对照。

const W := 1280.0
const H := 720.0
const STEP := 40.0
const CENTER := Vector2(640.0, 360.0)
const MAX_RIPPLE := 10

var t := 0.0
var redraw_tick := 0
var ripples: Array = []
var heat := 0.0
var target_heat := 0.0

var cpu_mode := false
var mat: ShaderMaterial
var rect: ColorRect
var ripple_buf := PackedVector4Array()
# uniform 脏检查：只有内容真的变了才提交给 RenderingServer。
# time 是网格漂移/扫描的动画时钟，必须逐帧推进，其余两个可以省。
var last_heat := 0.0
var ripples_active := false


func set_heat(v: float) -> void:
	target_heat = v


func add_ripple(pos: Vector2, strength := 1.0, dur := 0.9) -> void:
	if ripples.size() >= MAX_RIPPLE:
		ripples.remove_at(0)
	ripples.append({"pos": pos, "age": 0.0, "strength": strength, "dur": dur})


func _ready() -> void:
	cpu_mode = "--arena-cpu" in OS.get_cmdline_user_args()
	ripple_buf.resize(MAX_RIPPLE)
	for i in MAX_RIPPLE:
		ripple_buf[i] = Vector4(0.0, 0.0, -1.0, 0.0)
	if cpu_mode:
		return
	rect = ColorRect.new()
	rect.size = Vector2(W, H)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new()
	mat.shader = load("res://assets/grid.gdshader")
	mat.set_shader_parameter("arena_size", Vector2(W, H))
	mat.set_shader_parameter("step_px", STEP)
	mat.set_shader_parameter("time", 0.0)
	mat.set_shader_parameter("heat", 0.0)
	mat.set_shader_parameter("ripples", ripple_buf)
	rect.material = mat
	add_child(rect)


func _process(delta: float) -> void:
	t += delta
	heat = move_toward(heat, target_heat, delta * 1.2)
	for r in ripples:
		r["age"] += delta
	var ri := ripples.size() - 1
	while ri >= 0:
		if float(ripples[ri]["age"]) >= float(ripples[ri]["dur"]):
			ripples.remove_at(ri)
		ri -= 1
	if cpu_mode:
		redraw_tick += 1
		if redraw_tick % 2 == 0:
			queue_redraw()
		return
	# 预期收益：uniform 上传从 3 次/帧 降到 1 次/帧（无涟漪、heat 稳定时），
	# 有涟漪时 2 次/帧；RenderingServer 调用约减少 33%~67%。
	# time 必须每帧更新（漂移/扫描/脉冲都靠它），heat 和 ripples 只在变化时写。
	mat.set_shader_parameter("time", t)
	if absf(heat - last_heat) > 0.0001:
		last_heat = heat
		mat.set_shader_parameter("heat", heat)
	var now_active := not ripples.is_empty()
	# 活跃期间 age 每帧都在变，需要持续上传；最后一颗消失时再写一次空缓冲。
	if now_active or ripples_active:
		for i in MAX_RIPPLE:
			if i < ripples.size():
				var r: Dictionary = ripples[i]
				var p: Vector2 = r["pos"]
				ripple_buf[i] = Vector4(p.x, p.y, float(r["age"]) / float(r["dur"]),
						r["strength"])
			else:
				ripple_buf[i] = Vector4(0.0, 0.0, -1.0, 0.0)
		mat.set_shader_parameter("ripples", ripple_buf)
		ripples_active = now_active


func _draw() -> void:
	if not cpu_mode:
		return
	var drift := fmod(t * 20.0, STEP)
	var scan := fmod(t * 210.0, 1050.0)
	var pulse := 0.5 + 0.5 * sin(t * 0.9)

	var x := -STEP + drift
	while x < W + STEP:
		var pts := PackedVector2Array()
		var y := 0.0
		while y <= H:
			pts.append(_warp(Vector2(x, y)))
			y += STEP * 2.0
		draw_polyline(pts, _line_color(x, scan, pulse, true), 1.2, true)
		x += STEP

	var y2 := -STEP + drift
	while y2 < H + STEP:
		var pts2 := PackedVector2Array()
		var x2 := 0.0
		while x2 <= W:
			pts2.append(_warp(Vector2(x2, y2)))
			x2 += STEP * 2.0
		draw_polyline(pts2, _line_color(y2, scan, pulse, false), 1.2, true)
		y2 += STEP


	draw_rect(Rect2(2.0, 2.0, W - 4.0, H - 4.0),
			Color(0.25, 1.30, 2.00, 0.50 + 0.25 * pulse).lerp(
					Color(2.20, 0.45, 0.25, 0.60), heat), false, 2.5)


func _line_color(coord: float, scan: float, pulse: float, vertical: bool) -> Color:
	var drift := fmod(t * 20.0, STEP)
	var idx := int(round((coord - drift) / STEP))
	var c := Color(0.07, 0.22, 0.40, 0.52)
	if idx % 4 == 0:
		c = Color(0.10, 0.42, 0.72, 0.66)
	var d := absf(coord - (CENTER.x if vertical else CENTER.y))
	var boost := exp(-pow((d - scan) / 110.0, 2.0))
	var col := Color(c.r + 0.10 * boost, c.g + 0.55 * boost, c.b + 0.90 * boost,
			c.a + 0.15 * boost)
	col = col.lerp(Color(0.55, 0.14, 0.08, col.a), heat * 0.75)
	col.a += 0.05 * pulse
	return col


func _warp(p: Vector2) -> Vector2:
	# 与 grid.gdshader 的 warp() 保持一致的水面式同心波
	var off := Vector2.ZERO
	for r in ripples:
		var age: float = float(r["age"]) / float(r["dur"])
		var strength: float = r["strength"]
		var pos: Vector2 = r["pos"]
		var d := p - pos
		var dist := d.length()
		if dist < 0.5:
			continue
		var radius := age * 265.0
		var band := exp(-pow((dist - radius) / 26.0, 2.0))
		var decay := 1.0 - age
		var wave := sin((dist - radius) / 24.0 * TAU)
		var n := d / dist
		off += n * wave * band * strength * decay * 7.5
		var sink := exp(-(dist * dist) / (2.0 * 58.0 * 58.0)) * decay * strength
		off -= n * sink * 5.5
	return p + off
