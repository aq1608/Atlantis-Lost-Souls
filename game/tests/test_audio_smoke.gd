# gdlint: ignore=max-public-methods
# Feature: audio-atmosphere -- headless smoke tests for the AudioManager autoload (Task 8.1).
# Non-scene cases only. The scene-based cases (6, 7, 9 scene half, 10, 11, 15, 16, 18, 19) are
# appended by Task 8.2 under the "Scene-based cases" marker near the end of this file.
# AudioManager is an autoload that survives between tests, so it is reset before and after each
# test (Req 2.9). Time is driven with AudioManager.advance(), never by waiting. The tests assert
# bounds and counts only, never an exact random interval (reset() calls randomize()).
extends GdUnitTestSuite

## The four shipped cue slots.
const REAL_SLOTS: Array[StringName] = [
	&"ambience_deep_water",
	&"drip",
	&"hull_groan",
	&"stalker_step",
]

## A path that never exists, used for the missing-file path.
const MISSING_PATH: String = "res://lost_souls/audio/__missing__.ogg"

## A path that never exists, used for the door missing-file case.
const MISSING_DOOR_PATH: String = "res://lost_souls/audio/__missing_door__.ogg"

## Slice used when driving time in small steps.
const STEP_S: float = 0.1

## The Day 1 scene used by the scene-based cases.
const DAY1_SCENE_PATH: String = "res://lost_souls/level/day1_scene.tscn"

## Seconds after the door press when the scene starts the ending (mirrors the scene constant).
const DOOR_ENDING_DELAY_S: float = 2.0

## A spot in the corridor beyond the exit door (x 82), where the door may close.
const BEYOND_DOOR_POSITION: Vector3 = Vector3(86.0, 0.9, 0.0)


func before_test() -> void:
	AudioManager.reset()


func after_test() -> void:
	AudioManager.reset()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # the Day 1 scene captures the mouse


# ---------------------------------------------------------------------------
# Helpers (the scene-based cases of Task 8.2 reuse these)
# ---------------------------------------------------------------------------


## Current volume in dB of a bus looked up by name.
func _bus_db(bus_name: StringName) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus_name))


## Adds throwaway positional emitters in a group; auto_free owns them. Returns them.
func _make_emitters(group: StringName, count: int) -> Array[AudioStreamPlayer3D]:
	var made: Array[AudioStreamPlayer3D] = []
	for i: int in count:
		var emitter: AudioStreamPlayer3D = auto_free(AudioStreamPlayer3D.new())
		emitter.add_to_group(group)
		add_child(emitter)
		made.append(emitter)
	return made


## Sum of play requests over the four real slots.
func _total_plays() -> int:
	var total: int = 0
	for slot: StringName in REAL_SLOTS:
		total += AudioManager.play_count(slot)
	return total


## Drives time in small steps for the given number of seconds.
func _advance_in_steps(seconds: float) -> void:
	var elapsed: float = 0.0
	while elapsed < seconds:
		AudioManager.advance(STEP_S)
		elapsed += STEP_S


## How many of the given emitters report playing right now.
func _count_playing(emitters: Array[AudioStreamPlayer3D]) -> int:
	var playing: int = 0
	for emitter: AudioStreamPlayer3D in emitters:
		if emitter.playing:
			playing += 1
	return playing


# ---------------------------------------------------------------------------
# Non-scene cases
# ---------------------------------------------------------------------------


# Feature: audio-atmosphere, Smoke case 1: Idle before start
func test_idle_before_start() -> void:
	assert_bool(AudioManager.is_running()).is_false()
	assert_int(AudioManager.scheduled_timer_count()).is_equal(0)
	assert_float(_bus_db(&"Ambience")).is_equal(AudioManager.DEFAULT_BUS_DB)
	assert_float(_bus_db(&"SFX")).is_equal(AudioManager.DEFAULT_BUS_DB)
	AudioManager.advance(100.0)
	assert_bool(AudioManager.is_running()).is_false()
	assert_int(AudioManager.scheduled_timer_count()).is_equal(0)
	assert_int(_total_plays()).is_equal(0)


# Feature: audio-atmosphere, Smoke case 2: Exactly two autoloads, GameState and AudioManager
func test_exactly_two_autoloads() -> void:
	var names: Array[String] = []
	for info: Dictionary in ProjectSettings.get_property_list():
		var prop: String = info["name"]
		if prop.begins_with("autoload/"):
			names.append(prop.trim_prefix("autoload/"))
	names.sort()
	assert_array(names).is_equal(["AudioManager", "GameState"])


