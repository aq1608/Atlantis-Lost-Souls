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
		"cause": "Low internal resolution output, upscaled",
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

var _settings: PS1Settings
var _state_labels: Dictionary = {}  # StringName -> Label (ON/OFF text)
var _buttons: Dictionary = {}  # StringName -> Button

@onready var _row_container: VBoxContainer = $Panel/Rows
@onready var _volume_slider: HSlider = $Panel/VolumeRow/VolumeSlider


func bind(settings: PS1Settings) -> void:
	_settings = settings
	_build_rows()
	_volume_slider.focus_mode = Control.FOCUS_NONE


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
		(_state_labels[key] as Label).text = "ON" if is_on else "OFF"


func _build_rows() -> void:
	for row: Dictionary in QUIRK_ROWS:
		var key: StringName = row["key"]
		var button: Button = Button.new()
		button.text = row["label"]
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_row_pressed.bind(key))
		var state_label: Label = Label.new()
		var cause_label: Label = Label.new()
		cause_label.text = row["cause"]
		_buttons[key] = button
		_state_labels[key] = state_label
		var line: HBoxContainer = HBoxContainer.new()
		line.add_child(button)
		line.add_child(state_label)
		line.add_child(cause_label)
		_row_container.add_child(line)


func _on_row_pressed(key: StringName) -> void:
	quirk_row_pressed.emit(key)


func _on_volume_slider_value_changed(value: float) -> void:
	AudioManager.set_master_volume(value)
	volume_changed.emit(value)
