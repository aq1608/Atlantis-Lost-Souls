# gdlint: ignore=max-public-methods
# Feature: stalker-enemy, headless smoke tests for the Stalker in the Day 1 scene (Task 12, Req 14).
extends "res://tests/stalker_smoke_base.gd"

const GROUP_EXIT_ZONE := &"exit_zone"
const GROUP_ATRIUM := &"atrium_trigger"
const GROUP_STEP_EMITTER := &"stalker_step_emitter"
const GROUP_EXIT_DOOR := &"exit_door"
const PLACEHOLDER_POS := Vector3(38.0, 0.0, 1.0)
const DEMO_STEPS := 120
const NUDGE_NO_CLUE := "I should find out what happened first."
const NUDGE_CLUE := "Close the door."

# ==================================================================================================
# Dormant state and layout (Task 12.1)
# ==================================================================================================


# Feature: stalker-enemy, Smoke case 14.9: the stalker exists but is dormant and invisible
func test_dormant_before_clue() -> void:
	var scene: Control = await _spawn_day1()
	var stalker: Stalker = _stalker_of(scene)
	assert_object(stalker).is_not_null()
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.DORMANT)
	assert_bool(stalker.is_chase_started()).is_false()
	assert_bool(stalker.visible).is_false()
	assert_float(AudioManager.get_stalker_speed()).is_equal(0.0)

	var meshes: Array[Node] = stalker.find_children("*", "MeshInstance3D", true, false)
	assert_int(meshes.size()).is_between(1, MAX_STALKER_MESHES)
	for mesh: Node in meshes:
		var instance: MeshInstance3D = mesh as MeshInstance3D
		assert_bool(instance.is_visible_in_tree()).is_false()
	assert_int(stalker.find_children("*", "CollisionObject3D", true, false).size()).is_equal(0)
	assert_int(stalker.find_children("*", "Light3D", true, false).size()).is_equal(0)


# Feature: stalker-enemy, Smoke case 14.19: five markers, only Spawn_B1 is the first spawn
func test_spawn_markers_layout() -> void:
	var scene: Control = await _spawn_day1()
	assert_object(scene).is_not_null()
	var markers: Array[Node3D] = _markers(GROUP_SPAWN)
	assert_int(markers.size()).is_equal(5)
	var in_b: int = 0
	var in_c: int = 0
	for marker: Node3D in markers:
		var pos: Vector3 = marker.global_position
		assert_float(pos.y).is_equal(0.0)
		assert_float(pos.z).is_equal(0.0)
		if pos.x >= CORRIDOR_B_RANGE.x and pos.x <= CORRIDOR_B_RANGE.y:
			in_b += 1
		elif pos.x >= CORRIDOR_C_RANGE.x and pos.x <= CORRIDOR_C_RANGE.y:
			in_c += 1
	assert_int(in_b).is_equal(2)
	assert_int(in_c).is_equal(3)

	var first: Array[Node3D] = _markers(GROUP_FIRST_SPAWN)
	assert_int(first.size()).is_equal(1)
	assert_str(String(first[0].name)).is_equal("Spawn_B1")
	assert_float(first[0].global_position.x).is_equal(FIRST_SPAWN_X)


# Feature: stalker-enemy, Smoke case 14.19: a relocation always finds a marker along the route
func test_relocation_sweep_on_route() -> void:
	var scene: Control = await _spawn_day1()
	assert_object(scene).is_not_null()
	var spots: Array[Vector3] = []
	var first_index: int = -1
	for marker: Node3D in _markers(GROUP_SPAWN):
		if marker.is_in_group(GROUP_FIRST_SPAWN):
			first_index = spots.size()
		spots.append(marker.global_position + Vector3(0.0, StalkerLogic.LIT_POINT_HEIGHT_M, 0.0))
	assert_int(first_index).is_greater_equal(0)

	for x: int in range(SWEEP_FIRST_X, SWEEP_LAST_X + 1):
		var cam: Vector3 = Vector3(float(x), EYE_HEIGHT_M, 0.0)
		var index: int = _relocation_index(spots, cam)
		assert_int(index).is_between(0, spots.size() - 1)
		assert_bool(spots[index].x < cam.x).is_true()
		var flat: float = Vector2(spots[index].x - cam.x, spots[index].z - cam.z).length()
		assert_bool(flat >= StalkerLogic.SPAWN_MIN_DISTANCE_M).is_true()

	for x: int in range(0, SWEEP_FIRST_X):
		var cam_west: Vector3 = Vector3(float(x), EYE_HEIGHT_M, 0.0)
		assert_int(_relocation_index(spots, cam_west)).is_equal(first_index)


