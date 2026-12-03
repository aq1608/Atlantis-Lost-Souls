class_name DeckShot
extends Node3D
## The opening deck shot (Requirements 16.1 to 16.3, 16.5, 16.10 to 16.12, 18.2): a first-person
## view along a rainy deck. Primitive meshes with the ps1_surface shader, one inline sea shader,
## one pure motion (DeckMath). Built in _ready(); set_time(t) only moves things. No player, no HUD
## and no input.

const SURFACE_SHADER: Shader = preload("res://addons/ps1_resurrect/shaders/ps1_surface.gdshader")
const MAX_TRIANGLES: int = SinkingMath.MAX_TRIANGLES
const CAMERA_FAR_M: float = 200.0
const SEA_SIZE: Vector2 = Vector2(80.0, 70.0)
const SEA_CENTRE_Z_M: float = -38.0
const SEA_SUBDIVIDE: int = 5
const SHEET_Y_M: float = 0.01
const SHEET_STEP_Y_M: float = 0.004
const SPRAY_SIZE_M: float = 1.2
const MIN_SCALE: float = 0.001
const WALL_Z_M: float = 3.0
const POST_COUNT: int = 7

const DECK_COLOR: Color = Color(0.30, 0.31, 0.34)
const WET_DECK_COLOR: Color = Color(0.12, 0.14, 0.18)
const SEA_COLOR: Color = Color(0.30, 0.42, 0.56)
const SEA_CREST_COLOR: Color = Color(0.46, 0.60, 0.74)
const SEA_FOG_MIX: float = 0.2
const RAIL_COLOR: Color = Color(0.55, 0.57, 0.60)
const WALL_COLOR: Color = Color(0.16, 0.20, 0.30)
const WINDOW_COLOR: Color = Color(0.84, 0.60, 0.30)
const LAMP_COLOR: Color = Color(0.80, 0.74, 0.50)
const BOLLARD_COLOR: Color = Color(0.10, 0.12, 0.20)
const BENCH_COLOR: Color = Color(0.40, 0.28, 0.16)
const RING_COLOR: Color = Color(0.62, 0.30, 0.10)
const CRATE_COLOR: Color = Color(0.34, 0.30, 0.22)
const SPRAY_COLOR: Color = Color(0.80, 0.84, 0.88)
const HORIZON_COLOR: Color = Color(0.62, 0.68, 0.74)
const BACK_FACE_DIM: float = 0.25

var _rain: RainLayer
var _materials: Dictionary = {}
var _sea_shader: Shader
var _sea_material: ShaderMaterial
var _horizon_material: ShaderMaterial
var _sheets: Array[MeshInstance3D] = []
var _sheet_materials: Array[ShaderMaterial] = []
var _spray: Array[MeshInstance3D] = []
var _foam: Array[MeshInstance3D] = []
var _spray_facing: Basis
var _groups: Dictionary = {}

@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	_camera.fov = SinkingMath.CAMERA_FOV_DEG
	_camera.far = CAMERA_FAR_M
	_spray_facing = _facing_camera()
	_build_deck()
	_build_rail()
	_build_wall()
	_build_props()
	_build_sheets()
	_build_spray()
	_build_foam()
	_build_sea()
	_build_rain()
	set_time(0.0)


func camera() -> Camera3D:
	return _camera


func rain_layer() -> RainLayer:
	return _rain


func sheet_node(i: int) -> MeshInstance3D:
	return _sheets[i]


func spray_node(i: int) -> MeshInstance3D:
	return _spray[i]


## Apply DeckMath at t: camera sway, sea, sheets, spray and rain. Builds nothing.
func set_time(t: float) -> void:
	_apply_camera(t)
	_sea_material.set_shader_parameter("elapsed", t)
	_sea_material.set_shader_parameter("wave_amp", DeckMath.wave_amplitude(t))
	var lift: float = DeckMath.wave_norm(t)
	_sea_material.set_shader_parameter("albedo_color", SEA_COLOR.lerp(SEA_CREST_COLOR, lift))
	_horizon_material.set_shader_parameter("elapsed", t)
	_place_sheets(t)
	_place_spray(t)
	_place_foam(t)
	_rain.set_elapsed(t)
	_rain.set_strength(DeckMath.rain_strength(t))


func foam_node(i: int) -> MeshInstance3D:
	return _foam[i]


## Triangles per group, the eight groups of the deck table.
func triangle_counts() -> Dictionary:
	var counts: Dictionary = {}
	for key: String in _groups:
		counts[key] = SinkingShot.count_triangles(_groups[key] as Node)
	return counts


func triangle_total() -> int:
	var total: int = 0
	var counts: Dictionary = triangle_counts()
	for key: String in counts:
		total += int(counts[key])
	return total


func _apply_camera(t: float) -> void:
	var pose: Dictionary = DeckMath.camera_pose(t)
	var from: Vector3 = pose["position"]
	var to: Vector3 = pose["target"]
	var roll: float = pose["roll"]
	var pitch: float = pose["pitch"]
	var basis: Basis = Basis.looking_at(to - from, Vector3.UP)
	basis = basis * Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, pitch)
	_camera.transform = Transform3D(basis, from)


