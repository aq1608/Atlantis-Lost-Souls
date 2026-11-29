# Feature: quirk-toggle-menu -- layout smoke test for Day1QuirkPanel (Task 8.2, Req 6.4 to 6.7).
# Feature: controls-help -- Controls line fit (Task 5.2, Req 8.1 to 8.6).
# The panel is instantiated under a 1152x648 SubViewport so Control layout runs, even headless.
extends GdUnitTestSuite

const PANEL_SCENE_PATH: String = "res://lost_souls/ui/day1_quirk_panel.tscn"
const VIEWPORT_SIZE: Vector2i = Vector2i(1152, 648)
const SMALL_VIEWPORT_SIZE: Vector2i = Vector2i(1024, 600)
const EXPECTED_PANEL_SIZE: Vector2 = Vector2(680.0, 308.0)
const GRID_PATH: String = "Panel/Margin/Content/QuirkGrid"
const VOLUME_PATH: String = "Panel/Margin/Content/VolumeRow"
const CONTROLS_LINE_PATH: String = "Panel/Margin/Content/ControlsLine"
const SIZE_TOLERANCE: float = 2.0
const STATE_MIN_WIDTH: float = 44.0
const PANEL_MARGIN: float = 12.0
const BOTTOM_BAND_TOLERANCE: float = 6.0
const LINE_COLOR: Color = Color(0.6, 0.6, 0.6)
const LINE_FONT_SIZE: int = 14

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


## Grid, volume row and controls line sit inside the panel, in order, without overlap.
func _assert_layout_inside_panel() -> void:
	var grid_rect: Rect2 = _control(GRID_PATH).get_global_rect()
	var volume_rect: Rect2 = _control(VOLUME_PATH).get_global_rect()
	var line_rect: Rect2 = _control(CONTROLS_LINE_PATH).get_global_rect()
	assert_bool(_panel_rect.encloses(grid_rect)).is_true()
	assert_bool(_panel_rect.encloses(volume_rect)).is_true()
	assert_bool(_panel_rect.encloses(line_rect)).is_true()
	assert_float(volume_rect.position.y).is_greater_equal(grid_rect.end.y)
	assert_float(line_rect.position.y).is_greater_equal(volume_rect.end.y)


func _assert_size_and_centring(view_size: Vector2i) -> void:
	assert_float(_panel_rect.size.x).is_equal_approx(EXPECTED_PANEL_SIZE.x, SIZE_TOLERANCE)
	assert_float(_panel_rect.size.y).is_equal_approx(EXPECTED_PANEL_SIZE.y, SIZE_TOLERANCE)
	var centre: Vector2 = _panel_rect.get_center()
	assert_float(centre.x).is_equal_approx(view_size.x / 2.0, SIZE_TOLERANCE)
	assert_float(centre.y).is_equal_approx(view_size.y / 2.0, SIZE_TOLERANCE)


func _assert_no_band_under_controls_line() -> void:
	var line_rect: Rect2 = _control(CONTROLS_LINE_PATH).get_global_rect()
	var content_bottom: float = line_rect.end.y + PANEL_MARGIN
	assert_float(content_bottom).is_equal_approx(_panel_rect.end.y, BOTTOM_BAND_TOLERANCE)


func test_panel_layout_stays_inside_panel_at_window_size() -> void:
	_assert_layout_inside_panel()


func test_panel_size_and_centring() -> void:
	_assert_size_and_centring(VIEWPORT_SIZE)


func test_no_empty_band_under_controls_line() -> void:
	_assert_no_band_under_controls_line()


func test_controls_line_text_and_style() -> void:
	var line: Label = _control(CONTROLS_LINE_PATH) as Label
	assert_object(line).is_not_null()
	assert_str(line.text).is_equal(ControlsInfo.panel_line())
	assert_bool(line.get_theme_color("font_color").is_equal_approx(LINE_COLOR)).is_true()
	assert_int(line.get_theme_font_size("font_size")).is_equal(LINE_FONT_SIZE)


func test_panel_fits_at_1024x600() -> void:
	_viewport.size = SMALL_VIEWPORT_SIZE
	await get_tree().process_frame
	await get_tree().process_frame
	_panel_rect = _control("Panel").get_global_rect()
	_assert_size_and_centring(SMALL_VIEWPORT_SIZE)
	_assert_layout_inside_panel()
	_assert_no_band_under_controls_line()
	var window_rect: Rect2 = Rect2(Vector2.ZERO, Vector2(SMALL_VIEWPORT_SIZE))
	assert_bool(window_rect.encloses(_panel_rect)).is_true()
	var grid: GridContainer = _control(GRID_PATH) as GridContainer
	for i: int in range(grid.get_child_count()):
		var cell: Control = grid.get_child(i) as Control
		assert_bool(_panel_rect.encloses(cell.get_global_rect())).is_true()


func test_cause_labels_do_not_spill_out_of_panel() -> void:
	var grid: GridContainer = _control(GRID_PATH) as GridContainer
	assert_int(grid.get_child_count()).is_equal(Day1QuirkPanel.QUIRK_ROWS.size() * 3)
	for i: int in range(2, grid.get_child_count(), 3):
		var cause: Control = grid.get_child(i) as Control
		assert_bool(_panel_rect.encloses(cause.get_global_rect())).is_true()


func test_state_labels_have_minimum_width() -> void:
	var grid: GridContainer = _control(GRID_PATH) as GridContainer
	for i: int in range(1, grid.get_child_count(), 3):
		var state: Control = grid.get_child(i) as Control
		assert_float(state.get_combined_minimum_size().x).is_greater_equal(STATE_MIN_WIDTH)
		assert_float(state.size.x).is_greater_equal(STATE_MIN_WIDTH)
