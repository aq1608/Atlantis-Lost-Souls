# Feature: ps1-post-process — PS1Math post-process property suite.
# Skeleton (tasks 4.1-4.9 add the property tests).
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible and replayable.
const FUZZER_SEED := 42
## Minimum fuzzer iterations per property test (Req 5.3 requires 500+).
const FUZZER_ITERATIONS := 500


## Coerces a 64-bit GDScript double to single precision (float32) via a
## PackedFloat32Array round-trip. GDScript has no native float32, so this
## mirrors the shader, which evaluates in 32-bit float.
static func _to_f32(v: float) -> float:
	var buffer := PackedFloat32Array([v])
	return buffer[0]


## Quantize reference computed entirely in float32-coerced steps to mirror
## ps1_post.gdshader / PS1Math.quantize (source of truth): the level index is
## floor(c * steps + 0.5), never roundf, so shader and GDScript agree at the
## midpoints (Req 3.4). Every intermediate and the result is coerced to float32
## so it stays comparable to the 32-bit shader output near level boundaries.
static func _quantize_ref_f32(c: float, n: int) -> float:
	var m := maxi(n, 2)
	var steps := _to_f32(float(m - 1))
	var scaled := _to_f32(_to_f32(_to_f32(c) * steps) + 0.5)
	var idx := _to_f32(floor(scaled))
	return _to_f32(clampf(_to_f32(idx / steps), 0.0, 1.0))


## Bayer threshold reference in float32-coerced steps. Uses posmod(row, 4) /
## posmod(col, 4) to match PS1Math.bayer_threshold's indexing exactly (GDScript
## `%` differs from posmod on negatives, so posmod is required for parity).
static func _bayer_ref_f32(col: int, row: int) -> float:
	var v := float(PS1Math.BAYER[posmod(row, 4)][posmod(col, 4)])
	return _to_f32((_to_f32(v) + 0.5) / 16.0)


## Dither reference in float32-coerced steps, mirroring PS1Math.dither: offset
## the channel by (threshold - 0.5) * strength, then clamp to [0, 1] (Req 4.5,
## 4.6). Every intermediate is coerced to float32.
static func _dither_ref_f32(c: float, col: int, row: int, strength: float) -> float:
	var offset := _to_f32((_bayer_ref_f32(col, row) - 0.5) * _to_f32(strength))
	return _to_f32(clampf(_to_f32(_to_f32(c) + offset), 0.0, 1.0))


## Trivial smoke test so a headless run is green while the property tests
## (tasks 4.1-4.9) are still pending.
func test_suite_loads() -> void:
	assert_bool(true).is_true()


