# Feature: prologue-sound -- the rougher sea, the foam and the rain fade in SinkingMath (Group M).
# Asserts relations (monotone, bounded, exact at nodes), not the formulas.
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible.
const FUZZER_SEED: int = 42
## Minimum fuzzer iterations per property test.
const FUZZER_ITERATIONS: int = 500
const EPS: float = 1e-9


## Index of the cell of `nodes` that holds v, found without SinkingMath's private helper.
static func _cell_of(nodes: Array[float], v: float) -> int:
	var found: int = 0
	for i: int in range(nodes.size() - 1):
		if v >= nodes[i]:
			found = i
	return found


## The interpolation of the three node heights of the PlaneMesh triangle that holds (a, c).
static func _triangle_height(a: float, c: float, t: float) -> float:
	var i: int = _cell_of(SinkingMath.SEA_A_NODES, a)
	var j: int = _cell_of(SinkingMath.SEA_C_NODES, c)
	var da: float = SinkingMath.SEA_A_NODES[i + 1] - SinkingMath.SEA_A_NODES[i]
	var dc: float = SinkingMath.SEA_C_NODES[j + 1] - SinkingMath.SEA_C_NODES[j]
	var u: float = (a - SinkingMath.SEA_A_NODES[i]) / da
	var v: float = (c - SinkingMath.SEA_C_NODES[j]) / dc
	var h00: float = SinkingMath.sea_node_height(i, j, t)
	var h10: float = SinkingMath.sea_node_height(i + 1, j, t)
	var h01: float = SinkingMath.sea_node_height(i, j + 1, t)
	var h11: float = SinkingMath.sea_node_height(i + 1, j + 1, t)
	if u + v <= 1.0:
		return h00 * (1.0 - u - v) + h10 * u + h01 * v
	return h11 * (u + v - 1.0) + h01 * (1.0 - u) + h10 * (1.0 - v)


