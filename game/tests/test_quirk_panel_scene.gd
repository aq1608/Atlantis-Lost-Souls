# Feature: quirk-toggle-menu -- Day 1 scene tests for the Hint_Line (Task 5.4).
# The scene's own _process is off (_spawn_manual), so the hint timer is driven through advance_hint.
extends "res://tests/stalker_smoke_base.gd"

const HINT_NODE: String = "HintLine"

const TOGGLE_ACTION: String = "ps1_toggle_panel"
const SNAP_ACTION: String = "ps1_toggle_snap"
const ROW_COUNT: int = 6


func after_test() -> void:
	super.after_test()
	Input.action_release(TOGGLE_ACTION)
	Input.action_release(SNAP_ACTION)


func _hint_label(scene: Control) -> Label:
	return _hud_of(scene).get_node(HINT_NODE) as Label


func _panel_of(scene: Control) -> Day1QuirkPanel:
	return scene.get("_quirk_panel") as Day1QuirkPanel


## The real Tab key event; the Input Map action ps1_toggle_panel is bound to physical Tab.
func _tab_event() -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = KEY_TAB
	event.pressed = true
	return event


func _action_event(action: String) -> InputEventAction:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	return event


## Deliver an event through the scene's own _input, as the engine would.
func _send(scene: Control, event: InputEvent) -> void:
	scene.call("_input", event)


func _row_state(panel: Day1QuirkPanel, key: StringName) -> String:
	var labels: Dictionary = panel.get("_state_labels") as Dictionary
	return (labels[key] as Label).text


func _open_panel(scene: Control) -> Day1QuirkPanel:
	_send(scene, _tab_event())
	var panel: Day1QuirkPanel = _panel_of(scene)
	assert_bool(panel.is_open()).is_true()
	return panel


func _settings_of(scene: Control) -> PS1Settings:
	return scene.get("settings") as PS1Settings


func test_panel_starts_hidden_and_opens_with_six_rows() -> void:
	var scene: Control = await _spawn_manual()
	var panel: Day1QuirkPanel = _panel_of(scene)
	assert_object(panel).is_not_null()
	assert_bool(panel.is_open()).is_false()
	_send(scene, _tab_event())
	assert_bool(panel.is_open()).is_true()
	assert_int((panel.get("_buttons") as Dictionary).size()).is_equal(ROW_COUNT)
	assert_int((panel.get("_state_labels") as Dictionary).size()).is_equal(ROW_COUNT)
	var grid: Node = panel.get_node("Panel/Margin/Content/QuirkGrid")
	assert_int(grid.get_child_count()).is_equal(ROW_COUNT * 3)
	assert_str(_row_state(panel, &"snap_enabled")).is_equal("ON")


func test_second_toggle_closes_panel() -> void:
	var scene: Control = await _spawn_manual()
	var panel: Day1QuirkPanel = _open_panel(scene)
	_send(scene, _tab_event())
	assert_bool(panel.is_open()).is_false()


func test_quirk_keys_stay_live_while_panel_open() -> void:
	var scene: Control = await _spawn_manual()
	var panel: Day1QuirkPanel = _open_panel(scene)
	var settings: PS1Settings = _settings_of(scene)
	assert_bool(settings.snap_enabled).is_true()
	_send(scene, _action_event(SNAP_ACTION))
	assert_bool(settings.snap_enabled).is_false()
	assert_str(_row_state(panel, &"snap_enabled")).is_equal("OFF")
	_send(scene, _action_event(SNAP_ACTION))
	assert_bool(settings.snap_enabled).is_true()
	assert_str(_row_state(panel, &"snap_enabled")).is_equal("ON")


func test_mouse_look_and_capture_ignored_while_panel_open() -> void:
	var scene: Control = await _spawn_manual()
	_open_panel(scene)
	var player: Player = _player_of(scene)
	var yaw_before: float = player.rotation.y
	var pivot: Node3D = player.get_node("PitchPivot") as Node3D
	var pitch_before: float = pivot.rotation.x
	# Even with the cursor captured, motion must not reach the Player while the panel is open.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.relative = Vector2(120.0, 80.0)
	_send(scene, motion)
	assert_float(player.rotation.y).is_equal(yaw_before)
	assert_float(pivot.rotation.x).is_equal(pitch_before)
	# A click must not re-capture the released cursor.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	_send(scene, click)
	assert_int(Input.mouse_mode).is_equal(Input.MOUSE_MODE_VISIBLE)


func test_panel_cannot_open_when_ended() -> void:
	var scene: Control = await _spawn_manual()
	scene.set("_ended", true)
	_send(scene, _tab_event())
	assert_bool(_panel_of(scene).is_open()).is_false()


func test_panel_cannot_open_when_caught() -> void:
	var scene: Control = await _spawn_manual()
	scene.set("_caught", true)
	_send(scene, _tab_event())
	assert_bool(_panel_of(scene).is_open()).is_false()


func test_panel_cannot_open_when_door_closed() -> void:
	var scene: Control = await _spawn_manual()
	scene.set("_door_closed", true)
	_send(scene, _tab_event())
	assert_bool(_panel_of(scene).is_open()).is_false()


func test_toggle_press_ignored_when_caught_with_panel_open() -> void:
	var scene: Control = await _spawn_manual()
	var panel: Day1QuirkPanel = _open_panel(scene)
	scene.set("_caught", true)
	_send(scene, _tab_event())
	assert_bool(panel.is_open()).is_true()
	# The guard also blocks the 1-6 keys once caught.
	var settings: PS1Settings = _settings_of(scene)
	_send(scene, _action_event(SNAP_ACTION))
	assert_bool(settings.snap_enabled).is_true()


