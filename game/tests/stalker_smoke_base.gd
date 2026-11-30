# Feature: stalker-enemy, shared constants and helpers for the Stalker smoke suites (Task 12).
# Not a test_ file, so gdUnit4 does not collect it as a suite. test_stalker_smoke.gd and
# test_stalker_door_smoke.gd extend it.
extends GdUnitTestSuite

const SCENE_PATH := "res://lost_souls/level/day1_scene.tscn"
const INTERACT_ACTION := "interact"
const FLASHLIGHT_ACTION := "flashlight_toggle"
const GROUP_SPAWN := &"stalker_spawn"
const GROUP_FIRST_SPAWN := &"stalker_first_spawn"
const FIRST_SPAWN_X := 29.0
const CORRIDOR_B_RANGE := Vector2(27.0, 47.0)
const CORRIDOR_C_RANGE := Vector2(57.0, 82.0)
const MAX_STALKER_MESHES := 12
const FRAME_S := 1.0 / 60.0
const SWEEP_FIRST_X := 44
const SWEEP_LAST_X := 90
const EYE_HEIGHT_M := 1.6
const CLUE_X := 52.0
const STEP_EXACT_S := 0.25
const LIT_PLAYER_X := 70.0
const LIT_GAP_M := 9.0
const TICK_S := 0.1
const WEST_YAW := PI / 2.0
const EAST_YAW := -PI / 2.0
const FIRST_STEP_S := 0.40
const CATCH_WAIT_S := 1.3
const DOOR_PLAYER_X := 86.0
const DOOR_ENDING_S := 2.0
const DOOR_X := 82.0
const DOOR_AIM_X := 83.5
const DOOR_FAR_X := 88.0
const DOOR_WEST_X := 80.5
const EYE_OFFSET_M := 0.7
const SLAB_OPEN_Y := 4.0
const SLAB_BOTTOM_OPEN_Y := 2.5
const SLAB_HALF_HEIGHT_M := 1.5
const BAND_HEIGHT_M := 0.2
const OPENING_WIDTH_M := 2.0
const LIGHT_BUDGET_MAX := 6
const LIGHT_BUDGET_RADIUS_M := 10.0
const CAPSULE_TOP_Y := 1.8
const SLAB_CLOSED_Y := 1.5
const DOOR_STEP_S := 0.05
const DOOR_CLOSE_STEPS := 8
const DOOR_BANG_STEPS := 32


## GameState and AudioManager are autoloads, so their state carries over between tests.
func before_test() -> void:
	_reset_globals()


func after_test() -> void:
	_reset_globals()


func _reset_globals() -> void:
	GameState.reset()
	AudioManager.reset()
	Input.action_release(INTERACT_ACTION)
	Input.action_release(FLASHLIGHT_ACTION)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# ==================================================================================================
# Helpers
# ==================================================================================================


## Instance the Day 1 scene under the suite with auto_restart off, let it settle, and return it.
func _spawn_day1(with_card: bool = false, with_prologue: bool = false) -> Control:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	assert_object(packed).is_not_null()
	var scene: Control = auto_free(packed.instantiate()) as Control
	scene.set("auto_restart", false)
	scene.set("show_controls_card", with_card)
	scene.set("show_prologue", with_prologue)
	add_child(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	return scene


## Spawn the scene and take the real-time loops over: scene, stalker and AudioManager do not
## process by themselves, so a test drives every step explicitly. The RNG is fixed.
func _spawn_manual(with_card: bool = false, with_prologue: bool = false) -> Control:
	var scene: Control = await _spawn_day1(with_card, with_prologue)
	scene.set_process(false)
	var stalker: Stalker = _stalker_of(scene)
	stalker.set_process(false)
	stalker.seed_rng(42)
	AudioManager.set_process(false)
	return scene


## Simulate a restart without reload_current_scene(): free the old scene, build a fresh one.
func _restart_scene(
	old_scene: Control, with_card: bool = false, with_prologue: bool = false
) -> Control:
	old_scene.queue_free()
	await get_tree().process_frame
	return await _spawn_manual(with_card, with_prologue)


func _stalker_of(scene: Node) -> Stalker:
	return scene.get("_stalker") as Stalker


func _door_of(scene: Node) -> ExitDoor:
	return scene.get("_door") as ExitDoor


## The Player the scene mounted under PS1Viewport.content_root().
func _player_of(scene: Node) -> Player:
	var viewport: PS1Viewport = scene.get_node("PS1Viewport") as PS1Viewport
	return viewport.content_root().get_node_or_null("Player") as Player


func _flashlight_of(player: Player) -> Flashlight:
	return player.get_node("PitchPivot/Flashlight") as Flashlight


func _light_of(player: Player) -> SpotLight3D:
	return player.get_node("PitchPivot/Flashlight_Light") as SpotLight3D


## One stalker step paired with the matching AudioManager step.
func _step(stalker: Stalker, delta: float) -> void:
	stalker.tick(delta)
	AudioManager.advance(delta)


## Turn the light on through the Flashlight node with the real flashlight_toggle action.
func _turn_light_on(player: Player) -> void:
	var light: SpotLight3D = _light_of(player)
	if light.visible:
		return
	Input.action_press(FLASHLIGHT_ACTION)
	await get_tree().process_frame
	Input.action_release(FLASHLIGHT_ACTION)
	await get_tree().process_frame


## Markers of a group in tree order.
func _markers(group: StringName) -> Array[Node3D]:
	var result: Array[Node3D] = []
	for node: Node in get_tree().get_nodes_in_group(group):
		var marker: Node3D = node as Node3D
		if marker != null:
			result.append(marker)
	return result


## Put the Player at x on the corridor centreline, keeping its height.
func _place_player(scene: Control, x: float) -> void:
	var player: Player = _player_of(scene)
	assert_object(player).is_not_null()
	player.global_position = Vector3(x, player.global_position.y, 0.0)


## Advance the chase-start countdown by seconds in exactly representable 0.25 s steps.
func _advance_start(scene: Control, seconds: float) -> void:
	var steps: int = roundi(seconds / STEP_EXACT_S)
	for i: int in range(steps):
		scene.call("advance_chase_start", STEP_EXACT_S)


func _chase_latched(scene: Control) -> bool:
	return scene.get("_chase_started") as bool


## Latch the chase with the Player east of the Crew Room, facing west with the light on or off.
func _start_chase_facing_west(scene: Control, light_on: bool) -> Stalker:
	var stalker: Stalker = _stalker_of(scene)
	_place_player(scene, LIT_PLAYER_X)
	GameState.mark_clue_found()
	scene.call("advance_chase_start", 0.0)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.CHASING)
	var player: Player = _player_of(scene)
	player.rotation.y = WEST_YAW
	if light_on:
		await _turn_light_on(player)
		assert_bool(_light_of(player).visible).is_true()
	return stalker


