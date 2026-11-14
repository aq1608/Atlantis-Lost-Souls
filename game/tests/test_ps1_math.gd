# Feature: ps1-renderer-core — PS1Math property-based test suite.
# Skeleton only: shared fuzzer config, float32-aware reference helpers, and a smoke test.
# The eight property tests (Properties 1-8) are added by tasks 4.1-4.8.
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible and replayable.
const FUZZER_SEED := 42
## Minimum fuzzer iterations per property test (Req 8.1 requires 500+).
const FUZZER_ITERATIONS := 500


## Coerces a 64-bit GDScript double to single precision (float32) via a
## PackedFloat32Array round-trip. GDScript has no native float32, so this
## mirrors the shader, which evaluates in 32-bit float.
static func _to_f32(v: float) -> float:
	var buffer := PackedFloat32Array([v])
	return buffer[0]


## Snap reference computed entirely in float32-coerced steps to mirror the
## shader (source of truth): floor(ndc * half_res + 0.5) / half_res per
## component. Every intermediate and the result is coerced to float32 so it
## stays comparable to the 32-bit shader output near grid-cell boundaries.
static func _snap_ref_f32(ndc: Vector2, resolution: Vector2) -> Vector2:
	return Vector2(_snap_axis_f32(ndc.x, resolution.x), _snap_axis_f32(ndc.y, resolution.y))


## Single-axis float32 snap reference. Split out so _snap_ref_f32 stays small
## and every step (half-res, scale, offset, floor, divide) is float32-coerced.
static func _snap_axis_f32(ndc: float, resolution: float) -> float:
	var half_res := _to_f32(resolution * 0.5)
	var scaled := _to_f32(_to_f32(ndc * half_res) + 0.5)
	var snapped := _to_f32(floorf(scaled))
	return _to_f32(snapped / half_res)


## Fog reference: clamp((depth - near) / max(far - near, 0.0001), 0, 1).
## Kept in double precision; parity tests compare it within a looser 0.001
## tolerance, so float32 coercion is not required here.
static func _fog_ref(depth: float, near: float, far: float) -> float:
	return clampf((depth - near) / maxf(far - near, 0.0001), 0.0, 1.0)


## Trivial smoke test so a headless run is green while the property tests
## (tasks 4.1-4.8) are still pending.
func test_suite_loads() -> void:
	assert_bool(true).is_true()


