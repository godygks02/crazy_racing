class_name CarController
extends CharacterBody2D

## 2D Arcade F1 Car controller supporting both Player input and AI driving,
## plus Pit-Lane autopilot and Augment stat modifiers.

signal pit_entered(car: CarController)
signal pit_exited(car: CarController)
signal lap_completed(car: CarController, lap_number: int)
signal augment_applied(car: CarController, augment: Dictionary)

@export var is_player: bool = false
@export var racer_name: String = "Player"
@export var car_color: Color = Color(0.18, 0.45, 0.95)
@export var lane_offset: float = 0.0

# Base arcade physics stats (pixels/sec)
var base_top_speed: float = 430.0
var base_accel: float = 460.0
var base_reverse_speed: float = 160.0
var base_turn_speed: float = 3.1
var base_grip: float = 7.5
var base_drift_grip: float = 2.6
var base_max_nitro: float = 100.0
var base_boost_power: float = 175.0

# Augment multipliers
var top_speed_mult: float = 1.0
var accel_mult: float = 1.0
var turn_mult: float = 1.0
var grip_mult: float = 1.0
var max_nitro_mult: float = 1.0
var nitro_gain_mult: float = 1.0
var boost_mult: float = 1.0

# Runtime state
var nitro: float = 50.0
var is_boosting: bool = false
var is_drifting: bool = false
var race_active: bool = false

# Progress & lap tracking
var current_lap: int = 1
var track_progress: float = 0.0
var total_progress: float = 0.0
var rank: int = 1
var finished: bool = false
var finish_time: float = 0.0
var pit_laps_used: Array[int] = []

# Pit-lane autopilot state
var in_pit: bool = false
var _pit_progress: float = 0.0
var _pit_duration: float = 4.0
var _pit_timer: float = 0.0
var _pit_curve: Curve2D = null

# References set by RaceManager
var track_curve: Curve2D = null
var skid_manager: SkidMarkManager = null

# Internal physics state
var _forward_speed: float = 0.0
var _lateral_speed: float = 0.0
var _prev_rear_left: Vector2 = Vector2.ZERO
var _prev_rear_right: Vector2 = Vector2.ZERO
var _has_prev_tires: bool = false
var _ai_target_offset: float = 0.0
var _ai_want_pit: bool = false

var owned_augments: Array[Dictionary] = []

@onready var visual: CarVisual = $CarVisual

func _ready() -> void:
	if visual:
		visual.primary_color = car_color
	_ai_target_offset = lane_offset

func reset_for_race(start_pos: Vector2, start_rot: float) -> void:
	global_position = start_pos
	rotation = start_rot
	velocity = Vector2.ZERO
	_forward_speed = 0.0
	_lateral_speed = 0.0
	nitro = get_max_nitro() * 0.5
	is_boosting = false
	is_drifting = false
	race_active = false
	current_lap = 1
	track_progress = 0.0
	total_progress = 0.0
	finished = false
	finish_time = 0.0
	in_pit = false
	pit_laps_used.clear()
	owned_augments.clear()
	top_speed_mult = 1.0
	accel_mult = 1.0
	turn_mult = 1.0
	grip_mult = 1.0
	max_nitro_mult = 1.0
	nitro_gain_mult = 1.0
	boost_mult = 1.0
	_has_prev_tires = false

func get_top_speed() -> float:
	return base_top_speed * top_speed_mult

func get_max_nitro() -> float:
	return base_max_nitro * max_nitro_mult

func get_speed_kmh() -> int:
	return int(absf(_forward_speed) * 0.58)

func has_pitted_this_lap() -> bool:
	return current_lap in pit_laps_used

func start_pit_stop(pit_curve: Curve2D, duration: float = 4.0) -> void:
	if in_pit or has_pitted_this_lap():
		return
	in_pit = true
	pit_laps_used.append(current_lap)
	_pit_curve = pit_curve
	_pit_duration = duration
	_pit_timer = 0.0
	_pit_progress = 0.0
	is_boosting = false
	is_drifting = false
	pit_entered.emit(self)

func apply_augment(aug: Dictionary) -> void:
	owned_augments.append(aug)
	var mods: Dictionary = aug.get("mods", {})
	top_speed_mult *= float(mods.get("top_speed_mult", 1.0))
	accel_mult *= float(mods.get("accel_mult", 1.0))
	turn_mult *= float(mods.get("turn_mult", 1.0))
	grip_mult *= float(mods.get("grip_mult", 1.0))
	max_nitro_mult *= float(mods.get("max_nitro_mult", 1.0))
	nitro_gain_mult *= float(mods.get("nitro_gain_mult", 1.0))
	boost_mult *= float(mods.get("boost_mult", 1.0))
	if mods.get("refill_nitro", false):
		nitro = get_max_nitro()
	else:
		nitro = minf(nitro + 25.0, get_max_nitro())
	augment_applied.emit(self, aug)

func _physics_process(delta: float) -> void:
	if not race_active or finished:
		if visual:
			visual.set_visual_state(0.0, false, delta)
		return

	if in_pit:
		_process_pit_autopilot(delta)
		return

	var throttle: float = 0.0
	var steer: float = 0.0
	var want_boost: bool = false
	var want_drift: bool = false

	if is_player:
		throttle = Input.get_axis("brake", "accelerate")
		steer = Input.get_axis("steer_left", "steer_right")
		want_boost = Input.is_action_pressed("boost")
		want_drift = Input.is_action_pressed("drift")
	else:
		var ai_cmd := _compute_ai_input(delta)
		throttle = ai_cmd.x
		steer = ai_cmd.y
		want_boost = ai_cmd.z > 0.5
		want_drift = absf(steer) > 0.7 and _forward_speed > 260.0

	_process_driving_physics(delta, throttle, steer, want_boost, want_drift)

	if visual:
		visual.set_visual_state(steer, is_boosting, delta)

