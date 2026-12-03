# Feature: prologue-sound -- exterior shot triangle guard and content (Task 14.11, Req 17, 18, 21).
# Triangles come from the real mesh arrays at runtime, MultiMesh instances included.
# Measured (task 16.12): ship 20, decks 48, lifeboats 36, funnel_mast 36, windows 40, cliffs 48,
# ground 2, water 230, village 16, stars 10, city 196, bubbles 48, bolt 4, breakers 36, wash 12,
# hull_spray 12 = 794 of the 800 cap.
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible.
const FUZZER_SEED: int = 42
## Minimum fuzzer iterations per property test (500+ per the testing rule).
const FUZZER_ITERATIONS: int = 500

const SHOT_SCENE: PackedScene = preload("res://lost_souls/level/sinking_shot.tscn")
const SURFACE_SHADER_PATH: String = "res://addons/ps1_resurrect/shaders/ps1_surface.gdshader"
const SHOT_SCRIPT_PATH: String = "res://lost_souls/level/sinking_shot.gd"

## Measured group counts (the design table). Their sum is 794.
const GROUP_COUNTS: Dictionary = {
	"ship": 20,
	"decks": 48,
	"lifeboats": 36,
	"funnel_mast": 36,
	"windows": 40,
	"cliffs": 48,
	"ground": 2,
	"water": 230,
	"village": 16,
	"stars": 10,
	"city": 196,
	"bubbles": 48,
	"bolt": 4,
	"breakers": 36,
	"wash": 12,
	"hull_spray": 12,
}
const GROUP_SUM: int = 794
const POSE_TIMES: Array[float] = [0.0, 3.5, 7.5, 8.0, 12.0, 16.0, 20.0]
## Seconds after a bubble's emit time at which the tests sample it.
const BUBBLE_MARGIN_S: float = 0.5
## Shorter sample offset that keeps a bubble below the surface.
const BUBBLE_SAMPLE_S: float = 0.1
const FORBIDDEN_SCRIPT_WORDS: PackedStringArray = ["create_tween", "Tween", "AnimationPlayer"]
const FORBIDDEN_PATH_ENDS: PackedStringArray = [".glb", ".png", ".ogg"]
const FORBIDDEN_NODE_NAMES: PackedStringArray = [
	"sea diamond",
	"concordia",
	"antikythera",
	"samina",
	"britannic",
	"mercedes",
	"sapona",
	"santorini",
	"giglio",
	"paros",
	"bimini",
]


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


func _albedo(mesh: Mesh) -> Color:
	var mat: ShaderMaterial = mesh.material as ShaderMaterial
	return mat.get_shader_parameter("albedo_color") as Color


func _assert_color(actual: Color, expected: Color) -> void:
	assert_bool(actual.is_equal_approx(expected)).is_true()


func _luma(color: Color) -> float:
	return 0.2126 * color.r + 0.7152 * color.g + 0.0722 * color.b


func _multi_of(shot: SinkingShot, path: String) -> MultiMesh:
	var node: MultiMeshInstance3D = shot.get_node(path) as MultiMeshInstance3D
	assert_object(node).is_not_null()
	return node.multimesh


func _assert_not_imported(path: String) -> void:
	assert_bool(path.begins_with("res://lost_souls/models/")).is_false()
	for ending: String in FORBIDDEN_PATH_ENDS:
		assert_bool(path.ends_with(ending)).is_false()


func _multi_quads(instances: int) -> MultiMeshInstance3D:
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = QuadMesh.new()
	multi.instance_count = instances
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = multi
	return node