func _relocation_index(spots: Array[Vector3], cam: Vector3) -> int:
	return StalkerLogic.choose_relocation(
		spots,
		cam,
		Vector3.FORWARD,
		StalkerLogic.SPAWN_MIN_DISTANCE_M,
		StalkerLogic.BEAM_RANGE_M,
		StalkerLogic.BEAM_HALF_ANGLE_DEG,
		0.0
	)


# Feature: stalker-enemy, Smoke case 14.20: the fog ends within the minimum spawn distance
func test_fog_far_within_spawn_distance() -> void:
	var settings: PS1Settings = PS1Settings.new()
	assert_bool(settings.fog_far <= StalkerLogic.SPAWN_MIN_DISTANCE_M).is_true()


# ==================================================================================================
# Chase start (Task 12.2)
# ==================================================================================================


# Feature: stalker-enemy, Smoke case 14.10: opening the note starts no chase
func test_note_open_starts_no_chase() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = _stalker_of(scene)
	_place_player(scene, CLUE_X)
	GameState.mark_clue_found()
	_advance_start(scene, 10.0)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.DORMANT)
	assert_bool(stalker.is_chase_started()).is_false()
	assert_bool(_chase_latched(scene)).is_false()
	assert_bool(stalker.visible).is_false()


# Feature: stalker-enemy, Smoke case 14.10: the chase starts 2.0 s after the first close
func test_first_close_starts_chase_after_delay() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = _stalker_of(scene)
	_place_player(scene, CLUE_X)
	GameState.mark_clue_found()
	scene.call("notify_note_closed")
	_advance_start(scene, StalkerLogic.CHASE_START_DELAY_S - STEP_EXACT_S)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.DORMANT)
	assert_bool(stalker.visible).is_false()
	scene.call("advance_chase_start", STEP_EXACT_S)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.CHASING)
	assert_bool(stalker.is_chase_started()).is_true()
	assert_bool(stalker.visible).is_true()
	assert_float(stalker.global_position.x).is_equal_approx(FIRST_SPAWN_X, 0.001)
	assert_float(stalker.global_position.z).is_equal_approx(0.0, 0.001)


# Feature: stalker-enemy, Smoke case 14.10: leaving the Crew Room starts the chase early
func test_leaving_crew_room_starts_chase_early() -> void:
	for x: float in [58.0, 46.0]:
		var scene: Control = await _spawn_manual()
		var stalker: Stalker = _stalker_of(scene)
		_place_player(scene, CLUE_X)
		GameState.mark_clue_found()
		scene.call("advance_chase_start", 0.0)
		assert_int(stalker.get_state()).is_equal(StalkerLogic.State.DORMANT)
		_place_player(scene, x)
		scene.call("advance_chase_start", 0.0)
		assert_int(stalker.get_state()).is_equal(StalkerLogic.State.CHASING)
		assert_bool(_chase_latched(scene)).is_true()
		scene.queue_free()
		await get_tree().process_frame
		GameState.reset()


# Feature: stalker-enemy, Smoke case 14.10: walking the route without the clue starts nothing
func test_walking_through_without_clue_starts_nothing() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = _stalker_of(scene)
	for x: int in range(47, 58):
		_place_player(scene, float(x))
		scene.call("advance_chase_start", 0.1)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.DORMANT)
	assert_bool(_chase_latched(scene)).is_false()


# Feature: stalker-enemy, Smoke case 14.10: only the first close counts and the chase latches
func test_chase_start_latch() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = _stalker_of(scene)
	_place_player(scene, CLUE_X)
	GameState.mark_clue_found()
	scene.call("notify_note_closed")
	_advance_start(scene, 1.0)
	scene.call("notify_note_closed")
	assert_float(scene.get("_first_close_elapsed") as float).is_equal(1.0)
	_advance_start(scene, 0.75)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.DORMANT)
	_advance_start(scene, STEP_EXACT_S)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.CHASING)

	stalker.global_position = Vector3(35.0, 0.0, 0.0)
	stalker.start_chase()
	scene.call("notify_note_closed")
	_place_player(scene, 70.0)
	_advance_start(scene, 3.0)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.CHASING)
	assert_float(stalker.global_position.x).is_equal_approx(35.0, 0.001)
	assert_object(_stalker_of(scene)).is_same(stalker)


