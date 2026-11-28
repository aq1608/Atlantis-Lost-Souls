# gdlint: ignore=max-public-methods
# Feature: stalker-enemy, headless smoke tests for the Exit_Door rules and timeline (Task 12).
extends "res://tests/stalker_smoke_base.gd"

# ==================================================================================================
# Door rules (Task 12.5)
# ==================================================================================================


# Feature: stalker-enemy, Smoke case 15.1: the door starts open with the slab above the ceiling
func test_door_starts_open() -> void:
	var scene: Control = await _spawn_manual()
	var door: ExitDoor = _door_of(scene)
	assert_object(door).is_not_null()
	assert_bool(door.is_closed()).is_false()
	assert_bool(scene.get("_door_closed") as bool).is_false()
	var slab: MeshInstance3D = door.get_node("Slab") as MeshInstance3D
	assert_float(slab.position.y).is_equal_approx(SLAB_OPEN_Y, 0.01)
	assert_float(slab.global_position.y - SLAB_HALF_HEIGHT_M).is_equal_approx(
		SLAB_BOTTOM_OPEN_Y, 0.01
	)
	assert_float(door.global_position.x).is_equal_approx(DOOR_X, 0.001)


# Feature: stalker-enemy, Smoke case 15.2: no clue, no close
func test_door_refuses_without_clue() -> void:
	var scene: Control = await _spawn_manual()
	_place_player(scene, DOOR_PLAYER_X)
	assert_bool(GameState.clue_found).is_false()
	assert_bool(scene.call("close_exit_door") as bool).is_false()
	assert_bool(_door_of(scene).is_closed()).is_false()


# Feature: stalker-enemy, Smoke case 15.3: the Player must be strictly east of door x + 0.5
func test_door_clearance_boundary() -> void:
	var scene: Control = await _spawn_manual()
	GameState.mark_clue_found()
	var door: ExitDoor = _door_of(scene)
	_place_player(scene, 82.4)
	assert_bool(scene.call("close_exit_door") as bool).is_false()
	_place_player(scene, 82.5)
	assert_bool(scene.call("close_exit_door") as bool).is_false()
	assert_bool(door.is_closed()).is_false()
	_place_player(scene, 82.6)
	assert_bool(scene.call("close_exit_door") as bool).is_true()
	assert_bool(door.is_closed()).is_true()


# Feature: stalker-enemy, Smoke case 15.4: a caught Player cannot close the door
func test_door_refuses_when_caught() -> void:
	var scene: Control = await _spawn_manual()
	GameState.mark_clue_found()
	_place_player(scene, DOOR_PLAYER_X)
	scene.call("_on_stalker_caught")
	assert_bool(scene.call("close_exit_door") as bool).is_false()
	assert_bool(_door_of(scene).is_closed()).is_false()


# Feature: stalker-enemy, Smoke case 15.5: the clue and the east side close it, and it locks
func test_door_closes_and_locks() -> void:
	var scene: Control = await _spawn_manual()
	var door: ExitDoor = _door_of(scene)
	var slab: MeshInstance3D = door.get_node("Slab") as MeshInstance3D
	GameState.mark_clue_found()
	_place_player(scene, DOOR_PLAYER_X)
	assert_bool(scene.call("close_exit_door") as bool).is_true()
	assert_bool(door.is_closed()).is_true()
	assert_bool(scene.call("close_exit_door") as bool).is_false()
	await get_tree().create_timer(ExitDoor.CLOSE_SECONDS + 0.2).timeout
	assert_float(slab.position.y).is_equal_approx(SLAB_CLOSED_Y, 0.01)
	door.close()
	await get_tree().process_frame
	assert_bool(door.is_closed()).is_true()
	assert_float(slab.position.y).is_equal_approx(SLAB_CLOSED_Y, 0.01)
	assert_bool(scene.call("close_exit_door") as bool).is_false()


