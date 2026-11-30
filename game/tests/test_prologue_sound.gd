# Feature: prologue-sound -- PrologueSound pure timeline (Group A).
# Asserts relations (order, bounds, counts), not the level numbers.
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible.
const FUZZER_SEED: int = 42
## Minimum fuzzer iterations per property test.
const FUZZER_ITERATIONS: int = 500
const EPS: float = 0.00001
const ALL_CUES: Array[StringName] = [
	PrologueSound.CUE_WAVES,
	PrologueSound.CUE_RAIN,
	PrologueSound.CUE_HORN,
	PrologueSound.CUE_THUNDER,
	PrologueSound.CUE_GROAN,
	PrologueSound.CUE_DRONE,
]


static func _level(cue: StringName, t: float) -> float:
	var all: Dictionary = PrologueSound.levels(t)
	var value: float = all[cue]
	return value


## A fuzzer value 0..1 mapped into [from, to].
static func _span(unit: float, from: float, to: float) -> float:
	return lerpf(from, to, unit)


# Feature: prologue-sound, Property 1: Levels are bounded, deterministic and clamped
# Validates: Requirements 3.1, 3.2
func test_levels_are_bounded_deterministic_and_clamped(
	fuzzer := FloatFuzzer.new(-5.0, 35.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var t: float = fuzzer.next_value()
	var edge: float = clampf(t, 0.0, PrologueInfo.TOTAL_S)
	assert_int(PrologueSound.levels(t).size()).is_equal(ALL_CUES.size())
	for cue: StringName in ALL_CUES:
		assert_float(_level(cue, t)).is_between(0.0, 1.0)
		assert_float(_level(cue, t)).is_equal(_level(cue, t))
		assert_float(_level(cue, t)).is_equal(_level(cue, edge))


# Feature: prologue-sound, Property 2: Waves and rain fade in without decreasing
# Validates: Requirements 3.3, 3.4
func test_waves_and_rain_fade_in_without_decreasing(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var a: float = _span(fuzzer.next_value(), 0.0, PrologueSound.FADE_IN_S)
	var b: float = _span(fuzzer.next_value(), 0.0, PrologueSound.FADE_IN_S)
	var hold: float = _span(fuzzer.next_value(), PrologueSound.FADE_IN_S, SinkingMath.UNDERWATER_S)
	for cue: StringName in [PrologueSound.CUE_WAVES, PrologueSound.CUE_RAIN]:
		assert_float(_level(cue, 0.0)).is_equal(0.0)
		assert_bool(_level(cue, minf(a, b)) <= _level(cue, maxf(a, b)) + EPS).is_true()
		var maximum: float = _level(cue, PrologueSound.FADE_IN_S)
		assert_float(maximum).is_greater(0.0)
		assert_float(_level(cue, hold)).is_equal_approx(maximum, EPS)
		assert_bool(_level(cue, minf(a, b)) <= maximum + EPS).is_true()


# Feature: prologue-sound, Property 3: Outdoor cues end with the dive
# Validates: Requirements 3.5
func test_outdoor_cues_end_with_the_dive(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var dive: float = SinkingMath.UNDERWATER_S
	var after: float = _span(fuzzer.next_value(), dive + PrologueSound.OUTDOOR_FADE_OUT_S, 35.0)
	var a: float = _span(fuzzer.next_value(), dive, dive + PrologueSound.OUTDOOR_FADE_OUT_S)
	var b: float = _span(fuzzer.next_value(), dive, dive + PrologueSound.OUTDOOR_FADE_OUT_S)
	for cue: StringName in [
		PrologueSound.CUE_WAVES, PrologueSound.CUE_RAIN, PrologueSound.CUE_THUNDER
	]:
		assert_float(_level(cue, after)).is_equal(0.0)
		assert_bool(_level(cue, maxf(a, b)) <= _level(cue, minf(a, b)) + EPS).is_true()


# Feature: prologue-sound, Property 4: The drone follows the dive and leaves by the DAY 1 fade
# Validates: Requirements 3.6, 3.7, 3.8
func test_drone_follows_the_dive_and_leaves_by_day_start(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var drone: StringName = PrologueSound.CUE_DRONE
	var dive: float = SinkingMath.UNDERWATER_S
	var early: float = _span(fuzzer.next_value(), 0.0, dive - EPS)
	var shot: float = _span(
		fuzzer.next_value(), dive + PrologueSound.DRONE_FADE_IN_S, PrologueSound.DRONE_EASE_START_S
	)
	var text: float = _span(
		fuzzer.next_value(), PrologueInfo.SINKING_S, PrologueSound.DRONE_FADE_OUT_START_S
	)
	var late: float = _span(fuzzer.next_value(), PrologueSound.DRONE_END_S, 35.0)
	assert_float(_level(drone, early)).is_equal(0.0)
	assert_float(_level(drone, shot)).is_greater(0.0)
	assert_float(_level(drone, text)).is_greater(0.0)
	assert_float(_level(drone, text)).is_less(_level(drone, shot))
	assert_float(_level(drone, late)).is_equal(0.0)


# Feature: prologue-sound, Property 5: Each one-shot is due exactly once
# Validates: Requirements 3.10, 4.3
func test_each_one_shot_is_due_exactly_once(
	fuzzer := FloatFuzzer.new(0.01, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var times: Array[float] = [-1.0]
	while times[times.size() - 1] < PrologueInfo.SINKING_S:
		times.append(times[times.size() - 1] + fuzzer.next_value())
	for cue: StringName in PrologueSound.ONE_SHOT_CUES:
		var due: int = 0
		for i: int in range(1, times.size()):
			if PrologueSound.one_shot_due(cue, times[i - 1], times[i]):
				due += 1
		assert_int(due).is_equal(1)


# Feature: prologue-sound, Property 6: Loop levels never click
# Validates: Requirements 3.11
func test_loop_levels_never_jump(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var t: float = _span(fuzzer.next_value(), 0.0, PrologueInfo.TOTAL_S)
	var dt: float = _span(fuzzer.next_value(), 0.0, 0.05)
	for cue: StringName in PrologueSound.LOOP_CUES:
		var jump: float = absf(_level(cue, t + dt) - _level(cue, t))
		assert_bool(jump <= dt * 4.0 + EPS).is_true()


# Feature: prologue-sound, Property 7: The dB conversion is silent at zero and monotonic
# Validates: Requirements 4.2
func test_to_db_is_silent_at_zero_and_monotonic(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var a: float = fuzzer.next_value()
	var b: float = fuzzer.next_value()
	assert_bool(PrologueSound.to_db(minf(a, b)) <= PrologueSound.to_db(maxf(a, b))).is_true()
	assert_bool(PrologueSound.to_db(a) >= PrologueSound.SILENT_DB).is_true()
	assert_float(PrologueSound.to_db(0.0)).is_equal(PrologueSound.SILENT_DB)
	assert_float(PrologueSound.to_db(1.0)).is_equal(0.0)


# Validates: Requirements 3.9
func test_horn_starts_at_0_3_and_ends_before_the_fast_roll() -> void:
	var horn: StringName = PrologueSound.CUE_HORN
	assert_float(_level(horn, PrologueSound.HORN_START_S - 0.01)).is_equal(0.0)
	assert_float(_level(horn, PrologueSound.HORN_START_S)).is_greater(0.0)
	assert_float(_level(horn, PrologueSound.end_time(horn))).is_equal(0.0)
	assert_float(PrologueSound.HORN_START_S).is_equal_approx(0.3, EPS)
	assert_bool(PrologueSound.end_time(horn) < SinkingMath.FAST_ROLL_START_S).is_true()


# Validates: Requirements 3.9
func test_thunder_starts_so_the_crack_lands_on_the_flash() -> void:
	var crack_s: float = PrologueSound.THUNDER_START_S + PrologueSound.THUNDER_CRACK_IN_FILE_S
	assert_float(crack_s).is_equal_approx(SinkingMath.LIGHTNING_S, EPS)
	assert_float(crack_s).is_equal_approx(SinkingMath.FAST_ROLL_START_S, EPS)
	var thunder: StringName = PrologueSound.CUE_THUNDER
	assert_float(_level(thunder, PrologueSound.THUNDER_START_S - 0.01)).is_equal(0.0)
	assert_float(_level(thunder, PrologueSound.THUNDER_START_S)).is_greater(0.0)


# Validates: Requirements 3.9, 7.1
func test_groan_start_equals_groan_s() -> void:
	assert_float(PrologueSound.one_shot_start(PrologueSound.CUE_GROAN)).is_equal(
		SinkingMath.GROAN_S
	)


# Validates: Requirements 3.6, 3.7
func test_drone_is_lower_under_the_text() -> void:
	var drone: StringName = PrologueSound.CUE_DRONE
	assert_float(_level(drone, 12.5)).is_less(_level(drone, 10.5))
	assert_float(_level(drone, 12.5)).is_greater(0.0)


# Validates: Requirements 3.8, 3.9, 3.12
func test_timeline_constants_follow_the_prologue_timeline() -> void:
	var total: float = PrologueInfo.SINKING_S + PrologueInfo.DAY_START_S
	assert_float(PrologueSound.DRONE_END_S).is_equal(total)
	for cue: StringName in PrologueSound.ONE_SHOT_CUES:
		assert_bool(PrologueSound.one_shot_start(cue) < PrologueInfo.SINKING_S).is_true()
	assert_bool(PrologueSound.OUTDOOR_END_S > SinkingMath.UNDERWATER_S).is_true()


# Validates: Requirements 3.10
func test_unknown_cue_has_no_start_and_is_never_due() -> void:
	assert_float(PrologueSound.one_shot_start(&"nope")).is_equal(-1.0)
	assert_bool(PrologueSound.one_shot_due(&"nope", -1.0, 29.0)).is_false()