# Feature: stalker-enemy, Smoke case 14.10: no clue, no chase, wherever the Player is
func test_chase_never_starts_without_clue() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = _stalker_of(scene)
	assert_bool(GameState.clue_found).is_false()
	for x: float in [20.0, 52.0, 90.0]:
		_place_player(scene, x)
		_advance_start(scene, 60.0)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.DORMANT)
	assert_bool(stalker.is_chase_started()).is_false()
	assert_bool(_chase_latched(scene)).is_false()


# Feature: stalker-enemy, Smoke case 14.10: the clue signal alone starts nothing
func test_clue_found_signal_starts_no_chase() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = _stalker_of(scene)
	_place_player(scene, CLUE_X)
	GameState.mark_clue_found()
	assert_bool(GameState.clue_found).is_true()
	_advance_start(scene, 10.0)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.DORMANT)
	assert_float(scene.get("_first_close_elapsed") as float).is_less(0.0)
	assert_bool(_chase_latched(scene)).is_false()


# Feature: stalker-enemy, Smoke case 14.10: the chase start never reloads the scene
func test_chase_start_does_not_reload_scene() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = _stalker_of(scene)
	var current: Node = get_tree().current_scene
	_place_player(scene, CLUE_X)
	GameState.mark_clue_found()
	scene.call("notify_note_closed")
	_advance_start(scene, 3.0)
	await get_tree().process_frame
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.CHASING)
	assert_bool(scene.is_inside_tree()).is_true()
	assert_object(get_tree().current_scene).is_same(current)
	assert_object(_stalker_of(scene)).is_same(stalker)


# Feature: stalker-enemy, Smoke case 4.13: a close player makes the first spawn the farthest marker
func test_first_spawn_fallback_in_scene() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = _stalker_of(scene)
	GameState.mark_clue_found()
	_place_player(scene, 40.0)
	scene.call("advance_chase_start", 0.0)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.CHASING)
	var farthest: Vector3 = Vector3.ZERO
	var best: float = -1.0
	for marker: Node3D in _markers(GROUP_SPAWN):
		var dist: float = absf(marker.global_position.x - 40.0)
		if dist > best:
			best = dist
			farthest = marker.global_position
	assert_float(stalker.global_position.x).is_equal_approx(farthest.x, 0.001)

	var far_scene: Control = await _restart_scene(scene)
	var far_stalker: Stalker = _stalker_of(far_scene)
	GameState.mark_clue_found()
	_place_player(far_scene, 57.0)
	far_scene.call("notify_note_closed")
	_advance_start(far_scene, StalkerLogic.CHASE_START_DELAY_S)
	assert_int(far_stalker.get_state()).is_equal(StalkerLogic.State.CHASING)
	assert_float(far_stalker.global_position.x).is_equal_approx(FIRST_SPAWN_X, 0.001)


# ==================================================================================================
# Lit relocation, speed and footsteps (Task 12.3)
# ==================================================================================================


# Feature: stalker-enemy, Smoke case 14.11: continuous light hides the stalker, then it returns
func test_lit_relocates_and_hides() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = await _start_chase_facing_west(scene, true)
	assert_float(AudioManager.get_stalker_speed()).is_equal(StalkerLogic.CHASE_SPEED)

	_tick_in_beam(stalker, 7)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.CHASING)
	assert_bool(stalker.visible).is_true()
	assert_float(stalker.get_lit_timer()).is_greater(0.0)
	_tick_in_beam(stalker, 1)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.RELOCATING)
	assert_bool(stalker.visible).is_false()
	assert_float(AudioManager.get_stalker_speed()).is_equal(0.0)

	for i: int in range(28):
		_step(stalker, TICK_S)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.RELOCATING)
	assert_bool(stalker.visible).is_false()
	for i: int in range(4):
		if stalker.get_state() == StalkerLogic.State.CHASING:
			break
		_step(stalker, TICK_S)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.CHASING)
	assert_bool(stalker.visible).is_true()
	assert_float(AudioManager.get_stalker_speed()).is_equal(StalkerLogic.CHASE_SPEED)
	var player_x: float = _player_of(scene).global_position.x
	assert_bool(stalker.global_position.x < player_x).is_true()
	assert_bool(
		player_x - stalker.global_position.x >= StalkerLogic.SPAWN_MIN_DISTANCE_M
	).is_true()
	var on_marker: bool = false
	for marker: Node3D in _markers(GROUP_SPAWN):
		if absf(marker.global_position.x - stalker.global_position.x) < 0.001:
			on_marker = true
	assert_bool(on_marker).is_true()


