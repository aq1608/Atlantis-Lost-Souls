# Feature: prologue-sound -- swells, horizon waviness, tint and the grid mirror (Group P).
# Pure: reads only SinkingMath and a scene-free PlaneMesh.
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible.
const FUZZER_SEED: int = 42
## Minimum fuzzer iterations per property test.
const FUZZER_ITERATIONS: int = 500
const EPS: float = 1e-6
## Sample times of the waviness: 8.0 + 0.5 k, k = 0 to 16.
const WAVINESS_STEPS: int = 17
const SAMPLES_PER_SECOND: float = 30.0


static func _sample_time(k: int) -> float:
	return 8.0 + 0.5 * float(k)


# Feature: prologue-sound, Property 32: The horizon gets wavier
# Validates: Requirements 29.4
func test_the_horizon_gets_wavier(
	fuzzer := IntFuzzer.new(0, WAVINESS_STEPS - 1),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var k1: int = fuzzer.next_value()
	var k2: int = fuzzer.next_value()
	var m: int = mini(k1, k2)
	var n: int = maxi(k1, k2)
	var wm: float = SinkingMath.horizon_waviness(_sample_time(m))
	var wn: float = SinkingMath.horizon_waviness(_sample_time(n))
	assert_bool(wn >= wm - EPS).is_true()
	var w8: float = SinkingMath.horizon_waviness(8.0)
	assert_bool(SinkingMath.horizon_waviness(16.0) >= 2.5 * w8).is_true()
	assert_bool(SinkingMath.horizon_waviness(12.0) >= 2.0).is_true()


# Feature: prologue-sound, Property 34: The tint follows the height
# Validates: Requirements 29.7
func test_the_tint_follows_the_height(
	fuzzer := FloatFuzzer.new(-6.0, 6.0),
	time_fuzzer := FloatFuzzer.new(0.0, 20.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var t: float = time_fuzzer.next_value()
	var a: float = fuzzer.next_value()
	var b: float = fuzzer.next_value()
	var h1: float = minf(a, b)
	var h2: float = maxf(a, b)
	var s1: float = SinkingMath.sea_tint(h1, t)
	var s2: float = SinkingMath.sea_tint(h2, t)
	assert_bool(s1 >= 0.0).is_true()
	assert_bool(s1 <= s2).is_true()
	assert_bool(s2 <= 1.0).is_true()
	var crest: float = SinkingMath.SEA_CREST_COLOR.get_luminance()
	var trough: float = SinkingMath.SEA_TROUGH_COLOR.get_luminance()
	assert_bool(crest - trough >= 0.15).is_true()


func test_swell_constants_state_the_request() -> void:
	assert_float(SinkingMath.WAVE_AMPLITUDE_M).is_equal(0.8)
	assert_float(SinkingMath.SWELL_AMPLITUDE_END_M).is_equal(3.6)
	assert_float(SinkingMath.CREST_END).is_equal(0.6)
	assert_float(SinkingMath.SINK_START_S).is_equal(8.0)
	assert_float(SinkingMath.SWELL_END_S).is_equal(12.0)
	assert_float(SinkingMath.HORIZON_SAMPLE_M).is_equal(150.0)
	var nodes: int = SinkingMath.SEA_A_NODES.size() * SinkingMath.SEA_C_NODES.size()
	assert_int(nodes).is_equal(132)
	var cells: int = (SinkingMath.SEA_A_NODES.size() - 1) * (SinkingMath.SEA_C_NODES.size() - 1)
	assert_int(cells * 2).is_equal(220)


func test_sea_grid_nodes_are_ordered_and_dense_near_the_ship() -> void:
	for nodes: Array[float] in [SinkingMath.SEA_A_NODES, SinkingMath.SEA_C_NODES]:
		for i: int in range(nodes.size() - 1):
			assert_bool(nodes[i + 1] > nodes[i]).is_true()
		assert_float(nodes[nodes.size() - 1] - nodes[0]).is_equal(SinkingMath.SEA_SIZE_M)
	var a_nodes: Array[float] = SinkingMath.SEA_A_NODES
	for i: int in range(a_nodes.size() - 1):
		if a_nodes[i] >= -20.0 and a_nodes[i + 1] <= 30.0:
			assert_bool(a_nodes[i + 1] - a_nodes[i] <= 10.0).is_true()
	assert_bool(a_nodes.has(-20.0)).is_true()
	assert_bool(a_nodes.has(30.0)).is_true()


# Feature: prologue-sound, Property 33 (second half): the PlaneMesh split matches the mirror
# Validates: Requirements 29.5, 29.6
func test_plane_mesh_split_matches_the_mirror() -> void:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(1.0, 1.0)
	plane.subdivide_width = SinkingMath.SEA_A_NODES.size() - 2
	plane.subdivide_depth = SinkingMath.SEA_C_NODES.size() - 2
	var arrays: Array = plane.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var na: int = SinkingMath.SEA_A_NODES.size() - 1
	var nc: int = SinkingMath.SEA_C_NODES.size() - 1
	assert_int(indices.size() / 3).is_equal(220)
	for t: float in [0.0, 8.0, 10.5, 12.0, 14.5, 16.0, 18.0]:
		for tri: int in range(indices.size() / 3):
			_assert_triangle(verts, indices, tri, na, nc, t)


func _assert_triangle(
	verts: PackedVector3Array, indices: PackedInt32Array, tri: int, na: int, nc: int, t: float
) -> void:
	var a_sum: float = 0.0
	var c_sum: float = 0.0
	var h_sum: float = 0.0
	for corner: int in range(3):
		var v: Vector3 = verts[indices[tri * 3 + corner]]
		var i: int = roundi((v.x + 0.5) * float(na))
		var j: int = roundi((v.z + 0.5) * float(nc))
		a_sum += SinkingMath.SEA_A_NODES[i]
		c_sum += SinkingMath.SEA_C_NODES[j]
		h_sum += SinkingMath.sea_node_height(i, j, t)
	var xz: Vector2 = SinkingMath.sea_xz(a_sum / 3.0, c_sum / 3.0)
	var drawn: float = SinkingMath.sea_mesh_height(xz.x, xz.y, t)
	assert_float(drawn).is_equal_approx(h_sum / 3.0, 1e-5)


func test_camera_stays_a_metre_above_the_sea() -> void:
	var first: int = int(
		roundf((SinkingMath.CUT_S - SinkingMath.SINK_START_S) * SAMPLES_PER_SECOND)
	)
	var last: int = int(
		roundf((SinkingMath.SINK_END_S - SinkingMath.SINK_START_S) * SAMPLES_PER_SECOND)
	)
	var lowest: float = INF
	for n: int in range(first, last + 1):
		var t: float = SinkingMath.SINK_START_S + float(n) / SAMPLES_PER_SECOND
		var pos: Vector3 = SinkingMath.camera_pose(t)["position"]
		lowest = minf(lowest, pos.y - SinkingMath.sea_mesh_height(pos.x, pos.z, t))
	assert_bool(lowest >= 1.0).is_true()


# Feature: prologue-sound, Property 40: The slope shading mirrors the lit faces of the hills
# Validates: Requirements 29.7
func test_slope_shading_lights_the_faces_toward_the_moon(
	fuzzer := FloatFuzzer.new(-150.0, 150.0),
	time_fuzzer := FloatFuzzer.new(8.0, 16.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var x: float = fuzzer.next_value()
	var z: float = fuzzer.next_value()
	var t: float = time_fuzzer.next_value()
	var g: Vector2 = SinkingMath.swell_slope(x, z, t)
	var shade: float = SinkingMath.sea_shade(x, z, t)
	assert_float(shade).is_between(SinkingMath.SHADE_MIN, SinkingMath.SHADE_MAX)
	assert_float(shade).is_equal_approx(SinkingMath.slope_shade(g), EPS)
	# A face rising toward the moon is darker than flat; a face falling toward it is lighter.
	var toward: Vector2 = SinkingMath.MOON_DIR * 0.3
	assert_float(SinkingMath.slope_shade(Vector2.ZERO)).is_equal_approx(1.0, EPS)
	assert_bool(SinkingMath.slope_shade(-toward) > 1.0).is_true()
	assert_bool(SinkingMath.slope_shade(toward) < 1.0).is_true()
	# The slope is the gradient of the lit surface: a 0.1 m step along it matches the dot product.
	var ac: Vector2 = SinkingMath.sea_ac(x, z)
	var step: Vector2 = Vector2(0.1, 0.0)
	var dh: float = (
		SinkingMath.swell_surface(ac.x + 0.1, ac.y, t)
		- SinkingMath.swell_surface(ac.x - 0.1, ac.y, t)
	)
	var along: float = g.dot(SinkingMath.VIEW_AXIS)
	assert_float(dh / (2.0 * step.x)).is_equal_approx(along, 0.05 + 0.05 * absf(along))


# The horizon is a wavy line: at least 3 silhouette bumps of 0.5 degrees across the view from 12 s
# to 13 s, and none of that before the sinking.
func test_horizon_silhouette_has_several_bumps() -> void:
	for t: float in [12.0, 12.5, 13.0]:
		var profile: PackedFloat32Array = SinkingMath.horizon_profile(t, 41)
		var peaks: int = SinkingMath.profile_peaks(profile, SinkingMath.HORIZON_PEAK_SWING_DEG)
		assert_int(peaks).is_greater_equal(3)
	var calm: PackedFloat32Array = SinkingMath.horizon_profile(SinkingMath.SINK_START_S, 41)
	assert_int(SinkingMath.profile_peaks(calm, SinkingMath.HORIZON_PEAK_SWING_DEG)).is_equal(1)
	assert_bool(SinkingShot.exterior_sea_code().contains("@")).is_false()


func test_profile_peaks_counts_bumps_with_hysteresis() -> void:
	var flat: PackedFloat32Array = PackedFloat32Array([0.0, 0.1, 0.0, 0.1, 0.0])
	assert_int(SinkingMath.profile_peaks(flat, 0.5)).is_equal(1)
	var three: PackedFloat32Array = PackedFloat32Array([0.0, 1.0, 0.0, 1.0, 0.0, 1.0, 0.0])
	assert_int(SinkingMath.profile_peaks(three, 0.5)).is_equal(3)
