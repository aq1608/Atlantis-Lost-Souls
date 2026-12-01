# Feature: prologue -- three-quarter camera and key times of the upright sinking shot (Task 14.4).
# Asserts relations read from SinkingMath constants; the only literals are the requested values.
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible.
const FUZZER_SEED: int = 42
## Minimum fuzzer iterations per property test (500+ per the testing rule).
const FUZZER_ITERATIONS: int = 500
const EPS: float = 0.0001
## Scan step for the time scans, in seconds.
const SCAN_STEP_S: float = 0.05
## Largest speed, in metres per second, at which the waterline may creep up the hull.
const WATERLINE_MAX_MPS: float = 3.0


## Horizontal bearing in degrees between +X (the bow) and the camera, seen from the ship's axis.
static func _bearing_deg(t: float) -> float:
	var pos: Vector3 = SinkingMath.camera_pose(t)["position"]
	return rad_to_deg(atan2(absf(pos.z), pos.x))


func test_frame_constants_state_the_bow_and_no_roll_constant_exists() -> void:
	assert_vector(SinkingMath.BOW_DIRECTION).is_equal(Vector3.RIGHT)
	assert_vector(SinkingMath.BEAM_AXIS).is_equal(Vector3.BACK)
	var constants: Dictionary = (SinkingMath as GDScript).get_script_constant_map()
	for key: Variant in constants.keys():
		assert_bool(String(key).contains("ROLL")).is_false()
	for t: float in [0.0, SinkingMath.SINK_START_S, SinkingMath.SINK_END_S, 20.0]:
		var xf: Basis = SinkingMath.ship_transform(t).basis
		assert_float(xf.y.z).is_equal_approx(0.0, 0.000001)
		assert_float(xf.z.y).is_equal_approx(0.0, 0.000001)
		assert_bool(SinkingMath.pose(t).has("roll")).is_false()


# Validates: Requirements 21.1, 21.2, 21.3
func test_camera_is_three_quarter_off_the_bow() -> void:
	var start: Vector3 = SinkingMath.camera_pose(0.0)["position"]
	var distance: float = Vector2(start.x, start.z).length()
	assert_float(distance).is_between(30.0, 40.0)
	var t: float = SinkingMath.DECK_END_S
	while t <= SinkingMath.SINK_END_S + EPS:
		assert_float(_bearing_deg(t)).is_between(40.0, 50.0)
		var pos: Vector3 = SinkingMath.camera_pose(t)["position"]
		assert_float(pos.y - SinkingMath.SURFACE_Y).is_between(3.0 - EPS, 5.0)
		t += SCAN_STEP_S


