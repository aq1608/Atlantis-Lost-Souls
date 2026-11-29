# Feature: quirk-toggle-menu -- property tests for Day1Scene.set_quirk (Task 6.2).
# One Day 1 scene is spawned per iteration-run in before_test and driven directly; the scene's own
# _process is off (_spawn_manual). No reload_current_scene() anywhere.
extends "res://tests/stalker_smoke_base.gd"

## Fixed fuzzer seed so every property run is reproducible and replayable.
const FUZZER_SEED: int = 42
## Minimum fuzzer iterations per property test.
const FUZZER_ITERATIONS: int = 500
const MAX_SEQUENCE: int = 12
const TOGGLE_ACTION: String = "ps1_toggle_panel"

const KEYS: Array[StringName] = [
	&"snap_enabled",
	&"affine_enabled",
	&"fog_enabled",
	&"post_enabled",
	&"quant_enabled",
	&"dither_enabled",
]

## Day 1 scene under test. Variant because the instance may already be freed.
var _scene: Variant = null
## Cycles in Property 4 whose prior process_mode was DISABLED (proves Req 2.5 is exercised).
var _disabled_player_cycles: int = 0
var _disabled_stalker_cycles: int = 0


func after_test() -> void:
	super.after_test()
	Input.action_release(TOGGLE_ACTION)
	for action: StringName in _action_names():
		Input.action_release(action)
	_scene = null


## The six ps1_toggle_* action names, in KEYS order.
static func _action_names() -> Array[StringName]:
	return [
		&"ps1_toggle_snap",
		&"ps1_toggle_affine",
		&"ps1_toggle_fog",
		&"ps1_toggle_post",
		&"ps1_toggle_quant",
		&"ps1_toggle_dither",
	]


func _live_scene() -> Control:
	assert_bool(is_instance_valid(_scene)).is_true()
	return _scene as Control


func _settings() -> PS1Settings:
	return _live_scene().get("settings") as PS1Settings


func _panel() -> Day1QuirkPanel:
	return _live_scene().get("_quirk_panel") as Day1QuirkPanel


func _state_text(key: StringName) -> String:
	var labels: Dictionary = _panel().get("_state_labels") as Dictionary
	return (labels[key] as Label).text


func _index_from(value: float, count: int) -> int:
	return clampi(int(value * float(count)), 0, count - 1)


## Set the six booleans from the fuzzer and bring the panel and global shader state in line.
func _randomize_start(fuzzer: Fuzzer) -> void:
	var settings: PS1Settings = _settings()
	for key: StringName in KEYS:
		settings.set(key, (fuzzer.next_value() as float) > 0.5)
	var viewport: PS1Viewport = _live_scene().get_node("PS1Viewport") as PS1Viewport
	settings.apply_to(viewport)
	_panel().refresh()


func _read_bools() -> Array[bool]:
	var out: Array[bool] = []
	for key: StringName in KEYS:
		out.append(_settings().get(key) as bool)
	return out


func _action_event(action: StringName) -> InputEventAction:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	return event


## Flip a quirk either through set_quirk or through the matching 1-6 key action.
func _flip(index: int, use_key: bool) -> void:
	if use_key:
		_live_scene().call("_input", _action_event(_action_names()[index]))
	else:
		_live_scene().call("set_quirk", KEYS[index])


func _assert_rows_match() -> void:
	var settings: PS1Settings = _settings()
	for key: StringName in KEYS:
		var expected: String = "ON" if (settings.get(key) as bool) else "OFF"
		assert_str(_state_text(key)).is_equal(expected)


func _assert_applied(key: StringName) -> void:
	# global_shader_parameter_get is editor-only, so the applied state is read from the viewport.
	var expected: bool = _settings().get(key) as bool
	if key == &"post_enabled":
		var viewport: PS1Viewport = _live_scene().get_node("PS1Viewport") as PS1Viewport
		assert_bool(viewport.post_enabled).is_equal(expected)


# Feature: quirk-toggle-menu, Property 1: set_quirk flips exactly the targeted quirk
# Validates: Requirements 3.4, 3.5, 3.6
# One scene, FUZZER_ITERATIONS fuzzed cases: awaiting a scene spawn per fuzzer iteration is not
# supported by the gdUnit4 fuzzed stage, so the seeded loop runs inside the test body.
func test_set_quirk_flips_exactly_the_targeted_quirk() -> void:
	_scene = await _spawn_manual()
	seed(FUZZER_SEED)
	var fuzzer: Fuzzer = FloatFuzzer.new(0.0, 1.0)
	for iteration: int in range(FUZZER_ITERATIONS):
		_check_flip_property(fuzzer)


