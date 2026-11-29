# Feature: controls-help -- layout test for Day1ControlsCard (Task 2.2, Req 1.4, 2.2 to 2.6).
# The card is instantiated under a SubViewport so Control layout runs, even headless.
extends GdUnitTestSuite

const CARD_SCENE_PATH: String = "res://lost_souls/ui/day1_controls_card.tscn"
const SIZE_LARGE: Vector2i = Vector2i(1152, 648)
const SIZE_SMALL: Vector2i = Vector2i(1024, 600)
const CENTRE_TOLERANCE: float = 2.0
const BAND_TOLERANCE: float = 2.0
const PANEL_MARGIN: float = 12.0
const DESCRIPTION_GREY: Color = Color(0.6, 0.6, 0.6)
const EXPECTED_LAYER: int = 20
const CONTENT: String = "Center/Panel/Margin/Content"

var _viewport: SubViewport
var _card: Day1ControlsCard


func before_test() -> void:
	_viewport = SubViewport.new()
	_viewport.size = SIZE_LARGE
	add_child(_viewport)
	var scene: PackedScene = load(CARD_SCENE_PATH) as PackedScene
	_card = scene.instantiate() as Day1ControlsCard
	_viewport.add_child(_card)
	_card.open()
	await _settle()


func after_test() -> void:
	var viewport: Variant = _viewport
	if is_instance_valid(viewport):
		(viewport as SubViewport).free()


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _control(path: String) -> Control:
	return _card.get_node(path) as Control


func _grid() -> GridContainer:
	return _control(CONTENT + "/ControlsGrid") as GridContainer


func _panel_rect() -> Rect2:
	return _control("Center/Panel").get_global_rect()


func _assert_layout(size: Vector2i) -> void:
	var panel_rect: Rect2 = _panel_rect()
	var title_rect: Rect2 = _control(CONTENT + "/Title").get_global_rect()
	var grid_rect: Rect2 = _grid().get_global_rect()
	var footer_rect: Rect2 = _control(CONTENT + "/Footer").get_global_rect()
	assert_bool(panel_rect.encloses(title_rect)).is_true()
	assert_bool(panel_rect.encloses(grid_rect)).is_true()
	assert_bool(panel_rect.encloses(footer_rect)).is_true()
	assert_float(grid_rect.position.y).is_greater_equal(title_rect.end.y)
	assert_float(footer_rect.position.y).is_greater_equal(grid_rect.end.y)
	assert_bool(Rect2(Vector2.ZERO, Vector2(size)).encloses(panel_rect)).is_true()
	assert_int(_grid().get_child_count()).is_equal(ControlsInfo.ROWS.size() * 2)
	for cell: Node in _grid().get_children():
		assert_str((cell as Label).text).is_not_empty()


func test_card_texts_come_from_controls_info() -> void:
	var title: Label = _control(CONTENT + "/Title") as Label
	var footer: Label = _control(CONTENT + "/Footer") as Label
	assert_str(title.text).is_equal(ControlsInfo.TITLE)
	assert_str(footer.text).is_equal(ControlsInfo.FOOTER)
	assert_int(_grid().get_child_count()).is_equal(ControlsInfo.ROWS.size() * 2)
	for i: int in ControlsInfo.ROWS.size():
		var row: Dictionary = ControlsInfo.ROWS[i]
		assert_str((_grid().get_child(i * 2) as Label).text).is_equal(row["keys"] as String)
		assert_str((_grid().get_child(i * 2 + 1) as Label).text).is_equal(row["label"] as String)


func test_description_cells_are_grey_0_6_and_key_cells_are_default() -> void:
	for i: int in _grid().get_child_count():
		var cell: Label = _grid().get_child(i) as Label
		if i % 2 == 1:
			assert_bool(cell.has_theme_color_override("font_color")).is_true()
			var colour: Color = cell.get_theme_color("font_color")
			assert_bool(colour.is_equal_approx(DESCRIPTION_GREY)).is_true()
		else:
			assert_bool(cell.has_theme_color_override("font_color")).is_false()


func test_card_layout_inside_panel_at_1152x648() -> void:
	_assert_layout(SIZE_LARGE)


func test_card_layout_inside_panel_at_1024x600() -> void:
	_viewport.size = SIZE_SMALL
	await _settle()
	_assert_layout(SIZE_SMALL)


func test_card_is_centred_at_both_sizes() -> void:
	for size: Vector2i in [SIZE_LARGE, SIZE_SMALL]:
		_viewport.size = size
		await _settle()
		var centre: Vector2 = _panel_rect().get_center()
		assert_float(centre.x).is_equal_approx(size.x / 2.0, CENTRE_TOLERANCE)
		assert_float(centre.y).is_equal_approx(size.y / 2.0, CENTRE_TOLERANCE)


func test_card_has_no_empty_band() -> void:
	var footer_rect: Rect2 = _control(CONTENT + "/Footer").get_global_rect()
	var content_bottom: float = footer_rect.end.y + PANEL_MARGIN
	assert_float(content_bottom).is_equal_approx(_panel_rect().end.y, BAND_TOLERANCE)


func test_card_is_on_layer_20_and_hidden_until_opened() -> void:
	assert_int(_card.layer).is_equal(EXPECTED_LAYER)
	var scene: PackedScene = load(CARD_SCENE_PATH) as PackedScene
	var fresh: Day1ControlsCard = scene.instantiate() as Day1ControlsCard
	assert_bool(fresh.visible).is_false()
	assert_bool(fresh.is_open()).is_false()
	fresh.free()
	assert_bool(_card.is_open()).is_true()
