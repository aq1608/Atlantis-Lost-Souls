# Feature: prologue-sound -- the sound flow through the real Day1Scene (Task 9.4, Group E).
# The Day 1 audio starts at the corridor reveal; the prologue plays its own sounds until then.
extends "res://tests/prologue_flow_base.gd"

const REVEAL_S: float = PrologueInfo.SINKING_S + PrologueInfo.DAY_START_S
const MARKER_SPEED: float = 3.0


func _audio_of(scene: Control) -> PrologueAudio:
	return _prologue_of(scene).audio()


# ==================================================================================================
# Day 1 audio stays idle during the prologue
# ==================================================================================================
func test_day1_audio_stays_idle_through_title_shot_and_text() -> void:
	var scene: Control = await _spawn_manual(false, true)
	assert_bool(AudioManager.is_running()).is_false()
	assert_bool(_audio_of(scene).is_active()).is_false()
	_begin(scene)
	var steps: int = roundi((REVEAL_S - STEP_S) / STEP_S)
	for i: int in range(steps):
		_advance(scene, STEP_S)
		assert_bool(AudioManager.is_running()).is_false()
	assert_float(_prologue_of(scene).elapsed()).is_equal_approx(REVEAL_S - STEP_S, 0.001)


func test_title_click_starts_the_prologue_sounds_not_day1_audio() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_begin(scene)
	var audio: PrologueAudio = _audio_of(scene)
	assert_bool(audio.is_active()).is_true()
	assert_bool(audio.is_playing(&"waves")).is_true()
	assert_bool(audio.is_playing(&"rain")).is_true()
	assert_int(audio.play_count(&"horn")).is_equal(0)
	assert_bool(AudioManager.is_running()).is_false()


# ==================================================================================================
# The corridor reveal starts the Day 1 audio, exactly once
# ==================================================================================================
func test_day1_audio_starts_at_the_corridor_reveal() -> void:
	var scene: Control = await _spawn_manual(false, true)
	var viewport: PS1Viewport = scene.get_node("PS1Viewport") as PS1Viewport
	_begin_and_run_to(scene, REVEAL_S - STEP_S)
	assert_bool(AudioManager.is_running()).is_false()
	assert_bool(viewport.visible).is_false()
	_advance(scene, STEP_S)
	assert_bool(AudioManager.is_running()).is_true()
	assert_bool(viewport.visible).is_true()
	assert_bool(_prologue_of(scene).is_open()).is_true()
	# A second start would call reset() and clear this marker.
	AudioManager.set_stalker_speed(MARKER_SPEED)
	_advance(scene, PrologueInfo.TOTAL_S - REVEAL_S)
	assert_bool(_prologue_of(scene).is_open()).is_false()
	assert_float(AudioManager.get_stalker_speed()).is_equal(MARKER_SPEED)
	assert_bool(AudioManager.is_running()).is_true()


func test_day1_audio_runs_after_the_natural_end() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_begin_and_run_to(scene, PrologueInfo.TOTAL_S)
	assert_bool(_prologue_of(scene).is_open()).is_false()
	assert_bool(AudioManager.is_running()).is_true()
	assert_int(_audio_of(scene).playing_count()).is_equal(0)


# ==================================================================================================
# Skips stop every prologue player at once and start the Day 1 audio
# ==================================================================================================
func test_esc_at_the_title_starts_day1_audio_and_no_prologue_sound() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_send(scene, _cancel_event())
	assert_bool(_prologue_of(scene).is_open()).is_false()
	assert_bool(AudioManager.is_running()).is_true()
	assert_int(_audio_of(scene).playing_count()).is_equal(0)


func test_click_skip_in_the_shot_stops_every_prologue_player_and_starts_day1() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_begin_and_run_to(scene, 6.0)
	assert_int(_audio_of(scene).playing_count()).is_greater(0)
	assert_bool(AudioManager.is_running()).is_false()
	_send(scene, _click())
	assert_int(_audio_of(scene).playing_count()).is_equal(0)
	assert_bool(AudioManager.is_running()).is_true()


func test_esc_skip_in_the_shot_stops_every_prologue_player_and_starts_day1() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_begin_and_run_to(scene, 9.0)
	assert_bool(_audio_of(scene).is_playing(&"drone")).is_true()
	_send(scene, _cancel_event())
	assert_int(_audio_of(scene).playing_count()).is_equal(0)
	assert_bool(AudioManager.is_running()).is_true()


func test_esc_skip_in_the_text_stops_the_drone_and_starts_day1() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_begin_and_run_to(scene, 20.0)
	assert_bool(_audio_of(scene).is_playing(&"drone")).is_true()
	assert_bool(AudioManager.is_running()).is_false()
	_send(scene, _cancel_event())
	assert_bool(_audio_of(scene).is_playing(&"drone")).is_false()
	assert_int(_audio_of(scene).playing_count()).is_equal(0)
	assert_bool(AudioManager.is_running()).is_true()


