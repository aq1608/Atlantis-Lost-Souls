# Feature: prologue -- Day 1 scene flow tests (Task 5.3, Group F).
extends "res://tests/prologue_flow_base.gd"

# ==================================================================================================
# Stage order and opening


func test_prologue_opens_at_the_title() -> void:
	var scene: Control = await _spawn_manual(true, true)
	var prologue: Prologue = _prologue_of(scene)
	assert_bool(prologue.is_open()).is_true()
	assert_int(prologue.stage()).is_equal(PrologueInfo.Stage.TITLE)
	assert_bool(_card_of(scene).is_open()).is_false()
	assert_bool(_hint_label(scene).visible).is_false()
	prologue.advance(5.0)  # the title waits for the click
	assert_int(prologue.stage()).is_equal(PrologueInfo.Stage.TITLE)
	assert_float(prologue.elapsed()).is_equal(0.0)


func test_stage_order_is_title_sinking_text_card() -> void:
	var scene: Control = await _spawn_manual(true, true)
	var stages: Array[int] = _record_stages(scene)
	assert_int(_prologue_of(scene).stage()).is_equal(PrologueInfo.Stage.TITLE)
	_begin(scene)
	assert_int(_prologue_of(scene).stage()).is_equal(PrologueInfo.Stage.SINKING)
	_advance(scene, PrologueInfo.SINKING_S - STEP_S)
	assert_bool(_card_of(scene).is_open()).is_false()
	_advance(scene, STEP_S)
	assert_int(_prologue_of(scene).stage()).is_equal(PrologueInfo.Stage.TEXT)
	assert_bool(_card_of(scene).is_open()).is_false()
	_advance(scene, PrologueInfo.TEXT_S)
	assert_array(stages).is_equal(
		[PrologueInfo.Stage.SINKING, PrologueInfo.Stage.TEXT, PrologueInfo.Stage.DONE]
	)
	assert_bool(_card_of(scene).is_open()).is_true()


func test_natural_end_opens_the_card() -> void:
	var scene: Control = await _spawn_manual(true, true)
	var finished: Array[int] = _count_finished(scene)
	_begin_and_run_to(scene, PrologueInfo.TOTAL_S)
	_assert_skipped_to_card(scene)
	assert_int(finished[0]).is_equal(1)
	assert_bool(_captured(scene)).is_false()


# ==================================================================================================
# Title click and skips
# ==================================================================================================


func test_title_click_begins_and_does_not_skip() -> void:
	var scene: Control = await _spawn_manual(true, true)
	var finished: Array[int] = _count_finished(scene)
	assert_bool(AudioManager.is_running()).is_false()
	_begin(scene)
	assert_int(_prologue_of(scene).stage()).is_equal(PrologueInfo.Stage.SINKING)
	assert_bool(_prologue_of(scene).is_open()).is_true()
	assert_bool(_card_of(scene).is_open()).is_false()
	assert_int(finished[0]).is_equal(0)
	# The title click starts the prologue sounds only; Day 1 audio waits for the corridor reveal.
	assert_bool(AudioManager.is_running()).is_false()
	assert_bool(scene.get_viewport().is_input_handled()).is_true()
	assert_bool(_captured(scene)).is_false()


func test_esc_at_the_title_skips_to_the_card() -> void:
	var scene: Control = await _spawn_manual(true, true)
	_send(scene, _cancel_event())
	_assert_skipped_to_card(scene)
	assert_bool(AudioManager.is_running()).is_true()


func test_click_during_the_sinking_shot_skips() -> void:
	var scene: Control = await _spawn_manual(true, true)
	_begin_and_run_to(scene, 2.0)
	_send(scene, _click())
	_assert_skipped_to_card(scene)


func test_click_during_the_text_skips() -> void:
	var scene: Control = await _spawn_manual(true, true)
	_begin_and_run_to(scene, PrologueInfo.SINKING_S + 3.0)
	assert_int(_prologue_of(scene).stage()).is_equal(PrologueInfo.Stage.TEXT)
	_send(scene, _click())
	_assert_skipped_to_card(scene)


func test_click_during_the_day_one_fade_skips() -> void:
	var scene: Control = await _spawn_manual(true, true)
	_begin_and_run_to(scene, PrologueInfo.SINKING_S + PrologueInfo.DAY_START_S + STEP_S)
	assert_int(_prologue_of(scene).stage()).is_equal(PrologueInfo.Stage.TEXT)
	_send(scene, _click())
	_assert_skipped_to_card(scene)