# Feature: stalker-enemy, Smoke case 14.11: with the light off the stalker never relocates
func test_light_off_never_relocates() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = await _start_chase_facing_west(scene, false)
	assert_bool(_light_of(_player_of(scene)).visible).is_false()
	_tick_in_beam(stalker, 60)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.CHASING)
	assert_bool(stalker.visible).is_true()
	assert_float(stalker.get_lit_timer()).is_equal(0.0)


# Feature: stalker-enemy, Smoke case 14.11: the light leaving the stalker resets the timer
func test_light_leaving_resets_timer() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = await _start_chase_facing_west(scene, true)
	var player: Player = _player_of(scene)
	_tick_in_beam(stalker, 5)
	assert_float(stalker.get_lit_timer()).is_greater(0.4)
	player.rotation.y = EAST_YAW
	_tick_in_beam(stalker, 1)
	assert_float(stalker.get_lit_timer()).is_equal(0.0)
	player.rotation.y = WEST_YAW
	_tick_in_beam(stalker, 7)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.CHASING)
	assert_bool(stalker.visible).is_true()


# Feature: stalker-enemy, Smoke case 14.17: the speed is non-zero only while CHASING
func test_speed_per_state() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = _stalker_of(scene)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.DORMANT)
	assert_float(AudioManager.get_stalker_speed()).is_equal(0.0)

	stalker = await _start_chase_facing_west(scene, true)
	assert_float(StalkerLogic.CHASE_SPEED).is_greater(0.0)
	assert_float(AudioManager.get_stalker_speed()).is_equal(StalkerLogic.CHASE_SPEED)
	_tick_in_beam(stalker, 8)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.RELOCATING)
	assert_float(AudioManager.get_stalker_speed()).is_equal(0.0)
	for i: int in range(33):
		_step(stalker, TICK_S)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.CHASING)
	assert_float(AudioManager.get_stalker_speed()).is_equal(StalkerLogic.CHASE_SPEED)

	var player: Player = _player_of(scene)
	stalker.global_position = player.global_position + Vector3(-0.5, 0.0, 0.0)
	_step(stalker, TICK_S)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.CAUGHT)
	assert_float(AudioManager.get_stalker_speed()).is_equal(0.0)

	var ended_scene: Control = await _restart_scene(scene)
	var ended_stalker: Stalker = _stalker_of(ended_scene)
	_place_player(ended_scene, LIT_PLAYER_X)
	GameState.mark_clue_found()
	ended_scene.call("advance_chase_start", 0.0)
	assert_float(AudioManager.get_stalker_speed()).is_equal(StalkerLogic.CHASE_SPEED)
	ended_stalker.end_chase()
	assert_int(ended_stalker.get_state()).is_equal(StalkerLogic.State.ENDED)
	assert_float(AudioManager.get_stalker_speed()).is_equal(0.0)


# Feature: stalker-enemy, Smoke case 14.17: ticking in the same state never sets the speed again
func test_speed_set_only_on_state_changes() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = await _start_chase_facing_west(scene, false)
	_place_player(scene, LIT_PLAYER_X)
	AudioManager.set_stalker_speed(1.2)
	for i: int in range(10):
		_step(stalker, TICK_S)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.CHASING)
	assert_float(AudioManager.get_stalker_speed()).is_equal(1.2)


