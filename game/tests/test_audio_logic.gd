# Feature: audio-atmosphere — AudioLogic property suite.
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible and replayable.
const FUZZER_SEED := 42
## Minimum fuzzer iterations per property test (500+ per the testing rule).
const FUZZER_ITERATIONS := 500
## Fuzzed interval bounds are drawn from [BOUND_LOW, BOUND_HIGH] so swapped bounds occur.
const BOUND_LOW := -10.0
const BOUND_HIGH := 70.0
## Fuzzed rolls are drawn from [ROLL_LOW, ROLL_HIGH], which includes out-of-range rolls.
const ROLL_LOW := -2.0
const ROLL_HIGH := 3.0
## Margin that keeps "below 0" and "above 1" rolls strictly outside [0, 1].
const ROLL_MARGIN := 0.001
## Fuzzed positive speeds (m/s) and strides (m) are drawn from these ranges (step_interval).
const SPEED_MIN := 0.01
const SPEED_MAX := 10.0
const STRIDE_MIN := 0.1
const STRIDE_MAX := 5.0
## Fuzzed non-positive speeds and strides are drawn from [NONPOSITIVE_LOW, 0].
const NONPOSITIVE_LOW := -5.0
## Tolerance for the approximate truth table checks.
const EPSILON := 0.000001

# ---------------------------------------------------------------------------
# next_interval (task 2.1)
# ---------------------------------------------------------------------------


