# Feature: prologue -- layout test for the Prologue overlay (Task 4.2, Req 2.2, 14.1 to 14.4).
# The Prologue is instantiated under a SubViewport so Control layout runs, even headless.
extends GdUnitTestSuite

const PROLOGUE_SCENE_PATH: String = "res://lost_souls/ui/prologue.tscn"
const HUD_SCENE_PATH: String = "res://lost_souls/ui/day1_hud.tscn"
const CARD_SCENE_PATH: String = "res://lost_souls/ui/day1_controls_card.tscn"
const SIZE_LARGE: Vector2i = Vector2i(1152, 648)
const SIZE_SMALL: Vector2i = Vector2i(1024, 600)
const CENTRE_TOLERANCE: float = 2.0
const EDGE_MARGIN: float = 24.0
const EXPECTED_LAYER: int = 30
const TITLE_PATH: String = "Root/TitleScreen/TitleBox/TitleLabel"
const PROMPT_PATH: String = "Root/TitleScreen/TitleBox/PromptLabel"
const LINE_PATH: String = "Root/TextScreen/LineLabel"
const DAY_PATH: String = "Root/DayScreen/DayLabel"

var _viewport: SubViewport
var _prologue: Prologue


func before_test() -> void:
	_viewport = SubViewport.new()
	_viewport.size = SIZE_LARGE
	add_child(_viewport)
	var scene: PackedScene = load(PROLOGUE_SCENE_PATH) as PackedScene
	_prologue = scene.instantiate() as Prologue
	_viewport.add_child(_prologue)
	_prologue.bind(PS1Settings.new())
	_prologue.open()
	await _settle()


func after_test() -> void:
	var viewport: Variant = _viewport
	if is_instance_valid(viewport):
		(viewport as SubViewport).free()


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _control(path: String) -> Control:
	return _prologue.get_node(path) as Control


func _window(size: Vector2i) -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(size))


## Begins the shot and advances to text time t, then waits for layout.
func _go_to_text_time(t: float) -> void:
	_prologue.begin()
	_prologue.advance(PrologueInfo.SINKING_S + t)
	await _settle()


func _assert_title_layout(size: Vector2i) -> void:
	var title: Label = _control(TITLE_PATH) as Label
	var prompt: Label = _control(PROMPT_PATH) as Label
	var window: Rect2 = _window(size)
	assert_str(title.text).is_not_empty()
	assert_str(prompt.text).is_not_empty()
	assert_bool(window.encloses(title.get_global_rect())).is_true()
	assert_bool(window.encloses(prompt.get_global_rect())).is_true()
	assert_float(title.get_global_rect().get_center().x).is_equal_approx(
		size.x / 2.0, CENTRE_TOLERANCE
	)
	assert_float(prompt.get_global_rect().get_center().x).is_equal_approx(
		size.x / 2.0, CENTRE_TOLERANCE
	)
	assert_float(prompt.get_global_rect().position.y).is_greater_equal(
		title.get_global_rect().end.y
	)
	assert_int(title.horizontal_alignment).is_equal(HORIZONTAL_ALIGNMENT_CENTER)
	assert_int(prompt.horizontal_alignment).is_equal(HORIZONTAL_ALIGNMENT_CENTER)


## Index of the longest of the five lines.
func _longest_index() -> int:
	var best: int = 0
	for i: int in PrologueInfo.TEXT_LINES.size():
		if PrologueInfo.TEXT_LINES[i].length() > PrologueInfo.TEXT_LINES[best].length():
			best = i
	return best


## Text time in the middle of the hold of the longest line.
func _longest_line_time() -> float:
	return float(_longest_index()) * PrologueInfo.LINE_SLOT_S + 1.0


