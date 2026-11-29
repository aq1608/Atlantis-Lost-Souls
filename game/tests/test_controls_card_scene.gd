# Feature: controls-help -- Day 1 scene tests for the Controls_Card (Task 3.3, Group C).
# The scene's own _process is off (_spawn_manual(true)), so every step is driven explicitly.
extends "res://tests/stalker_smoke_base.gd"

const HINT_NODE: String = "HintLine"
const TOGGLE_ACTION: String = "ps1_toggle_panel"
const QUIRK_ACTION_NAMES: Array[String] = [
	"ps1_toggle_snap",
	"ps1_toggle_affine",
	"ps1_toggle_fog",
	"ps1_toggle_post",
	"ps1_toggle_quant",
	"ps1_toggle_dither",
]
const SEEN_SCRIPT_PATH: String = "res://lost_souls/level/day1_scene.gd"


func before_test() -> void:
	super.before_test()
	_reset_seen()


func after_test() -> void:
	super.after_test()
	_reset_seen()
	Input.action_release(TOGGLE_ACTION)
	for action: String in QUIRK_ACTION_NAMES:
		Input.action_release(action)


func _reset_seen() -> void:
	(load(SEEN_SCRIPT_PATH) as GDScript).call("reset_controls_seen")


func _card_of(scene: Control) -> Day1ControlsCard:
	return scene.get("_controls_card") as Day1ControlsCard


func _panel_of(scene: Control) -> Day1QuirkPanel:
	return scene.get("_quirk_panel") as Day1QuirkPanel


func _hint_label(scene: Control) -> Label:
	return _hud_of(scene).get_node(HINT_NODE) as Label


func _captured(scene: Control) -> bool:
	return scene.call("is_mouse_capture_requested") as bool


func _settings_of(scene: Control) -> PS1Settings:
	return scene.get("settings") as PS1Settings


func _click(button: MouseButton = MOUSE_BUTTON_LEFT, pressed: bool = true) -> InputEventMouseButton:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	return event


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


func _send(scene: Control, event: InputEvent) -> void:
	scene.call("_input", event)


func _run_process(scene: Control, steps: int) -> void:
	for i: int in range(steps):
		scene.call("_process", STEP_EXACT_S)


func _quirk_values(scene: Control) -> Array[bool]:
	var settings: PS1Settings = _settings_of(scene)
	var values: Array[bool] = []
	for key: StringName in scene.get("QUIRK_KEYS") as Array[StringName]:
		values.append(settings.get(key) as bool)
	return values


func test_card_visible_on_start() -> void:
	var scene: Control = await _spawn_manual(true)
	var card: Day1ControlsCard = _card_of(scene)
	assert_object(card).is_not_null()
	assert_bool(card.is_open()).is_true()
	assert_bool(card.visible).is_true()


func test_card_not_opened_when_the_seam_is_off() -> void:
	var scene: Control = await _spawn_manual(false)
	assert_bool(_card_of(scene).is_open()).is_false()
	assert_bool(_hint_label(scene).visible).is_true()


