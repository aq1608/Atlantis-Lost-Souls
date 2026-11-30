# Feature: prologue -- the optional Day 1 HUD line (Task 8.2, Group J).
# The scene's own _process is off (_spawn_manual), so the line is driven through advance_hint.
extends "res://tests/prologue_flow_base.gd"

const DAY_LINE_NODE: String = "DayLine"


func _day_label(scene: Control) -> Label:
	return _hud_of(scene).get_node(DAY_LINE_NODE) as Label


func _tab_event() -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = KEY_TAB
	event.pressed = true
	return event


## Skip the prologue, wait out the card guard and close the card with a click.
func _close_card_after_prologue(scene: Control) -> void:
	_send(scene, _cancel_event())
	_pass_guard(scene)
	_send(scene, _click())
	assert_bool(_card_of(scene).is_open()).is_false()


func _both_visible(scene: Control) -> bool:
	return _hud_of(scene).is_day_line_visible() and _hint_label(scene).visible


# ==================================================================================================
# Text and order
# ==================================================================================================


func test_day_line_text_equals_prologue_info() -> void:
	var scene: Control = await _spawn_manual(true, true)
	_close_card_after_prologue(scene)
	assert_str(_day_label(scene).text).is_equal(PrologueInfo.DAY_LINE_TEXT)
	assert_str(PrologueInfo.DAY_LINE_TEXT).is_equal("DAY 1 - 7 DAYS REMAIN")


func test_day_line_shows_only_after_the_card_closes() -> void:
	var scene: Control = await _spawn_manual(true, true)
	var hud: Day1Hud = _hud_of(scene)
	assert_bool(hud.is_day_line_visible()).is_false()  # title
	_begin_and_run_to(scene, PrologueInfo.SINKING_S + 3.0)
	assert_bool(hud.is_day_line_visible()).is_false()  # text stage
	_send(scene, _click())  # skip: the card opens
	assert_bool(_card_of(scene).is_open()).is_true()
	assert_bool(hud.is_day_line_visible()).is_false()
	_pass_guard(scene)
	assert_bool(hud.is_day_line_visible()).is_false()
	_send(scene, _click())
	assert_bool(hud.is_day_line_visible()).is_true()
	assert_bool(_hint_label(scene).visible).is_false()


func test_day_line_runs_four_seconds_of_delta_then_the_hint_starts() -> void:
	var scene: Control = await _spawn_manual(true, true)
	_close_card_after_prologue(scene)
	var hud: Day1Hud = _hud_of(scene)
	for i: int in range(15):  # 3.75 s
		hud.advance_hint(STEP_EXACT_S)
	assert_bool(hud.is_day_line_visible()).is_true()
	assert_bool(_hint_label(scene).visible).is_false()
	hud.advance_hint(STEP_EXACT_S)  # 4.0 s
	assert_bool(hud.is_day_line_visible()).is_false()
	assert_bool(_hint_label(scene).visible).is_true()


func test_day_line_never_shows_with_the_hint() -> void:
	var scene: Control = await _spawn_manual(true, true)
	assert_bool(_both_visible(scene)).is_false()
	_close_card_after_prologue(scene)
	for i: int in range(40):  # 10 s, through the day line, the hint and its end
		assert_bool(_both_visible(scene)).is_false()
		scene.call("_process", STEP_EXACT_S)
	assert_bool(_both_visible(scene)).is_false()
	assert_bool(_hud_of(scene).is_day_line_visible()).is_false()
	assert_bool(_hint_label(scene).visible).is_false()


func test_day_line_stays_apart_from_the_hint_while_the_panel_is_open() -> void:
	var scene: Control = await _spawn_manual(true, true)
	_close_card_after_prologue(scene)
	_send(scene, _tab_event())
	assert_bool((scene.get("_quirk_panel") as Day1QuirkPanel).is_open()).is_true()
	assert_bool(_hud_of(scene).is_day_line_visible()).is_true()
	assert_bool(_hint_label(scene).visible).is_false()


# ==================================================================================================
# When it does not show
# ==================================================================================================


func test_no_day_line_after_a_catch_restart() -> void:
	var scene: Control = await _spawn_manual(true, true)
	_close_card_after_prologue(scene)
	scene.call("_request_restart")  # auto_restart is off: signal only, no reload
	var fresh: Control = await _restart_scene(scene, true, true)
	assert_bool(_prologue_of(fresh).is_open()).is_false()
	assert_bool(_hud_of(fresh).is_day_line_visible()).is_false()
	assert_bool(_hint_label(fresh).visible).is_true()


func test_no_day_line_without_the_prologue() -> void:
	var scene: Control = await _spawn_manual(true, false)
	assert_bool(_hud_of(scene).is_day_line_visible()).is_false()
	_send(scene, _click())  # closes the card
	assert_bool(_card_of(scene).is_open()).is_false()
	assert_bool(_hud_of(scene).is_day_line_visible()).is_false()
	assert_bool(_hint_label(scene).visible).is_true()
	var no_card: Control = await _restart_scene(scene, false, false)
	assert_bool(_hud_of(no_card).is_day_line_visible()).is_false()
	assert_bool(_hint_label(no_card).visible).is_true()


func test_day_line_code_uses_no_tween() -> void:
	var file: FileAccess = FileAccess.open("res://lost_souls/ui/day1_hud.gd", FileAccess.READ)
	var source: String = file.get_as_text()
	var start: int = source.find("func show_day_line")
	assert_int(start).is_greater_equal(0)
	assert_bool(source.substr(start).contains("Tween")).is_false()
	assert_bool(source.substr(start).contains("create_timer")).is_false()