# Feature: stalker-enemy, Smoke case 15.6: the real interact press aimed at the door closes it
func test_door_interact_press_closes_it() -> void:
	var scene: Control = await _spawn_manual()
	GameState.mark_clue_found()
	var door: ExitDoor = _door_of(scene)
	_place_and_aim(scene, DOOR_AIM_X, door.interact_point())
	await _press_interact_for_a_frame(scene)
	assert_bool(door.is_closed()).is_true()
	assert_bool(scene.get("_door_closed") as bool).is_true()


# Feature: stalker-enemy, Smoke case 15.6: looking away from the door does not close it
func test_door_interact_press_looking_away() -> void:
	var scene: Control = await _spawn_manual()
	GameState.mark_clue_found()
	var door: ExitDoor = _door_of(scene)
	_place_and_aim(scene, DOOR_AIM_X, door.interact_point())
	var player: Player = _player_of(scene)
	player.rotation.y += PI / 2.0
	await _press_interact_for_a_frame(scene)
	assert_bool(door.is_closed()).is_false()
	assert_bool(scene.get("_door_closed") as bool).is_false()


# Feature: stalker-enemy, Smoke case 15.6: west of the door (aimed, in range) it does not close
func test_door_interact_press_from_west() -> void:
	var scene: Control = await _spawn_manual()
	GameState.mark_clue_found()
	var door: ExitDoor = _door_of(scene)
	_place_and_aim(scene, DOOR_WEST_X, door.interact_point())
	assert_bool(scene.call("_door_targetable") as bool).is_true()
	await _press_interact_for_a_frame(scene)
	assert_bool(door.is_closed()).is_false()


# Feature: stalker-enemy, Smoke case 15.6: out of range (aimed, east of the door) it does not close
func test_door_interact_press_out_of_range() -> void:
	var scene: Control = await _spawn_manual()
	GameState.mark_clue_found()
	var door: ExitDoor = _door_of(scene)
	_place_and_aim(scene, DOOR_FAR_X, door.interact_point())
	assert_bool(scene.call("_door_targetable") as bool).is_false()
	assert_bool(scene.call("_door_allowed", true) as bool).is_true()
	await _press_interact_for_a_frame(scene)
	assert_bool(door.is_closed()).is_false()


# Feature: stalker-enemy, Smoke case 15.7: the prompt reads "[E] Close door" while closeable
func test_door_prompt_text() -> void:
	var scene: Control = await _spawn_manual()
	GameState.mark_clue_found()
	var door: ExitDoor = _door_of(scene)
	var prompt: Label = _hud_label(scene, "InteractPrompt")
	_place_and_aim(scene, DOOR_AIM_X, door.interact_point())
	scene.call("_update_interact")
	assert_bool(prompt.visible).is_true()
	assert_str(prompt.text).is_equal("[E] Close door")
	_player_of(scene).rotation.y += PI / 2.0
	scene.call("_update_interact")
	assert_bool(prompt.visible).is_false()


# Feature: stalker-enemy, Smoke case 15.11: the door is reachable from x 86, where the Player lands
func test_door_reachable_from_x86() -> void:
	var scene: Control = await _spawn_manual()
	GameState.mark_clue_found()
	var door: ExitDoor = _door_of(scene)
	var prompt: Label = _hud_label(scene, "InteractPrompt")
	_place_and_aim(scene, DOOR_PLAYER_X, Vector3(DOOR_X, 1.5, 0.0))
	var cam: Camera3D = scene.get("_camera") as Camera3D
	var dist: float = cam.global_position.distance_to(door.interact_point())
	print("MEASURED door camera distance at x 86: ", dist)
	assert_bool(scene.call("_door_targetable") as bool).is_true()
	scene.call("_update_interact")
	assert_bool(prompt.visible).is_true()
	assert_str(prompt.text).is_equal("[E] Close door")
	await _press_interact_for_a_frame(scene)
	assert_bool(door.is_closed()).is_true()


