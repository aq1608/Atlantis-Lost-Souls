# Feature: prologue-sound -- deck shot, hard cut and the 20 second flow (Task 14.13, Group J).
extends "res://tests/prologue_flow_base.gd"


func _cuts_of(scene: Control) -> Array[int]:
	var counter: Array[int] = [0]
	_prologue_of(scene).cut.connect(func() -> void: counter[0] += 1)
	return counter


func _settings_of(scene: Control) -> PS1Settings:
	return _prologue_of(scene).get("_settings") as PS1Settings


# Validates: Requirements 15.3, 16.1
func test_deck_shot_shows_from_0_to_6_and_the_exterior_from_6() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_begin(scene)
	var prologue: Prologue = _prologue_of(scene)
	assert_object(prologue.deck_shot()).is_not_null()
	assert_bool(prologue.exterior_shot().visible).is_false()
	_advance(scene, PrologueInfo.CUT_S - STEP_S)
	assert_object(prologue.deck_shot()).is_not_null()
	assert_bool(prologue.exterior_shot().visible).is_false()
	assert_bool(prologue.deck_shot().camera().current).is_true()
	_advance(scene, STEP_S)
	assert_object(prologue.deck_shot()).is_null()
	assert_bool(prologue.exterior_shot().visible).is_true()
	assert_bool(prologue.exterior_shot().camera().current).is_true()


# Validates: Requirements 15.4
func test_the_cut_happens_once() -> void:
	var scene: Control = await _spawn_manual(false, true)
	var cuts: Array[int] = _cuts_of(scene)
	_begin(scene)
	_advance(scene, PrologueInfo.CUT_S - STEP_S)
	assert_int(cuts[0]).is_equal(0)
	_advance(scene, STEP_S)
	assert_int(cuts[0]).is_equal(1)
	_advance(scene, PrologueInfo.TOTAL_S)
	assert_int(cuts[0]).is_equal(1)


# Validates: Requirements 15.4
func test_a_large_step_over_the_cut_cuts_once() -> void:
	var scene: Control = await _spawn_manual(false, true)
	var cuts: Array[int] = _cuts_of(scene)
	_begin(scene)
	_prologue_of(scene).advance(PrologueInfo.CUT_S + 3.0)
	assert_int(cuts[0]).is_equal(1)
	assert_object(_prologue_of(scene).deck_shot()).is_null()
	assert_bool(_prologue_of(scene).exterior_shot().visible).is_true()
	_prologue_of(scene).advance(1.0)
	assert_int(cuts[0]).is_equal(1)


# Validates: Requirements 15.5, 20.1
func test_text_starts_at_20_seconds() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_begin_and_run_to(scene, PrologueInfo.SINKING_S - STEP_S)
	var prologue: Prologue = _prologue_of(scene)
	assert_int(prologue.stage()).is_equal(PrologueInfo.Stage.SINKING)
	_advance(scene, STEP_S)
	assert_int(prologue.stage()).is_equal(PrologueInfo.Stage.TEXT)
	assert_float(PrologueInfo.SINKING_S).is_equal(20.0)


# Validates: Requirements 17.11
func test_rain_is_visible_before_16_5_and_gone_after() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_begin_and_run_to(scene, SinkingMath.UNDERWATER_S - STEP_S)
	var shot: SinkingShot = _prologue_of(scene).exterior_shot()
	assert_bool(shot.rain_layer().visible).is_true()
	_advance(scene, 2.0 * STEP_S)
	assert_bool(shot.rain_layer().visible).is_false()


# Validates: Requirements 17.14
func test_underwater_at_16_5() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_begin_and_run_to(scene, SinkingMath.UNDERWATER_S - STEP_S)
	var shot: SinkingShot = _prologue_of(scene).exterior_shot()
	assert_float(shot.camera().global_position.y).is_greater(SinkingMath.SURFACE_Y)
	_advance(scene, 2.0 * STEP_S)
	assert_float(shot.camera().global_position.y).is_less(SinkingMath.SURFACE_Y)


# Validates: Requirements 16.12
func test_skip_during_the_deck_shot_frees_both_shots() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_begin_and_run_to(scene, 2.0)
	var prologue: Prologue = _prologue_of(scene)
	var deck: DeckShot = prologue.deck_shot()
	var exterior: SinkingShot = prologue.exterior_shot()
	assert_object(deck).is_not_null()
	assert_object(exterior).is_not_null()
	_send(scene, _cancel_event())
	await get_tree().process_frame
	assert_bool(is_instance_valid(deck)).is_false()
	assert_bool(is_instance_valid(exterior)).is_false()
	assert_object(prologue.deck_shot()).is_null()
	assert_object(prologue.exterior_shot()).is_null()


# Validates: Requirements 18.1
func test_both_shots_are_within_800_triangles() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_begin(scene)
	var prologue: Prologue = _prologue_of(scene)
	assert_int(prologue.deck_shot().triangle_total()).is_less_equal(SinkingMath.MAX_TRIANGLES)
	assert_int(prologue.exterior_shot().triangle_total()).is_less_equal(SinkingMath.MAX_TRIANGLES)


# Validates: Requirements 16.13
func test_fog_follows_the_active_shot() -> void:
	var scene: Control = await _spawn_manual(false, true)
	var settings: PS1Settings = _settings_of(scene)
	_begin_and_run_to(scene, 3.0)
	assert_float(settings.fog_near).is_equal(DeckMath.fog_near(3.0))
	assert_float(settings.fog_far).is_equal(DeckMath.fog_far(3.0))
	_advance(scene, 4.0)
	assert_float(settings.fog_near).is_equal(SinkingMath.fog_near(7.0))
	assert_float(settings.fog_far).is_equal(SinkingMath.fog_far(7.0))
	_advance(scene, SinkingMath.STRIKE_S - 7.0)
	var flash: Color = Prologue.FOG_COLOR.lerp(
		Prologue.FLASH_FOG_COLOR, SinkingMath.lightning(SinkingMath.STRIKE_S)
	)
	assert_that(settings.fog_color).is_equal(flash)
	_advance(scene, 1.0)
	assert_that(settings.fog_color).is_equal(Prologue.FOG_COLOR)