# Feature: ps1-renderer-core, Property 1: Snap parity with the shader
## Property 1 (Req 1.4, 8.1): for any NDC in ~[-2, 2] and resolution in
## [1, 4096], PS1Math.snap_ndc matches the float32-coerced snap reference
## (which mirrors the 32-bit shader) within 1.0e-6 per component. A single
## FloatFuzzer(0, 1) drives determinism from fuzzer_seed; four samples per
## iteration map one (ndc, resolution) pair into the required ranges.
func test_snap_parity_with_shader(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	# fuzzer_iterations/fuzzer_seed are read by the gdUnit4 runner off this
	# signature (Fuzzer.ARGUMENT_ITERATIONS/ARGUMENT_SEED), so the names are
	# fixed by the framework. Assert their configured values both to document
	# that contract and to keep them referenced for the linter.
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var ndc := Vector2(lerpf(-2.0, 2.0, fuzzer.next_value()), lerpf(-2.0, 2.0, fuzzer.next_value()))
	var resolution := Vector2(
		lerpf(1.0, 4096.0, fuzzer.next_value()), lerpf(1.0, 4096.0, fuzzer.next_value())
	)
	var actual := PS1Math.snap_ndc(ndc, resolution)
	var expected := _snap_ref_f32(ndc, resolution)
	assert_float(actual.x).is_equal_approx(expected.x, 1.0e-6)
	assert_float(actual.y).is_equal_approx(expected.y, 1.0e-6)


# Feature: ps1-renderer-core, Property 2: Snap result lies on the pixel grid
## Property 2 (Req 1.5, 8.4): for any NDC in ~[-2, 2] and resolution in
## [1, 4096], each component of PS1Math.snap_ndc's own output, multiplied by
## its half-resolution component, lands on an integer within 1.0e-3. The
## on-grid reconstruction error is ~2.4e-4 in float32 and ~4.5e-13 in float64,
## so 1.0e-3 holds in either precision. Same FloatFuzzer(0, 1) determinism as
## Property 1: four samples per iteration map one (ndc, resolution) pair.
func test_snap_result_lies_on_pixel_grid(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	# fuzzer_iterations/fuzzer_seed are read by the gdUnit4 runner off this
	# signature; assert their configured values to keep them referenced.
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var ndc := Vector2(lerpf(-2.0, 2.0, fuzzer.next_value()), lerpf(-2.0, 2.0, fuzzer.next_value()))
	var resolution := Vector2(
		lerpf(1.0, 4096.0, fuzzer.next_value()), lerpf(1.0, 4096.0, fuzzer.next_value())
	)
	var snapped := PS1Math.snap_ndc(ndc, resolution)
	var half_res := resolution * 0.5
	var px := snapped.x * half_res.x
	var py := snapped.y * half_res.y
	assert_float(absf(px - roundf(px))).is_less_equal(1.0e-3)
	assert_float(absf(py - roundf(py))).is_less_equal(1.0e-3)


# Feature: ps1-renderer-core, Property 3: Snap is idempotent
## Property 3 (Req 1.6, 8.4): for any NDC in ~[-2, 2] and resolution in
## [1, 4096], snapping the result of PS1Math.snap_ndc a second time matches
## the first result within 1.0e-4 per component. snap_ndc's output is already
## on the pixel grid, so re-snapping is a fixed point. Same FloatFuzzer(0, 1)
## determinism as Properties 1-2: four samples per iteration map one
## (ndc, resolution) pair into the required ranges.
func test_snap_is_idempotent(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	# fuzzer_iterations/fuzzer_seed are read by the gdUnit4 runner off this
	# signature; assert their configured values to keep them referenced.
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var ndc := Vector2(lerpf(-2.0, 2.0, fuzzer.next_value()), lerpf(-2.0, 2.0, fuzzer.next_value()))
	var resolution := Vector2(
		lerpf(1.0, 4096.0, fuzzer.next_value()), lerpf(1.0, 4096.0, fuzzer.next_value())
	)
	var once := PS1Math.snap_ndc(ndc, resolution)
	var twice := PS1Math.snap_ndc(once, resolution)
	assert_float(twice.x).is_equal_approx(once.x, 1.0e-4)
	assert_float(twice.y).is_equal_approx(once.y, 1.0e-4)


# Feature: ps1-renderer-core, Property 4: Fog factor stays in range
## Property 4 (Req 4.3, 4.7, 8.5): for any depth, near, and far across wide
## ranges that include the degenerate far <= near case, PS1Math.fog_factor
## returns a value within [0.0, 1.0] and never raises a division error. The
## impl floors the denominator with maxf(far - near, 0.0001), so far <= near
## cannot divide by zero, and clampf keeps the result in range. near and far
## are sampled independently so far can be <, ==, or > near. Same
## FloatFuzzer(0, 1) determinism as Properties 1-3: three samples per
## iteration map one (depth, near, far) triple into the required ranges.
func test_fog_factor_stays_in_range(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	# fuzzer_iterations/fuzzer_seed are read by the gdUnit4 runner off this
	# signature; assert their configured values to keep them referenced.
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var depth := lerpf(-100.0, 100000.0, fuzzer.next_value())
	var near := lerpf(0.0, 100000.0, fuzzer.next_value())
	var far := lerpf(0.0, 100000.0, fuzzer.next_value())
	var f := PS1Math.fog_factor(depth, near, far)
	# is_between alone does not reject NaN (NaN compares false both ways), so
	# assert finiteness explicitly via is_nan and a magnitude bound.
	assert_bool(is_nan(f)).is_false()
	assert_bool(absf(f) <= 1.0).is_true()
	assert_float(f).is_between(0.0, 1.0)


# Feature: ps1-renderer-core, Property 5: Fog factor is monotonic in depth
## Property 5 (Req 4.4): for any two depths d1 <= d2 evaluated at the same
## near/far, PS1Math.fog_factor(d1) <= fog_factor(d2). The impl divides by the
## positive floored denominator maxf(far - near, 0.0001) and clamps with
## clampf, both non-decreasing in depth, so the factor never decreases as depth
## grows. near and far are sampled in [0, 100000]; two depths are drawn from a
## wide range and ordered d1 = min, d2 = max. Same FloatFuzzer(0, 1) determinism
## as Properties 1-4: four samples per iteration map one (near, far, a, b) set.
func test_fog_factor_is_monotonic_in_depth(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	# fuzzer_iterations/fuzzer_seed are read by the gdUnit4 runner off this
	# signature; assert their configured values to keep them referenced.
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var near := lerpf(0.0, 100000.0, fuzzer.next_value())
	var far := lerpf(0.0, 100000.0, fuzzer.next_value())
	var a := lerpf(-100.0, 100000.0, fuzzer.next_value())
	var b := lerpf(-100.0, 100000.0, fuzzer.next_value())
	var d1 := minf(a, b)
	var d2 := maxf(a, b)
	assert_float(PS1Math.fog_factor(d1, near, far)).is_less_equal(PS1Math.fog_factor(d2, near, far))


# Feature: ps1-renderer-core, Property 6: Fog factor endpoints
## Property 6 (Req 4.5): for any valid near < far pair, PS1Math.fog_factor
## returns 0.0 for any depth at or before near and 1.0 for any depth at or
## beyond far. The impl is clampf((depth - near) / maxf(far - near, 0.0001)):
## depth <= near makes the numerator <= 0 so the clamp pins it to 0.0, and
## depth >= far makes the ratio >= 1 so the clamp pins it to 1.0. Same
## FloatFuzzer(0, 1) determinism as Properties 1-5: four samples per iteration
## build one near < far pair plus the two endpoint deltas.
func test_fog_factor_endpoints(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	# fuzzer_iterations/fuzzer_seed are read by the gdUnit4 runner off this
	# signature; assert their configured values to keep them referenced.
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var near := lerpf(0.0, 50000.0, fuzzer.next_value())
	var far := near + lerpf(1.0, 50000.0, fuzzer.next_value())
	var low_delta := lerpf(0.0, 100.0, fuzzer.next_value())
	var high_delta := lerpf(0.0, 100.0, fuzzer.next_value())
	assert_float(PS1Math.fog_factor(near, near, far)).is_equal(0.0)
	assert_float(PS1Math.fog_factor(near - low_delta, near, far)).is_equal(0.0)
	assert_float(PS1Math.fog_factor(far, near, far)).is_equal(1.0)
	assert_float(PS1Math.fog_factor(far + high_delta, near, far)).is_equal(1.0)


# Feature: ps1-renderer-core, Property 7: Fog parity with the shader
## Property 7 (Req 4.6, 8.1): for any depth, near, and far across wide ranges
## that include the degenerate far <= near case, PS1Math.fog_factor matches
## the fog reference formula (the shader source of truth) within 0.001 for the
## same inputs. Both impl and reference are the same double-precision formula,
## so there is no float32-vs-double subtlety here; 0.001 is a comfortable
## tolerance. near and far are sampled independently so far can be <, ==, or >
## near. Same FloatFuzzer(0, 1) determinism as Properties 1-6: three samples
## per iteration map one (depth, near, far) triple into the required ranges.
func test_fog_parity_with_shader(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	# fuzzer_iterations/fuzzer_seed are read by the gdUnit4 runner off this
	# signature; assert their configured values to keep them referenced.
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var depth := lerpf(-100.0, 100000.0, fuzzer.next_value())
	var near := lerpf(0.0, 100000.0, fuzzer.next_value())
	var far := lerpf(0.0, 100000.0, fuzzer.next_value())
	assert_float(PS1Math.fog_factor(depth, near, far)).is_equal_approx(
		_fog_ref(depth, near, far), 0.001
	)


# Feature: ps1-renderer-core, Property 8: PS1Math functions are pure and deterministic
## Property 8 (Req 8.3): PS1Math.snap_ndc and PS1Math.fog_factor are pure, so
## calling each twice with identical arguments yields bit-identical results.
## They read only their parameters (no node, GPU, uniform, or global mutable
## state), so repeated calls must return the exact same bits. Vector2 equality
## uses the exact assert_vector(...).is_equal(...); float equality uses exact
## == via assert_bool. Same FloatFuzzer(0, 1) determinism as Properties 1-7.
func test_ps1math_functions_are_pure(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	# fuzzer_iterations/fuzzer_seed are read by the gdUnit4 runner off this
	# signature; assert their configured values to keep them referenced.
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var ndc := Vector2(lerpf(-2.0, 2.0, fuzzer.next_value()), lerpf(-2.0, 2.0, fuzzer.next_value()))
	var resolution := Vector2(
		lerpf(1.0, 4096.0, fuzzer.next_value()), lerpf(1.0, 4096.0, fuzzer.next_value())
	)
	var snap1 := PS1Math.snap_ndc(ndc, resolution)
	var snap2 := PS1Math.snap_ndc(ndc, resolution)
	assert_vector(snap1).is_equal(snap2)
	var depth := lerpf(-100.0, 100000.0, fuzzer.next_value())
	var near := lerpf(0.0, 100000.0, fuzzer.next_value())
	var far := lerpf(0.0, 100000.0, fuzzer.next_value())
	var fog1 := PS1Math.fog_factor(depth, near, far)
	var fog2 := PS1Math.fog_factor(depth, near, far)
	assert_bool(fog1 == fog2).is_true()


# Feature: ps1-renderer-core, Req 1.7: snap_ndc pass-through for non-positive resolution
## Non-positive resolution guard (Req 1.7): when either resolution component is
## <= 0.0, snap_ndc returns the NDC unchanged (no division). A plain example
## test (not fuzzed) that locks the guard added in task 6.1 for a zero or
## negative component. assert_vector(...).is_equal(...) is exact, so these
## assert the result is bit-identical to the input.
func test_snap_ndc_passes_through_for_non_positive_resolution() -> void:
	var ndc := Vector2(0.37, -1.25)
	assert_vector(PS1Math.snap_ndc(ndc, Vector2(0.0, 240.0))).is_equal(ndc)
	assert_vector(PS1Math.snap_ndc(ndc, Vector2(320.0, 0.0))).is_equal(ndc)
	assert_vector(PS1Math.snap_ndc(ndc, Vector2(-320.0, 240.0))).is_equal(ndc)
	assert_vector(PS1Math.snap_ndc(ndc, Vector2(0.0, 0.0))).is_equal(ndc)
	assert_vector(PS1Math.snap_ndc(ndc, Vector2(-1.0, -1.0))).is_equal(ndc)