# Requirements 3.11, 20.20, plus a guard that proves the check can fail.
func test_total_triangles_within_the_cap() -> void:
	var shot: SinkingShot = _make_shot()
	assert_int(SinkingMath.MAX_TRIANGLES).is_equal(800)
	assert_int(shot.triangle_total()).is_equal(GROUP_SUM)
	assert_bool(_within_cap(shot)).is_true()
	# Guard 1: an extra MeshInstance3D box in a copy counts 12 more.
	var copy: SinkingShot = _make_shot()
	var extra: MeshInstance3D = MeshInstance3D.new()
	extra.mesh = BoxMesh.new()
	copy.get_node("Cliffs").add_child(extra)
	assert_int(copy.triangle_total()).is_equal(GROUP_SUM + 12)
	# Guard 2: an extra MultiMesh of 100 quads (+212 with the box) pushes the total over the cap.
	copy.get_node("Bubbles").add_child(_multi_quads(100))
	assert_int(copy.triangle_total()).is_equal(GROUP_SUM + 212)
	assert_int(copy.triangle_total()).is_greater(SinkingMath.MAX_TRIANGLES)
	assert_bool(_within_cap(copy)).is_false()
	assert_bool(_within_cap(shot)).is_true()


# Requirements 20.20, 20.30, 34.1: the sixteen groups as measured.
func test_group_triangles_within_the_table() -> void:
	var shot: SinkingShot = _make_shot()
	var counts: Dictionary = shot.triangle_counts()
	var sum: int = 0
	assert_int(counts.size()).is_equal(GROUP_COUNTS.size())
	for key: String in GROUP_COUNTS:
		assert_bool(counts.has(key)).is_true()
		assert_int(int(counts[key])).is_equal(int(GROUP_COUNTS[key]))
		sum += int(counts[key])
	assert_int(sum).is_equal(GROUP_SUM)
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
# Validates: Requirements 3.11, 20.20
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
	for inst: MeshInstance3D in _mesh_nodes(shot):
		assert_object(inst.material_override).is_null()


# Requirement 20.21: the sea shader and the Foam_Shader are the only non-PS1 shaders.
func test_every_material_uses_the_ps1_surface_shader_except_the_sea_and_the_foam() -> void:
	var shot: SinkingShot = _make_shot()
	var sea_meshes: int = 0
	var foam_meshes: int = 0
	for mesh: Mesh in _all_meshes(shot):
		var mat: ShaderMaterial = mesh.material as ShaderMaterial
		assert_object(mat).is_not_null()
		if mat.shader.resource_path == SURFACE_SHADER_PATH:
			continue
		assert_str(mat.shader.code).contains("ps1_snap_enabled")
		if mat.shader.code == SinkingShot.FOAM_SHADER_CODE:
			foam_meshes += 1
		else:
			sea_meshes += 1
			assert_str(mat.shader.code).is_equal(SinkingShot.exterior_sea_code())
	# The sea plane alone: the horizon quad is gone (task 16.8). Foam, Breakers, Wash, spray.
	assert_int(sea_meshes).is_equal(1)
	assert_int(foam_meshes).is_equal(4)
	assert_object(shot.get_node("Water/Sea")).is_not_null()
	assert_object(shot.get_node_or_null("Water/Horizon")).is_null()


# Requirements 29.5, 29.8: double-sided Sea_Grid of 14 by 6 cells, no horizon quad.
func test_water_plane_is_double_sided_with_a_wave_shader() -> void:
	var shot: SinkingShot = _make_shot()
	var sea: MeshInstance3D = shot.get_node("Water/Sea") as MeshInstance3D
	var plane: PlaneMesh = sea.mesh as PlaneMesh
	assert_object(plane).is_not_null()
	assert_vector(plane.size).is_equal(Vector2.ONE)
	assert_int(plane.subdivide_width + 1).is_equal(SinkingMath.SEA_A_NODES.size() - 1)
	assert_int(plane.subdivide_depth + 1).is_equal(SinkingMath.SEA_C_NODES.size() - 1)
	assert_int(SinkingShot.mesh_triangles(plane)).is_equal(11 * 10 * 2)
	assert_vector(sea.custom_aabb.size).is_equal(Vector3(600.0, 40.0, 600.0))
	var shader: Shader = (plane.material as ShaderMaterial).shader
	assert_str(shader.code).contains("cull_disabled")
	assert_str(shader.code).contains("uniform float elapsed")
	assert_object(shot.find_child("Horizon", true, false)).is_null()


