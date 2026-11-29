class_name ControlsInfo
extends RefCounted
## The one place the Day 1 controls are written down. The start card and the Tab panel read it.
## test_controls_info.gd checks every row against the Input Map.

const TITLE: String = "CONTROLS"
const FOOTER: String = "Click to start"
const SUMMARY_PREFIX: String = "Controls: "

## keys: text shown. label: description. actions: Input Map actions behind the keys (empty for the
## mouse row, which is a motion event). summary: true when the row is part of the Tab panel line.
const ROWS: Array[Dictionary] = [
	{
		"keys": "W A S D",
		"label": "Move",
		"actions": [&"move_forward", &"move_left", &"move_back", &"move_right"],
		"summary": true,
	},
	{"keys": "Mouse", "label": "Look", "actions": [], "summary": false},
	{"keys": "Shift", "label": "Sprint", "actions": [&"sprint"], "summary": true},
	{"keys": "F", "label": "Flashlight", "actions": [&"flashlight_toggle"], "summary": true},
	{"keys": "E", "label": "Interact", "actions": [&"interact"], "summary": true},
	{"keys": "Tab", "label": "PS1 settings", "actions": [&"ps1_toggle_panel"], "summary": false},
	{
		"keys": "1-6",
		"label": "Toggle PS1 quirks",
		"actions":
		[
			&"ps1_toggle_snap",
			&"ps1_toggle_affine",
			&"ps1_toggle_fog",
			&"ps1_toggle_post",
			&"ps1_toggle_quant",
			&"ps1_toggle_dither",
		],
		"summary": false,
	},
	{"keys": "Esc", "label": "Release the mouse", "actions": [&"ui_cancel"], "summary": true},
]


## "WASD move, Shift sprint, F flashlight, E interact, Esc release the mouse".
static func summary_line() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for row: Dictionary in ROWS:
		if row["summary"] as bool:
			var keys: String = (row["keys"] as String).replace(" ", "")
			parts.append("%s %s" % [keys, (row["label"] as String).to_lower()])
	return ", ".join(parts)


## The text of the Tab panel's Controls_Line.
static func panel_line() -> String:
	return SUMMARY_PREFIX + summary_line()
