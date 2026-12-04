# Feature: sunken-ship-day-1, Requirement 12 (clue note presentation), Task 14.10.
# Reads the loaded level: sheet, back sheet, pin, tilt, wall offset, textures and triangle budget.
extends GdUnitTestSuite

const LEVEL_PATH: String = "res://lost_souls/level/day1_level.tscn"
const SURFACE_INC_PATH: String = "res://addons/ps1_resurrect/shaders/ps1_surface.gdshaderinc"
const SHADER_SUFFIX: String = "ps1_surface.gdshader"
const CLUE_POSITION: Vector3 = Vector3(52.0, 1.3, -3.96)
const WALL_PATH: String = "Room_Crew/Wall_z00Mesh"
const WALL_FRONT_Z: float = -4.0
const SHEET_SIZE: Vector2 = Vector2(0.3, 0.4)
const SIZE_TOLERANCE: float = 0.02
const TILT_DEGREES: float = -6.0
const TILT_TOLERANCE: float = 0.01
const TEXTURE_SIZE: Vector2i = Vector2i(64, 80)
const BACK_OFFSET_RANGE: Vector2 = Vector2(0.01, 0.05)
const PIN_MAX_DIMENSION: float = 0.03
const PIN_MAX_CHANNEL: float = 0.2
const TRIANGLE_MAX: int = 84
const TRIANGLE_EXPECTED: int = 72
const EPS: float = 0.0001
const SHEET_TINT: Color = Color(0.64, 0.62, 0.60, 1.0)
const BACK_TINT: Color = Color(0.56, 0.53, 0.50, 1.0)
const PROMPT_READ_TEXT: String = "[E] Read note"


func _level() -> Node3D:
	var packed: PackedScene = load(LEVEL_PATH) as PackedScene
	assert_object(packed).is_not_null()
	var level: Node3D = auto_free(packed.instantiate()) as Node3D
	add_child(level)
	return level


func _clue(level: Node3D) -> MeshInstance3D:
	var clue: MeshInstance3D = level.get_node_or_null("ClueObject") as MeshInstance3D
	assert_object(clue).is_not_null()
	return clue


func _material(sheet: MeshInstance3D) -> ShaderMaterial:
	return sheet.mesh.surface_get_material(0) as ShaderMaterial


func _triangles(node: Node) -> int:
	var total: int = 0
	if node is MeshInstance3D:
		total += ((node as MeshInstance3D).mesh.get_faces().size()) / 3
	for child: Node in node.get_children():
		total += _triangles(child)
	return total


func _check_sheet(sheet: MeshInstance3D) -> void:
	var plane: PlaneMesh = sheet.mesh as PlaneMesh
	assert_object(plane).is_not_null()
	assert_float(plane.size.x).is_equal_approx(SHEET_SIZE.x, SIZE_TOLERANCE)
	assert_float(plane.size.y).is_equal_approx(SHEET_SIZE.y, SIZE_TOLERANCE)
	var material: ShaderMaterial = _material(sheet)
	assert_object(material).is_not_null()
	assert_bool(material.shader.resource_path.ends_with(SHADER_SUFFIX)).is_true()
	assert_bool(material.get_shader_parameter("alpha_cutout") as bool).is_true()
	var texture: ImageTexture = material.get_shader_parameter("albedo_texture") as ImageTexture
	assert_object(texture).is_not_null()
	assert_int(texture.get_width()).is_equal(TEXTURE_SIZE.x)
	assert_int(texture.get_height()).is_equal(TEXTURE_SIZE.y)
	assert_bool(texture.get_image().has_mipmaps()).is_false()


func test_level_file_has_no_box_mesh_clue() -> void:
	var text: String = FileAccess.get_file_as_string(LEVEL_PATH)
	assert_bool(text.is_empty()).is_false()
	assert_bool(text.contains("BoxMesh_clue")).is_false()


func test_clue_object_position_group_and_prompt_unchanged() -> void:
	var clue: MeshInstance3D = _clue(_level())
	assert_vector(clue.position).is_equal_approx(CLUE_POSITION, Vector3(EPS, EPS, EPS))
	assert_bool(clue.is_in_group("clue")).is_true()
	assert_str(Day1Hud.PROMPT_READ_TEXT).is_equal(PROMPT_READ_TEXT)


func test_sheet_is_plane_with_size_shader_and_texture() -> void:
	_check_sheet(_clue(_level()))


