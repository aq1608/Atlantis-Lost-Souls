# Feature: prologue-sound -- Group S: the white water of the exterior shot (task 16.9).
# Breakers, Wash and Hull_Spray quads follow SinkingMath; the Foam_Shader is hard-edged; the
# exterior total stays within the cap at every second.
extends GdUnitTestSuite

const SHOT_SCENE: PackedScene = preload("res://lost_souls/level/sinking_shot.tscn")
const TOLERANCE: float = 1e-4
const BREAKER_TIMES: Array[float] = [0.0, 9.0, 10.0, 10.5, 11.0, 12.5, 13.5, 14.5, 15.5, 16.0]
const WASH_TIMES: Array[float] = [0.0, 10.2, 10.5, 11.5, 12.5, 13.8, 14.5, 16.0]
const SPRAY_HIT_OFFSET_S: float = 0.4
const FOAM_GROUP_PATHS: Array[String] = [
	"Water/FoamQuads", "Breakers/BreakerQuads", "Wash/WashQuads", "HullSpray/SprayQuads"
]
const HIDDEN_PATHS: Array[String] = ["Water/FoamQuads", "Breakers", "Wash", "HullSpray"]


func _make_shot() -> SinkingShot:
	var shot: SinkingShot = auto_free(SHOT_SCENE.instantiate()) as SinkingShot
	add_child(shot)
	return shot


func _multi_of(shot: SinkingShot, path: String) -> MultiMesh:
	var node: MultiMeshInstance3D = shot.get_node(path) as MultiMeshInstance3D
	assert_object(node).is_not_null()
	return node.multimesh


func _assert_same(actual: Transform3D, expected: Transform3D) -> void:
	var tol: Vector3 = Vector3.ONE * TOLERANCE
	assert_vector(actual.origin).is_equal_approx(expected.origin, tol)
	assert_vector(actual.basis.x).is_equal_approx(expected.basis.x, tol)
	assert_vector(actual.basis.y).is_equal_approx(expected.basis.y, tol)
	assert_vector(actual.basis.z).is_equal_approx(expected.basis.z, tol)


# Requirements 31.4, 31.7: three Breakers of six quads, each as SinkingMath places it.
func test_breaker_quads_follow_sinking_math() -> void:
	var shot: SinkingShot = _make_shot()
	var multi: MultiMesh = _multi_of(shot, "Breakers/BreakerQuads")
	assert_int(multi.instance_count).is_equal(18)
	assert_object(multi.mesh).is_instanceof(QuadMesh)
	for t: float in BREAKER_TIMES:
		shot.set_time(t)
		for k: int in range(SinkingMath.BREAK_HIT_S.size()):
			for q: int in range(SinkingMath.BREAKER_QUADS):
				var want: Transform3D = SinkingMath.breaker_quad_transform(k, q, t)
				_assert_same(multi.get_instance_transform(k * SinkingMath.BREAKER_QUADS + q), want)


# Requirements 31.7, 31.8: two flat Wash quads per Breaker, as SinkingMath places them.
func test_wash_quads_follow_sinking_math() -> void:
	var shot: SinkingShot = _make_shot()
	var multi: MultiMesh = _multi_of(shot, "Wash/WashQuads")
	assert_int(multi.instance_count).is_equal(6)
	assert_object(multi.mesh).is_instanceof(QuadMesh)
	for t: float in WASH_TIMES:
		shot.set_time(t)
		for k: int in range(SinkingMath.BREAK_HIT_S.size()):
			for j: int in range(SinkingMath.WASH_QUADS):
				var want: Transform3D = SinkingMath.wash_quad_transform(k, j, t)
				_assert_same(multi.get_instance_transform(k * SinkingMath.WASH_QUADS + j), want)


# Requirements 32.3, 31.7: six spray quads at the burst positions, turned like the camera.
func test_hull_spray_quads_follow_sinking_math_and_face_the_camera() -> void:
	var shot: SinkingShot = _make_shot()
	var multi: MultiMesh = _multi_of(shot, "HullSpray/SprayQuads")
	assert_int(multi.instance_count).is_equal(SinkingMath.SPRAY_BURST_COUNT)
	var times: Array[float] = [0.0, 10.0]
	for hit: float in SinkingMath.BREAK_HIT_S:
		times.append(hit + SinkingMath.SPRAY_DELAY_S + SPRAY_HIT_OFFSET_S)
	for t: float in times:
		shot.set_time(t)
		var camera_basis: Basis = shot.camera().transform.basis
		for i: int in range(multi.instance_count):
			var xform: Transform3D = multi.get_instance_transform(i)
			var side: float = maxf(
				SinkingMath.spray_burst_scale(i, t), SinkingMath.QUAD_HIDDEN_SCALE
			)
			assert_vector(xform.origin).is_equal_approx(
				SinkingMath.spray_burst_position(i, t), Vector3.ONE * TOLERANCE
			)
			assert_float(xform.basis.get_scale().x).is_equal_approx(side, TOLERANCE)
			assert_vector(xform.basis.orthonormalized().z).is_equal_approx(
				camera_basis.z, Vector3.ONE * TOLERANCE
			)
	shot.set_time(SinkingMath.BREAK_HIT_S[0] + SinkingMath.SPRAY_DELAY_S + SPRAY_HIT_OFFSET_S)
	assert_float(multi.get_instance_transform(0).basis.get_scale().x).is_greater(0.5)


