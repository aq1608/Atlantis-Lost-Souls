# Feature: prologue -- input and process gating while the prologue runs (Task 5.4, Group G).
# The hull-groan test of Group G lives in test_prologue_flow_view.gd and is not repeated here.
extends "res://tests/prologue_flow_base.gd"

const LOOK_RELATIVE: Vector2 = Vector2(80.0, 60.0)
const FROZEN_S: float = 10.0

# ==================================================================================================
# Helpers
# ==================================================================================================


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


func _panel_of(scene: Control) -> Day1QuirkPanel:
	return scene.get("_quirk_panel") as Day1QuirkPanel


## Run check at the title and then at four stages of the shot, text and DAY 1 fade.
## The check gets the stage id the prologue is in.
func _at_every_stage(scene: Control, check: Callable) -> void:
	var prologue: Prologue = _prologue_of(scene)
	check.call(prologue.stage())
	_begin(scene)
	var targets: Array[float] = [
		0.0,
		2.0,
		PrologueInfo.SINKING_S + 3.0,
		PrologueInfo.SINKING_S + PrologueInfo.DAY_START_S + STEP_S,
	]
	for target: float in targets:
		_advance(scene, target - prologue.elapsed())
		assert_bool(prologue.is_open()).is_true()
		check.call(prologue.stage())


func _quirk_values(scene: Control) -> Array[bool]:
	var settings: PS1Settings = scene.get("settings") as PS1Settings
	var values: Array[bool] = []
	for key: StringName in _quirk_keys():
		values.append(settings.get(key) as bool)
	return values


func _quirk_keys() -> Array[StringName]:
	var keys: Array[StringName] = []
	var map: Dictionary = (load(SCENE_SCRIPT_PATH) as GDScript).get_script_constant_map()
	for key: Variant in map["QUIRK_KEYS"] as Array:
		keys.append(key as StringName)
	return keys


func _handled(scene: Control) -> bool:
	return scene.get_viewport().is_input_handled()


# ==================================================================================================
# Process modes
# ==================================================================================================