func _place_sheets(t: float) -> void:
	var flat: Basis = Basis(Vector3.RIGHT, -PI * 0.5)
	for i: int in range(DeckMath.SHEET_COUNT):
		var extent: float = DeckMath.sheet_extent(i, t)
		var size: Vector3 = Vector3(DeckMath.SHEET_LENGTH_M[i], maxf(extent, MIN_SCALE), 1.0)
		var y: float = SHEET_Y_M + SHEET_STEP_Y_M * float(i) + DeckMath.sheet_depth(t)
		var pos: Vector3 = Vector3(0.0, y, DeckMath.RAIL_Z_M + extent * 0.5)
		_sheets[i].transform = Transform3D(flat * Basis.from_scale(size), pos)
		var tint: Color = WET_DECK_COLOR.lerp(SEA_COLOR, DeckMath.sheet_tint(t))
		_sheet_materials[i].set_shader_parameter("albedo_color", tint)


func _place_foam(t: float) -> void:
	for i: int in range(DeckMath.FOAM_COUNT):
		var s: float = maxf(DeckMath.foam_scale(i, t), MIN_SCALE)
		var basis: Basis = _spray_facing * Basis.from_scale(Vector3(s, s, s))
		_foam[i].transform = Transform3D(basis, DeckMath.foam_position(i, t))


func _place_spray(t: float) -> void:
	for i: int in range(DeckMath.SPRAY_COUNT):
		var s: float = maxf(DeckMath.spray_scale(i, t) * SPRAY_SIZE_M, MIN_SCALE)
		var basis: Basis = _spray_facing * Basis.from_scale(Vector3(s, s, s))
		_spray[i].transform = Transform3D(basis, DeckMath.spray_position(i, t))


## Quads face the camera yaw: +Z of the quad points back at the eye, y stays up.
func _facing_camera() -> Basis:
	var away: Vector3 = DeckMath.spray_position(0, 0.0) - DeckMath.CAMERA_BASE
	away.y = 0.0
	return Basis.looking_at(away, Vector3.UP)


func _material(color: Color) -> ShaderMaterial:
	if _materials.has(color):
		return _materials[color]
	var mat: ShaderMaterial = _new_material(color)
	_materials[color] = mat
	return mat


func _new_material(color: Color) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SURFACE_SHADER
	mat.set_shader_parameter("albedo_color", color)
	return mat


func _group(label: String) -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = label
	add_child(node)
	_groups[label.to_lower()] = node
	return node


func _add_mesh(
	parent: Node3D, label: String, mesh: PrimitiveMesh, mat: ShaderMaterial, xform: Transform3D
) -> MeshInstance3D:
	mesh.material = mat
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.name = label
	inst.mesh = mesh
	inst.transform = xform
	parent.add_child(inst)
	return inst


func _add_box(
	parent: Node3D, label: String, size: Vector3, color: Color, pos: Vector3
) -> MeshInstance3D:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	return _add_mesh(parent, label, box, _material(color), Transform3D(Basis.IDENTITY, pos))


func _add_quad(
	parent: Node3D, label: String, size: Vector2, mat: ShaderMaterial, xform: Transform3D
) -> MeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = size
	return _add_mesh(parent, label, quad, mat, xform)


func _build_deck() -> void:
	var deck: PlaneMesh = PlaneMesh.new()
	deck.size = Vector2(DeckMath.DECK_LENGTH_M, DeckMath.DECK_WIDTH_M)
	deck.subdivide_width = 5
	deck.subdivide_depth = 1
	_add_mesh(_group("Deck"), "DeckPlane", deck, _material(DECK_COLOR), Transform3D.IDENTITY)


func _build_rail() -> void:
	var rail: Node3D = _group("Rail")
	var z: float = DeckMath.RAIL_Z_M
	var half: float = DeckMath.DECK_LENGTH_M
	var bar: Vector3 = Vector3(half, 0.08, 0.08)
	_add_box(rail, "TopBar", bar, RAIL_COLOR, Vector3(0.0, DeckMath.RAIL_HEIGHT_M, z))
	_add_box(rail, "MidBar", bar, RAIL_COLOR, Vector3(0.0, DeckMath.RAIL_HEIGHT_M * 0.5, z))
	var post: Vector3 = Vector3(0.08, DeckMath.RAIL_HEIGHT_M, 0.08)
	for k: int in range(POST_COUNT):
		var x: float = -half * 0.5 + half * float(k) / float(POST_COUNT - 1)
		_add_box(rail, "Post%d" % k, post, RAIL_COLOR, Vector3(x, DeckMath.RAIL_HEIGHT_M * 0.5, z))


