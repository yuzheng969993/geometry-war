extends Node2D

# Solid armour plates flung out of an explosion. Unlike shatter.gd (thin line
# fragments), each plate is a filled polygon with a bright cut edge, so a kill
# reads as broken hull rather than another wireframe flourish.

var color := Palette.ROSE
var dur := 0.55
var life := 0.0
var plates: Array = []
var _fill := Color()
var _edge := Color()


func setup(points: PackedVector2Array, col: Color, power := 1.0) -> void:
	color = col
	var m := maxf(col.r, maxf(col.g, col.b))
	var k: float = 1.6 / m if m > 0.0 else 1.0
	_fill = Color(minf(1.5, col.r * 0.82 + 0.10),
			minf(1.5, col.g * 0.82 + 0.08),
			minf(1.5, col.b * 0.82 + 0.08), 0.95)
	_edge = Color(minf(1.8, col.r * k * 0.35 + 0.55),
			minf(1.8, col.g * k * 0.35 + 0.50),
			minf(1.8, col.b * k * 0.35 + 0.50), 0.98)
	var n := points.size()
	if n < 3:
		return
	var count := mini(n, int(round(5.0 + 4.0 * power)))
	var stride := float(n) / float(count)
	for j in count:
		var i := int(j * stride) % n
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + int(stride)) % n]
		var mid := (a + b) * 0.5
		# Triangle plate: outer edge + a point pulled toward the hull centre.
		var inner := mid * 0.32
		var local := PackedVector2Array([a, b, inner])
		var c := (a + b + inner) / 3.0
		for pi in local.size():
			local[pi] -= c
		var dir := mid.normalized() if mid.length() > 0.01 else Vector2.RIGHT
		plates.append({
			"p": c,
			"pts": local,
			"v": dir * randf_range(150.0, 460.0) * power,
			"rot": 0.0,
			"spin": randf_range(-7.0, 7.0),
			"scale": randf_range(0.85, 1.15),
		})
	dur = 0.42 + 0.12 * power


func _process(delta: float) -> void:
	life += delta
	for pl in plates:
		pl["p"] = (pl["p"] as Vector2) + (pl["v"] as Vector2) * delta
		pl["v"] = (pl["v"] as Vector2) * exp(-4.2 * delta)
		pl["rot"] = float(pl["rot"]) + float(pl["spin"]) * delta
	queue_redraw()
	if life >= dur:
		queue_free()


func _draw() -> void:
	var t := clampf(life / maxf(dur, 0.001), 0.0, 1.0)
	var fade := 1.0 - t * t
	var fill := Color(_fill.r, _fill.g, _fill.b, _fill.a * fade)
	var edge := Color(_edge.r, _edge.g, _edge.b, _edge.a * fade)
	for pl in plates:
		var base: Vector2 = pl["p"]
		var rot := float(pl["rot"])
		var sc := float(pl["scale"]) * (1.0 - 0.25 * t)
		var src: PackedVector2Array = pl["pts"]
		var poly := PackedVector2Array()
		poly.resize(src.size())
		for i in src.size():
			poly[i] = base + src[i].rotated(rot) * sc
		draw_colored_polygon(poly, fill)
		poly.append(poly[0])
		draw_polyline(poly, edge, 0.9, false)