# Feature: stalker-enemy, Smoke case 15.11: x 85.9 (about 3.9 m) is inside the 4.0 m door range
func test_door_reachable_from_x85_9() -> void:
	var scene: Control = await _spawn_manual()
	GameState.mark_clue_found()
	var door: ExitDoor = _door_of(scene)
	var prompt: Label = _hud_label(scene, "InteractPrompt")
	_place_and_aim(scene, 85.9, Vector3(DOOR_X, 1.5, 0.0))
	scene.call("_update_interact")
	assert_bool(prompt.visible).is_true()
	assert_str(prompt.text).is_equal("[E] Close door")
	await _press_interact_for_a_frame(scene)
	assert_bool(door.is_closed()).is_true()


# Feature: stalker-enemy, Smoke case 15.11: x 84 is in range (old 2.0 m gone), x 88 is not
func test_door_range_is_four_metres() -> void:
	var scene: Control = await _spawn_manual()
	var door: ExitDoor = _door_of(scene)
	_place_and_aim(scene, 84.0, door.interact_point())
	assert_bool(scene.call("_door_targetable") as bool).is_true()
	_place_and_aim(scene, DOOR_FAR_X, door.interact_point())
	assert_bool(scene.call("_door_targetable") as bool).is_false()

# Feature: stalker-enemy, Smoke case 15.7: the clue prompt is unchanged near the clue
func test_clue_prompt_unchanged() -> void:
	var scene: Control = await _spawn_manual()
	var clue: Node3D = get_tree().get_first_node_in_group("clue") as Node3D
	assert_object(clue).is_not_null()
	var prompt: Label = _hud_label(scene, "InteractPrompt")
	_stand_at_clue(scene, clue)
	scene.call("_update_interact")
	assert_bool(prompt.visible).is_true()
	assert_str(prompt.text).is_equal(Day1Hud.PROMPT_READ_TEXT)
	assert_str(prompt.text).is_equal("[E] Read note")


# Feature: stalker-enemy, Smoke case 15.8: a catch in the same frame wins over the door
func test_door_and_catch_same_frame_resolves_to_catch() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = await _start_chase_facing_west(scene, false)
	_place_player(scene, DOOR_PLAYER_X)
	GameState.mark_clue_found()
	stalker.global_position = Vector3(DOOR_PLAYER_X - 0.5, 0.0, 0.0)
	assert_bool(0.5 <= StalkerLogic.CATCH_RADIUS_M).is_true()
	assert_bool(scene.call("close_exit_door") as bool).is_false()
	assert_bool(scene.call("is_caught") as bool).is_true()
	assert_bool(scene.get("_door_closed") as bool).is_false()
	assert_bool(_door_of(scene).is_closed()).is_false()


# Feature: stalker-enemy, Smoke case 15.9: the interact press near the clue still opens the note
func test_interact_near_clue_opens_note() -> void:
	var scene: Control = await _spawn_manual()
	var clue: Node3D = get_tree().get_first_node_in_group("clue") as Node3D
	_stand_at_clue(scene, clue)
	assert_bool(_hud_of(scene).is_clue_open()).is_false()
	Input.action_press(INTERACT_ACTION)
	scene.call("_update_interact")
	Input.action_release(INTERACT_ACTION)
	assert_bool(_hud_of(scene).is_clue_open()).is_true()
	assert_bool(GameState.clue_found).is_true()
	assert_bool(_door_of(scene).is_closed()).is_false()


# Feature: stalker-enemy, Smoke case 15.10: the exit nudge text follows the clue
func test_exit_nudge_text_in_zone() -> void:
	var scene: Control = await _spawn_manual()
	var zone: Area3D = scene.get("_exit_zone") as Area3D
	var player: Player = _player_of(scene)
	var nudge: Label = _hud_label(scene, "ExitNudge")
	zone.body_entered.emit(player)
	assert_str(nudge.text).is_equal(Day1Hud.EXIT_NUDGE_TEXT)
	GameState.mark_clue_found()
	zone.body_entered.emit(player)
	assert_str(nudge.text).is_equal("Close the door.")
	assert_bool(scene.call("is_ended") as bool).is_false()


# ==================================================================================================
# Door timeline (Task 12.6)
# ==================================================================================================


