extends Node2D

# 电弧：主路径 + 两段分叉，抖动；用于穿透弹的连锁视觉。
# 抖动按 40Hz 重建（不是每帧），并发数量有上限。

var a := Vector2.ZERO
var b := Vector2.ZERO
var color := Color(1, 1, 1)
var life := 0.0
var dur := 0.18
var paths: Array = []
var rebuild_t := 0.0


func setup(pa: Vector2, pb: Vector2, col: Color) -> void:
	a = pa
	b = pb
	color = col
	_build()


func _build() -> void:
	paths.clear()
	var main := PackedVector2Array()
	var n := 9
	var d := b - a
	var normal := d.normalized().orthogonal()
	for i in n + 1:
		var k := float(i) / float(n)
		var p := a + d * k
		if i > 0 and i < n:
			p += normal * randf_range(-22.0, 22.0)
		main.append(p)
	paths.append(main)

	for bi in 3:
		var idx := randi_range(2, main.size() - 3)
		var origin: Vector2 = main[idx]
		var fwd := (main[idx + 1] - main[idx]).normalized()
		var side := fwd.orthogonal() * (1.0 if randf() < 0.5 else -1.0)
		var branch := PackedVector2Array([origin])
		var p := origin
		for j in 4:
			p += fwd * randf_range(4.0, 10.0) + side * randf_range(5.0, 13.0)
			branch.append(p)
		paths.append(branch)


func _process(delta: float) -> void:
	life += delta
	if life >= dur:
		queue_free()
		return
	rebuild_t += delta
	if rebuild_t >= 0.025:
		rebuild_t = 0.0
		_build()
		queue_redraw()


func _draw() -> void:
	var fade := clampf(1.0 - life / dur, 0.0, 1.0)
	var glow_a := 0.28 * fade
	var core := Color(color.r * 0.75, color.g * 0.75, color.b * 0.75, fade)
	for path in paths:
		draw_polyline(path, Color(color.r, color.g, color.b, glow_a), 7.0, true)
	for path in paths:
		draw_polyline(path, core, 3.0, true)
