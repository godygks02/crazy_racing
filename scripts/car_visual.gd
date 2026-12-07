class_name CarVisual
extends Node2D

## Procedural pixel-art F1 car renderer.
## Separated from CarController so it can be replaced with 2.5D sprite stacking later.

@export var primary_color: Color = Color(0.18, 0.45, 0.95)
@export var secondary_color: Color = Color(0.95, 0.95, 0.98)
@export var helmet_color: Color = Color(1.0, 0.85, 0.15)

var _steer_angle: float = 0.0
var _is_boosting: bool = false
var _boost_flicker: float = 0.0

func set_visual_state(steer_input: float, boosting: bool, delta: float) -> void:
	_steer_angle = lerpf(_steer_angle, steer_input * 0.35, minf(1.0, delta * 14.0))
	_is_boosting = boosting
	if _is_boosting:
		_boost_flicker += delta * 35.0
	queue_redraw()

func _draw() -> void:
	# Drop shadow (slightly offset for 2.5D depth feel)
	draw_rect(Rect2(-13, -7, 26, 16), Color(0, 0, 0, 0.35))

	# Rear tires
	draw_rect(Rect2(-11, -10, 7, 4), Color(0.1, 0.1, 0.12))
	draw_rect(Rect2(-11, 6, 7, 4), Color(0.1, 0.1, 0.12))

	# Front tires (rotate slightly with steering)
	for y_off in [-9.0, 9.0]:
		draw_set_transform(Vector2(7, y_off), _steer_angle, Vector2.ONE)
		draw_rect(Rect2(-3, -2, 6, 4), Color(0.1, 0.1, 0.12))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Rear wing
	draw_rect(Rect2(-14, -9, 3, 18), Color(0.15, 0.15, 0.18))
	draw_rect(Rect2(-13, -8, 2, 16), secondary_color)

	# Main F1 body / sidepods
	draw_rect(Rect2(-10, -6, 14, 12), primary_color)
	draw_rect(Rect2(-8, -5, 10, 10), secondary_color)
	draw_rect(Rect2(-7, -4, 9, 8), primary_color)

	# Nose cone
	draw_rect(Rect2(4, -3, 8, 6), primary_color)
	draw_rect(Rect2(10, -2, 4, 4), secondary_color)

	# Front wing
	draw_rect(Rect2(11, -9, 3, 18), secondary_color)
	draw_rect(Rect2(12, -8, 2, 16), primary_color)

	# Cockpit & driver helmet
	draw_rect(Rect2(-3, -3, 6, 6), Color(0.08, 0.08, 0.1))
	draw_rect(Rect2(-1, -2, 4, 4), helmet_color)

	# Nitro exhaust flame
	if _is_boosting:
		var flame_len := 7.0 + sin(_boost_flicker) * 3.0
		draw_rect(Rect2(-14 - flame_len, -3, flame_len, 6), Color(1.0, 0.55, 0.1))
		draw_rect(Rect2(-14 - flame_len * 0.6, -2, flame_len * 0.6, 4), Color(0.4, 0.9, 1.0))
