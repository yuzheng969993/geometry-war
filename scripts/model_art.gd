class_name ModelArt
extends Node2D

# Draws Blender-authored loops as a solid hull with a line hierarchy:
#   - convex hull fill with a vertical vertex-colour gradient + inner plate
#   - a low-alpha additive halo behind the hull
#   - one bright/heavier outer loop + thinner, darker detail loops
# The hierarchy is what keeps the model from reading as a flat wireframe.
#
# All segments are flattened into two PackedVector2Arrays and drawn with
# draw_multiline (no per-line AA: MSAA 4x handles edges and the AA path is
# extremely slow for thousands of segments).

const Fx := preload("res://scripts/fx.gd")

var loops: Array = []
var fill_points := PackedVector2Array()
var color := Palette.ROSE
var fill_color := Color(0, 0, 0, 0)
var inner_fill_color := Color(0, 0, 0, 0)
var line_width := 1.9
var glow_width := 0.0
var glow_color := Color(0, 0, 0, 0)
var animated := false
var spin := 0.0
var pulse := 0.0
var glow_pulse := 0.0
var halo_alpha := 0.0
var detail_lift := 0.30
var dense := false
var _t := 0.0
var _tick := 0
var _glow_alpha := 0.0
var _outer_width := 1.4
var _detail_width := 0.75

var _fill_colors := PackedColorArray()
var _fill_src := PackedVector2Array()
var _fills: Array = []  # {pts, cols, area}: every loop big enough to be a body panel
var _inner_points := PackedVector2Array()
var _inner_ring := PackedVector2Array()
var _inner_color := Color(0, 0, 0, 0)
var _segments := PackedVector2Array()
var _detail_segments := PackedVector2Array()
var _outer_loop := PackedVector2Array()
var _outer_closed := PackedVector2Array()
var _outer_light := PackedFloat32Array()
var _outer_colors := PackedColorArray()
var _lift_lo := 1.34
var _lift_hi := 0.40
# CYBERPUNK ART V1：可选装甲板纹理。为 null 时走原来的逐顶点渐变（零成本回退）。
var fill_texture: Texture2D = null
var fill_tex_alpha := 1.0
var _ao_color := Color(0, 0, 0, 0)
var _centroid := Vector2.ZERO
var _halo: Sprite2D
var _shadow: Sprite2D
static var _logged := {}

# Key light comes from the upper-left. The fill gradient, the rim highlight and
# the ambient-occlusion band all use the same direction, so the hull reads as
# one lit solid instead of a stack of independent lines.
const LIGHT := Vector2(-0.62, -0.78)


func setup(id: String, radius: float, col: Color, opts := {}) -> void:
	color = col
	line_width = float(opts.get("width", 1.9))
	glow_width = float(opts.get("glow_width", 0.0))
	glow_color = opts.get("glow_color", Color(col.r, col.g, col.b, 0.14))
	fill_color = opts.get("fill_color", Color(col.r * 0.22, col.g * 0.22,
			col.b * 0.22, 0.30))
	_glow_alpha = glow_color.a
	animated = bool(opts.get("animated", false))
	spin = float(opts.get("spin", 0.35))
	pulse = float(opts.get("pulse", 0.0))
	glow_pulse = float(opts.get("glow_pulse", 0.0))
	halo_alpha = float(opts.get("halo_alpha", 0.0))
	detail_lift = float(opts.get("detail_lift", 0.30))
	_lift_lo = float(opts.get("lift_lo", 1.34))
	_lift_hi = float(opts.get("lift_hi", 0.40))
	_outer_width = line_width * float(opts.get("outer_scale", 1.38))
	_detail_width = line_width * float(opts.get("detail_scale", 0.72))
	# 装甲板纹理是可选的：缺图/未开启时 fill_texture 为 null，_draw 自动走原路径。
	fill_texture = opts.get("fill_texture", null)
	fill_tex_alpha = float(opts.get("fill_tex_alpha", 1.0))

	var raw_loops := AssetGeometry.loops(id)
	loops = []
	for loop in raw_loops:
		var scaled := PackedVector2Array()
		scaled.resize(loop.size())
		for i in loop.size():
			scaled[i] = loop[i] * radius
		loops.append(scaled)
	var f := AssetGeometry.fill(id)
	fill_points = PackedVector2Array()
	for p in f:
		fill_points.append(p * radius)

	_build_segments()
	_build_fill(fill_color)
	var inner := float(opts.get("inner_fill", 0.0))
	if _inner_color.a <= 0.0:
		_inner_color = Color(fill_color.r * 1.08, fill_color.g * 1.08,
				fill_color.b * 1.08, clampf(fill_color.a + inner, 0.0, 1.0))
	else:
		_inner_color.a = clampf(_inner_color.a + inner, 0.0, 1.0)
	if halo_alpha > 0.0:
		_build_halo(radius)
	var shadow_alpha := float(opts.get("shadow_alpha", 0.0))
	if shadow_alpha > 0.0:
		_build_shadow(radius, shadow_alpha)
	if Fx.flag("--artlog") and not _logged.has(id):
		_logged[id] = true
		print("MODELART %s loops=%d detail_segs=%d outer_pts=%d fill=%d col=%s w=%.2f" % [
			id, loops.size(), _detail_segments.size(), _outer_loop.size(),
			fill_points.size(), str(color), _outer_width,
		])


