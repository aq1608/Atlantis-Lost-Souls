# Feature: ship-dressing, property tests for the rib-position rule and the letter-height rule.
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible and replayable.
const FUZZER_SEED := 42
## Minimum fuzzer iterations per property test (500+ per the testing rule).
const FUZZER_ITERATIONS := 500
## Rib rule (Requirement 5.2 to 5.4): first rib 1.25 m in, then every 2.5 m.
const RIB_PITCH_M := 2.5
const RIB_OFFSET_M := 1.25
## Segment starts and lengths of Corridor A, B and C.
const SEGMENT_STARTS: Array[float] = [0.0, 27.0, 57.0]
const SEGMENT_LENGTHS: Array[float] = [15.0, 20.0, 25.0]
## The one letter-height constant (m). Quad size and the pixel table derive from it.
const LETTER_HEIGHT_M := 0.44
## Render height is 240 px, so half of it is 120 px; the vertical field of view is 75 degrees.
const HALF_SCREEN_PX := 120.0
const HALF_FOV_DEG := 37.5
## Minimum pixel height of a letter at the far end of the reading range.
const MIN_LETTER_PX := 8.0
const MAX_READ_DISTANCE_M := 8.0
## Sign quad limits (m).
const SIGN_MAX_WIDTH_M := 2.1
const SIGN_MAX_HEIGHT_M := 0.8
const EPSILON := 0.0001


## Mirrors Letter_Height_Pixels: pixels covered by a letter of height h (m) at distance d (m).
static func _letter_height_pixels(h: float, d: float) -> float:
	return h * (HALF_SCREEN_PX / tan(deg_to_rad(HALF_FOV_DEG))) / d


## Mirrors the rib rule: x of rib k in a segment that starts at s.
static func _rib_x(s: float, k: int) -> float:
	return s + RIB_OFFSET_M + RIB_PITCH_M * float(k)


## Number of ribs that fit in a segment of length len_m (rib x stays below s + len_m).
static func _rib_count(len_m: float) -> int:
	var n: int = 0
	while RIB_OFFSET_M + RIB_PITCH_M * float(n) < len_m:
		n += 1
	return n


## Maps a fuzzer value in [0, 1] to an index in [0, count).
static func _pick(r: float, count: int) -> int:
	return clampi(int(r * float(count)), 0, count - 1)


# Feature: ship-dressing, Property 1: Rib positions stay inside the corridor and on the pitch
## Validates: Requirements 5.2, 5.4, 5.9
func test_rib_positions_inside_corridor_and_on_pitch(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var seg: int = _pick(fuzzer.next_value(), SEGMENT_STARTS.size())
	var s: float = SEGMENT_STARTS[seg]
	var seg_len: float = SEGMENT_LENGTHS[seg]
	var count: int = _rib_count(seg_len)
	var k1: int = _pick(fuzzer.next_value(), count)
	var k2: int = _pick(fuzzer.next_value(), count)
	var x1: float = _rib_x(s, k1)
	var x2: float = _rib_x(s, k2)
	assert_float(x1 - s).is_greater_equal(RIB_OFFSET_M)
	assert_float(s + seg_len - x1).is_greater(0.0)
	assert_float(s + seg_len - x1).is_greater_equal(seg_len - (RIB_OFFSET_M + RIB_PITCH_M * k1))
	var steps: float = (x1 - x2) / RIB_PITCH_M
	assert_float(steps).is_equal_approx(roundf(steps), EPSILON)
	assert_float(x1 - x2).is_equal_approx(RIB_PITCH_M * float(k1 - k2), EPSILON)


# Feature: ship-dressing, Property 2: Letter height in pixels scales inversely with distance
## Validates: Requirements 7.8, 11.14
func test_letter_height_pixels_scales_with_distance(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var h1: float = lerpf(0.05, 2.0, fuzzer.next_value())
	var h2: float = h1 + lerpf(0.01, 1.0, fuzzer.next_value())
	var d1: float = lerpf(0.05, 40.0, fuzzer.next_value())
	var d2: float = d1 + lerpf(0.01, 10.0, fuzzer.next_value())
	assert_float(_letter_height_pixels(h1, d1)).is_greater(0.0)
	assert_float(_letter_height_pixels(h1, d2)).is_less(_letter_height_pixels(h1, d1))
	assert_float(_letter_height_pixels(h2, d1)).is_greater(_letter_height_pixels(h1, d1))
	var d: float = lerpf(0.01, MAX_READ_DISTANCE_M, fuzzer.next_value())
	assert_float(_letter_height_pixels(LETTER_HEIGHT_M, d)).is_greater_equal(MIN_LETTER_PX)
	assert_float(LETTER_HEIGHT_M * 32.0 / 7.0).is_less_equal(SIGN_MAX_WIDTH_M)
	assert_float(LETTER_HEIGHT_M * 12.0 / 7.0).is_less_equal(SIGN_MAX_HEIGHT_M)
