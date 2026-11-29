# Feature: prologue -- sinking shot triangle guard and content (Task 2.4, Req 3 and 4.11).
# Triangles come from the real mesh arrays at runtime, MultiMesh instances included.
# Built numbers: ship 116, cliffs 60 (5 boxes), ground 4, city 276, bubbles 24, total 480 = the cap.
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible.
const FUZZER_SEED: int = 42
## Minimum fuzzer iterations per property test (500+ per the testing rule).
const FUZZER_ITERATIONS: int = 500

const SHOT_SCENE: PackedScene = preload("res://lost_souls/level/sinking_shot.tscn")
const SURFACE_SHADER_PATH: String = "res://addons/ps1_resurrect/shaders/ps1_surface.gdshader"
const SHOT_SCRIPT_PATH: String = "res://lost_souls/level/sinking_shot.gd"

## Measured group budgets (the design table). Their sum is the cap.
const GROUP_BUDGETS: Dictionary = {
	"ship": 116,
	"cliffs": 60,
	"ground": 4,
	"city": 276,
	"bubbles": 24,
}
const SAMPLE_TIMES: Array[float] = [0.0, 4.0, 8.0]
const FORBIDDEN_SCRIPT_WORDS: PackedStringArray = ["create_tween", "Tween", "AnimationPlayer"]
const FORBIDDEN_PATH_ENDS: PackedStringArray = [".glb", ".png", ".ogg"]


func _make_shot() -> SinkingShot:
	var shot: SinkingShot = auto_free(SHOT_SCENE.instantiate()) as SinkingShot
	add_child(shot)
	return shot


func _within_cap(shot: SinkingShot) -> bool:
	return shot.triangle_total() <= SinkingMath.MAX_TRIANGLES