func test_player_and_stalker_disabled_while_the_prologue_runs() -> void:
	var scene: Control = await _spawn_manual(false, true)
	var player: Player = _player_of(scene)
	var stalker: Stalker = _stalker_of(scene)
	_at_every_stage(
		scene,
		func(_stage: int) -> void:
			assert_int(player.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
			assert_int(stalker.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	)


func test_modes_restored_after_a_skip() -> void:
	var scene: Control = await _spawn_manual(false, false)
	var player: Player = _player_of(scene)
	var stalker: Stalker = _stalker_of(scene)
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	stalker.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	_prologue_of(scene).open()
	assert_int(player.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	assert_int(stalker.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	_send(scene, _cancel_event())
	assert_int(player.process_mode).is_equal(Node.PROCESS_MODE_ALWAYS)
	assert_int(stalker.process_mode).is_equal(Node.PROCESS_MODE_WHEN_PAUSED)


func test_modes_restored_after_a_natural_finish() -> void:
	var scene: Control = await _spawn_manual(false, false)
	var player: Player = _player_of(scene)
	var stalker: Stalker = _stalker_of(scene)
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	stalker.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	_prologue_of(scene).open()
	_begin_and_run_to(scene, PrologueInfo.TOTAL_S)
	assert_bool(_prologue_of(scene).is_open()).is_false()
	assert_int(player.process_mode).is_equal(Node.PROCESS_MODE_ALWAYS)
	assert_int(stalker.process_mode).is_equal(Node.PROCESS_MODE_WHEN_PAUSED)


# ==================================================================================================
# _process is frozen
# ==================================================================================================


func test_chase_door_and_interact_frozen() -> void:
	var scene: Control = await _spawn_manual(false, true)
	scene.call("notify_note_closed")  # arms the 2 s chase countdown at 0.0
	var steps: int = roundi(FROZEN_S / STEP_S)
	for i: int in range(steps):
		scene.call("_process", STEP_S)
	assert_float(scene.get("_first_close_elapsed") as float).is_equal(0.0)
	assert_bool(_chase_latched(scene)).is_false()
	assert_float(scene.get("_door_clock") as float).is_less(0.0)
	_begin(scene)
	for i: int in range(roundi(2.0 / STEP_S)):
		scene.call("_process", STEP_S)
	assert_float(scene.get("_first_close_elapsed") as float).is_equal(0.0)
	assert_bool(_chase_latched(scene)).is_false()
	assert_bool(_prologue_of(scene).is_open()).is_true()


func test_hint_timer_does_not_run_during_the_prologue() -> void:
	var scene: Control = await _spawn_manual(false, true)
	var hud: Day1Hud = _hud_of(scene)
	for i: int in range(roundi(FROZEN_S / STEP_S)):
		scene.call("_process", STEP_S)
	assert_bool(_hint_label(scene).visible).is_false()
	assert_float(hud.get("_hint_elapsed") as float).is_equal(0.0)
	assert_bool(hud.get("_hint_active") as bool).is_false()
	assert_bool(hud.is_day_line_visible()).is_false()
	assert_float(hud.get("_day_line_elapsed") as float).is_equal(0.0)
	_send(scene, _cancel_event())
	# The day line shows first; the Tab hint starts once it has run its course.
	assert_bool(hud.is_day_line_visible()).is_true()
	assert_bool(_hint_label(scene).visible).is_false()
	assert_float(hud.get("_hint_elapsed") as float).is_equal(0.0)
	hud.advance_hint(PrologueInfo.DAY_LINE_DURATION_S)
	assert_bool(hud.is_day_line_visible()).is_false()
	assert_bool(_hint_label(scene).visible).is_true()


# ==================================================================================================
# Keys and mouse
# ==================================================================================================


func test_tab_ignored() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_at_every_stage(
		scene,
		func(stage: int) -> void:
			# Check after each event: two toggles in a row would cancel each other out.
			_send(scene, _tab_event())
			assert_bool(_panel_of(scene).is_open()).is_false()
			_send(scene, _action_event(TOGGLE_ACTION))
			assert_bool(_panel_of(scene).is_open()).is_false()
			assert_int(_prologue_of(scene).stage()).is_equal(stage)
			assert_bool(_prologue_of(scene).is_open()).is_true()
			assert_bool(_captured(scene)).is_false()
	)


func test_quirk_panel_cannot_open() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_at_every_stage(
		scene,
		func(_stage: int) -> void:
			scene.call("_toggle_quirk_panel")
			assert_bool(_panel_of(scene).is_open()).is_false()
			assert_bool(_panel_of(scene).visible).is_false()
			assert_int(_player_of(scene).process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	)


func test_keys_1_to_6_ignored() -> void:
	var scene: Control = await _spawn_manual(false, true)
	var before: Array[bool] = _quirk_values(scene)
	_at_every_stage(
		scene,
		func(stage: int) -> void:
			for action: String in QUIRK_ACTION_NAMES:
				_send(scene, _action_event(action))
			assert_array(_quirk_values(scene)).is_equal(before)
			assert_int(_prologue_of(scene).stage()).is_equal(stage)
	)
	_send(scene, _cancel_event())
	_send(scene, _action_event(QUIRK_ACTION_NAMES[0]))  # proves the key works once it is over
	assert_bool(_quirk_values(scene)[0]).is_not_equal(before[0])


func test_mouse_look_ignored() -> void:
	var scene: Control = await _spawn_manual(false, true)
	var player: Player = _player_of(scene)
	var pivot: Node3D = player.get_node("PitchPivot") as Node3D
	var yaw: float = player.rotation.y
	var pitch: float = pivot.rotation.x
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_at_every_stage(
		scene,
		func(_stage: int) -> void:
			var motion: InputEventMouseMotion = InputEventMouseMotion.new()
			motion.relative = LOOK_RELATIVE
			_send(scene, motion)
			assert_float(player.rotation.y).is_equal(yaw)
			assert_float(pivot.rotation.x).is_equal(pitch)
	)


func test_esc_only_skips() -> void:
	var scene: Control = await _spawn_manual(false, true)
	scene.set("_capture_requested", true)  # a release request would flip this to false
	var finished: Array[int] = _count_finished(scene)
	_send(scene, _cancel_event())
	assert_int(finished[0]).is_equal(1)
	assert_bool(_prologue_of(scene).is_open()).is_false()
	assert_bool(_captured(scene)).is_true()
	scene.set("_capture_requested", false)
	scene = await _respawn_fresh(scene, false)
	_begin_and_run_to(scene, 2.0)
	_send(scene, _cancel_event())
	assert_bool(_prologue_of(scene).is_open()).is_false()
	assert_bool(_captured(scene)).is_false()


func test_other_events_ignored() -> void:
	var scene: Control = await _spawn_manual(false, true)
	var wheel: InputEventMouseButton = _click(MOUSE_BUTTON_WHEEL_UP)
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.relative = LOOK_RELATIVE
	var events: Array[InputEvent] = [motion, _click(MOUSE_BUTTON_RIGHT), wheel]
	var finished: Array[int] = _count_finished(scene)
	_at_every_stage(
		scene,
		func(stage: int) -> void:
			for event: InputEvent in events:
				_send(scene, event)
			assert_int(_prologue_of(scene).stage()).is_equal(stage)
			assert_bool(_prologue_of(scene).is_open()).is_true()
			assert_bool(_captured(scene)).is_false()
	)
	assert_int(finished[0]).is_equal(0)


# ==================================================================================================
# Mouse capture
# ==================================================================================================


func test_no_capture_request_during_the_prologue() -> void:
	var scene: Control = await _spawn_manual(true, true)
	assert_bool(_captured(scene)).is_false()
	_at_every_stage(scene, func(_stage: int) -> void: assert_bool(_captured(scene)).is_false())
	_send(scene, _click())  # a skip click
	assert_bool(_prologue_of(scene).is_open()).is_false()
	assert_bool(_captured(scene)).is_false()


func test_focus_in_does_not_capture() -> void:
	var scene: Control = await _spawn_manual(true, true)
	scene.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_bool(_captured(scene)).is_false()
	_begin(scene)
	scene.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_bool(_captured(scene)).is_false()
	_send(scene, _click())  # skip: the card is open now and still blocks the capture
	scene.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_bool(_card_of(scene).is_open()).is_true()
	assert_bool(_captured(scene)).is_false()


func test_no_capture_until_the_controls_card_click() -> void:
	var scene: Control = await _spawn_manual(true, true)
	_begin_and_run_to(scene, PrologueInfo.TOTAL_S)
	assert_bool(_card_of(scene).is_open()).is_true()
	assert_bool(_captured(scene)).is_false()
	_send(scene, _click())  # inside the guard: eaten
	assert_bool(_captured(scene)).is_false()
	_pass_guard(scene)
	_send(scene, _click(MOUSE_BUTTON_RIGHT))
	assert_bool(_captured(scene)).is_false()
	assert_bool(_card_of(scene).is_open()).is_true()
	_send(scene, _click())
	assert_bool(_card_of(scene).is_open()).is_false()
	assert_bool(_captured(scene)).is_true()


func test_card_rules_unchanged_after_the_prologue() -> void:
	var scene: Control = await _spawn_manual(true, true)
	_send(scene, _cancel_event())
	_pass_guard(scene)
	_send(scene, _tab_event())
	_send(scene, _action_event(QUIRK_ACTION_NAMES[0]))
	_send(scene, _cancel_event())
	assert_bool(_panel_of(scene).is_open()).is_false()
	assert_bool(_card_of(scene).is_open()).is_true()
	assert_bool(_captured(scene)).is_false()
	_send(scene, _click())
	assert_bool(_card_of(scene).is_open()).is_false()
	assert_bool(_captured(scene)).is_true()
	assert_bool(_handled(scene)).is_true()