## Keep the stalker LIT_GAP_M in front of the Player (inside the cone), then tick count times.
func _tick_in_beam(stalker: Stalker, count: int) -> void:
	for i: int in range(count):
		stalker.global_position = Vector3(LIT_PLAYER_X - LIT_GAP_M, 0.0, 0.0)
		_step(stalker, TICK_S)


func _hud_of(scene: Node) -> Day1Hud:
	return scene.get("_hud") as Day1Hud


## Latch a counter on a signal; the counter lives in a one-element array the lambda can mutate.
func _count_signal(sig: Signal) -> Array[int]:
	var counter: Array[int] = [0]
	sig.connect(func() -> void: counter[0] += 1)
	return counter


## Start the chase, then tick the stalker onto the Player so the real caught signal fires.
func _catch_player(scene: Control, stalker: Stalker) -> void:
	var player: Player = _player_of(scene)
	stalker.global_position = player.global_position + Vector3(-0.5, 0.0, 0.0)
	_step(stalker, TICK_S)


func _hud_label(scene: Node, label_name: String) -> Label:
	return _hud_of(scene).get_node(label_name) as Label


## Place the Player at x and aim the camera (yaw on the body, pitch on PitchPivot) at target.
func _place_and_aim(scene: Control, x: float, target: Vector3) -> void:
	_place_player(scene, x)
	_aim_at(_player_of(scene), target)


## Stand 1 m in front of the clue (it hangs on the z = -3.96 wall) and look at it.
func _stand_at_clue(scene: Control, clue: Node3D) -> void:
	var player: Player = _player_of(scene)
	var pos: Vector3 = clue.global_position
	player.global_position = Vector3(pos.x, player.global_position.y, pos.z + 1.0)
	_aim_at(player, pos)


func _aim_at(player: Player, target: Vector3) -> void:
	var from: Vector3 = player.global_position + Vector3(0.0, EYE_OFFSET_M, 0.0)
	var d: Vector3 = target - from
	player.rotation.y = atan2(-d.x, -d.z)
	var pivot: Node3D = player.get_node("PitchPivot") as Node3D
	pivot.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


## Real interact path: press the action, let one frame run the scene's _process, release.
func _press_interact_for_a_frame(scene: Control) -> void:
	scene.set_process(true)
	Input.action_press(INTERACT_ACTION)
	await get_tree().process_frame
	Input.action_release(INTERACT_ACTION)


## Chase running, clue found, Player at x 86: press the door and return the stalker.
func _press_door_in_chase(scene: Control) -> Stalker:
	var stalker: Stalker = await _start_chase_facing_west(scene, false)
	_place_player(scene, DOOR_PLAYER_X)
	GameState.mark_clue_found()
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.CHASING)
	assert_bool(scene.call("close_exit_door") as bool).is_true()
	return stalker


func _door_counts() -> Vector2i:
	return Vector2i(AudioManager.play_count(&"door_close"), AudioManager.play_count(&"door_bang"))