# Feature: audio-atmosphere, Smoke case 3: Buses exist, are not duplicated, and have no effects
func test_buses_exist_without_duplicates_or_effects() -> void:
	for bus_name: StringName in [&"Master", &"Ambience", &"SFX"]:
		assert_int(AudioServer.get_bus_index(bus_name)).is_not_equal(-1)
	var before: int = AudioServer.bus_count
	AudioManager._ensure_buses()
	AudioManager._ensure_buses()
	assert_int(AudioServer.bus_count).is_equal(before)
	for i: int in AudioServer.bus_count:
		assert_int(AudioServer.get_bus_effect_count(i)).is_equal(0)


# Feature: audio-atmosphere, Smoke case 6 (non-scene): Start schedules, second start is harmless
func test_start_schedules_timers_and_second_start_does_not_stack() -> void:
	var emitters: Array[AudioStreamPlayer3D] = _make_emitters(&"drip_emitter", 2)
	AudioManager.start()
	assert_bool(AudioManager.is_running()).is_true()
	var timers: int = AudioManager.scheduled_timer_count()
	assert_int(timers).is_greater_equal(1)  # at least the groan timer
	assert_int(timers).is_equal(emitters.size() + 1)
	var children: int = AudioManager.get_child_count()
	AudioManager.start()
	assert_int(AudioManager.scheduled_timer_count()).is_equal(timers)
	assert_int(AudioManager.get_child_count()).is_equal(children)


# Feature: audio-atmosphere, Smoke case 6 (non-scene): Bare start has at least the groan timer
func test_bare_start_has_groan_timer() -> void:
	AudioManager.start()
	assert_bool(AudioManager.is_running()).is_true()
	assert_int(AudioManager.scheduled_timer_count()).is_greater_equal(1)


# Feature: audio-atmosphere, Smoke case 6 (non-scene): stop() and reset() return to idle
func test_stop_and_reset_return_to_idle() -> void:
	_make_emitters(&"drip_emitter", 2)
	AudioManager.start()
	AudioManager.stop()
	assert_bool(AudioManager.is_running()).is_false()
	assert_int(AudioManager.scheduled_timer_count()).is_equal(0)
	var before: int = _total_plays()
	AudioManager.advance(100.0)
	assert_int(_total_plays()).is_equal(before)
	AudioManager.stop()  # a second stop is harmless
	AudioManager.start()
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Ambience"), -12.0)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"SFX"), -12.0)
	AudioManager.reset()
	assert_bool(AudioManager.is_running()).is_false()
	assert_int(AudioManager.scheduled_timer_count()).is_equal(0)
	assert_float(_bus_db(&"Ambience")).is_equal(AudioManager.DEFAULT_BUS_DB)
	assert_float(_bus_db(&"SFX")).is_equal(AudioManager.DEFAULT_BUS_DB)


# Feature: audio-atmosphere, Smoke case 4: Missing file returns null and records one warning
func test_missing_file_path_returns_null_and_warns() -> void:
	assert_object(AudioManager._load_cue(MISSING_PATH)).is_null()
	assert_object(AudioManager._load_cue("")).is_null()
	assert_bool(AudioManager.has_warned(&"test_missing")).is_false()
	assert_object(AudioManager._resolve_path(&"test_missing", MISSING_PATH)).is_null()
	assert_bool(AudioManager.has_warned(&"test_missing")).is_true()


# Feature: audio-atmosphere, Smoke case 4: Unknown slot returns null, warns once, no crash
func test_unknown_slot_returns_null_and_warns_once() -> void:
	assert_object(AudioManager.resolve_stream(&"nope")).is_null()
	assert_bool(AudioManager.has_warned(&"nope")).is_true()
	assert_int(AudioManager._warned.size()).is_equal(1)
	assert_object(AudioManager.resolve_stream(&"nope")).is_null()
	assert_int(AudioManager._warned.size()).is_equal(1)


# Feature: audio-atmosphere, Smoke case 4: The four real slots resolve with no warning
func test_real_slots_resolve_without_warning() -> void:
	for slot: StringName in REAL_SLOTS:
		var stream: AudioStream = AudioManager.resolve_stream(slot)
		assert_object(stream).is_not_null()
		assert_bool(AudioManager.has_warned(slot)).is_false()
	assert_int(AudioManager._warned.size()).is_equal(0)


# Feature: audio-atmosphere, Smoke case 5: One warning per slot, cleared by reset()
func test_one_warning_per_slot_and_reset_clears() -> void:
	AudioManager._resolve_path(&"test_missing", MISSING_PATH)
	assert_int(AudioManager._warned.size()).is_equal(1)
	AudioManager._resolve_path(&"test_missing", MISSING_PATH)
	assert_int(AudioManager._warned.size()).is_equal(1)
	AudioManager.reset()
	assert_bool(AudioManager.has_warned(&"test_missing")).is_false()


