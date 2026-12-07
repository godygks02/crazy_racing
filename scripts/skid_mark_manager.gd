class_name SkidMarkManager
extends Node2D

## Renders persistent fading tire skid marks in world space.

const MAX_MARKS := 900

var _marks: Array[Dictionary] = []

func add_skid(from_pos: Vector2, to_pos: Vector2, color: Color = Color(0.08, 0.07, 0.07, 0.45), width: float = 2.5) -> void:
	if from_pos.distance_squared_to(to_pos) < 1.0:
		return
	_marks.append({
		"from": from_pos,
		"to": to_pos,
		"color": color,
		"width": width
	})
	if _marks.size() > MAX_MARKS:
		_marks.pop_front()
	queue_redraw()

func clear_marks() -> void:
	_marks.clear()
	queue_redraw()

func _draw() -> void:
	for m in _marks:
		draw_line(m["from"], m["to"], m["color"], m["width"])
