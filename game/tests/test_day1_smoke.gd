# Feature: sunken-ship-day-1 — headless smoke tests for the Day 1 scene (Task 11.1, Req 9).
extends GdUnitTestSuite

const SCENE_PATH := "res://lost_souls/level/day1_scene.tscn"
const INTERACT_ACTION := "interact"
const EXIT_POS := Vector3(86.0, 0.9, 0.0)


## GameState is an autoload, so its state carries over between tests. Reset it on both sides.
func before_test() -> void:
	GameState.reset()
	Input.action_release(INTERACT_ACTION)


func after_test() -> void:
	Input.action_release(INTERACT_ACTION)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameState.reset()
	AudioManager.reset()


## Instance the Day 1 scene under the test suite, let it settle, and return it.
func _spawn_scene() -> Control:
	var packed := load(SCENE_PATH) as PackedScene
	assert_object(packed).is_not_null()
	var scene: Control = auto_free(packed.instantiate()) as Control
	scene.set("auto_restart", false)
	scene.set("show_controls_card", false)
	scene.set("show_prologue", false)
	add_child(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	return scene


## DOOR_ENDING_DELAY_S read from the scene script, so the test follows the timeline.
func _ending_delay(scene: Node) -> float:
	var script := scene.get_script() as GDScript
	return script.get_script_constant_map()["DOOR_ENDING_DELAY_S"] as float


## The Player the scene mounted under PS1Viewport.content_root().
func _player_of(scene: Node) -> Player:
	var vp := scene.get_node("PS1Viewport") as PS1Viewport
	return vp.content_root().get_node_or_null("Player") as Player


# Feature: sunken-ship-day-1, Smoke: scene loads clean with Player and level mounted
func test_day1_scene_loads_clean() -> void:
	var scene: Control = await _spawn_scene()
	var vp := scene.get_node("PS1Viewport") as PS1Viewport
	var root: Node = vp.content_root()
	assert_object(root).is_not_null()
	assert_object(_player_of(scene)).is_not_null()
	assert_object(root.get_node_or_null("ShipInterior")).is_not_null()
	assert_bool(GameState.clue_found).is_false()
	assert_int(GameState.current_day).is_equal(1)


# Feature: sunken-ship-day-1, Smoke: Day 1 battery override reaches the Flashlight
func test_player_has_day1_battery() -> void:
	var scene: Control = await _spawn_scene()
	var player: Player = _player_of(scene)
	assert_object(player).is_not_null()
	var flashlight := player.get_node("PitchPivot/Flashlight") as Flashlight
	assert_object(flashlight).is_not_null()
	assert_float(flashlight.battery_full_seconds).is_equal(360.0)


# Feature: sunken-ship-day-1, Smoke: exit without the clue does not end the game
func test_exit_without_clue_does_not_end() -> void:
	var scene: Control = await _spawn_scene()
	var player: Player = _player_of(scene)
	var door := get_tree().get_first_node_in_group("exit_door") as ExitDoor
	assert_object(door).is_not_null()
	assert_bool(GameState.clue_found).is_false()
	player.global_position = EXIT_POS
	await get_tree().process_frame
	assert_bool(scene.call("close_exit_door")).is_false()
	await get_tree().process_frame
	assert_bool(scene.call("is_ended")).is_false()
	assert_bool(door.is_closed()).is_false()
	assert_int(player.process_mode).is_not_equal(Node.PROCESS_MODE_DISABLED)


# Feature: sunken-ship-day-1, Smoke: exit with the clue ends once and is idempotent
func test_exit_with_clue_ends_once() -> void:
	var scene: Control = await _spawn_scene()
	var player: Player = _player_of(scene)
	GameState.mark_clue_found()
	player.global_position = EXIT_POS
	scene.set_process(false)
	await get_tree().process_frame
	assert_bool(scene.call("close_exit_door")).is_true()
	scene.call("advance_door_sequence", _ending_delay(scene) + 0.05)
	assert_bool(scene.call("is_ended")).is_true()
	assert_int(player.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	assert_int(Input.mouse_mode).is_equal(Input.MOUSE_MODE_VISIBLE)

	assert_bool(scene.call("close_exit_door")).is_false()
	await get_tree().process_frame
	assert_bool(scene.call("is_ended")).is_true()
	assert_int(player.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	assert_bool(GameState.clue_found).is_true()


# Feature: sunken-ship-day-1, Smoke: real interact action near the clue marks it found
func test_interact_action_marks_clue() -> void:
	var scene: Control = await _spawn_scene()
	var player: Player = _player_of(scene)
	var clue := get_tree().get_first_node_in_group("clue") as Node3D
	assert_object(clue).is_not_null()
	# Stand 1.2 m from the clue on +Z side, yaw 0 so forward (-Z) faces it.
	player.global_position = Vector3(clue.global_position.x, 0.9, clue.global_position.z + 1.2)
	player.rotation.y = 0.0
	var pivot := player.get_node("PitchPivot") as Node3D
	pivot.rotation.x = 0.0
	await get_tree().process_frame
	assert_bool(GameState.clue_found).is_false()

	Input.action_press(INTERACT_ACTION)
	await get_tree().process_frame
	Input.action_release(INTERACT_ACTION)
	await get_tree().process_frame
	assert_bool(GameState.clue_found).is_true()