func _mesh_nodes(root: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		found.append(node as MeshInstance3D)
	return found


func _multi_nodes(root: Node) -> Array[MultiMeshInstance3D]:
	var found: Array[MultiMeshInstance3D] = []
	for node: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
		found.append(node as MultiMeshInstance3D)
	return found


## Every mesh resource in the tree (MeshInstance3D and MultiMesh meshes).
func _all_meshes(root: Node) -> Array[Mesh]:
	var meshes: Array[Mesh] = []
	for inst: MeshInstance3D in _mesh_nodes(root):
		meshes.append(inst.mesh)
	for multi: MultiMeshInstance3D in _multi_nodes(root):
		meshes.append(multi.multimesh.mesh)
	return meshes


func _count_of(parent: Node, mesh_class: String) -> int:
	var count: int = 0
	for inst: MeshInstance3D in _mesh_nodes(parent):
		if inst.mesh.get_class() == mesh_class:
			count += 1
	return count


# Requirement 3.7, plus a guard that proves the check can fail.
func test_total_triangles_within_the_cap() -> void:
	var shot: SinkingShot = _make_shot()
	assert_int(SinkingMath.MAX_TRIANGLES).is_equal(480)
	assert_int(shot.triangle_total()).is_less_equal(SinkingMath.MAX_TRIANGLES)
	assert_bool(_within_cap(shot)).is_true()
	# Guard: a copy with one extra mesh must count higher, go over the cap and fail the check.
	var copy: SinkingShot = _make_shot()
	var extra: MeshInstance3D = MeshInstance3D.new()
	extra.mesh = BoxMesh.new()
	copy.get_node("Cliffs").add_child(extra)
	assert_int(copy.triangle_total()).is_equal(shot.triangle_total() + 12)
	assert_int(copy.triangle_total()).is_greater(SinkingMath.MAX_TRIANGLES)
	assert_bool(_within_cap(copy)).is_false()
	assert_bool(_within_cap(shot)).is_true()


# Requirement 3.7
func test_group_triangles_within_the_table() -> void:
	var shot: SinkingShot = _make_shot()
	var counts: Dictionary = shot.triangle_counts()
	var sum: int = 0
	for key: String in GROUP_BUDGETS:
		assert_bool(counts.has(key)).is_true()
		assert_int(int(counts[key])).is_greater(0)
		assert_int(int(counts[key])).is_less_equal(int(GROUP_BUDGETS[key]))
		sum += int(counts[key])
	assert_int(counts.size()).is_equal(GROUP_BUDGETS.size())
	assert_int(sum).is_equal(shot.triangle_total())


# Requirement 3.11
func test_counter_counts_each_primitive_exactly() -> void:
	assert_int(SinkingShot.mesh_triangles(BoxMesh.new())).is_equal(12)
	assert_int(SinkingShot.mesh_triangles(PrismMesh.new())).is_equal(8)
	assert_int(SinkingShot.mesh_triangles(QuadMesh.new())).is_equal(2)
	assert_int(SinkingShot.mesh_triangles(PlaneMesh.new())).is_equal(2)
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.radial_segments = 6
	cylinder.rings = 1
	assert_int(SinkingShot.mesh_triangles(cylinder)).is_equal(36)
	assert_int(SinkingShot.mesh_triangles(null)).is_equal(0)


# Feature: prologue, Property 12: The triangle counter is additive over MultiMesh instances
# Validates: Requirements 3.7, 3.11
func test_counter_is_additive_over_multimesh_instances(
	fuzzer := IntFuzzer.new(0, 64),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var a: int = fuzzer.next_value()
	var b: int = (a * 7 + 3) % 65
	var root: Node3D = auto_free(Node3D.new())
	var first: MultiMeshInstance3D = _multi_quads(a)
	var second: MultiMeshInstance3D = _multi_quads(b)
	root.add_child(first)
	root.add_child(second)
	assert_int(SinkingShot.count_triangles(first)).is_equal(2 * a)
	assert_int(SinkingShot.count_triangles(second)).is_equal(2 * b)
	assert_int(SinkingShot.count_triangles(root)).is_equal(2 * (a + b))


func _multi_quads(instances: int) -> MultiMeshInstance3D:
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = QuadMesh.new()
	multi.instance_count = instances
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = multi
	return node


# Requirement 3.2
func test_only_primitive_meshes_and_no_imported_assets() -> void:
	var shot: SinkingShot = _make_shot()
	var meshes: Array[Mesh] = _all_meshes(shot)
	assert_int(meshes.size()).is_greater(0)
	for mesh: Mesh in meshes:
		assert_bool(mesh is PrimitiveMesh).is_true()
		_assert_not_imported(mesh.resource_path)
		_assert_not_imported(mesh.material.resource_path)
		var mat: ShaderMaterial = mesh.material as ShaderMaterial
		assert_object(mat.get_shader_parameter("albedo_texture")).is_null()
	assert_array(_mesh_nodes(shot)).is_not_empty()
	for inst: MeshInstance3D in _mesh_nodes(shot):
		assert_object(inst.material_override).is_null()


func _assert_not_imported(path: String) -> void:
	assert_bool(path.begins_with("res://lost_souls/models/")).is_false()
	for ending: String in FORBIDDEN_PATH_ENDS:
		assert_bool(path.ends_with(ending)).is_false()


# Requirement 3.9
func test_every_material_uses_the_ps1_surface_shader() -> void:
	var shot: SinkingShot = _make_shot()
	for mesh: Mesh in _all_meshes(shot):
		var mat: ShaderMaterial = mesh.material as ShaderMaterial
		assert_object(mat).is_not_null()
		assert_str(mat.shader.resource_path).is_equal(SURFACE_SHADER_PATH)


# Requirement 4.11
func test_set_time_applies_the_pose() -> void:
	var shot: SinkingShot = _make_shot()
	var ship: Node3D = shot.get_node("Ship") as Node3D
	var camera: Camera3D = shot.get_node("Camera3D") as Camera3D
	for t: float in SAMPLE_TIMES:
		shot.set_time(t)
		var cam: Dictionary = SinkingMath.camera_pose(t)
		var expected: Vector3 = cam["position"]
		assert_float(ship.rotation.x).is_equal_approx(SinkingMath.roll(t), 0.0001)
		assert_float(ship.position.y).is_equal_approx(SinkingMath.ship_y(t), 0.0001)
		assert_vector(camera.transform.origin).is_equal_approx(expected, Vector3.ONE * 0.0001)


# Requirement 3.10
func test_shot_has_its_own_camera_light_and_environment() -> void:
	var shot: SinkingShot = _make_shot()
	assert_int(shot.find_children("*", "Camera3D", true, false).size()).is_equal(1)
	assert_int(shot.find_children("*", "DirectionalLight3D", true, false).size()).is_equal(1)
	var envs: Array[Node] = shot.find_children("*", "WorldEnvironment", true, false)
	assert_int(envs.size()).is_equal(1)
	assert_object((envs[0] as WorldEnvironment).environment).is_not_null()
	assert_object(shot.get_node("Camera3D").get_parent()).is_same(shot)
	assert_object(shot.get_node("Moon").get_parent()).is_same(shot)


# Requirements 3.5, 3.8: the drowned city stays complete at the cap.
func test_drowned_city_is_complete() -> void:
	var shot: SinkingShot = _make_shot()
	var city: Node = shot.get_node("City")
	assert_int(_count_of(city, "CylinderMesh")).is_equal(5)
	assert_int(_count_of(city, "BoxMesh")).is_equal(8)
	assert_int(_mesh_nodes(city).size()).is_equal(13)
	assert_int(_multi_nodes(city).size()).is_equal(0)
	assert_int(int(shot.triangle_counts()["city"])).is_equal(276)


# Requirements 3.3, 3.4, 3.6: the cliff ring (5 blocks) plus the ship parts and the instance counts.
func test_cliff_ring_has_five_blocks() -> void:
	var shot: SinkingShot = _make_shot()
	assert_int(SinkingShot.CLIFF_COUNT).is_equal(5)
	var cliffs: Node = shot.get_node("Cliffs")
	assert_int(_count_of(cliffs, "BoxMesh")).is_equal(SinkingShot.CLIFF_COUNT)
	assert_int(_mesh_nodes(cliffs).size()).is_equal(SinkingShot.CLIFF_COUNT)
	var ship: Node = shot.get_node("Ship")
	assert_int(_count_of(ship, "BoxMesh")).is_equal(4)
	assert_int(_count_of(ship, "PrismMesh")).is_equal(1)
	assert_int(_count_of(ship, "CylinderMesh")).is_equal(1)
	assert_int(_multi_instances(ship.get_node("Windows"))).is_equal(12)
	assert_int(_multi_instances(shot.get_node("Bubbles/BubbleQuads"))).is_equal(12)


func _multi_instances(node: Node) -> int:
	var multi: MultiMeshInstance3D = node as MultiMeshInstance3D
	assert_object(multi).is_not_null()
	assert_object(multi.multimesh.mesh).is_instanceof(QuadMesh)
	return multi.multimesh.instance_count


# Requirement 3.10
func test_no_animation_nodes_and_no_tween_in_the_script() -> void:
	var shot: SinkingShot = _make_shot()
	assert_int(shot.find_children("*", "AnimationPlayer", true, false).size()).is_equal(0)
	assert_int(shot.find_children("*", "AnimationTree", true, false).size()).is_equal(0)
	var source: String = FileAccess.get_file_as_string(SHOT_SCRIPT_PATH)
	assert_int(source.length()).is_greater(0)
	for word: String in FORBIDDEN_SCRIPT_WORDS:
		assert_bool(source.contains(word)).is_false()
