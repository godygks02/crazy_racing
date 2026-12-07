class_name RaceManager
extends Node2D

## Orchestrates the race: input setup, cars, lap/rank tracking, pit-stop augments, and camera.

const TOTAL_LAPS := 5
const PIT_LAPS := [2, 4]

var track: TrackManager
var skid_manager: SkidMarkManager
var hud: RaceHUD
var camera: Camera2D

var cars: Array[CarController] = []
var player_car: CarController

var _race_time: float = 0.0
var _countdown: float = 2.6
var _race_started: bool = false
var _start_offset: float = 0.0
var _last_offsets: Dictionary = {}

@onready var _car_scene: PackedScene = preload("res://scenes/car.tscn")

func _ready() -> void:
	_setup_input_actions()
	_setup_world()
	_start_race()
	if "--verify" in OS.get_cmdline_user_args():
		_run_visual_verification()

func _run_visual_verification() -> void:
	var out_dir := "C:/Users/cm120/.gemini/antigravity/brain/1505421e-ac81-48c2-86a6-507563d83b0a/scratch"
	await get_tree().create_timer(3.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/verify_race.png")
	player_car.current_lap = 2
	_on_pit_entry_triggered(player_car)
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/verify_pit.png")
	get_tree().quit()

func _setup_input_actions() -> void:
	_ensure_action("accelerate", [KEY_W, KEY_UP])
	_ensure_action("brake", [KEY_S, KEY_DOWN])
	_ensure_action("steer_left", [KEY_A, KEY_LEFT])
	_ensure_action("steer_right", [KEY_D, KEY_RIGHT])
	_ensure_action("boost", [KEY_SPACE, KEY_SHIFT])
	_ensure_action("drift", [KEY_CTRL, KEY_Z])
	_ensure_action("restart", [KEY_R])

func _ensure_action(action_name: String, keys: Array[Key]) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		if not InputMap.action_has_event(action_name, ev):
			InputMap.action_add_event(action_name, ev)

func _setup_world() -> void:
	track = TrackManager.new()
	add_child(track)
	track.pit_entry_triggered.connect(_on_pit_entry_triggered)

	skid_manager = SkidMarkManager.new()
	add_child(skid_manager)

	_start_offset = track.main_curve.get_closest_offset(Vector2.ZERO)

	var racer_configs := [
		{"name": "Player", "color": Color(0.18, 0.45, 0.95), "player": true, "offset": 0.0},
		{"name": "RedBull-AI", "color": Color(0.92, 0.22, 0.22), "player": false, "offset": -26.0},
		{"name": "Papaya-AI", "color": Color(0.98, 0.55, 0.12), "player": false, "offset": 24.0},
		{"name": "Emerald-AI", "color": Color(0.18, 0.78, 0.42), "player": false, "offset": -10.0},
	]

	for i in range(racer_configs.size()):
		var cfg: Dictionary = racer_configs[i]
		var car: CarController = _car_scene.instantiate()
		car.is_player = cfg["player"]
		car.racer_name = cfg["name"]
		car.car_color = cfg["color"]
		car.lane_offset = cfg["offset"]
		car.track_curve = track.main_curve
		car.skid_manager = skid_manager
		car.pit_exited.connect(_on_car_pit_exited)
		add_child(car)
		cars.append(car)
		if car.is_player:
			player_car = car

	camera = Camera2D.new()
	camera.zoom = Vector2(1.15, 1.15)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 9.0
	player_car.add_child(camera)

	hud = RaceHUD.new()
	add_child(hud)
	hud.minimap.setup(track.main_curve, track.pit_curve, cars)
	hud.pit_ui.augment_chosen.connect(_on_player_augment_chosen)

func _start_race() -> void:
	_race_time = 0.0
	_countdown = 2.6
	_race_started = false
	skid_manager.clear_marks()
	for i in range(cars.size()):
		var g := track.get_start_grid_transform(i)
		cars[i].reset_for_race(g["position"], g["rotation"])
		_last_offsets[cars[i]] = _get_normalized_progress(cars[i].global_position)
	track.set_pit_window_open(false)

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("restart"):
		_start_race()
		return

	if not _race_started:
		_countdown -= delta
		if _countdown > 1.7:
			hud.set_center_message("● ○ ○  READY", Color(1.0, 0.25, 0.25))
		elif _countdown > 0.8:
			hud.set_center_message("● ● ○  SET", Color(1.0, 0.25, 0.25))
		elif _countdown > 0.0:
			hud.set_center_message("● ● ●  WAIT...", Color(1.0, 0.25, 0.25))
		else:
			_race_started = true
			for c in cars:
				c.race_active = true
			hud.set_center_message("GO!", Color(0.3, 1.0, 0.45))
			get_tree().create_timer(0.8).timeout.connect(func():
				if _race_started and not player_car.finished:
					hud.set_center_message("")
			)
		hud.update_telemetry(player_car, TOTAL_LAPS, 0.0, false)
		return

	_race_time += delta
	_update_race_progress()
	var pit_open := _is_pit_open_for(player_car)
	track.set_pit_window_open(pit_open)
	hud.update_telemetry(player_car, TOTAL_LAPS, _race_time, pit_open)

func _get_normalized_progress(pos: Vector2) -> float:
	var baked_len := track.main_curve.get_baked_length()
	var raw := track.main_curve.get_closest_offset(pos)
	return fposmod(raw - _start_offset, baked_len) / baked_len

func _is_pit_open_for(car: CarController) -> bool:
	return (car.current_lap in PIT_LAPS) and not car.has_pitted_this_lap() and not car.finished

func _update_race_progress() -> void:
	for c in cars:
		if c.finished:
			continue
		var prog := _get_normalized_progress(c.global_position)
		var prev := float(_last_offsets.get(c, prog))
		# Detect crossing start/finish line forward
		if prev > 0.80 and prog < 0.20:
			c.current_lap += 1
			c.lap_completed.emit(c, c.current_lap)
			if c.current_lap > TOTAL_LAPS:
				c.finished = true
				c.finish_time = _race_time
				if c.is_player:
					_show_finish_banner()
		_last_offsets[c] = prog
		c.track_progress = prog
		c.total_progress = float(c.current_lap - 1) + prog

	# Sort ranks
	var sorted := cars.duplicate()
	sorted.sort_custom(func(a: CarController, b: CarController):
		if a.finished and b.finished:
			return a.finish_time < b.finish_time
		if a.finished != b.finished:
			return a.finished
		return a.total_progress > b.total_progress
	)
	for i in range(sorted.size()):
		sorted[i].rank = i + 1

func _on_pit_entry_triggered(car: CarController) -> void:
	if not _race_started or car.in_pit or not _is_pit_open_for(car):
		return
	car.start_pit_stop(track.pit_curve, 4.0)
	if car.is_player:
		var choices := AugmentData.pick_random_choices(3)
		hud.pit_ui.show_choices(choices, 4.0)
	else:
		var ai_choices := AugmentData.pick_random_choices(3)
		if ai_choices.size() > 0:
			car.apply_augment(ai_choices[0])

func _on_player_augment_chosen(aug: Dictionary) -> void:
	player_car.apply_augment(aug)

func _on_car_pit_exited(_car: CarController) -> void:
	pass

func _show_finish_banner() -> void:
	var suffixes := ["st", "nd", "rd", "th"]
	var r_idx := clampi(player_car.rank - 1, 0, 3)
	var msg := "FINISH! %d%s Place\n[R] 키로 다시 시작" % [player_car.rank, suffixes[r_idx]]
	hud.set_center_message(msg, Color(1.0, 0.9, 0.3))