func test_esc_skips_from_sinking_and_text() -> void:
	var scene: Control = await _spawn_manual(true, true)
	_begin_and_run_to(scene, 2.0)
	_send(scene, _cancel_event())
	_assert_skipped_to_card(scene)
	scene = await _respawn_fresh(scene, true)
	_begin_and_run_to(scene, PrologueInfo.SINKING_S + 3.0)
	_send(scene, _cancel_event())
	_assert_skipped_to_card(scene)


func test_second_skip_is_harmless() -> void:
	var scene: Control = await _spawn_manual(true, true)
	var finished: Array[int] = _count_finished(scene)
	_begin_and_run_to(scene, 2.0)
	_send(scene, _click())
	_send(scene, _cancel_event())
	_assert_skipped_to_card(scene)
	assert_int(finished[0]).is_equal(1)
	_prologue_of(scene).skip()
	assert_int(finished[0]).is_equal(1)


# ==================================================================================================
# Card guard
# ==================================================================================================


func test_click_inside_the_card_guard_does_not_close_the_card() -> void:
	var scene: Control = await _spawn_manual(true, true)
	_send(scene, _cancel_event())
	assert_bool(_card_of(scene).is_open()).is_true()
	_send(scene, _click())
	assert_bool(_card_of(scene).is_open()).is_true()
	assert_bool(scene.get_viewport().is_input_handled()).is_true()
	assert_bool(_captured(scene)).is_false()


func test_click_after_the_card_guard_closes_card_and_captures() -> void:
	var scene: Control = await _spawn_manual(true, true)
	_send(scene, _cancel_event())
	_pass_guard(scene)
	_send(scene, _click())
	assert_bool(_card_of(scene).is_open()).is_false()
	assert_bool(_captured(scene)).is_true()


func test_hint_waits_for_the_card() -> void:
	var scene: Control = await _spawn_manual(true, true)
	assert_bool(_hint_label(scene).visible).is_false()
	_begin_and_run_to(scene, PrologueInfo.SINKING_S + 3.0)
	assert_bool(_hint_label(scene).visible).is_false()
	_send(scene, _click())
	assert_bool(_hint_label(scene).visible).is_false()
	_pass_guard(scene)
	_send(scene, _click())
	# With the prologue played, the DAY line comes first and the Tab hint waits for it.
	var hud: Day1Hud = _hud_of(scene)
	assert_bool(_card_of(scene).is_open()).is_false()
	assert_bool(hud.is_day_line_visible()).is_true()
	assert_bool(_hint_label(scene).visible).is_false()
	hud.advance_hint(PrologueInfo.DAY_LINE_DURATION_S)
	assert_bool(hud.is_day_line_visible()).is_false()
	assert_bool(_hint_label(scene).visible).is_true()


# ==================================================================================================
# Once per session
# ==================================================================================================


func test_prologue_plays_once_per_session() -> void:
	var scene: Control = await _spawn_manual(true, true)
	_send(scene, _cancel_event())
	var second: Control = await _restart_scene(scene, true, true)
	assert_bool(_prologue_of(second).is_open()).is_false()
	assert_int(_prologue_of(second).stage()).is_equal(PrologueInfo.Stage.DONE)
	assert_bool(_card_of(second).is_open()).is_true()


func test_no_prologue_after_a_catch_restart() -> void:
	var scene: Control = await _spawn_manual(true, true)
	_send(scene, _cancel_event())
	_pass_guard(scene)
	_send(scene, _click())
	var restarts: Array[int] = _count_signal(Signal(scene, "restart_requested"))
	scene.call("_request_restart")  # auto_restart is off: signal only, no reload
	assert_int(restarts[0]).is_equal(1)
	var fresh: Control = await _restart_scene(scene, true, true)
	assert_bool(_prologue_of(fresh).is_open()).is_false()
	assert_bool(_card_of(fresh).is_open()).is_false()
	assert_bool(_hint_label(fresh).visible).is_true()
	assert_bool(_captured(fresh)).is_false()


func test_seam_off_gives_the_old_start() -> void:
	var scene: Control = await _spawn_manual(true, false)
	assert_bool(_prologue_of(scene).is_open()).is_false()
	assert_bool(_card_of(scene).is_open()).is_true()
	assert_bool(AudioManager.is_running()).is_true()


func test_reset_prologue_seen_shows_it_again() -> void:
	var scene: Control = await _spawn_manual(true, true)
	_send(scene, _cancel_event())
	scene = await _restart_scene(scene, true, true)
	assert_bool(_prologue_of(scene).is_open()).is_false()
	scene = await _respawn_fresh(scene, true)
	assert_bool(_prologue_of(scene).is_open()).is_true()
	assert_int(_prologue_of(scene).stage()).is_equal(PrologueInfo.Stage.TITLE)