# Feature: ps1-post-process, Property 1: Quantize maps to the nearest level
## Property 1 (Req 3.1, 3.3, 3.5): for any channel c in [0, 1] and level count
## n in [2, 256], PS1Math.quantize equals floor(c * (n - 1) + 0.5) / (n - 1)
## within 1.0e-6. A single FloatFuzzer(0, 1) drives determinism; two samples
## per iteration map one (c, n) pair into the required ranges.
func test_quantize_maps_to_nearest_level(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var c := fuzzer.next_value()
	var n := int(round(lerpf(2.0, 256.0, fuzzer.next_value())))
	var steps := float(n - 1)
	var expected := floorf(c * steps + 0.5) / steps
	assert_float(PS1Math.quantize(c, n)).is_equal_approx(expected, 1.0e-6)


# Feature: ps1-post-process, Property 2: Quantize round-half-up at midpoints
## Property 2 (Req 3.4): exhaustive (not fuzzed). For each n where n - 1 is a
## power of two, the exact midpoint c = (i + 0.5) / (n - 1) is representable, so
## floor(c * (n - 1) + 0.5) must round up to level i + 1. Enumerates all 255
## (n, i) cases; each must land on (i + 1) / (n - 1) within 1.0e-6.
func test_quantize_round_half_up_at_midpoints() -> void:
	for n in [2, 3, 5, 9, 17, 33, 65, 129]:
		var steps := float(n - 1)
		for i in range(0, n - 1):
			var c := (float(i) + 0.5) / steps
			var expected := (float(i) + 1.0) / steps
			assert_float(PS1Math.quantize(c, n)).is_equal_approx(expected, 1.0e-6)


# Feature: ps1-post-process, Property 3: Quantize output is a valid level in range
## Property 3 (Req 3.5, 3.6, 3.8): for any c in [0, 1] and n in [2, 256], the
## result is in [0, 1], equals one of the levels idx / (n - 1), and differs from
## c by at most half a step (0.5 / (n - 1)), all within 1.0e-6.
func test_quantize_output_is_a_valid_level(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var c := fuzzer.next_value()
	var n := int(round(lerpf(2.0, 256.0, fuzzer.next_value())))
	var steps := float(n - 1)
	var q := PS1Math.quantize(c, n)
	assert_float(q).is_between(0.0, 1.0)
	var nearest_level := roundf(q * steps) / steps
	assert_float(q).is_equal_approx(nearest_level, 1.0e-6)
	assert_float(absf(q - c)).is_less_equal(0.5 / steps + 1.0e-6)


# Feature: ps1-post-process, Property 4: Quantize is idempotent
## Property 4 (Req 3.7): for any c in [0, 1] and n in [2, 256], quantizing the
## result a second time at the same n matches the first result within 1.0e-6,
## so quantize is a fixed point on its own output.
func test_quantize_is_idempotent(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var c := fuzzer.next_value()
	var n := int(round(lerpf(2.0, 256.0, fuzzer.next_value())))
	var once := PS1Math.quantize(c, n)
	assert_float(PS1Math.quantize(once, n)).is_equal_approx(once, 1.0e-6)


# Feature: ps1-post-process, Property 5: Quantize guards level counts below two
## Property 5 (Req 3.9): for any c in [0, 1] and n in [-8, 1], quantize treats
## n as 2 (so the result equals quantize(c, 2)) and returns exactly 0.0 or 1.0
## with no division error.
func test_quantize_guards_level_counts_below_two(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var c := fuzzer.next_value()
	var n := int(round(lerpf(-8.0, 1.0, fuzzer.next_value())))
	var q := PS1Math.quantize(c, n)
	assert_float(q).is_equal_approx(PS1Math.quantize(c, 2), 1.0e-6)
	assert_float(minf(absf(q - 0.0), absf(q - 1.0))).is_less_equal(1.0e-6)


# Feature: ps1-post-process, Property 6: Dither offsets before quantize and stays in range
## Property 6 (Req 4.5, 4.6, 4.7): for any c in [0, 1], strength in [0, 1], and
## col/row over a wide range incl. negatives, PS1Math.dither equals
## clampf(c + (bayer_threshold - 0.5) * strength, 0, 1) within 1.0e-6 and lies
## in [0, 1].
func test_dither_offsets_before_quantize_and_stays_in_range(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var c := fuzzer.next_value()
	var strength := fuzzer.next_value()
	var col := int(lerpf(-1000.0, 1000.0, fuzzer.next_value()))
	var row := int(lerpf(-1000.0, 1000.0, fuzzer.next_value()))
	var threshold := PS1Math.bayer_threshold(col, row)
	var expected := clampf(c + (threshold - 0.5) * strength, 0.0, 1.0)
	var actual := PS1Math.dither(c, col, row, strength)
	assert_float(actual).is_equal_approx(expected, 1.0e-6)
	assert_float(actual).is_between(0.0, 1.0)


# Feature: ps1-post-process, Property 7: Bayer thresholds are correct, distinct, and bounded
## Property 7 (Req 4.1, 4.2, 4.3, 5.2): for any col/row incl. negatives,
## bayer_threshold equals (BAYER[posmod(row, 4)][posmod(col, 4)] + 0.5) / 16.0
## within 1.0e-6 and is strictly in (0, 1). A fixed scan of the 16 cells then
## asserts the thresholds are pairwise distinct (> 1.0e-6) and each in (0, 1).
func test_bayer_thresholds_are_correct_distinct_and_bounded(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var col := int(lerpf(-1000.0, 1000.0, fuzzer.next_value()))
	var row := int(lerpf(-1000.0, 1000.0, fuzzer.next_value()))
	var v := float(PS1Math.BAYER[posmod(row, 4)][posmod(col, 4)])
	assert_float(PS1Math.bayer_threshold(col, row)).is_equal_approx((v + 0.5) / 16.0, 1.0e-6)
	assert_float(PS1Math.bayer_threshold(col, row)).is_between(1.0e-6, 1.0 - 1.0e-6)
	var seen: Array[float] = []
	for r in range(0, 4):
		for co in range(0, 4):
			var t := PS1Math.bayer_threshold(co, r)
			assert_float(t).is_between(1.0e-6, 1.0 - 1.0e-6)
			for prev in seen:
				assert_float(absf(t - prev)).is_greater(1.0e-6)
			seen.append(t)


# Feature: ps1-post-process, Property 8: Quantize/dither parity with the shader
## Property 8 (Req 3.1, 3.4, 4.5, 5.3, 5.4): for any c in [0, 1], n in [2, 256],
## strength in [0, 1], col/row, dither matches the float32 reference within
## 0.0001 always. Quantize matches within 0.0001 EXCEPT near a half-step level
## boundary (within 1.0e-5 of a half-integer of c * steps), where the two
## precisions may select adjacent levels and the strict check is skipped.
func test_quantize_dither_parity_with_shader(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var c := fuzzer.next_value()
	var n := int(round(lerpf(2.0, 256.0, fuzzer.next_value())))
	var strength := fuzzer.next_value()
	var col := int(lerpf(-1000.0, 1000.0, fuzzer.next_value()))
	var row := int(lerpf(-1000.0, 1000.0, fuzzer.next_value()))
	assert_float(PS1Math.dither(c, col, row, strength)).is_equal_approx(
		_dither_ref_f32(c, col, row, strength), 0.0001
	)
	var steps := float(maxi(n, 2) - 1)
	var scaled := c * steps
	if absf(scaled - floorf(scaled) - 0.5) < 1.0e-5:
		return
	assert_float(PS1Math.quantize(c, n)).is_equal_approx(_quantize_ref_f32(c, n), 0.0001)


# Feature: ps1-post-process, Property 9: Post math functions are pure and deterministic
## Property 9 (Req 5.1): PS1Math.quantize, bayer_threshold, and dither are pure,
## so calling each twice with identical arguments yields bit-identical results.
## They read only their parameters (no node, GPU, uniform, or global mutable
## state), so repeated calls must return the exact same bits.
func test_post_math_functions_are_pure(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var c := fuzzer.next_value()
	var n := int(round(lerpf(2.0, 256.0, fuzzer.next_value())))
	var strength := fuzzer.next_value()
	var col := int(lerpf(-1000.0, 1000.0, fuzzer.next_value()))
	var row := int(lerpf(-1000.0, 1000.0, fuzzer.next_value()))
	var quantize_a := PS1Math.quantize(c, n)
	var quantize_b := PS1Math.quantize(c, n)
	assert_bool(quantize_a == quantize_b).is_true()
	var bayer_a := PS1Math.bayer_threshold(col, row)
	var bayer_b := PS1Math.bayer_threshold(col, row)
	assert_bool(bayer_a == bayer_b).is_true()
	var dither_a := PS1Math.dither(c, col, row, strength)
	var dither_b := PS1Math.dither(c, col, row, strength)
	assert_bool(dither_a == dither_b).is_true()