# Feature: stalker-enemy, Smoke case 14.17: the first footstep sounds before the stalker can catch
func test_footsteps_before_catch() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = await _start_chase_facing_west(scene, false)
	var start_x: float = stalker.global_position.x
	assert_int(AudioManager.play_count(&"stalker_step")).is_equal(0)
	for i: int in range(3):
		_step(stalker, TICK_S)
	_step(stalker, 0.09)
	assert_int(AudioManager.play_count(&"stalker_step")).is_equal(0)
	_step(stalker, FIRST_STEP_S - 0.39)
	_step(stalker, FRAME_S)
	assert_int(AudioManager.play_count(&"stalker_step")).is_greater_equal(1)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.CHASING)
	var player_x: float = _player_of(scene).global_position.x
	var gap: float = player_x - stalker.global_position.x
	assert_bool(gap > StalkerLogic.CATCH_RADIUS_M).is_true()
	assert_bool(stalker.global_position.x > start_x).is_true()


# ==================================================================================================
# Catch (Task 12.4)
# ==================================================================================================


# Feature: stalker-enemy, Smoke case 14.12: the catch fades, disables the Player, restarts once
func test_catch_fades_and_restarts_once() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = await _start_chase_facing_west(scene, false)
	var caught_count: Array[int] = _count_signal(stalker.caught)
	var restart_count: Array[int] = _count_signal(Signal(scene, "restart_requested"))
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_catch_player(scene, stalker)

	assert_int(caught_count[0]).is_equal(1)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.CAUGHT)
	assert_bool(scene.call("is_caught") as bool).is_true()
	assert_int(_player_of(scene).process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	assert_int(Input.mouse_mode).is_equal(Input.MOUSE_MODE_VISIBLE)
	assert_bool(AudioManager.is_ending()).is_true()
	assert_bool(_hud_of(scene).is_catch_started()).is_true()
	assert_int(restart_count[0]).is_equal(0)

	# A repeated catch check and a repeated handler call add nothing.
	stalker.check_catch()
	scene.call("_on_stalker_caught")
	assert_int(caught_count[0]).is_equal(1)

	await get_tree().create_timer(StalkerLogic.CATCH_FADE_S + 0.3).timeout
	assert_int(restart_count[0]).is_equal(1)
	await get_tree().create_timer(CATCH_WAIT_S).timeout
	assert_int(restart_count[0]).is_equal(1)
	assert_bool(scene.is_inside_tree()).is_true()


# Feature: stalker-enemy, Smoke case 14.12: a second catch is latched and starts no second fade
func test_second_catch_does_nothing() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = await _start_chase_facing_west(scene, false)
	var restart_count: Array[int] = _count_signal(Signal(scene, "restart_requested"))
	_catch_player(scene, stalker)
	assert_bool(scene.call("is_caught") as bool).is_true()
	AudioManager.reset()
	scene.call("_on_stalker_caught")
	assert_bool(AudioManager.is_ending()).is_false()
	await get_tree().create_timer(StalkerLogic.CATCH_FADE_S + 0.3).timeout
	assert_int(restart_count[0]).is_equal(1)


# Feature: stalker-enemy, Smoke case 14.14: a catch after the ending started is ignored
func test_catch_ignored_after_ending() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = await _start_chase_facing_west(scene, false)
	var restart_count: Array[int] = _count_signal(Signal(scene, "restart_requested"))
	_place_player(scene, DOOR_PLAYER_X)
	GameState.mark_clue_found()
	assert_bool(scene.call("close_exit_door") as bool).is_true()
	scene.call("advance_door_sequence", DOOR_ENDING_S + 0.05)
	assert_bool(scene.call("is_ended") as bool).is_true()
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.ENDED)
	var ending_stamp: bool = AudioManager.is_ending()

	stalker.check_catch()
	scene.call("_on_stalker_caught")
	assert_bool(scene.call("is_caught") as bool).is_false()
	assert_bool(ending_stamp).is_true()
	assert_bool(_hud_of(scene).is_catch_started()).is_false()
	await get_tree().create_timer(StalkerLogic.CATCH_FADE_S + 0.3).timeout
	assert_int(restart_count[0]).is_equal(0)


# Feature: stalker-enemy, Smoke case 14.14: a catch after the door closed is impossible
func test_catch_ignored_after_door_closed() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = await _start_chase_facing_west(scene, false)
	var caught_count: Array[int] = _count_signal(stalker.caught)
	_place_player(scene, DOOR_PLAYER_X)
	GameState.mark_clue_found()
	assert_bool(scene.call("close_exit_door") as bool).is_true()
	_catch_player(scene, stalker)
	stalker.check_catch()
	scene.call("_on_stalker_caught")
	assert_int(caught_count[0]).is_equal(0)
	assert_bool(scene.call("is_caught") as bool).is_false()
	assert_bool(_hud_of(scene).is_catch_started()).is_false()
	assert_bool(AudioManager.is_ending()).is_false()


