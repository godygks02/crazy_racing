class_name TrackManager
extends Node2D

## Builds the F1-style circuit, pit lane, track walls, and pit entry trigger.

signal pit_entry_triggered(car: CarController)

const TRACK_HALF_WIDTH := 86.0
const PIT_HALF_WIDTH := 36.0
const SAMPLE_STEP := 22.0

var main_curve: Curve2D
var pit_curve: Curve2D
var start_line_x: float = 0.0
var pit_entry_pos: Vector2 = Vector2(-360, 42)
var pit_window_open: bool = false

var _outer_pts: PackedVector2Array = []
var _inner_pts: PackedVector2Array = []
var _pit_pts: PackedVector2Array = []
var _pit_pulse: float = 0.0
var _walls_body: StaticBody2D
var _pit_area: Area2D

func _ready() -> void:
	_build_curves()
	_sample_geometry()
	_build_walls()
	_build_pit_trigger()
	queue_redraw()

func _process(delta: float) -> void:
	if pit_window_open:
		_pit_pulse += delta * 5.0
		queue_redraw()

func set_pit_window_open(is_open: bool) -> void:
	pit_window_open = is_open
	queue_redraw()

func _build_curves() -> void:
	main_curve = Curve2D.new()
	main_curve.bake_interval = 12.0
	# Counter-clockwise loop: Main straight left-to-right at y=0, corners above (y < 0)
	var pts := [
		[Vector2(-460, 0), Vector2(-140, 0), Vector2(180, 0)],
		[Vector2(560, 0), Vector2(-180, 0), Vector2(180, 0)],
		[Vector2(920, -280), Vector2(0, 170), Vector2(0, -170)],
		[Vector2(660, -720), Vector2(180, 0), Vector2(-160, 0)],
		[Vector2(180, -490), Vector2(140, 0), Vector2(-150, 0)],
		[Vector2(-320, -830), Vector2(170, 0), Vector2(-180, 0)],
		[Vector2(-880, -560), Vector2(0, -170), Vector2(0, 170)],
		[Vector2(-820, -140), Vector2(0, -140), Vector2(120, 120)],
	]
	for p in pts:
		main_curve.add_point(p[0], p[1], p[2])
	# Close the loop smoothly back to P0
	main_curve.add_point(pts[0][0], pts[0][1], pts[0][2])

	pit_curve = Curve2D.new()
	pit_curve.bake_interval = 10.0
	pit_curve.add_point(Vector2(-390, 28), Vector2(-40, 0), Vector2(60, 35))
	pit_curve.add_point(Vector2(-240, 138), Vector2(-60, 0), Vector2(90, 0))
	pit_curve.add_point(Vector2(240, 138), Vector2(-90, 0), Vector2(60, 0))
	pit_curve.add_point(Vector2(410, 28), Vector2(-60, 35), Vector2(40, 0))

func _sample_geometry() -> void:
	_outer_pts.clear()
	_inner_pts.clear()
	var total_len := main_curve.get_baked_length()
	var count := int(total_len / SAMPLE_STEP)
	for i in range(count):
		var d := float(i) * SAMPLE_STEP
		var pos := main_curve.sample_baked(d)
		var next_pos := main_curve.sample_baked(fmod(d + 8.0, total_len))
		var tangent := (next_pos - pos).normalized()
		# Since loop goes right at y=0 and up at x=920 (counter-clockwise in Y-down screen coords),
		# outward normal is ( -tangent.y, tangent.x )? Wait: tangent=(1,0) -> (-0, 1) = down (+Y).
		# Let's check: at y=0 going right, +Y is outside (below) and -Y is inside (above).
		var out_n := Vector2(-tangent.y, tangent.x)
		_outer_pts.append(pos + out_n * TRACK_HALF_WIDTH)
		_inner_pts.append(pos - out_n * TRACK_HALF_WIDTH)

	_pit_pts.clear()
	var pit_len := pit_curve.get_baked_length()
	var pit_count := int(pit_len / 14.0) + 1
	for i in range(pit_count):
		var d := minf(float(i) * 14.0, pit_len)
		_pit_pts.append(pit_curve.sample_baked(d))

func _build_walls() -> void:
	_walls_body = StaticBody2D.new()
	_walls_body.name = "TrackWalls"
	add_child(_walls_body)

	# Inner wall: full closed loop
	for i in range(_inner_pts.size()):
		var a := _inner_pts[i]
		var b := _inner_pts[(i + 1) % _inner_pts.size()]
		_add_wall_segment(a, b)

	# Outer wall: leave opening around pit entry (-420..-270, y>0) and pit exit (290..440, y>0)
	for i in range(_outer_pts.size()):
		var a := _outer_pts[i]
		var b := _outer_pts[(i + 1) % _outer_pts.size()]
		var mid := (a + b) * 0.5
		if mid.y > 40.0 and ((mid.x > -420.0 and mid.x < -250.0) or (mid.x > 270.0 and mid.x < 440.0)):
			continue
		_add_wall_segment(a, b)

	# Outer guard wall around the pit lane itself so players don't drive off-map
	for i in range(_pit_pts.size() - 1):
		var a := _pit_pts[i] + Vector2(0, PIT_HALF_WIDTH)
		var b := _pit_pts[i + 1] + Vector2(0, PIT_HALF_WIDTH)
		_add_wall_segment(a, b)