# Feature: stalker-enemy, Smoke case 14.24: the press ends the chase at once, nothing has played
func test_door_close_rules() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = await _press_door_in_chase(scene)
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.ENDED)
	assert_float(AudioManager.get_stalker_speed()).is_equal(0.0)
	assert_int(_player_of(scene).process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	assert_bool(scene.get("_door_closed") as bool).is_true()
	assert_bool(_door_of(scene).is_closed()).is_true()
	assert_object(_door_counts()).is_equal(Vector2i.ZERO)
	assert_bool(scene.call("is_ended") as bool).is_false()
	assert_bool(scene.call("close_exit_door") as bool).is_false()
	# Clearance (x 82.4 and 82.5 refuse, 82.6 allows) is covered by test_door_clearance_boundary.


# Feature: stalker-enemy, Smoke case 14.25: close then bang once each, the ending at 2.0 s
func test_door_timeline_order_and_timing() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = await _press_door_in_chase(scene)
	var first_close: int = -1
	var first_bang: int = -1
	for n: int in range(1, 42):
		scene.call("advance_door_sequence", DOOR_STEP_S)
		AudioManager.advance(DOOR_STEP_S)
		var counts: Vector2i = _door_counts()
		var ended: bool = scene.call("is_ended") as bool
		if first_close < 0 and counts.x > 0:
			first_close = n
		if first_bang < 0 and counts.y > 0:
			first_bang = n
		assert_int(counts.x).is_less_equal(1)
		assert_int(counts.y).is_less_equal(1)
		if n < DOOR_CLOSE_STEPS:
			assert_int(counts.x).is_equal(0)
		if n > DOOR_CLOSE_STEPS:
			assert_int(counts.x).is_equal(1)
		if n < DOOR_BANG_STEPS:
			assert_int(counts.y).is_equal(0)
		if n > DOOR_BANG_STEPS:
			assert_object(counts).is_equal(Vector2i(1, 1))
		if n < 40:
			assert_bool(ended).is_false()
			assert_bool(AudioManager.is_ending()).is_false()
		if n > 40:
			assert_bool(ended).is_true()
	assert_int(first_close).is_between(DOOR_CLOSE_STEPS, DOOR_CLOSE_STEPS + 1)
	assert_int(first_bang).is_between(DOOR_BANG_STEPS, DOOR_BANG_STEPS + 1)
	assert_int(first_close).is_less(first_bang)
	assert_bool(AudioManager.is_ending()).is_true()
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.ENDED)
	scene.call("advance_door_sequence", 1.0)
	assert_object(_door_counts()).is_equal(Vector2i(1, 1))


# Feature: stalker-enemy, Smoke case 14.25: one big step gives the same outcome as small steps
func test_door_timeline_single_big_step() -> void:
	var scene: Control = await _spawn_manual()
	await _press_door_in_chase(scene)
	assert_bool(scene.call("is_ended") as bool).is_false()
	scene.call("advance_door_sequence", DOOR_ENDING_S + 0.05)
	assert_object(_door_counts()).is_equal(Vector2i(1, 1))
	assert_bool(scene.call("is_ended") as bool).is_true()
	assert_bool(AudioManager.is_ending()).is_true()


# Feature: stalker-enemy, Smoke case 14.26: the stalker is gone and silent after the door press
func test_door_press_despawns_stalker() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = await _press_door_in_chase(scene)
	assert_bool(stalker.visible).is_false()
	assert_float(AudioManager.get_stalker_speed()).is_equal(0.0)
	var steps: int = AudioManager.play_count(&"stalker_step")
	for i: int in range(20):
		_step(stalker, TICK_S)
	assert_bool(stalker.visible).is_false()
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.ENDED)
	assert_int(AudioManager.play_count(&"stalker_step")).is_equal(steps)