func _build_segments() -> void:
	_segments.clear()
	_detail_segments.clear()
	_outer_loop.clear()
	_outer_closed.clear()
	if loops.is_empty():
		return

	# Outer hull = the loop with the largest enclosed area. Picking by farthest
	# point would select an antenna/spike on several ships and leave the real
	# hull painted with dim inset lines.
	var outer_i := 0
	var best_area := -1.0
	for li in loops.size():
		var loop: PackedVector2Array = loops[li]
		var n: int = loop.size()
		if n < 3:
			continue
		var area := 0.0
		for i in n:
			area += loop[i].cross(loop[(i + 1) % n])
		area = absf(area)
		if area > best_area:
			best_area = area
			outer_i = li
	var raw_outer: PackedVector2Array = loops[outer_i]
	var on := raw_outer.size()
	var outer_closed: bool = on > 2 \
			and raw_outer[0].distance_squared_to(raw_outer[on - 1]) < 0.0001
	_outer_loop = raw_outer.slice(0, on - 1) if outer_closed else raw_outer
	_outer_closed = _outer_loop.duplicate()
	if _outer_loop.size() > 0:
		_outer_closed.append(_outer_loop[0])
	_build_hull_surface()

	for li in loops.size():
		var loop: PackedVector2Array = loops[li]
		var n: int = loop.size()
		if n < 2:
			continue
		var closed: bool = n > 2 and loop[0].distance_squared_to(loop[n - 1]) < 0.0001
		var count: int = n - 1 if closed else n
		for i in count:
			var a: Vector2 = loop[i]
			var b: Vector2 = loop[(i + 1) % n]
			_segments.append(a)
			_segments.append(b)
			if li != outer_i:
				_detail_segments.append(a)
				_detail_segments.append(b)


## Exact-silhouette shading pass. The old fill used the Blender convex hull,
## which bridged concave gaps (wings, prongs) and therefore had to stay almost
## transparent. The real outer loop can carry a strong lit gradient safely.
func _build_hull_surface() -> void:
	_fill_src = _outer_loop
	_inner_ring.clear()
	_outer_light.clear()
	if _outer_loop.size() < 3:
		return
	_centroid = Vector2.ZERO
	for p in _outer_loop:
		_centroid += p
	_centroid /= float(_outer_loop.size())
	# Inner plate contour: a smaller copy of the hull used for raised armour.
	for p in _outer_loop:
		_inner_ring.append(_centroid + (p - _centroid) * 0.52)
	# Per-vertex contour light. Shading the outline itself (instead of drawing
	# a second offset line) gives the hull a lit edge without the doubled
	# wireframe look that a parallel rim stripe produced.
	var n := _outer_loop.size()
	_outer_light.resize(n + 1)
	for i in n:
		var prev: Vector2 = _outer_loop[(i - 1 + n) % n]
		var cur: Vector2 = _outer_loop[i]
		var nxt: Vector2 = _outer_loop[(i + 1) % n]
		var n1 := (cur - prev).orthogonal().normalized()
		var n2 := (nxt - cur).orthogonal().normalized()
		if n1.dot(cur - _centroid) < 0.0:
			n1 = -n1
		if n2.dot(cur - _centroid) < 0.0:
			n2 = -n2
		var nrm := (n1 + n2).normalized()
		_outer_light[i] = clampf(nrm.dot(LIGHT), 0.0, 1.0)
	_outer_light[n] = _outer_light[0]
	_refresh_outer_colors()
	_ao_color = Color(0.008, 0.012, 0.024, 0.55)


