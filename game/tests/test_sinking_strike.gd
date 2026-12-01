# Feature: prologue-sound -- the strike point, the bolt and the removed roll names (task 14.5).
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible.
const FUZZER_SEED: int = 42
## Minimum fuzzer iterations per property test.
const FUZZER_ITERATIONS: int = 500
const REMOVED_NAMES: Array[String] = [
	"roll",
	"rock",
	"list_ease",
	"fast_roll_start_s",
	"roll_end_s",
	"surface_break_s",
	"submerged_s",
	"groan_s",
]


static func _is_removed(name: String) -> bool:
	var lower: String = name.to_lower()
	return REMOVED_NAMES.has(lower) or lower.begins_with("roll_") or lower.begins_with("list_")


# Validates: Requirements 17.1
func test_sinking_math_has_no_roll_constants() -> void:
	var script: Script = SinkingMath.new().get_script()
	var constants: Dictionary = script.get_script_constant_map()
	assert_bool(constants.has("STRIKE_S")).is_true()
	for key: Variant in constants.keys():
		assert_bool(_is_removed(String(key))).is_false()
	var methods: Array[Dictionary] = script.get_script_method_list()
	assert_bool(methods.size() > 0).is_true()
	for method: Dictionary in methods:
		assert_bool(_is_removed(String(method["name"]))).is_false()


# Feature: prologue-sound, Property 19: The bolt ends on the funnel top and starts in the sky
# Validates: Requirements 17.3, 17.4
func test_bolt_points_end_on_the_funnel_top_and_start_in_the_sky(
	fuzzer := IntFuzzer.new(0, 1),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var points: PackedVector3Array = SinkingMath.bolt_points()
	assert_int(points.size()).is_equal(3)
	var funnel: Vector3 = (
		SinkingMath.ship_transform(SinkingMath.STRIKE_S) * (SinkingMath.FUNNEL_TOP_LOCAL)
	)
	assert_vector(points[points.size() - 1]).is_equal_approx(funnel, Vector3.ONE * 0.001)
	var i: int = fuzzer.next_value()
	assert_float(points[i].y).is_greater(points[i + 1].y)
	assert_float(points[0].y).is_greater(SinkingMath.hull_top_y(SinkingMath.STRIKE_S))
	assert_float(points[0].y - funnel.y).is_greater(SinkingMath.SHIP_EXTENT_M)


# Validates: Requirements 17.5
func test_heave_is_zero_from_the_sinking_start(
	fuzzer := FloatFuzzer.new(SinkingMath.SINK_START_S, PrologueInfo.SINKING_S),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	assert_float(SinkingMath.heave(fuzzer.next_value())).is_equal_approx(0.0, 1e-9)


# Validates: Requirements 17.6
func test_drop_is_continuous_in_position_and_speed_at_the_phase_change() -> void:
	var edge: float = SinkingMath.SINK_END_S
	var eps: float = 0.001
	var before: float = SinkingMath.drop(edge - eps)
	var at: float = SinkingMath.drop(edge)
	var after: float = SinkingMath.drop(edge + eps)
	assert_float(at).is_equal_approx(SinkingMath.SINK_A_DROP_M, 1e-6)
	assert_float(before).is_equal_approx(at, 0.01)
	assert_float(after).is_equal_approx(at, 0.01)
	var speed_before: float = (at - before) / eps
	var speed_after: float = (after - at) / eps
	assert_float(speed_before).is_equal_approx(SinkingMath.SINK_A_END_SPEED_MPS, 0.01)
	assert_float(speed_after).is_equal_approx(SinkingMath.SINK_A_END_SPEED_MPS, 0.01)
