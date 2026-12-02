# Feature: prologue-sound -- SinkingMath.lightning and rain_strength (Group B).
# Asserts relations (bounds, counts, order), not the formula.
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible.
const FUZZER_SEED: int = 42
## Minimum fuzzer iterations per property test.
const FUZZER_ITERATIONS: int = 500
## Sampling rate of the envelope scans.
const SAMPLE_HZ: float = 240.0
## A sample above this level counts as "lit".
const LIT: float = 0.05
const MATH_PATH: String = "res://lost_souls/level/sinking_math.gd"


## Counts rising edges (at or below LIT, then above LIT) sampled over [from_s, from_s + span_s].
static func _edges(from_s: float, span_s: float) -> int:
	var steps: int = int(span_s * SAMPLE_HZ)
	var count: int = 0
	var previous: float = SinkingMath.lightning(from_s)
	for i: int in range(1, steps + 1):
		var value: float = SinkingMath.lightning(from_s + float(i) / SAMPLE_HZ)
		if previous <= LIT and value > LIT:
			count += 1
		previous = value
	return count


## Samples the envelope from 4.9 s to 5.7 s as Vector2(time, value).
static func _samples() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var from_s: float = SinkingMath.LIGHTNING_S - 0.1
	for i: int in range(int(0.8 * SAMPLE_HZ)):
		var t: float = from_s + float(i) / SAMPLE_HZ
		out.append(Vector2(t, SinkingMath.lightning(t)))
	return out


## Runs of consecutive samples for which test(value) is true. Each run is Vector2(first_t, last_t).
static func _runs(samples: Array[Vector2], threshold: float, at_least: bool) -> Array[Vector2]:
	var runs: Array[Vector2] = []
	var open: bool = false
	for s: Vector2 in samples:
		var hit: bool = s.y >= threshold if at_least else s.y > threshold
		if hit and not open:
			runs.append(Vector2(s.x, s.x))
			open = true
		elif hit:
			runs[runs.size() - 1].y = s.x
		else:
			open = false
	return runs


static func _function_body(source: String, signature: String) -> String:
	var start: int = source.find(signature)
	if start < 0:
		return ""
	var end: int = source.find("static func", start + signature.length())
	if end < 0:
		end = source.length()
	return source.substr(start, end - start)


## Upper-case identifiers (constants) found in both bodies, STRIKE_S excluded.
static func _shared_constants(a: String, b: String) -> Array[String]:
	var regex: RegEx = RegEx.new()
	regex.compile("\\b[A-Z][A-Z0-9_]+\\b")
	var in_a: Dictionary = {}
	for m: RegExMatch in regex.search_all(a):
		in_a[m.get_string()] = true
	var shared: Array[String] = []
	for m: RegExMatch in regex.search_all(b):
		var name: String = m.get_string()
		if in_a.has(name) and name != "STRIKE_S" and not shared.has(name):
			shared.append(name)
	return shared


