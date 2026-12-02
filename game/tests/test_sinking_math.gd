# gdlint: ignore=max-public-methods
# Feature: prologue-sound -- SinkingMath pure motion, upright sinking (Task 14.3).
# Asserts relations (monotone, bounded, continuous), not tuned literals.
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible.
const FUZZER_SEED: int = 42
## Minimum fuzzer iterations per property test (500+ per the testing rule).
const FUZZER_ITERATIONS: int = 500
const EPS: float = 0.0001
## Tolerance for the basis components that must be exactly zero (no roll).
const BASIS_EPS: float = 0.000001
## Largest speed of the ship during the sinking, in metres per second.
const MAX_SINK_SPEED_MPS: float = 3.0
const POSE_KEYS: Array[String] = ["pitch", "ship_y", "camera_position", "camera_target"]
## Aspect ratio of the 1152x648 window.
const ASPECT: float = 1152.0 / 648.0


## A fuzzer value 0..1 mapped to a time that also reaches outside 0 .. SINKING_S.
static func _wide_time(unit: float) -> float:
	return lerpf(-2.0, PrologueInfo.SINKING_S + 2.0, unit)


## A fuzzer value 0..1 mapped to a time inside 0 .. SINKING_S.
static func _shot_time(unit: float) -> float:
	return unit * PrologueInfo.SINKING_S


## Sorted pair of times from two fuzzer values.
static func _pair(fuzzer: Fuzzer, from: float, to: float) -> Vector2:
	var a: float = lerpf(from, to, fuzzer.next_value())
	var b: float = lerpf(from, to, fuzzer.next_value())
	return Vector2(minf(a, b), maxf(a, b))


