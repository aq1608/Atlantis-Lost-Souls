# Feature: prologue -- hull groan and corridor view during the flow (Task 5.3, Group F).
extends "res://tests/prologue_flow_base.gd"


# ==================================================================================================
# Hull groan and corridor view
# ==================================================================================================
func test_hull_groan_requested_once_at_the_start_of_the_sinking() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_begin(scene)
	_advance(scene, SinkingMath.SINK_START_S - STEP_S)
	var audio: PrologueAudio = _prologue_of(scene).audio()
	assert_int(audio.play_count(&"groan")).is_equal(0)
	_advance(scene, 2.0 * STEP_S)
	assert_int(audio.play_count(&"groan")).is_equal(1)
	_advance(scene, PrologueInfo.SINKING_S)
	assert_int(audio.play_count(&"groan")).is_equal(1)


func test_corridor_view_restored_after_finish_and_skip() -> void:
	var scene: Control = await _spawn_manual(false, true)
	var viewport: PS1Viewport = scene.get_node("PS1Viewport") as PS1Viewport
	var sub: SubViewport = viewport.content_root() as SubViewport
	assert_bool(viewport.visible).is_false()
	assert_int(sub.render_target_update_mode).is_equal(SubViewport.UPDATE_DISABLED)
	_begin_and_run_to(scene, PrologueInfo.TOTAL_S)
	assert_bool(viewport.visible).is_true()
	assert_int(sub.render_target_update_mode).is_not_equal(SubViewport.UPDATE_DISABLED)
	scene = await _respawn_fresh(scene, false)
	viewport = scene.get_node("PS1Viewport") as PS1Viewport
	sub = viewport.content_root() as SubViewport
	assert_bool(viewport.visible).is_false()
	_send(scene, _cancel_event())
	assert_bool(viewport.visible).is_true()
	assert_int(sub.render_target_update_mode).is_not_equal(SubViewport.UPDATE_DISABLED)
