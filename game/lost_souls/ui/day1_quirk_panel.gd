class_name Day1QuirkPanel
extends CanvasLayer
## Day 1 overlay listing the six PS1Settings quirks and the Master volume. A dumb view: it reads
## the settings, emits signals, and never writes a PS1Settings value.

signal panel_opened
signal panel_closed
## A Quirk_Row was clicked; key is the PS1Settings boolean property name.
signal quirk_row_pressed(key: StringName)
## Emitted on every Volume_Slider change; Day1Scene stores the Saved_Volume.
signal volume_changed(value: float)

const QUIRK_ROWS: Array[Dictionary] = [
	{
		"key": &"snap_enabled",
		"label": "Vertex jitter",
		"cause": "GTE fixed-point math, no subpixel precision",
	},
	{
		"key": &"affine_enabled",
		"label": "Texture warping",
		"cause": "No perspective correction (affine mapping)",
	},
	{
		"key": &"fog_enabled",
		"label": "Depth fog",
		"cause": "GTE faded colors toward a far color by depth",
	},
	{
		"key": &"post_enabled",
		"label": "Post-process",
		"cause": "Low-res output; master switch for banding and dither",
	},
	{
		"key": &"quant_enabled",
		"label": "Colour banding",
		"cause": "15-bit color, 5 bits per channel",
	},
	{
		"key": &"dither_enabled",
		"label": "Dithering",
		"cause": "Ordered dither hid banding in hardware",
	},
]

const STATE_MIN_WIDTH: float = 44.0
const CAUSE_FONT_SIZE: int = 14
const COLOR_ON: Color = Color(0.85, 1.0, 0.85)
const COLOR_OFF: Color = Color(0.7, 0.25, 0.25)
const COLOR_CAUSE: Color = Color(0.6, 0.6, 0.6)

var _settings: PS1Settings
var _state_labels: Dictionary = {}  # StringName -> Label (ON/OFF text)
var _buttons: Dictionary = {}  # StringName -> Button

@onready var _grid: GridContainer = $Panel/Margin/Content/QuirkGrid
@onready var _volume_slider: HSlider = $Panel/Margin/Content/VolumeRow/VolumeSlider
@onready var _controls_line: Label = $Panel/Margin/Content/ControlsLine


func bind(settings: PS1Settings) -> void:
	_settings = settings
	_build_rows()
	_volume_slider.focus_mode = Control.FOCUS_NONE
	_controls_line.text = ControlsInfo.panel_line()


func open(saved_volume: float) -> void:
	refresh()
	_volume_slider.set_value_no_signal(saved_volume)
	visible = true
	panel_opened.emit()


func close() -> void:
	visible = false
	panel_closed.emit()


func is_open() -> bool:
	return visible


## Re-reads the six booleans and rewrites every ON/OFF label.
## Called on open and by Day1Scene.set_quirk.
func refresh() -> void:
	for row: Dictionary in QUIRK_ROWS:
		var key: StringName = row["key"]
		var is_on: bool = _settings.get(key) as bool
		var state_label: Label = _state_labels[key] as Label
		state_label.text = "ON" if is_on else "OFF"
		state_label.add_theme_color_override("font_color", COLOR_ON if is_on else COLOR_OFF)


func _build_rows() -> void:
	for row: Dictionary in QUIRK_ROWS:
		var key: StringName = row["key"]
		var button: Button = Button.new()
		button.text = row["label"]
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_row_pressed.bind(key))
		var state_label: Label = Label.new()
		state_label.custom_minimum_size.x = STATE_MIN_WIDTH
		var cause_label: Label = Label.new()
		cause_label.text = row["cause"]
		cause_label.add_theme_color_override("font_color", COLOR_CAUSE)
		cause_label.add_theme_font_size_override("font_size", CAUSE_FONT_SIZE)
		_buttons[key] = button
		_state_labels[key] = state_label
		_grid.add_child(button)
		_grid.add_child(state_label)
		_grid.add_child(cause_label)


func _on_row_pressed(key: StringName) -> void:
	quirk_row_pressed.emit(key)


func _on_volume_slider_value_changed(value: float) -> void:
	AudioManager.set_master_volume(value)
	volume_changed.emit(value)
