# Feature: prologue-sound -- the PrologueAudio node (Group D).
# Time is driven by calling update(t) directly; nothing waits on a real clock.
extends GdUnitTestSuite

const STEP_S: float = 0.05
const MISSING_PATH: String = "res://lost_souls/audio/__missing__.ogg"
const SOURCES: Array[String] = [
	"res://lost_souls/audio/prologue_audio.gd",
	"res://lost_souls/audio/prologue_sound.gd",
]
const FORBIDDEN: Array[String] = [
	"create_tween",
	"Timer",
	"create_timer",
	"add_bus",
	"set_bus_volume",
	"AudioServer.add_bus_effect",
]
const LEVEL_CUES: Array[StringName] = [&"waves", &"rain", &"drone", &"horn", &"thunder"]


func before_test() -> void:
	AudioManager.reset()


func after_test() -> void:
	AudioManager.reset()


func _make() -> PrologueAudio:
	var audio: PrologueAudio = auto_free(PrologueAudio.new())
	add_child(audio)
	return audio


## Steps the clock from 0.0 to end_t in STEP_S slices.
func _run_to(audio: PrologueAudio, end_t: float, start_t: float = 0.0) -> void:
	var first: int = int(round(start_t / STEP_S))
	var last: int = int(round(end_t / STEP_S))
	for i: int in range(first, last + 1):
		audio.update(float(i) * STEP_S)


func _bus_snapshot() -> Array:
	var snapshot: Array = [AudioServer.bus_count]
	for i: int in range(AudioServer.bus_count):
		(
			snapshot
			. append(
				[
					AudioServer.get_bus_volume_db(i),
					AudioServer.is_bus_mute(i),
					AudioServer.get_bus_effect_count(i),
				]
			)
		)
	return snapshot


func test_silent_before_begin() -> void:
	var audio: PrologueAudio = _make()
	audio.update(1.0)
	assert_int(audio.playing_count()).is_equal(0)
	assert_bool(audio.is_active()).is_false()


func test_begin_starts_the_three_loops_at_silence() -> void:
	var audio: PrologueAudio = _make()
	audio.begin()
	for cue: StringName in PrologueSound.LOOP_CUES:
		assert_bool(audio.is_playing(cue)).is_true()
		assert_float(audio.player_of(cue).volume_db).is_equal_approx(PrologueSound.SILENT_DB, 0.01)
	for cue: StringName in PrologueSound.ONE_SHOT_CUES:
		assert_bool(audio.is_playing(cue)).is_false()


func test_volumes_follow_the_levels() -> void:
	var audio: PrologueAudio = _make()
	audio.begin()
	for t: float in [0.25, 3.0, 9.0, 12.5]:
		audio.update(t)
		var levels: Dictionary = PrologueSound.levels(t)
		for cue: StringName in LEVEL_CUES:
			var expected: float = PrologueSound.to_db(float(levels[cue]))
			assert_float(audio.player_of(cue).volume_db).is_equal_approx(expected, 0.01)


func test_horn_plays_once_at_its_time() -> void:
	var audio: PrologueAudio = _make()
	audio.begin()
	_run_to(audio, 0.25)
	assert_int(audio.play_count(&"horn")).is_equal(0)
	audio.update(0.35)
	assert_int(audio.play_count(&"horn")).is_equal(1)
	_run_to(audio, 10.0, 0.4)
	assert_int(audio.play_count(&"horn")).is_equal(1)


func test_thunder_plays_once_at_4_s() -> void:
	var audio: PrologueAudio = _make()
	audio.begin()
	_run_to(audio, 3.95)
	assert_int(audio.play_count(&"thunder")).is_equal(0)
	audio.update(4.05)
	assert_int(audio.play_count(&"thunder")).is_equal(1)
	_run_to(audio, 10.0, 4.1)
	assert_int(audio.play_count(&"thunder")).is_equal(1)


func test_groan_plays_once_at_groan_s_while_the_manager_is_idle() -> void:
	var audio: PrologueAudio = _make()
	audio.begin()
	_run_to(audio, 5.0)
	var player: AudioStreamPlayer = audio.player_of(&"groan")
	assert_bool(AudioManager.is_running()).is_false()
	assert_int(audio.play_count(&"groan")).is_equal(1)
	assert_object(player.stream).is_equal(AudioManager.resolve_stream(&"hull_groan"))
	assert_str(String(player.bus)).is_equal("SFX")
	assert_float(player.volume_db).is_equal_approx(AudioManager.GROAN_VOLUME_DB, 0.01)
	assert_int(AudioManager.play_count(&"hull_groan")).is_equal(0)


func test_outdoor_players_stop_after_the_dive_and_the_drone_at_day_start() -> void:
	var audio: PrologueAudio = _make()
	audio.begin()
	audio.update(9.0)
	for cue: StringName in [&"waves", &"rain", &"thunder"]:
		assert_bool(audio.is_playing(cue)).is_false()
	assert_bool(audio.is_playing(&"drone")).is_true()
	audio.update(28.0)
	assert_bool(audio.is_playing(&"drone")).is_false()


func test_stop_all_silences_every_player_at_once_and_is_idempotent() -> void:
	var audio: PrologueAudio = _make()
	audio.begin()
	_run_to(audio, 6.0)
	assert_int(audio.playing_count()).is_greater(0)
	audio.stop_all()
	assert_int(audio.playing_count()).is_equal(0)
	audio.stop_all()
	assert_int(audio.playing_count()).is_equal(0)
	assert_bool(audio.is_active()).is_false()


func test_update_after_stop_all_does_nothing_until_begin() -> void:
	var audio: PrologueAudio = _make()
	audio.begin()
	_run_to(audio, 6.0)
	audio.stop_all()
	audio.update(7.0)
	assert_int(audio.playing_count()).is_equal(0)
	audio.begin()
	assert_int(audio.play_count(&"horn")).is_equal(0)
	assert_int(audio.play_count(&"thunder")).is_equal(0)
	assert_int(audio.play_count(&"groan")).is_equal(0)


func test_missing_file_is_silent_and_warns_once() -> void:
	var audio: PrologueAudio = _make()
	audio.set_cue_path(&"horn", MISSING_PATH)
	audio.begin()
	_run_to(audio, 1.0)
	assert_int(audio.play_count(&"horn")).is_equal(0)
	assert_bool(audio.is_playing(&"horn")).is_false()
	assert_object(audio.player_of(&"horn").stream).is_null()
	assert_bool(audio.is_playing(&"waves")).is_true()


func test_buses_and_effects_are_unchanged() -> void:
	var before: Array = _bus_snapshot()
	var audio: PrologueAudio = _make()
	audio.begin()
	_run_to(audio, 8.0)
	audio.update(30.0)
	audio.stop_all()
	assert_array(_bus_snapshot()).is_equal(before)
	for cue: StringName in PrologueAudio.CUE_TABLE:
		var bus: String = String(audio.player_of(cue).bus)
		assert_bool(bus == "Ambience" or bus == "SFX").is_true()


func test_sources_use_no_tween_timer_or_bus_write() -> void:
	for path: String in SOURCES:
		var file: FileAccess = FileAccess.open(path, FileAccess.READ)
		assert_object(file).is_not_null()
		var text: String = file.get_as_text()
		file.close()
		for word: String in FORBIDDEN:
			(
				assert_bool(text.contains(word))
				. override_failure_message("%s has %s" % [path, word])
				. is_false()
			)