## The superstructure wall on the inboard side: one wall quad, three windows and two lamps.
func _build_wall() -> void:
	var wall: Node3D = _group("Wall")
	var face: Basis = Basis(Vector3.UP, PI)
	var wall_pos: Vector3 = Vector3(0.0, 1.5, WALL_Z_M)
	_add_quad(
		wall, "WallQuad", Vector2(24.0, 3.0), _material(WALL_COLOR), Transform3D(face, wall_pos)
	)
	for k: int in range(3):
		var pos: Vector3 = Vector3(-6.0 + 6.0 * float(k), 1.7, WALL_Z_M - 0.02)
		_add_quad(
			wall, "Window%d" % k, Vector2(1.6, 0.9), _material(WINDOW_COLOR), Transform3D(face, pos)
		)
	for k: int in range(2):
		var pos: Vector3 = Vector3(-3.0 + 6.0 * float(k), 2.6, WALL_Z_M - 0.02)
		_add_quad(
			wall, "Lamp%d" % k, Vector2(0.4, 0.4), _material(LAMP_COLOR), Transform3D(face, pos)
		)


func _build_props() -> void:
	var props: Node3D = _group("Props")
	var bollard: CylinderMesh = CylinderMesh.new()
	bollard.top_radius = 0.18
	bollard.bottom_radius = 0.24
	bollard.height = 0.7
	bollard.radial_segments = 6
	bollard.rings = 1
	var bollard_xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(3.0, 0.35, -2.2))
	_add_mesh(props, "Bollard", bollard, _material(BOLLARD_COLOR), bollard_xf)
	_add_box(props, "BenchA", Vector3(1.6, 0.4, 0.5), BENCH_COLOR, Vector3(-4.0, 0.2, 2.5))
	_add_box(props, "BenchB", Vector3(1.6, 0.4, 0.5), BENCH_COLOR, Vector3(-1.0, 0.2, 2.5))
	_add_box(props, "Crate", Vector3(0.8, 0.8, 0.8), CRATE_COLOR, Vector3(6.0, 0.4, 2.2))
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.25
	ring.outer_radius = 0.45
	ring.rings = 6
	ring.ring_segments = 4
	var ring_basis: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	var ring_xf: Transform3D = Transform3D(ring_basis, Vector3(0.0, 1.3, WALL_Z_M - 0.25))
	_add_mesh(props, "LifeRing", ring, _material(RING_COLOR), ring_xf)


func _build_sheets() -> void:
	var sheets: Node3D = _group("Sheets")
	for i: int in range(DeckMath.SHEET_COUNT):
		var mat: ShaderMaterial = _new_material(WET_DECK_COLOR)
		_sheet_materials.append(mat)
		_sheets.append(_add_quad(sheets, "Sheet%d" % i, Vector2.ONE, mat, Transform3D.IDENTITY))


func _build_foam() -> void:
	var foam: Node3D = _group("Foam")
	for i: int in range(DeckMath.FOAM_COUNT):
		var xf: Transform3D = Transform3D.IDENTITY
		_foam.append(_add_quad(foam, "Foam%d" % i, Vector2.ONE, _material(SPRAY_COLOR), xf))


func _build_spray() -> void:
	var spray: Node3D = _group("Spray")
	for i: int in range(DeckMath.SPRAY_COUNT):
		var xf: Transform3D = Transform3D.IDENTITY
		_spray.append(_add_quad(spray, "Spray%d" % i, Vector2.ONE, _material(SPRAY_COLOR), xf))


## The sea plane and one horizon quad at its far edge. The plane's centre offset keeps local x and
## z equal to world x and z, so the shader wave matches DeckMath.wave_height.
func _build_sea() -> void:
	var sea: Node3D = _group("Sea")
	sea.position.y = -DeckMath.SEA_BELOW_DECK_M
	_sea_shader = Shader.new()
	_sea_shader.code = SinkingShot.SEA_SHADER_CODE
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = SEA_SIZE
	plane.subdivide_width = SEA_SUBDIVIDE
	plane.subdivide_depth = SEA_SUBDIVIDE
	plane.center_offset = Vector3(0.0, 0.0, SEA_CENTRE_Z_M)
	_sea_material = _new_sea_material(SEA_FOG_MIX, DeckMath.WAVE_AMP_START_M, SEA_COLOR)
	_add_mesh(sea, "Sea", plane, _sea_material, Transform3D.IDENTITY)
	_horizon_material = _new_sea_material(0.0, 0.0, HORIZON_COLOR)
	var far_z: float = SEA_CENTRE_Z_M - SEA_SIZE.y * 0.5
	var horizon_xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, far_z))
	_add_quad(sea, "Horizon", Vector2(SEA_SIZE.x, 2.0), _horizon_material, horizon_xf)


func _new_sea_material(fog_mix: float, amp: float, color: Color) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _sea_shader
	mat.set_shader_parameter("fog_mix", fog_mix)
	mat.set_shader_parameter("wave_amp", amp)
	mat.set_shader_parameter("albedo_color", color)
	mat.set_shader_parameter("back_face_dim", BACK_FACE_DIM)
	return mat


func _build_rain() -> void:
	_rain = RainLayer.new()
	_rain.name = "RainLayer"
	add_child(_rain)