func _check_flip_property(fuzzer: Fuzzer) -> void:
	_randomize_start(fuzzer)
	var index: int = _index_from(fuzzer.next_value(), KEYS.size())
	var before: Array[bool] = _read_bools()
	_live_scene().call("set_quirk", KEYS[index])
	var after: Array[bool] = _read_bools()
	for i: int in range(KEYS.size()):
		var expected: bool = (not before[i]) if i == index else before[i]
		assert_bool(after[i]).is_equal(expected)
	_assert_applied(KEYS[index])
	# Unknown keys are ignored: nothing changes and no arbitrary property is written.
	_live_scene().call("set_quirk", &"snap_resolution")
	_live_scene().call("set_quirk", &"not_a_quirk")
	assert_array(_read_bools()).is_equal(after)
	# A second call restores the original six values.
	_live_scene().call("set_quirk", KEYS[index])
	assert_array(_read_bools()).is_equal(before)
	_assert_applied(KEYS[index])


# gdlint: disable=max-line-length
# Feature: quirk-toggle-menu, Property 2: The panel display matches PS1Settings after any set_quirk sequence
# gdlint: enable=max-line-length
# Validates: Requirements 3.4, 3.5, 3.7
func test_panel_display_matches_settings_after_any_sequence() -> void:
	_scene = await _spawn_manual()
	seed(FUZZER_SEED)
	var fuzzer: Fuzzer = FloatFuzzer.new(0.0, 1.0)
	for iteration: int in range(FUZZER_ITERATIONS):
		_check_display_property(fuzzer)


func _check_display_property(fuzzer: Fuzzer) -> void:
	_randomize_start(fuzzer)
	_assert_rows_match()
	var length: int = 1 + _index_from(fuzzer.next_value(), MAX_SEQUENCE)
	for step: int in range(length):
		var index: int = _index_from(fuzzer.next_value(), KEYS.size())
		_flip(index, (fuzzer.next_value() as float) > 0.5)
		_assert_rows_match()
	var panel: Day1QuirkPanel = _panel()
	_live_scene().call("_toggle_quirk_panel")
	assert_bool(panel.is_open()).is_true()
	_assert_rows_match()
	_live_scene().call("_toggle_quirk_panel")
	assert_bool(panel.is_open()).is_false()
	_live_scene().call("_toggle_quirk_panel")
	_assert_rows_match()
	_live_scene().call("_toggle_quirk_panel")
	assert_bool(panel.is_open()).is_false()


# Feature: quirk-toggle-menu
# Feature: quirk-toggle-menu,
# Property 4: Opening then closing the panel restores process_mode exactly
# Validates: Requirements 2.1, 2.2, 2.3, 2.4, 2.5
func test_open_close_restores_process_mode_exactly() -> void:
	_scene = await _spawn_manual()
	_disabled_player_cycles = 0
	_disabled_stalker_cycles = 0
	seed(FUZZER_SEED)
	var fuzzer: Fuzzer = FloatFuzzer.new(0.0, 1.0)
	for iteration: int in range(FUZZER_ITERATIONS):
		_check_process_mode_property(fuzzer)
	# Req 2.5 guard: the already-DISABLED prior value must have been exercised for both nodes.
	assert_int(_disabled_player_cycles).is_greater(0)
	assert_int(_disabled_stalker_cycles).is_greater(0)


func _random_mode(fuzzer: Fuzzer) -> Node.ProcessMode:
	var modes: Array[Node.ProcessMode] = [
		Node.PROCESS_MODE_INHERIT,
		Node.PROCESS_MODE_PAUSABLE,
		Node.PROCESS_MODE_ALWAYS,
		Node.PROCESS_MODE_WHEN_PAUSED,
		Node.PROCESS_MODE_DISABLED,
	]
	return modes[_index_from(fuzzer.next_value(), modes.size())]


func _count_disabled(player_mode: Node.ProcessMode, stalker_mode: Node.ProcessMode) -> void:
	if player_mode == Node.PROCESS_MODE_DISABLED:
		_disabled_player_cycles += 1
	if stalker_mode == Node.PROCESS_MODE_DISABLED:
		_disabled_stalker_cycles += 1