# Feature: prologue-sound, Property 31: The swells grow and stay bounded
# Validates: Requirements 29.1, 29.2, 29.3, 29.12
func test_the_swells_grow_and_stay_bounded(
	fuzzer := FloatFuzzer.new(-2.0, 24.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var t1: float = fuzzer.next_value()
	var t2: float = fuzzer.next_value()
	var a: float = minf(t1, t2)
	var b: float = maxf(t1, t2)
	assert_bool(SinkingMath.wave_amplitude(b) >= SinkingMath.wave_amplitude(a)).is_true()
	assert_bool(SinkingMath.crest_sharpness(b) >= SinkingMath.crest_sharpness(a)).is_true()
	assert_bool(SinkingMath.cap_threshold(b) <= SinkingMath.cap_threshold(a)).is_true()
	assert_float(SinkingMath.wave_amplitude(minf(a, 8.0))).is_equal(0.8)
	assert_float(SinkingMath.crest_sharpness(minf(a, 8.0))).is_equal(0.0)
	assert_float(SinkingMath.cap_threshold(minf(a, 8.0))).is_equal(1.0)
	assert_float(SinkingMath.wave_amplitude(maxf(b, 12.0))).is_equal_approx(3.6, EPS)
	assert_float(SinkingMath.crest_sharpness(maxf(b, 12.0))).is_equal_approx(0.6, EPS)
	assert_float(SinkingMath.cap_threshold(maxf(b, 16.0))).is_equal_approx(0.7, EPS)
	var x: float = fuzzer.next_value() * 20.0
	var z: float = fuzzer.next_value() * 20.0
	assert_bool(absf(SinkingMath.wave_norm(x, z, a)) <= 1.0 + EPS).is_true()
	var h: float = absf(SinkingMath.wave_height(x, z, a))
	assert_bool(h <= SinkingMath.wave_amplitude(a) + EPS).is_true()
	var v: float = fuzzer.next_value() / 12.0 - 1.0
	var c: float = clampf(fuzzer.next_value() / 24.0, 0.0, 1.0)
	assert_bool(absf(SinkingMath.crest_shape(v, c)) <= 1.0 + EPS).is_true()


# Feature: prologue-sound, Property 27: The foam grows and never sinks into the sea
# Validates: Requirements 25.6, 25.7
func test_the_foam_grows_and_never_sinks_into_the_sea(
	fuzzer := FloatFuzzer.new(-1.0, 20.0),
	index_fuzzer := IntFuzzer.new(0, SinkingMath.FOAM_COUNT - 1),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var i: int = index_fuzzer.next_value()
	var t1: float = fuzzer.next_value()
	var t2: float = fuzzer.next_value()
	var a: float = clampf(minf(t1, t2), SinkingMath.SINK_START_S, SinkingMath.SINK_END_S)
	var b: float = clampf(maxf(t1, t2), SinkingMath.SINK_START_S, SinkingMath.SINK_END_S)
	assert_bool(SinkingMath.foam_scale(i, b) >= SinkingMath.foam_scale(i, a)).is_true()
	var za: float = absf(SinkingMath.foam_position(i, a).z)
	var zb: float = absf(SinkingMath.foam_position(i, b).z)
	assert_bool(zb <= za + EPS).is_true()
	var outside: bool = t1 <= SinkingMath.FOAM_START_S or t1 >= SinkingMath.FOAM_END_S
	if outside:
		assert_float(SinkingMath.foam_scale(i, t1)).is_equal(0.0)
	else:
		assert_float(SinkingMath.foam_scale(i, t1)).is_greater(0.0)
	var pos: Vector3 = SinkingMath.foam_position(i, t1)
	var floor_y: float = SinkingMath.sea_mesh_height(pos.x, pos.z, t1) + SinkingMath.FOAM_LIFT_M
	# pos is a Vector3 (32-bit floats), floor_y is a 64-bit float: allow the 32-bit rounding.
	assert_bool(pos.y >= floor_y - 1e-5).is_true()


# Feature: prologue-sound, Property 33: The mirror height is the drawn grid
# Validates: Requirements 29.5, 29.6, 31.6
func test_sea_mesh_height_matches_the_drawn_grid(
	fuzzer := FloatFuzzer.new(-199.0, 199.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var a: float = fuzzer.next_value()
	var c: float = fuzzer.next_value()
	var t: float = absf(fuzzer.next_value()) / 199.0 * 20.0
	var xz: Vector2 = SinkingMath.sea_xz(a, c)
	var drawn: float = SinkingMath.sea_mesh_height(xz.x, xz.y, t)
	assert_float(drawn).is_equal_approx(_triangle_height(a, c, t), 1e-6)
	var i: int = int(absf(a)) % SinkingMath.SEA_A_NODES.size()
	var j: int = int(absf(c)) % SinkingMath.SEA_C_NODES.size()
	var node: Vector2 = SinkingMath.sea_xz(SinkingMath.SEA_A_NODES[i], SinkingMath.SEA_C_NODES[j])
	assert_float(SinkingMath.sea_mesh_height(node.x, node.y, t)).is_equal_approx(
		SinkingMath.sea_node_height(i, j, t), 1e-6
	)


# Validates: Requirements 29.1, 29.2, 29.3
func test_constants_state_the_calm_and_rough_values() -> void:
	assert_float(SinkingMath.WAVE_AMPLITUDE_M).is_equal(0.8)
	assert_float(SinkingMath.SWELL_AMPLITUDE_END_M).is_equal(3.6)
	assert_float(SinkingMath.CREST_END).is_equal(0.6)
	assert_float(SinkingMath.SWELL_END_S).is_equal(12.0)
	assert_float(SinkingMath.CAP_THRESHOLD_CALM).is_equal(1.0)
	assert_float(SinkingMath.CAP_THRESHOLD_ROUGH).is_equal(0.7)
	assert_float(SinkingMath.SINK_START_S).is_equal(8.0)
	assert_float(SinkingMath.SINK_END_S).is_equal(16.0)
	assert_float(SinkingMath.UNDERWATER_S).is_equal(16.5)


# Validates: Requirements 24.1
func test_rain_strength_fades_over_the_shared_constant() -> void:
	var fade_start: float = SinkingMath.UNDERWATER_S - SinkingMath.RAIN_FADE_OUT_S
	assert_float(SinkingMath.RAIN_FADE_OUT_S).is_equal(0.3)
	assert_float(SinkingMath.rain_strength(fade_start - 0.01)).is_equal(1.0)
	assert_float(SinkingMath.rain_strength(fade_start)).is_equal(1.0)
	var mid: float = SinkingMath.rain_strength(fade_start + SinkingMath.RAIN_FADE_OUT_S * 0.5)
	assert_float(mid).is_equal_approx(0.5, 1e-6)
	var late: float = SinkingMath.rain_strength(SinkingMath.UNDERWATER_S - 0.01)
	assert_bool(late > 0.0 and late < mid).is_true()
	assert_float(SinkingMath.rain_strength(SinkingMath.UNDERWATER_S)).is_equal(0.0)
	assert_float(SinkingMath.rain_strength(SinkingMath.UNDERWATER_S + 1.0)).is_equal(0.0)


# Validates: Requirements 25.6
func test_foam_position_moves_inboard_while_she_settles() -> void:
	for i: int in range(SinkingMath.FOAM_COUNT):
		var start: float = absf(SinkingMath.foam_position(i, SinkingMath.SINK_START_S).z)
		var mid: float = absf(SinkingMath.foam_position(i, 12.0).z)
		var end: float = absf(SinkingMath.foam_position(i, SinkingMath.SINK_END_S).z)
		assert_float(start).is_equal_approx(SinkingMath.FOAM_Z_OUT_M, 1e-6)
		assert_float(end).is_equal_approx(SinkingMath.FOAM_Z_IN_M, 1e-6)
		assert_bool(start > mid and mid > end).is_true()


# Validates: Requirements 25.5 (whitecaps are fine specks on crest tops, not blobs)
func test_whitecaps_are_rare_specks_on_crest_tops_only() -> void:
	var t: float = SinkingMath.SINK_END_S
	var caps: int = 0
	var total: int = 0
	for ix: int in range(-60, 60):
		for iz: int in range(-60, 60):
			var x: float = float(ix) * 1.7
			var z: float = float(iz) * 1.7
			total += 1
			if SinkingMath.is_whitecap(x, z, t):
				caps += 1
				(
					assert_bool(SinkingMath.wave_norm(x, z, t) >= SinkingMath.cap_threshold(t))
					. is_true()
				)
				assert_bool(SinkingMath.cap_speck(x, z, t) >= SinkingMath.CAP_SPECK_MIN).is_true()
	assert_int(caps).is_greater(0)
	assert_bool(float(caps) / float(total) < 0.08).is_true()
	assert_bool(SinkingMath.is_whitecap(0.0, 0.0, 0.0)).is_false()
