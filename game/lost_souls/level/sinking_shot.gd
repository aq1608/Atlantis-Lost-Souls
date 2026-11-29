class_name SinkingShot
extends Node3D
## The sinking shot: primitive meshes, ps1_surface materials, one pure pose. Built in _ready().
## No lights are used for the lit windows: a bright warm albedo reads as lit under the PS1 shader.

const SURFACE_SHADER: Shader = preload("res://addons/ps1_resurrect/shaders/ps1_surface.gdshader")
const BUBBLE_COUNT: int = 12
const WINDOW_COUNT: int = 12
## Five cliff boxes (60 triangles): the six of the design table did not fit the 480 cap, because a
## 6-segment cylinder with rings = 1 and both caps measures 36 triangles, not 24.
const CLIFF_COUNT: int = 5
const CLIFF_RADIUS_M: float = 50.0
const GROUND_SIZE_M: float = 240.0

const HULL_COLOR: Color = Color(0.55, 0.15, 0.12)
const DECK_COLOR: Color = Color(0.85, 0.86, 0.9)
const FUNNEL_COLOR: Color = Color(0.9, 0.7, 0.2)
const WINDOW_COLOR: Color = Color(1.0, 0.85, 0.45)
const CLIFF_COLOR: Color = Color(0.08, 0.09, 0.12)
const STONE_COLOR: Color = Color(0.45, 0.47, 0.5)
const SEABED_COLOR: Color = Color(0.2, 0.22, 0.2)
const SEA_COLOR: Color = Color(0.05, 0.12, 0.25)
const BUBBLE_COLOR: Color = Color(0.7, 0.85, 1.0)

## Column placement on the seabed (x, z). Heights are set in _build_city().
const COLUMNS: Array[Vector2] = [
	Vector2(-10.0, 7.0),
	Vector2(-4.0, 9.0),
	Vector2(5.0, 8.0),
	Vector2(11.0, 6.0),
	Vector2(-8.0, -8.0),
]

var _materials: Dictionary = {}
var _bubble_multimesh: MultiMesh

@onready var _camera: Camera3D = $Camera3D
@onready var _ship: Node3D = $Ship
@onready var _cliffs: Node3D = $Cliffs
@onready var _ground: Node3D = $Ground
@onready var _city: Node3D = $City
@onready var _bubbles: Node3D = $Bubbles


func _ready() -> void:
	_build_ship()
	_build_cliffs()
	_build_ground()
	_build_city()
	_build_bubbles()
	set_time(0.0)


## Apply SinkingMath.pose(t): ship roll and height, camera transform, bubble transforms.
func set_time(t: float) -> void:
	var p: Dictionary = SinkingMath.pose(t)
	_ship.rotation.x = p["roll"]
	_ship.position.y = p["ship_y"]
	var from: Vector3 = p["camera_position"]
	var to: Vector3 = p["camera_target"]
	_camera.transform = Transform3D(Basis.looking_at(to - from, Vector3.UP), from)
	_place_bubbles(t)


## Triangles per group: {"ship": n, "cliffs": n, "ground": n, "city": n, "bubbles": n}.
func triangle_counts() -> Dictionary:
	return {
		"ship": count_triangles(_ship),
		"cliffs": count_triangles(_cliffs),
		"ground": count_triangles(_ground),
		"city": count_triangles(_city),
		"bubbles": count_triangles(_bubbles),
	}


func triangle_total() -> int:
	var total: int = 0
	var counts: Dictionary = triangle_counts()
	for key: String in counts:
		total += int(counts[key])
	return total


## Pure, headless: PrimitiveMesh arrays only (no rendering server). Reads the real arrays.
static func mesh_triangles(mesh: Mesh) -> int:
	if mesh == null:
		return 0
	if mesh is PrimitiveMesh:
		return _arrays_triangles((mesh as PrimitiveMesh).get_mesh_arrays())
	var total: int = 0
	for surface: int in range(mesh.get_surface_count()):
		total += _arrays_triangles(mesh.surface_get_arrays(surface))
	return total


