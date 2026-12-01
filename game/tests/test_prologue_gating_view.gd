# Feature: prologue -- audio unlock, own world, fog globals and cleanup (Task 5.4, Group G).
extends "res://tests/prologue_flow_base.gd"

const DAY_FADE_S: float = PrologueInfo.SINKING_S + PrologueInfo.DAY_START_S + STEP_S

# ==================================================================================================
# Helpers
# ==================================================================================================


func _corridor_of(scene: Control) -> PS1Viewport:
	return scene.get_node("PS1Viewport") as PS1Viewport


func _shot_sub(scene: Control) -> SubViewport:
	var viewport: PS1Viewport = _prologue_of(scene).get("_viewport") as PS1Viewport
	return viewport.content_root() as SubViewport


func _fog_snapshot(scene: Control) -> Array:
	var settings: PS1Settings = scene.get("settings") as PS1Settings
	var values: Array = [settings.fog_color, settings.fog_near, settings.fog_far]
	for key: StringName in [&"snap_enabled", &"affine_enabled", &"fog_enabled"]:
		values.append(settings.get(key))
	for key: StringName in [&"post_enabled", &"quant_enabled", &"dither_enabled"]:
		values.append(settings.get(key))
	return values


# ==================================================================================================
# Corridor view
# ==================================================================================================


func test_corridor_shows_during_the_day_one_fade() -> void:
	var scene: Control = await _spawn_manual(false, true)
	var viewport: PS1Viewport = _corridor_of(scene)
	var sub: SubViewport = viewport.content_root() as SubViewport
	_begin_and_run_to(scene, PrologueInfo.SINKING_S + 1.0)
	assert_bool(viewport.visible).is_false()
	assert_int(sub.render_target_update_mode).is_equal(SubViewport.UPDATE_DISABLED)
	_advance(scene, DAY_FADE_S - PrologueInfo.SINKING_S - 1.0)
	assert_bool(_prologue_of(scene).is_open()).is_true()
	assert_bool(viewport.visible).is_true()
	assert_int(sub.render_target_update_mode).is_not_equal(SubViewport.UPDATE_DISABLED)


# ==================================================================================================
# Audio: the title click starts the prologue sounds; Day 1 audio starts at the corridor reveal
# ==================================================================================================


func test_audio_idle_before_the_title_click() -> void:
	var scene: Control = await _spawn_manual(true, true)
	assert_bool(AudioManager.is_running()).is_false()
	_prologue_of(scene).advance(5.0)
	_send(scene, _click(MOUSE_BUTTON_RIGHT))
	assert_bool(AudioManager.is_running()).is_false()


func test_title_click_starts_the_prologue_sounds_not_day1_audio() -> void:
	var scene: Control = await _spawn_manual(true, true)
	_begin(scene)
	assert_bool(AudioManager.is_running()).is_false()
	assert_bool(_prologue_of(scene).audio().is_playing(&"waves")).is_true()
	assert_int(_prologue_of(scene).stage()).is_equal(PrologueInfo.Stage.SINKING)


func test_esc_skip_at_the_title_starts_audio() -> void:
	var scene: Control = await _spawn_manual(true, true)
	_send(scene, _cancel_event())
	assert_bool(AudioManager.is_running()).is_true()


# ==================================================================================================
# Own world and fog
# ==================================================================================================


func test_prologue_viewport_has_its_own_world() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_begin(scene)
	var sub: SubViewport = _shot_sub(scene)
	var corridor: SubViewport = _corridor_of(scene).content_root() as SubViewport
	assert_bool(sub.own_world_3d).is_true()
	assert_bool(sub != corridor).is_true()
	assert_bool(corridor.own_world_3d).is_false()


func test_underwater_fog_applied_then_restored() -> void:
	var scene: Control = await _spawn_manual(false, true)
	var settings: PS1Settings = scene.get("settings") as PS1Settings
	var game_fog: Color = settings.fog_color
	var shot_settings: PS1Settings = _prologue_of(scene).get("_settings") as PS1Settings
	_begin_and_run_to(scene, 2.0)
	# The GPU globals are not readable outside the editor: what is applied is the duplicate.
	assert_that(shot_settings.fog_color).is_equal(Prologue.FOG_COLOR)
	assert_float(shot_settings.fog_near).is_equal(DeckMath.fog_near(2.0))
	assert_float(shot_settings.fog_far).is_equal(DeckMath.fog_far(2.0))
	assert_bool(shot_settings != settings).is_true()
	assert_that(settings.fog_color).is_equal(game_fog)
	assert_bool(_prologue_of(scene).get("_revealed") as bool).is_false()
	_advance(scene, 5.0)  # 7.0 s: the exterior shot is on screen
	assert_float(shot_settings.fog_near).is_equal(SinkingMath.fog_near(7.0))
	assert_float(shot_settings.fog_far).is_equal(SinkingMath.fog_far(7.0))
	_advance(scene, DAY_FADE_S - 7.0)
	assert_bool(_prologue_of(scene).is_open()).is_true()
	assert_bool(_prologue_of(scene).get("_revealed") as bool).is_true()
	assert_that(settings.fog_color).is_equal(game_fog)


# ==================================================================================================
# Cleanup and quirk state
# ==================================================================================================


func test_prologue_nodes_freed_after_finish() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_begin(scene)
	var viewport: Variant = _prologue_of(scene).get("_viewport")
	var shot: Variant = _prologue_of(scene).get("_exterior")
	assert_bool(is_instance_valid(viewport)).is_true()
	assert_bool(is_instance_valid(shot)).is_true()
	_advance(scene, PrologueInfo.SINKING_S)  # the text stage frees the shots
	await get_tree().process_frame
	assert_bool(is_instance_valid(viewport)).is_false()
	assert_bool(is_instance_valid(shot)).is_false()
	assert_object(_prologue_of(scene).get("_viewport")).is_null()
	_advance(scene, PrologueInfo.TEXT_S)
	assert_bool(_prologue_of(scene).is_open()).is_false()
	assert_object(_prologue_of(scene).exterior_shot()).is_null()
	assert_object(_prologue_of(scene).deck_shot()).is_null()


func test_quirk_state_unchanged_by_the_prologue() -> void:
	var scene: Control = await _spawn_manual(false, true)
	var before: Array = _fog_snapshot(scene)
	_begin_and_run_to(scene, DAY_FADE_S)
	assert_array(_fog_snapshot(scene)).is_equal(before)
	_advance(scene, PrologueInfo.TOTAL_S)
	assert_bool(_prologue_of(scene).is_open()).is_false()
	assert_array(_fog_snapshot(scene)).is_equal(before)
	scene = await _respawn_fresh(scene, false)
	before = _fog_snapshot(scene)
	_send(scene, _cancel_event())
	assert_array(_fog_snapshot(scene)).is_equal(before)
