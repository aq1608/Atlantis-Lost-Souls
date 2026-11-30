# Feature: prologue -- three-quarter camera and key times of the capsize shot (Task 13.3).
# Asserts relations read from SinkingMath constants; the only literals are the requested values.
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible.
const FUZZER_SEED: int = 42
## Minimum fuzzer iterations per property test (500+ per the testing rule).
const FUZZER_ITERATIONS: int = 500
const EPS: float = 0.0001
## Scan step for the time scans, in seconds.
const SCAN_STEP_S: float = 0.05


## Horizontal bearing in degrees between +X (the bow) and the camera, seen from the ship's axis.
static func _bearing_deg(t: float) -> float:
	var pos: Vector3 = SinkingMath.camera_pose(t)["position"]
	return rad_to_deg(atan2(absf(pos.z), pos.x))


## Z component of the ship's up axis at ROLL_END_S (the side the ship rolls toward).
static func _rolled_up_z() -> float:
	var up: Vector3 = SinkingMath.ship_transform(SinkingMath.ROLL_END_S).basis * Vector3.UP
	return up.z


func test_frame_constants_state_bow_and_roll_sign() -> void:
	assert_vector(SinkingMath.BOW_DIRECTION).is_equal(Vector3.RIGHT)
	assert_vector(SinkingMath.BEAM_AXIS).is_equal(Vector3.BACK)
	assert_float(SinkingMath.ROLL_TOWARD_SIGN).is_equal(1.0)
	assert_float(signf(_rolled_up_z())).is_equal(SinkingMath.ROLL_TOWARD_SIGN)


# Validates: Requirements 21.1, 21.2, 21.3
func test_camera_is_three_quarter_off_the_bow() -> void:
	var start: Vector3 = SinkingMath.camera_pose(0.0)["position"]
	var distance: float = Vector2(start.x, start.z).length()
	assert_float(distance).is_between(30.0, 40.0)
	var t: float = 0.0
	while t <= PrologueInfo.SINKING_S + EPS:
		assert_float(_bearing_deg(t)).is_between(40.0, 50.0)
		if t <= SinkingMath.SURFACE_BREAK_S + EPS:
			var pos: Vector3 = SinkingMath.camera_pose(t)["position"]
			assert_float(pos.y - SinkingMath.SURFACE_Y).is_between(3.0 - EPS, 5.0)
		t += SCAN_STEP_S


