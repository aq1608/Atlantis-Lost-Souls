# Feature: prologue -- SinkingMath pure motion (Task 2.2).
# Asserts relations (monotone, bounded, continuous), not tuned literals.
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible.
const FUZZER_SEED: int = 42
## Minimum fuzzer iterations per property test (500+ per the testing rule).
const FUZZER_ITERATIONS: int = 500
const EPS: float = 0.0001
const BUBBLE_COUNT: int = 12
const POSE_KEYS: Array[String] = ["roll", "ship_y", "camera_position", "camera_target"]


## A fuzzer value 0..1 mapped to a time that also reaches outside 0 .. SINKING_S.
static func _wide_time(unit: float) -> float:
	return lerpf(-2.0, PrologueInfo.SINKING_S + 2.0, unit)


## A fuzzer value 0..1 mapped to a time inside 0 .. SINKING_S.
static func _shot_time(unit: float) -> float:
	return unit * PrologueInfo.SINKING_S


# Feature: prologue, Property 3: The roll never decreases and is clamped
# Validates: Requirements 4.3, 4.4, 4.9
func test_roll_never_decreases_and_is_clamped(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var a: float = _wide_time(fuzzer.next_value())
	var b: float = _wide_time(fuzzer.next_value())
	var lo: float = minf(a, b)
	var hi: float = maxf(a, b)
	assert_bool(SinkingMath.roll(lo) <= SinkingMath.roll(hi) + EPS).is_true()
	if lo < SinkingMath.HEEL_START_S:
		assert_float(SinkingMath.roll(lo)).is_equal(0.0)
	if hi >= SinkingMath.ROLL_END_S:
		assert_float(SinkingMath.roll(hi)).is_equal_approx(PI, EPS)
	assert_float(SinkingMath.roll(-5.0)).is_equal(SinkingMath.roll(0.0))
	var end_s: float = PrologueInfo.SINKING_S
	assert_float(SinkingMath.roll(end_s + 5.0)).is_equal(SinkingMath.roll(end_s))


# Validates: Requirements 4.3, 4.4
func test_roll_is_zero_before_heel_and_pi_after_roll_end() -> void:
	assert_float(SinkingMath.roll(0.0)).is_equal(0.0)
	assert_float(SinkingMath.roll(SinkingMath.HEEL_START_S)).is_equal(0.0)
	assert_float(SinkingMath.roll(SinkingMath.ROLL_END_S)).is_equal_approx(PI, EPS)
	assert_float(SinkingMath.roll(PrologueInfo.SINKING_S)).is_equal_approx(PI, EPS)
	var mid: float = (SinkingMath.HEEL_START_S + SinkingMath.ROLL_END_S) * 0.5
	assert_float(SinkingMath.roll(mid)).is_between(0.0, PI)
	assert_bool(SinkingMath.HEEL_START_S < SinkingMath.ROLL_END_S).is_true()


# Feature: prologue, Property 4: The ship never rises and rests below the surface
# Validates: Requirements 4.5
func test_ship_never_rises_and_rests_below_the_surface(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var a: float = _wide_time(fuzzer.next_value())
	var b: float = _wide_time(fuzzer.next_value())
	var lo: float = minf(a, b)
	var hi: float = maxf(a, b)
	assert_bool(SinkingMath.ship_y(hi) <= SinkingMath.ship_y(lo) + EPS).is_true()
	if lo >= SinkingMath.SETTLE_S:
		assert_float(SinkingMath.ship_y(lo)).is_equal_approx(SinkingMath.SHIP_REST_Y, EPS)
	assert_bool(SinkingMath.SHIP_REST_Y < SinkingMath.SURFACE_Y).is_true()
	assert_float(SinkingMath.ship_y(PrologueInfo.SINKING_S)).is_less(SinkingMath.SURFACE_Y)


# Feature: prologue, Property 5: The pose holds for the last second
# Validates: Requirements 4.8, 4.9
func test_pose_holds_for_the_last_second(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var hold_s: float = SinkingMath.HOLD_START_S
	var t: float = lerpf(hold_s, PrologueInfo.SINKING_S, fuzzer.next_value())
	var held: Dictionary = SinkingMath.pose(hold_s)
	var now: Dictionary = SinkingMath.pose(t)
	assert_float(now["roll"]).is_equal_approx(held["roll"], EPS)
	assert_float(now["ship_y"]).is_equal_approx(held["ship_y"], EPS)
	for key: String in ["camera_position", "camera_target"]:
		var v_now: Vector3 = now[key]
		var v_held: Vector3 = held[key]
		assert_bool(v_now.distance_to(v_held) <= EPS).is_true()
	assert_int(now.size()).is_equal(POSE_KEYS.size())
	assert_float(PrologueInfo.SINKING_S - hold_s).is_equal_approx(1.0, EPS)


# Validates: Requirements 4.2
func test_duration_is_between_7_5_and_8_5_seconds() -> void:
	assert_float(PrologueInfo.SINKING_S).is_between(7.5, 8.5)
	assert_bool(SinkingMath.HOLD_START_S < PrologueInfo.SINKING_S).is_true()
	assert_float(SinkingMath.clamp_time(99.0)).is_equal(PrologueInfo.SINKING_S)
	assert_float(SinkingMath.clamp_time(-1.0)).is_equal(0.0)


# Feature: prologue, Property 6: The camera moves without jumps
# Validates: Requirements 4.6
func test_camera_moves_without_jumps(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var t: float = _shot_time(fuzzer.next_value())
	var dt: float = fuzzer.next_value() * 0.25
	var p0: Vector3 = SinkingMath.camera_pose(t)["position"]
	var p1: Vector3 = SinkingMath.camera_pose(t + dt)["position"]
	assert_bool(p0.distance_to(p1) <= SinkingMath.CAMERA_MAX_SPEED * dt + EPS).is_true()


# Validates: Requirements 4.6
func test_camera_starts_above_and_ends_below_the_water() -> void:
	var start: Vector3 = SinkingMath.camera_pose(0.0)["position"]
	var finish: Vector3 = SinkingMath.camera_pose(PrologueInfo.SINKING_S)["position"]
	assert_float(start.y).is_greater(SinkingMath.SURFACE_Y)
	assert_float(finish.y).is_less(SinkingMath.SURFACE_Y)
	assert_float(finish.y).is_greater(SinkingMath.SEABED_Y)


# Feature: prologue, Property 7: The fog thins and always has a near below its far
# Validates: Requirements 4.7
func test_fog_thins_and_near_stays_below_far(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var a: float = lerpf(
		SinkingMath.FOG_THIN_START_S, SinkingMath.FOG_THIN_END_S, fuzzer.next_value()
	)
	var b: float = lerpf(
		SinkingMath.FOG_THIN_START_S, SinkingMath.FOG_THIN_END_S, fuzzer.next_value()
	)
	assert_bool(SinkingMath.fog_far(minf(a, b)) <= SinkingMath.fog_far(maxf(a, b)) + EPS).is_true()
	var t: float = _wide_time(fuzzer.next_value())
	assert_bool(SinkingMath.fog_near(t) < SinkingMath.fog_far(t)).is_true()
	(
		assert_bool(SinkingMath.fog_far(SinkingMath.FOG_THIN_END_S) > SinkingMath.fog_far(5.5))
		. is_true()
	)


# Feature: prologue, Property 8: Bubbles rise and stay hidden until the dive
# Validates: Requirements 4.10
func test_bubbles_rise_and_hide_before_underwater(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var i: int = mini(int(fuzzer.next_value() * BUBBLE_COUNT), BUBBLE_COUNT - 1)
	var a: float = _wide_time(fuzzer.next_value())
	var b: float = _wide_time(fuzzer.next_value())
	var h_lo: float = SinkingMath.bubble_height(i, minf(a, b))
	var h_hi: float = SinkingMath.bubble_height(i, maxf(a, b))
	assert_bool(h_lo <= h_hi + EPS).is_true()
	var t: float = _wide_time(fuzzer.next_value())
	var expected: float = 0.0 if SinkingMath.clamp_time(t) < SinkingMath.UNDERWATER_S else 1.0
	assert_float(SinkingMath.bubble_scale(t)).is_equal(expected)


# Validates: Requirements 5.4
func test_groan_time_is_inside_the_roll() -> void:
	assert_float(SinkingMath.GROAN_S).is_greater_equal(SinkingMath.HEEL_START_S)
	assert_float(SinkingMath.GROAN_S).is_less(SinkingMath.ROLL_END_S)


# Validates: Requirements 4.8
func test_ship_rests_among_the_city() -> void:
	var centre_xz: Vector2 = Vector2(SinkingMath.CITY_CENTRE.x, SinkingMath.CITY_CENTRE.z)
	assert_float(centre_xz.length()).is_less_equal(SinkingMath.CITY_RADIUS_M)
	var lowest: float = SinkingMath.SHIP_REST_Y - SinkingMath.SHIP_EXTENT_M
	assert_float(lowest).is_greater_equal(SinkingMath.SEABED_Y - 1.0)


# Validates: Requirements 4.1
func test_pose_is_pure() -> void:
	for t: float in [0.0, 1.7, 3.5, 5.0, 7.5, 8.0, 12.0]:
		assert_dict(SinkingMath.pose(t)).is_equal(SinkingMath.pose(t))