# Feature: stalker-enemy, Smoke case 14.14: the door cannot close after a catch
func test_door_ignored_after_catch() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = await _start_chase_facing_west(scene, false)
	_place_player(scene, DOOR_PLAYER_X)
	GameState.mark_clue_found()
	stalker.global_position = Vector3(DOOR_PLAYER_X - 6.0, 0.0, 0.0)
	scene.call("_on_stalker_caught")
	assert_bool(scene.call("is_caught") as bool).is_true()
	assert_bool(scene.call("close_exit_door") as bool).is_false()
	assert_bool(scene.call("is_ended") as bool).is_false()
	assert_bool(scene.get("_door_closed") as bool).is_false()


# Feature: stalker-enemy, Smoke case 14.12: freeing the scene during the fade requests no restart
func test_free_scene_during_catch_fade() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = await _start_chase_facing_west(scene, false)
	var restart_count: Array[int] = _count_signal(Signal(scene, "restart_requested"))
	_catch_player(scene, stalker)
	assert_bool(scene.call("is_caught") as bool).is_true()
	scene.queue_free()
	await get_tree().create_timer(StalkerLogic.CATCH_FADE_S + 0.3).timeout
	assert_bool(is_instance_valid(scene)).is_false()
	assert_int(restart_count[0]).is_equal(0)


# ==================================================================================================
# ExitZone, restart and regression (Task 12.7)
# ==================================================================================================


func _exit_zone() -> Area3D:
	return get_tree().get_first_node_in_group(GROUP_EXIT_ZONE) as Area3D


## The placeholder marker that carries the one footstep emitter, or null when there is none.
func _placeholder_of_emitter() -> Node3D:
	var emitters: Array[Node] = get_tree().get_nodes_in_group(GROUP_STEP_EMITTER)
	if emitters.is_empty():
		return null
	return emitters[0].get_parent() as Node3D


## Press interact for one frame, run the scene's interact check inside that frame, release.
func _press_update_interact(scene: Control) -> void:
	Input.action_press(INTERACT_ACTION)
	scene.call("_update_interact")
	Input.action_release(INTERACT_ACTION)
	await get_tree().process_frame


## Nothing ended, nothing caught, the door open, the Player free, the stalker dormant.
func _assert_nothing_ended(scene: Control) -> void:
	assert_bool(scene.call("is_ended") as bool).is_false()
	assert_bool(scene.call("is_caught") as bool).is_false()
	assert_bool(AudioManager.is_ending()).is_false()
	assert_bool(_hud_of(scene).get("_ending_started") as bool).is_false()
	assert_bool(_hud_of(scene).is_catch_started()).is_false()
	assert_bool(_door_of(scene).is_closed()).is_false()
	assert_int(_player_of(scene).process_mode).is_not_equal(Node.PROCESS_MODE_DISABLED)
	assert_int(_stalker_of(scene).get_state()).is_equal(StalkerLogic.State.DORMANT)


# Feature: stalker-enemy, Smoke case 16.3: the exit zone only nudges and never ends the game
func test_exit_zone_only_nudges() -> void:
	var scene: Control = await _spawn_manual()
	var zone: Area3D = _exit_zone()
	assert_object(zone).is_not_null()
	var player: Player = _player_of(scene)
	var nudge: Label = _hud_label(scene, "ExitNudge")
	var stranger: Node3D = auto_free(Node3D.new())
	zone.body_entered.emit(stranger)
	assert_bool(nudge.visible).is_false()

	zone.body_entered.emit(player)
	assert_bool(nudge.visible).is_true()
	assert_str(nudge.text).is_equal(NUDGE_NO_CLUE)
	_assert_nothing_ended(scene)

	GameState.mark_clue_found()
	zone.body_entered.emit(player)
	assert_str(nudge.text).is_equal(NUDGE_CLUE)
	_assert_nothing_ended(scene)
	for i: int in range(3):
		await get_tree().process_frame
	_assert_nothing_ended(scene)