# Requirement 20.21
func test_sea_shader_uses_the_elapsed_uniform_and_the_snap() -> void:
	for code: String in [SinkingShot.SEA_SHADER_CODE, SinkingShot.exterior_sea_code()]:
		assert_str(code).contains("elapsed")
		assert_bool(code.contains("TIME")).is_false()
		assert_str(code).contains("ps1_snap_enabled")
		assert_str(code).contains("floor(clip.xy / clip.w * half_res + 0.5)")
	assert_bool(SinkingShot.exterior_sea_code().contains("@")).is_false()
	var shot: SinkingShot = _make_shot()
	var sea: MeshInstance3D = shot.get_node("Water/Sea") as MeshInstance3D
	var mat: ShaderMaterial = sea.mesh.material as ShaderMaterial
	shot.set_time(5.0)
	assert_float(float(mat.get_shader_parameter("elapsed"))).is_equal_approx(5.0, 0.0001)


# Requirements 4.11, 17.2, 20.1: set_time applies the pose (pitch only, no roll), and the camera
# starts 3 to 5 m above the water and 30 to 40 m from the ship (Req 20.15).
func test_set_time_applies_the_pose() -> void:
	var shot: SinkingShot = _make_shot()
	var ship: Node3D = shot.get_node("Ship") as Node3D
	var camera: Camera3D = shot.get_node("Camera3D") as Camera3D
	for t: float in POSE_TIMES:
		shot.set_time(t)
		var pose: Dictionary = SinkingMath.pose(t)
		var expected: Vector3 = pose["camera_position"]
		assert_float(ship.rotation.x).is_equal_approx(0.0, 0.0001)
		assert_bool(pose.has("roll") or pose.has("rock")).is_false()
		assert_float(ship.rotation.z).is_equal_approx(-float(pose["pitch"]), 0.0001)
		assert_float(ship.position.y).is_equal_approx(float(pose["ship_y"]), 0.0001)
		assert_vector(camera.transform.origin).is_equal_approx(expected, Vector3.ONE * 0.0001)
	for t: float in [9.0, 12.0]:
		shot.set_time(t)
		var want: Transform3D = SinkingMath.ship_transform(t)
		assert_vector(ship.transform.origin).is_equal_approx(want.origin, Vector3.ONE * 0.0001)
		assert_vector(ship.transform.basis.x).is_equal_approx(want.basis.x, Vector3.ONE * 0.0001)
		assert_vector(ship.transform.basis.y).is_equal_approx(want.basis.y, Vector3.ONE * 0.0001)
	shot.set_time(0.0)
	var cam_pos: Vector3 = camera.transform.origin
	assert_float(cam_pos.y - SinkingMath.SURFACE_Y).is_between(3.0, 5.0)
	assert_float(cam_pos.distance_to(ship.position)).is_between(30.0, 40.0)


# Requirements 3.10, 20.24: one Moon, no point lights; the sea colour differs from the sky.
func test_shot_has_its_own_camera_light_and_environment() -> void:
	var shot: SinkingShot = _make_shot()
	assert_int(shot.find_children("*", "Camera3D", true, false).size()).is_equal(1)
	assert_int(shot.find_children("*", "Light3D", true, false).size()).is_equal(1)
	assert_int(shot.find_children("*", "DirectionalLight3D", true, false).size()).is_equal(1)
	assert_int(shot.find_children("*", "OmniLight3D", true, false).size()).is_equal(0)
	assert_int(shot.find_children("*", "SpotLight3D", true, false).size()).is_equal(0)
	var envs: Array[Node] = shot.find_children("*", "WorldEnvironment", true, false)
	assert_int(envs.size()).is_equal(1)
	var env: Environment = (envs[0] as WorldEnvironment).environment
	assert_object(env).is_not_null()
	# The sea is dark in the troughs and lighter on the crests; both differ from the sky.
	var trough: Color = SinkingMath.SEA_TROUGH_COLOR
	var crest: Color = SinkingMath.SEA_CREST_COLOR
	assert_float(_luma(crest)).is_greater(_luma(trough))
	assert_float(absf(_luma(trough) - _luma(env.background_color))).is_greater_equal(0.1)
	assert_float(absf(_luma(crest) - _luma(env.background_color))).is_greater_equal(0.1)