func _process_pit_autopilot(delta: float) -> void:
	_pit_timer += delta
	var t := clampf(_pit_timer / _pit_duration, 0.0, 1.0)
	if _pit_curve and _pit_curve.get_baked_length() > 0.0:
		var len_total := _pit_curve.get_baked_length()
		var dist := t * len_total
		var pos := _pit_curve.sample_baked(dist)
		var next_pos := _pit_curve.sample_baked(minf(dist + 8.0, len_total))
		if pos.distance_squared_to(next_pos) > 0.1:
			var target_rot := (next_pos - pos).angle()
			rotation = lerp_angle(rotation, target_rot, minf(1.0, delta * 10.0))
		global_position = pos

	_forward_speed = 180.0
	if visual:
		visual.set_visual_state(0.0, false, delta)

	if t >= 1.0:
		in_pit = false
		_forward_speed = get_top_speed() * 0.78
		_lateral_speed = 0.0
		_has_prev_tires = false
		pit_exited.emit(self)

func _process_driving_physics(delta: float, throttle: float, steer: float, want_boost: bool, want_drift: bool) -> void:
	# Nitro consumption & recharge
	if want_boost and nitro > 1.0 and throttle >= 0.0:
		is_boosting = true
		nitro = maxf(0.0, nitro - 28.0 * delta)
	else:
		is_boosting = false
		nitro = minf(get_max_nitro(), nitro + 4.5 * nitro_gain_mult * delta)

	var max_spd := get_top_speed()
	var current_accel := base_accel * accel_mult
	if is_boosting:
		max_spd += base_boost_power * boost_mult
		current_accel *= 1.45

	# Forward acceleration / braking
	if throttle > 0.0:
		_forward_speed = move_toward(_forward_speed, max_spd * throttle, current_accel * delta)
	elif throttle < 0.0:
		if _forward_speed > 20.0:
			_forward_speed = move_toward(_forward_speed, 0.0, current_accel * 1.6 * delta)
		else:
			_forward_speed = move_toward(_forward_speed, -base_reverse_speed, current_accel * 0.8 * delta)
	else:
		_forward_speed = move_toward(_forward_speed, 0.0, 150.0 * delta)

	# Steering scales with speed
	var speed_factor := clampf(absf(_forward_speed) / 140.0, 0.0, 1.0)
	var dir_sign := 1.0 if _forward_speed >= -5.0 else -1.0
	is_drifting = want_drift and absf(_forward_speed) > 190.0 and absf(steer) > 0.15

	var turn_rate := base_turn_speed * turn_mult
	if is_drifting:
		turn_rate *= 1.25
		nitro = minf(get_max_nitro(), nitro + 14.0 * nitro_gain_mult * delta)

	var prev_rot := rotation
	rotation += steer * turn_rate * speed_factor * dir_sign * delta
	var rot_diff := wrapf(rotation - prev_rot, -PI, PI)

	# Convert turning into lateral slip for arcade drift feel
	_lateral_speed += -_forward_speed * sin(rot_diff) * (1.2 if is_drifting else 0.55)
	var grip := (base_drift_grip if is_drifting else base_grip) * grip_mult
	_lateral_speed = move_toward(_lateral_speed, 0.0, grip * 60.0 * delta)

	var forward_dir := Vector2.RIGHT.rotated(rotation)
	var right_dir := Vector2.DOWN.rotated(rotation)
	velocity = forward_dir * _forward_speed + right_dir * _lateral_speed

	var pre_vel := velocity
	move_and_slide()

	# Dampen forward speed slightly on wall collision without getting stuck
	if get_slide_collision_count() > 0:
		var post_speed := velocity.length()
		if post_speed < pre_vel.length() * 0.85:
			_forward_speed *= 0.88
			_lateral_speed *= 0.5

	# Skid marks when drifting or sharp cornering
	_emit_skid_marks()

func _emit_skid_marks() -> void:
	if not skid_manager:
		return
	var rear_left := to_global(Vector2(-10, -8))
	var rear_right := to_global(Vector2(-10, 8))
	if (is_drifting or absf(_lateral_speed) > 85.0) and _has_prev_tires:
		skid_manager.add_skid(_prev_rear_left, rear_left)
		skid_manager.add_skid(_prev_rear_right, rear_right)
	_prev_rear_left = rear_left
	_prev_rear_right = rear_right
	_has_prev_tires = true

func _compute_ai_input(_delta: float) -> Vector3:
	if not track_curve:
		return Vector3(1.0, 0.0, 0.0)
	var baked_len := track_curve.get_baked_length()
	var closest_offset := track_curve.get_closest_offset(global_position)
	var lookahead := fmod(closest_offset + 95.0, baked_len)
	var target_pt := track_curve.sample_baked(lookahead)
	var tangent := (track_curve.sample_baked(fmod(lookahead + 10.0, baked_len)) - target_pt).normalized()
	var normal := Vector2(-tangent.y, tangent.x)
	var aim_pos := target_pt + normal * _ai_target_offset

	var to_aim := (aim_pos - global_position).normalized()
	var angle_err := wrapf(to_aim.angle() - rotation, -PI, PI)
	var steer := clampf(angle_err * 2.4, -1.0, 1.0)

	# Slow down slightly for sharp turns
	var throttle := 1.0
	if absf(angle_err) > 0.75:
		throttle = 0.65
	var boost := 1.0 if (absf(angle_err) < 0.15 and nitro > 45.0) else 0.0
	return Vector3(throttle, steer, boost)
