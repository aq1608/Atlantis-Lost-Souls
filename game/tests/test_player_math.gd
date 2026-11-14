# Feature: first-person-controller — PlayerMath property suite.
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible and replayable.
const FUZZER_SEED := 42
## Minimum fuzzer iterations per property test (500+ per the testing rule).
const FUZZER_ITERATIONS := 500


# Feature: first-person-controller, Property 1: direction maps input onto the camera basis (zero Y).
## For any input.x, input.y in [-1, 1] and yaw in [-PI, PI], PlayerMath.direction maps the input
## onto the camera basis (forward = (-sin yaw, 0, -cos yaw), right = (cos yaw, 0, -sin yaw)); zero
## input gives Vector3.ZERO, non-zero gives the normalized combination. The Y component is always 0.
func test_direction_maps_input_onto_camera_basis(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var ix := lerpf(-1.0, 1.0, fuzzer.next_value())
	var iy := lerpf(-1.0, 1.0, fuzzer.next_value())
	var yaw := lerpf(-PI, PI, fuzzer.next_value())
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var expected := Vector3.ZERO
	if ix != 0.0 or iy != 0.0:
		expected = (right * ix + forward * iy).normalized()
	var actual := PlayerMath.direction(Vector2(ix, iy), yaw)
	assert_float(actual.x).is_equal_approx(expected.x, 1.0e-5)
	assert_float(actual.y).is_equal_approx(expected.y, 1.0e-5)
	assert_float(actual.z).is_equal_approx(expected.z, 1.0e-5)
	assert_float(absf(actual.y)).is_less_equal(1.0e-5)


# Feature: first-person-controller, Property 2: non-zero input is unit length.
## Any non-zero input produces a direction of length 1 (no faster diagonal). Fixed anchors verify
## the basis orientation: yaw 0 maps (0,1)->(0,0,-1) and (1,0)->(1,0,0);
## yaw PI/2 maps (0,1)->(-1,0,0).
## Anchor components use an abs tolerance so signed zero (yaw=PI/2 gives -0.0) compares cleanly.
func test_direction_nonzero_input_is_unit_length(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var ix := lerpf(-1.0, 1.0, fuzzer.next_value())
	var iy := lerpf(-1.0, 1.0, fuzzer.next_value())
	var yaw := lerpf(-PI, PI, fuzzer.next_value())
	if absf(ix) < 1.0e-6 and absf(iy) < 1.0e-6:
		ix = 1.0
	assert_float(PlayerMath.direction(Vector2(ix, iy), yaw).length()).is_equal_approx(1.0, 1.0e-5)
	_assert_direction_anchor(Vector2(0.0, 1.0), 0.0, Vector3(0.0, 0.0, -1.0))
	_assert_direction_anchor(Vector2(1.0, 0.0), 0.0, Vector3(1.0, 0.0, 0.0))
	_assert_direction_anchor(Vector2(0.0, 1.0), PI / 2.0, Vector3(-1.0, 0.0, 0.0))


## Asserts PlayerMath.direction matches an expected unit vector per component within 1e-5, using an
## abs tolerance so signed zero (e.g. -0.0 at yaw=PI/2) does not read as a mismatch.
func _assert_direction_anchor(input: Vector2, yaw: float, expected: Vector3) -> void:
	var actual := PlayerMath.direction(input, yaw)
	assert_float(absf(actual.x - expected.x)).is_less_equal(1.0e-5)
	assert_float(absf(actual.y - expected.y)).is_less_equal(1.0e-5)
	assert_float(absf(actual.z - expected.z)).is_less_equal(1.0e-5)


# Feature: first-person-controller, Property 3: zero input yields exactly the zero vector.
## For any yaw, PlayerMath.direction(Vector2.ZERO, yaw) returns exactly Vector3.ZERO (the impl
## short-circuits before normalize, which would yield NaN on a zero vector). Exact equality.
func test_direction_zero_input_is_zero_vector(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var yaw := lerpf(-PI, PI, fuzzer.next_value())
	assert_vector(PlayerMath.direction(Vector2.ZERO, yaw)).is_equal(Vector3.ZERO)


# Feature: first-person-controller, Property 4: clamp_pitch bounds.
## Example/edge test (not fuzzed): clamp_pitch pins to the default [-85, 85] and to a custom limit,
## and leaves in-range values untouched. Locks the look-pitch clamp used by the camera.
func test_clamp_pitch_bounds() -> void:
	assert_float(PlayerMath.clamp_pitch(90.0)).is_equal_approx(85.0, 1.0e-5)
	assert_float(PlayerMath.clamp_pitch(-90.0)).is_equal_approx(-85.0, 1.0e-5)
	assert_float(PlayerMath.clamp_pitch(85.0)).is_equal_approx(85.0, 1.0e-5)
	assert_float(PlayerMath.clamp_pitch(-85.0)).is_equal_approx(-85.0, 1.0e-5)
	assert_float(PlayerMath.clamp_pitch(10.0)).is_equal_approx(10.0, 1.0e-5)
	assert_float(PlayerMath.clamp_pitch(70.0, 60.0)).is_equal_approx(60.0, 1.0e-5)
	assert_float(PlayerMath.clamp_pitch(-70.0, 60.0)).is_equal_approx(-60.0, 1.0e-5)
	assert_float(PlayerMath.clamp_pitch(30.0, 60.0)).is_equal_approx(30.0, 1.0e-5)


# Feature: first-person-controller, Property 5: footstep accumulation conserves time.
## For accum in [0, 2], delta in [0, 3], interval in (0, 1], the remainder stays in [0, interval),
## steps_crossed equals floor((accum+delta)/interval), and accum+delta equals
## steps*interval + remainder.
## A fixed case (0.3, 1.4, 0.5) crosses 3 steps leaving remainder ~0.2.
func test_footstep_accumulate_conserves_time(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var accum := lerpf(0.0, 2.0, fuzzer.next_value())
	var delta := lerpf(0.0, 3.0, fuzzer.next_value())
	var interval := lerpf(0.05, 1.0, fuzzer.next_value())
	var r := PlayerMath.footstep_accumulate(accum, delta, interval)
	var remainder: float = r["remainder"]
	var steps: int = r["steps_crossed"]
	assert_float(remainder).is_between(0.0, interval)
	assert_bool(remainder < interval).is_true()
	assert_int(steps).is_equal(int(floor((accum + delta) / interval)))
	assert_float(float(steps) * interval + remainder).is_equal_approx(accum + delta, 1.0e-5)
	var fixed := PlayerMath.footstep_accumulate(0.3, 1.4, 0.5)
	assert_int(fixed["steps_crossed"]).is_equal(3)
	assert_float(fixed["remainder"]).is_equal_approx(0.2, 1.0e-5)


# Feature: first-person-controller, Property 6: non-positive interval is a safe no-op.
## Example/edge test (not fuzzed): interval <= 0 returns 0 steps and the input accum unchanged,
## with no divide-by-zero or crash. Covers both zero and negative intervals.
func test_footstep_accumulate_non_positive_interval_is_noop() -> void:
	var zero_case := PlayerMath.footstep_accumulate(0.7, 2.0, 0.0)
	assert_int(zero_case["steps_crossed"]).is_equal(0)
	assert_float(zero_case["remainder"]).is_equal_approx(0.7, 1.0e-5)
	var neg_case := PlayerMath.footstep_accumulate(0.4, 1.0, -1.0)
	assert_int(neg_case["steps_crossed"]).is_equal(0)
	assert_float(neg_case["remainder"]).is_equal_approx(0.4, 1.0e-5)


# Feature: first-person-controller, Property 7: PlayerMath is pure and deterministic.
## Each function reads only its parameters (no node, physics, Input, or global mutable state), so
## calling each twice with identical arguments yields identical results. Exact equality throughout.
func test_player_math_functions_are_pure(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var ix := lerpf(-1.0, 1.0, fuzzer.next_value())
	var iy := lerpf(-1.0, 1.0, fuzzer.next_value())
	var yaw := lerpf(-PI, PI, fuzzer.next_value())
	assert_vector(PlayerMath.direction(Vector2(ix, iy), yaw)).is_equal(
		PlayerMath.direction(Vector2(ix, iy), yaw)
	)
	var deg := lerpf(-180.0, 180.0, fuzzer.next_value())
	var pitch1 := PlayerMath.clamp_pitch(deg)
	var pitch2 := PlayerMath.clamp_pitch(deg)
	assert_bool(pitch1 == pitch2).is_true()
	var accum := lerpf(0.0, 2.0, fuzzer.next_value())
	var delta := lerpf(0.0, 3.0, fuzzer.next_value())
	var interval := lerpf(0.05, 1.0, fuzzer.next_value())
	var r1 := PlayerMath.footstep_accumulate(accum, delta, interval)
	var r2 := PlayerMath.footstep_accumulate(accum, delta, interval)
	assert_bool(r1["steps_crossed"] == r2["steps_crossed"]).is_true()
	assert_bool(r1["remainder"] == r2["remainder"]).is_true()
