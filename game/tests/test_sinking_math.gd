# gdlint: ignore=max-public-methods
# Feature: prologue -- SinkingMath pure motion, capsize rework (Task 12.2).
# Asserts relations (monotone, bounded, continuous), not tuned literals.
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible.
const FUZZER_SEED: int = 42
## Minimum fuzzer iterations per property test (500+ per the testing rule).
const FUZZER_ITERATIONS: int = 500
const EPS: float = 0.0001
const POSE_KEYS: Array[String] = [
	"roll", "rock", "pitch", "ship_y", "camera_position", "camera_target"
]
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


# Feature: prologue, Property 3: The roll never decreases, is zero before the list
# and ends near 100 degrees
# Validates: Requirements 20.2, 20.4, 20.5, 20.8, 4.9
func test_roll_never_decreases_and_is_clamped(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var ab: Vector2 = _pair(fuzzer, -2.0, PrologueInfo.SINKING_S + 2.0)
	assert_bool(SinkingMath.roll(ab.x) <= SinkingMath.roll(ab.y) + EPS).is_true()
	assert_float(SinkingMath.roll(ab.y)).is_between(0.0, deg_to_rad(110.0))
	if ab.x < SinkingMath.LIST_START_S:
		assert_float(SinkingMath.roll(ab.x)).is_equal(0.0)
	if ab.x >= SinkingMath.ROLL_END_S:
		assert_float(SinkingMath.roll(ab.x)).is_between(deg_to_rad(90.0), deg_to_rad(110.0))
	assert_float(SinkingMath.roll(-5.0)).is_equal(SinkingMath.roll(0.0))
	var end_s: float = PrologueInfo.SINKING_S
	assert_float(SinkingMath.roll(end_s + 5.0)).is_equal(SinkingMath.roll(end_s))


# Validates: Requirements 20.2, 20.4, 20.5
func test_roll_is_zero_before_the_list_and_ends_near_100_degrees() -> void:
	assert_float(SinkingMath.roll(0.0)).is_equal(0.0)
	assert_float(SinkingMath.roll(SinkingMath.LIST_START_S)).is_equal(0.0)
	var final_roll: float = SinkingMath.roll(SinkingMath.ROLL_END_S)
	assert_float(final_roll).is_between(deg_to_rad(90.0), deg_to_rad(110.0))
	assert_float(SinkingMath.roll(PrologueInfo.SINKING_S)).is_between(
		deg_to_rad(90.0), deg_to_rad(110.0)
	)
	assert_bool(SinkingMath.LIST_START_S < SinkingMath.FAST_ROLL_START_S).is_true()
	assert_bool(SinkingMath.FAST_ROLL_START_S < SinkingMath.ROLL_END_S).is_true()


# Validates: Requirements 20.2, 20.3
func test_list_reaches_about_20_degrees_before_the_fast_roll() -> void:
	var listed: float = SinkingMath.roll(SinkingMath.FAST_ROLL_START_S)
	assert_float(listed).is_between(deg_to_rad(15.0), deg_to_rad(25.0))
	var mid: float = (SinkingMath.LIST_START_S + SinkingMath.FAST_ROLL_START_S) * 0.5
	assert_float(SinkingMath.roll(mid)).is_between(0.0, listed)
	assert_float(SinkingMath.roll(mid)).is_greater(0.0)


# Validates: Requirements 20.3
func test_rocking_stays_within_2_degrees_and_stops() -> void:
	var t: float = 0.0
	while t <= PrologueInfo.SINKING_S:
		assert_float(absf(SinkingMath.rock(t))).is_less_equal(deg_to_rad(2.0) + EPS)
		if t >= SinkingMath.ROCK_END_S:
			assert_float(SinkingMath.rock(t)).is_equal_approx(0.0, EPS)
		t += 0.05
	assert_bool(SinkingMath.ROCK_END_S <= SinkingMath.FAST_ROLL_START_S).is_true()


# Feature: prologue, Property 4: The ship never rises and is already falling during the fast roll
# Validates: Requirements 20.6, 20.7, 20.9, 20.10
func test_ship_never_rises_and_is_falling_during_the_fast_roll(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var ab: Vector2 = _pair(fuzzer, -2.0, PrologueInfo.SINKING_S + 2.0)
	assert_bool(SinkingMath.ship_y(ab.y) <= SinkingMath.ship_y(ab.x) + EPS).is_true()
	var start_y: float = SinkingMath.ship_y(SinkingMath.FAST_ROLL_START_S)
	var end_y: float = SinkingMath.ship_y(SinkingMath.ROLL_END_S)
	assert_float(end_y).is_less(start_y)
	if ab.x >= SinkingMath.SETTLE_S:
		assert_float(SinkingMath.ship_y(ab.x)).is_equal_approx(SinkingMath.SHIP_REST_Y, EPS)
		assert_float(SinkingMath.pitch(ab.x)).is_between(deg_to_rad(3.0), deg_to_rad(15.0))


# Feature: prologue, Property 5: The pose holds for the last second
# Validates: Requirements 20.11, 4.9
func test_pose_holds_for_the_last_second(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var hold_s: float = SinkingMath.HOLD_START_S
	var t: float = lerpf(hold_s, PrologueInfo.SINKING_S, fuzzer.next_value())
	var held: Dictionary = SinkingMath.pose(hold_s)
	var now: Dictionary = SinkingMath.pose(t)
	assert_int(now.size()).is_equal(POSE_KEYS.size())
	for key: String in POSE_KEYS:
		assert_bool(now.has(key)).is_true()
	for key: String in ["roll", "rock", "pitch", "ship_y"]:
		assert_float(now[key]).is_equal_approx(held[key], EPS)
	for key: String in ["camera_position", "camera_target"]:
		var v_now: Vector3 = now[key]
		var v_held: Vector3 = held[key]
		assert_bool(v_now.distance_to(v_held) <= EPS).is_true()


# Validates: Requirements 1.2, 20.1, 20.14, 5.4
# Also: the hull groan (GROAN_S) starts the fast roll.
func test_duration_is_twelve_seconds() -> void:
	assert_float(SinkingMath.GROAN_S).is_equal(SinkingMath.FAST_ROLL_START_S)
	assert_float(SinkingMath.GROAN_S).is_less(SinkingMath.ROLL_END_S)
	assert_float(PrologueInfo.SINKING_S).is_equal(12.0)
	assert_bool(SinkingMath.HOLD_START_S < PrologueInfo.SINKING_S).is_true()
	assert_float(PrologueInfo.SINKING_S - SinkingMath.HOLD_START_S).is_equal_approx(1.0, EPS)
	assert_float(SinkingMath.clamp_time(99.0)).is_equal(PrologueInfo.SINKING_S)
	assert_float(SinkingMath.clamp_time(-1.0)).is_equal(0.0)


# Feature: prologue, Property 6: The camera moves without jumps
# Validates: Requirements 20.16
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


# Validates: Requirements 20.15, 20.16
func test_camera_starts_above_and_ends_below_the_water() -> void:
	var start: Vector3 = SinkingMath.camera_pose(0.0)["position"]
	var finish: Vector3 = SinkingMath.camera_pose(PrologueInfo.SINKING_S)["position"]
	assert_float(start.y - SinkingMath.SURFACE_Y).is_between(3.0, 5.0)
	var flat: float = Vector2(start.x, start.z).length()
	assert_float(flat).is_between(30.0, 40.0)
	assert_float(finish.y).is_less(SinkingMath.SURFACE_Y)
	assert_float(finish.y).is_greater(SinkingMath.SEABED_Y)


# Feature: prologue, Property 6: The camera follows the ship down
# Validates: Requirements 20.16, 20.17
func test_camera_follows_the_ship_and_keeps_it_in_frame(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var t: float = lerpf(SinkingMath.ROLL_END_S, PrologueInfo.SINKING_S, fuzzer.next_value())
	var cam: Dictionary = SinkingMath.camera_pose(t)
	var pos: Vector3 = cam["position"]
	var target: Vector3 = cam["target"]
	var ship: Vector3 = Vector3(0.0, SinkingMath.ship_y(t), 0.0)
	assert_float(target.distance_to(ship)).is_less_equal(4.0)
	var look: Vector3 = (target - pos).normalized()
	var to_ship: Vector3 = (ship - pos).normalized()
	var half_fov: float = deg_to_rad(SinkingMath.CAMERA_FOV_DEG) * 0.5
	assert_float(look.angle_to(to_ship)).is_less(half_fov)


# Validates: Requirements 20.15
func test_ship_fills_about_a_third_of_the_frame_at_the_start() -> void:
	var cam: Dictionary = SinkingMath.camera_pose(0.0)
	var pos: Vector3 = cam["position"]
	var dist: float = pos.distance_to(Vector3(0.0, SinkingMath.ship_y(0.0), 0.0))
	var half_fov: float = deg_to_rad(SinkingMath.CAMERA_FOV_DEG) * 0.5
	var visible_width: float = 2.0 * dist * tan(half_fov) * ASPECT
	var flat: Vector3 = Vector3(pos.x, 0.0, pos.z).normalized()
	var bearing: float = flat.angle_to(SinkingMath.BOW_DIRECTION)
	var projected: float = (
		SinkingMath.SHIP_LENGTH_M * sin(bearing) + SinkingMath.SHIP_BEAM_M * cos(bearing)
	)
	assert_float(projected / visible_width).is_between(0.25, 0.45)


# Feature: prologue, Property 7: The fog reveals the city in the last three seconds
# Validates: Requirements 20.18, 20.19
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
# Validates: Requirements 20.12, 20.13, 20.26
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
# Validates: Requirements 20.13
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


# Validates: Requirements 20.27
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
# Validates: Requirements 20.27, 20.28, 20.29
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


# Feature: prologue, Property 14: The foam appears only during the roll
# Validates: Requirements 20.23
func test_foam_only_during_the_roll(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var i: int = mini(int(fuzzer.next_value() * SinkingMath.FOAM_COUNT), SinkingMath.FOAM_COUNT - 1)
	var t: float = _wide_time(fuzzer.next_value())
	if t < SinkingMath.FAST_ROLL_START_S or t > SinkingMath.FOAM_END_S:
		assert_float(SinkingMath.foam_scale(i, t)).is_equal(0.0)
	var mid: float = (SinkingMath.FAST_ROLL_START_S + SinkingMath.ROLL_END_S) * 0.5
	assert_float(SinkingMath.foam_scale(i, mid)).is_greater(0.0)


# Feature: prologue, Property 15: The wave stays bounded and is pure
# Validates: Requirements 20.21
func test_wave_is_bounded_and_pure(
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
	assert_bool(absf(h) <= SinkingMath.WAVE_AMPLITUDE_M + EPS).is_true()
	assert_float(SinkingMath.wave_height(x, z, elapsed)).is_equal(h)


# Validates: Requirements 20.9, 20.10
func test_ship_rests_tilted_partly_buried_among_the_city() -> void:
	var rest: float = SinkingMath.SHIP_REST_Y
	assert_float(rest).is_greater(SinkingMath.SEABED_Y)
	assert_float(rest).is_less(SinkingMath.SEABED_Y + SinkingMath.SHIP_EXTENT_M)
	var end_s: float = PrologueInfo.SINKING_S
	assert_float(SinkingMath.ship_y(end_s)).is_equal_approx(rest, EPS)
	assert_float(SinkingMath.pitch(end_s)).is_between(deg_to_rad(3.0), deg_to_rad(15.0))
	assert_float(SinkingMath.roll(end_s)).is_between(deg_to_rad(90.0), deg_to_rad(110.0))
	var ship_xz: Vector2 = Vector2(0.0, 0.0)
	var city_xz: Vector2 = Vector2(SinkingMath.CITY_CENTRE.x, SinkingMath.CITY_CENTRE.z)
	assert_float(ship_xz.distance_to(city_xz)).is_less_equal(SinkingMath.CITY_RADIUS_M)


# Validates: Requirements 20.1
func test_pose_is_pure() -> void:
	var times: Array[float] = [
		0.0,
		SinkingMath.ROCK_END_S * 0.85,
		SinkingMath.LIST_START_S + 1.5,
		SinkingMath.FAST_ROLL_START_S,
		SinkingMath.FAST_ROLL_START_S + 1.5,
		SinkingMath.ROLL_END_S - 0.5,
		SinkingMath.UNDERWATER_S + 0.5,
		SinkingMath.HOLD_START_S,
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
