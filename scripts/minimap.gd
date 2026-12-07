class_name Minimap
extends Control

## Top-left pixel minimap showing track loop, pit lane, and racer dots.

var track_pts: PackedVector2Array = []
var pit_pts: PackedVector2Array = []
var cars: Array[CarController] = []

var _bounds: Rect2 = Rect2(-1000, -900, 2000, 1200)

func setup(main_curve: Curve2D, pit_curve: Curve2D, racer_list: Array[CarController]) -> void:
	cars = racer_list
	track_pts.clear()
	pit_pts.clear()

	if main_curve:
		var total_len := main_curve.get_baked_length()
		for i in range(65):
			track_pts.append(main_curve.sample_baked(fmod(float(i) / 64.0 * total_len, total_len)))
	if pit_curve:
		var pit_len := pit_curve.get_baked_length()
		for i in range(17):
			pit_pts.append(pit_curve.sample_baked(float(i) / 16.0 * pit_len))

	# Compute bounding box
	if track_pts.size() > 0:
		var min_p := track_pts[0]
		var max_p := track_pts[0]
		for p in track_pts:
			min_p = min_p.min(p)
			max_p = max_p.max(p)
		for p in pit_pts:
			min_p = min_p.min(p)
			max_p = max_p.max(p)
		_bounds = Rect2(min_p - Vector2(80, 80), (max_p - min_p) + Vector2(160, 160))
	queue_redraw()

func _process(_delta: float) -> void:
	queue_redraw()

func _world_to_mini(pos: Vector2) -> Vector2:
	var nx := (pos.x - _bounds.position.x) / maxf(1.0, _bounds.size.x)
	var ny := (pos.y - _bounds.position.y) / maxf(1.0, _bounds.size.y)
	return Vector2(nx * size.x, ny * size.y)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.06, 0.08, 0.65))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.6, 0.65, 0.7, 0.5), false, 1.0)

	if pit_pts.size() >= 2:
		var mini_pit := PackedVector2Array()
		for p in pit_pts:
			mini_pit.append(_world_to_mini(p))
		draw_polyline(mini_pit, Color(0.95, 0.8, 0.2, 0.8), 2.0)

	if track_pts.size() >= 2:
		var mini_track := PackedVector2Array()
		for p in track_pts:
			mini_track.append(_world_to_mini(p))
		draw_polyline(mini_track, Color(0.85, 0.85, 0.9, 0.85), 3.0)

	for c in cars:
		if not is_instance_valid(c):
			continue
		var mp := _world_to_mini(c.global_position)
		var r := 3.5 if c.is_player else 2.5
		if c.is_player:
			draw_circle(mp, r + 1.5, Color.WHITE)
		draw_circle(mp, r, c.car_color)