# Feature: prologue-sound, Property 14: The ship never rolls
# Validates: Requirements 17.1, 17.2, 17.3
func test_roll_is_zero_at_every_time(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var t: float = _shot_time(fuzzer.next_value())
	var basis: Basis = SinkingMath.ship_transform(t).basis
	assert_float(basis.y.z).is_equal_approx(0.0, BASIS_EPS)
	assert_float(basis.z.y).is_equal_approx(0.0, BASIS_EPS)
	assert_float(basis.y.angle_to(Vector3.UP)).is_less_equal(SinkingMath.PITCH_MAX_RAD + EPS)
	var pose: Dictionary = SinkingMath.pose(t)
	assert_bool(pose.has("roll")).is_false()
	assert_bool(pose.has("rock")).is_false()


# Validates: Requirements 17.4, 17.5
func test_pitch_is_zero_before_the_sinking_and_ends_at_the_maximum() -> void:
	assert_float(SinkingMath.pitch(0.0)).is_equal(0.0)
	assert_float(SinkingMath.pitch(SinkingMath.SINK_START_S)).is_equal(0.0)
	assert_float(SinkingMath.pitch(SinkingMath.SINK_END_S)).is_equal_approx(
		SinkingMath.PITCH_MAX_RAD, EPS
	)
	assert_float(SinkingMath.pitch(PrologueInfo.SINKING_S)).is_equal_approx(
		SinkingMath.PITCH_MAX_RAD, EPS
	)
	var mid: float = (SinkingMath.SINK_START_S + SinkingMath.SINK_END_S) * 0.5
	assert_float(SinkingMath.pitch(mid)).is_between(0.0, SinkingMath.PITCH_MAX_RAD)
	assert_float(SinkingMath.pitch(mid)).is_greater(0.0)


# Validates: Requirements 17.4, 17.5
func test_ship_never_lists_beyond_the_pitch_maximum(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var ab: Vector2 = _pair(fuzzer, -2.0, PrologueInfo.SINKING_S + 2.0)
	assert_float(SinkingMath.pitch(ab.x)).is_between(0.0, SinkingMath.PITCH_MAX_RAD + EPS)
	assert_bool(SinkingMath.pitch(ab.x) <= SinkingMath.pitch(ab.y) + EPS).is_true()
	assert_float(SinkingMath.PITCH_MAX_RAD).is_less_equal(deg_to_rad(4.0) + EPS)


# Validates: Requirements 17.6
func test_heave_is_bounded_and_stops_before_the_sinking() -> void:
	var t: float = 0.0
	while t <= PrologueInfo.SINKING_S:
		assert_float(absf(SinkingMath.heave(t))).is_less_equal(SinkingMath.HEAVE_AMPLITUDE_M + EPS)
		if t >= SinkingMath.SINK_START_S:
			assert_float(SinkingMath.heave(t)).is_equal_approx(0.0, EPS)
		t += 0.05
	assert_bool(SinkingMath.HEAVE_FADE_S <= SinkingMath.SINK_START_S).is_true()


# Feature: prologue-sound, Property 15: The ship goes down and never rises from 8 to 20 s
# Validates: Requirements 17.7, 17.8, 17.9
func test_ship_goes_down_and_never_rises_from_8_to_20(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var ab: Vector2 = _pair(fuzzer, SinkingMath.SINK_START_S, PrologueInfo.SINKING_S)
	assert_bool(SinkingMath.ship_y(ab.y) <= SinkingMath.ship_y(ab.x) + EPS).is_true()
	var cd: Vector2 = _pair(fuzzer, SinkingMath.SINK_START_S, SinkingMath.SINK_END_S)
	var fall: float = SinkingMath.ship_y(cd.x) - SinkingMath.ship_y(cd.y)
	assert_bool(fall <= MAX_SINK_SPEED_MPS * (cd.y - cd.x) + EPS).is_true()
	var start_y: float = SinkingMath.ship_y(SinkingMath.SINK_START_S)
	assert_float(SinkingMath.ship_y(SinkingMath.SINK_END_S)).is_less(start_y)
	var settled: float = lerpf(SinkingMath.SETTLE_S, PrologueInfo.SINKING_S, fuzzer.next_value())
	assert_float(SinkingMath.ship_y(settled)).is_equal_approx(SinkingMath.SHIP_REST_Y, EPS)


# Feature: prologue, Property 5: The pose holds for the last second
# Validates: Requirements 17.9, 4.9
func test_pose_holds_for_the_last_second(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var hold_s: float = SinkingMath.SETTLE_S
	var t: float = lerpf(hold_s, PrologueInfo.SINKING_S, fuzzer.next_value())
	var held: Dictionary = SinkingMath.pose(hold_s)
	var now: Dictionary = SinkingMath.pose(t)
	assert_int(now.size()).is_equal(POSE_KEYS.size())
	for key: String in POSE_KEYS:
		assert_bool(now.has(key)).is_true()
	for key: String in ["pitch", "ship_y"]:
		assert_float(now[key]).is_equal_approx(held[key], EPS)
	for key: String in ["camera_position", "camera_target"]:
		var v_now: Vector3 = now[key]
		var v_held: Vector3 = held[key]
		assert_bool(v_now.distance_to(v_held) <= EPS).is_true()


# Validates: Requirements 15.1, 15.2, 17.14
func test_duration_is_twenty_seconds_and_the_times_are_ordered() -> void:
	assert_float(PrologueInfo.SINKING_S).is_equal(20.0)
	var times: Array[float] = [
		SinkingMath.CUT_S,
		SinkingMath.STRIKE_S,
		SinkingMath.SINK_START_S,
		SinkingMath.SINK_END_S,
		SinkingMath.UNDERWATER_S,
		SinkingMath.SETTLE_S,
		PrologueInfo.SINKING_S,
	]
	assert_float(times[0]).is_equal(6.0)
	for i: int in range(times.size() - 1):
		assert_bool(times[i] < times[i + 1]).is_true()
	assert_float(SinkingMath.clamp_time(99.0)).is_equal(PrologueInfo.SINKING_S)
	assert_float(SinkingMath.clamp_time(-1.0)).is_equal(0.0)


# Feature: prologue, Property 6: The camera moves without jumps
# Validates: Requirements 17.10
func test_camera_moves_without_jumps(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	assert_float(SinkingMath.CAMERA_MAX_SPEED).is_equal(15.0)
	var t: float = _shot_time(fuzzer.next_value())
	var dt: float = fuzzer.next_value() * 0.25
	var p0: Vector3 = SinkingMath.camera_pose(t)["position"]
	var p1: Vector3 = SinkingMath.camera_pose(t + dt)["position"]
	assert_bool(p0.distance_to(p1) <= SinkingMath.CAMERA_MAX_SPEED * dt + EPS).is_true()


# Validates: Requirements 17.10, 17.11
func test_camera_starts_above_and_ends_below_the_water() -> void:
	var start: Vector3 = SinkingMath.camera_pose(0.0)["position"]
	var finish: Vector3 = SinkingMath.camera_pose(PrologueInfo.SINKING_S)["position"]
	assert_float(start.y - SinkingMath.SURFACE_Y).is_between(3.0, 5.0)
	var flat: float = Vector2(start.x, start.z).length()
	assert_float(flat).is_between(30.0, 40.0)
	assert_float(finish.y).is_less(SinkingMath.SURFACE_Y)
	assert_float(finish.y).is_greater(SinkingMath.SEABED_Y)


# Feature: prologue, Property 6: The camera follows the ship down
# Validates: Requirements 17.10, 17.11
func test_camera_follows_the_ship_and_keeps_it_in_frame(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var t: float = lerpf(SinkingMath.SINK_START_S, PrologueInfo.SINKING_S, fuzzer.next_value())
	var cam: Dictionary = SinkingMath.camera_pose(t)
	var pos: Vector3 = cam["position"]
	var target: Vector3 = cam["target"]
	var ship: Vector3 = Vector3(0.0, SinkingMath.ship_y(t), 0.0)
	assert_float(target.distance_to(ship)).is_less_equal(4.0)
	var look: Vector3 = (target - pos).normalized()
	var to_ship: Vector3 = (ship - pos).normalized()
	var half_fov: float = deg_to_rad(SinkingMath.CAMERA_FOV_DEG) * 0.5
	assert_float(look.angle_to(to_ship)).is_less(half_fov)


# Validates: Requirements 17.10
func test_ship_fills_about_a_third_of_the_frame_at_the_start() -> void:
	var cam: Dictionary = SinkingMath.camera_pose(SinkingMath.CUT_S)
	var pos: Vector3 = cam["position"]
	var dist: float = pos.distance_to(Vector3(0.0, SinkingMath.ship_y(SinkingMath.CUT_S), 0.0))
	var half_fov: float = deg_to_rad(SinkingMath.CAMERA_FOV_DEG) * 0.5
	var visible_width: float = 2.0 * dist * tan(half_fov) * ASPECT
	var flat: Vector3 = Vector3(pos.x, 0.0, pos.z).normalized()
	var bearing: float = flat.angle_to(SinkingMath.BOW_DIRECTION)
	var projected: float = (
		SinkingMath.SHIP_LENGTH_M * sin(bearing) + SinkingMath.SHIP_BEAM_M * cos(bearing)
	)
	assert_float(projected / visible_width).is_between(0.25, 0.45)


# Feature: prologue, Property 7: The fog reveals the city in the last three seconds
# Validates: Requirements 17.12, 17.13
func test_fog_reveals_the_city_in_the_last_three_seconds(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var ab: Vector2 = _pair(fuzzer, SinkingMath.FOG_REVEAL_START_S, PrologueInfo.SINKING_S)
	assert_bool(SinkingMath.fog_far(ab.x) <= SinkingMath.fog_far(ab.y) + EPS).is_true()
	var t: float = _wide_time(fuzzer.next_value())
	assert_bool(SinkingMath.fog_near(t) < SinkingMath.fog_far(t)).is_true()
	var first: float = SinkingMath.FOG_REVEAL_START_S
	var last: float = PrologueInfo.SINKING_S
	assert_float(PrologueInfo.SINKING_S - first).is_equal_approx(3.0, EPS)
	assert_float(SinkingMath.fog_far(first)).is_less(_farthest_city_point(first))
	assert_float(SinkingMath.fog_far(last)).is_greater(_farthest_city_point(last))


# Feature: prologue, Property 13: The lights are on before the flicker and off after it
# Validates: Requirements 16.3, 16.4
func test_lights_are_on_before_and_off_after_the_flicker(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var t: float = _wide_time(fuzzer.next_value())
	for deck: int in range(SinkingMath.DECK_COUNT):
		assert_float(SinkingMath.deck_light(deck, t)).is_between(0.0, 1.0)
		if t < SinkingMath.FLICKER_START_S:
			assert_float(SinkingMath.deck_light(deck, t)).is_equal(1.0)
		if t >= SinkingMath.LIGHTS_OUT_S:
			assert_float(SinkingMath.deck_light(deck, t)).is_equal(0.0)
	assert_bool(SinkingMath.lights_on(t) == (t < SinkingMath.FLICKER_START_S)).is_true()


# Feature: prologue, Property 13: The decks go out one after the other
# Validates: Requirements 16.3, 16.4
func test_lights_go_out_deck_by_deck_within_half_a_second() -> void:
	assert_float(SinkingMath.LIGHTS_OUT_S - SinkingMath.FLICKER_START_S).is_less_equal(0.5 + EPS)
	var previous: float = -1.0
	for deck: int in range(SinkingMath.DECK_COUNT):
		var out: float = SinkingMath.deck_out_time(deck)
		assert_float(out).is_greater(previous)
		assert_float(out).is_between(SinkingMath.FLICKER_START_S, SinkingMath.LIGHTS_OUT_S)
		assert_float(SinkingMath.deck_light(deck, out)).is_equal(0.0)
		previous = out
	assert_int(SinkingMath.DECK_COUNT).is_greater(1)


# Validates: Requirements 17.12
func test_bubble_count_is_between_20_and_30_and_sizes_are_small() -> void:
	assert_int(SinkingMath.BUBBLE_COUNT).is_between(20, 30)
	for i: int in range(SinkingMath.BUBBLE_COUNT):
		assert_float(SinkingMath.bubble_size(i)).is_between(0.1 - EPS, 0.3 + EPS)
	(
		assert_bool(
			SinkingMath.bubble_emit_time(SinkingMath.BUBBLE_COUNT - 1) < PrologueInfo.SINKING_S
		)
		. is_true()
	)


# Feature: prologue, Property 8: Bubbles rise in world space and stay hidden until emitted
# Validates: Requirements 17.12
func test_bubbles_are_world_space_and_rise(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var count: int = SinkingMath.BUBBLE_COUNT
	var i: int = mini(int(fuzzer.next_value() * count), count - 1)
	var emit: float = SinkingMath.bubble_emit_time(i)
	assert_float(SinkingMath.bubble_emit_time(0)).is_equal(SinkingMath.UNDERWATER_S)
	var ab: Vector2 = _pair(fuzzer, emit, PrologueInfo.SINKING_S)
	var p_a: Vector3 = SinkingMath.bubble_world(i, ab.x)
	var p_b: Vector3 = SinkingMath.bubble_world(i, ab.y)
	assert_bool(p_b.y >= p_a.y - EPS).is_true()
	var flat: float = Vector2(p_b.x - p_a.x, p_b.z - p_a.z).length()
	assert_bool(flat <= SinkingMath.BUBBLE_SWAY_M + EPS).is_true()
	assert_bool(p_a == SinkingMath.bubble_world(i, ab.x)).is_true()
	var early: float = lerpf(0.0, emit, fuzzer.next_value())
	if early < emit:
		assert_float(SinkingMath.bubble_scale(i, early)).is_equal(0.0)


# Feature: prologue-sound, Property 27: The foam appears only while she settles and grows
# Validates: Requirements 25.6
func test_foam_only_while_she_settles_and_grows(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var i: int = mini(int(fuzzer.next_value() * SinkingMath.FOAM_COUNT), SinkingMath.FOAM_COUNT - 1)
	var t: float = _wide_time(fuzzer.next_value())
	if t <= SinkingMath.FOAM_START_S or t >= SinkingMath.FOAM_END_S:
		assert_float(SinkingMath.foam_scale(i, t)).is_equal(0.0)
	var mid: float = (SinkingMath.SINK_START_S + SinkingMath.SINK_END_S) * 0.5
	assert_float(SinkingMath.foam_scale(i, mid)).is_greater(0.0)
	assert_float(SinkingMath.foam_scale(i, SinkingMath.FOAM_END_S - 0.01)).is_greater(
		SinkingMath.foam_scale(i, mid)
	)
	assert_float(SinkingMath.FOAM_END_S).is_equal(SinkingMath.UNDERWATER_S)


# Feature: prologue-sound, Property 26: The wave stays bounded by the rising amplitude and is pure
# Validates: Requirements 25.1, 25.2
func test_wave_is_bounded_by_the_rising_amplitude_and_pure(
	fuzzer := FloatFuzzer.new(-500.0, 500.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var x: float = fuzzer.next_value()
	var z: float = fuzzer.next_value()
	var elapsed: float = fuzzer.next_value()
	var h: float = SinkingMath.wave_height(x, z, elapsed)
	assert_float(SinkingMath.WAVE_AMPLITUDE_M).is_equal(0.8)
	assert_bool(absf(h) <= SinkingMath.wave_amplitude(elapsed) + EPS).is_true()
	assert_float(SinkingMath.wave_height(x, z, elapsed)).is_equal(h)


# Validates: Requirements 17.7, 17.9
func test_ship_rests_upright_on_the_seabed() -> void:
	var rest: float = SinkingMath.SHIP_REST_Y
	var end_s: float = PrologueInfo.SINKING_S
	assert_float(rest).is_greater(SinkingMath.SEABED_Y)
	assert_float(SinkingMath.ship_y(end_s)).is_equal_approx(rest, EPS)
	assert_float(SinkingMath.pitch(end_s)).is_less_equal(deg_to_rad(4.0) + EPS)
	var xf: Transform3D = SinkingMath.ship_transform(end_s)
	var lowest: float = INF
	for sx: float in [-1.0, 1.0]:
		for y: float in [SinkingMath.SHIP_KEEL_Y_M, SinkingMath.SHIP_EXTENT_M]:
			for sz: float in [-1.0, 1.0]:
				var half_beam: float = SinkingMath.SHIP_BEAM_M * 0.5
				var corner: Vector3 = Vector3(
					sx * SinkingMath.SHIP_HALF_LENGTH_M, y, sz * half_beam
				)
				lowest = minf(lowest, (xf * corner).y)
	assert_float(SinkingMath.SEABED_Y - lowest).is_between(0.3, 1.0)
	var ship_xz: Vector2 = Vector2(0.0, 0.0)
	var city_xz: Vector2 = Vector2(SinkingMath.CITY_CENTRE.x, SinkingMath.CITY_CENTRE.z)
	assert_float(ship_xz.distance_to(city_xz)).is_less_equal(SinkingMath.CITY_RADIUS_M)


# Validates: Requirements 17.1
func test_pose_is_pure() -> void:
	var times: Array[float] = [
		0.0,
		3.0,
		SinkingMath.CUT_S,
		SinkingMath.STRIKE_S,
		SinkingMath.SINK_START_S,
		12.0,
		SinkingMath.SINK_END_S,
		SinkingMath.UNDERWATER_S,
		SinkingMath.SETTLE_S,
		PrologueInfo.SINKING_S,
	]
	for t: float in times:
		assert_dict(SinkingMath.pose(t)).is_equal(SinkingMath.pose(t))
		var first: Transform3D = SinkingMath.ship_transform(t)
		var second: Transform3D = SinkingMath.ship_transform(t)
		assert_bool(first == second).is_true()


## Distance from the camera at t to the far edge of the city.
func _farthest_city_point(t: float) -> float:
	var pos: Vector3 = SinkingMath.camera_pose(t)["position"]
	return pos.distance_to(SinkingMath.CITY_CENTRE) + SinkingMath.CITY_RADIUS_M
