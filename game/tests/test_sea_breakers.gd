# Feature: prologue-sound -- breakers, wash, foam cells, spray and the final surge (Group Q).
# Pure: reads only SinkingMath.
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible.
const FUZZER_SEED: int = 42
## Minimum fuzzer iterations per property test.
const FUZZER_ITERATIONS: int = 500
const EPS: float = 1e-6
## Foam patch side in cells (Requirement 31.9).
const PATCH_CELLS: int = 40
const TIME_MAX_S: float = 20.0


# Feature: prologue-sound, Property 35: Breakers cross the deck on time
# Validates: Requirements 31.1, 31.2, 31.3, 31.5
func test_breakers_cross_the_deck_on_time(
	k_fuzzer := IntFuzzer.new(0, 2),
	t_fuzzer := FloatFuzzer.new(0.0, TIME_MAX_S),
	gap_fuzzer := FloatFuzzer.new(0.001, 2.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var k: int = k_fuzzer.next_value()
	var t: float = t_fuzzer.next_value()
	var hit: float = SinkingMath.BREAK_HIT_S[k]
	var life: float = SinkingMath.breaker_life(k, t)
	assert_bool(life >= 0.0 and life <= 1.0).is_true()
	if absf(t - hit) >= SinkingMath.BREAK_WINDOW_S:
		assert_float(life).is_equal(0.0)
	assert_float(SinkingMath.breaker_life(k, hit)).is_equal(1.0)
	var t2: float = t + gap_fuzzer.next_value()
	assert_bool(SinkingMath.breaker_centre_a(k, t2) > SinkingMath.breaker_centre_a(k, t)).is_true()
	assert_float(SinkingMath.breaker_centre_a(k, hit)).is_equal(0.0)
	var crest: float = SinkingMath.breaker_crest_y(k, hit)
	var centre: Vector2 = SinkingMath.sea_xz(SinkingMath.breaker_centre_a(k, hit), 0.0)
	assert_bool(crest > SinkingMath.main_deck_y(hit)).is_true()
	assert_bool(crest > SinkingMath.sea_mesh_height(centre.x, centre.y, hit)).is_true()


# Feature: prologue-sound, Property 36: Wash stays on top
# Validates: Requirements 31.7
func test_wash_stays_on_top(
	k_fuzzer := IntFuzzer.new(0, 2),
	j_fuzzer := IntFuzzer.new(0, SinkingMath.WASH_QUADS - 1),
	t_fuzzer := FloatFuzzer.new(0.0, TIME_MAX_S),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var k: int = k_fuzzer.next_value()
	var j: int = j_fuzzer.next_value()
	var t: float = t_fuzzer.next_value()
	if SinkingMath.wash_life(k, t) > 0.0:
		var origin: Vector3 = SinkingMath.wash_quad_transform(k, j, t).origin
		var floor_y: float = maxf(
			SinkingMath.sea_mesh_height(origin.x, origin.z, t), SinkingMath.main_deck_y(t)
		)
		assert_bool(origin.y >= floor_y + SinkingMath.FOAM_LIFT_M - EPS).is_true()
	var held: float = SinkingMath.BREAK_HIT_S[k] + 1.0
	assert_float(SinkingMath.wash_life(k, held)).is_equal(1.0)


# Feature: prologue-sound, Property 37: Foam cells are on or off at the asked density
# Validates: Requirements 31.8, 31.9
func test_foam_cells_are_on_or_off_at_the_asked_density(
	t_fuzzer := FloatFuzzer.new(0.0, TIME_MAX_S),
	coverage_fuzzer := FloatFuzzer.new(0.2, 0.8),
	origin_fuzzer := IntFuzzer.new(-60, 60),
	inner_fuzzer := FloatFuzzer.new(0.02, 0.98),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var t: float = t_fuzzer.next_value()
	var coverage: float = coverage_fuzzer.next_value()
	var x0: int = origin_fuzzer.next_value()
	var z0: int = origin_fuzzer.next_value()
	var y0: int = origin_fuzzer.next_value()
	var cell: float = SinkingMath.FOAM_CELL_M
	var on: int = 0
	for i: int in range(PATCH_CELLS):
		for j: int in range(PATCH_CELLS):
			var p: Vector3 = Vector3(float(x0 + i) * cell, float(y0) * cell, float(z0 + j) * cell)
			if SinkingMath.foam_cell_on(p + Vector3(cell, 0.0, cell) * 0.5, t, coverage):
				on += 1
	var share: float = float(on) / float(PATCH_CELLS * PATCH_CELLS)
	assert_bool(absf(share - coverage) <= 0.1).is_true()
	# Every point inside one cell gives the cell's value at the same flicker step.
	var base: Vector3 = Vector3(float(x0), float(y0), float(z0)) * cell
	var inside: Vector3 = (
		base
		+ (
			Vector3(inner_fuzzer.next_value(), inner_fuzzer.next_value(), inner_fuzzer.next_value())
			* cell
		)
	)
	var centre: Vector3 = base + Vector3.ONE * cell * 0.5
	var same: bool = (
		SinkingMath.foam_cell_on(inside, t, coverage)
		== SinkingMath.foam_cell_on(centre, t, coverage)
	)
	assert_bool(same).is_true()


# Feature: prologue-sound, Property 38: Spray bursts only after a hit, on the camera side, rising
# Validates: Requirements 32.1, 32.2
func test_spray_bursts_only_after_a_hit_on_the_camera_side_rising(
	i_fuzzer := IntFuzzer.new(0, SinkingMath.SPRAY_BURST_COUNT - 1),
	t_fuzzer := FloatFuzzer.new(0.0, TIME_MAX_S),
	k_fuzzer := IntFuzzer.new(0, 2),
	u_fuzzer := FloatFuzzer.new(0.001, SinkingMath.SPRAY_LIFE_S - 0.001),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var i: int = i_fuzzer.next_value()
	var t: float = t_fuzzer.next_value()
	if SinkingMath.spray_burst_scale(i, t) > 0.0:
		assert_bool(_in_a_burst(t)).is_true()
	var k: int = k_fuzzer.next_value()
	var start: float = SinkingMath.BREAK_HIT_S[k] + SinkingMath.SPRAY_DELAY_S
	var u1: float = u_fuzzer.next_value()
	var u2: float = u_fuzzer.next_value()
	var lo: float = minf(u1, u2)
	var hi: float = maxf(u1, u2)
	assert_float(SinkingMath.spray_burst_scale(i, start + lo)).is_greater(0.0)
	var y_lo: Vector3 = _ship_frame(i, start + lo)
	var y_hi: Vector3 = _ship_frame(i, start + hi)
	assert_bool(y_lo.z >= SinkingMath.SHIP_BEAM_M * 0.5 - 1e-4).is_true()
	assert_bool(y_hi.z >= SinkingMath.SHIP_BEAM_M * 0.5 - 1e-4).is_true()
	assert_bool(y_hi.y >= y_lo.y - 1e-4).is_true()


# Feature: prologue-sound, Property 39: The final surge is bounded and only rises
# Validates: Requirements 33.4
func test_the_final_surge_is_bounded_and_only_rises(
	r_fuzzer := FloatFuzzer.new(0.0, 60.0),
	t_fuzzer := FloatFuzzer.new(0.0, TIME_MAX_S),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var r: float = r_fuzzer.next_value()
	var t1: float = t_fuzzer.next_value()
	var t2: float = t_fuzzer.next_value()
	var a: float = minf(t1, t2)
	var b: float = maxf(t1, t2)
	var ha: float = SinkingMath.surge_height(r, a)
	var hb: float = SinkingMath.surge_height(r, b)
	assert_bool(ha >= 0.0).is_true()
	assert_bool(ha <= hb + EPS).is_true()
	assert_bool(hb <= SinkingMath.SURGE_HEIGHT_M + EPS).is_true()
	assert_float(SinkingMath.surge_height(r, minf(a, SinkingMath.SURGE_START_S))).is_equal(0.0)
	assert_float(SinkingMath.surge_height(SinkingMath.SURGE_R1_M + r, b)).is_equal_approx(0.0, EPS)


func test_break_hits_start_near_10_s_and_end_before_the_dive() -> void:
	var hits: Array[float] = SinkingMath.BREAK_HIT_S
	assert_int(hits.size()).is_equal(3)
	assert_bool(hits[0] >= 10.0 and hits[0] <= 11.0).is_true()
	assert_bool(hits[1] > hits[0] and hits[2] > hits[1]).is_true()
	assert_bool(hits[2] <= SinkingMath.UNDERWATER_S - 1.5).is_true()
	# No breaker has any life before 9 s or from the hit of the last one plus the window.
	for n: int in range(0, 901):
		var t: float = float(n) / 30.0
		if t < hits[0] - SinkingMath.BREAK_WINDOW_S or t >= hits[2] + SinkingMath.BREAK_WINDOW_S:
			for k: int in range(3):
				assert_float(SinkingMath.breaker_life(k, t)).is_equal(0.0)


func test_breakers_reach_across_the_deck() -> void:
	var reach: float = SinkingMath.BREAK_HALF_WIDTH_M
	var segments: float = SinkingMath.BREAK_SEGMENT_M * 1.5
	assert_bool(segments >= reach).is_true()
	# The ship (28 m long, on the diagonal) spans at most this far across the View_Axis.
	assert_bool(SinkingMath.SHIP_HALF_LENGTH_M * 0.70710678 <= reach).is_true()
	for k: int in range(3):
		var hit: float = SinkingMath.BREAK_HIT_S[k]
		var want: float = SinkingMath.BREAK_HEIGHT_M[k]
		for step: int in range(-6, 7):
			var c: float = reach * float(step) / 6.0
			var h: float = SinkingMath.breaker_height(0.0, c, hit)
			assert_float(h).is_equal_approx(want, 1e-4)


static func _in_a_burst(t: float) -> bool:
	for hit: float in SinkingMath.BREAK_HIT_S:
		var u: float = t - (hit + SinkingMath.SPRAY_DELAY_S)
		if u > 0.0 and u < SinkingMath.SPRAY_LIFE_S:
			return true
	return false


static func _ship_frame(i: int, t: float) -> Vector3:
	return SinkingMath.ship_transform(t).affine_inverse() * SinkingMath.spray_burst_position(i, t)