# Feature: stalker-enemy, Smoke case 14.27: no catch, no fade and no restart during the wait
func test_no_catch_during_door_wait() -> void:
	var scene: Control = await _spawn_manual()
	var stalker: Stalker = await _press_door_in_chase(scene)
	var caught_count: Array[int] = _count_signal(stalker.caught)
	var restart_count: Array[int] = _count_signal(Signal(scene, "restart_requested"))
	_catch_player(scene, stalker)
	stalker.check_catch()
	scene.call("_on_stalker_caught")
	assert_int(caught_count[0]).is_equal(0)
	assert_bool(scene.call("is_caught") as bool).is_false()
	assert_bool(_hud_of(scene).is_catch_started()).is_false()
	assert_int(stalker.get_state()).is_equal(StalkerLogic.State.ENDED)
	assert_bool(scene.call("close_exit_door") as bool).is_false()

	scene.set_process(true)
	Input.action_press("ui_accept")
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release("ui_accept")
	scene.set_process(false)
	await get_tree().process_frame
	assert_int(restart_count[0]).is_equal(0)
	assert_bool(scene.call("is_ended") as bool).is_false()
	assert_bool(scene.is_inside_tree()).is_true()


# Feature: stalker-enemy, Smoke case 14.28: freeing the scene mid-wait leaves no later call
func test_free_scene_during_door_wait() -> void:
	var scene: Control = await _spawn_manual()
	await _press_door_in_chase(scene)
	var restart_count: Array[int] = _count_signal(Signal(scene, "restart_requested"))
	scene.call("advance_door_sequence", 1.0)
	var before: Vector2i = _door_counts()
	assert_object(before).is_equal(Vector2i(1, 0))
	scene.queue_free()
	for i: int in range(3):
		await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	assert_bool(is_instance_valid(scene)).is_false()
	assert_int(restart_count[0]).is_equal(0)
	assert_object(_door_counts()).is_equal(before)


# Feature: stalker-enemy, Smoke case 14.29: with the emitters gone the ending still fires at 2.0 s
func test_door_missing_files_still_ends_on_time() -> void:
	var scene: Control = await _spawn_manual()
	var door: ExitDoor = _door_of(scene)
	door.get_node("CloseEmitter").free()
	door.get_node("BangEmitter").free()
	await _press_door_in_chase(scene)
	for i: int in range(39):
		scene.call("advance_door_sequence", DOOR_STEP_S)
	assert_bool(scene.call("is_ended") as bool).is_false()
	assert_object(_door_counts()).is_equal(Vector2i.ZERO)
	scene.call("advance_door_sequence", 0.1)
	scene.call("advance_door_sequence", 0.1)
	assert_bool(scene.call("is_ended") as bool).is_true()
	assert_object(_door_counts()).is_equal(Vector2i.ZERO)
	assert_bool(AudioManager.is_ending()).is_true()


# ==================================================================================================
# Door visuals (Task 16.3, Requirement 17)
# ==================================================================================================


func _walk(node: Node, out: Array[Node]) -> void:
	out.append(node)
	for child: Node in node.get_children():
		_walk(child, out)


func _world_aabb(mesh: MeshInstance3D) -> AABB:
	return mesh.global_transform * mesh.get_aabb()


func _mesh_size(mesh: MeshInstance3D) -> Vector3:
	return (mesh.mesh as BoxMesh).size


func _albedo_of(mesh: MeshInstance3D) -> Color:
	var mat: ShaderMaterial = mesh.mesh.surface_get_material(0) as ShaderMaterial
	assert_object(mat).is_not_null()
	return mat.get_shader_parameter("albedo_color") as Color


## Distance from point to the closest point of the box.
func _distance_to_aabb(point: Vector3, box: AABB) -> float:
	var lo: Vector3 = box.position
	var hi: Vector3 = box.end
	var closest: Vector3 = Vector3(
		clampf(point.x, lo.x, hi.x), clampf(point.y, lo.y, hi.y), clampf(point.z, lo.z, hi.z)
	)
	return point.distance_to(closest)


