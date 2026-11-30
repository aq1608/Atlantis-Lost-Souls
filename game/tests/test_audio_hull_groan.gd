# Feature: prologue -- AudioManager.play_hull_groan() (Task 3.2, Requirements 5.1, 5.2).
# AudioManager is an autoload that survives between tests, so it is reset around each test.
extends GdUnitTestSuite

const SLOT: StringName = &"hull_groan"


func before_test() -> void:
	AudioManager.reset()


func after_test() -> void:
	AudioManager.reset()


# Feature: prologue, Req 5.1: idle manager plays nothing and returns false
func test_idle_manager_plays_nothing_and_returns_false() -> void:
	assert_bool(AudioManager.is_running()).is_false()
	assert_bool(AudioManager.play_hull_groan()).is_false()
	assert_int(AudioManager.play_count(SLOT)).is_equal(0)


# Feature: prologue, Req 5.1, 5.2: running manager plays, counts once, on the SFX bus
func test_running_manager_plays_and_counts_once() -> void:
	AudioManager.start()
	assert_bool(AudioManager.play_hull_groan()).is_true()
	assert_int(AudioManager.play_count(SLOT)).is_equal(1)
	var player: AudioStreamPlayer = AudioManager.get_node("GroanPlayer") as AudioStreamPlayer
	assert_str(String(player.bus)).is_equal("SFX")
	assert_bool(AudioManager.has_warned(SLOT)).is_false()
	assert_bool(AudioManager.play_hull_groan()).is_true()
	assert_int(AudioManager.play_count(SLOT)).is_equal(2)
	AudioManager.stop()


# Feature: prologue, Req 5.1: ending manager plays nothing and returns false
func test_ending_manager_plays_nothing() -> void:
	AudioManager.start()
	AudioManager.begin_ending_fade(0.0)
	assert_bool(AudioManager.is_ending()).is_true()
	assert_bool(AudioManager.play_hull_groan()).is_false()
	assert_int(AudioManager.play_count(SLOT)).is_equal(0)
	AudioManager.stop()


# Feature: prologue, Req 5.1: a stopped manager is idle again and refuses
func test_stopped_manager_returns_false() -> void:
	AudioManager.start()
	AudioManager.stop()
	assert_bool(AudioManager.play_hull_groan()).is_false()
	assert_int(AudioManager.play_count(SLOT)).is_equal(0)


# Feature: prologue, Req 5.2: reset() clears the count
func test_reset_clears_the_count() -> void:
	AudioManager.start()
	assert_bool(AudioManager.play_hull_groan()).is_true()
	assert_int(AudioManager.play_count(SLOT)).is_equal(1)
	AudioManager.reset()
	assert_int(AudioManager.play_count(SLOT)).is_equal(0)
	assert_bool(AudioManager.play_hull_groan()).is_false()
