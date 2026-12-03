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
	PrologueSound.CUE_SURF,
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


# Feature: prologue-sound, Property 11: Waves rise over the deck shot and the rain is on
# Validates: Requirements 19.1, 19.2
func test_waves_rise_over_the_deck_shot_and_rain_is_on(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var cut: float = PrologueInfo.CUT_S
	var a: float = _span(fuzzer.next_value(), 0.0, cut)
	var b: float = _span(fuzzer.next_value(), 0.0, cut)
	var on: float = _span(fuzzer.next_value(), PrologueSound.FADE_IN_S, cut)
	for cue: StringName in [PrologueSound.CUE_WAVES, PrologueSound.CUE_RAIN]:
		assert_float(_level(cue, 0.0)).is_equal(0.0)
		assert_bool(_level(cue, minf(a, b)) <= _level(cue, maxf(a, b)) + EPS).is_true()
		assert_float(_level(cue, on)).is_greater(0.0)
	assert_float(_level(PrologueSound.CUE_WAVES, cut)).is_greater(
		_level(PrologueSound.CUE_WAVES, PrologueSound.FADE_IN_S)
	)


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
	var late: float = _span(fuzzer.next_value(), PrologueSound.DRONE_END_S, PrologueInfo.TOTAL_S)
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
func test_horn_ends_before_the_strike() -> void:
	var horn: StringName = PrologueSound.CUE_HORN
	assert_float(_level(horn, PrologueSound.HORN_START_S - 0.01)).is_equal(0.0)
	assert_float(_level(horn, PrologueSound.HORN_START_S)).is_greater(0.0)
	assert_float(_level(horn, PrologueSound.end_time(horn))).is_equal(0.0)
	assert_float(PrologueSound.HORN_START_S).is_equal_approx(0.3, EPS)
	assert_bool(PrologueSound.end_time(horn) < SinkingMath.STRIKE_S).is_true()
	assert_float(SinkingMath.STRIKE_S).is_equal_approx(7.5, EPS)


# Validates: Requirements 3.9
func test_thunder_crack_lands_on_the_strike() -> void:
	var crack_s: float = PrologueSound.THUNDER_START_S + PrologueSound.THUNDER_CRACK_IN_FILE_S
	assert_float(crack_s).is_equal_approx(SinkingMath.STRIKE_S, EPS)
	assert_float(crack_s).is_equal_approx(7.5, EPS)
	var thunder: StringName = PrologueSound.CUE_THUNDER
	assert_float(_level(thunder, PrologueSound.THUNDER_START_S - 0.01)).is_equal(0.0)
	assert_float(_level(thunder, PrologueSound.THUNDER_START_S)).is_greater(0.0)


# Validates: Requirements 3.9, 7.1
func test_groan_starts_with_the_sinking() -> void:
	var start: float = PrologueSound.one_shot_start(PrologueSound.CUE_GROAN)
	assert_float(PrologueSound.GROAN_START_S).is_equal(SinkingMath.SINK_START_S)
	assert_float(start).is_equal(SinkingMath.SINK_START_S)
	assert_float(start).is_equal_approx(8.0, EPS)


# Validates: Requirements 3.6, 3.7
func test_drone_is_lower_under_the_text() -> void:
	var drone: StringName = PrologueSound.CUE_DRONE
	var shot: float = PrologueSound.DRONE_EASE_START_S - 0.5
	var text: float = PrologueInfo.SINKING_S + 2.0
	assert_float(_level(drone, text)).is_less(_level(drone, shot))
	assert_float(_level(drone, text)).is_greater(0.0)


# Validates: Requirements 3.8, 3.9, 3.12, 19.1
func test_timeline_constants_follow_the_prologue_timeline() -> void:
	var total: float = PrologueInfo.SINKING_S + PrologueInfo.DAY_START_S
	assert_float(PrologueSound.DRONE_END_S).is_equal(total)
	for cue: StringName in PrologueSound.ONE_SHOT_CUES:
		assert_bool(PrologueSound.one_shot_start(cue) < PrologueInfo.SINKING_S).is_true()
	assert_bool(PrologueSound.OUTDOOR_END_S > SinkingMath.UNDERWATER_S).is_true()
	assert_bool(PrologueInfo.CUT_S < SinkingMath.STRIKE_S).is_true()
	assert_bool(SinkingMath.STRIKE_S < SinkingMath.SINK_START_S).is_true()
	assert_float(PrologueSound.DRONE_EASE_START_S).is_equal(PrologueInfo.SINKING_S - 1.0)
	assert_bool(PrologueSound.DRONE_FADE_OUT_START_S < PrologueSound.DRONE_END_S).is_true()
	assert_bool(PrologueSound.DUCK_START_S < SinkingMath.STRIKE_S).is_true()
	assert_bool(PrologueSound.WAVES_EXTERIOR < PrologueSound.WAVES_DECK_START).is_true()
	assert_bool(PrologueSound.WAVES_SINK_END > PrologueSound.WAVES_EXTERIOR).is_true()
	assert_float(PrologueSound.THUNDER_GAIN_DB).is_equal(3.8)
	assert_float(PrologueSound.THUNDER_MAX).is_equal(1.0)


# Validates: Requirements 3.10
func test_unknown_cue_has_no_start_and_is_never_due() -> void:
	assert_float(PrologueSound.one_shot_start(&"nope")).is_equal(-1.0)
	assert_bool(PrologueSound.one_shot_due(&"nope", -1.0, PrologueInfo.TOTAL_S)).is_false()


# Feature: prologue-sound, Property 12: The duck is a bounded multiplier on waves and rain only
# Validates: Requirements 19.5, 19.6
func test_duck_is_a_bounded_multiplier_on_waves_and_rain_only(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var anywhere: float = _span(fuzzer.next_value(), 0.0, PrologueInfo.TOTAL_S)
	var gain: float = PrologueSound.duck_gain(anywhere)
	assert_bool(gain >= db_to_linear(PrologueSound.DUCK_DB) - EPS and gain <= 1.0).is_true()
	var t: float = _span(
		fuzzer.next_value(),
		PrologueInfo.CUT_S + PrologueSound.CUT_BED_FADE_S,
		SinkingMath.SINK_START_S
	)
	var duck: float = PrologueSound.duck_gain(t)
	assert_float(_level(PrologueSound.CUE_WAVES, t)).is_equal_approx(
		PrologueSound.WAVES_EXTERIOR * duck, EPS
	)
	assert_float(_level(PrologueSound.CUE_RAIN, t)).is_equal_approx(
		PrologueSound.RAIN_MAX * duck, EPS
	)
	if t >= PrologueSound.THUNDER_START_S:
		assert_float(_level(PrologueSound.CUE_THUNDER, t)).is_equal(PrologueSound.THUNDER_MAX)
	if t >= PrologueSound.GROAN_START_S:
		assert_float(_level(PrologueSound.CUE_GROAN, t)).is_equal(1.0)
	assert_float(PrologueSound.duck_gain(PrologueSound.DUCK_END_S + anywhere)).is_equal(1.0)


# Feature: prologue-sound, Property 25: The thunder crack stays under the combined bound
# Validates: Requirements 22.4, 22.5
func test_peak_bound_holds_through_the_crack() -> void:
	var bus_db: float = 0.0
	for bus: String in ["Master", "Ambience", "SFX"]:
		bus_db += AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))
	var limit: float = PrologueSound.PEAK_BOUND_LIMIT_DBFS
	var steps: int = int(round(PrologueInfo.TOTAL_S / 0.01))
	var worst: float = -1000.0
	for i: int in range(steps + 1):
		var t: float = float(i) * 0.01
		var peak: float = PrologueSound.peak_bound_dbfs(t, bus_db)
		worst = maxf(worst, peak)
		assert_bool(peak <= limit).override_failure_message("peak %f at %f" % [peak, t]).is_true()
		if t >= PrologueSound.THUNDER_START_S - EPS:
			var rms: float = PrologueSound.rms_estimate_dbfs(t)
			assert_bool(rms <= -10.0).override_failure_message("rms %f at %f" % [rms, t]).is_true()
	# The end of the thunder tail window is the worst time: probe just before the file ends.
	var tail_end: float = PrologueSound.THUNDER_START_S + PrologueSound.THUNDER_FILE_S - 0.0001
	assert_float(PrologueSound.peak_bound_dbfs(tail_end, bus_db)).is_less_equal(limit)
	assert_float(worst).is_less_equal(limit)
	var crack: float = PrologueSound.peak_bound_dbfs(SinkingMath.STRIKE_S, bus_db)
	assert_bool(crack <= -1.0).override_failure_message("crack %f" % crack).is_true()


# Validates: Requirements 22.2, 22.3
func test_duck_window_matches_the_request() -> void:
	var low: float = db_to_linear(PrologueSound.DUCK_DB)
	assert_float(PrologueSound.duck_gain(7.3)).is_equal(1.0)
	for t: float in [7.5, 8.0, 8.5]:
		assert_float(PrologueSound.duck_gain(t)).is_equal_approx(low, 0.001)
	assert_float(PrologueSound.duck_gain(9.0)).is_equal(1.0)
	var mid: float = (1.0 + low) / 2.0
	assert_float(PrologueSound.duck_gain(7.45)).is_equal_approx(mid, 0.001)
	assert_float(PrologueSound.duck_gain(8.75)).is_equal_approx(mid, 0.001)


# Validates: Requirements 19.1, 19.2
func test_exterior_beds_follow_the_cut() -> void:
	for i: int in range(19):
		var t: float = 6.5 + float(i) * 0.05
		assert_float(_level(PrologueSound.CUE_WAVES, t)).is_equal_approx(
			PrologueSound.WAVES_EXTERIOR, 0.0001
		)
		assert_float(_level(PrologueSound.CUE_RAIN, t)).is_equal_approx(
			PrologueSound.RAIN_MAX, 0.0001
		)