func _refresh_outer_colors() -> void:
	if _outer_light.size() < 2:
		return
	_outer_colors.resize(_outer_light.size())
	for i in _outer_light.size():
		var k := 0.08 + 0.62 * float(_outer_light[i])
		var c := color.lerp(Palette.TEXT, k)
		c.a = 1.0
		_outer_colors[i] = c


func _build_halo(radius: float) -> void:
	_halo = Sprite2D.new()
	_halo.texture = Fx.glow_texture()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_halo.material = mat
	_halo.scale = Vector2.ONE * (radius * 3.1 / 64.0)
	_halo.modulate = Color(color.r, color.g, color.b, halo_alpha)
	_halo.z_index = -3
	add_child(_halo)


func _build_shadow(radius: float, alpha: float) -> void:
	# Soft contact shadow, drawn with the same radial texture tinted black.
	# Gives the hull a ground plane without another polygon outline.
	_shadow = Sprite2D.new()
	_shadow.texture = Fx.glow_texture()
	_shadow.modulate = Color(0.0, 0.0, 0.0, alpha)
	_shadow.scale = Vector2(radius * 2.5 / 64.0, radius * 0.95 / 64.0)
	_shadow.position = Vector2(0.0, radius * 0.42)
	_shadow.z_index = -4
	add_child(_shadow)


func _build_fill(base: Color) -> void:
	_fill_colors = PackedColorArray()
	_fills.clear()
	if _fill_src.size() < 3:
		_fill_src = fill_points
	if _fill_src.size() < 3:
		return
	var mn := _fill_src[0]
	var mx := _fill_src[0]
	for p in _fill_src:
		mn = Vector2(minf(mn.x, p.x), minf(mn.y, p.y))
		mx = Vector2(maxf(mx.x, p.x), maxf(mx.y, p.y))
	var span := Vector2(maxf(mx.x - mn.x, 0.001), maxf(mx.y - mn.y, 0.001))
	# Every closed loop above a size floor becomes a lit panel. Filling only
	# the largest loop left wings/nacelles as bare lines, which is precisely
	# what made player and multi-part enemies read as wireframes.
	var outer_area := 0.0
	for p_i in _fill_src.size():
		outer_area += _fill_src[p_i].cross(_fill_src[(p_i + 1) % _fill_src.size()])
	outer_area = absf(outer_area) * 0.5
	var floor_area := maxf(outer_area * 0.05, 8.0)
	for loop in loops:
		var src: PackedVector2Array = loop
		if src.size() > 2 and src[0].distance_squared_to(src[src.size() - 1]) < 0.0001:
			src = src.slice(0, src.size() - 1)
		var n := src.size()
		if n < 3:
			continue
		var area := 0.0
		for i in n:
			area += src[i].cross(src[(i + 1) % n])
		area = absf(area) * 0.5
		if area < floor_area:
			continue
		var cols := PackedColorArray()
		cols.resize(n)
		for i in n:
			var p := src[i]
			# Diagonal light: upper-left is lit, lower-right falls into shadow.
			var k := clampf(((p.x - mn.x) / span.x) * 0.34
					+ ((p.y - mn.y) / span.y) * 0.66, 0.0, 1.0)
			var lift := lerpf(_lift_lo, _lift_hi, k)
			cols[i] = Color(base.r * lift, base.g * lift, base.b * lift,
					base.a)
		# UV：按该 loop 自身包围盒归一化。这样每块装甲板的纹理都"铺满"
		# 自己的面板，而不是整机共享一张 atlas 的局部（后者会让小面板只采到
		# 一个纹理像素，看起来像纯色）。
		var uvs := PackedVector2Array()
		uvs.resize(n)
		var lmn := src[0]
		var lmx := src[0]
		for q in src:
			lmn = Vector2(minf(lmn.x, q.x), minf(lmn.y, q.y))
			lmx = Vector2(maxf(lmx.x, q.x), maxf(lmx.y, q.y))
		var lspan := Vector2(maxf(lmx.x - lmn.x, 0.001), maxf(lmx.y - lmn.y, 0.001))
		for i in n:
			uvs[i] = Vector2((src[i].x - lmn.x) / lspan.x, (src[i].y - lmn.y) / lspan.y)
		_fills.append({"pts": src, "cols": cols, "area": area, "uvs": uvs})
		if area >= outer_area - 0.001:
			_fill_src = src
			_fill_colors = cols

	_inner_points = _inner_ring.duplicate()
	var inner_lift := 1.10
	_inner_color = Color(base.r * inner_lift, base.g * inner_lift,
			base.b * inner_lift, clampf(base.a * 0.55, 0.0, 1.0))