# Feature: stalker-enemy, Smoke case 17.1: open pose, bottom edge 2.5, clearance over the capsule
func test_door_open_pose_and_clearance() -> void:
	var scene: Control = await _spawn_manual()
	var door: ExitDoor = _door_of(scene)
	var slab: MeshInstance3D = door.get_node("Slab") as MeshInstance3D
	assert_float(slab.position.y).is_equal_approx(SLAB_OPEN_Y, 0.001)
	var bottom: float = slab.global_position.y - SLAB_HALF_HEIGHT_M
	assert_float(bottom).is_equal_approx(SLAB_BOTTOM_OPEN_Y, 0.001)
	assert_float(bottom - CAPSULE_TOP_Y).is_greater_equal(0.7)
	assert_float(ExitDoor.OPEN_LIFT_M).is_equal_approx(SLAB_BOTTOM_OPEN_Y, 0.001)
	assert_float(ExitDoor.CLOSE_SECONDS).is_equal_approx(0.4, 0.001)


# Feature: stalker-enemy, Smoke case 17.4: the hazard band is a Slab child that follows it down
func test_hazard_band_follows_slab() -> void:
	var scene: Control = await _spawn_manual()
	var door: ExitDoor = _door_of(scene)
	var slab: MeshInstance3D = door.get_node("Slab") as MeshInstance3D
	var band: MeshInstance3D = slab.get_node_or_null("HazardBand") as MeshInstance3D
	assert_object(band).is_not_null()
	assert_object(band.get_parent()).is_same(slab)
	assert_float(_mesh_size(band).y).is_equal_approx(BAND_HEIGHT_M, 0.001)
	var mat: ShaderMaterial = band.mesh.surface_get_material(0) as ShaderMaterial
	assert_object(mat).is_not_null()
	var tex: Texture2D = mat.get_shader_parameter("albedo_texture") as Texture2D
	assert_object(tex).is_not_null()
	assert_bool(tex.resource_path.ends_with("hazard_stripe.png")).is_true()
	assert_int(tex.get_width()).is_less_equal(256)
	assert_int(tex.get_height()).is_less_equal(256)
	var local_before: Vector3 = band.position
	assert_float(band.global_position.y).is_equal_approx(SLAB_BOTTOM_OPEN_Y + 0.1, 0.01)
	door.close()
	await get_tree().create_timer(ExitDoor.CLOSE_SECONDS + 0.2).timeout
	assert_float(slab.position.y).is_equal_approx(SLAB_CLOSED_Y, 0.01)
	assert_float(band.global_position.y).is_equal_approx(0.1, 0.01)
	assert_object(band.position).is_equal(local_before)


# Feature: stalker-enemy, Smoke case 17.6: the frame is three visual meshes, 2.0 m apart, rust
func test_door_frame_is_visual_only() -> void:
	var scene: Control = await _spawn_manual()
	var door: ExitDoor = _door_of(scene)
	var nodes: Array[Node] = []
	_walk(door, nodes)
	for node: Node in nodes:
		assert_bool(node is CollisionObject3D).is_false()
		assert_bool(node is CollisionShape3D).is_false()
	var jamb_l: MeshInstance3D = door.get_node_or_null("Frame/JambL") as MeshInstance3D
	var jamb_r: MeshInstance3D = door.get_node_or_null("Frame/JambR") as MeshInstance3D
	var lintel: MeshInstance3D = door.get_node_or_null("Frame/Lintel") as MeshInstance3D
	assert_object(jamb_l).is_not_null()
	assert_object(jamb_r).is_not_null()
	assert_object(lintel).is_not_null()
	var inner_l: float = absf(jamb_l.global_position.z) - _mesh_size(jamb_l).z / 2.0
	var inner_r: float = absf(jamb_r.global_position.z) - _mesh_size(jamb_r).z / 2.0
	assert_float(inner_l).is_equal_approx(OPENING_WIDTH_M / 2.0, 0.01)
	assert_float(inner_r).is_equal_approx(OPENING_WIDTH_M / 2.0, 0.01)
	assert_float(_mesh_size(jamb_l).z).is_greater(0.2)
	var lintel_low: float = lintel.global_position.y - _mesh_size(lintel).y / 2.0
	assert_float(lintel_low).is_greater_equal(SLAB_BOTTOM_OPEN_Y + BAND_HEIGHT_M - 0.001)
	var slab: MeshInstance3D = door.get_node("Slab") as MeshInstance3D
	var rust: Color = _albedo_of(jamb_l)
	var wall: Color = _albedo_of(slab)
	assert_float(maxf(rust.r, maxf(rust.g, rust.b))).is_less_equal(0.35)
	assert_float(rust.r).is_greater(rust.b)
	assert_float(rust.r).is_less(wall.r)
	assert_object(_albedo_of(jamb_r)).is_equal(rust)
	assert_object(_albedo_of(lintel)).is_equal(rust)