# Requirements 3.5, 20.20: the drowned city stays complete.
func test_drowned_city_is_complete() -> void:
	var shot: SinkingShot = _make_shot()
	var city: Node = shot.get_node("City")
	assert_int(_count_of(city, "CylinderMesh")).is_equal(5)
	assert_int(_count_of(city, "BoxMesh")).is_equal(8)
	assert_int(_mesh_nodes(city).size()).is_equal(13)
	assert_int(_multi_nodes(city).size()).is_equal(0)
	assert_int(int(shot.triangle_counts()["city"])).is_equal(196)
	for node: MeshInstance3D in _mesh_nodes(city):
		var column: CylinderMesh = node.mesh as CylinderMesh
		if column != null:
			assert_int(column.radial_segments).is_equal(5)
			assert_int(column.rings).is_equal(0)


# Requirement 20.22: four decks, and a window strip on every deck.
func test_ship_has_four_decks_and_windows_on_every_deck() -> void:
	var shot: SinkingShot = _make_shot()
	var decks: Node = shot.get_node("Ship/Decks")
	assert_int(SinkingMath.DECK_COUNT).is_between(3, 4)
	assert_int(_count_of(decks, "BoxMesh")).is_equal(SinkingMath.DECK_COUNT)
	assert_int(_multi_nodes(shot.get_node("Ship/Windows")).size()).is_equal(SinkingMath.DECK_COUNT)
	for d: int in range(SinkingMath.DECK_COUNT):
		var deck: MeshInstance3D = decks.get_node("Deck%d" % d) as MeshInstance3D
		var multi: MultiMesh = _multi_of(shot, "Ship/Windows/Windows%d" % d)
		assert_int(multi.instance_count).is_equal(SinkingShot.WINDOWS_PER_SIDE)
		assert_int(multi.instance_count).is_equal(5)
		assert_object(multi.mesh).is_instanceof(QuadMesh)
		for k: int in range(multi.instance_count):
			assert_float(multi.get_instance_transform(k).origin.z).is_greater(0.0)
			var y: float = multi.get_instance_transform(k).origin.y
			assert_float(absf(y - deck.position.y)).is_less_equal(SinkingShot.DECK_HEIGHT * 0.5)


# Requirement 20.22: long narrow hull (ratio about 7), orange lifeboat row, funnel, mast.
func test_ship_is_long_and_narrow_with_funnel_mast_and_lifeboats() -> void:
	var shot: SinkingShot = _make_shot()
	var hull: BoxMesh = (shot.get_node("Ship/Hull/HullBox") as MeshInstance3D).mesh as BoxMesh
	var bow: PrismMesh = (shot.get_node("Ship/Hull/Bow") as MeshInstance3D).mesh as PrismMesh
	var ratio: float = (hull.size.x + bow.size.y) / hull.size.z
	assert_float(ratio).is_between(6.5, 7.5)
	var boats: MultiMesh = _multi_of(shot, "Ship/Lifeboats/LifeboatBoxes")
	assert_int(boats.instance_count).is_equal(3)
	assert_object(boats.mesh).is_instanceof(BoxMesh)
	var orange: Color = _albedo(boats.mesh)
	assert_bool(orange.r > orange.g and orange.g > orange.b and orange.b < 0.2).is_true()
	var xs: Array[float] = []
	for i: int in range(boats.instance_count):
		var origin: Vector3 = boats.get_instance_transform(i).origin
		assert_float(origin.y).is_equal_approx(boats.get_instance_transform(0).origin.y, 0.001)
		xs.append(origin.x)
	xs.sort()
	for i: int in range(1, xs.size()):
		assert_float(xs[i] - xs[i - 1]).is_greater(2.0)
	_assert_funnel_mast_and_colours(shot, hull)