func test_player_and_stalker_disabled_while_card_open() -> void:
	var scene: Control = await _spawn_manual(true)
	assert_int(_player_of(scene).process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	assert_int(_stalker_of(scene).process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	assert_bool(_player_of(scene).can_process()).is_false()
	assert_bool(_stalker_of(scene).can_process()).is_false()


func test_first_left_click_closes_card_and_restores_modes() -> void:
	var scene: Control = await _spawn_manual(true)
	var card: Day1ControlsCard = _card_of(scene)
	var player: Player = _player_of(scene)
	var stalker: Stalker = _stalker_of(scene)
	_send(scene, _click())
	assert_bool(card.is_open()).is_false()
	assert_int(player.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)
	assert_int(stalker.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)
	# Non-default prior modes come back exactly.
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	stalker.process_mode = Node.PROCESS_MODE_ALWAYS
	card.open()
	assert_int(player.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	_send(scene, _click())
	assert_int(player.process_mode).is_equal(Node.PROCESS_MODE_PAUSABLE)
	assert_int(stalker.process_mode).is_equal(Node.PROCESS_MODE_ALWAYS)


func test_first_click_requests_mouse_capture_and_is_handled() -> void:
	var scene: Control = await _spawn_manual(true)
	assert_bool(_captured(scene)).is_false()
	_send(scene, _click())
	assert_bool(_captured(scene)).is_true()
	assert_bool(scene.get_viewport().is_input_handled()).is_true()


func test_ready_makes_no_capture_request() -> void:
	var scene: Control = await _spawn_manual(true)
	assert_bool(_captured(scene)).is_false()
	scene = await _restart_scene(scene, false)
	assert_bool(_captured(scene)).is_false()


func test_other_events_do_not_close_the_card() -> void:
	var scene: Control = await _spawn_manual(true)
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.relative = Vector2(40.0, 20.0)
	var events: Array[InputEvent] = [
		motion,
		_click(MOUSE_BUTTON_RIGHT),
		_click(MOUSE_BUTTON_WHEEL_UP),
		_click(MOUSE_BUTTON_LEFT, false),
		_action_event("ui_cancel"),
	]
	for event: InputEvent in events:
		_send(scene, event)
		assert_bool(_card_of(scene).is_open()).is_true()
		assert_bool(_captured(scene)).is_false()


func test_tab_ignored_while_card_open() -> void:
	var scene: Control = await _spawn_manual(true)
	_send(scene, _tab_event())
	assert_bool(_panel_of(scene).is_open()).is_false()
	scene.call("_toggle_quirk_panel")
	assert_bool(_panel_of(scene).is_open()).is_false()
	assert_bool(_card_of(scene).is_open()).is_true()


func test_keys_1_to_6_ignored_while_card_open() -> void:
	var scene: Control = await _spawn_manual(true)
	var before: Array[bool] = _quirk_values(scene)
	for action: String in QUIRK_ACTION_NAMES:
		_send(scene, _action_event(action))
		assert_array(_quirk_values(scene)).is_equal(before)
	assert_bool(_card_of(scene).is_open()).is_true()


func test_chase_countdown_frozen_while_card_open() -> void:
	var scene: Control = await _spawn_manual(true)
	_place_player(scene, CLUE_X)  # inside the Crew Room: only the 2 s countdown can start it
	GameState.mark_clue_found()
	scene.call("notify_note_closed")
	_run_process(scene, 20)  # 5 s while the card is open
	assert_bool(_chase_latched(scene)).is_false()
	assert_float(scene.get("_first_close_elapsed") as float).is_equal(0.0)
	_send(scene, _click())
	_run_process(scene, 7)  # 1.75 s of the 2 s countdown
	assert_bool(_chase_latched(scene)).is_false()
	_run_process(scene, 1)
	assert_bool(_chase_latched(scene)).is_true()


func test_hint_does_not_run_while_card_open() -> void:
	var scene: Control = await _spawn_manual(true)
	assert_bool(_hint_label(scene).visible).is_false()
	_run_process(scene, 40)  # 10 s
	assert_bool(_hint_label(scene).visible).is_false()
	assert_bool(_card_of(scene).is_open()).is_true()


func test_hint_starts_after_close_and_runs_the_full_duration() -> void:
	var scene: Control = await _spawn_manual(true)
	_send(scene, _click())
	assert_bool(_hint_label(scene).visible).is_true()
	_run_process(scene, 19)  # 4.75 s
	assert_bool(_hint_label(scene).visible).is_true()
	_run_process(scene, 1)  # 5.0 s
	assert_bool(_hint_label(scene).visible).is_false()


func test_click_does_not_interact_or_touch_the_panel() -> void:
	var scene: Control = await _spawn_manual(true)
	_stand_at_clue(scene, scene.get("_clue") as Node3D)
	var before: Array[bool] = _quirk_values(scene)
	_send(scene, _click())
	_run_process(scene, 1)
	assert_bool(GameState.clue_found).is_false()
	assert_bool(_hud_of(scene).is_clue_open()).is_false()
	assert_bool(_panel_of(scene).is_open()).is_false()
	assert_array(_quirk_values(scene)).is_equal(before)


func test_focus_in_does_not_capture_while_card_open() -> void:
	var scene: Control = await _spawn_manual(true)
	scene.call("_notification", NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_bool(_captured(scene)).is_false()
	assert_bool(_card_of(scene).is_open()).is_true()


func test_no_card_after_a_catch_restart() -> void:
	var scene: Control = await _spawn_manual(true)
	_send(scene, _click())
	var restarts: Array[int] = _count_signal(Signal(scene, "restart_requested"))
	scene.call("_request_restart")  # auto_restart is off: signal only, no reload
	assert_int(restarts[0]).is_equal(1)
	var fresh: Control = await _restart_scene(scene, true)
	assert_bool(_card_of(fresh).is_open()).is_false()
	assert_bool(_hint_label(fresh).visible).is_true()
	assert_bool(_captured(fresh)).is_false()


func test_reset_controls_seen_shows_the_card_again() -> void:
	var scene: Control = await _spawn_manual(true)
	_send(scene, _click())
	scene = await _restart_scene(scene, true)
	assert_bool(_card_of(scene).is_open()).is_false()
	_reset_seen()
	scene = await _restart_scene(scene, true)
	assert_bool(_card_of(scene).is_open()).is_true()