func test_surface_shader_samples_albedo_nearest() -> void:
	var text: String = FileAccess.get_file_as_string(SURFACE_INC_PATH)
	var found: bool = false
	for line: String in text.split("\n"):
		if line.contains("sampler2D albedo_texture"):
			found = line.contains("filter_nearest")
	assert_bool(found).is_true()


func test_sheet_tilt_is_minus_six_degrees() -> void:
	var clue: MeshInstance3D = _clue(_level())
	assert_float(clue.rotation_degrees.z).is_equal_approx(TILT_DEGREES, TILT_TOLERANCE)
	assert_float(absf(clue.rotation_degrees.z)).is_between(5.0, 8.0)


func test_sheet_sits_flush_in_front_of_the_wall() -> void:
	var level: Node3D = _level()
	var clue: MeshInstance3D = _clue(level)
	var wall: MeshInstance3D = level.get_node(WALL_PATH) as MeshInstance3D
	var box: BoxMesh = wall.mesh as BoxMesh
	var wall_front: float = wall.global_position.z + box.size.z * 0.5
	assert_float(wall_front).is_equal_approx(WALL_FRONT_Z, EPS)
	var plane: PlaneMesh = clue.mesh as PlaneMesh
	var sheet_z: float = (clue.global_transform * plane.center_offset).z
	var gap: float = sheet_z - WALL_FRONT_Z
	assert_float(gap).is_between(0.0, 0.02)
	var normals: PackedVector3Array = plane.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	assert_float(normals[0].z).is_greater(0.99)


func test_back_sheet_is_offset_in_plane_with_same_rules() -> void:
	var clue: MeshInstance3D = _clue(_level())
	var back: MeshInstance3D = clue.get_node_or_null("SheetBack") as MeshInstance3D
	assert_object(back).is_not_null()
	_check_sheet(back)
	var front_plane: PlaneMesh = clue.mesh as PlaneMesh
	var back_plane: PlaneMesh = back.mesh as PlaneMesh
	assert_vector(back_plane.size).is_equal_approx(front_plane.size, Vector2(EPS, EPS))
	var offset: Vector2 = Vector2(back.position.x, back.position.y)
	assert_float(offset.length()).is_between(BACK_OFFSET_RANGE.x, BACK_OFFSET_RANGE.y)
	var back_z: float = back.position.z + back_plane.center_offset.z
	assert_float(back_z).is_less(front_plane.center_offset.z + EPS)
	var wall_gap: float = (clue.global_transform * Vector3(0.0, 0.0, back_z)).z - WALL_FRONT_Z
	assert_float(wall_gap).is_between(0.0, 0.02)


func test_sheet_albedo_tint_is_warm_and_reduced() -> void:
	var clue: MeshInstance3D = _clue(_level())
	var tint: Color = _material(clue).get_shader_parameter("albedo_color") as Color
	assert_bool(tint.is_equal_approx(SHEET_TINT)).is_true()
	assert_float(tint.b).is_less(tint.r)
	var back: MeshInstance3D = clue.get_node_or_null("SheetBack") as MeshInstance3D
	assert_object(back).is_not_null()
	var back_tint: Color = _material(back).get_shader_parameter("albedo_color") as Color
	assert_bool(back_tint.is_equal_approx(BACK_TINT)).is_true()
	assert_float(back_tint.b).is_less(back_tint.r)
	assert_float(back_tint.r).is_less_equal(tint.r)
	assert_float(back_tint.g).is_less_equal(tint.g)
	assert_float(back_tint.b).is_less_equal(tint.b)
func test_pin_is_small_dark_and_at_top_centre() -> void:
	var clue: MeshInstance3D = _clue(_level())
	var pin: MeshInstance3D = clue.get_node_or_null("Pin") as MeshInstance3D
	assert_object(pin).is_not_null()
	assert_float(absf(pin.position.x)).is_less(0.01)
	assert_float(pin.position.y).is_between(0.1, SHEET_SIZE.y * 0.5)
	var extent: Vector3 = pin.mesh.get_aabb().size
	for dimension: float in [extent.x, extent.y, extent.z]:
		assert_float(dimension).is_less_equal(PIN_MAX_DIMENSION)
	var colour: Color = _material(pin).get_shader_parameter("albedo_color") as Color
	for channel: float in [colour.r, colour.g, colour.b]:
		assert_float(channel).is_less_equal(PIN_MAX_CHANNEL)


func test_note_triangle_budget() -> void:
	var clue: MeshInstance3D = _clue(_level())
	var total: int = _triangles(clue)
	assert_int(total).is_less_equal(TRIANGLE_MAX)
	assert_int(total).is_equal(TRIANGLE_EXPECTED)
