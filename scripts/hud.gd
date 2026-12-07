class_name RaceHUD
extends CanvasLayer

## Arcade HUD inspired by Super Pixel Racers:
## Minimap (top-left), Rank/Lap/Time (top-right), Speed/Nitro/Augments (bottom-left),
## Start lights, Pit window banner, and PitStopUI.

var minimap: Minimap
var pit_ui: PitStopUI

var _rank_label: Label
var _lap_label: Label
var _time_label: Label
var _speed_label: Label
var _nitro_bar: ProgressBar
var _pit_banner: Label
var _center_label: Label
var _aug_label: Label

func _ready() -> void:
	_build_hud()

func _build_hud() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Top-left minimap
	minimap = Minimap.new()
	minimap.position = Vector2(10, 10)
	minimap.size = Vector2(116, 78)
	root.add_child(minimap)

	# Top-right rank / lap / time
	var tr := VBoxContainer.new()
	tr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr.offset_left = -150
	tr.offset_right = -10
	tr.offset_top = 8
	tr.offset_bottom = 86
	tr.alignment = BoxContainer.ALIGNMENT_BEGIN
	root.add_child(tr)

	_rank_label = Label.new()
	_rank_label.text = "1st"
	_rank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rank_label.add_theme_font_size_override("font_size", 20)
	_rank_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.35))
	tr.add_child(_rank_label)

	_lap_label = Label.new()
	_lap_label.text = "Lap 1/5"
	_lap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lap_label.add_theme_font_size_override("font_size", 11)
	tr.add_child(_lap_label)

	_time_label = Label.new()
	_time_label.text = "0:00.00"
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_time_label.add_theme_font_size_override("font_size", 11)
	tr.add_child(_time_label)

	# Bottom-left speed, nitro & augments
	var bl := VBoxContainer.new()
	bl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl.offset_left = 10
	bl.offset_top = -68
	bl.offset_right = 210
	bl.offset_bottom = -8
	root.add_child(bl)

	_speed_label = Label.new()
	_speed_label.text = "0 km/h"
	_speed_label.add_theme_font_size_override("font_size", 13)
	bl.add_child(_speed_label)

	_nitro_bar = ProgressBar.new()
	_nitro_bar.min_value = 0.0
	_nitro_bar.max_value = 100.0
	_nitro_bar.value = 50.0
	_nitro_bar.show_percentage = false
	_nitro_bar.custom_minimum_size = Vector2(130, 10)
	bl.add_child(_nitro_bar)

	_aug_label = Label.new()
	_aug_label.text = "증강: 없음"
	_aug_label.add_theme_font_size_override("font_size", 9)
	_aug_label.add_theme_color_override("font_color", Color(0.75, 0.9, 1.0))
	bl.add_child(_aug_label)

	# Top-center Pit window alert
	_pit_banner = Label.new()
	_pit_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_pit_banner.offset_left = -160
	_pit_banner.offset_right = 160
	_pit_banner.offset_top = 10
	_pit_banner.offset_bottom = 34
	_pit_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pit_banner.add_theme_font_size_override("font_size", 12)
	_pit_banner.add_theme_color_override("font_color", Color(0.3, 1.0, 0.5))
	_pit_banner.visible = false
	root.add_child(_pit_banner)

	# Center countdown / finish banner
	_center_label = Label.new()
	_center_label.set_anchors_preset(Control.PRESET_CENTER)
	_center_label.offset_left = -220
	_center_label.offset_right = 220
	_center_label.offset_top = -50
	_center_label.offset_bottom = 50
	_center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_center_label.add_theme_font_size_override("font_size", 18)
	_center_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	root.add_child(_center_label)

	# Pit-stop augment selection UI
	pit_ui = PitStopUI.new()
	root.add_child(pit_ui)

func update_telemetry(car: CarController, total_laps: int, race_time: float, pit_open: bool) -> void:
	if not car:
		return
	var suffixes := ["st", "nd", "rd", "th"]
	var r_idx := clampi(car.rank - 1, 0, 3)
	_rank_label.text = "%d%s" % [car.rank, suffixes[r_idx]]
	_lap_label.text = "Lap %d/%d" % [mini(car.current_lap, total_laps), total_laps]

	var mins := int(race_time / 60.0)
	var secs := fmod(race_time, 60.0)
	_time_label.text = "%d:%05.2f" % [mins, secs]

	_speed_label.text = "%d km/h" % car.get_speed_kmh()
	_nitro_bar.max_value = car.get_max_nitro()
	_nitro_bar.value = car.nitro

	if car.owned_augments.is_empty():
		_aug_label.text = "증강: 없음"
	else:
		var names: Array[String] = []
		for a in car.owned_augments:
			names.append(a["name"])
		_aug_label.text = "증강: " + ", ".join(names)

	if car.in_pit:
		_pit_banner.text = "PIT STOP 진행 중..."
		_pit_banner.visible = true
	elif pit_open and not car.has_pitted_this_lap():
		_pit_banner.text = "PIT OPEN! 아래쪽 피트레인으로 진입해 증강 선택"
		_pit_banner.visible = true
	else:
		_pit_banner.visible = false

func set_center_message(msg: String, color: Color = Color.WHITE) -> void:
	_center_label.text = msg
	_center_label.add_theme_color_override("font_color", color)
	_center_label.visible = not msg.is_empty()
