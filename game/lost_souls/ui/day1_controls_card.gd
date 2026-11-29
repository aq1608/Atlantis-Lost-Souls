class_name Day1ControlsCard
extends CanvasLayer
## Day 1 start overlay: the controls table and "Click to start". A dumb view: it reads
## ControlsInfo and emits two signals. Day1Scene decides when to open and close it.

signal card_opened
signal card_closed

const COLOR_DESCRIPTION: Color = Color(0.6, 0.6, 0.6)

@onready var _title: Label = $Center/Panel/Margin/Content/Title
@onready var _grid: GridContainer = $Center/Panel/Margin/Content/ControlsGrid
@onready var _footer: Label = $Center/Panel/Margin/Content/Footer


func _ready() -> void:
	_title.text = ControlsInfo.TITLE
	_footer.text = ControlsInfo.FOOTER
	_build_rows()


func open() -> void:
	if visible:
		return  # a second open must not make Day1Scene save DISABLED as the prior mode
	visible = true
	card_opened.emit()


func close() -> void:
	if not visible:
		return
	visible = false
	card_closed.emit()


func is_open() -> bool:
	return visible


## Two cells per row: the key text (default colour) and the description (grey 0.6).
func _build_rows() -> void:
	for row: Dictionary in ControlsInfo.ROWS:
		var key_label: Label = Label.new()
		key_label.text = row["keys"] as String
		var description: Label = Label.new()
		description.text = row["label"] as String
		description.add_theme_color_override("font_color", COLOR_DESCRIPTION)
		_grid.add_child(key_label)
		_grid.add_child(description)