# Requirements 31.8, 34.2: discard and hard cells, no gradient, alpha or TIME; every white-water
# group uses it with its own coverage.
func test_foam_shader_is_hard_edged() -> void:
	var code: String = SinkingShot.FOAM_SHADER_CODE
	assert_str(code).contains("discard")
	for word: String in ["smoothstep", "ALPHA", "TIME"]:
		assert_bool(code.contains(word)).is_false()
	assert_str(code).contains("ps1_snap_enabled")
	assert_str(code).contains("floor(world_pos / %.6f)" % SinkingMath.FOAM_CELL_M)
	assert_str(code).contains("floor(elapsed * %.6f)" % SinkingMath.FOAM_FLICKER_HZ)
	assert_bool(code.contains("%")).is_false()
	var shot: SinkingShot = _make_shot()
	var coverages: Array[float] = [0.45, 0.55, 0.40, 0.60]
	for i: int in range(FOAM_GROUP_PATHS.size()):
		var mat: ShaderMaterial = (
			_multi_of(shot, FOAM_GROUP_PATHS[i]).mesh.material as ShaderMaterial
		)
		assert_str(mat.shader.code).is_equal(code)
		assert_float(float(mat.get_shader_parameter("coverage"))).is_equal_approx(
			coverages[i], 1e-6
		)
		assert_float(float(mat.get_shader_parameter("coverage"))).is_between(0.2, 0.8)


# Requirements 34.1, 34.6, 36.1: the sum of every node stays at 786, at most 800, at every second
# and at the three hits.
func test_exterior_budget_is_at_most_800_at_every_second() -> void:
	var shot: SinkingShot = _make_shot()
	var times: Array[float] = []
	for step: int in range(41):
		times.append(float(step) * 0.5)
	for hit: float in SinkingMath.BREAK_HIT_S:
		times.append(hit)
	for t: float in times:
		shot.set_time(t)
		assert_int(shot.triangle_total()).is_equal(786)
		assert_int(shot.triangle_total()).is_less_equal(SinkingMath.MAX_TRIANGLES)
	assert_int(shot.triangle_counts().size()).is_equal(16)


# Requirement 31.7: all four white-water groups are shown before the dive and hidden from it; the
# sea itself stays.
func test_foam_groups_hide_under_water() -> void:
	var shot: SinkingShot = _make_shot()
	for t: float in [10.5, 14.5, SinkingMath.UNDERWATER_S - 0.05]:
		shot.set_time(t)
		for path: String in HIDDEN_PATHS:
			assert_bool((shot.get_node(path) as Node3D).visible).is_true()
	for t: float in [SinkingMath.UNDERWATER_S, 17.0, 20.0]:
		shot.set_time(t)
		for path: String in HIDDEN_PATHS:
			assert_bool((shot.get_node(path) as Node3D).visible).is_false()
		assert_bool((shot.get_node("Water/Sea") as Node3D).visible).is_true()


# Requirements 29.5, 29.7: the grid constants of SinkingMath are written into the sea shader.
func test_exterior_sea_code_holds_the_grid_constants() -> void:
	var code: String = SinkingShot.exterior_sea_code()
	var a_nodes: PackedStringArray = PackedStringArray()
	for value: float in SinkingMath.SEA_A_NODES:
		a_nodes.append("%.6f" % value)
	var c_nodes: PackedStringArray = PackedStringArray()
	for value: float in SinkingMath.SEA_C_NODES:
		c_nodes.append("%.6f" % value)
	assert_str(code).contains("A_NODES[%d] = float[](%s)" % [a_nodes.size(), ", ".join(a_nodes)])
	assert_str(code).contains("C_NODES[%d] = float[](%s)" % [c_nodes.size(), ", ".join(c_nodes)])
	assert_str(code).contains("round((VERTEX.x + 0.5) * %d.0)" % (a_nodes.size() - 1))
	assert_str(code).contains("round((VERTEX.z + 0.5) * %d.0)" % (c_nodes.size() - 1))
	assert_str(code).contains(
		"VIEW_AXIS = vec2(%.6f, %.6f)" % [SinkingMath.VIEW_AXIS.x, SinkingMath.VIEW_AXIS.y]
	)
	assert_bool(code.contains("@")).is_false()