func _assert_funnel_mast_and_colours(shot: SinkingShot, hull: BoxMesh) -> void:
	var funnel: CylinderMesh = (
		(shot.get_node("Ship/FunnelMast/Funnel") as MeshInstance3D).mesh as CylinderMesh
	)
	assert_float(funnel.bottom_radius * 2.0).is_less(hull.size.z * 0.6)
	assert_int(funnel.rings).is_equal(0)
	var mast: BoxMesh = (shot.get_node("Ship/FunnelMast/Mast") as MeshInstance3D).mesh as BoxMesh
	assert_float(mast.size.y).is_greater(mast.size.x * 5.0)
	assert_int(_count_of(shot.get_node("Ship/FunnelMast"), "CylinderMesh")).is_equal(1)
	for mesh: Mesh in _all_meshes(shot.get_node("Ship")):
		var color: Color = _albedo(mesh)
		assert_float(maxf(color.r, maxf(color.g, color.b))).is_less_equal(0.85)
		assert_bool(color.r > 0.8 and color.g < 0.3 and color.b < 0.3).is_false()
		assert_bool(color.r > 0.8 and color.g > 0.8 and color.b < 0.3).is_false()


# Requirements 17.4, 20.12, 20.13: each deck's windows are lit before its out time, dark after,
# all inside the strike window 7.5 to 8.0 s.
func test_lights_go_out_per_deck() -> void:
	var shot: SinkingShot = _make_shot()
	assert_float(SinkingMath.FLICKER_START_S).is_equal(7.5)
	assert_float(SinkingMath.LIGHTS_OUT_S).is_equal(8.0)
	shot.set_time(SinkingMath.FLICKER_START_S - 0.01)
	for d: int in range(SinkingMath.DECK_COUNT):
		var lit: Color = _albedo(_multi_of(shot, "Ship/Windows/Windows%d" % d).mesh)
		_assert_color(lit, SinkingShot.WINDOW_LIT_COLOR)
	# Just after deck 0 goes out the two highest decks are still on.
	shot.set_time(SinkingMath.deck_out_time(0) + 0.01)
	var low: Color = _albedo(_multi_of(shot, "Ship/Windows/Windows0").mesh)
	_assert_color(low, SinkingShot.WINDOW_OUT_COLOR)
	for d: int in [2, 3]:
		var upper: Color = _albedo(_multi_of(shot, "Ship/Windows/Windows%d" % d).mesh)
		_assert_color(upper, SinkingShot.WINDOW_LIT_COLOR)
	shot.set_time(SinkingMath.LIGHTS_OUT_S)
	for d: int in range(SinkingMath.DECK_COUNT):
		var out: Color = _albedo(_multi_of(shot, "Ship/Windows/Windows%d" % d).mesh)
		_assert_color(out, SinkingShot.WINDOW_OUT_COLOR)


