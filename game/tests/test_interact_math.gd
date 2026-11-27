# Feature: sunken-ship-day-1 — InteractMath look-at targeting property suite.
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible and replayable.
const FUZZER_SEED := 42
## Minimum fuzzer iterations per property test (500+ per the testing rule).
const FUZZER_ITERATIONS := 500
## Day-1 interaction range in metres (design Data Models, Req 7.6).
const MAX_RANGE := 2.0
## Day-1 angular tolerance in degrees (design Data Models, Req 7.6).
const MAX_ANGLE_DEG := 35.0


## Builds a non-degenerate unit direction from two fuzzed angles (yaw, pitch). Never the zero
## vector, so the ahead/behind/range tests always have a well-defined direction to work with.
func _unit_dir(yaw: float, pitch: float) -> Vector3:
	var cp := cos(pitch)
	return Vector3(cp * cos(yaw), sin(pitch), cp * sin(yaw)).normalized()


# Feature: sunken-ship-day-1, Property 3: Clue directly ahead and within range is targetable.
## For any camera position, any unit forward direction, and a clue placed exactly along that forward
## at a distance strictly less than MAX_RANGE, InteractMath.is_targetable returns true (angle 0 <=
## MAX_ANGLE_DEG and distance < MAX_RANGE). Fuzzed, seed 42, 500 iterations.
func test_clue_ahead_within_range_is_targetable(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var cam_pos := Vector3(
		lerpf(-50.0, 50.0, fuzzer.next_value()),
		lerpf(-50.0, 50.0, fuzzer.next_value()),
		lerpf(-50.0, 50.0, fuzzer.next_value()),
	)
	var yaw := lerpf(-PI, PI, fuzzer.next_value())
	var pitch := lerpf(-PI / 2.0 + 0.01, PI / 2.0 - 0.01, fuzzer.next_value())
	var forward := _unit_dir(yaw, pitch)
	var dist := lerpf(0.0, MAX_RANGE * 0.99, fuzzer.next_value())
	var clue_pos := cam_pos + forward * dist
	var hit := InteractMath.is_targetable(cam_pos, forward, clue_pos, MAX_RANGE, MAX_ANGLE_DEG)
	assert_bool(hit).is_true()


# Feature: sunken-ship-day-1, Property 4: Clue behind the camera is not targetable.
## For any camera position and unit forward, a clue placed in the OPPOSITE direction (180 degrees,
## well beyond MAX_ANGLE_DEG) within range yields is_targetable false. Fuzzed, seed 42, 500 iters.
func test_clue_behind_camera_is_not_targetable(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var cam_pos := Vector3(
		lerpf(-50.0, 50.0, fuzzer.next_value()),
		lerpf(-50.0, 50.0, fuzzer.next_value()),
		lerpf(-50.0, 50.0, fuzzer.next_value()),
	)
	var yaw := lerpf(-PI, PI, fuzzer.next_value())
	var pitch := lerpf(-PI / 2.0 + 0.01, PI / 2.0 - 0.01, fuzzer.next_value())
	var forward := _unit_dir(yaw, pitch)
	var dist := lerpf(0.01, MAX_RANGE * 0.99, fuzzer.next_value())
	var clue_pos := cam_pos - forward * dist
	var hit := InteractMath.is_targetable(cam_pos, forward, clue_pos, MAX_RANGE, MAX_ANGLE_DEG)
	assert_bool(hit).is_false()


# Feature: sunken-ship-day-1, Property 5: Clue beyond max_range is never targetable.
## For any camera position, any unit forward, and any unit direction to the clue, placing the clue
## at a distance strictly greater than MAX_RANGE yields is_targetable false regardless of the
## viewing angle (even directly ahead). Fuzzed, seed 42, 500 iterations.
func test_clue_beyond_range_is_never_targetable(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var cam_pos := Vector3(
		lerpf(-50.0, 50.0, fuzzer.next_value()),
		lerpf(-50.0, 50.0, fuzzer.next_value()),
		lerpf(-50.0, 50.0, fuzzer.next_value()),
	)
	var forward := _unit_dir(
		lerpf(-PI, PI, fuzzer.next_value()),
		lerpf(-PI / 2.0 + 0.01, PI / 2.0 - 0.01, fuzzer.next_value()),
	)
	var to_dir := _unit_dir(
		lerpf(-PI, PI, fuzzer.next_value()),
		lerpf(-PI / 2.0 + 0.01, PI / 2.0 - 0.01, fuzzer.next_value()),
	)
	var dist := lerpf(MAX_RANGE + 0.01, MAX_RANGE + 100.0, fuzzer.next_value())
	var clue_pos := cam_pos + to_dir * dist
	var hit := InteractMath.is_targetable(cam_pos, forward, clue_pos, MAX_RANGE, MAX_ANGLE_DEG)
	assert_bool(hit).is_false()
	# Also beyond range but directly ahead: still false, range dominates angle.
	var ahead_far := cam_pos + forward * dist
	var ahead_hit := InteractMath.is_targetable(
		cam_pos, forward, ahead_far, MAX_RANGE, MAX_ANGLE_DEG
	)
	assert_bool(ahead_hit).is_false()


# Feature: sunken-ship-day-1, Property 6: Targeting is rotation-invariant (metamorphic).
## For any base setup and any rotation R applied to both cam_forward and the relative clue offset
## about cam_pos (distance preserved), is_targetable returns the SAME boolean as the unrotated
## inputs. Fuzzed, seed 42, 500 iterations.
func test_targeting_is_rotation_invariant(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var cam_pos := Vector3(
		lerpf(-50.0, 50.0, fuzzer.next_value()),
		lerpf(-50.0, 50.0, fuzzer.next_value()),
		lerpf(-50.0, 50.0, fuzzer.next_value()),
	)
	var forward := _unit_dir(
		lerpf(-PI, PI, fuzzer.next_value()),
		lerpf(-PI / 2.0 + 0.01, PI / 2.0 - 0.01, fuzzer.next_value()),
	)
	var offset_dir := _unit_dir(
		lerpf(-PI, PI, fuzzer.next_value()),
		lerpf(-PI / 2.0 + 0.01, PI / 2.0 - 0.01, fuzzer.next_value()),
	)
	var offset := offset_dir * lerpf(0.0, MAX_RANGE + 50.0, fuzzer.next_value())
	var clue_pos := cam_pos + offset
	var euler := Vector3(
		lerpf(-PI, PI, fuzzer.next_value()),
		lerpf(-PI, PI, fuzzer.next_value()),
		lerpf(-PI, PI, fuzzer.next_value()),
	)
	var rot := Basis.from_euler(euler)
	var base_result := InteractMath.is_targetable(
		cam_pos, forward, clue_pos, MAX_RANGE, MAX_ANGLE_DEG
	)
	var rot_forward := rot * forward
	var rot_clue_pos := cam_pos + rot * offset
	var rot_result := InteractMath.is_targetable(
		cam_pos, rot_forward, rot_clue_pos, MAX_RANGE, MAX_ANGLE_DEG
	)
	assert_bool(rot_result == base_result).is_true()


# Feature: sunken-ship-day-1, Property 7: Degenerate same-point is targetable (edge-case example).
## When clue_pos == cam_pos the direction is the zero vector; Vector3.angle_to defines the angle as
## 0 and the distance is 0 <= max_range, so is_targetable returns true for any forward, any
## max_range >= 0, any max_angle_deg >= 0 (Req 7.5). Not fuzzed.
func test_same_point_is_targetable() -> void:
	var p := Vector3(3.0, -1.5, 7.25)
	assert_bool(InteractMath.is_targetable(p, Vector3(0.0, 0.0, -1.0), p, 2.0, 35.0)).is_true()
	assert_bool(InteractMath.is_targetable(p, Vector3.ZERO, p, 0.0, 0.0)).is_true()
	assert_bool(InteractMath.is_targetable(p, Vector3(5.0, 0.0, 0.0), p, 10.0, 90.0)).is_true()


# Feature: sunken-ship-day-1, Property 7: Non-normalized / zero cam_forward contract (edge-case).
## cam_forward is normalized internally, so a non-normalized multiple of a direction gives the same
## result as its normalized form; a zero cam_forward reduces to the range test (angle defined as 0),
## so an in-range clue is targetable regardless of forward (Req 7.4, 7.5, 8.4). Not fuzzed.
func test_non_normalized_and_zero_forward_contract() -> void:
	var cam_pos := Vector3(1.0, 2.0, 3.0)
	var dir := Vector3(0.0, 0.0, -1.0)
	var clue_pos := cam_pos + dir * 1.5
	# Non-normalized forward (scaled) equals its normalized form.
	var normalized_result := InteractMath.is_targetable(cam_pos, dir, clue_pos, 2.0, 35.0)
	var scaled_result := InteractMath.is_targetable(cam_pos, dir * 17.3, clue_pos, 2.0, 35.0)
	assert_bool(scaled_result == normalized_result).is_true()
	assert_bool(scaled_result).is_true()
	# A clue off to the side: a scaled forward still matches its normalized form (off-angle case).
	var side_clue := cam_pos + Vector3(1.0, 0.0, -1.0).normalized() * 1.5
	var norm_side := InteractMath.is_targetable(cam_pos, dir, side_clue, 2.0, 35.0)
	var scaled_side := InteractMath.is_targetable(cam_pos, dir * 4.0, side_clue, 2.0, 35.0)
	assert_bool(scaled_side == norm_side).is_true()
	# Zero cam_forward reduces to the range test: angle defined as 0, so in-range clue is targetable.
	assert_bool(InteractMath.is_targetable(cam_pos, Vector3.ZERO, clue_pos, 2.0, 35.0)).is_true()
	var out_of_range := cam_pos + dir * 5.0
	var far_hit := InteractMath.is_targetable(cam_pos, Vector3.ZERO, out_of_range, 2.0, 35.0)
	assert_bool(far_hit).is_false()
