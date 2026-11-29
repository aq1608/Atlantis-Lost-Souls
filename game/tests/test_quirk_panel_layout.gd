# Feature: quirk-toggle-menu -- layout smoke test for Day1QuirkPanel (Task 8.2, Req 6.4 to 6.7).
# The panel is instantiated under a 1152x648 SubViewport so Control layout runs, even headless.
extends GdUnitTestSuite

const PANEL_SCENE_PATH: String = "res://lost_souls/ui/day1_quirk_panel.tscn"
const VIEWPORT_SIZE: Vector2i = Vector2i(1152, 648)
const EXPECTED_PANEL_SIZE: Vector2 = Vector2(680.0, 284.0)
const SIZE_TOLERANCE: float = 2.0
const STATE_MIN_WIDTH: float = 44.0
const PANEL_MARGIN: float = 12.0
const BOTTOM_BAND_TOLERANCE: float = 6.0

var _viewport: SubViewport
var _panel: Day1QuirkPanel
var _panel_rect: Rect2


func before_test() -> void:
	_viewport = SubViewport.new()
	_viewport.size = VIEWPORT_SIZE
	add_child(_viewport)
	var scene: PackedScene = load(PANEL_SCENE_PATH) as PackedScene
	_panel = scene.instantiate() as Day1QuirkPanel
	_viewport.add_child(_panel)
	_panel.bind(PS1Settings.new())
	_panel.open(0.5)
	await get_tree().process_frame
	await get_tree().process_frame
	_panel_rect = _control("Panel").get_global_rect()


func after_test() -> void:
	var viewport: Variant = _viewport
	if is_instance_valid(viewport):
		(viewport as SubViewport).free()


func _control(path: String) -> Control:
	return _panel.get_node(path) as Control


func test_panel_layout_stays_inside_panel_at_window_size() -> void:
	var grid_rect: Rect2 = _control("Panel/Margin/Content/QuirkGrid").get_global_rect()
	var volume_rect: Rect2 = _control("Panel/Margin/Content/VolumeRow").get_global_rect()
	assert_bool(_panel_rect.encloses(grid_rect)).is_true()
	assert_bool(_panel_rect.encloses(volume_rect)).is_true()
	assert_float(volume_rect.position.y).is_greater_equal(grid_rect.end.y)


func test_panel_is_about_680x284_and_centred() -> void:
	assert_float(_panel_rect.size.x).is_equal_approx(EXPECTED_PANEL_SIZE.x, SIZE_TOLERANCE)
	assert_float(_panel_rect.size.y).is_equal_approx(EXPECTED_PANEL_SIZE.y, SIZE_TOLERANCE)
	var centre: Vector2 = _panel_rect.get_center()
	assert_float(centre.x).is_equal_approx(VIEWPORT_SIZE.x / 2.0, SIZE_TOLERANCE)
	assert_float(centre.y).is_equal_approx(VIEWPORT_SIZE.y / 2.0, SIZE_TOLERANCE)


func test_no_empty_band_under_volume_row() -> void:
	var volume_rect: Rect2 = _control("Panel/Margin/Content/VolumeRow").get_global_rect()
	var content_bottom: float = volume_rect.end.y + PANEL_MARGIN
	assert_float(content_bottom).is_equal_approx(_panel_rect.end.y, BOTTOM_BAND_TOLERANCE)


func test_cause_labels_do_not_spill_out_of_panel() -> void:
	var grid: GridContainer = _control("Panel/Margin/Content/QuirkGrid") as GridContainer
	assert_int(grid.get_child_count()).is_equal(Day1QuirkPanel.QUIRK_ROWS.size() * 3)
	for i: int in range(2, grid.get_child_count(), 3):
		var cause: Control = grid.get_child(i) as Control
		assert_bool(_panel_rect.encloses(cause.get_global_rect())).is_true()


func test_state_labels_have_minimum_width() -> void:
	var grid: GridContainer = _control("Panel/Margin/Content/QuirkGrid") as GridContainer
	for i: int in range(1, grid.get_child_count(), 3):
		var state: Control = grid.get_child(i) as Control
		assert_float(state.get_combined_minimum_size().x).is_greater_equal(STATE_MIN_WIDTH)
		assert_float(state.size.x).is_greater_equal(STATE_MIN_WIDTH)