# Requirements 20.23, 25.6: five foam quads, visible from 8.0 s to the dive (16.5 s), growing.
func test_foam_quads_only_during_the_sinking_and_the_dive() -> void:
	var shot: SinkingShot = _make_shot()
	var foam: MultiMesh = _multi_of(shot, "Water/FoamQuads")
	assert_int(foam.instance_count).is_equal(SinkingMath.FOAM_COUNT)
	assert_int(foam.instance_count).is_between(4, 6)
	for t: float in [0.0, 7.5, SinkingMath.SINK_START_S, SinkingMath.FOAM_END_S, 18.0]:
		shot.set_time(t)
		for i: int in range(foam.instance_count):
			assert_float(foam.get_instance_transform(i).basis.get_scale().x).is_less(0.001)
	var mid: float = (SinkingMath.SINK_START_S + SinkingMath.SINK_END_S) * 0.5
	var mid_size: Array[float] = []
	shot.set_time(mid)
	for i: int in range(foam.instance_count):
		mid_size.append(shot.foam_node(i).basis.get_scale().x)
		assert_float(mid_size[i]).is_greater(0.5)
	shot.set_time(SinkingMath.FOAM_END_S - 0.01)
	for i: int in range(foam.instance_count):
		assert_float(shot.foam_node(i).basis.get_scale().x).is_greater(mid_size[i])


# Requirement 20.27, 20.28: 24 bubbles in world space, not children of the camera.
func test_bubbles_in_world_space() -> void:
	var shot: SinkingShot = _make_shot()
	var bubbles: MultiMesh = _multi_of(shot, "Bubbles/BubbleQuads")
	var camera: Camera3D = shot.get_node("Camera3D") as Camera3D
	assert_int(bubbles.instance_count).is_equal(24)
	assert_int(bubbles.instance_count).is_between(20, 30)
	var node: Node = shot.get_node("Bubbles/BubbleQuads")
	for ancestor: Node in [node.get_parent(), node.get_parent().get_parent()]:
		assert_bool(ancestor is Camera3D).is_false()
	assert_object(camera.find_child("Bubbles", true, false)).is_null()
	# From UNDERWATER_S (16.5 s) each of bubbles 0..10 is sampled just after its own emit time,
	# while it is still under water (a bubble that has risen above the
	# surface is hidden by design, Req 20.29).
	for i: int in range(11):
		var sample_s: float = SinkingMath.bubble_emit_time(i) + BUBBLE_SAMPLE_S
		assert_float(sample_s).is_less(PrologueInfo.SINKING_S)
		shot.set_time(sample_s)
		var xform: Transform3D = bubbles.get_instance_transform(i)
		assert_float(xform.basis.get_scale().x).is_between(0.1 - 0.001, 0.3 + 0.001)
		assert_vector(xform.origin).is_equal_approx(
			SinkingMath.bubble_world(i, sample_s), Vector3.ONE * 0.001
		)
	# Bubble 0 rises slowly next to the camera one second apart (bubble 0 is already out).
	var window_s: float = SinkingMath.bubble_emit_time(0) + BUBBLE_MARGIN_S
	shot.set_time(window_s)
	var cam_a: Vector3 = camera.transform.origin
	var first: Transform3D = bubbles.get_instance_transform(0)
	shot.set_time(window_s + 1.0)
	var bubble_move: float = bubbles.get_instance_transform(0).origin.distance_to(first.origin)
	var camera_move: float = camera.transform.origin.distance_to(cam_a)
	assert_float(bubble_move * 3.0).is_less(camera_move)