## Sum over MeshInstance3D (mesh triangles) and MultiMeshInstance3D (mesh triangles x instances).
static func count_triangles(root: Node) -> int:
	var total: int = 0
	var mesh_node: MeshInstance3D = root as MeshInstance3D
	if mesh_node != null:
		total += mesh_triangles(mesh_node.mesh)
	var multi_node: MultiMeshInstance3D = root as MultiMeshInstance3D
	if multi_node != null and multi_node.multimesh != null:
		var multi: MultiMesh = multi_node.multimesh
		total += mesh_triangles(multi.mesh) * multi.instance_count
	for child: Node in root.get_children():
		total += count_triangles(child)
	return total


static func _arrays_triangles(arrays: Array) -> int:
	var indices: Variant = arrays[Mesh.ARRAY_INDEX]
	if indices is PackedInt32Array and (indices as PackedInt32Array).size() > 0:
		return (indices as PackedInt32Array).size() / 3
	var vertices: Variant = arrays[Mesh.ARRAY_VERTEX]
	if vertices is PackedVector3Array:
		return (vertices as PackedVector3Array).size() / 3
	return 0


func _material(color: Color) -> ShaderMaterial:
	if _materials.has(color):
		return _materials[color]
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SURFACE_SHADER
	mat.set_shader_parameter("albedo_color", color)
	_materials[color] = mat
	return mat


func _add_mesh(
	parent: Node3D, label: String, mesh: PrimitiveMesh, color: Color, xform: Transform3D
) -> MeshInstance3D:
	mesh.material = _material(color)
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.name = label
	inst.mesh = mesh
	inst.transform = xform
	parent.add_child(inst)
	return inst


func _add_box(
	parent: Node3D, label: String, size: Vector3, color: Color, xform: Transform3D
) -> MeshInstance3D:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	return _add_mesh(parent, label, box, color, xform)


func _add_column(label: String, height: float, xform: Transform3D) -> void:
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.6
	cyl.bottom_radius = 0.8
	cyl.height = height
	cyl.radial_segments = 6
	cyl.rings = 1
	_add_mesh(_city, label, cyl, STONE_COLOR, xform)


func _build_ship() -> void:
	_add_box(
		_ship,
		"Hull",
		Vector3(24.0, 4.0, 6.0),
		HULL_COLOR,
		Transform3D(Basis.IDENTITY, Vector3(-3.0, 0.0, 0.0))
	)
	var bow: PrismMesh = PrismMesh.new()
	bow.size = Vector3(4.0, 6.0, 6.0)
	var bow_basis: Basis = Basis(Vector3.BACK, -PI * 0.5)
	_add_mesh(_ship, "Bow", bow, HULL_COLOR, Transform3D(bow_basis, Vector3(12.0, 0.0, 0.0)))
	for i: int in range(3):
		var size: Vector3 = Vector3(18.0 - 5.0 * i, 1.8, 5.2 - 0.6 * i)
		var pos: Vector3 = Vector3(-4.0, 2.9 + 1.8 * i, 0.0)
		_add_box(_ship, "Deck%d" % i, size, DECK_COLOR, Transform3D(Basis.IDENTITY, pos))
	_add_funnel()
	_build_windows()


func _add_funnel() -> void:
	var funnel: CylinderMesh = CylinderMesh.new()
	funnel.top_radius = 1.2
	funnel.bottom_radius = 1.4
	funnel.height = 3.6
	funnel.radial_segments = 6
	funnel.rings = 1
	var pos: Vector3 = Vector3(-4.0, 9.2, 0.0)
	_add_mesh(_ship, "Funnel", funnel, FUNNEL_COLOR, Transform3D(Basis.IDENTITY, pos))


func _build_windows() -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.material = _material(WINDOW_COLOR)
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = quad
	multi.instance_count = WINDOW_COUNT
	for i: int in range(WINDOW_COUNT):
		var pos: Vector3 = Vector3(-14.0 + 2.0 * i, 0.5, 3.03)
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.name = "Windows"
	inst.multimesh = multi
	_ship.add_child(inst)


func _build_cliffs() -> void:
	for i: int in range(CLIFF_COUNT):
		var angle: float = deg_to_rad(5.0 + 72.0 * i)
		var height: float = 34.0 + 4.0 * float(i % 3)
		var pos: Vector3 = Vector3(
			sin(angle) * CLIFF_RADIUS_M,
			SinkingMath.SEABED_Y + height * 0.5,
			cos(angle) * CLIFF_RADIUS_M
		)
		var xform: Transform3D = Transform3D(Basis(Vector3.UP, angle), pos)
		_add_box(_cliffs, "Cliff%d" % i, Vector3(36.0, height, 14.0), CLIFF_COLOR, xform)


