extends Control

## Circular touch target. Hits are resolved by the parent so several fingers work at once.

var caption: String = ""
var glyph: String = "dot"
var held: bool = false
var font: Font

func setup(id_glyph: String, text: String, button_font: Font) -> void:
	glyph = id_glyph
	caption = text
	font = button_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func set_held(value: bool) -> void:
	if held == value:
		return
	held = value
	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 - 2.0
	var fill := Color(0.07, 0.1, 0.14, 0.78 if held else 0.5)
	var ring := Color(1.0, 0.82, 0.38, 1.0) if held else Color(0.45, 0.86, 1.0, 0.9)
	draw_circle(center, radius, fill)
	draw_arc(center, radius - 1.5, 0.0, TAU, 40, ring, 3.0 if held else 2.0, true)
	_draw_glyph(center, radius)
	if font and caption != "":
		var text_size := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_CENTER, -1, 15)
		var pos := Vector2(center.x - text_size.x * 0.5, center.y + radius * 0.62)
		draw_string(font, pos, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.94, 0.97, 1.0, 0.95))

func _draw_glyph(center: Vector2, radius: float) -> void:
	var color := Color(0.9, 0.96, 1.0, 0.95)
	var s := radius * 0.38
	match glyph:
		"left":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-s, 0), center + Vector2(s * 0.45, -s * 0.75), center + Vector2(s * 0.45, s * 0.75)
			]), color)
		"right":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(s, 0), center + Vector2(-s * 0.45, -s * 0.75), center + Vector2(-s * 0.45, s * 0.75)
			]), color)
		"jump":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(0, -s), center + Vector2(-s * 0.7, s * 0.15), center + Vector2(s * 0.7, s * 0.15)
			]), color)
			draw_line(center + Vector2(-s * 0.45, s * 0.55), center + Vector2(s * 0.45, s * 0.55), color, 3.0, true)
		"climb":
			draw_line(center + Vector2(-s * 0.45, s), center + Vector2(-s * 0.45, -s * 0.2), color, 3.0, true)
			draw_line(center + Vector2(s * 0.45, s), center + Vector2(s * 0.45, -s * 0.2), color, 3.0, true)
			draw_line(center + Vector2(-s * 0.45, -s * 0.15), center + Vector2(s * 0.15, -s * 0.85), color, 3.0, true)
		"run":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-s * 0.35, -s * 0.55), center + Vector2(-s * 0.35, s * 0.45), center + Vector2(s * 0.6, -s * 0.05)
			]), color)
		"stop":
			var box := s * 0.55
			draw_rect(Rect2(center - Vector2(box, box) + Vector2(0, -4), Vector2(box * 2, box * 2)), color)
		"camera":
			draw_rect(Rect2(center - Vector2(s * 0.7, s * 0.4), Vector2(s * 1.4, s * 0.9)), color, false, 2.0)
			draw_arc(center + Vector2(0, 0.05 * s), s * 0.28, 0, TAU, 16, color, 2.0, true)
		"plus":
			draw_line(center + Vector2(-s * 0.45, -6), center + Vector2(s * 0.45, -6), color, 3.0, true)
			draw_line(center + Vector2(0, -6 - s * 0.45), center + Vector2(0, -6 + s * 0.45), color, 3.0, true)
		"minus":
			draw_line(center + Vector2(-s * 0.45, -6), center + Vector2(s * 0.45, -6), color, 3.0, true)
		_:
			draw_circle(center + Vector2(0, -6), 5.0, color)