# Requirement 20.25: four boxes, one per stack, at different yaws and heights, each top at the
# seabed plus low_h plus up_h.
func test_cliffs_are_irregular_one_box_per_stack() -> void:
	var shot: SinkingShot = _make_shot()
	var cliffs: Node = shot.get_node("Cliffs")
	assert_int(_count_of(cliffs, "BoxMesh")).is_equal(4)
	assert_int(_mesh_nodes(cliffs).size()).is_equal(4)
	var yaws: Dictionary = {}
	var heights: Dictionary = {}
	for inst: MeshInstance3D in _mesh_nodes(cliffs):
		yaws[snappedf(inst.rotation.y, 0.001)] = true
		heights[snappedf((inst.mesh as BoxMesh).size.y, 0.001)] = true
	assert_int(yaws.size()).is_greater_equal(3)
	assert_int(heights.size()).is_greater_equal(3)
	for i: int in range(SinkingShot.CLIFF_STACKS.size()):
		var box: MeshInstance3D = cliffs.get_node("CliffLow%d" % i) as MeshInstance3D
		assert_object(cliffs.get_node_or_null("CliffUp%d" % i)).is_null()
		var stack: Dictionary = SinkingShot.CLIFF_STACKS[i]
		var top: float = box.position.y + (box.mesh as BoxMesh).size.y * 0.5
		var want: float = SinkingMath.SEABED_Y + float(stack["low_h"]) + float(stack["up_h"])
		assert_float(top).is_equal_approx(want, 0.001)
		_assert_color(_albedo(box.mesh), SinkingShot.CLIFF_BASE_COLOR)
	# Stars: five quads, night colour, hidden underwater.
	var stars: MultiMesh = _multi_of(shot, "Stars/StarQuads")
	assert_int(stars.instance_count).is_equal(SinkingShot.STAR_COUNT)
	assert_float(SinkingShot.STAR_COLOR.get_luminance()).is_less_equal(0.85)
	assert_float(SinkingShot.STAR_COLOR.r).is_less_equal(0.8501)
	assert_bool((shot.get_node("Stars") as Node3D).visible).is_true()
	shot.set_time(SinkingMath.UNDERWATER_S)
	assert_bool((shot.get_node("Stars") as Node3D).visible).is_false()


# Requirement 20.26: 8 warm quads, two per cliff box on its top edge, no point lights.
func test_village_lights_on_the_rim_without_omni_lights() -> void:
	var shot: SinkingShot = _make_shot()
	var village: MultiMesh = _multi_of(shot, "Village/VillageLights")
	assert_int(village.instance_count).is_equal(8)
	assert_int(village.instance_count).is_equal(SinkingShot.VILLAGE_COUNT)
	assert_object(village.mesh).is_instanceof(QuadMesh)
	var warm: Color = _albedo(village.mesh)
	assert_bool(warm.r > warm.b + 0.2).is_true()
	var index: int = 0
	for i: int in range(SinkingShot.CLIFF_STACKS.size()):
		assert_int(SinkingShot.VILLAGE_PER_STACK[i]).is_equal(2)
		var box: MeshInstance3D = shot.get_node("Cliffs/CliffLow%d" % i) as MeshInstance3D
		var top: float = box.position.y + (box.mesh as BoxMesh).size.y * 0.5
		for j: int in range(SinkingShot.VILLAGE_PER_STACK[i]):
			var y: float = village.get_instance_transform(index).origin.y
			assert_float(absf(y - top)).is_less_equal(1.0)
			index += 1
	assert_int(index).is_equal(village.instance_count)
	assert_int(shot.find_children("*", "OmniLight3D", true, false).size()).is_equal(0)
	assert_int(shot.find_children("*", "SpotLight3D", true, false).size()).is_equal(0)


# Requirement 3.10, 12.2: no animation nodes, no tween, no real-world names in node names.
func test_no_animation_nodes_and_no_tween_in_the_script() -> void:
	var shot: SinkingShot = _make_shot()
	assert_int(shot.find_children("*", "AnimationPlayer", true, false).size()).is_equal(0)
	assert_int(shot.find_children("*", "AnimationTree", true, false).size()).is_equal(0)
	var source: String = FileAccess.get_file_as_string(SHOT_SCRIPT_PATH)
	assert_int(source.length()).is_greater(0)
	for word: String in FORBIDDEN_SCRIPT_WORDS:
		assert_bool(source.contains(word)).is_false()
	for node: Node in shot.find_children("*", "", true, false):
		var lower: String = String(node.name).to_lower()
		for forbidden: String in FORBIDDEN_NODE_NAMES:
			assert_bool(lower.contains(forbidden)).is_false()
		assert_bool(lower == "kea").is_false()