func set_color(c: Color) -> void:
	color = c
	if _halo != null:
		_halo.modulate = Color(c.r, c.g, c.b, halo_alpha)
	_refresh_outer_colors()
	queue_redraw()


func set_flash(k: float, flash_color: Color) -> void:
	color = color.lerp(flash_color, clampf(k, 0.0, 1.0))
	queue_redraw()


func set_lod(is_dense: bool) -> void:
	dense = is_dense
	if _halo != null:
		_halo.visible = not dense
	queue_redraw()


func _process(delta: float) -> void:
	if not animated and glow_pulse <= 0.0:
		return
	_t += delta
	_tick += 1
	if animated and spin != 0.0:
		rotation += spin * delta
	if animated and pulse > 0.0:
		scale = Vector2.ONE * (1.0 + pulse * sin(_t * 2.4))
	if glow_pulse > 0.0:
		# 3 帧一刷（20Hz）：alpha 波动幅度小，20Hz 已经足够平滑，省 1/3 重绘。
		if _tick % 3 == 0:
			queue_redraw()
			var k := 0.72 + 0.28 * sin(_t * 2.2)
			glow_color.a = _glow_alpha * (1.0 + glow_pulse * (k - 0.5))


func _draw() -> void:
	if fill_color.a > 0.0:
		for f in _fills:
			if fill_texture != null and not dense and f.has("uvs"):
				# 纹理填充：用顶点色当**着色器**（乘算），所以装甲板纹理仍会被
				# 阵营色与受光梯度染色——品红敌人就是品红装甲，不是原色钢板。
				var tinted := PackedColorArray()
				tinted.resize(f["cols"].size())
				for i in f["cols"].size():
					var c: Color = f["cols"][i]
					tinted[i] = Color(c.r / maxf(fill_color.r, 0.001) * 0.55,
							c.g / maxf(fill_color.g, 0.001) * 0.55,
							c.b / maxf(fill_color.b, 0.001) * 0.55,
							c.a * fill_tex_alpha)
				draw_polygon(f["pts"], tinted, f["uvs"], fill_texture)
			else:
				draw_polygon(f["pts"], f["cols"])
		if _fills.is_empty() and _fill_src.size() >= 3:
			draw_colored_polygon(_fill_src, fill_color)
		if _inner_points.size() >= 3 and _inner_color.a > 0.0:
			draw_colored_polygon(_inner_points, _inner_color)
		# Ambient occlusion: a thick dark contour hugging the silhouette. The
		# bright outer line is drawn back on top of it, leaving a dark inner
		# band — this is what sells the hull as a solid volume at small sizes.
		if _outer_closed.size() >= 3:
			draw_polyline(_outer_closed, _ao_color, _outer_width + 2.6, false)

	if _segments.is_empty():
		return
	if glow_width > 0.0 and glow_color.a > 0.0 and not dense:
		draw_multiline(_segments, glow_color, line_width + glow_width, false)

	# Detail hatching: dimmer and thinner than the hull so it reads as inset
	# panel work rather than a second silhouette. It is one draw_multiline, so
	# density LOD keeps it and only drops the halo/glow.
	# V8：高密度下还要再省一档——内构 hatch 与 AO 都收掉，只留填充 + 外轮廓。
	# 波 18 同屏 40+ 只时，每只省 2~3 次 draw，总计约 100 次。
	if dense:
		if _outer_closed.size() >= 3:
			draw_polyline(_outer_closed, color, _outer_width, false)
		return
	if _detail_segments.size() >= 2:
		var dc: Color = color.lerp(Palette.TEXT, detail_lift * 0.72)
		dc.a = 0.62
		draw_multiline(_detail_segments, dc, _detail_width, false)

	if _outer_closed.size() >= 3:
		if _outer_colors.size() == _outer_closed.size():
			draw_polyline_colors(_outer_closed, _outer_colors, _outer_width, false)
		else:
			draw_polyline(_outer_closed, color, _outer_width, false)
