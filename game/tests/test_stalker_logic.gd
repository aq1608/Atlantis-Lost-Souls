# gdlint: ignore=max-public-methods
# Feature: stalker-enemy — StalkerLogic property suite.
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible and replayable.
const FUZZER_SEED := 42
## Minimum fuzzer iterations per property test (500+ per the testing rule).
const FUZZER_ITERATIONS := 500
## Tolerance for float comparisons.
const EPSILON := 0.0001
## Largest frame time the steering rule allows (seconds).
const MAX_FRAME_S := 0.25
## Smallest fuzzed frame time (seconds), so the frame loops stay short.
const MIN_FRAME_S := 0.01
## Upper bound on simulated frames per iteration (0.75 s / 0.01 s = 75, with room to spare).
const MAX_FRAMES := 200
## Fuzzed enemy distances (m) and angles (degrees) from the camera.
const DIST_MIN := 0.5
const DIST_MAX := 20.0
const ANGLE_MAX := 90.0
## Values within this margin of a beam boundary are moved away, so float noise cannot flip them.
const BOUNDARY_MARGIN := 0.05
## Camera looks down -Z in these tests.
const FORWARD := Vector3(0.0, 0.0, -1.0)

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------


## Moves value to boundary + 2 * margin when it lies within margin of the boundary.
func _clear_of(value: float, boundary: float, margin: float) -> float:
	if absf(value - boundary) < margin:
		return boundary + margin * 2.0
	return value


## Point at distance dist metres from cam, angle_deg degrees away from FORWARD (horizontal).
func _enemy_at(cam: Vector3, dist: float, angle_deg: float) -> Vector3:
	return cam + FORWARD.rotated(Vector3.UP, deg_to_rad(angle_deg)) * dist


## Horizontal (x, z) distance between two points.
func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# ---------------------------------------------------------------------------
# is_lit (task 2.1)
# ---------------------------------------------------------------------------