## The fresh-run state every restart must reach (Req 10.2, 10.5, 14.12, 14.14).
func _assert_fresh_scene(scene: Control) -> void:
	var stalker: Stalker = _stalker_of(scene)
	assert_object(stalker).is_not_null()
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.DORMANT)
	assert_bool(stalker.is_chase_started()).is_false()
	assert_bool(stalker.visible).is_false()
	assert_float(stalker.get_lit_timer()).is_equal(0.0)
	assert_float(AudioManager.get_stalker_speed()).is_equal(0.0)
	assert_bool(_chase_latched(scene)).is_false()
	assert_float(scene.get("_first_close_elapsed") as float).is_less(0.0)
	assert_float(scene.get("_door_clock") as float).is_less(0.0)
	assert_bool(scene.get("_door_closed") as bool).is_false()
	assert_bool(scene.call("is_caught") as bool).is_false()
	assert_bool(GameState.clue_found).is_false()
	assert_bool(_door_of(scene).is_closed()).is_false()
	_assert_nothing_ended(scene)
	assert_bool(AudioManager.is_running()).is_true()
	for bus_name: StringName in [AudioManager.BUS_AMBIENCE, AudioManager.BUS_SFX]:
		var index: int = AudioServer.get_bus_index(bus_name)
		assert_float(AudioServer.get_bus_volume_db(index)).is_equal(AudioManager.DEFAULT_BUS_DB)
	assert_int(get_tree().get_nodes_in_group(GROUP_EXIT_DOOR).size()).is_equal(1)
	assert_int(get_tree().get_nodes_in_group(GROUP_STEP_EMITTER).size()).is_equal(1)


## The one-time Atrium moment fires again in a fresh scene (the demo latch was reset).
func _assert_demo_available(scene: Control) -> void:
	var trigger: Area3D = get_tree().get_first_node_in_group(GROUP_ATRIUM) as Area3D
	assert_object(trigger).is_not_null()
	trigger.body_entered.emit(_player_of(scene))
	assert_float(AudioManager.get_stalker_speed()).is_equal(AudioManager.DEMO_SPEED)


# Feature: stalker-enemy, Smoke case 14.12: a restart after a catch and after an ending is clean
func test_simulated_restart_is_clean() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = await _start_chase_facing_west(scene, false)
	scene.call("notify_note_closed")
	_catch_player(scene, stalker)
	assert_bool(scene.call("is_caught") as bool).is_true()
	var old_stalker: Stalker = stalker

	var second: Control = await _restart_scene(scene)
	assert_bool(is_instance_valid(scene)).is_false()
	assert_bool(is_instance_valid(old_stalker)).is_false()
	_assert_fresh_scene(second)
	_assert_demo_available(second)

	var ended_stalker: Stalker = await _press_door_in_chase(second)
	second.call("advance_door_sequence", DOOR_ENDING_S + 0.05)
	assert_bool(second.call("is_ended") as bool).is_true()
	assert_bool(AudioManager.is_ending()).is_true()
	assert_int(ended_stalker.get_state()).is_equal(StalkerLogic.State.ENDED)

	var third: Control = await _restart_scene(second)
	assert_bool(is_instance_valid(second)).is_false()
	assert_bool(is_instance_valid(ended_stalker)).is_false()
	_assert_fresh_scene(third)
	_assert_demo_available(third)


# Feature: stalker-enemy, Smoke case 11.7: the Atrium demo plays once from the placeholder spot
func test_atrium_demo_plays_once_from_placeholder() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = _stalker_of(scene)
	var placeholder: Node3D = _placeholder_of_emitter()
	assert_object(placeholder).is_not_null()
	assert_vector(placeholder.global_position).is_equal(PLACEHOLDER_POS)
	var trigger: Area3D = get_tree().get_first_node_in_group(GROUP_ATRIUM) as Area3D
	trigger.body_entered.emit(_player_of(scene))
	assert_float(AudioManager.get_stalker_speed()).is_equal(AudioManager.DEMO_SPEED)
	for i: int in range(DEMO_STEPS):
		_step(stalker, TICK_S)
		assert_vector(placeholder.global_position).is_equal(PLACEHOLDER_POS)
	assert_int(AudioManager.play_count(&"stalker_step")).is_equal(AudioManager.DEMO_STEP_COUNT)
	assert_float(AudioManager.get_stalker_speed()).is_equal(0.0)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.DORMANT)
	assert_bool(stalker.visible).is_false()

	trigger.body_entered.emit(_player_of(scene))
	for i: int in range(DEMO_STEPS):
		_step(stalker, TICK_S)
	assert_int(AudioManager.play_count(&"stalker_step")).is_equal(AudioManager.DEMO_STEP_COUNT)
	assert_vector(placeholder.global_position).is_equal(PLACEHOLDER_POS)