func test_chase_countdown_frozen_while_panel_open() -> void:
	var scene: Control = await _spawn_manual()
	_place_player(scene, CLUE_X)  # inside the Crew Room, so only the 2 s countdown can start it
	GameState.mark_clue_found()
	scene.call("notify_note_closed")
	_run_process(scene, 2)  # 0.5 s of the 2 s countdown
	assert_bool(_chase_latched(scene)).is_false()
	var panel: Day1QuirkPanel = _open_panel(scene)
	_run_process(scene, 20)  # 5 s while open
	assert_bool(_chase_latched(scene)).is_false()
	_send(scene, _tab_event())
	assert_bool(panel.is_open()).is_false()
	_run_process(scene, 5)  # 1.25 s of the remaining 1.5 s
	assert_bool(_chase_latched(scene)).is_false()
	_run_process(scene, 1)  # 1.5 s: the countdown reaches 2.0 s
	assert_bool(_chase_latched(scene)).is_true()


## Drive the scene's own _process in exactly representable 0.25 s steps.
func _run_process(scene: Control, steps: int) -> void:
	for i: int in range(steps):
		scene.call("_process", STEP_EXACT_S)


func test_toggle_marks_input_handled() -> void:
	var scene: Control = await _spawn_manual()
	_send(scene, _tab_event())
	assert_bool(scene.get_viewport().is_input_handled()).is_true()


func test_panel_keeps_processing_while_player_disabled() -> void:
	var scene: Control = await _spawn_manual()
	var panel: Day1QuirkPanel = _open_panel(scene)
	var player: Player = _player_of(scene)
	assert_int(player.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	assert_bool(player.can_process()).is_false()
	assert_int(panel.process_mode).is_not_equal(Node.PROCESS_MODE_DISABLED)
	assert_bool(panel.can_process()).is_true()


func test_row_click_signal_routes_through_set_quirk() -> void:
	var scene: Control = await _spawn_manual()
	var panel: Day1QuirkPanel = _open_panel(scene)
	var settings: PS1Settings = _settings_of(scene)
	assert_bool(settings.fog_enabled).is_true()
	panel.quirk_row_pressed.emit(&"fog_enabled")
	assert_bool(settings.fog_enabled).is_false()
	assert_str(_row_state(panel, &"fog_enabled")).is_equal("OFF")
	var button: Button = (panel.get("_buttons") as Dictionary)[&"fog_enabled"] as Button
	button.pressed.emit()
	assert_bool(settings.fog_enabled).is_true()
	assert_str(_row_state(panel, &"fog_enabled")).is_equal("ON")


func test_panel_toggle_pauses_and_restores_process_modes() -> void:
	var scene: Control = await _spawn_manual()
	var player: Player = _player_of(scene)
	var stalker: Stalker = _stalker_of(scene)
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	stalker.process_mode = Node.PROCESS_MODE_INHERIT
	var panel: Day1QuirkPanel = _open_panel(scene)
	assert_int(player.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	assert_int(stalker.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	assert_bool(get_tree().paused).is_false()
	_send(scene, _tab_event())
	assert_bool(panel.is_open()).is_false()
	assert_int(player.process_mode).is_equal(Node.PROCESS_MODE_PAUSABLE)
	assert_int(stalker.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)


func test_hint_visible_after_scene_ready() -> void:
	var scene: Control = await _spawn_manual()
	var label: Label = _hint_label(scene)
	assert_bool(label.visible).is_true()
	assert_str(label.text).is_equal(Day1Hud.HINT_TEXT)
	assert_str(label.text).is_equal("Tab: PS1 settings")


func test_hint_stays_until_duration_then_hides() -> void:
	var scene: Control = await _spawn_manual()
	var hud: Day1Hud = _hud_of(scene)
	var label: Label = _hint_label(scene)
	# 0.25 s steps are exactly representable, so the sum reaches 5.0 without rounding drift.
	var steps: int = roundi(Day1Hud.HINT_DURATION_S / STEP_EXACT_S)
	for i: int in range(steps - 1):
		hud.advance_hint(STEP_EXACT_S)
	assert_bool(label.visible).is_true()
	hud.advance_hint(STEP_EXACT_S)
	assert_bool(label.visible).is_false()


func test_hint_hides_after_one_large_delta() -> void:
	var scene: Control = await _spawn_manual()
	_hud_of(scene).advance_hint(Day1Hud.HINT_DURATION_S + 1.0)
	assert_bool(_hint_label(scene).visible).is_false()


func test_hint_stays_hidden_after_expiry() -> void:
	var scene: Control = await _spawn_manual()
	var hud: Day1Hud = _hud_of(scene)
	hud.advance_hint(Day1Hud.HINT_DURATION_S)
	hud.advance_hint(1.0)
	assert_bool(_hint_label(scene).visible).is_false()


func test_opening_panel_hides_hint_immediately() -> void:
	var scene: Control = await _spawn_manual()
	assert_bool(_hint_label(scene).visible).is_true()
	scene.call("_toggle_quirk_panel")
	var panel: Variant = scene.get("_quirk_panel")
	assert_bool((panel as Day1QuirkPanel).is_open()).is_true()
	assert_bool(_hint_label(scene).visible).is_false()


func test_hint_does_not_return_after_panel_closes() -> void:
	var scene: Control = await _spawn_manual()
	scene.call("_toggle_quirk_panel")
	scene.call("_toggle_quirk_panel")
	_hud_of(scene).advance_hint(1.0)
	assert_bool(_hint_label(scene).visible).is_false()