# Feature: audio-atmosphere, Smoke case 8: Groans are rarer than drips
func test_groan_minimum_is_not_below_drip_maximum() -> void:
	assert_float(AudioManager.GROAN_MIN_S).is_greater_equal(AudioManager.DRIP_MAX_S)


# Feature: audio-atmosphere, Smoke case 9 (non-scene): Positional players never exceed the cap
func test_positional_players_never_exceed_cap() -> void:
	var cap: int = AudioManager.MAX_POSITIONAL_PLAYERS
	var emitters: Array[AudioStreamPlayer3D] = _make_emitters(&"drip_emitter", cap + 3)
	AudioManager.start()
	var peak: int = 0
	var elapsed: float = 0.0
	while elapsed < AudioManager.DRIP_MAX_S + 1.0:
		AudioManager.advance(STEP_S)
		elapsed += STEP_S
		peak = maxi(peak, _count_playing(emitters))
		assert_int(_count_playing(emitters)).is_less_equal(cap)
	assert_int(AudioManager.play_count(&"drip")).is_greater_equal(1)
	assert_int(peak).is_greater_equal(1)  # playback state is observable headless
	assert_int(peak).is_less_equal(cap)


# Feature: audio-atmosphere, Smoke case 7 (timer contract): Large deltas re-arm, never stall
func test_large_deltas_rearm_timers() -> void:
	var emitters: Array[AudioStreamPlayer3D] = _make_emitters(&"drip_emitter", 2)
	AudioManager.start()
	var expected: int = emitters.size() + 1
	AudioManager.advance(100.0)
	assert_int(AudioManager.scheduled_timer_count()).is_equal(expected)
	# One call fires each timer at most once, so it cannot fire "every call" repeatedly.
	assert_int(AudioManager.play_count(&"drip")).is_less_equal(emitters.size())
	assert_int(AudioManager.play_count(&"hull_groan")).is_less_equal(1)
	for i: int in 20:
		AudioManager.advance(100.0)
		assert_int(AudioManager.scheduled_timer_count()).is_equal(expected)
		assert_int(AudioManager.play_count(&"drip")).is_less_equal(emitters.size() * (i + 2))


# Feature: audio-atmosphere, Smoke case 7 (timer contract): Counts grow no faster than the minimum
func test_play_counts_are_bounded_by_elapsed_time() -> void:
	var emitters: Array[AudioStreamPlayer3D] = _make_emitters(&"drip_emitter", 2)
	AudioManager.start()
	var seconds: float = 60.0
	_advance_in_steps(seconds)
	var drip_bound: int = int(seconds / AudioManager.DRIP_MIN_S) + 1
	var groan_bound: int = int(seconds / AudioManager.GROAN_MIN_S) + 1
	assert_int(AudioManager.play_count(&"drip")).is_less_equal(drip_bound * emitters.size())
	assert_int(AudioManager.play_count(&"hull_groan")).is_less_equal(groan_bound)
	assert_int(AudioManager.scheduled_timer_count()).is_equal(emitters.size() + 1)


# Feature: audio-atmosphere, Smoke case 12: Demo refused while idle and not latched
func test_demo_refused_while_idle_and_not_latched() -> void:
	assert_bool(AudioManager.play_stalker_demo()).is_false()
	AudioManager.start()
	assert_bool(AudioManager.play_stalker_demo()).is_true()


# Feature: audio-atmosphere, Smoke case 11 (non-scene): Demo fires once, ends, and re-arms
func test_demo_fires_once_ends_and_rearms_after_reset() -> void:
	_make_emitters(&"stalker_step_emitter", 1)
	AudioManager.start()
	var baseline: int = AudioManager.scheduled_timer_count()
	assert_bool(AudioManager.play_stalker_demo()).is_true()
	assert_bool(AudioManager.play_stalker_demo()).is_false()
	assert_int(AudioManager.scheduled_timer_count()).is_equal(baseline + 1)
	_advance_in_steps(12.0)
	assert_int(AudioManager.play_count(&"stalker_step")).is_equal(AudioManager.DEMO_STEP_COUNT)
	assert_float(AudioManager.get_stalker_speed()).is_equal(0.0)
	assert_int(AudioManager.scheduled_timer_count()).is_equal(baseline)
	AudioManager.advance(10.0)
	assert_int(AudioManager.play_count(&"stalker_step")).is_equal(AudioManager.DEMO_STEP_COUNT)
	assert_bool(AudioManager.play_stalker_demo()).is_false()
	AudioManager.reset()
	AudioManager.start()
	assert_bool(AudioManager.play_stalker_demo()).is_true()