# Feature: stalker-enemy, Property 1: Light off is never lit
## For any camera, forward, enemy position and beam, is_lit with the light off is false.
## Fuzzed, seed 42, 500 iterations.
func test_is_lit_light_off_never_lit(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var cam: Vector3 = Vector3(
		lerpf(-30.0, 30.0, fuzzer.next_value()),
		lerpf(-30.0, 30.0, fuzzer.next_value()),
		lerpf(-30.0, 30.0, fuzzer.next_value())
	)
	var fwd: Vector3 = Vector3(
		lerpf(-1.0, 1.0, fuzzer.next_value()),
		lerpf(-1.0, 1.0, fuzzer.next_value()),
		lerpf(-1.0, 1.0, fuzzer.next_value())
	)
	var enemy: Vector3 = cam + fwd * lerpf(0.0, 15.0, fuzzer.next_value())
	var rng: float = lerpf(0.0, 30.0, fuzzer.next_value())
	var half: float = lerpf(0.0, 180.0, fuzzer.next_value())
	assert_bool(StalkerLogic.is_lit(false, cam, fwd, enemy, rng, half)).is_false()
	assert_bool(StalkerLogic.is_lit(false, cam, fwd, cam, rng, half)).is_false()


# Feature: stalker-enemy, Property 2: Lit matches range and cone
## With the light on, an enemy built from a chosen distance and angle is lit when it is inside
## both the range and the cone, and not lit when it is outside either. Values within a small
## margin of a boundary are moved away. Fuzzed, seed 42, 500 iterations.
func test_is_lit_matches_range_and_cone(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var cam: Vector3 = Vector3(
		lerpf(-20.0, 20.0, fuzzer.next_value()), 1.6, lerpf(-20.0, 20.0, fuzzer.next_value())
	)
	var dist: float = _clear_of(
		lerpf(DIST_MIN, DIST_MAX, fuzzer.next_value()), StalkerLogic.BEAM_RANGE_M, BOUNDARY_MARGIN
	)
	var angle: float = _clear_of(
		lerpf(0.0, ANGLE_MAX, fuzzer.next_value()),
		StalkerLogic.BEAM_HALF_ANGLE_DEG,
		BOUNDARY_MARGIN
	)
	var enemy: Vector3 = _enemy_at(cam, dist, angle)
	var lit: bool = StalkerLogic.is_lit(
		true, cam, FORWARD, enemy, StalkerLogic.BEAM_RANGE_M, StalkerLogic.BEAM_HALF_ANGLE_DEG
	)
	var inside: bool = dist < StalkerLogic.BEAM_RANGE_M and angle < StalkerLogic.BEAM_HALF_ANGLE_DEG
	assert_bool(lit).is_equal(inside)


# Feature: stalker-enemy, Property 3: Lit result does not depend on the forward vector's length
## Scaling cam_forward by any positive factor gives the same is_lit result.
## Fuzzed, seed 42, 500 iterations.
func test_is_lit_scale_invariant_forward(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var cam: Vector3 = Vector3(
		lerpf(-20.0, 20.0, fuzzer.next_value()), 1.6, lerpf(-20.0, 20.0, fuzzer.next_value())
	)
	var dist: float = _clear_of(
		lerpf(DIST_MIN, DIST_MAX, fuzzer.next_value()), StalkerLogic.BEAM_RANGE_M, BOUNDARY_MARGIN
	)
	var angle: float = _clear_of(
		lerpf(0.0, ANGLE_MAX, fuzzer.next_value()),
		StalkerLogic.BEAM_HALF_ANGLE_DEG,
		BOUNDARY_MARGIN
	)
	var factor: float = lerpf(0.1, 100.0, fuzzer.next_value())
	var enemy: Vector3 = _enemy_at(cam, dist, angle)
	var base: bool = StalkerLogic.is_lit(
		true, cam, FORWARD, enemy, StalkerLogic.BEAM_RANGE_M, StalkerLogic.BEAM_HALF_ANGLE_DEG
	)
	var scaled: bool = StalkerLogic.is_lit(
		true,
		cam,
		FORWARD * factor,
		enemy,
		StalkerLogic.BEAM_RANGE_M,
		StalkerLogic.BEAM_HALF_ANGLE_DEG
	)
	assert_bool(scaled).is_equal(base)


## Edge cases: enemy at the camera, zero forward, exact range boundary, angles around the cone.
func test_is_lit_edge_cases() -> void:
	var cam: Vector3 = Vector3(5.0, 1.6, 3.0)
	var rng: float = StalkerLogic.BEAM_RANGE_M
	var half: float = StalkerLogic.BEAM_HALF_ANGLE_DEG
	# Enemy at the camera position: distance 0 is in range, the angle is defined as 0.
	assert_bool(StalkerLogic.is_lit(true, cam, FORWARD, cam, rng, half)).is_true()
	assert_bool(StalkerLogic.is_lit(false, cam, FORWARD, cam, rng, half)).is_false()
	# Zero forward reduces to the range test.
	var near: Vector3 = cam + Vector3(0.0, 0.0, 5.0)
	var far: Vector3 = cam + Vector3(0.0, 0.0, rng + 1.0)
	assert_bool(StalkerLogic.is_lit(true, cam, Vector3.ZERO, near, rng, half)).is_true()
	assert_bool(StalkerLogic.is_lit(true, cam, Vector3.ZERO, far, rng, half)).is_false()
	# Exactly on the range boundary (straight ahead) is lit, just beyond is not.
	var on_range: Vector3 = cam + FORWARD * rng
	var past_range: Vector3 = cam + FORWARD * (rng + 0.001)
	assert_bool(StalkerLogic.is_lit(true, cam, FORWARD, on_range, rng, half)).is_true()
	assert_bool(StalkerLogic.is_lit(true, cam, FORWARD, past_range, rng, half)).is_false()
	# Just inside and just outside the cone.
	var inside_cone: Vector3 = _enemy_at(cam, 6.0, half - 0.1)
	var outside_cone: Vector3 = _enemy_at(cam, 6.0, half + 0.1)
	assert_bool(StalkerLogic.is_lit(true, cam, FORWARD, inside_cone, rng, half)).is_true()
	assert_bool(StalkerLogic.is_lit(true, cam, FORWARD, outside_cone, rng, half)).is_false()
	# Directly behind the camera is never lit.
	var behind: Vector3 = cam - FORWARD * 5.0
	assert_bool(StalkerLogic.is_lit(true, cam, FORWARD, behind, rng, half)).is_false()


# ---------------------------------------------------------------------------
# advance_lit_timer and should_relocate (task 2.1)
# ---------------------------------------------------------------------------


# Feature: stalker-enemy, Property 4: The lit timer is never negative and is deterministic
## For any timer (including negative), delta (including negative) and lit flag, the result is at
## least 0 and an identical second call gives the identical result.
## Fuzzed, seed 42, 500 iterations.
func test_advance_lit_timer_never_negative_and_deterministic(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var timer: float = lerpf(-5.0, 5.0, fuzzer.next_value())
	var delta: float = lerpf(-1.0, 1.0, fuzzer.next_value())
	var lit: bool = fuzzer.next_value() >= 0.5
	var first: float = StalkerLogic.advance_lit_timer(timer, delta, lit)
	var second: float = StalkerLogic.advance_lit_timer(timer, delta, lit)
	assert_float(first).is_greater_equal(0.0)
	assert_bool(first == second).is_true()
	assert_float(StalkerLogic.advance_lit_timer(timer, delta, true)).is_greater_equal(0.0)
	assert_float(StalkerLogic.advance_lit_timer(timer, delta, false)).is_greater_equal(0.0)


# Feature: stalker-enemy, Property 5: Relocation happens exactly at the limit
## For any positive limit, a positive timer below the limit does not relocate, and a timer at or
## above the limit does. Fuzzed, seed 42, 500 iterations.
func test_should_relocate_exactly_at_limit(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var limit: float = lerpf(0.1, 3.0, fuzzer.next_value())
	var below: float = limit * lerpf(0.01, 0.99, fuzzer.next_value())
	var above: float = limit + lerpf(0.0, 2.0, fuzzer.next_value())
	assert_bool(StalkerLogic.should_relocate(below, limit)).is_false()
	assert_bool(StalkerLogic.should_relocate(limit, limit)).is_true()
	assert_bool(StalkerLogic.should_relocate(above, limit)).is_true()


# Feature: stalker-enemy, Property 6: Continuous light relocates within the limit plus one frame
## For any sequence of frame deltas (each at most 0.25 s) with the enemy continuously lit,
## should_relocate becomes true no earlier than LIT_LIMIT_S of accumulated light and no later
## than LIT_LIMIT_S plus one frame, which is inside 1.0 s. Fuzzed, seed 42, 500 iterations.
func test_continuous_light_relocates_within_one_second(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var timer: float = 0.0
	var elapsed: float = 0.0
	var relocated: bool = false
	for _frame: int in MAX_FRAMES:
		var delta: float = lerpf(MIN_FRAME_S, MAX_FRAME_S, fuzzer.next_value())
		var before: float = elapsed
		timer = StalkerLogic.advance_lit_timer(timer, delta, true)
		elapsed += delta
		if StalkerLogic.should_relocate(timer, StalkerLogic.LIT_LIMIT_S):
			relocated = true
			assert_float(before).is_less(StalkerLogic.LIT_LIMIT_S)
			assert_float(elapsed).is_greater_equal(StalkerLogic.LIT_LIMIT_S - EPSILON)
			assert_float(elapsed).is_less_equal(StalkerLogic.LIT_LIMIT_S + MAX_FRAME_S + EPSILON)
			assert_float(elapsed).is_less_equal(1.0 + EPSILON)
			break
	assert_bool(relocated).is_true()


# Feature: stalker-enemy, Property 7: No light, no relocation
## For any starting timer, any limit and any sequence of unlit frames, should_relocate is never
## true and the timer is 0 after every frame. Fuzzed, seed 42, 500 iterations.
func test_never_lit_never_relocates(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var timer: float = lerpf(0.0, 5.0, fuzzer.next_value())
	var limit: float = lerpf(-1.0, 2.0, fuzzer.next_value())
	for _frame: int in 20:
		var delta: float = lerpf(0.0, MAX_FRAME_S, fuzzer.next_value())
		timer = StalkerLogic.advance_lit_timer(timer, delta, false)
		assert_float(timer).is_equal(0.0)
		assert_bool(StalkerLogic.should_relocate(timer, limit)).is_false()
		assert_bool(StalkerLogic.should_relocate(timer, StalkerLogic.LIT_LIMIT_S)).is_false()


# Feature: stalker-enemy, Property 8: One unlit frame resets the lit timer
## After any run of lit frames, one unlit frame (any delta) sets the timer to 0, and the next lit
## frame starts again from that frame's delta alone. Fuzzed, seed 42, 500 iterations.
func test_one_unlit_frame_resets_timer(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var timer: float = 0.0
	var lit_frames: int = 1 + int(fuzzer.next_value() * 9.0)
	for _frame: int in lit_frames:
		var delta: float = lerpf(MIN_FRAME_S, MAX_FRAME_S, fuzzer.next_value())
		timer = StalkerLogic.advance_lit_timer(timer, delta, true)
	var gap: float = lerpf(0.0, MAX_FRAME_S, fuzzer.next_value())
	timer = StalkerLogic.advance_lit_timer(timer, gap, false)
	assert_float(timer).is_equal(0.0)
	var next_delta: float = lerpf(MIN_FRAME_S, MAX_FRAME_S, fuzzer.next_value())
	timer = StalkerLogic.advance_lit_timer(timer, next_delta, true)
	assert_float(timer).is_equal_approx(next_delta, EPSILON)
	assert_bool(StalkerLogic.should_relocate(timer, StalkerLogic.LIT_LIMIT_S)).is_false()


# ---------------------------------------------------------------------------
# step_toward (task 2.1)
# ---------------------------------------------------------------------------


# Feature: stalker-enemy, Property 9: step_toward never overshoots and never moves away
## For any position, target, speed and delta, the result keeps y, is never farther (horizontally)
## from the target than the start, moves no more than speed * delta and no more than the distance
## that was left. Fuzzed, seed 42, 500 iterations.
func test_step_toward_never_overshoots_or_retreats(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var pos: Vector3 = Vector3(
		lerpf(-50.0, 50.0, fuzzer.next_value()),
		lerpf(-3.0, 3.0, fuzzer.next_value()),
		lerpf(-50.0, 50.0, fuzzer.next_value())
	)
	var target: Vector3 = Vector3(
		lerpf(-50.0, 50.0, fuzzer.next_value()),
		lerpf(-3.0, 3.0, fuzzer.next_value()),
		lerpf(-50.0, 50.0, fuzzer.next_value())
	)
	var speed: float = lerpf(0.0, 10.0, fuzzer.next_value())
	var delta: float = lerpf(0.0, 1.0, fuzzer.next_value())
	var result: Vector3 = StalkerLogic.step_toward(pos, target, speed, delta)
	var before: float = _flat(pos, target)
	var after: float = _flat(result, target)
	var moved: float = _flat(result, pos)
	assert_float(result.y).is_equal(pos.y)
	assert_float(after).is_less_equal(before + EPSILON)
	assert_float(moved).is_less_equal(speed * delta + EPSILON)
	assert_float(moved).is_less_equal(before + EPSILON)


# Feature: stalker-enemy, Property 10: step_toward does nothing for zero or negative speed or delta
## For any position and target, a speed or delta at or below 0 returns the position unchanged,
## and so does a target that is already reached. Fuzzed, seed 42, 500 iterations.
func test_step_toward_no_op_cases(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var pos: Vector3 = Vector3(
		lerpf(-50.0, 50.0, fuzzer.next_value()),
		lerpf(-3.0, 3.0, fuzzer.next_value()),
		lerpf(-50.0, 50.0, fuzzer.next_value())
	)
	var target: Vector3 = Vector3(
		lerpf(-50.0, 50.0, fuzzer.next_value()), 0.0, lerpf(-50.0, 50.0, fuzzer.next_value())
	)
	var speed: float = lerpf(0.1, 10.0, fuzzer.next_value())
	var delta: float = lerpf(0.01, 1.0, fuzzer.next_value())
	assert_vector(StalkerLogic.step_toward(pos, target, 0.0, delta)).is_equal(pos)
	assert_vector(StalkerLogic.step_toward(pos, target, speed, 0.0)).is_equal(pos)
	assert_vector(StalkerLogic.step_toward(pos, target, -speed, delta)).is_equal(pos)
	assert_vector(StalkerLogic.step_toward(pos, target, speed, -delta)).is_equal(pos)
	var same_spot: Vector3 = Vector3(pos.x, target.y, pos.z)
	assert_vector(StalkerLogic.step_toward(pos, same_spot, speed, delta)).is_equal(pos)


# ---------------------------------------------------------------------------
# is_caught (task 2.1)
# ---------------------------------------------------------------------------


# Feature: stalker-enemy, Property 11: Catch is monotonic in distance, negative radius never catches
## For any non-negative radius and distances d1 <= d2 on the horizontal plane, a catch at d2
## implies a catch at d1 (height is ignored). A negative radius never catches.
## Fuzzed, seed 42, 500 iterations.
func test_is_caught_monotonic_and_negative_radius(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var radius: float = lerpf(0.0, 5.0, fuzzer.next_value())
	var dist_a: float = lerpf(0.0, 10.0, fuzzer.next_value())
	var dist_b: float = lerpf(0.0, 10.0, fuzzer.next_value())
	var height: float = lerpf(-5.0, 5.0, fuzzer.next_value())
	var player: Vector3 = Vector3(3.0, 1.6, -2.0)
	var near: float = minf(dist_a, dist_b)
	var far: float = maxf(dist_a, dist_b)
	var near_pos: Vector3 = Vector3(player.x - near, height, player.z)
	var far_pos: Vector3 = Vector3(player.x - far, -height, player.z)
	if StalkerLogic.is_caught(far_pos, player, radius):
		assert_bool(StalkerLogic.is_caught(near_pos, player, radius)).is_true()
	var negative: float = -lerpf(0.001, 5.0, fuzzer.next_value())
	assert_bool(StalkerLogic.is_caught(near_pos, player, negative)).is_false()
	assert_bool(StalkerLogic.is_caught(player, player, negative)).is_false()


## Edge cases: negative radius, exactly on the radius, zero distance, height ignored.
func test_is_caught_edge_cases() -> void:
	var player: Vector3 = Vector3(10.0, 1.6, 0.0)
	var radius: float = StalkerLogic.CATCH_RADIUS_M
	assert_bool(StalkerLogic.is_caught(player, player, -0.001)).is_false()
	assert_bool(StalkerLogic.is_caught(player, player, 0.0)).is_true()
	assert_bool(StalkerLogic.is_caught(player, player, radius)).is_true()
	var on_radius: Vector3 = Vector3(player.x - radius, 0.0, player.z)
	var past_radius: Vector3 = Vector3(player.x - radius - 0.01, 0.0, player.z)
	assert_bool(StalkerLogic.is_caught(on_radius, player, radius)).is_true()
	assert_bool(StalkerLogic.is_caught(past_radius, player, radius)).is_false()
	var overhead: Vector3 = Vector3(player.x, 50.0, player.z)
	assert_bool(StalkerLogic.is_caught(overhead, player, radius)).is_true()


# ---------------------------------------------------------------------------
# Named constants (task 2.1)
# ---------------------------------------------------------------------------


## The 18 named constants keep the design's values.
func test_named_constants() -> void:
	assert_float(StalkerLogic.LIT_LIMIT_S).is_equal(0.75)
	assert_float(StalkerLogic.CHASE_SPEED).is_equal(4.0)
	assert_float(StalkerLogic.CATCH_RADIUS_M).is_equal(1.2)
	assert_float(StalkerLogic.REAPPEAR_DELAY_S).is_equal(3.0)
	assert_float(StalkerLogic.SPAWN_MIN_DISTANCE_M).is_equal(15.0)
	assert_float(StalkerLogic.BEAM_RANGE_M).is_equal(12.0)
	assert_float(StalkerLogic.BEAM_HALF_ANGLE_DEG).is_equal(30.0)
	assert_float(StalkerLogic.CATCH_FADE_S).is_equal(1.0)
	assert_float(StalkerLogic.LIT_POINT_HEIGHT_M).is_equal(1.2)
	assert_float(StalkerLogic.CHASE_START_DELAY_S).is_equal(2.0)
	assert_float(StalkerLogic.CREW_ROOM_MIN_X).is_equal(47.0)
	assert_float(StalkerLogic.CREW_ROOM_MAX_X).is_equal(57.0)
	assert_float(StalkerLogic.CORRIDOR_B_MIN_X).is_equal(27.0)
	assert_float(StalkerLogic.CORRIDOR_B_MAX_X).is_equal(47.0)
	assert_float(StalkerLogic.CORRIDOR_C_MIN_X).is_equal(57.0)
	assert_float(StalkerLogic.CORRIDOR_C_MAX_X).is_equal(82.0)
	assert_float(StalkerLogic.DOORWAY_Z_LIMIT_M).is_equal(0.9)
	assert_float(StalkerLogic.DOOR_CLEARANCE_M).is_equal(0.5)


# ---------------------------------------------------------------------------
# Relocation and first spawn helpers (task 2.2)
# ---------------------------------------------------------------------------


## Fuzzed value in [lo, hi].
func _next(fuzzer: Fuzzer, lo: float, hi: float) -> float:
	return lerpf(lo, hi, fuzzer.next_value())


## count points with x in [x_min, x_max], z in [-2, 2] and y 0.
func _random_points(fuzzer: Fuzzer, count: int, x_min: float, x_max: float) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for _i: int in count:
		points.append(Vector3(_next(fuzzer, x_min, x_max), 0.0, _next(fuzzer, -2.0, 2.0)))
	return points


## choose_relocation with the shipped distance and beam numbers.
func _relocate(candidates: Array[Vector3], cam: Vector3, roll: float) -> int:
	return StalkerLogic.choose_relocation(
		candidates,
		cam,
		FORWARD,
		StalkerLogic.SPAWN_MIN_DISTANCE_M,
		StalkerLogic.BEAM_RANGE_M,
		StalkerLogic.BEAM_HALF_ANGLE_DEG,
		roll
	)


## Markers on the x axis at the given x values (the shipped layout uses y 0, z 0).
func _markers_at(xs: Array[float]) -> Array[Vector3]:
	var markers: Array[Vector3] = []
	for x: float in xs:
		markers.append(Vector3(x, 0.0, 0.0))
	return markers


# ---------------------------------------------------------------------------
# choose_relocation (task 2.2)
# ---------------------------------------------------------------------------


# Feature: stalker-enemy, Property 12: Relocation chooses only eligible candidates behind the player
## When at least one candidate is behind the camera and at least min_distance away, the chosen
## candidate is behind the camera and at least min_distance away, so one at or ahead of the camera
## x is never chosen. Only the behind and distance halves are asserted, never the beam.
## Fuzzed, seed 42, 500 iterations.
func test_relocation_chooses_only_eligible_behind(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var cam: Vector3 = Vector3(_next(fuzzer, 30.0, 90.0), 1.6, _next(fuzzer, -3.0, 3.0))
	var count: int = 1 + int(fuzzer.next_value() * 7.0)
	var cands: Array[Vector3] = _random_points(fuzzer, count, 20.0, 95.0)
	var min_d: float = StalkerLogic.SPAWN_MIN_DISTANCE_M
	var fwd: Vector3 = Vector3(_next(fuzzer, -1.0, 1.0), 0.0, _next(fuzzer, -1.0, 1.0))
	var roll: float = _next(fuzzer, -0.5, 1.5)
	var idx: int = StalkerLogic.choose_relocation(
		cands, cam, fwd, min_d, StalkerLogic.BEAM_RANGE_M, StalkerLogic.BEAM_HALF_ANGLE_DEG, roll
	)
	assert_int(idx).is_between(0, count - 1)
	var any_eligible: bool = false
	for c: Vector3 in cands:
		if c.x < cam.x and _flat(c, cam) >= min_d:
			any_eligible = true
	if any_eligible:
		assert_float(cands[idx].x).is_less(cam.x)
		assert_float(_flat(cands[idx], cam)).is_greater_equal(min_d)


# Feature: stalker-enemy, Property 13: Relocation is deterministic, empty gives -1, no eligible
## gives the farthest west
## Equal inputs give the same index, an empty list gives -1, and when every candidate is ahead of
## the camera or too close, the chosen candidate has the smallest x of the list.
## Fuzzed, seed 42, 500 iterations.
func test_relocation_deterministic_empty_and_fallback(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var cam: Vector3 = Vector3(_next(fuzzer, 30.0, 90.0), 1.6, _next(fuzzer, -3.0, 3.0))
	var roll: float = _next(fuzzer, -0.5, 1.5)
	var empty: Array[Vector3] = []
	assert_int(_relocate(empty, cam, roll)).is_equal(-1)
	var count: int = 1 + int(fuzzer.next_value() * 7.0)
	var mixed: Array[Vector3] = _random_points(fuzzer, count, 20.0, 95.0)
	assert_int(_relocate(mixed, cam, roll)).is_equal(_relocate(mixed, cam, roll))
	var none: Array[Vector3] = []
	for _i: int in count:
		if fuzzer.next_value() < 0.5:
			none.append(Vector3(cam.x + _next(fuzzer, 0.0, 40.0), 0.0, _next(fuzzer, -3.0, 3.0)))
		else:
			none.append(Vector3(cam.x - _next(fuzzer, 0.0, 10.0), 0.0, cam.z))
	var idx: int = _relocate(none, cam, roll)
	assert_int(idx).is_between(0, count - 1)
	for c: Vector3 in none:
		assert_float(none[idx].x).is_less_equal(c.x)


# Feature: stalker-enemy, Property 14: Relocation selection is ordered and roll-monotonic
## With every candidate eligible, the index never decreases as the roll rises from 0 to 1, always
## names an array index, and spans the first to the last candidate.
## Fuzzed, seed 42, 500 iterations.
func test_relocation_roll_monotonic(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var cam: Vector3 = Vector3(_next(fuzzer, 60.0, 90.0), 1.6, _next(fuzzer, -2.0, 2.0))
	var count: int = 1 + int(fuzzer.next_value() * 7.0)
	var cands: Array[Vector3] = _random_points(fuzzer, count, 10.0, 40.0)
	var previous: int = -1
	for step: int in 21:
		var idx: int = _relocate(cands, cam, float(step) / 20.0)
		assert_int(idx).is_between(0, count - 1)
		assert_int(idx).is_greater_equal(previous)
		previous = idx
	assert_int(_relocate(cands, cam, 0.0)).is_equal(0)
	assert_int(_relocate(cands, cam, 1.0)).is_equal(count - 1)


## Examples: x equal to the camera x skipped, 14.9 m skipped, 15.0 m accepted, roll clamping, NaN
## roll as 0, empty gives -1, no eligible gives the lowest x (lowest index on a tie).
func test_choose_relocation_behind_min_and_fallback_examples() -> void:
	var cam: Vector3 = Vector3(50.0, 1.6, 0.0)
	var cands: Array[Vector3] = [Vector3(50.0, 0.0, 0.0), Vector3(35.1, 0.0, 0.0)]
	cands.append(Vector3(35.0, 0.0, 0.0))
	assert_int(_relocate(cands, cam, 0.0)).is_equal(2)
	assert_int(_relocate(cands, cam, 1.0)).is_equal(2)
	var ahead: Array[Vector3] = [Vector3(70.0, 0.0, 0.0), Vector3(20.0, 0.0, 0.0)]
	ahead.append(Vector3(30.0, 0.0, 0.0))
	for roll: float in [0.0, 0.5, 1.0]:
		assert_int(_relocate(ahead, cam, roll)).is_not_equal(0)
	assert_int(_relocate(ahead, cam, 0.0)).is_equal(1)
	assert_int(_relocate(ahead, cam, 1.0)).is_equal(2)
	assert_int(_relocate(ahead, cam, -3.0)).is_equal(1)
	assert_int(_relocate(ahead, cam, 7.0)).is_equal(2)
	assert_int(_relocate(ahead, cam, NAN)).is_equal(1)
	var empty: Array[Vector3] = []
	assert_int(_relocate(empty, cam, 0.5)).is_equal(-1)
	var none: Array[Vector3] = [Vector3(50.0, 0.0, 0.0), Vector3(40.0, 0.0, 0.0)]
	none.append(Vector3(40.0, 0.0, 1.0))
	assert_int(_relocate(none, cam, 0.9)).is_equal(1)
	var ahead_only: Array[Vector3] = [Vector3(60.0, 0.0, 0.0), Vector3(55.0, 0.0, 0.0)]
	assert_int(_relocate(ahead_only, cam, 0.0)).is_equal(1)


## Note B example, never a property: with min_distance (5) below the beam range, a candidate 6 m
## away inside the cone is rejected and one at the same distance outside the cone is accepted.
func test_choose_relocation_beam_rejects_when_min_distance_is_small() -> void:
	var cam: Vector3 = Vector3(50.0, 1.6, 0.0)
	var west: Vector3 = Vector3(-1.0, 0.0, 0.0)
	var in_cone: Vector3 = Vector3(44.0, 1.6, 0.0)
	var out_cone: Vector3 = Vector3(47.0, 1.6, 6.0 * sin(deg_to_rad(60.0)))
	var rng: float = StalkerLogic.BEAM_RANGE_M
	var half: float = StalkerLogic.BEAM_HALF_ANGLE_DEG
	assert_bool(StalkerLogic.is_lit(true, cam, west, in_cone, rng, half)).is_true()
	assert_bool(StalkerLogic.is_lit(true, cam, west, out_cone, rng, half)).is_false()
	var both: Array[Vector3] = [in_cone, out_cone]
	for roll: float in [0.0, 0.5, 1.0]:
		assert_int(StalkerLogic.choose_relocation(both, cam, west, 5.0, rng, half, roll)).is_equal(
			1
		)
	var reversed: Array[Vector3] = [out_cone, in_cone]
	assert_int(StalkerLogic.choose_relocation(reversed, cam, west, 5.0, rng, half, 1.0)).is_equal(0)
	var only_lit: Array[Vector3] = [in_cone]
	assert_int(StalkerLogic.choose_relocation(only_lit, cam, west, 5.0, rng, half, 0.5)).is_equal(0)


# ---------------------------------------------------------------------------
# chase_target (task 2.2)
# ---------------------------------------------------------------------------


# Feature: stalker-enemy, Property 16: The chase target stays inside the doorways and keeps x and y
## The target keeps the player's x and y. In Corridor B or C the z is within +/-0.9 and equals the
## player z when that is already inside. Elsewhere the target is the player position. Deterministic.
## Fuzzed, seed 42, 500 iterations.
func test_chase_target_clamps_in_corridors(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var stalker: Vector3 = Vector3(_next(fuzzer, 0.0, 110.0), 0.0, _next(fuzzer, -5.0, 5.0))
	var player: Vector3 = Vector3(
		_next(fuzzer, 0.0, 110.0), _next(fuzzer, 0.0, 3.0), _next(fuzzer, -6.0, 6.0)
	)
	var target: Vector3 = StalkerLogic.chase_target(stalker, player)
	assert_float(target.x).is_equal(player.x)
	assert_float(target.y).is_equal(player.y)
	assert_vector(StalkerLogic.chase_target(stalker, player)).is_equal(target)
	var limit: float = StalkerLogic.DOORWAY_Z_LIMIT_M
	var in_b: bool = stalker.x >= 27.0 and stalker.x <= 47.0
	var in_c: bool = stalker.x >= 57.0 and stalker.x <= 82.0
	if in_b or in_c:
		assert_float(target.z).is_between(-limit, limit)
		if absf(player.z) <= limit:
			assert_float(target.z).is_equal(player.z)
	else:
		assert_vector(target).is_equal(player)


## Examples: both ends of each corridor clamp, just outside does not, NaN x is unchanged.
func test_chase_target_boundary_examples() -> void:
	var far_left: Vector3 = Vector3(10.0, 1.6, 5.0)
	var far_right: Vector3 = Vector3(90.0, 1.6, -5.0)
	for x: float in [27.0, 47.0, 57.0, 82.0, 40.0, 70.0]:
		var stalker: Vector3 = Vector3(x, 0.0, 0.0)
		assert_vector(StalkerLogic.chase_target(stalker, far_left)).is_equal(
			Vector3(10.0, 1.6, 0.9)
		)
		assert_vector(StalkerLogic.chase_target(stalker, far_right)).is_equal(
			Vector3(90.0, 1.6, -0.9)
		)
	for x: float in [26.99, 47.01, 56.99, 82.01, 0.0, 52.0]:
		var stalker: Vector3 = Vector3(x, 0.0, 0.0)
		assert_vector(StalkerLogic.chase_target(stalker, far_left)).is_equal(far_left)
		assert_vector(StalkerLogic.chase_target(stalker, far_right)).is_equal(far_right)
	var inside: Vector3 = Vector3(10.0, 1.6, 0.3)
	assert_vector(StalkerLogic.chase_target(Vector3(30.0, 0.0, 0.0), inside)).is_equal(inside)
	assert_vector(StalkerLogic.chase_target(Vector3(NAN, 0.0, 0.0), far_left)).is_equal(far_left)


# ---------------------------------------------------------------------------
# choose_first_spawn (task 2.2)
# ---------------------------------------------------------------------------


# Feature: stalker-enemy, Property 17: The first spawn is the preferred marker when far enough,
## else a west marker, else the farthest
## Preferred marker when in range and far enough. Otherwise the nearest west marker that is far
## enough. Otherwise the farthest marker. Empty gives -1. Fuzzed, seed 42, 500 iterations.
func test_first_spawn_preferred_west_farthest(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var count: int = 1 + int(fuzzer.next_value() * 7.0)
	var markers: Array[Vector3] = _random_points(fuzzer, count, 20.0, 95.0)
	var preferred: int = int(_next(fuzzer, -2.0, float(count) + 2.0))
	var player: Vector3 = Vector3(_next(fuzzer, 20.0, 95.0), 1.6, _next(fuzzer, -2.0, 2.0))
	var min_d: float = _next(fuzzer, 0.0, 30.0)
	var empty: Array[Vector3] = []
	assert_int(StalkerLogic.choose_first_spawn(empty, preferred, player, min_d)).is_equal(-1)
	var idx: int = StalkerLogic.choose_first_spawn(markers, preferred, player, min_d)
	assert_int(idx).is_between(0, count - 1)
	if preferred >= 0 and preferred < count and _flat(markers[preferred], player) >= min_d:
		assert_int(idx).is_equal(preferred)
		return
	var chosen: Vector3 = markers[idx]
	var west_exists: bool = false
	for m: Vector3 in markers:
		if m.x < player.x and _flat(m, player) >= min_d:
			west_exists = true
			assert_bool(chosen.x < player.x and _flat(chosen, player) >= min_d).is_true()
			assert_float(m.x).is_less_equal(chosen.x)
	if not west_exists:
		for m: Vector3 in markers:
			assert_float(_flat(m, player)).is_less_equal(_flat(chosen, player) + EPSILON)


## Examples with the five shipped marker x values (29, 36, 62, 70, 78).
func test_choose_first_spawn_examples() -> void:
	var markers: Array[Vector3] = _markers_at([29.0, 36.0, 62.0, 70.0, 78.0])
	var min_d: float = StalkerLogic.SPAWN_MIN_DISTANCE_M
	var crew: Vector3 = Vector3(57.0, 1.6, 0.0)
	assert_int(StalkerLogic.choose_first_spawn(markers, 0, crew, min_d)).is_equal(0)
	# Player x 40: Spawn_B1 is only 11 m away, no west marker is far enough, so the farthest wins.
	var early: Vector3 = Vector3(40.0, 1.6, 0.0)
	assert_int(StalkerLogic.choose_first_spawn(markers, 0, early, min_d)).is_equal(4)
	# Player x 70, no preferred marker: the nearest far-enough west marker is Spawn_B2 (x 36).
	var late: Vector3 = Vector3(70.0, 1.6, 0.0)
	assert_int(StalkerLogic.choose_first_spawn(markers, -1, late, min_d)).is_equal(1)
	assert_int(StalkerLogic.choose_first_spawn(markers, 9, late, min_d)).is_equal(1)
	var empty: Array[Vector3] = []
	assert_int(StalkerLogic.choose_first_spawn(empty, 0, late, min_d)).is_equal(-1)
	# Exactly 15 m away counts as far enough: Spawn_B1 for a player at x 44.
	var edge: Vector3 = Vector3(44.0, 1.6, 0.0)
	assert_int(StalkerLogic.choose_first_spawn(markers, 0, edge, min_d)).is_equal(0)


# ---------------------------------------------------------------------------
# Layout and fog numbers (task 2.2)
# ---------------------------------------------------------------------------


## For a player anywhere east of x 44 the shipped markers (29, 36, 62, 70, 78) hold an eligible
## marker behind the player, and relocation picks one for every roll.
func test_relocation_has_west_marker_east_of_x44() -> void:
	var markers: Array[Vector3] = _markers_at([29.0, 36.0, 62.0, 70.0, 78.0])
	var min_d: float = StalkerLogic.SPAWN_MIN_DISTANCE_M
	for whole_x: int in range(44, 91):
		var cam: Vector3 = Vector3(float(whole_x), 1.6, 0.0)
		for roll: float in [0.0, 0.5, 1.0]:
			var idx: int = _relocate(markers, cam, roll)
			assert_int(idx).is_between(0, markers.size() - 1)
			assert_float(markers[idx].x).is_less(cam.x)
			assert_float(_flat(markers[idx], cam)).is_greater_equal(min_d)


## The fog far distance is within the spawn distance, so a spawn is hidden in the fog.
func test_fog_far_within_spawn_distance() -> void:
	var settings: PS1Settings = PS1Settings.new()
	assert_float(settings.fog_far).is_less_equal(StalkerLogic.SPAWN_MIN_DISTANCE_M)


# ---------------------------------------------------------------------------
# next_state (task 2.3)
# ---------------------------------------------------------------------------


# Feature: stalker-enemy, Property 15: The transition table is total, CAUGHT and ENDED are absorbing
## For any state and event (including out-of-range ints), the result is a valid state when the
## input state is valid, the input state when it is out of range, and CAUGHT and ENDED never
## change. ENDING_STARTED sends every other valid state to ENDED. Deterministic.
## Fuzzed, seed 42, 500 iterations.
func test_next_state_total_and_absorbing(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var state: int = int(_next(fuzzer, -3.0, 8.0))
	var event: int = int(_next(fuzzer, -3.0, 8.0))
	var result: int = StalkerLogic.next_state(state, event)
	assert_int(StalkerLogic.next_state(state, event)).is_equal(result)
	var valid: bool = state >= StalkerLogic.State.DORMANT and state <= StalkerLogic.State.ENDED
	if not valid:
		assert_int(result).is_equal(state)
		return
	assert_int(result).is_between(StalkerLogic.State.DORMANT, StalkerLogic.State.ENDED)
	if state == StalkerLogic.State.CAUGHT or state == StalkerLogic.State.ENDED:
		assert_int(result).is_equal(state)
	elif event == StalkerLogic.Event.ENDING_STARTED:
		assert_int(result).is_equal(StalkerLogic.State.ENDED)


## All 25 (state, event) pairs against a literal table. Rows are states in enum order (DORMANT,
## CHASING, RELOCATING, CAUGHT, ENDED), columns are events in enum order (CHASE_TRIGGERED,
## LIT_LIMIT_REACHED, REAPPEAR_ELAPSED, CAUGHT_PLAYER, ENDING_STARTED).
func test_next_state_truth_table() -> void:
	var dorm: int = StalkerLogic.State.DORMANT
	var chas: int = StalkerLogic.State.CHASING
	var relo: int = StalkerLogic.State.RELOCATING
	var caug: int = StalkerLogic.State.CAUGHT
	var ended: int = StalkerLogic.State.ENDED
	var expected: Array = [
		[chas, dorm, dorm, dorm, ended],
		[chas, relo, chas, caug, ended],
		[relo, relo, chas, relo, ended],
		[caug, caug, caug, caug, caug],
		[ended, ended, ended, ended, ended],
	]
	var cases: int = 0
	for state: int in 5:
		for event: int in 5:
			var row: Array = expected[state]
			assert_int(StalkerLogic.next_state(state, event)).is_equal(row[event])
			cases += 1
	assert_int(cases).is_equal(25)


## Out-of-range states come back unchanged for every event.
func test_next_state_out_of_range_unchanged() -> void:
	for state: int in [-100, -1, 5, 6, 99]:
		for event: int in 5:
			assert_int(StalkerLogic.next_state(state, event)).is_equal(state)


# ---------------------------------------------------------------------------
# has_left_crew_room and should_start_chase (task 2.3)
# ---------------------------------------------------------------------------


# Feature: stalker-enemy, Property 18: Chase start is a latch with a 2.0 s delay (left the room)
## Without the clue the result is always false. With the clue it is true exactly when the player
## x is below 47 or above 57 (47 and 57 are inside). A NaN x is false.
## Fuzzed, seed 42, 500 iterations.
func test_has_left_crew_room_property(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var x: float = _next(fuzzer, -20.0, 130.0)
	assert_bool(StalkerLogic.has_left_crew_room(false, x)).is_false()
	var inside: bool = x >= 47.0 and x <= 57.0
	assert_bool(StalkerLogic.has_left_crew_room(true, x)).is_equal(not inside)
	assert_bool(StalkerLogic.has_left_crew_room(true, x)).is_equal(
		StalkerLogic.has_left_crew_room(true, x)
	)


# Feature: stalker-enemy, Property 18: Chase start is a latch with a 2.0 s delay (timer)
## Already started is never true. Left the room is true at once. Otherwise it is true exactly when
## the elapsed time has reached 2.0 s, and false for a negative elapsed time. Deterministic and
## monotonic in elapsed: a later time never turns a true result false.
## Fuzzed, seed 42, 500 iterations.
func test_should_start_chase_latch_and_delay(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var first: float = _next(fuzzer, -5.0, 6.0)
	var later: float = first + _next(fuzzer, 0.0, 4.0)
	var left: bool = fuzzer.next_value() >= 0.5
	assert_bool(StalkerLogic.should_start_chase(first, left, true)).is_false()
	assert_bool(StalkerLogic.should_start_chase(first, true, false)).is_true()
	var result: bool = StalkerLogic.should_start_chase(first, false, false)
	assert_bool(StalkerLogic.should_start_chase(first, false, false)).is_equal(result)
	assert_bool(result).is_equal(first >= StalkerLogic.CHASE_START_DELAY_S)
	if first < 0.0:
		assert_bool(result).is_false()
	assert_bool(StalkerLogic.should_start_chase(NAN, left, false)).is_equal(left)
	if result:
		assert_bool(StalkerLogic.should_start_chase(later, false, false)).is_true()


## Examples at the 47 and 57 edges, with and without the clue.
func test_has_left_crew_room_boundaries() -> void:
	assert_bool(StalkerLogic.has_left_crew_room(true, 46.99)).is_true()
	assert_bool(StalkerLogic.has_left_crew_room(true, 57.01)).is_true()
	assert_bool(StalkerLogic.has_left_crew_room(true, 47.0)).is_false()
	assert_bool(StalkerLogic.has_left_crew_room(true, 57.0)).is_false()
	assert_bool(StalkerLogic.has_left_crew_room(true, 52.0)).is_false()
	assert_bool(StalkerLogic.has_left_crew_room(true, NAN)).is_false()
	for x: float in [0.0, 46.99, 47.0, 52.0, 57.0, 57.01, 100.0]:
		assert_bool(StalkerLogic.has_left_crew_room(false, x)).is_false()


## Examples around the 2.0 s delay, negative and NaN elapsed, leaving the room and the latch.
func test_should_start_chase_boundaries() -> void:
	assert_bool(StalkerLogic.should_start_chase(1.99, false, false)).is_false()
	assert_bool(StalkerLogic.should_start_chase(2.0, false, false)).is_true()
	assert_bool(StalkerLogic.should_start_chase(2.01, false, false)).is_true()
	assert_bool(StalkerLogic.should_start_chase(-1.0, false, false)).is_false()
	assert_bool(StalkerLogic.should_start_chase(NAN, false, false)).is_false()
	assert_bool(StalkerLogic.should_start_chase(0.0, true, false)).is_true()
	assert_bool(StalkerLogic.should_start_chase(-1.0, true, false)).is_true()
	assert_bool(StalkerLogic.should_start_chase(NAN, true, false)).is_true()
	assert_bool(StalkerLogic.should_start_chase(5.0, false, true)).is_false()
	assert_bool(StalkerLogic.should_start_chase(0.0, true, true)).is_false()


# ---------------------------------------------------------------------------
# can_close_door (task 2.3)
# ---------------------------------------------------------------------------


# Feature: stalker-enemy, Property 19: A door close needs every precondition
## For fuzzed booleans and a fuzzed player x, a true result implies the clue found, the player
## strictly beyond the clearance, no catch, the door aimed at, not closed and not ended. When all
## of those hold the result is true. Fuzzed, seed 42, 500 iterations.
func test_can_close_door_needs_every_precondition(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var clue: bool = fuzzer.next_value() >= 0.5
	var caught: bool = fuzzer.next_value() >= 0.5
	var aimed: bool = fuzzer.next_value() >= 0.5
	var closed: bool = fuzzer.next_value() >= 0.5
	var ended: bool = fuzzer.next_value() >= 0.5
	var door_x: float = _next(fuzzer, 70.0, 90.0)
	var x: float = door_x + _next(fuzzer, -3.0, 3.0)
	var result: bool = StalkerLogic.can_close_door(clue, x, door_x, caught, aimed, closed, ended)
	var beyond: bool = x > door_x + StalkerLogic.DOOR_CLEARANCE_M
	if result:
		assert_bool(clue).is_true()
		assert_bool(beyond).is_true()
		assert_bool(caught).is_false()
		assert_bool(aimed).is_true()
		assert_bool(closed).is_false()
		assert_bool(ended).is_false()
	if clue and beyond and not caught and aimed and not closed and not ended:
		assert_bool(result).is_true()
	assert_bool(StalkerLogic.can_close_door(true, x, door_x, false, true, false, false)).is_equal(
		beyond
	)
	assert_bool(StalkerLogic.can_close_door(false, x, door_x, false, true, false, false)).is_false()


## Exhaustive: five booleans (32) times three player x values (96 cases). Exactly one returns true:
## clue found, not caught, aimed at, door open, not ended, x 82.6. x equal to 82.5 is not allowed.
func test_can_close_door_truth_table() -> void:
	var door_x: float = 82.0
	var xs: Array[float] = [82.4, 82.5, 82.6]
	var cases: int = 0
	var true_cases: int = 0
	for mask: int in 32:
		var clue: bool = (mask & 1) != 0
		var caught: bool = (mask & 2) != 0
		var aimed: bool = (mask & 4) != 0
		var closed: bool = (mask & 8) != 0
		var ended: bool = (mask & 16) != 0
		for x_index: int in 3:
			var result: bool = StalkerLogic.can_close_door(
				clue, xs[x_index], door_x, caught, aimed, closed, ended
			)
			var is_the_one: bool = mask == 5 and x_index == 2
			if is_the_one:
				assert_bool(result).is_true()
				true_cases += 1
			else:
				assert_bool(result).is_false()
			cases += 1
	assert_int(cases).is_equal(96)
	assert_int(true_cases).is_equal(1)
	# The single allowed combination spelled out, and the strict boundary beside it.
	assert_bool(StalkerLogic.can_close_door(true, 82.6, 82.0, false, true, false, false)).is_true()
	assert_bool(StalkerLogic.can_close_door(true, 82.5, 82.0, false, true, false, false)).is_false()
	assert_bool(StalkerLogic.can_close_door(true, 82.4, 82.0, false, true, false, false)).is_false()
