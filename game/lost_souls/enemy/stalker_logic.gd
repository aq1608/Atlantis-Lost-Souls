class_name StalkerLogic
extends RefCounted
## Pure stalker rules. No scene, Input Map, autoload, clock, or random state, so gdUnit4 tests it
## headless. Mirrors interact_math.gd and audio_logic.gd.

enum State { DORMANT, CHASING, RELOCATING, CAUGHT, ENDED }
enum Event { CHASE_TRIGGERED, LIT_LIMIT_REACHED, REAPPEAR_ELAPSED, CAUGHT_PLAYER, ENDING_STARTED }

## Seconds of continuous light before the stalker vanishes. 0.75 plus one frame stays inside 1.0 s
## for any frame time up to 0.25 s (the steering rule "relocates within 1 second").
const LIT_LIMIT_S: float = 0.75
## Horizontal chase speed in m/s: above the player's walk 2.5, equal to the sprint 4.0. At 3.0 a
## walking player reached the door with the stalker 23 m back, inside the 15 m fog. At 4.0 the gap
## is about 13 m, so the stalker is seen coming out of the fog. A sprinter keeps the gap.
const CHASE_SPEED: float = 4.0
## Horizontal distance in metres at or below which the stalker catches the player.
const CATCH_RADIUS_M: float = 1.2
## Seconds the stalker stays hidden and silent during a relocation.
const REAPPEAR_DELAY_S: float = 3.0
## Smallest horizontal distance for a spawn. Equals PS1Settings.fog_far (15.0 by default,
## ps1_fog_far shader global), the distance at which the PS1 depth cueing is complete.
const SPAWN_MIN_DISTANCE_M: float = 15.0
## Flashlight reach in metres. Mirrors Flashlight.spot_range (12.0). Fallback only: the Stalker
## reads the real value from the Flashlight_Light node.
const BEAM_RANGE_M: float = 12.0
## Flashlight cone half-angle in degrees. Godot's SpotLight3D.spot_angle is already the half-angle.
## Mirrors Flashlight.spot_angle (30.0). Fallback only.
const BEAM_HALF_ANGLE_DEG: float = 30.0
## Seconds of the catch fade (screen and audio). Not Day1Hud.ENDING_FADE_SECONDS.
const CATCH_FADE_S: float = 1.0
## Height of the point used for the lit test, above the stalker origin (chest height).
const LIT_POINT_HEIGHT_M: float = 1.2
## Seconds between the first close of the note and the start of the chase.
const CHASE_START_DELAY_S: float = 2.0
## The Crew Room spans x 47 to 57. A player x outside that range counts as having left it.
const CREW_ROOM_MIN_X: float = 47.0
const CREW_ROOM_MAX_X: float = 57.0
## Corridor ranges along x in which the chase target z is clamped to the doorways.
const CORRIDOR_B_MIN_X: float = 27.0
const CORRIDOR_B_MAX_X: float = 47.0
const CORRIDOR_C_MIN_X: float = 57.0
const CORRIDOR_C_MAX_X: float = 82.0
## Largest |z| of the chase target inside a corridor. The doorways are 2.0 m wide (|z| < 1.0).
const DOORWAY_Z_LIMIT_M: float = 0.9
## The Player must stand more than this far beyond the door x before the door may close. The
## Player capsule radius is 0.4 m and the slab is 0.1 m thick, so at x 82.1 the Player stands in
## the doorway. With 0.5 the capsule edge is at x 82.1 or more, clear of the slab (x 81.95 to
## 82.05).
const DOOR_CLEARANCE_M: float = 0.5


## True iff the light is on, enemy_pos is within beam_range metres of cam_pos, and within
## beam_half_angle_deg degrees of cam_forward. Light off is never lit. No raycast, so walls do not
## block the light (accepted limitation). cam_forward is normalized by InteractMath.
static func is_lit(
	light_on: bool,
	cam_pos: Vector3,
	cam_forward: Vector3,
	enemy_pos: Vector3,
	beam_range: float,
	beam_half_angle_deg: float
) -> bool:
	if not light_on:
		return false
	return InteractMath.is_targetable(
		cam_pos, cam_forward, enemy_pos, beam_range, beam_half_angle_deg
	)


## Continuous-light timer. Unlit returns 0.0. Lit returns max(timer, 0) + max(delta, 0), so the
## result is never negative and a negative delta adds nothing.
static func advance_lit_timer(timer: float, delta: float, lit: bool) -> float:
	if not lit:
		return 0.0
	return maxf(timer, 0.0) + maxf(delta, 0.0)