func _assert_lines_layout(size: Vector2i) -> void:
	var label: Label = _control(LINE_PATH) as Label
	var day: Label = _control(DAY_PATH) as Label
	var rect: Rect2 = label.get_global_rect()
	var inner: Rect2 = _window(size).grow(-EDGE_MARGIN)
	assert_str(label.text).is_equal(PrologueInfo.TEXT_LINES[_longest_index()])
	assert_bool(label.is_visible_in_tree()).is_true()
	assert_float(label.modulate.a).is_equal(1.0)
	assert_bool(inner.encloses(rect)).is_true()
	assert_float(rect.get_center().x).is_equal_approx(size.x / 2.0, CENTRE_TOLERANCE)
	assert_float(rect.get_center().y).is_equal_approx(size.y / 2.0, CENTRE_TOLERANCE)
	assert_int(label.horizontal_alignment).is_equal(HORIZONTAL_ALIGNMENT_CENTER)
	assert_int(label.focus_mode).is_equal(Control.FOCUS_NONE)
	assert_int(label.get_theme_font_size("font_size")).is_equal(
		day.get_theme_font_size("font_size")
	)
	assert_object(label.get_theme_color("font_color")).is_equal(day.get_theme_color("font_color"))
	assert_int(_control("Root/TextScreen").get_child_count()).is_equal(1)


func _assert_day_layout(size: Vector2i) -> void:
	var day: Label = _control(DAY_PATH) as Label
	var rect: Rect2 = day.get_global_rect()
	assert_str(day.text).is_equal(PrologueInfo.DAY_TEXT)
	assert_bool(_window(size).encloses(rect)).is_true()
	assert_float(rect.get_center().x).is_equal_approx(size.x / 2.0, CENTRE_TOLERANCE)
	assert_float(rect.get_center().y).is_equal_approx(size.y / 2.0, CENTRE_TOLERANCE)


func test_title_texts_come_from_prologue_info() -> void:
	assert_str((_control(TITLE_PATH) as Label).text).is_equal(PrologueInfo.TITLE_TEXT)
	assert_str((_control(PROMPT_PATH) as Label).text).is_equal(PrologueInfo.PROMPT_TEXT)
	assert_str((_control(DAY_PATH) as Label).text).is_equal(PrologueInfo.DAY_TEXT)
	var all: Array[Control] = []
	_collect_controls(_prologue, all)
	assert_bool(all.size() > 0).is_true()
	for control: Control in all:
		assert_int(control.focus_mode).is_equal(Control.FOCUS_NONE)


func _collect_controls(node: Node, out: Array[Control]) -> void:
	for child: Node in node.get_children():
		if child is Control:
			out.append(child as Control)
		_collect_controls(child, out)


func test_title_fits_at_1152x648() -> void:
	_assert_title_layout(SIZE_LARGE)


func test_title_fits_at_1024x600() -> void:
	_viewport.size = SIZE_SMALL
	await _settle()
	_assert_title_layout(SIZE_SMALL)


func test_text_lines_fit_at_1152x648() -> void:
	await _go_to_text_time(_longest_line_time())
	assert_int(_prologue.stage()).is_equal(PrologueInfo.Stage.TEXT)
	_assert_lines_layout(SIZE_LARGE)


func test_text_lines_fit_at_1024x600() -> void:
	_viewport.size = SIZE_SMALL
	await _go_to_text_time(_longest_line_time())
	_assert_lines_layout(SIZE_SMALL)


func test_day_label_is_centred_at_both_sizes() -> void:
	await _go_to_text_time(PrologueInfo.DAY_START_S + PrologueInfo.DAY_FADE_S * 0.5)
	for size: Vector2i in [SIZE_LARGE, SIZE_SMALL]:
		_viewport.size = size
		await _settle()
		_assert_day_layout(size)


func test_prologue_is_on_layer_30_above_card_and_hud() -> void:
	assert_int(_prologue.layer).is_equal(EXPECTED_LAYER)
	var hud: CanvasLayer = (load(HUD_SCENE_PATH) as PackedScene).instantiate() as CanvasLayer
	var card: CanvasLayer = (load(CARD_SCENE_PATH) as PackedScene).instantiate() as CanvasLayer
	assert_int(_prologue.layer).is_greater(hud.layer)
	assert_int(_prologue.layer).is_greater(card.layer)
	hud.free()
	card.free()
