# Feature: quirk-toggle-menu -- standalone smoke and property tests for Day1QuirkPanel (Task 1.3).
# The panel is tested alone: no Day1Scene, no AudioManager writes. The slider is never driven here,
# so the Master bus is untouched.
extends GdUnitTestSuite

const PANEL_SCENE_PATH: String = "res://lost_souls/ui/day1_quirk_panel.tscn"

## Fixed fuzzer seed so every property run is reproducible and replayable.
const FUZZER_SEED: int = 42
## Minimum fuzzer iterations per property test.
const FUZZER_ITERATIONS: int = 500

const KEYS: Array[StringName] = [
	&"snap_enabled",
	&"affine_enabled",
	&"fog_enabled",
	&"post_enabled",
	&"quant_enabled",
	&"dither_enabled",
]

var _panel: Day1QuirkPanel
var _settings: PS1Settings
var _pressed_keys: Array[StringName] = []
var _volume_emits: int = 0


func before_test() -> void:
	_settings = PS1Settings.new()
	var scene: PackedScene = load(PANEL_SCENE_PATH) as PackedScene
	_panel = auto_free(scene.instantiate()) as Day1QuirkPanel
	add_child(_panel)
	_panel.bind(_settings)
	_pressed_keys.clear()
	_volume_emits = 0
	_panel.quirk_row_pressed.connect(_on_row_pressed)
	_panel.volume_changed.connect(_on_volume_changed)


func _on_row_pressed(key: StringName) -> void:
	_pressed_keys.append(key)


func _on_volume_changed(_value: float) -> void:
	_volume_emits += 1


func _row_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for key: StringName in KEYS:
		out.append(_panel._buttons[key] as Button)
	return out


func _state_text(key: StringName) -> String:
	return (_panel._state_labels[key] as Label).text


func _read_bools() -> Array[bool]:
	var out: Array[bool] = []
	for key: StringName in KEYS:
		out.append(_settings.get(key) as bool)
	return out


func test_panel_starts_hidden() -> void:
	assert_bool(_panel.is_open()).is_false()
	assert_bool(_panel.visible).is_false()


func test_open_shows_panel_and_sets_slider_without_signal() -> void:
	_panel.open(0.37)
	assert_bool(_panel.is_open()).is_true()
	assert_float(_panel._volume_slider.value).is_equal_approx(0.37, 0.001)
	assert_int(_volume_emits).is_equal(0)


func test_close_hides_panel_and_emits_signals() -> void:
	var opened: Array[int] = [0]
	var closed: Array[int] = [0]
	_panel.panel_opened.connect(func() -> void: opened[0] += 1)
	_panel.panel_closed.connect(func() -> void: closed[0] += 1)
	_panel.open(0.5)
	_panel.close()
	assert_bool(_panel.is_open()).is_false()
	assert_int(opened[0]).is_equal(1)
	assert_int(closed[0]).is_equal(1)


func test_six_rows_with_designed_labels_and_cause_text() -> void:
	_panel.open(0.5)
	assert_int(Day1QuirkPanel.QUIRK_ROWS.size()).is_equal(6)
	assert_int(_panel._row_container.get_child_count()).is_equal(6)
	for i: int in range(6):
		var row: Dictionary = Day1QuirkPanel.QUIRK_ROWS[i]
		assert_str(str(row["key"])).is_equal(str(KEYS[i]))
		var line: HBoxContainer = _panel._row_container.get_child(i) as HBoxContainer
		assert_int(line.get_child_count()).is_equal(3)
		assert_str((line.get_child(0) as Button).text).is_equal(row["label"])
		assert_str((line.get_child(2) as Label).text).is_equal(row["cause"])
		assert_str(row["cause"]).is_not_empty()


func test_refresh_writes_on_off_matching_each_boolean() -> void:
	for i: int in range(6):
		_settings.set(KEYS[i], i % 2 == 0)
	_panel.refresh()
	for i: int in range(6):
		assert_str(_state_text(KEYS[i])).is_equal("ON" if i % 2 == 0 else "OFF")
	_settings.set(&"fog_enabled", true)
	_panel.refresh()
	assert_str(_state_text(&"fog_enabled")).is_equal("ON")


func test_open_refreshes_state_labels() -> void:
	_settings.snap_enabled = false
	_panel.open(0.5)
	assert_str(_state_text(&"snap_enabled")).is_equal("OFF")


func test_row_buttons_and_slider_have_focus_none() -> void:
	var buttons: Array[Button] = _row_buttons()
	assert_int(buttons.size()).is_equal(6)
	for button: Button in buttons:
		assert_int(button.focus_mode).is_equal(Control.FOCUS_NONE)
	assert_int(_panel._volume_slider.focus_mode).is_equal(Control.FOCUS_NONE)


# Feature: quirk-toggle-menu, Property 3: A row press reports its own key and changes no setting
# Validates: Requirements 3.3
func test_row_press_reports_key_and_changes_no_setting(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var index: int = clampi(int(fuzzer.next_value() * 6.0), 0, 5)
	for key: StringName in KEYS:
		_settings.set(key, fuzzer.next_value() > 0.5)
	var before: Array[bool] = _read_bools()
	_pressed_keys.clear()
	(_panel._buttons[KEYS[index]] as Button).pressed.emit()
	assert_int(_pressed_keys.size()).is_equal(1)
	assert_str(str(_pressed_keys[0])).is_equal(str(KEYS[index]))
	assert_array(_read_bools()).is_equal(before)