# Feature: prologue-sound, Property 8: Lightning is bounded and exists only in its window
# Validates: Requirements 9.1, 9.2, 9.5
func test_lightning_is_bounded_and_zero_outside_its_window(
	fuzzer := FloatFuzzer.new(-5.0, 40.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var t: float = fuzzer.next_value()
	assert_float(SinkingMath.lightning(t)).is_between(0.0, 1.0)
	if t < SinkingMath.LIGHTNING_S or t >= SinkingMath.LIGHTNING_S + 0.5:
		assert_float(SinkingMath.lightning(t)).is_equal(0.0)


# Feature: prologue-sound, Property 9: At most two flashes in any one second
# Validates: Requirements 9.6
func test_at_most_two_flashes_in_any_one_second(
	fuzzer := FloatFuzzer.new(0.0, 28.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var start: float = fuzzer.next_value()
	assert_bool(_edges(start, 1.0) <= 2).is_true()


# Feature: prologue-sound, Property 10: Rain strength shape
# Validates: Requirements 8.4
func test_rain_strength_shape(
	fuzzer := FloatFuzzer.new(-2.0, 12.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var t: float = fuzzer.next_value()
	var u: float = fuzzer.next_value()
	var strength: float = SinkingMath.rain_strength(t)
	assert_float(strength).is_between(0.0, 1.0)
	if t >= SinkingMath.UNDERWATER_S or t <= 0.0:
		assert_float(strength).is_equal(0.0)
	else:
		assert_float(strength).is_greater(0.0)
	var a: float = clampf(minf(t, u), 0.0, 0.5)
	var b: float = clampf(maxf(t, u), 0.0, 0.5)
	assert_bool(SinkingMath.rain_strength(a) <= SinkingMath.rain_strength(b)).is_true()


# Validates: Requirements 8.4
func test_rain_is_one_before_the_fade_and_zero_from_the_dive() -> void:
	var fade_start: float = SinkingMath.UNDERWATER_S - SinkingMath.RAIN_FADE_OUT_S
	assert_float(SinkingMath.rain_strength(SinkingMath.RAIN_FADE_IN_S)).is_equal(1.0)
	assert_float(SinkingMath.rain_strength(fade_start)).is_equal(1.0)
	var mid: float = SinkingMath.rain_strength(fade_start + SinkingMath.RAIN_FADE_OUT_S * 0.5)
	assert_float(mid).is_between(0.0, 1.0)
	assert_float(mid).is_not_equal(0.0)
	assert_float(mid).is_not_equal(1.0)
	assert_float(SinkingMath.rain_strength(SinkingMath.UNDERWATER_S)).is_equal(0.0)
	assert_float(SinkingMath.rain_strength(SinkingMath.UNDERWATER_S + 5.0)).is_equal(0.0)


# Validates: Requirements 9.3
func test_one_main_peak_at_the_strike() -> void:
	var samples: Array[Vector2] = _samples()
	var peak: float = 0.0
	for s: Vector2 in samples:
		peak = maxf(peak, s.y)
	assert_float(peak).is_equal(1.0)
	var runs: Array[Vector2] = _runs(samples, 1.0, true)
	assert_int(runs.size()).is_equal(1)
	assert_float(runs[0].x).is_equal_approx(SinkingMath.STRIKE_S, 1.0 / SAMPLE_HZ)
	assert_float(runs[0].x).is_equal_approx(7.5, 1.0 / SAMPLE_HZ)
	var held: float = runs[0].y - runs[0].x
	assert_float(held).is_between(0.08, 0.11)


# Validates: Requirements 9.4
func test_one_smaller_second_flicker() -> void:
	var runs: Array[Vector2] = _runs(_samples(), LIT, false)
	assert_int(runs.size()).is_equal(2)
	var second_peak: float = 0.0
	for s: Vector2 in _samples():
		if s.x > runs[1].x - 0.001 and s.x <= runs[1].y + 0.001:
			second_peak = maxf(second_peak, s.y)
	assert_float(second_peak).is_greater(0.0)
	assert_float(second_peak).is_less(0.5)
	assert_float(runs[1].x).is_greater(runs[0].y)


# Validates: Requirements 9.5
func test_total_duration_is_at_most_half_a_second() -> void:
	var runs: Array[Vector2] = _runs(_samples(), 0.0001, false)
	assert_bool(runs.size() >= 1).is_true()
	var total: float = runs[runs.size() - 1].y - runs[0].x
	assert_bool(total <= 0.5).is_true()


# Validates: Requirements 9.6
func test_exactly_two_rising_edges_in_the_whole_run() -> void:
	assert_int(_edges(0.0, PrologueInfo.TOTAL_S)).is_equal(2)


# Validates: Requirements 9.2
func test_flash_starts_at_the_strike() -> void:
	assert_float(SinkingMath.LIGHTNING_S).is_equal(SinkingMath.STRIKE_S)
	assert_float(SinkingMath.LIGHTNING_S).is_equal(SinkingMath.FLICKER_START_S)
	var first: float = -1.0
	for i: int in range(int(PrologueInfo.SINKING_S * SAMPLE_HZ)):
		var t: float = float(i) / SAMPLE_HZ
		if SinkingMath.lightning(t) > 0.0:
			first = t
			break
	assert_float(first).is_equal_approx(7.5, 1.0 / SAMPLE_HZ)
	assert_float(first).is_equal_approx(SinkingMath.STRIKE_S, 1.0 / SAMPLE_HZ)
	assert_float(SinkingMath.lightning(SinkingMath.STRIKE_S - 0.01)).is_equal(0.0)
	assert_float(SinkingMath.lightning(SinkingMath.STRIKE_S)).is_equal(1.0)


# Validates: Requirements 9.9
func test_lightning_and_deck_light_do_not_read_each_other() -> void:
	var source: String = FileAccess.get_file_as_string(MATH_PATH)
	assert_str(source).is_not_empty()
	var lightning_body: String = _function_body(source, "static func lightning(")
	var deck_body: String = _function_body(source, "static func deck_light(")
	assert_str(lightning_body).is_not_empty()
	assert_str(deck_body).is_not_empty()
	assert_bool(lightning_body.to_lower().contains("deck")).is_false()
	assert_bool(lightning_body.contains("FLICKER")).is_false()
	assert_bool(deck_body.to_lower().contains("lightning")).is_false()
	var shared: Array[String] = _shared_constants(lightning_body, deck_body)
	assert_array(shared).is_equal([] as Array[String])


# Feature: prologue-sound, Property 18: One flash in the whole shot and none elsewhere
# Validates: Requirements 9.2, 9.6
func test_one_flash_in_the_whole_shot_and_none_elsewhere() -> void:
	assert_bool(_edges(0.0, PrologueInfo.SINKING_S) <= 2).is_true()
	var steps: int = int(PrologueInfo.SINKING_S * SAMPLE_HZ)
	for i: int in range(steps + 1):
		var t: float = float(i) / SAMPLE_HZ
		if t < 7.5 or t >= 7.9:
			assert_float(SinkingMath.lightning(t)).is_equal(0.0)


# Validates: Requirements 3.2, 9.1
func test_lightning_and_rain_are_pure_and_repeatable() -> void:
	seed(FUZZER_SEED)
	var times: Array[float] = []
	for i: int in range(60):
		times.append(float(i) * 0.1 - 0.5)
	var first_light: Array[float] = []
	var first_rain: Array[float] = []
	for t: float in times:
		first_light.append(SinkingMath.lightning(t))
		first_rain.append(SinkingMath.rain_strength(t))
	var order: Array[int] = []
	for i: int in range(times.size()):
		order.append(i)
	order.shuffle()
	for i: int in order:
		assert_float(SinkingMath.lightning(times[i])).is_equal(first_light[i])
		assert_float(SinkingMath.rain_strength(times[i])).is_equal(first_rain[i])