# Feature: stalker-enemy, Smoke case 11.10: there is exactly one footstep emitter, the whole run
func test_single_footstep_emitter_through_chase() -> void:
	var scene: Control = await _spawn_manual()
	assert_int(get_tree().get_nodes_in_group(GROUP_STEP_EMITTER).size()).is_equal(1)
	var stalker: Stalker = await _start_chase_facing_west(scene, true)
	assert_int(get_tree().get_nodes_in_group(GROUP_STEP_EMITTER).size()).is_equal(1)
	var placeholder: Node3D = _placeholder_of_emitter()
	assert_object(placeholder).is_not_null()
	assert_float(placeholder.global_position.x).is_equal_approx(stalker.global_position.x, 0.001)
	_tick_in_beam(stalker, 8)
	for i: int in range(40):
		_step(stalker, TICK_S)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.CHASING)
	assert_float(placeholder.global_position.x).is_equal_approx(stalker.global_position.x, 0.001)
	assert_int(get_tree().get_nodes_in_group(GROUP_STEP_EMITTER).size()).is_equal(1)


# Feature: stalker-enemy, Smoke case 14.13: the flashlight toggle works beside a dormant stalker
func test_flashlight_toggle_still_works() -> void:
	var scene: Control = await _spawn_manual()
	var player: Player = _player_of(scene)
	var light: SpotLight3D = _light_of(player)
	assert_bool(light.visible).is_false()
	await _turn_light_on(player)
	assert_bool(light.visible).is_true()
	Input.action_press(FLASHLIGHT_ACTION)
	await get_tree().process_frame
	Input.action_release(FLASHLIGHT_ACTION)
	await get_tree().process_frame
	assert_bool(light.visible).is_false()
	assert_int(_stalker_of(scene).get_state()).is_equal(StalkerLogic.State.DORMANT)
	assert_bool(_stalker_of(scene).visible).is_false()


# Feature: stalker-enemy, Smoke case 14.10: the interact clue flow still works and starts the chase
func test_interact_clue_flow_still_works() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = _stalker_of(scene)
	var clue: Node3D = get_tree().get_first_node_in_group("clue") as Node3D
	var prompt: Label = _hud_label(scene, "InteractPrompt")
	_stand_at_clue(scene, clue)
	scene.call("_update_interact")
	assert_bool(prompt.visible).is_true()
	assert_str(prompt.text).is_equal(Day1Hud.PROMPT_READ_TEXT)

	await _press_update_interact(scene)
	assert_bool(_hud_of(scene).is_clue_open()).is_true()
	assert_bool(GameState.clue_found).is_true()
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.DORMANT)
	assert_float(scene.get("_first_close_elapsed") as float).is_less(0.0)

	await _press_update_interact(scene)
	assert_bool(_hud_of(scene).is_clue_open()).is_false()
	assert_float(scene.get("_first_close_elapsed") as float).is_equal(0.0)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.DORMANT)
	_advance_start(scene, StalkerLogic.CHASE_START_DELAY_S)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.CHASING)


# Feature: stalker-enemy, Smoke case 14.10: the clue_found_changed signal itself starts no chase
func test_clue_found_changed_starts_no_chase() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = _stalker_of(scene)
	_place_player(scene, CLUE_X)
	var seen: Array[bool] = []
	var on_changed: Callable = func(found: bool) -> void: seen.append(found)
	GameState.clue_found_changed.connect(on_changed)
	GameState.mark_clue_found()
	GameState.clue_found_changed.disconnect(on_changed)
	assert_array(seen).is_equal([true])
	_advance_start(scene, 10.0)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.DORMANT)
	assert_bool(stalker.is_chase_started()).is_false()
	assert_bool(_chase_latched(scene)).is_false()
	assert_bool(stalker.visible).is_false()
	assert_float(AudioManager.get_stalker_speed()).is_equal(0.0)