# Feature: audio-atmosphere, Smoke case 13: Nothing is scheduled after the ending fade starts
func test_nothing_scheduled_after_ending_fade() -> void:
	_make_emitters(&"drip_emitter", 2)
	AudioManager.start()
	AudioManager.begin_ending_fade(0.0)
	assert_bool(AudioManager.is_ending()).is_true()
	assert_bool(AudioManager.is_running()).is_false()
	assert_int(AudioManager.scheduled_timer_count()).is_equal(0)
	var before: int = _total_plays()
	AudioManager.advance(100.0)
	assert_int(_total_plays()).is_equal(before)
	AudioManager.start()  # refused while ending
	assert_bool(AudioManager.is_running()).is_false()
	assert_int(AudioManager.scheduled_timer_count()).is_equal(0)
	AudioManager.reset()
	assert_bool(AudioManager.is_ending()).is_false()
	AudioManager.start()
	assert_bool(AudioManager.is_running()).is_true()


# Feature: audio-atmosphere, Smoke case 13: The fade silences Ambience and SFX, never Master
func test_ending_fade_leaves_master_untouched() -> void:
	var master: int = AudioServer.get_bus_index(&"Master")
	AudioServer.set_bus_volume_db(master, -3.0)
	AudioManager.start()
	AudioManager.begin_ending_fade(0.0)
	assert_float(_bus_db(&"Master")).is_equal(-3.0)
	assert_float(_bus_db(&"Ambience")).is_equal(AudioManager.SILENT_DB)
	assert_float(_bus_db(&"SFX")).is_equal(AudioManager.SILENT_DB)
	AudioManager.reset()
	assert_float(_bus_db(&"Ambience")).is_equal(AudioManager.DEFAULT_BUS_DB)
	assert_float(_bus_db(&"SFX")).is_equal(AudioManager.DEFAULT_BUS_DB)


# Feature: audio-atmosphere, Smoke case 14: Reset mid-fade restores both buses for good
func test_reset_mid_fade_restores_buses() -> void:
	AudioManager.start()
	AudioManager.begin_ending_fade(5.0)
	AudioManager.reset()
	assert_float(_bus_db(&"Ambience")).is_equal(AudioManager.DEFAULT_BUS_DB)
	assert_float(_bus_db(&"SFX")).is_equal(AudioManager.DEFAULT_BUS_DB)
	await get_tree().process_frame
	assert_float(_bus_db(&"Ambience")).is_equal(AudioManager.DEFAULT_BUS_DB)
	assert_float(_bus_db(&"SFX")).is_equal(AudioManager.DEFAULT_BUS_DB)


# Feature: audio-atmosphere, Smoke case 17: Master volume setter clamps to [0, 1]
func test_master_volume_clamps() -> void:
	AudioManager.set_master_volume(-1.0)
	assert_float(_bus_db(&"Master")).is_equal(AudioManager.SILENT_DB)
	AudioManager.set_master_volume(0.5)
	assert_float(_bus_db(&"Master")).is_equal_approx(linear_to_db(0.5), 0.001)
	AudioManager.set_master_volume(2.0)
	assert_float(_bus_db(&"Master")).is_equal_approx(0.0, 0.001)


# ---------------------------------------------------------------------------
# Scene-based cases (Task 8.2 appends below this line)
# ---------------------------------------------------------------------------


