# Feature: prologue-sound -- the fade to black before the text (Task 15.10, Group O).
extends "res://tests/prologue_flow_base.gd"

const SEA_UNIFORMS: Array[String] = ["wave_amp", "crest", "cap_threshold"]


func _fade_alpha_of(scene: Control) -> float:
	return _prologue_of(scene).fade_black().color.a


# Validates: Requirements 27.1, 27.3, 27.4
func test_screen_fades_between_18_and_19_5() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_begin_and_run_to(scene, PrologueInfo.FADE_START_S)
	var prologue: Prologue = _prologue_of(scene)
	assert_float(_fade_alpha_of(scene)).is_equal(0.0)
	assert_bool(prologue.shot_visible()).is_true()
	assert_float(prologue.fade_black().color.r).is_equal(0.0)
	assert_int(prologue.fade_black().mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
	_advance(scene, 0.75)  # 18.75 s: half way
	assert_float(_fade_alpha_of(scene)).is_equal_approx(0.5, 1e-6)
	assert_bool(prologue.shot_visible()).is_true()
	_advance(scene, 0.75 - STEP_S)  # 19.25 s
	var before: float = _fade_alpha_of(scene)
	_advance(scene, STEP_S)
	assert_float(_fade_alpha_of(scene)).is_greater(before)
	assert_int(prologue.stage()).is_equal(PrologueInfo.Stage.SINKING)


# Validates: Requirements 27.2, 27.5
func test_black_screen_and_no_underwater_frame_from_19_5() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_begin_and_run_to(scene, PrologueInfo.FADE_END_S)
	var prologue: Prologue = _prologue_of(scene)
	assert_float(_fade_alpha_of(scene)).is_equal(1.0)
	assert_bool(prologue.shot_visible()).is_false()
	var shot: SinkingShot = prologue.exterior_shot()
	var pose: Transform3D = shot.camera().transform
	var uniforms: Array = []
	for name: String in SEA_UNIFORMS:
		uniforms.append(shot.sea_material().get_shader_parameter(name))
	_advance(scene, 0.5 - STEP_S)  # 19.75 s, still the sinking stage
	assert_int(prologue.stage()).is_equal(PrologueInfo.Stage.SINKING)
	assert_bool(prologue.shot_visible()).is_false()
	assert_float(_fade_alpha_of(scene)).is_equal(1.0)
	assert_bool(shot.camera().transform.is_equal_approx(pose)).is_true()
	for i: int in range(SEA_UNIFORMS.size()):
		var value: Variant = shot.sea_material().get_shader_parameter(SEA_UNIFORMS[i])
		assert_float(value as float).is_equal(uniforms[i] as float)


# Validates: Requirements 27.6, 28.2
func test_skip_during_the_fade_frees_everything() -> void:
	var scene: Control = await _spawn_manual(true, true)
	_begin_and_run_to(scene, 18.75)
	var prologue: Prologue = _prologue_of(scene)
	assert_object(prologue.fade_black()).is_not_null()
	_send(scene, _cancel_event())
	_assert_skipped_to_card(scene)
	assert_object(prologue.fade_black()).is_null()
	assert_object(prologue.exterior_shot()).is_null()
	assert_bool(prologue.shot_visible()).is_false()
	scene = await _respawn_fresh(scene, true)  # the same after the viewport is hidden
	_begin_and_run_to(scene, 19.75)
	prologue = _prologue_of(scene)
	assert_bool(prologue.shot_visible()).is_false()
	_send(scene, _cancel_event())
	_assert_skipped_to_card(scene)
	assert_object(prologue.fade_black()).is_null()
	assert_object(prologue.exterior_shot()).is_null()


# Validates: Requirements 27.7, 27.8
func test_text_starts_at_20_seconds_after_the_black_screen() -> void:
	var scene: Control = await _spawn_manual(false, true)
	var stages: Array[int] = _record_stages(scene)
	_begin_and_run_to(scene, PrologueInfo.SINKING_S - STEP_S)
	var prologue: Prologue = _prologue_of(scene)
	assert_int(prologue.stage()).is_equal(PrologueInfo.Stage.SINKING)
	assert_float(_fade_alpha_of(scene)).is_equal(1.0)
	_advance(scene, STEP_S)
	assert_int(prologue.stage()).is_equal(PrologueInfo.Stage.TEXT)
	assert_object(prologue.fade_black()).is_null()
	assert_array(stages).contains([PrologueInfo.Stage.TEXT])
	for t: float in [19.0, 19.5, 20.0]:
		var drone: float = PrologueSound.levels(t)[PrologueSound.CUE_DRONE] as float
		assert_float(drone).is_greater(0.0)