## True iff the timer is above 0 and has reached the limit. A timer of 0 or less never relocates,
## whatever the limit, so an unlit stalker (timer 0) can never relocate because of light.
static func should_relocate(timer: float, limit: float) -> bool:
	if timer <= 0.0:
		return false
	return timer >= limit


## One horizontal step of speed * delta metres from pos toward target. Keeps pos.y. Returns the
## target horizontal position (with pos.y) when the step reaches or passes it, so it never
## overshoots. Returns pos unchanged for speed <= 0, delta <= 0 (or NaN), or an already-reached
## target.
static func step_toward(pos: Vector3, target: Vector3, speed: float, delta: float) -> Vector3:
	if not (speed > 0.0 and delta > 0.0):
		return pos
	var flat: Vector3 = Vector3(target.x - pos.x, 0.0, target.z - pos.z)
	var remaining: float = flat.length()
	if remaining <= 0.0:
		return pos
	var step: float = speed * delta
	if step >= remaining:
		return Vector3(target.x, pos.y, target.z)
	return pos + flat / remaining * step


## True iff catch_radius >= 0 and the horizontal (x, z) distance is at most catch_radius.
## A negative radius never catches. Distance 0 with radius 0 is a catch (at most, not below).
static func is_caught(pos: Vector3, player_pos: Vector3, catch_radius: float) -> bool:
	if catch_radius < 0.0:
		return false
	var flat: Vector2 = Vector2(pos.x - player_pos.x, pos.z - player_pos.z)
	return flat.length() <= catch_radius


## Index of the candidate selected by roll among the eligible ones.
## Eligible: the candidate is behind the camera (candidate x less than cam_pos x), its horizontal
## distance from cam_pos is at least min_distance, AND it is outside the beam (is_lit with the light
## taken as on). Eligible candidates keep their array order. The chosen position is
## floor(clamp(roll, 0, 1) * count), limited to count - 1. A NaN roll counts as 0.
## Returns -1 for an empty array. When nothing is eligible it returns the index of the candidate
## with the smallest x (the farthest west), the lowest index on equal x.
## NOTE: with the shipped numbers (min_distance 15 m, beam_range 12 m) the beam check never
## rejects anything, because every candidate at least 15 m away is already beyond the reach. It is
## kept so a later change of either number stays safe. No property test depends on it rejecting.
static func choose_relocation(
	candidates: Array[Vector3],
	cam_pos: Vector3,
	cam_forward: Vector3,
	min_distance: float,
	beam_range: float,
	beam_half_angle_deg: float,
	roll: float
) -> int:
	if candidates.is_empty():
		return -1
	var eligible: Array[int] = []
	for i: int in candidates.size():
		if _is_eligible(
			candidates[i], cam_pos, cam_forward, min_distance, beam_range, beam_half_angle_deg
		):
			eligible.append(i)
	if eligible.is_empty():
		return _farthest_west(candidates)
	var r: float = 0.0 if is_nan(roll) else clampf(roll, 0.0, 1.0)
	var pick: int = mini(int(floorf(r * float(eligible.size()))), eligible.size() - 1)
	return eligible[pick]


## Behind the camera (west), far enough (horizontal), and outside the beam.
static func _is_eligible(
	candidate: Vector3,
	cam_pos: Vector3,
	cam_forward: Vector3,
	min_distance: float,
	beam_range: float,
	beam_half_angle_deg: float
) -> bool:
	if candidate.x >= cam_pos.x:
		return false
	var flat: Vector2 = Vector2(candidate.x - cam_pos.x, candidate.z - cam_pos.z)
	if flat.length() < min_distance:
		return false
	return not is_lit(true, cam_pos, cam_forward, candidate, beam_range, beam_half_angle_deg)


## Index of the smallest x. The caller guarantees a non-empty array. Strict "<" keeps the lowest
## index.
static func _farthest_west(candidates: Array[Vector3]) -> int:
	var best: int = 0
	for i: int in range(1, candidates.size()):
		if candidates[i].x < candidates[best].x:
			best = i
	return best