## Instances the Day 1 scene under the suite, lets it settle two frames and returns it.
## Its _ready runs AudioManager.reset() then start().
func _spawn_day1() -> Control:
	var packed: PackedScene = load(DAY1_SCENE_PATH) as PackedScene
	var scene: Control = auto_free(packed.instantiate()) as Control
	scene.set("auto_restart", false)  # a catch must never reload the gdUnit4 runner
	scene.set("show_controls_card", false)
	scene.set("show_prologue", false)
	add_child(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	return scene


## The Player the scene mounted under PS1Viewport.content_root().
func _player_of(scene: Node) -> Player:
	var viewport: PS1Viewport = scene.get_node("PS1Viewport") as PS1Viewport
	return viewport.content_root().get_node_or_null("Player") as Player


func _zone(group: StringName) -> Area3D:
	return get_tree().get_first_node_in_group(group) as Area3D


## Marks the clue, puts the Player beyond the door, closes it and runs the door timeline to its
## end, so the ending (and AudioManager.begin_ending_fade) has started.
func _trigger_ending(scene: Node) -> void:
	GameState.mark_clue_found()
	scene.set_process(false)
	AudioManager.set_process(false)
	_player_of(scene).global_position = BEYOND_DOOR_POSITION
	scene.call("close_exit_door")
	scene.call("advance_door_sequence", DOOR_ENDING_DELAY_S + 0.05)


## Counts AudioStreamPlayer3D nodes below a node by walking the tree.
func _count_3d_players(node: Node) -> int:
	var total: int = 0
	if node is AudioStreamPlayer3D:
		total += 1
	for child: Node in node.get_children():
		total += _count_3d_players(child)
	return total


## Waits (real time) until the non-zero ending fade has finished.
func _wait_for_fade() -> void:
	await get_tree().create_timer(Day1Hud.ENDING_FADE_SECONDS + 0.5).timeout


## True when the node is alive, in the tree and below the given scene.
func _belongs_to(scene: Node, node: Node) -> bool:
	return is_instance_valid(node) and node.is_inside_tree() and scene.is_ancestor_of(node)


## Everything Req 2.7, 11.5, 11.6 and 11.8 require of a freshly restarted Day 1 run.
func _assert_clean_restart(scene: Control) -> void:
	assert_float(_bus_db(&"Ambience")).is_equal(AudioManager.DEFAULT_BUS_DB)
	assert_float(_bus_db(&"SFX")).is_equal(AudioManager.DEFAULT_BUS_DB)
	assert_bool(AudioManager.is_ending()).is_false()
	assert_bool(AudioManager.is_running()).is_true()
	assert_object(AudioManager._fade_tween).is_null()
	assert_bool(is_instance_valid(AudioManager._ambience_player)).is_true()
	assert_bool(AudioManager._ambience_player.playing).is_true()
	assert_int(AudioManager._drip_emitters.size()).is_equal(4)
	for drip: AudioStreamPlayer3D in AudioManager._drip_emitters:
		assert_bool(_belongs_to(scene, drip)).is_true()
	assert_bool(_belongs_to(scene, AudioManager._stalker_emitter)).is_true()
	assert_int(AudioManager.scheduled_timer_count()).is_equal(5)
	assert_float(AudioManager.get_stalker_speed()).is_equal(0.0)
	assert_bool(AudioManager.play_stalker_demo()).is_true()


# Feature: audio-atmosphere, Smoke case 6 (scene): Day 1 _ready starts the soundscape
func test_scene_ready_starts_audio_and_discovers_emitters() -> void:
	var scene: Control = await _spawn_day1()
	assert_bool(AudioManager.is_running()).is_true()
	assert_bool(AudioManager.is_ending()).is_false()
	assert_int(AudioManager._drip_emitters.size()).is_equal(4)
	assert_object(AudioManager._stalker_emitter).is_not_null()
	assert_bool(_belongs_to(scene, AudioManager._stalker_emitter)).is_true()
	var timers: int = AudioManager.scheduled_timer_count()
	assert_int(timers).is_greater_equal(5)  # 4 drips and the groan
	assert_int(timers).is_less_equal(AudioManager.MAX_POSITIONAL_PLAYERS + 1)


# Feature: audio-atmosphere, Smoke case 6 (scene): 5 timers after start, 0 after stop
func test_scene_start_has_five_timers_and_stop_clears_them() -> void:
	await _spawn_day1()
	assert_int(AudioManager.scheduled_timer_count()).is_equal(5)
	AudioManager.stop()
	assert_int(AudioManager.scheduled_timer_count()).is_equal(0)
	var before: int = _total_plays()
	AudioManager.advance(100.0)
	assert_int(_total_plays()).is_equal(before)


# Feature: audio-atmosphere, Smoke case 7 (scene): Every drip emitter drips within the maximum
func test_scene_drips_within_max_interval() -> void:
	await _spawn_day1()
	_advance_in_steps(AudioManager.DRIP_MAX_S + 1.0)
	assert_int(AudioManager.play_count(&"drip")).is_greater_equal(4)


# Feature: audio-atmosphere, Smoke case 9 (scene): Positional player cap and group sizes
func test_scene_positional_player_cap_and_groups() -> void:
	var scene: Control = await _spawn_day1()
	var drips: int = get_tree().get_nodes_in_group(&"drip_emitter").size()
	var steps: int = get_tree().get_nodes_in_group(&"stalker_step_emitter").size()
	assert_int(drips).is_equal(4)
	assert_int(steps).is_equal(1)
	assert_int(drips + steps).is_less_equal(AudioManager.MAX_POSITIONAL_PLAYERS)
	var door: Node = scene.find_child("ExitDoor", true, false)
	assert_object(door).is_not_null()
	assert_int(_count_3d_players(door)).is_equal(2)
	assert_object(door.get_node_or_null("CloseEmitter")).is_instanceof(AudioStreamPlayer3D)
	assert_object(door.get_node_or_null("BangEmitter")).is_instanceof(AudioStreamPlayer3D)
	var peak: int = 0
	var elapsed: float = 0.0
	while elapsed < AudioManager.DRIP_MAX_S + 1.0:
		AudioManager.advance(STEP_S)
		elapsed += STEP_S
		var playing: int = AudioManager._positional_playing()
		peak = maxi(peak, playing)
		assert_int(playing).is_less_equal(AudioManager.MAX_POSITIONAL_PLAYERS)
	assert_int(peak).is_greater_equal(1)


# Feature: audio-atmosphere, Smoke case 10: Stalker speed schedules and cancels the cadence
func test_scene_stalker_speed_schedules_and_cancels_steps() -> void:
	await _spawn_day1()
	assert_float(AudioManager.get_stalker_speed()).is_equal(0.0)
	assert_int(AudioManager.scheduled_timer_count()).is_equal(5)
	AudioManager.set_stalker_speed(1.0)
	assert_int(AudioManager.scheduled_timer_count()).is_equal(6)
	_advance_in_steps(3.0)
	assert_int(AudioManager.play_count(&"stalker_step")).is_greater_equal(1)
	AudioManager.set_stalker_speed(0.0)
	assert_int(AudioManager.scheduled_timer_count()).is_equal(5)
	var steps: int = AudioManager.play_count(&"stalker_step")
	_advance_in_steps(5.0)
	assert_int(AudioManager.play_count(&"stalker_step")).is_equal(steps)


# Feature: audio-atmosphere, Smoke case 11 (scene): The Atrium moment fires once
func test_scene_atrium_moment_fires_once() -> void:
	var scene: Control = await _spawn_day1()
	var trigger: Area3D = _zone(&"atrium_trigger")
	assert_object(trigger).is_not_null()
	var stranger: Node3D = auto_free(Node3D.new())
	trigger.body_entered.emit(stranger)  # not the Player: nothing happens
	assert_float(AudioManager.get_stalker_speed()).is_equal(0.0)
	assert_int(AudioManager.scheduled_timer_count()).is_equal(5)
	trigger.body_entered.emit(_player_of(scene))
	assert_float(AudioManager.get_stalker_speed()).is_greater(0.0)
	assert_int(AudioManager.scheduled_timer_count()).is_equal(6)
	trigger.body_entered.emit(_player_of(scene))  # second entry: no second demo
	assert_bool(AudioManager.play_stalker_demo()).is_false()
	_advance_in_steps(12.0)
	assert_int(AudioManager.play_count(&"stalker_step")).is_equal(AudioManager.DEMO_STEP_COUNT)
	assert_float(AudioManager.get_stalker_speed()).is_equal(0.0)
	assert_int(AudioManager.scheduled_timer_count()).is_equal(5)
	AudioManager.advance(10.0)
	assert_int(AudioManager.play_count(&"stalker_step")).is_equal(AudioManager.DEMO_STEP_COUNT)
	trigger.body_entered.emit(_player_of(scene))
	_advance_in_steps(12.0)
	assert_int(AudioManager.play_count(&"stalker_step")).is_equal(AudioManager.DEMO_STEP_COUNT)
	AudioManager.reset()
	AudioManager.start()
	assert_bool(AudioManager.play_stalker_demo()).is_true()


# Feature: audio-atmosphere, Smoke case 15: The Day 1 ending starts the audio fade
func test_scene_ending_fades_buses_over_hud_constant() -> void:
	var scene: Control = await _spawn_day1()
	var master: int = AudioServer.get_bus_index(&"Master")
	AudioServer.set_bus_volume_db(master, -3.0)
	_trigger_ending(scene)
	assert_bool(scene.call("is_ended")).is_true()
	assert_bool(AudioManager.is_ending()).is_true()
	assert_bool(AudioManager.is_running()).is_false()
	assert_int(AudioManager.scheduled_timer_count()).is_equal(0)
	var before: int = _total_plays()
	AudioManager.advance(100.0)
	assert_int(_total_plays()).is_equal(before)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_float(_bus_db(&"Ambience")).is_less(AudioManager.DEFAULT_BUS_DB)  # fading, not instant
	assert_float(_bus_db(&"SFX")).is_less(AudioManager.DEFAULT_BUS_DB)
	assert_float(_bus_db(&"Master")).is_equal(-3.0)
	await _wait_for_fade()
	assert_float(_bus_db(&"Ambience")).is_equal_approx(AudioManager.SILENT_DB, 0.01)
	assert_float(_bus_db(&"SFX")).is_equal_approx(AudioManager.SILENT_DB, 0.01)
	assert_float(_bus_db(&"Master")).is_equal(-3.0)
	assert_bool(AudioManager._ambience_player.playing).is_false()  # players stopped after fade


# Feature: audio-atmosphere, Smoke case 16: Ending (fade finished) then simulated restart
func test_scene_ending_then_simulated_restart() -> void:
	var first: Control = await _spawn_day1()
	_trigger_ending(first)
	await _wait_for_fade()
	assert_float(_bus_db(&"Ambience")).is_equal_approx(AudioManager.SILENT_DB, 0.01)
	first.queue_free()  # never reload_current_scene(): under gdUnit4 that is the test runner
	await get_tree().process_frame
	await get_tree().process_frame
	assert_bool(is_instance_valid(first)).is_false()
	var second: Control = await _spawn_day1()
	_assert_clean_restart(second)
	await get_tree().process_frame
	assert_float(_bus_db(&"Ambience")).is_equal(AudioManager.DEFAULT_BUS_DB)
	assert_float(_bus_db(&"SFX")).is_equal(AudioManager.DEFAULT_BUS_DB)


# Feature: audio-atmosphere, Smoke case 16 (variant): Enter pressed mid-fade, new run not silent
func test_scene_restart_mid_fade_is_not_silent() -> void:
	var first: Control = await _spawn_day1()
	_trigger_ending(first)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_bool(AudioManager.is_ending()).is_true()
	assert_float(_bus_db(&"Ambience")).is_less(AudioManager.DEFAULT_BUS_DB)  # tween is live
	first.queue_free()  # the fade is nowhere near finished
	await get_tree().process_frame
	await get_tree().process_frame
	assert_bool(is_instance_valid(first)).is_false()
	var second: Control = await _spawn_day1()
	_assert_clean_restart(second)
	await _wait_for_fade()  # a surviving tween would silence the new run by now
	assert_float(_bus_db(&"Ambience")).is_equal(AudioManager.DEFAULT_BUS_DB)
	assert_float(_bus_db(&"SFX")).is_equal(AudioManager.DEFAULT_BUS_DB)
	assert_bool(AudioManager._ambience_player.playing).is_true()


# Feature: audio-atmosphere, Smoke case 18: With the four shipped files the scene plays them all
func test_scene_plays_all_four_real_slots() -> void:
	var scene: Control = await _spawn_day1()
	for slot: StringName in REAL_SLOTS:
		assert_object(AudioManager.resolve_stream(slot)).is_not_null()
	assert_bool(AudioManager._ambience_player.playing).is_true()
	assert_object(AudioManager._ambience_player.stream).is_not_null()
	_advance_in_steps(AudioManager.GROAN_MAX_S + 1.0)
	assert_int(AudioManager.play_count(&"drip")).is_greater_equal(4)
	assert_int(AudioManager.play_count(&"hull_groan")).is_greater_equal(1)
	_zone(&"atrium_trigger").body_entered.emit(_player_of(scene))
	_advance_in_steps(12.0)
	assert_int(AudioManager.play_count(&"stalker_step")).is_equal(AudioManager.DEMO_STEP_COUNT)
	for slot: StringName in REAL_SLOTS:
		assert_bool(AudioManager.has_warned(slot)).is_false()
	assert_int(AudioManager._warned.size()).is_equal(0)


# Feature: audio-atmosphere, Smoke case 19: Nothing is scheduled after stop() in a live scene
func test_scene_no_scheduling_after_stop() -> void:
	await _spawn_day1()
	AudioManager.stop()
	assert_int(AudioManager.scheduled_timer_count()).is_equal(0)
	var counts: Dictionary = {}
	for slot: StringName in REAL_SLOTS:
		counts[slot] = AudioManager.play_count(slot)
	AudioManager.advance(100.0)
	AudioManager.stop()  # a second stop is harmless
	assert_int(AudioManager.scheduled_timer_count()).is_equal(0)
	for slot: StringName in REAL_SLOTS:
		assert_int(AudioManager.play_count(slot)).is_equal(counts[slot] as int)


# Feature: audio-atmosphere, Smoke case 20: The scene enables the 3D audio listener
# Without it the 3D emitters are inaudible even though playing is true.
func test_scene_enables_3d_audio_listener() -> void:
	var scene: Control = await _spawn_day1()
	var viewport: PS1Viewport = scene.get_node("PS1Viewport") as PS1Viewport
	var sub_viewport: SubViewport = viewport.content_root() as SubViewport
	assert_object(sub_viewport).is_not_null()
	assert_bool(sub_viewport.audio_listener_enable_3d).is_true()
	assert_object(sub_viewport.get_camera_3d()).is_not_null()


# Feature: audio-atmosphere, Smoke case 21: Groan player and stalker emitter levels
func test_groan_and_stalker_levels() -> void:
	AudioManager.start()
	var groan: AudioStreamPlayer = AudioManager.get_node("GroanPlayer") as AudioStreamPlayer
	assert_float(groan.volume_db).is_equal(AudioManager.GROAN_VOLUME_DB)
	assert_float(AudioManager.GROAN_VOLUME_DB).is_equal(-10.0)
	await _spawn_day1()
	assert_float(groan.volume_db).is_equal(AudioManager.GROAN_VOLUME_DB)
	var nodes: Array[Node] = get_tree().get_nodes_in_group(&"stalker_step_emitter")
	var emitter: AudioStreamPlayer3D = nodes[0] as AudioStreamPlayer3D
	assert_float(emitter.volume_db).is_equal(12.0)
	assert_float(emitter.unit_size).is_equal(6.0)


# ---------------------------------------------------------------------------
# Door cues (stalker-enemy, Task 6.2)
# ---------------------------------------------------------------------------


## One throwaway door-style emitter that is not in any group; auto_free owns it.
func _make_door_emitter() -> AudioStreamPlayer3D:
	var emitter: AudioStreamPlayer3D = auto_free(AudioStreamPlayer3D.new())
	add_child(emitter)
	return emitter


# Feature: stalker-enemy, Requirement 15.17: Both door slots resolve on the SFX bus, no warning
func test_door_slots_resolve_without_warning_on_sfx_bus() -> void:
	for slot: StringName in [&"door_close", &"door_bang"]:
		var stream: AudioStream = AudioManager.resolve_stream(slot)
		assert_object(stream).is_not_null()
		assert_bool(AudioManager.has_warned(slot)).is_false()
		var entry: Dictionary = AudioManager.CUES[slot]
		assert_str(str(entry["bus"])).is_equal(str(AudioManager.BUS_SFX))


# Feature: stalker-enemy, Requirement 15.17: Each door method plays exactly once on a live emitter
func test_door_methods_raise_play_count_by_one() -> void:
	var emitter: AudioStreamPlayer3D = _make_door_emitter()
	AudioManager.play_door_close(emitter)
	assert_int(AudioManager.play_count(&"door_close")).is_equal(1)
	assert_int(AudioManager.play_count(&"door_bang")).is_equal(0)
	AudioManager.play_door_bang(emitter)
	assert_int(AudioManager.play_count(&"door_bang")).is_equal(1)
	assert_int(AudioManager.play_count(&"door_close")).is_equal(1)


# Feature: stalker-enemy, Requirement 15.17: A freed or null emitter does nothing
func test_door_methods_ignore_freed_and_null_emitters() -> void:
	var stale: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	add_child(stale)
	var stale_ref: Variant = stale
	stale.free()
	AudioManager.play_door_close(stale_ref)
	AudioManager.play_door_bang(stale_ref)
	AudioManager.play_door_close(null)
	AudioManager.play_door_bang(null)
	assert_int(AudioManager.play_count(&"door_close")).is_equal(0)
	assert_int(AudioManager.play_count(&"door_bang")).is_equal(0)


# Feature: stalker-enemy, Requirement 15.17: A missing door file returns null with one warning
func test_door_missing_file_returns_null_with_one_warning() -> void:
	var stream: AudioStream = AudioManager._resolve_path(&"test_door_missing", MISSING_DOOR_PATH)
	assert_object(stream).is_null()
	assert_bool(AudioManager.has_warned(&"test_door_missing")).is_true()
	assert_int(AudioManager._warned.size()).is_equal(1)
	AudioManager._resolve_path(&"test_door_missing", MISSING_DOOR_PATH)
	assert_int(AudioManager._warned.size()).is_equal(1)


# Feature: stalker-enemy, Requirement 14.30: Door sounds play with 4 drips and the step
func test_door_sounds_play_with_all_five_positional_emitters_playing() -> void:
	var drips: Array[AudioStreamPlayer3D] = _make_emitters(&"drip_emitter", 4)
	var steps: Array[AudioStreamPlayer3D] = _make_emitters(&"stalker_step_emitter", 1)
	AudioManager.start()
	var drip_stream: AudioStream = AudioManager.resolve_stream(&"drip")
	var step_stream: AudioStream = AudioManager.resolve_stream(&"stalker_step")
	for drip: AudioStreamPlayer3D in drips:
		drip.stream = drip_stream
		drip.play()
	steps[0].stream = step_stream
	steps[0].play()
	assert_int(_count_playing(drips) + _count_playing(steps)).is_equal(5)
	assert_int(AudioManager._positional_playing()).is_equal(5)
	assert_int(AudioManager._positional_playing()).is_less(AudioManager.MAX_POSITIONAL_PLAYERS)
	var close_before: int = AudioManager.play_count(&"door_close")
	var bang_before: int = AudioManager.play_count(&"door_bang")
	AudioManager.play_door_close(_make_door_emitter())
	AudioManager.play_door_bang(_make_door_emitter())
	assert_int(AudioManager.play_count(&"door_close")).is_equal(close_before + 1)
	assert_int(AudioManager.play_count(&"door_bang")).is_equal(bang_before + 1)
