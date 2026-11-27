class_name Stalker
extends Node3D
## Day 1 stalker. Thin controller: owns the state, the lit timer, and the reappear countdown, and
## delegates every rule to StalkerLogic. Has no collision and no light. Moves the existing
## StalkerPlaceholder so the audio emitter follows. Calls AudioManager.set_stalker_speed only when
## the state changes. Day1Scene starts the chase through start_chase().

## Emitted once when the player is caught.
signal caught
## Emitted when the stalker reappears after a relocation.
signal relocated(spawn_position: Vector3)

const GROUP_SPAWN: StringName = &"stalker_spawn"
const GROUP_FIRST_SPAWN: StringName = &"stalker_first_spawn"
## Where the dormant stalker is parked: hidden and far below the level.
const PARK_POSITION: Vector3 = Vector3(0.0, -100.0, 0.0)

var _state: int = StalkerLogic.State.DORMANT
var _chase_started: bool = false
var _warned_no_spawns: bool = false
var _lit_timer: float = 0.0
var _reappear_left: float = 0.0
var _beam_range: float = StalkerLogic.BEAM_RANGE_M
var _beam_half_angle_deg: float = StalkerLogic.BEAM_HALF_ANGLE_DEG
var _spawns: Array[Vector3] = []
var _first_index: int = -1
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
# Cached references to nodes that belong to the Day 1 scene. They are freed with it, so every use
# goes through _alive(), which takes an untyped parameter because a freed instance cannot be passed
# to a typed Object parameter.
var _player: Node3D
var _camera: Camera3D
var _flash_light: SpotLight3D
var _placeholder: Node3D


func _ready() -> void:
	_rng.randomize()
	visible = false
	global_position = PARK_POSITION


func _process(delta: float) -> void:
	tick(delta)


## Wire the references once, after the Player is in the tree (Flashlight._ready has already set
## the light's range and angle). A null light or placeholder is allowed.
func bind(player: Node3D, camera: Camera3D, flash_light: SpotLight3D, placeholder: Node3D) -> void:
	_player = player
	_camera = camera
	_flash_light = flash_light
	_placeholder = placeholder
	if flash_light != null:
		_beam_range = flash_light.spot_range
		_beam_half_angle_deg = flash_light.spot_angle  # SpotLight3D.spot_angle is the half-angle


## Called by Day1Scene once, when StalkerLogic.should_start_chase says so. Latched: a second call
## does nothing. With no markers it warns once and stays DORMANT.
func start_chase() -> void:
	if _chase_started or not _alive(_player):
		return
	_read_spawn_markers()
	if _spawns.is_empty():
		_warn_no_spawns()
		return
	var index: int = StalkerLogic.choose_first_spawn(
		_spawns, _first_index, _player.global_position, StalkerLogic.SPAWN_MIN_DISTANCE_M
	)
	_chase_started = true
	_appear_at(_spawns[index])
	_apply_event(StalkerLogic.Event.CHASE_TRIGGERED)


## Called by Day1Scene when the door closes. Absorbing: the stalker hides and never emits caught.
func end_chase() -> void:
	_apply_event(StalkerLogic.Event.ENDING_STARTED)


## Catch test. The chasing step ends with it, and Day1Scene calls it first on a door press, so a
## catch in the same frame beats the door. Does nothing unless the state is CHASING.
func check_catch() -> void:
	if _state != StalkerLogic.State.CHASING or not _alive(_player):
		return
	if StalkerLogic.is_caught(
		global_position, _player.global_position, StalkerLogic.CATCH_RADIUS_M
	):
		_apply_event(StalkerLogic.Event.CAUGHT_PLAYER)


## One simulation step. _process calls it, and tests call it with a chosen delta after turning
## set_process(false) off the real-time call.
func tick(delta: float) -> void:
	match _state:
		StalkerLogic.State.CHASING:
			_tick_chasing(delta)
		StalkerLogic.State.RELOCATING:
			_tick_relocating(delta)


func get_state() -> int:
	return _state


func is_chase_started() -> bool:
	return _chase_started


func get_lit_timer() -> float:
	return _lit_timer


## Test seam: a fixed seed makes the relocation choice repeatable.
func seed_rng(value: int) -> void:
	_rng.seed = value


## One chasing frame: lit test, lit timer, relocate (wins over the catch), step, face, catch.
func _tick_chasing(delta: float) -> void:
	if not _refs_alive():
		return
	var lit: bool = _is_lit_now()
	_lit_timer = StalkerLogic.advance_lit_timer(_lit_timer, delta, lit)
	if StalkerLogic.should_relocate(_lit_timer, StalkerLogic.LIT_LIMIT_S):
		_apply_event(StalkerLogic.Event.LIT_LIMIT_REACHED)
		return
	var player_pos: Vector3 = _player.global_position
	var target: Vector3 = StalkerLogic.chase_target(global_position, player_pos)
	global_position = StalkerLogic.step_toward(
		global_position, target, StalkerLogic.CHASE_SPEED, delta
	)
	_face(player_pos)
	_follow_placeholder()
	check_catch()