# Feature: prologue, Property 16: The camera is on the side the ship rolls toward
# Validates: Requirements 21.1, 21.2, 21.3
func test_camera_is_on_the_roll_toward_side(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var t: float = fuzzer.next_value() * PrologueInfo.SINKING_S
	var pos: Vector3 = SinkingMath.camera_pose(t)["position"]
	var along_beam: float = pos.dot(SinkingMath.BEAM_AXIS)
	assert_float(signf(along_beam)).is_equal(SinkingMath.ROLL_TOWARD_SIGN)
	assert_float(signf(along_beam)).is_equal(signf(_rolled_up_z()))
	assert_float(pos.dot(SinkingMath.BOW_DIRECTION)).is_greater(0.0)
	assert_float(_bearing_deg(t)).is_between(40.0, 50.0)


# Validates: Requirements 21.4, 21.5, 21.6, 21.8, 21.9, 21.10
func test_key_times_follow_the_request() -> void:
	assert_float(SinkingMath.LIST_START_S).is_equal(2.0)
	assert_float(SinkingMath.ROCK_END_S).is_equal(2.0)
	assert_float(SinkingMath.FLICKER_START_S).is_equal(SinkingMath.FAST_ROLL_START_S)
	assert_float(SinkingMath.GROAN_S).is_equal(SinkingMath.FAST_ROLL_START_S)
	assert_float(SinkingMath.SURFACE_BREAK_S).is_equal(8.0)
	assert_float(SinkingMath.SUBMERGED_S).is_greater_equal(9.5)
	assert_float(SinkingMath.SUBMERGED_S).is_greater_equal(SinkingMath.SURFACE_BREAK_S + 1.5)
	assert_float(SinkingMath.FOG_REVEAL_START_S).is_equal(PrologueInfo.SINKING_S - 3.0)
	assert_float(rad_to_deg(SinkingMath.roll(SinkingMath.FAST_ROLL_START_S))).is_equal_approx(
		20.0, 2.0
	)
	assert_float(rad_to_deg(SinkingMath.roll(SinkingMath.ROLL_END_S))).is_between(90.0, 110.0)
	# The list is visible from about 2 s: flat at 2.0, more than 1 degree at 2.5.
	assert_float(rad_to_deg(SinkingMath.roll(2.0))).is_equal_approx(0.0, 0.01)
	assert_float(rad_to_deg(SinkingMath.roll(2.5))).is_greater(1.0)


# Feature: prologue, Property 17: The hull stays partly above the water until 8 s
# Validates: Requirements 21.5
func test_hull_is_partly_above_the_water_at_8_seconds(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	assert_float(SinkingMath.hull_top_y(8.0)).is_greater(SinkingMath.SURFACE_Y)
	var t: float = lerpf(
		SinkingMath.FAST_ROLL_START_S, SinkingMath.SURFACE_BREAK_S, fuzzer.next_value()
	)
	assert_float(SinkingMath.hull_top_y(t)).is_greater(SinkingMath.SURFACE_Y)


# Feature: prologue, Property 17: The final drop below the surface takes at least 1.5 s
# Validates: Requirements 21.5, 21.6
func test_final_drop_takes_at_least_one_and_a_half_seconds() -> void:
	var first_below: float = -1.0
	var previous_y: float = SinkingMath.ship_y(SinkingMath.SURFACE_BREAK_S)
	var t: float = SinkingMath.SURFACE_BREAK_S
	while t <= PrologueInfo.SINKING_S + EPS:
		var top: float = SinkingMath.hull_top_y(t)
		if first_below < 0.0 and top <= SinkingMath.SURFACE_Y:
			first_below = t
		if t >= SinkingMath.SUBMERGED_S:
			assert_float(top).is_less_equal(SinkingMath.SURFACE_Y)
		var y: float = SinkingMath.ship_y(t)
		assert_float(y).is_less_equal(previous_y + EPS)
		previous_y = y
		t += SCAN_STEP_S
	assert_float(first_below).is_greater_equal(SinkingMath.SURFACE_BREAK_S + 1.5 - EPS)
	assert_float(first_below).is_less_equal(SinkingMath.SUBMERGED_S + EPS)
	assert_float(SinkingMath.ship_y(SinkingMath.SUBMERGED_S)).is_less(
		SinkingMath.ship_y(SinkingMath.SURFACE_BREAK_S)
	)


# Validates: Requirements 21.11, 21.12, 21.13
func test_camera_speed_is_bounded_and_follows_the_ship() -> void:
	assert_float(SinkingMath.CAMERA_MAX_SPEED).is_equal(15.0)
	for dt: float in [SCAN_STEP_S, 0.25]:
		var t: float = 0.0
		while t + dt <= PrologueInfo.SINKING_S + EPS:
			var p0: Vector3 = SinkingMath.camera_pose(t)["position"]
			var p1: Vector3 = SinkingMath.camera_pose(t + dt)["position"]
			assert_float(p0.distance_to(p1)).is_less_equal(SinkingMath.CAMERA_MAX_SPEED * dt + EPS)
			t += SCAN_STEP_S
	var s: float = SinkingMath.ROLL_END_S
	while s <= PrologueInfo.SINKING_S + EPS:
		var target: Vector3 = SinkingMath.camera_pose(s)["target"]
		assert_vector(target).is_equal_approx(
			Vector3(0.0, SinkingMath.ship_y(s), 0.0), Vector3.ONE * EPS
		)
		s += SCAN_STEP_S
	var under: Vector3 = SinkingMath.camera_pose(SinkingMath.UNDERWATER_S + 0.5)["position"]
	assert_float(under.y).is_less(SinkingMath.SURFACE_Y)