func test_click_skip_in_the_text_stops_the_drone_and_starts_day1() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_begin_and_run_to(scene, 20.0)
	_send(scene, _click())
	assert_bool(_audio_of(scene).is_playing(&"drone")).is_false()
	assert_int(_audio_of(scene).playing_count()).is_equal(0)
	assert_bool(AudioManager.is_running()).is_true()


func test_prologue_stops_its_sounds_before_it_emits_finished() -> void:
	var packed: PackedScene = load("res://lost_souls/ui/prologue.tscn") as PackedScene
	var prologue: Prologue = auto_free(packed.instantiate()) as Prologue
	add_child(prologue)
	prologue.bind(PS1Settings.new())
	prologue.open()
	prologue.begin()
	prologue.advance(6.0)
	assert_int(prologue.audio().playing_count()).is_greater(0)
	var recorded: Array[int] = [-1]
	prologue.finished.connect(
		func(_skipped: bool) -> void: recorded[0] = prologue.audio().playing_count()
	)
	prologue.skip()
	assert_int(recorded[0]).is_equal(0)


# ==================================================================================================
# Cues and rain in the real flow
# ==================================================================================================
func test_groan_is_requested_once_by_the_prologue_audio() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_begin(scene)
	_advance(scene, SinkingMath.SINK_START_S - STEP_S)
	var audio: PrologueAudio = _audio_of(scene)
	assert_int(audio.play_count(&"groan")).is_equal(0)
	_advance(scene, STEP_S)
	assert_int(audio.play_count(&"groan")).is_equal(1)
	_advance(scene, PrologueInfo.TOTAL_S - SinkingMath.SINK_START_S)
	assert_int(AudioManager.play_count(&"hull_groan")).is_equal(0)


func test_horn_plays_at_0_3_seconds() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_begin(scene)
	var audio: PrologueAudio = _audio_of(scene)
	_advance(scene, 0.25)
	assert_int(audio.play_count(&"horn")).is_equal(0)
	_advance(scene, 0.05, 0.05)
	assert_int(audio.play_count(&"horn")).is_equal(1)


func test_thunder_plays_at_6_5_seconds() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_begin_and_run_to(scene, PrologueSound.THUNDER_START_S - STEP_S)
	var audio: PrologueAudio = _audio_of(scene)
	assert_int(audio.play_count(&"thunder")).is_equal(0)
	_advance(scene, STEP_S)
	assert_int(audio.play_count(&"thunder")).is_equal(1)
	assert_int(audio.play_count(&"groan")).is_equal(0)
	assert_int(audio.play_count(&"horn")).is_equal(1)


func test_rain_is_visible_in_the_shot_before_the_dive_and_gone_after() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_begin_and_run_to(scene, SinkingMath.UNDERWATER_S - STEP_S)
	var shot: SinkingShot = _prologue_of(scene).exterior_shot()
	assert_object(shot).is_not_null()
	assert_bool(shot.rain_layer().visible).is_true()
	assert_int(shot.triangle_total()).is_less_equal(SinkingMath.MAX_TRIANGLES)
	_advance(scene, 2.0 * STEP_S)
	assert_bool(shot.rain_layer().visible).is_false()
	assert_int(shot.triangle_total()).is_less_equal(SinkingMath.MAX_TRIANGLES)


# ==================================================================================================
# Other start paths
# ==================================================================================================
func test_catch_restart_without_prologue_starts_day1_audio_at_once() -> void:
	var scene: Control = await _spawn_manual(false, true)
	_begin_and_run_to(scene, PrologueInfo.TOTAL_S)
	AudioManager.reset()  # what a catch restart does before the new scene mounts
	assert_bool(AudioManager.is_running()).is_false()
	var second: Control = await _restart_scene(scene, false, true)
	assert_bool(_prologue_of(second).is_open()).is_false()
	assert_bool(AudioManager.is_running()).is_true()
	assert_bool(_audio_of(second).is_active()).is_false()


func test_seam_off_starts_day1_audio_at_once() -> void:
	var scene: Control = await _spawn_manual(false, false)
	assert_bool(AudioManager.is_running()).is_true()
	assert_bool(_audio_of(scene).is_active()).is_false()
	assert_int(_audio_of(scene).playing_count()).is_equal(0)


func test_began_is_not_connected_to_ensure_audio_started() -> void:
	var scene: Control = await _spawn_manual(false, true)
	for connection: Dictionary in _prologue_of(scene).began.get_connections():
		var target: Callable = connection["callable"] as Callable
		assert_str(String(target.get_method())).is_not_equal("_ensure_audio_started")