## Counts the hidden time down with delta, then reappears at a spawn behind the player. A pick of
## -1 holds the stalker hidden and retries next frame.
func _tick_relocating(delta: float) -> void:
	_reappear_left = maxf(_reappear_left - maxf(delta, 0.0), 0.0)
	if _reappear_left > 0.0:
		return
	var index: int = _pick_index()
	if index < 0 or index >= _spawns.size():
		return
	var spot: Vector3 = _spawns[index]
	_appear_at(spot)
	_apply_event(StalkerLogic.Event.REAPPEAR_ELAPSED)
	relocated.emit(spot)


## Lit test for this frame. A missing light or camera means never lit.
func _is_lit_now() -> bool:
	if not _alive(_flash_light) or not _alive(_camera):
		return false
	var lit_point: Vector3 = global_position + Vector3(0.0, StalkerLogic.LIT_POINT_HEIGHT_M, 0.0)
	return StalkerLogic.is_lit(
		_flash_light.visible,
		_camera.global_position,
		_camera_forward(),
		lit_point,
		_beam_range,
		_beam_half_angle_deg
	)


## Index into _spawns chosen by StalkerLogic (behind the player, farthest-west fallback), or -1
## for no markers or a missing camera.
func _pick_index() -> int:
	if _spawns.is_empty() or not _alive(_camera):
		return -1
	var lifted: Array[Vector3] = []
	for spot: Vector3 in _spawns:
		lifted.append(spot + Vector3(0.0, StalkerLogic.LIT_POINT_HEIGHT_M, 0.0))
	return StalkerLogic.choose_relocation(
		lifted,
		_camera.global_position,
		_camera_forward(),
		StalkerLogic.SPAWN_MIN_DISTANCE_M,
		_beam_range,
		_beam_half_angle_deg,
		_rng.randf()
	)


## Camera look direction (-Z of its basis). Falls back to world forward when the camera is gone.
func _camera_forward() -> Vector3:
	if not _alive(_camera):
		return Vector3.FORWARD
	return -_camera.global_transform.basis.z


## Reads the marker group once into plain positions and finds the first-spawn index. Called only at
## chase start.
func _read_spawn_markers() -> void:
	_spawns.clear()
	_first_index = -1
	for node: Node in get_tree().get_nodes_in_group(GROUP_SPAWN):
		var marker: Node3D = node as Node3D
		if marker == null:
			continue
		if marker.is_in_group(GROUP_FIRST_SPAWN):
			_first_index = _spawns.size()
		_spawns.append(marker.global_position)


func _warn_no_spawns() -> void:
	if _warned_no_spawns:
		return
	_warned_no_spawns = true
	push_warning("Stalker: no markers in group 'stalker_spawn', the chase will not start")


## Puts the node and the audio placeholder at the spawn BEFORE the state change sets the speed.
func _appear_at(spot: Vector3) -> void:
	global_position = spot
	_follow_placeholder()
	if _alive(_player):
		_face(_player.global_position)


func _follow_placeholder() -> void:
	if _alive(_placeholder):
		_placeholder.global_position = global_position


## Turn toward the target on the horizontal plane. look_at needs a distinct point.
func _face(target: Vector3) -> void:
	var flat: Vector3 = Vector3(target.x, global_position.y, target.z)
	if flat.distance_to(global_position) > 0.05:
		look_at(flat, Vector3.UP)


## Untyped parameter: a freed instance cannot be passed to a typed Object parameter.
func _alive(node: Variant) -> bool:
	return is_instance_valid(node)


func _refs_alive() -> bool:
	return _alive(_player) and _alive(_camera)


## The only place _state is assigned. Zeroes the lit timer, sets visibility, arms the reappear
## countdown, updates the audio and emits caught (after the audio call).
func _apply_event(event: int) -> void:
	var previous: int = _state
	var next: int = StalkerLogic.next_state(previous, event)
	if next == previous:
		return
	_state = next
	_lit_timer = 0.0
	visible = next == StalkerLogic.State.CHASING or next == StalkerLogic.State.CAUGHT
	if next == StalkerLogic.State.RELOCATING:
		_reappear_left = StalkerLogic.REAPPEAR_DELAY_S
	_update_audio(previous, next)
	if next == StalkerLogic.State.CAUGHT:
		caught.emit()


## Only state changes that involve CHASING touch the speed. DORMANT to ENDED calls nothing, so an
## Atrium demo in progress is never cancelled, and nothing calls it per frame.
func _update_audio(previous: int, next: int) -> void:
	if next == StalkerLogic.State.CHASING:
		AudioManager.set_stalker_speed(StalkerLogic.CHASE_SPEED)
	elif previous == StalkerLogic.State.CHASING:
		AudioManager.set_stalker_speed(0.0)