## Index of the marker for the first appearance, or -1 for an empty array.
## 1. The preferred marker, when its horizontal distance from the player is at least min_distance.
## 2. Otherwise the nearest marker west of the player (marker x less than player x) that is at
##    least min_distance away. Nearest means the greatest x. The lowest index wins a tie.
## 3. Otherwise the marker with the greatest horizontal distance from the player (lowest index on
##    a tie).
static func choose_first_spawn(
	markers: Array[Vector3], preferred_index: int, player_pos: Vector3, min_distance: float
) -> int:
	if markers.is_empty():
		return -1
	if preferred_index >= 0 and preferred_index < markers.size():
		if _flat_distance(markers[preferred_index], player_pos) >= min_distance:
			return preferred_index
	var nearest_west: int = -1
	var farthest: int = 0
	for i: int in markers.size():
		var d: float = _flat_distance(markers[i], player_pos)
		if d > _flat_distance(markers[farthest], player_pos):
			farthest = i
		if markers[i].x < player_pos.x and d >= min_distance:
			if nearest_west == -1 or markers[i].x > markers[nearest_west].x:
				nearest_west = i
	return nearest_west if nearest_west != -1 else farthest


## Horizontal (x, z) distance between two points.
static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Point the stalker walks toward. While the stalker x is inside Corridor B (27 to 47) or Corridor C
## (57 to 82), both ends included, the target z is clamped to +/- DOORWAY_Z_LIMIT_M so the straight
## line uses the doorways. Elsewhere (Atrium, Crew Room, exit chamber, or a NaN x) the target is the
## player position unchanged. The x and y of the player are never changed.
static func chase_target(stalker_pos: Vector3, player_pos: Vector3) -> Vector3:
	var x: float = stalker_pos.x
	var in_b: bool = x >= CORRIDOR_B_MIN_X and x <= CORRIDOR_B_MAX_X
	var in_c: bool = x >= CORRIDOR_C_MIN_X and x <= CORRIDOR_C_MAX_X
	if not (in_b or in_c):
		return player_pos
	var z: float = clampf(player_pos.z, -DOORWAY_Z_LIMIT_M, DOORWAY_Z_LIMIT_M)
	return Vector3(player_pos.x, player_pos.y, z)


## True when the clue is found and the player x is outside the Crew Room (below 47 or above 57).
## x = 47 and x = 57 are still inside. Without the clue it is always false, so walking through the
## room before reading the note starts nothing.
static func has_left_crew_room(clue_found: bool, player_x: float) -> bool:
	if not clue_found:
		return false
	return player_x < CREW_ROOM_MIN_X or player_x > CREW_ROOM_MAX_X


## True when the chase should start now. first_close_elapsed is the seconds since the first close of
## the note, or a negative number (or NaN) when the note has not been closed yet.
## already_started wins over everything (latch). Leaving the room starts the chase at once.
static func should_start_chase(
	first_close_elapsed: float, left_crew_room: bool, already_started: bool
) -> bool:
	if already_started:
		return false
	if left_crew_room:
		return true
	if is_nan(first_close_elapsed) or first_close_elapsed < 0.0:
		return false
	return first_close_elapsed >= CHASE_START_DELAY_S


## True when the exit door may close: the clue is found, the player is clear on the chamber side
## (x strictly greater than door_x + DOOR_CLEARANCE_M, so the slab never drops through the capsule),
## the stalker has not caught the player, the door is aimed at, not already closed, and the ending
## has not started. At x just above 82.5 the player is still inside the 2.0 m prompt range of the
## slab. Lives here, not in GameStateLogic, because it takes the stalker's caught state and the
## file already holds the catch rules.
static func can_close_door(
	clue_found: bool,
	player_x: float,
	door_x: float,
	stalker_caught: bool,
	targetable: bool,
	door_closed: bool,
	ended: bool
) -> bool:
	if not clue_found or not targetable:
		return false
	if stalker_caught or door_closed or ended:
		return false
	return player_x > door_x + DOOR_CLEARANCE_M


## The only state transition function. CAUGHT and ENDED are absorbing. ENDING_STARTED (sent only by
## the door close) moves every other state to ENDED. Pairs not in the table return the input state,
## so a catch while DORMANT or RELOCATING and a second chase trigger are ignored. Takes and returns
## int (the design signature) so an out-of-range value returns the input unchanged.
static func next_state(state: int, event: int) -> int:
	if state < State.DORMANT or state > State.ENDED:
		return state
	if state == State.CAUGHT or state == State.ENDED:
		return state
	if event == Event.ENDING_STARTED:
		return State.ENDED
	if state == State.DORMANT and event == Event.CHASE_TRIGGERED:
		return State.CHASING
	if state == State.CHASING and event == Event.LIT_LIMIT_REACHED:
		return State.RELOCATING
	if state == State.CHASING and event == Event.CAUGHT_PLAYER:
		return State.CAUGHT
	if state == State.RELOCATING and event == Event.REAPPEAR_ELAPSED:
		return State.CHASING
	return state
