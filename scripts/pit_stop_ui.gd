class_name PitStopUI
extends Control

## Displays 3 augment cards during pit-stop autopilot with a 4-second countdown.

signal augment_chosen(augment: Dictionary)

var _choices: Array[Dictionary] = []
var _timer: float = 0.0
var _duration: float = 4.0
var _active: bool = false

var _cards: Array[Button] = []
var _timer_bar: ProgressBar
var _title_label: Label

func _ready() -> void:
	visible = false
	_build_ui()

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 40
	panel.offset_right = -40
	panel.offset_top = -132
	panel.offset_bottom = -10
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.08, 0.12, 0.92)
	style.border_color = Color(0.95, 0.8, 0.2)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	_title_label = Label.new()
	_title_label.text = "PIT STOP! 증강을 선택하세요 (키보드 1 / 2 / 3 또는 클릭)"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 11)
	_title_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.3))
	vbox.add_child(_title_label)

	_timer_bar = ProgressBar.new()
	_timer_bar.min_value = 0.0
	_timer_bar.max_value = 1.0
	_timer_bar.value = 1.0
	_timer_bar.show_percentage = false
	_timer_bar.custom_minimum_size = Vector2(0, 6)
	vbox.add_child(_timer_bar)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 8)
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(hbox)

	for i in range(3):
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 10)
		var idx := i
		btn.pressed.connect(func(): _select_index(idx))
		hbox.add_child(btn)
		_cards.append(btn)

func show_choices(choices: Array[Dictionary], duration: float = 4.0) -> void:
	_choices = choices
	_duration = duration
	_timer = duration
	_active = true
	visible = true

	for i in range(_cards.size()):
		if i < _choices.size():
			var aug := _choices[i]
			_cards[i].text = "[%d] %s\n%s" % [i + 1, aug["name"], aug["desc"]]
			_cards[i].visible = true
		else:
			_cards[i].visible = false

func _process(delta: float) -> void:
	if not _active:
		return
	_timer -= delta
	_timer_bar.value = clampf(_timer / _duration, 0.0, 1.0)
	if Input.is_key_pressed(KEY_1):
		_select_index(0)
	elif Input.is_key_pressed(KEY_2):
		_select_index(1)
	elif Input.is_key_pressed(KEY_3):
		_select_index(2)
	elif _timer <= 0.0:
		_select_index(0)

func _select_index(idx: int) -> void:
	if not _active or idx < 0 or idx >= _choices.size():
		return
	_active = false
	visible = false
	augment_chosen.emit(_choices[idx])