func _check_process_mode_property(fuzzer: Fuzzer) -> void:
	var player: Node = _live_scene().get("_player") as Node
	var stalker: Node = _live_scene().get("_stalker") as Node
	assert_object(player).is_not_null()
	assert_object(stalker).is_not_null()
	var cycles: int = 1 + _index_from(fuzzer.next_value(), 4)
	for cycle: int in range(cycles):
		# Modes may change between cycles while the panel is closed; each open must capture them.
		var player_mode: Node.ProcessMode = _random_mode(fuzzer)
		var stalker_mode: Node.ProcessMode = _random_mode(fuzzer)
		player.process_mode = player_mode
		stalker.process_mode = stalker_mode
		_count_disabled(player_mode, stalker_mode)
		_live_scene().call("_toggle_quirk_panel")
		assert_bool(_panel().is_open()).is_true()
		assert_int(player.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
		assert_int(stalker.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
		_live_scene().call("_toggle_quirk_panel")
		assert_bool(_panel().is_open()).is_false()
		assert_int(player.process_mode).is_equal(player_mode)
		assert_int(stalker.process_mode).is_equal(stalker_mode)


# Feature: quirk-toggle-menu, Property 5: The Saved_Volume mirrors the slider's last value
# Validates: Requirements 4.3
# Explicit 0.0 and 1.0 run first, then FUZZER_ITERATIONS fuzzed values in [0, 1].
func test_saved_volume_mirrors_the_slider() -> void:
	_scene = await _spawn_manual()
	seed(FUZZER_SEED)
	var fuzzer: Fuzzer = FloatFuzzer.new(0.0, 1.0)
	_check_volume_property(0.0)
	_check_volume_property(1.0)
	for iteration: int in range(FUZZER_ITERATIONS):
		_check_volume_property(fuzzer.next_value() as float)
	AudioManager.reset()
	assert_float(_master_db()).is_equal_approx(AudioManager.DEFAULT_BUS_DB, 0.001)


func _master_db() -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(AudioManager.BUS_MASTER))


## Drive the slider to value and check Saved_Volume and the Master bus follow it.
func _check_volume_property(value: float) -> void:
	var slider: HSlider = _panel().get("_volume_slider") as HSlider
	# The slider snaps to its step; an unchanged value emits nothing, so move away first.
	if is_equal_approx(slider.value, snappedf(value, slider.step)):
		slider.set_value_no_signal(0.0 if value > 0.5 else 1.0)
	slider.value = value
	var shown: float = slider.value
	assert_float(_live_scene().get("_saved_volume") as float).is_equal(shown)
	var expected_db: float = maxf(linear_to_db(shown), AudioManager.SILENT_DB)
	assert_float(_master_db()).is_equal_approx(expected_db, 0.001)


# Feature: quirk-toggle-menu, Property 6: A Saved_Volume survives the owning scene's
# reset-then-reapply call
# Validates: Requirements 4.4
# Calls the scene's _restart_audio (the audio part of _bind_audio) on the same instance, so the
# Atrium trigger is not connected twice.
func test_saved_volume_survives_same_instance_reset() -> void:
	_scene = await _spawn_manual()
	seed(FUZZER_SEED)
	var fuzzer: Fuzzer = FloatFuzzer.new(0.0, 1.0)
	for iteration: int in range(FUZZER_ITERATIONS):
		_check_reset_property(fuzzer.next_value() as float)
	AudioManager.reset()
	assert_float(_master_db()).is_equal_approx(AudioManager.DEFAULT_BUS_DB, 0.001)


func _check_reset_property(value: float) -> void:
	_check_volume_property(value)
	var chosen_db: float = _master_db()
	# Bug shown: reset() alone puts the Master bus back to the default.
	AudioManager.reset()
	assert_float(_master_db()).is_equal_approx(AudioManager.DEFAULT_BUS_DB, 0.001)
	# The scene's real restart path on the same instance.
	_live_scene().call("_restart_audio")
	assert_float(_master_db()).is_equal_approx(chosen_db, 0.001)
	AudioManager.reset()


# With no Saved_Volume ever set (-1.0), the restart leaves the Master bus at its default.
func test_restart_audio_without_saved_volume_keeps_default() -> void:
	_scene = await _spawn_manual()
	assert_float(_live_scene().get("_saved_volume") as float).is_equal(-1.0)
	_live_scene().call("_restart_audio")
	assert_float(_master_db()).is_equal_approx(AudioManager.DEFAULT_BUS_DB, 0.001)
	AudioManager.reset()


# Req 4.5: merely opening (and closing) the panel does not set Saved_Volume, so a following
# restart still leaves the Master bus at its default.
func test_opening_panel_does_not_set_saved_volume() -> void:
	_scene = await _spawn_manual()
	_live_scene().call("_toggle_quirk_panel")
	assert_bool(_panel().is_open()).is_true()
	assert_float(_live_scene().get("_saved_volume") as float).is_equal(-1.0)
	_live_scene().call("_toggle_quirk_panel")
	assert_float(_live_scene().get("_saved_volume") as float).is_equal(-1.0)
	_live_scene().call("_restart_audio")
	assert_float(_master_db()).is_equal_approx(AudioManager.DEFAULT_BUS_DB, 0.001)
	AudioManager.reset()
