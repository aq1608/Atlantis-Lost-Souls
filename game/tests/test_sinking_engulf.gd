# Feature: prologue-sound -- the crests hide the hull and close over her (Group R).
# Pure: walks the Sample_Clock and reads only SinkingMath.
extends GdUnitTestSuite

## Sample_Clock rate (Requirement glossary): SINK_START_S + n / 30 s.
const SAMPLES_PER_S: int = 30
const WINDOW_START_S: float = 11.0
const WINDOW_END_S: float = 14.5
const HIDDEN_MIN_FRACTION: float = 0.25
const HIDDEN_MAX_FRACTION: float = 0.85
const MIN_STATE_CHANGES: int = 4
const T_CLOSE_MIN_S: float = 14.0
const T_CLOSE_MAX_S: float = 16.0
const HEIGHT_ABOVE_M: float = 100.0
const DEPTH_BELOW_M: float = 50.0


## Sample_Clock times from first (inclusive) up to last (exclusive when exclusive_end).
func _clock(first_s: float, last_s: float, exclusive_end: bool) -> PackedFloat64Array:
	var out: PackedFloat64Array = PackedFloat64Array()
	var n0: int = int(ceil((first_s - SinkingMath.SINK_START_S) * SAMPLES_PER_S - 1e-6))
	var n: int = n0
	while true:
		var t: float = SinkingMath.SINK_START_S + float(n) / float(SAMPLES_PER_S)
		if t > last_s + 1e-9 or (exclusive_end and t >= last_s - 1e-9):
			break
		out.append(t)
		n += 1
	return out


func _lower_half_hidden(t: float) -> bool:
	return SinkingMath.sight_clearance(SinkingMath.lower_half_point(t), t) >= 0.0


func _all_corners_hidden(t: float) -> bool:
	for corner: Vector3 in SinkingMath.hull_top_corners(t):
		if SinkingMath.sight_clearance(corner, t) < 0.0:
			return false
	return true


# Guard: a point far above the camera is a clear line, a point far below the sea is behind it.
func test_sight_clearance_sees_a_wall_and_a_clear_line() -> void:
	for t: float in [SinkingMath.SINK_START_S, 12.0, 15.0]:
		var cam: Vector3 = SinkingMath.camera_pose(t)["position"]
		var clear: float = SinkingMath.sight_clearance(cam + Vector3(0.0, HEIGHT_ABOVE_M, 0.0), t)
		var walled: float = SinkingMath.sight_clearance(cam + Vector3(0.0, -DEPTH_BELOW_M, 0.0), t)
		assert_bool(clear < 0.0).is_true()
		assert_bool(walled >= 0.0).is_true()
		assert_bool(clear < walled).is_true()


# Requirement 33.1
func test_crests_hide_and_show_the_lower_half_from_11_s() -> void:
	var times: PackedFloat64Array = _clock(WINDOW_START_S, WINDOW_END_S, true)
	var hidden: int = 0
	var changes: int = 0
	var previous: bool = false
	for i: int in range(times.size()):
		var now: bool = _lower_half_hidden(times[i])
		hidden += 1 if now else 0
		if i > 0 and now != previous:
			changes += 1
		previous = now
	var fraction: float = float(hidden) / float(times.size())
	assert_bool(fraction >= HIDDEN_MIN_FRACTION and fraction <= HIDDEN_MAX_FRACTION).is_true()
	assert_bool(changes >= MIN_STATE_CHANGES).is_true()


# Requirement 33.2
func test_last_crest_closes_over_her_before_the_dive() -> void:
	var times: PackedFloat64Array = _clock(T_CLOSE_MIN_S, SinkingMath.UNDERWATER_S, false)
	var t_close: float = -1.0
	for i: int in range(times.size() - 1, -1, -1):
		if not _all_corners_hidden(times[i]):
			break
		t_close = times[i]
	assert_bool(t_close >= 0.0).is_true()
	assert_bool(t_close >= T_CLOSE_MIN_S and t_close <= T_CLOSE_MAX_S).is_true()


# Requirement 33.3
func test_she_is_visible_when_the_sinking_starts() -> void:
	var t: float = SinkingMath.SINK_START_S
	var visible: int = 0
	for corner: Vector3 in SinkingMath.hull_top_corners(t):
		if SinkingMath.sight_clearance(corner, t) < 0.0:
			visible += 1
	assert_int(visible).is_greater_equal(1)