# Feature: prologue, Property 17: The exterior camera is on the bow and beam side
# Validates: Requirements 17.10, 21.1, 21.2, 21.3
func test_camera_stays_on_the_bow_and_beam_side(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var t: float = fuzzer.next_value() * PrologueInfo.SINKING_S
	var pos: Vector3 = SinkingMath.camera_pose(t)["position"]
	assert_float(pos.dot(SinkingMath.BOW_DIRECTION)).is_greater(0.0)
	assert_float(pos.dot(SinkingMath.BEAM_AXIS)).is_greater(0.0)
	assert_float(pos.x).is_greater(0.0)
	assert_float(pos.z).is_greater(0.0)
	assert_float(_bearing_deg(t)).is_between(40.0, 50.0)


# Validates: Requirements 17.1, 17.8, 17.11, 21.4, 21.5, 21.6
func test_key_times_follow_the_new_timeline() -> void:
	var keys: Array[float] = []
	for key: Dictionary in SinkingMath.CAMERA_KEYS:
		keys.append(float(key["t"]))
	assert_array(keys).is_equal([0.0, 6.0, 8.0, 16.0, 17.0, 19.0, 20.0])
	assert_float(SinkingMath.CUT_S).is_equal(6.0)
	assert_float(SinkingMath.STRIKE_S).is_equal(7.5)
	assert_float(SinkingMath.SINK_START_S).is_equal(8.0)
	assert_float(SinkingMath.SINK_END_S).is_equal(16.0)
	assert_float(SinkingMath.UNDERWATER_S).is_equal(16.5)
	assert_float(SinkingMath.SETTLE_S).is_equal(19.0)
	assert_float(PrologueInfo.SINKING_S).is_equal(20.0)
	assert_float(SinkingMath.FLICKER_START_S).is_equal(SinkingMath.STRIKE_S)
	assert_float(SinkingMath.LIGHTNING_S).is_equal(SinkingMath.STRIKE_S)
	assert_float(SinkingMath.FOG_REVEAL_START_S).is_equal(PrologueInfo.SINKING_S - 3.0)
	var camera_y: float = SinkingMath.camera_pose(SinkingMath.UNDERWATER_S)["position"].y
	assert_float(camera_y).is_equal_approx(SinkingMath.SURFACE_Y, 0.01)
	var before: Vector3 = SinkingMath.camera_pose(SinkingMath.UNDERWATER_S - 0.1)["position"]
	var after: Vector3 = SinkingMath.camera_pose(SinkingMath.UNDERWATER_S + 0.1)["position"]
	assert_float(before.y).is_greater(SinkingMath.SURFACE_Y)
	assert_float(after.y).is_less(SinkingMath.SURFACE_Y)


# Feature: prologue, Property 16: The hull top crosses the surface between 15 s and 16 s
# Validates: Requirements 17.8
func test_hull_top_is_above_the_water_until_15_s_and_under_at_16_s(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var limit: float = SinkingMath.SINK_END_S - 1.0
	assert_float(SinkingMath.hull_top_y(limit)).is_greater(SinkingMath.SURFACE_Y)
	var t: float = fuzzer.next_value() * limit
	assert_float(SinkingMath.hull_top_y(t)).is_greater(SinkingMath.SURFACE_Y)
	assert_float(SinkingMath.hull_top_y(SinkingMath.SINK_END_S)).is_less(SinkingMath.SURFACE_Y)
	var s: float = SinkingMath.SINK_END_S
	while s <= PrologueInfo.SINKING_S + EPS:
		assert_float(SinkingMath.hull_top_y(s)).is_less_equal(SinkingMath.SURFACE_Y)
		s += SCAN_STEP_S


# Feature: prologue, Property 15: The waterline creeps up the hull slowly and the ship never rises
# Validates: Requirements 17.6, 17.7, 17.9
func test_waterline_creeps_up_the_hull_at_most_3_mps() -> void:
	var previous_y: float = SinkingMath.ship_y(SinkingMath.SINK_START_S)
	var t: float = SinkingMath.SINK_START_S
	while t <= SinkingMath.SINK_END_S + EPS:
		var y: float = SinkingMath.ship_y(t)
		assert_float(y).is_less_equal(previous_y + EPS)
		previous_y = y
		var speed: float = (y - SinkingMath.ship_y(t + 0.01)) / 0.01
		assert_float(speed).is_less_equal(WATERLINE_MAX_MPS)
		t += SCAN_STEP_S
	assert_float(SinkingMath.ship_y(SinkingMath.SETTLE_S)).is_equal_approx(
		SinkingMath.SHIP_REST_Y, EPS
	)
	assert_float(SinkingMath.ship_y(SinkingMath.UNDERWATER_S)).is_less(
		SinkingMath.ship_y(SinkingMath.SINK_START_S)
	)


# Validates: Requirements 17.10, 17.11, 21.11, 21.12, 21.13
func test_camera_speed_is_bounded_and_follows_the_ship() -> void:
	assert_float(SinkingMath.CAMERA_MAX_SPEED).is_equal(15.0)
	for dt: float in [SCAN_STEP_S, 0.25]:
		var t: float = 0.0
		while t + dt <= PrologueInfo.SINKING_S + EPS:
			var p0: Vector3 = SinkingMath.camera_pose(t)["position"]
			var p1: Vector3 = SinkingMath.camera_pose(t + dt)["position"]
			assert_float(p0.distance_to(p1)).is_less_equal(SinkingMath.CAMERA_MAX_SPEED * dt + EPS)
			t += SCAN_STEP_S
	var s: float = SinkingMath.SINK_START_S
	while s <= PrologueInfo.SINKING_S + EPS:
		var target: Vector3 = SinkingMath.camera_pose(s)["target"]
		var expected: Vector3 = Vector3(
			0.0, SinkingMath.ship_y(s) + SinkingMath.FOLLOW_OFFSET_Y, 0.0
		)
		assert_vector(target).is_equal_approx(expected, Vector3.ONE * EPS)
		s += SCAN_STEP_S
	var under: Vector3 = SinkingMath.camera_pose(SinkingMath.UNDERWATER_S + 0.5)["position"]
	assert_float(under.y).is_less(SinkingMath.SURFACE_Y)
