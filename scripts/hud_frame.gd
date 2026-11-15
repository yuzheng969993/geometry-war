class_name HudFrame
extends Control

# 1px cockpit frame + corner brackets + tick marks + a very slow scan sweep.
# Drawn on the HUD CanvasLayer, behind the data labels.

const INSET := 18.0
const ARM := 38.0
const TICK_STEP := 80.0

var t := 0.0
var tick := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2.ZERO
	size = Vector2(720, 1280)


func _process(delta: float) -> void:
	t += delta
	tick += 1
	if tick % 3 == 0:
		queue_redraw()


func _draw() -> void:
	var frame := Rect2(Vector2(INSET, INSET), Vector2(720.0 - INSET * 2.0,
			1280.0 - INSET * 2.0))
	var line := Palette.alpha(Palette.LINE, 0.42)
	draw_rect(frame, line, false, 1.0)

	var corner := Palette.alpha(Palette.CYAN_FAINT, 0.68)
	var x0 := frame.position.x
	var y0 := frame.position.y
	var x1 := frame.end.x
	var y1 := frame.end.y
	# four L brackets
	draw_line(Vector2(x0, y0), Vector2(x0 + ARM, y0), corner, 1.0, true)
	draw_line(Vector2(x0, y0), Vector2(x0, y0 + ARM), corner, 1.0, true)
	draw_line(Vector2(x1 - ARM, y0), Vector2(x1, y0), corner, 1.0, true)
	draw_line(Vector2(x1, y0), Vector2(x1, y0 + ARM), corner, 1.0, true)
	draw_line(Vector2(x0, y1 - ARM), Vector2(x0, y1), corner, 1.0, true)
	draw_line(Vector2(x0, y1), Vector2(x0 + ARM, y1), corner, 1.0, true)
	draw_line(Vector2(x1 - ARM, y1), Vector2(x1, y1), corner, 1.0, true)
	draw_line(Vector2(x1, y1 - ARM), Vector2(x1, y1), corner, 1.0, true)

	# small ticks along the top/bottom rails
	var tick_col := Palette.alpha(Palette.CYAN_FAINT, 0.30)
	var x := x0 + TICK_STEP
	while x < x1 - TICK_STEP:
		draw_line(Vector2(x, y0), Vector2(x, y0 + 4.0), tick_col, 1.0, true)
		draw_line(Vector2(x, y1 - 4.0), Vector2(x, y1), tick_col, 1.0, true)
		x += TICK_STEP

	# slow scan sweep — luminance only, never a colored streak
	var sy := y0 + fmod(t * 34.0, frame.size.y)
	draw_line(Vector2(x0 + 2.0, sy), Vector2(x1 - 2.0, sy),
			Palette.alpha(Palette.CYAN_FAINT, 0.055), 1.0, true)
