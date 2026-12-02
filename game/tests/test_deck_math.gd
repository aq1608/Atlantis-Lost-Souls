# Feature: prologue-sound -- DeckMath pure motion of the deck shot (Task 14.7, Group H).
# Asserts relations (monotone, bounded, clamped), not tuned literals.
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible.
const FUZZER_SEED: int = 42
## Minimum fuzzer iterations per property test (500+ per the testing rule).
const FUZZER_ITERATIONS: int = 500
const EPS: float = 0.0001
## Sample points for the affine check of sway against wave amplitude.
const AFFINE_EPS: float = 0.00001


## A fuzzer value 0..1 mapped to a time inside 0 .. DURATION_S.
static func _shot_time(unit: float) -> float:
	return unit * DeckMath.DURATION_S


## Sorted pair of times a <= b inside 0 .. DURATION_S from two fuzzer values.
static func _pair(fuzzer: Fuzzer) -> Vector2:
	var a: float = _shot_time(fuzzer.next_value())
	var b: float = _shot_time(fuzzer.next_value())
	return Vector2(minf(a, b), maxf(a, b))


# Feature: prologue-sound, Property 20: The deck waves, sway, sheets and spray only grow
# Validates: Requirements 16.4, 16.6, 16.7, 16.8, 16.9
func test_waves_sway_sheets_and_spray_only_grow(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var pair: Vector2 = _pair(fuzzer)
	var a: float = pair.x
	var b: float = pair.y
	assert_float(DeckMath.wave_amplitude(b)).is_greater_equal(DeckMath.wave_amplitude(a) - EPS)
	assert_float(DeckMath.sway_amplitude(b)).is_greater_equal(DeckMath.sway_amplitude(a) - EPS)
	assert_float(DeckMath.sheet_coverage(b)).is_greater_equal(DeckMath.sheet_coverage(a) - EPS)
	assert_float(DeckMath.sheet_depth(b)).is_greater_equal(DeckMath.sheet_depth(a) - EPS)
	assert_float(DeckMath.sheet_tint(b)).is_greater_equal(DeckMath.sheet_tint(a) - EPS)
	assert_float(DeckMath.spray_envelope(b)).is_greater_equal(DeckMath.spray_envelope(a) - EPS)
	for i: int in DeckMath.SHEET_COUNT:
		assert_float(DeckMath.sheet_extent(i, b)).is_greater_equal(
			DeckMath.sheet_extent(i, a) - EPS
		)
	_assert_sway_is_affine_in_wave_amplitude(a, b)
	_assert_roll_and_coverage_bounds(a)
	_assert_roll_and_coverage_bounds(b)


func _assert_sway_is_affine_in_wave_amplitude(a: float, b: float) -> void:
	var span: float = DeckMath.WAVE_AMP_END_M - DeckMath.WAVE_AMP_START_M
	var slope: float = (DeckMath.SWAY_MAX_RAD - DeckMath.SWAY_MIN_RAD) / span
	for t: float in [a, b]:
		var expected: float = (
			DeckMath.SWAY_MIN_RAD + slope * (DeckMath.wave_amplitude(t) - DeckMath.WAVE_AMP_START_M)
		)
		assert_float(DeckMath.sway_amplitude(t)).is_equal_approx(expected, AFFINE_EPS)


func _assert_roll_and_coverage_bounds(t: float) -> void:
	var pose: Dictionary = DeckMath.camera_pose(t)
	var roll: float = pose["roll"]
	assert_float(absf(roll)).is_less_equal(DeckMath.sway_amplitude(t) + EPS)
	var coverage: float = DeckMath.sheet_coverage(t)
	assert_float(coverage).is_greater(0.0)
	assert_float(coverage).is_less(0.5)


# Feature: prologue-sound, Property 21: The deck wave mirrors the sea shader and stays bounded
# Validates: Requirements 16.5, 15.7
func test_deck_wave_is_bounded_and_pure(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var x: float = lerpf(-100.0, 100.0, fuzzer.next_value())
	var z: float = lerpf(-100.0, 100.0, fuzzer.next_value())
	var t: float = _shot_time(fuzzer.next_value())
	var h: float = DeckMath.wave_height(x, z, t)
	assert_float(absf(h)).is_less_equal(DeckMath.wave_amplitude(t) + EPS)
	assert_float(DeckMath.wave_height(x, z, t)).is_equal(h)


# Validates: Requirements 16.8
func test_spray_never_exceeds_its_envelope(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var t: float = _shot_time(fuzzer.next_value())
	var envelope: float = DeckMath.spray_envelope(t)
	for i: int in DeckMath.SPRAY_COUNT:
		var s: float = DeckMath.spray_scale(i, t)
		assert_float(s).is_greater_equal(0.0)
		assert_float(s).is_less_equal(envelope + EPS)


# Validates: Requirements 16.8
func test_foam_scales_with_the_wave_amplitude_and_sits_on_the_sea(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var t: float = _shot_time(fuzzer.next_value())
	var amp: float = DeckMath.wave_amplitude(t)
	for i: int in DeckMath.FOAM_COUNT:
		var s: float = DeckMath.foam_scale(i, t)
		assert_float(s).is_greater_equal(0.0)
		assert_float(s).is_less_equal(DeckMath.FOAM_SIZE_PER_AMP * amp + EPS)
		var pos: Vector3 = DeckMath.foam_position(i, t)
		var surface: float = DeckMath.wave_height(pos.x, pos.z, t) - DeckMath.SEA_BELOW_DECK_M
		assert_float(pos.y).is_equal_approx(surface, EPS)
		assert_float(pos.z).is_less(DeckMath.RAIL_Z_M)


# Validates: Requirements 16.8
func test_rougher_water_throws_more_foam() -> void:
	var calm: float = 0.0
	var rough: float = 0.0
	for i: int in DeckMath.FOAM_COUNT:
		calm = maxf(calm, DeckMath.foam_scale(i, 0.0))
		rough = maxf(rough, DeckMath.foam_scale(i, DeckMath.DURATION_S))
	assert_float(rough).is_greater(calm)
	assert_float(rough).is_greater(0.0)


# Validates: Requirements 16.4, 16.5, 16.6
func test_constants_state_the_eye_height_and_the_duration() -> void:
	assert_float(DeckMath.CAMERA_BASE.y).is_equal_approx(1.6, EPS)
	assert_float(DeckMath.DURATION_S).is_equal(6.0)
	assert_float(DeckMath.WAVE_AMP_START_M).is_equal(0.4)
	assert_float(DeckMath.WAVE_AMP_END_M).is_equal(2.0)
	assert_float(DeckMath.wave_amplitude(0.0)).is_equal_approx(0.4, EPS)
	assert_float(DeckMath.wave_amplitude(DeckMath.DURATION_S)).is_equal_approx(2.0, EPS)
	assert_float(DeckMath.camera_pose(3.0)["position"].y).is_equal_approx(1.6, EPS)


# Validates: Requirements 16.13
func test_fog_thins_over_the_deck_shot() -> void:
	var steps: int = 60
	var prev_near: float = DeckMath.fog_near(0.0)
	var prev_far: float = DeckMath.fog_far(0.0)
	for k: int in range(1, steps + 1):
		var t: float = DeckMath.DURATION_S * float(k) / float(steps)
		var near: float = DeckMath.fog_near(t)
		var far: float = DeckMath.fog_far(t)
		assert_float(near).is_less_equal(prev_near + EPS)
		assert_float(far).is_less_equal(prev_far + EPS)
		assert_float(near).is_less(far)
		prev_near = near
		prev_far = far


# Validates: Requirements 16.4 to 16.9, 16.13
func test_functions_are_clamped_outside_the_range() -> void:
	var end: float = DeckMath.DURATION_S
	for t: float in [-5.0, -0.001]:
		assert_float(DeckMath.wave_amplitude(t)).is_equal(DeckMath.wave_amplitude(0.0))
		assert_float(DeckMath.sway_amplitude(t)).is_equal(DeckMath.sway_amplitude(0.0))
		assert_float(DeckMath.sheet_coverage(t)).is_equal(DeckMath.sheet_coverage(0.0))
		assert_float(DeckMath.fog_near(t)).is_equal(DeckMath.fog_near(0.0))
		assert_float(DeckMath.fog_far(t)).is_equal(DeckMath.fog_far(0.0))
		assert_float(DeckMath.wave_height(3.0, 4.0, t)).is_equal(
			DeckMath.wave_height(3.0, 4.0, 0.0)
		)
	for t: float in [end + 0.001, end + 50.0]:
		assert_float(DeckMath.wave_amplitude(t)).is_equal(DeckMath.wave_amplitude(end))
		assert_float(DeckMath.sway_amplitude(t)).is_equal(DeckMath.sway_amplitude(end))
		assert_float(DeckMath.sheet_coverage(t)).is_equal(DeckMath.sheet_coverage(end))
		assert_float(DeckMath.spray_envelope(t)).is_equal(DeckMath.spray_envelope(end))
		assert_float(DeckMath.fog_near(t)).is_equal(DeckMath.fog_near(end))
		assert_float(DeckMath.fog_far(t)).is_equal(DeckMath.fog_far(end))
		assert_float(DeckMath.sheet_extent(0, t)).is_equal(DeckMath.sheet_extent(0, end))