func _build_ground() -> void:
	var sea: PlaneMesh = PlaneMesh.new()
	sea.size = Vector2(GROUND_SIZE_M, GROUND_SIZE_M)
	var sea_pos: Vector3 = Vector3(0.0, SinkingMath.SURFACE_Y, 0.0)
	_add_mesh(_ground, "Sea", sea, SEA_COLOR, Transform3D(Basis.IDENTITY, sea_pos))
	var bed: PlaneMesh = PlaneMesh.new()
	bed.size = Vector2(GROUND_SIZE_M, GROUND_SIZE_M)
	var bed_pos: Vector3 = Vector3(0.0, SinkingMath.SEABED_Y, 0.0)
	_add_mesh(_ground, "Seabed", bed, SEABED_COLOR, Transform3D(Basis.IDENTITY, bed_pos))


func _build_city() -> void:
	_city.position = SinkingMath.CITY_CENTRE
	for i: int in range(COLUMNS.size()):
		var spec: Vector2 = COLUMNS[i]
		var height: float = 2.5 + 0.5 * float(i)
		var tilt: Basis = Basis(Vector3.BACK, deg_to_rad(6.0 * float(i % 3)))
		var pos: Vector3 = Vector3(spec.x, height * 0.5, spec.y)
		_add_column("Column%d" % i, height, Transform3D(tilt, pos))
	_build_steps(Vector3(-12.0, 0.0, 11.0), 0)
	_build_steps(Vector3(8.0, 0.0, -9.0), 2)
	_build_fallen_blocks()


## One flight of two steps: a low wide step and a narrower one on top of it.
func _build_steps(origin: Vector3, first_index: int) -> void:
	var low: Vector3 = origin + Vector3(0.0, 0.3, 0.0)
	var high: Vector3 = origin + Vector3(0.5, 0.9, 0.0)
	_add_box(
		_city,
		"Block%d" % first_index,
		Vector3(3.0, 0.6, 2.0),
		STONE_COLOR,
		Transform3D(Basis.IDENTITY, low)
	)
	_add_box(
		_city,
		"Block%d" % (first_index + 1),
		Vector3(2.0, 0.6, 2.0),
		STONE_COLOR,
		Transform3D(Basis.IDENTITY, high)
	)


func _build_fallen_blocks() -> void:
	var spots: Array[Vector3] = [
		Vector3(0.0, 0.5, 8.5),
		Vector3(-6.0, 0.5, -6.0),
		Vector3(4.0, 0.5, -11.0),
		Vector3(13.0, 0.5, 9.0)
	]
	for i: int in range(spots.size()):
		var turn: Basis = Basis(Vector3.UP, deg_to_rad(35.0 * float(i + 1)))
		_add_box(
			_city,
			"Block%d" % (4 + i),
			Vector3(2.0, 1.0, 1.0),
			STONE_COLOR,
			Transform3D(turn, spots[i])
		)


func _build_bubbles() -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.material = _material(BUBBLE_COLOR)
	_bubble_multimesh = MultiMesh.new()
	_bubble_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_bubble_multimesh.mesh = quad
	_bubble_multimesh.instance_count = BUBBLE_COUNT
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.name = "BubbleQuads"
	inst.multimesh = _bubble_multimesh
	_bubbles.add_child(inst)


func _place_bubbles(t: float) -> void:
	if _bubble_multimesh == null:
		return
	var cam: Transform3D = _camera.transform
	var size: float = maxf(SinkingMath.bubble_scale(t), 0.0001) * 0.3
	var facing: Basis = cam.basis.scaled(Vector3.ONE * size)
	for i: int in range(BUBBLE_COUNT):
		var offset: Vector3 = Vector3(
			sin(float(i) * 2.3) * 2.5, SinkingMath.bubble_height(i, t) * 0.5, -4.0
		)
		_bubble_multimesh.set_instance_transform(i, Transform3D(facing, cam * offset))