# Feature: stalker-enemy, Smoke case 17.9: the door lamp is a red, shadowless, short-range omni
func test_door_lamp_properties() -> void:
	var scene: Control = await _spawn_manual()
	var door: ExitDoor = _door_of(scene)
	var lamp: OmniLight3D = door.get_node_or_null("DoorLamp") as OmniLight3D
	assert_object(lamp).is_not_null()
	assert_bool(door.is_ancestor_of(lamp)).is_true()
	assert_bool(lamp.shadow_enabled).is_false()
	assert_float(lamp.light_color.r).is_greater(lamp.light_color.g)
	assert_float(lamp.light_color.r).is_greater(lamp.light_color.b)
	assert_float(lamp.omni_range).is_less_equal(6.0)
	assert_float(lamp.global_position.x).is_less(82.0)
	assert_float(lamp.global_position.y).is_greater(CAPSULE_TOP_Y)


# Feature: stalker-enemy, Smoke case 17.10: no mesh near the door is reached by over 6 omnis
func test_light_budget_near_door() -> void:
	var scene: Control = await _spawn_manual()
	var door: ExitDoor = _door_of(scene)
	var level: Node = door.get_parent()
	var nodes: Array[Node] = []
	_walk(level, nodes)
	var lights: Array[OmniLight3D] = []
	for node: Node in nodes:
		if node is OmniLight3D:
			lights.append(node as OmniLight3D)
	var worst: int = 0
	var worst_name: String = ""
	for node: Node in nodes:
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		var box: AABB = _world_aabb(mesh)
		if absf(box.get_center().x - DOOR_X) > LIGHT_BUDGET_RADIUS_M:
			continue
		var count: int = 0
		for light: OmniLight3D in lights:
			if _distance_to_aabb(light.global_position, box) <= light.omni_range:
				count += 1
		if count > worst:
			worst = count
			worst_name = str(level.get_path_to(mesh))
	print("light budget: max %d omni lights on %s" % [worst, worst_name])
	assert_int(worst).override_failure_message(
		"max light count %d on mesh %s exceeds %d" % [worst, worst_name, LIGHT_BUDGET_MAX]
	).is_less_equal(LIGHT_BUDGET_MAX)
	var lamp: OmniLight3D = door.get_node("DoorLamp") as OmniLight3D
	var slab: MeshInstance3D = door.get_node("Slab") as MeshInstance3D
	var reach: float = _distance_to_aabb(lamp.global_position, _world_aabb(slab))
	assert_float(reach).is_less_equal(lamp.omni_range)


# Feature: stalker-enemy, Smoke case 17.12: the open slab stays in the 0.3 m wide gap
func test_open_slab_stays_in_gap() -> void:
	var scene: Control = await _spawn_manual()
	var door: ExitDoor = _door_of(scene)
	var slab: MeshInstance3D = door.get_node("Slab") as MeshInstance3D
	var box: AABB = _world_aabb(slab)
	assert_float(box.position.x).is_greater_equal(81.8)
	assert_float(box.end.x).is_less_equal(82.2)
	assert_float(maxf(absf(box.position.z), absf(box.end.z))).is_less_equal(1.1 + 0.001)
	assert_float(box.position.y).is_equal_approx(SLAB_BOTTOM_OPEN_Y, 0.001)