# Feature: audio-atmosphere, Property 1: next_interval stays within its bounds
## For any bounds (possibly swapped) and any roll (possibly outside [0, 1]), the result lies
## between the smaller and the larger bound inclusive. Fuzzed, seed 42, 500 iterations.
func test_next_interval_within_bounds(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var a: float = lerpf(BOUND_LOW, BOUND_HIGH, fuzzer.next_value())
	var b: float = lerpf(BOUND_LOW, BOUND_HIGH, fuzzer.next_value())
	var roll: float = lerpf(ROLL_LOW, ROLL_HIGH, fuzzer.next_value())
	var result: float = AudioLogic.next_interval(a, b, roll)
	assert_float(result).is_greater_equal(minf(a, b))
	assert_float(result).is_less_equal(maxf(a, b))


# Feature: audio-atmosphere, Property 2: next_interval is monotonic in the roll
## For any bounds and rolls r1 <= r2, next_interval(r1) <= next_interval(r2).
## Fuzzed, seed 42, 500 iterations.
func test_next_interval_monotonic_in_roll(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var a: float = lerpf(BOUND_LOW, BOUND_HIGH, fuzzer.next_value())
	var b: float = lerpf(BOUND_LOW, BOUND_HIGH, fuzzer.next_value())
	var roll_1: float = lerpf(ROLL_LOW, ROLL_HIGH, fuzzer.next_value())
	var roll_2: float = lerpf(ROLL_LOW, ROLL_HIGH, fuzzer.next_value())
	var low_roll: float = minf(roll_1, roll_2)
	var high_roll: float = maxf(roll_1, roll_2)
	assert_float(AudioLogic.next_interval(a, b, low_roll)).is_less_equal(
		AudioLogic.next_interval(a, b, high_roll)
	)


# Feature: audio-atmosphere, Property 3: Pure functions are deterministic (next_interval)
## Two calls with the same arguments return identical values.
## Fuzzed, seed 42, 500 iterations.
func test_next_interval_deterministic(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var a: float = lerpf(BOUND_LOW, BOUND_HIGH, fuzzer.next_value())
	var b: float = lerpf(BOUND_LOW, BOUND_HIGH, fuzzer.next_value())
	var roll: float = lerpf(ROLL_LOW, ROLL_HIGH, fuzzer.next_value())
	var first: float = AudioLogic.next_interval(a, b, roll)
	var second: float = AudioLogic.next_interval(a, b, roll)
	assert_float(first).is_equal(second)


# Feature: audio-atmosphere, Property 4: Equal bounds give that value
## When min_s == max_s == v, every roll returns v. Fuzzed, seed 42, 500 iterations.
func test_next_interval_equal_bounds_return_bound(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var v: float = lerpf(BOUND_LOW, BOUND_HIGH, fuzzer.next_value())
	var roll: float = lerpf(ROLL_LOW, ROLL_HIGH, fuzzer.next_value())
	assert_float(AudioLogic.next_interval(v, v, roll)).is_equal(v)


# Feature: audio-atmosphere, Property 5: next_interval is symmetric in its bounds
## Swapping the two bounds gives the same result as the ordered bounds.
## Fuzzed, seed 42, 500 iterations.
func test_next_interval_swap_symmetry(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var a: float = lerpf(BOUND_LOW, BOUND_HIGH, fuzzer.next_value())
	var b: float = lerpf(BOUND_LOW, BOUND_HIGH, fuzzer.next_value())
	var roll: float = lerpf(ROLL_LOW, ROLL_HIGH, fuzzer.next_value())
	assert_float(AudioLogic.next_interval(a, b, roll)).is_equal(
		AudioLogic.next_interval(b, a, roll)
	)
	assert_float(AudioLogic.next_interval(minf(a, b), maxf(a, b), roll)).is_equal(
		AudioLogic.next_interval(maxf(a, b), minf(a, b), roll)
	)


# Feature: audio-atmosphere, Property 6: Out-of-range rolls clamp
## A roll below 0 equals the roll-0 result (the lower bound). A roll above 1 equals the roll-1
## result (the upper bound). Fuzzed, seed 42, 500 iterations.
func test_next_interval_out_of_range_rolls_clamp(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var a: float = lerpf(BOUND_LOW, BOUND_HIGH, fuzzer.next_value())
	var b: float = lerpf(BOUND_LOW, BOUND_HIGH, fuzzer.next_value())
	var below: float = lerpf(ROLL_LOW, -ROLL_MARGIN, fuzzer.next_value())
	var above: float = lerpf(1.0 + ROLL_MARGIN, ROLL_HIGH, fuzzer.next_value())
	assert_float(AudioLogic.next_interval(a, b, below)).is_equal(minf(a, b))
	assert_float(AudioLogic.next_interval(a, b, below)).is_equal(
		AudioLogic.next_interval(a, b, 0.0)
	)
	assert_float(AudioLogic.next_interval(a, b, above)).is_equal(maxf(a, b))
	assert_float(AudioLogic.next_interval(a, b, above)).is_equal(
		AudioLogic.next_interval(a, b, 1.0)
	)


# Feature: audio-atmosphere, Property 1/4/5/6: next_interval truth table
## Fixed examples for exact endpoints, midpoint, equal bounds, swapped bounds, and clamped rolls.
func test_next_interval_truth_table() -> void:
	assert_float(AudioLogic.next_interval(2.0, 6.0, 0.0)).is_equal(2.0)
	assert_float(AudioLogic.next_interval(2.0, 6.0, 1.0)).is_equal(6.0)
	assert_float(AudioLogic.next_interval(2.0, 6.0, 0.5)).is_equal(4.0)
	assert_float(AudioLogic.next_interval(3.0, 3.0, 0.7)).is_equal(3.0)
	assert_float(AudioLogic.next_interval(6.0, 2.0, 0.5)).is_equal(4.0)
	assert_float(AudioLogic.next_interval(2.0, 6.0, -1.0)).is_equal(
		AudioLogic.next_interval(2.0, 6.0, 0.0)
	)
	assert_float(AudioLogic.next_interval(2.0, 6.0, 2.0)).is_equal(
		AudioLogic.next_interval(2.0, 6.0, 1.0)
	)


# ---------------------------------------------------------------------------
# step_interval (task 2.2)
# ---------------------------------------------------------------------------


# Feature: audio-atmosphere, Property 7: step_interval returns zero for no movement (speed)
## For any speed <= 0 (including exactly 0), any stride and any bounds, the result is 0.0.
## Fuzzed, seed 42, 500 iterations.
func test_step_interval_zero_for_non_positive_speed(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	# Values above 0 collapse to exactly 0.0, so the boundary is hit often.
	var speed: float = minf(0.0, lerpf(NONPOSITIVE_LOW, 1.0, fuzzer.next_value()))
	var stride: float = lerpf(NONPOSITIVE_LOW, STRIDE_MAX, fuzzer.next_value())
	var a: float = lerpf(BOUND_LOW, BOUND_HIGH, fuzzer.next_value())
	var b: float = lerpf(BOUND_LOW, BOUND_HIGH, fuzzer.next_value())
	assert_float(AudioLogic.step_interval(speed, stride, a, b)).is_equal(0.0)


# Feature: audio-atmosphere, Property 7: step_interval returns zero for no movement (stride)
## For any stride_m <= 0 (including exactly 0), any speed and any bounds, the result is 0.0.
## Fuzzed, seed 42, 500 iterations.
func test_step_interval_zero_for_non_positive_stride(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var stride: float = minf(0.0, lerpf(NONPOSITIVE_LOW, 1.0, fuzzer.next_value()))
	var speed: float = lerpf(NONPOSITIVE_LOW, SPEED_MAX, fuzzer.next_value())
	var a: float = lerpf(BOUND_LOW, BOUND_HIGH, fuzzer.next_value())
	var b: float = lerpf(BOUND_LOW, BOUND_HIGH, fuzzer.next_value())
	assert_float(AudioLogic.step_interval(speed, stride, a, b)).is_equal(0.0)


# Feature: audio-atmosphere, Property 8: step_interval stays within its bounds
## For speed > 0, stride_m > 0 and any bounds (possibly swapped), the result lies between the
## smaller and the larger bound inclusive. Fuzzed, seed 42, 500 iterations.
func test_step_interval_within_bounds(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var speed: float = lerpf(SPEED_MIN, SPEED_MAX, fuzzer.next_value())
	var stride: float = lerpf(STRIDE_MIN, STRIDE_MAX, fuzzer.next_value())
	var a: float = lerpf(BOUND_LOW, BOUND_HIGH, fuzzer.next_value())
	var b: float = lerpf(BOUND_LOW, BOUND_HIGH, fuzzer.next_value())
	var result: float = AudioLogic.step_interval(speed, stride, a, b)
	assert_float(result).is_greater_equal(minf(a, b))
	assert_float(result).is_less_equal(maxf(a, b))


# Feature: audio-atmosphere, Property 9: step_interval never increases as speed increases
## For stride_m > 0, any bounds and speeds 0 < s1 <= s2, the faster speed never gives a longer
## interval. Fuzzed, seed 42, 500 iterations.
func test_step_interval_non_increasing_in_speed(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var speed_1: float = lerpf(SPEED_MIN, SPEED_MAX, fuzzer.next_value())
	var speed_2: float = lerpf(SPEED_MIN, SPEED_MAX, fuzzer.next_value())
	var slow: float = minf(speed_1, speed_2)
	var fast: float = maxf(speed_1, speed_2)
	var stride: float = lerpf(STRIDE_MIN, STRIDE_MAX, fuzzer.next_value())
	var a: float = lerpf(BOUND_LOW, BOUND_HIGH, fuzzer.next_value())
	var b: float = lerpf(BOUND_LOW, BOUND_HIGH, fuzzer.next_value())
	assert_float(AudioLogic.step_interval(slow, stride, a, b)).is_greater_equal(
		AudioLogic.step_interval(fast, stride, a, b)
	)


# Feature: audio-atmosphere, Property 8: step_interval is symmetric in its bounds
## Swapping min_s and max_s gives the same result (bounds swap like next_interval).
## Fuzzed, seed 42, 500 iterations.
func test_step_interval_swap_symmetry(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var speed: float = lerpf(SPEED_MIN, SPEED_MAX, fuzzer.next_value())
	var stride: float = lerpf(STRIDE_MIN, STRIDE_MAX, fuzzer.next_value())
	var a: float = lerpf(BOUND_LOW, BOUND_HIGH, fuzzer.next_value())
	var b: float = lerpf(BOUND_LOW, BOUND_HIGH, fuzzer.next_value())
	assert_float(AudioLogic.step_interval(speed, stride, a, b)).is_equal(
		AudioLogic.step_interval(speed, stride, b, a)
	)


# Feature: audio-atmosphere, Property 3: Pure functions are deterministic (step_interval)
## Two calls with identical arguments return identical values, for any speed and stride
## (including non-positive ones). Fuzzed, seed 42, 500 iterations.
func test_step_interval_deterministic(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var speed: float = lerpf(NONPOSITIVE_LOW, SPEED_MAX, fuzzer.next_value())
	var stride: float = lerpf(NONPOSITIVE_LOW, STRIDE_MAX, fuzzer.next_value())
	var a: float = lerpf(BOUND_LOW, BOUND_HIGH, fuzzer.next_value())
	var b: float = lerpf(BOUND_LOW, BOUND_HIGH, fuzzer.next_value())
	var first: float = AudioLogic.step_interval(speed, stride, a, b)
	var second: float = AudioLogic.step_interval(speed, stride, a, b)
	assert_float(first).is_equal(second)


# Feature: audio-atmosphere, Property 3/7/8: step_interval truth table
## Fixed examples for no movement, an unclamped result, and both clamps.
func test_step_interval_truth_table() -> void:
	assert_float(AudioLogic.step_interval(0.0, 1.6, 0.4, 3.0)).is_equal(0.0)
	assert_float(AudioLogic.step_interval(-1.0, 1.6, 0.4, 3.0)).is_equal(0.0)
	assert_float(AudioLogic.step_interval(1.2, 0.0, 0.4, 3.0)).is_equal(0.0)
	assert_float(AudioLogic.step_interval(1.2, -1.0, 0.4, 3.0)).is_equal(0.0)
	assert_float(AudioLogic.step_interval(1.2, 1.6, 0.4, 3.0)).is_equal_approx(1.6 / 1.2, EPSILON)
	assert_float(AudioLogic.step_interval(100.0, 1.0, 0.4, 3.0)).is_equal(0.4)
	assert_float(AudioLogic.step_interval(0.1, 1.0, 0.4, 3.0)).is_equal(3.0)
	assert_float(AudioLogic.step_interval(1.2, 1.6, 3.0, 0.4)).is_equal_approx(
		AudioLogic.step_interval(1.2, 1.6, 0.4, 3.0), EPSILON
	)