func _add_wall_segment(a: Vector2, b: Vector2) -> void:
	var shape := CollisionShape2D.new()
	var seg := SegmentShape2D.new()
	seg.a = a
	seg.b = b
	shape.shape = seg
	_walls_body.add_child(shape)

func _build_pit_trigger() -> void:
	_pit_area = Area2D.new()
	_pit_area.name = "PitEntryArea"
	_pit_area.position = pit_entry_pos
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(90, 56)
	col.shape = rect
	_pit_area.add_child(col)
	_pit_area.body_entered.connect(_on_pit_body_entered)
	add_child(_pit_area)

func _on_pit_body_entered(body: Node2D) -> void:
	if body is CarController:
		pit_entry_triggered.emit(body)

func get_start_grid_transform(grid_index: int) -> Dictionary:
	# Place cars staggered behind x = 0 on the main straight
	var row := int(grid_index / 2)
	var col := grid_index % 2
	var x := -55.0 - float(row) * 52.0 - float(col) * 18.0
	var y := -28.0 if col == 0 else 28.0
	return {"position": Vector2(x, y), "rotation": 0.0}

func _draw() -> void:
	# Background grass / dirt
	draw_rect(Rect2(-1500, -1400, 3000, 2200), Color(0.22, 0.36, 0.18))

	# Subtle pixel-art ground patches
	for gx in range(-1200, 1200, 160):
		for gy in range(-1100, 500, 160):
			if ((gx + gy) / 160) % 2 == 0:
				draw_rect(Rect2(gx, gy, 72, 72), Color(0.20, 0.33, 0.16))

	# Pit lane asphalt
	if _pit_pts.size() >= 2:
		draw_polyline(_pit_pts, Color(0.18, 0.19, 0.22), PIT_HALF_WIDTH * 2.0, true)
		draw_polyline(_pit_pts, Color(0.95, 0.8, 0.2), 2.0, true)
		# Pit box rectangle
		draw_rect(Rect2(-40, 114, 80, 48), Color(0.26, 0.27, 0.31))
		draw_rect(Rect2(-40, 114, 80, 48), Color(0.95, 0.85, 0.2), false, 2.0)

	# Main track curb & asphalt
	var center_pts := PackedVector2Array()
	var total_len := main_curve.get_baked_length()
	var count := int(total_len / SAMPLE_STEP)
	for i in range(count + 1):
		center_pts.append(main_curve.sample_baked(fmod(float(i) * SAMPLE_STEP, total_len)))

	# Outer red/white barrier base
	draw_polyline(center_pts, Color(0.78, 0.2, 0.18), TRACK_HALF_WIDTH * 2.0 + 16.0, true)
	draw_polyline(center_pts, Color(0.92, 0.92, 0.92), TRACK_HALF_WIDTH * 2.0 + 8.0, true)
	# Asphalt surface
	draw_polyline(center_pts, Color(0.22, 0.23, 0.26), TRACK_HALF_WIDTH * 2.0, true)
	# Darker racing groove
	draw_polyline(center_pts, Color(0.19, 0.20, 0.23), TRACK_HALF_WIDTH * 1.1, true)

	# Start/Finish checkered line at x = 0
	var tile := 12.0
	var rows := int((TRACK_HALF_WIDTH * 2.0) / tile)
	for r in range(rows):
		for c in range(2):
			var is_white := (r + c) % 2 == 0
			var col := Color(0.95, 0.95, 0.95) if is_white else Color(0.1, 0.1, 0.12)
			draw_rect(Rect2(-tile + c * tile, -TRACK_HALF_WIDTH + r * tile, tile, tile), col)

	# Starting grid boxes
	for i in range(4):
		var g := get_start_grid_transform(i)
		var gp: Vector2 = g["position"]
		draw_rect(Rect2(gp.x - 14, gp.y - 11, 28, 22), Color(0.85, 0.85, 0.85, 0.65), false, 2.0)

	# Pit entry indicator chevrons
	var entry_col := Color(0.2, 0.95, 0.45, 0.65 + 0.35 * sin(_pit_pulse)) if pit_window_open else Color(0.5, 0.5, 0.5, 0.4)
	for k in range(3):
		var cx := -410.0 + float(k) * 28.0
		var cy := 38.0 + float(k) * 18.0
		draw_line(Vector2(cx - 8, cy - 6), Vector2(cx + 6, cy + 4), entry_col, 3.0)
		draw_line(Vector2(cx + 6, cy + 4), Vector2(cx - 8, cy + 12), entry_col, 3.0)
