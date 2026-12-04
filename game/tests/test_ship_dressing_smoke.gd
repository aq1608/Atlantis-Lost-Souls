# Feature: ship-dressing, headless smoke tests for the material assignment (Task 6.1).
# Corridor meshes carry the Ship_Material, room meshes keep the addon shader, no mesh is shared.
extends "res://tests/stalker_smoke_base.gd"

const LEVEL_PATH := "res://lost_souls/level/day1_level.tscn"
const SHIP_SHADER_SUFFIX := "ps1_ship_surface.gdshader"
const ADDON_SHADER_SUFFIX := "/ps1_surface.gdshader"
const CORRIDORS: Array[String] = ["Seg_Corridor_A", "Seg_Corridor_B", "Seg_Corridor_C"]
const ROOMS: Array[String] = [
	"Room_Atrium", "Room_Crew", "ExitChamber", "SideRoom_Cabin", "SideRoom_Galley", "SideRoom_Hold"
]
const CORRIDOR_MESH_COUNT := 24
const ROOM_MESH_COUNT := 46
const WALL_TINT := Color(0.6, 0.6, 0.6, 1.0)
const FLOOR_TINT := Color(0.5, 0.5, 0.55, 1.0)
const CREW_WALL_SIZE := Vector3(10.4, 3.0, 0.2)
const CREW_WALL_PATH := "Room_Crew/Wall_z00Mesh"
const CORRIDOR_C_WALL_PATH := "Seg_Corridor_C/Wall_z00Mesh"
const POSITION_EPSILON := 0.001
const TEXTURE_DIR := "res://lost_souls/textures/"
const SHIP_TEXTURES: Array[String] = [
	"ship_wall_upper.png",
	"ship_wall_lower_navy.png",
	"ship_deck_tread.png",
	"ship_ceiling.png",
	"ship_pipe.png",
	"ship_rust_trim.png",
]
const SIGN_TEXTURES: Array[String] = ["ship_sign_exit.png"]
const REMOVED_SIGN_FILES: Array[String] = [
	"ship_sign_crew.png",
	"ship_sign_crew.png.import",
	"ship_sign_deck.png",
	"ship_sign_deck.png.import",
]
const MAX_TEXTURE_SIZE := 256
const SIGN_SIZE := Vector2i(32, 12)
const MAX_SIGN_COLOURS := 3
const SHIP_SHADER_PATH := "res://lost_souls/level/ps1_ship_surface.gdshader"
const ADDON_INC_PATH := "res://addons/ps1_resurrect/shaders/ps1_surface.gdshaderinc"
const SHIP_TEXTURE_PARAMS: Dictionary = {
	"upper_tex": "ship_wall_upper.png",
	"lower_tex": "ship_wall_lower_navy.png",
	"deck_tex": "ship_deck_tread.png",
	"ceil_tex": "ship_ceiling.png",
}
## Requirement 3.3 expressions that must appear in both shader files, verbatim.
const SHARED_EXPRESSIONS: Array[String] = [
	"clip.xy = floor(clip.xy / clip.w * half_res + 0.5) / half_res * clip.w;",
	"* clip.w, clip.w);",
	"ps1_affine_enabled ? affine_uv.xy / affine_uv.z :",
	"float range = max(ps1_fog_far - ps1_fog_near, 0.0001);",
	"clamp((-view_pos.z - ps1_fog_near) / range, 0.0, 1.0)",
]
## Requirement 3.4: the seven global uniforms.
const GLOBAL_UNIFORMS: Array[String] = [
	"global uniform bool ps1_snap_enabled;",
	"global uniform vec2 ps1_snap_resolution;",
	"global uniform bool ps1_affine_enabled;",
	"global uniform bool ps1_fog_enabled;",
	"global uniform vec4 ps1_fog_color : source_color;",
	"global uniform float ps1_fog_near;",
	"global uniform float ps1_fog_far;",
]
const LIGHT_COUNT := 11
const FOG_NEAR := 2.0
const FOG_FAR := 15.0
## Mood_Record, level at commit 17d42ba: "name|x,y,z|r,g,b|energy|range|attenuation".
## All lights have shadow_enabled = false. DoorLamp is checked in world space (ExitDoor at x 82).
const LIGHT_TABLE: Array[String] = [
	"Omni_CorridorA|7.5,2.5,0|0.74,0.82,0.95|0.9|9.0|1.5",
	"Omni_AtriumW|18,2.5,0|0.74,0.82,0.95|0.85|8.0|1.5",
	"Omni_AtriumE|24,2.5,0|0.74,0.82,0.95|0.85|8.0|1.5",
	"Omni_CorridorB1|32,2.5,0|0.72,0.80,0.92|0.9|9.0|1.5",
	"Omni_CorridorB2|42,2.5,0|0.72,0.80,0.92|0.9|9.0|1.5",
	"Omni_Crew|52,2.5,0|0.78,0.82,0.90|1.0|9.0|1.5",
	"Omni_CorridorC1|63,2.5,0|0.72,0.80,0.92|0.9|9.0|1.5",
	"Omni_CorridorC2|77,2.5,0|0.72,0.80,0.92|0.9|9.0|1.5",
	"Omni_Exit|86,2.5,0|0.80,0.80,0.88|0.9|8.0|1.5",
	"Omni_ClueLamp|52,2.3,-3.3|1,0.82,0.55|0.6|3.0|1.5",
	"DoorLamp|81.4,2.6,0|1,0.1,0.05|1.0|5.0|1.5",
]
const ENV_BACKGROUND_MODE := 3
const ENV_BACKGROUND := Color(0.02, 0.025, 0.035, 1.0)
const ENV_AMBIENT_SOURCE := 2
const ENV_AMBIENT := Color(0.32, 0.37, 0.45, 1.0)
const ENV_AMBIENT_ENERGY := 0.2
const GREY_FLOOR_PATH := "Room_Crew/FloorMesh"
const GREY_FLOOR_UV := Vector2(5, 5)
const GREY_WALL_UV := Vector2(5, 1.5)
const GREY_TEXTURE_PATH := "res://lost_souls/level/gray_box_albedo.png"
const DOCUMENTED_MEANS: Dictionary = {
	"ship_wall_upper.png": 0.33,
	"ship_wall_lower_navy.png": 0.22,
	"ship_deck_tread.png": 0.30,
	"ship_ceiling.png": 0.26,
}
const MEAN_TOLERANCE := 0.1
const GREY_DOCUMENTED_MEAN := 0.33
const MEAN_MAX_ABOVE_GREY := 0.02
## Requirement 4.6 weights per metre of corridor length.
const WEIGHT_FLOOR := 2.4
const WEIGHT_CEILING := 2.4
const WEIGHT_WALL_LOWER := 2.0
const WEIGHT_WALL_UPPER := 4.0

## Recorded layout: "parent/node|x,y,z|size x,y,z". Every mesh transform is a pure translation.
const MESH_TABLE: Array[String] = [
	"Seg_Corridor_A/FloorMesh|7.5,-0.1,0.0|15.4,0.2,2.8",
	"Seg_Corridor_A/CeilingMesh|7.5,3.1,0.0|15.4,0.2,2.8",
	"Seg_Corridor_A/Wall_z00Mesh|7.5,1.5,-1.3|15.4,3.0,0.2",
	"Seg_Corridor_A/Wall_z10Mesh|7.5,1.5,1.3|15.4,3.0,0.2",
	"Seg_Corridor_A/Wall_x00Mesh|-0.1,1.5,0.0|0.2,3.0,2.4",
	"Seg_Corridor_A/Wall_x10Mesh|15.1,1.5,-1.1|0.2,3.0,0.2",
	"Seg_Corridor_A/Wall_x11Mesh|15.1,1.5,1.1|0.2,3.0,0.2",
	"Room_Atrium/FloorMesh|21.0,-0.1,0.0|12.4,0.2,10.4",
	"Room_Atrium/CeilingMesh|21.0,3.1,0.0|12.4,0.2,10.4",
	"Room_Atrium/Wall_z00Mesh|21.0,1.5,-5.1|12.4,3.0,0.2",
	"Room_Atrium/Wall_z10Mesh|17.5,1.5,5.1|5.4,3.0,0.2",
	"Room_Atrium/Wall_z11Mesh|24.5,1.5,5.1|5.4,3.0,0.2",
	"Room_Atrium/Wall_x00Mesh|14.9,1.5,-3.0|0.2,3.0,4.0",
	"Room_Atrium/Wall_x01Mesh|14.9,1.5,3.0|0.2,3.0,4.0",
	"Room_Atrium/Wall_x10Mesh|27.1,1.5,-3.0|0.2,3.0,4.0",
	"Room_Atrium/Wall_x11Mesh|27.1,1.5,3.0|0.2,3.0,4.0",
	"Seg_Corridor_B/FloorMesh|37.0,-0.1,0.0|20.4,0.2,2.8",
	"Seg_Corridor_B/CeilingMesh|37.0,3.1,0.0|20.4,0.2,2.8",
	"Seg_Corridor_B/Wall_z00Mesh|37.0,1.5,-1.3|20.4,3.0,0.2",
	"Seg_Corridor_B/Wall_z10Mesh|37.0,1.5,1.3|20.4,3.0,0.2",
	"Seg_Corridor_B/Wall_x00Mesh|26.9,1.5,-1.1|0.2,3.0,0.2",
	"Seg_Corridor_B/Wall_x01Mesh|26.9,1.5,1.1|0.2,3.0,0.2",
	"Seg_Corridor_B/Wall_x10Mesh|47.1,1.5,-1.1|0.2,3.0,0.2",
	"Seg_Corridor_B/Wall_x11Mesh|47.1,1.5,1.1|0.2,3.0,0.2",
	"Room_Crew/FloorMesh|52.0,-0.1,0.0|10.4,0.2,8.4",
	"Room_Crew/CeilingMesh|52.0,3.1,0.0|10.4,0.2,8.4",
	"Room_Crew/Wall_z00Mesh|52.0,1.5,-4.1|10.4,3.0,0.2",
	"Room_Crew/Wall_z10Mesh|49.0,1.5,4.1|4.4,3.0,0.2",
	"Room_Crew/Wall_z11Mesh|55.0,1.5,4.1|4.4,3.0,0.2",
	"Room_Crew/Wall_x00Mesh|46.9,1.5,-2.5|0.2,3.0,3.0",
	"Room_Crew/Wall_x01Mesh|46.9,1.5,2.5|0.2,3.0,3.0",
	"Room_Crew/Wall_x10Mesh|57.1,1.5,-2.5|0.2,3.0,3.0",
	"Room_Crew/Wall_x11Mesh|57.1,1.5,2.5|0.2,3.0,3.0",
	"Seg_Corridor_C/FloorMesh|69.5,-0.1,0.0|25.4,0.2,2.8",
	"Seg_Corridor_C/CeilingMesh|69.5,3.1,0.0|25.4,0.2,2.8",
	"Seg_Corridor_C/Wall_z00Mesh|62.0,1.5,-1.3|10.4,3.0,0.2",
	"Seg_Corridor_C/Wall_z01Mesh|75.5,1.5,-1.3|13.4,3.0,0.2",
	"Seg_Corridor_C/Wall_z10Mesh|69.5,1.5,1.3|25.4,3.0,0.2",
	"Seg_Corridor_C/Wall_x00Mesh|56.9,1.5,-1.1|0.2,3.0,0.2",
	"Seg_Corridor_C/Wall_x01Mesh|56.9,1.5,1.1|0.2,3.0,0.2",
	"Seg_Corridor_C/Wall_x10Mesh|82.1,1.5,-1.1|0.2,3.0,0.2",
	"Seg_Corridor_C/Wall_x11Mesh|82.1,1.5,1.1|0.2,3.0,0.2",
	"ExitChamber/FloorMesh|86.0,-0.1,0.0|8.4,0.2,6.4",
	"ExitChamber/CeilingMesh|86.0,3.1,0.0|8.4,0.2,6.4",
	"ExitChamber/Wall_z00Mesh|86.0,1.5,-3.1|8.4,3.0,0.2",
	"ExitChamber/Wall_z10Mesh|86.0,1.5,3.1|8.4,3.0,0.2",
	"ExitChamber/Wall_x00Mesh|81.9,1.5,-2.0|0.2,3.0,2.0",
	"ExitChamber/Wall_x01Mesh|81.9,1.5,2.0|0.2,3.0,2.0",
	"ExitChamber/Wall_x10Mesh|90.1,1.5,0.0|0.2,3.0,6.0",
	"SideRoom_Cabin/FloorMesh|21.0,-0.1,8.0|6.4,0.2,6.4",
	"SideRoom_Cabin/CeilingMesh|21.0,3.1,8.0|6.4,0.2,6.4",
	"SideRoom_Cabin/Wall_z00Mesh|19.0,1.5,4.9|2.4,3.0,0.2",
	"SideRoom_Cabin/Wall_z01Mesh|23.0,1.5,4.9|2.4,3.0,0.2",
	"SideRoom_Cabin/Wall_z10Mesh|21.0,1.5,11.1|6.4,3.0,0.2",
	"SideRoom_Cabin/Wall_x00Mesh|17.9,1.5,8.0|0.2,3.0,6.0",
	"SideRoom_Cabin/Wall_x10Mesh|24.1,1.5,8.0|0.2,3.0,6.0",
	"SideRoom_Galley/FloorMesh|52.0,-0.1,7.0|6.4,0.2,6.4",
	"SideRoom_Galley/CeilingMesh|52.0,3.1,7.0|6.4,0.2,6.4",
	"SideRoom_Galley/Wall_z00Mesh|50.0,1.5,3.9|2.4,3.0,0.2",
	"SideRoom_Galley/Wall_z01Mesh|54.0,1.5,3.9|2.4,3.0,0.2",
	"SideRoom_Galley/Wall_z10Mesh|52.0,1.5,10.1|6.4,3.0,0.2",
	"SideRoom_Galley/Wall_x00Mesh|48.9,1.5,7.0|0.2,3.0,6.0",
	"SideRoom_Galley/Wall_x10Mesh|55.1,1.5,7.0|0.2,3.0,6.0",
	"SideRoom_Hold/FloorMesh|68.0,-0.1,-4.1|8.4,0.2,6.2",
	"SideRoom_Hold/CeilingMesh|68.0,3.1,-4.1|8.4,0.2,6.2",
	"SideRoom_Hold/Wall_z00Mesh|68.0,1.5,-7.1|8.4,3.0,0.2",
	"SideRoom_Hold/Wall_z10Mesh|65.5,1.5,-1.1|3.4,3.0,0.2",
	"SideRoom_Hold/Wall_z11Mesh|70.5,1.5,-1.1|3.4,3.0,0.2",
	"SideRoom_Hold/Wall_x00Mesh|63.9,1.5,-4.1|0.2,3.0,5.8",
	"SideRoom_Hold/Wall_x10Mesh|72.1,1.5,-4.1|0.2,3.0,5.8",
]


func _load_level() -> Node3D:
	var packed: PackedScene = load(LEVEL_PATH) as PackedScene
	assert_object(packed).is_not_null()
	var level: Node3D = auto_free(packed.instantiate()) as Node3D
	add_child(level)
	return level


## Every MeshInstance3D below root, in tree order.
func _walk(root: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	var mesh_node: MeshInstance3D = root as MeshInstance3D
	if mesh_node != null:
		result.append(mesh_node)
	for child: Node in root.get_children():
		result.append_array(_walk(child))
	return result


func _meshes_of(level: Node, body_names: Array[String]) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for body_name: String in body_names:
		var body: Node = level.get_node(body_name)
		assert_object(body).is_not_null()
		result.append_array(_walk(body))
	return result


## material_override if set, else surface 0 of the mesh.
func _effective_material(mesh_node: MeshInstance3D) -> Material:
	if mesh_node.material_override != null:
		return mesh_node.material_override
	return mesh_node.mesh.surface_get_material(0)


func _shader_path(material: Material) -> String:
	var shader_material: ShaderMaterial = material as ShaderMaterial
	if shader_material == null or shader_material.shader == null:
		return ""
	return shader_material.shader.resource_path


func _mesh_set(meshes: Array[MeshInstance3D]) -> Dictionary:
	var result: Dictionary = {}
	for mesh_node: MeshInstance3D in meshes:
		result[mesh_node.mesh.get_instance_id()] = true
	return result


# ==================================================================================================
# Group 1: material assignment
# ==================================================================================================


# Feature: ship-dressing, Requirement 2.4 and 2.5: 24 corridor meshes carry the Ship_Material
func test_corridor_meshes_use_ship_material() -> void:
	var level: Node3D = _load_level()
	var meshes: Array[MeshInstance3D] = _meshes_of(level, CORRIDORS)
	assert_int(meshes.size()).is_equal(CORRIDOR_MESH_COUNT)
	for mesh_node: MeshInstance3D in meshes:
		var path: String = _shader_path(_effective_material(mesh_node))
		(
			assert_bool(path.ends_with(SHIP_SHADER_SUFFIX))
			. override_failure_message("%s uses shader '%s'" % [mesh_node.name, path])
			. is_true()
		)


# Feature: ship-dressing, Requirement 2.6: the 46 room meshes keep the addon shader and their tint
func test_room_meshes_keep_addon_material() -> void:
	var level: Node3D = _load_level()
	var meshes: Array[MeshInstance3D] = _meshes_of(level, ROOMS)
	assert_int(meshes.size()).is_equal(ROOM_MESH_COUNT)
	for mesh_node: MeshInstance3D in meshes:
		var material: Material = _effective_material(mesh_node)
		var path: String = _shader_path(material)
		assert_bool(path.ends_with(ADDON_SHADER_SUFFIX)).is_true()
		assert_bool(path.ends_with(SHIP_SHADER_SUFFIX)).is_false()
		var expected: Color = WALL_TINT
		if String(mesh_node.name) in ["FloorMesh", "CeilingMesh"]:
			expected = FLOOR_TINT
		var shader_material: ShaderMaterial = material as ShaderMaterial
		var tint: Color = shader_material.get_shader_parameter("albedo_color") as Color
		(
			assert_bool(tint.is_equal_approx(expected))
			. override_failure_message("%s tint %s" % [mesh_node.name, tint])
			. is_true()
		)


# ==================================================================================================
# Group 2: no shared mesh, nothing else moved
# ==================================================================================================


# Feature: ship-dressing, Requirement 2.7: no mesh resource is used by both a corridor and a room
func test_corridor_and_room_mesh_sets_are_disjoint() -> void:
	var level: Node3D = _load_level()
	var corridor_set: Dictionary = _mesh_set(_meshes_of(level, CORRIDORS))
	var room_set: Dictionary = _mesh_set(_meshes_of(level, ROOMS))
	assert_bool(corridor_set.is_empty()).is_false()
	assert_bool(room_set.is_empty()).is_false()
	for mesh_id: Variant in corridor_set:
		assert_bool(room_set.has(mesh_id)).is_false()


# Feature: ship-dressing, Requirement 2.6: Room_Crew keeps BoxMesh_11, Corridor C has its own copy
func test_crew_wall_keeps_box_mesh_11() -> void:
	var level: Node3D = _load_level()
	var eps: Vector3 = Vector3.ONE * POSITION_EPSILON
	var crew: MeshInstance3D = level.get_node(CREW_WALL_PATH) as MeshInstance3D
	var crew_mesh: BoxMesh = crew.mesh as BoxMesh
	assert_object(crew_mesh).is_not_null()
	assert_bool(crew_mesh.resource_path.ends_with("::BoxMesh_11")).is_true()
	assert_vector(crew_mesh.size).is_equal_approx(CREW_WALL_SIZE, eps)
	var own: MeshInstance3D = level.get_node(CORRIDOR_C_WALL_PATH) as MeshInstance3D
	var own_mesh: BoxMesh = own.mesh as BoxMesh
	assert_bool(own_mesh != crew_mesh).is_true()
	assert_bool(own_mesh.resource_path.ends_with("::BoxMesh_corridor_c_wall_west")).is_true()
	assert_vector(own_mesh.size).is_equal_approx(CREW_WALL_SIZE, eps)


# Feature: ship-dressing, Requirement 2.8: node names, parents, transforms and sizes are unchanged
func test_mesh_table_is_unchanged() -> void:
	var level: Node3D = _load_level()
	var all_names: Array[String] = CORRIDORS.duplicate()
	all_names.append_array(ROOMS)
	var meshes: Array[MeshInstance3D] = _meshes_of(level, all_names)
	assert_int(meshes.size()).is_equal(MESH_TABLE.size())
	var by_path: Dictionary = {}
	for mesh_node: MeshInstance3D in meshes:
		by_path[str(level.get_path_to(mesh_node))] = mesh_node
	for row: String in MESH_TABLE:
		_assert_row(by_path, row)


func _assert_row(by_path: Dictionary, row: String) -> void:
	var parts: PackedStringArray = row.split("|")
	var eps: Vector3 = Vector3.ONE * POSITION_EPSILON
	assert_bool(by_path.has(parts[0])).override_failure_message("missing " + parts[0]).is_true()
	if not by_path.has(parts[0]):
		return
	var mesh_node: MeshInstance3D = by_path[parts[0]] as MeshInstance3D
	var origin: PackedFloat64Array = parts[1].split_floats(",")
	var size: PackedFloat64Array = parts[2].split_floats(",")
	var want_origin: Vector3 = Vector3(origin[0], origin[1], origin[2])
	var want_size: Vector3 = Vector3(size[0], size[1], size[2])
	assert_bool(mesh_node.transform.basis.is_equal_approx(Basis.IDENTITY)).is_true()
	assert_vector(mesh_node.transform.origin).override_failure_message(parts[0]).is_equal_approx(
		want_origin, eps
	)
	var box: BoxMesh = mesh_node.mesh as BoxMesh
	assert_object(box).override_failure_message(parts[0] + " is not a BoxMesh").is_not_null()
	assert_vector(box.size).override_failure_message(parts[0]).is_equal_approx(want_size, eps)


# ==================================================================================================
# Groups 3 and 4: textures, import settings, sign colour count (Task 6.2)
# ==================================================================================================


func _all_texture_files() -> Array[String]:
	var result: Array[String] = SHIP_TEXTURES.duplicate()
	result.append_array(SIGN_TEXTURES)
	return result


func _load_image(file_name: String) -> Image:
	var path: String = ProjectSettings.globalize_path(TEXTURE_DIR + file_name)
	var image: Image = Image.load_from_file(path)
	assert_object(image).override_failure_message("cannot read " + path).is_not_null()
	return image


# Feature: ship-dressing, Requirement 1.1, 1.2, 1.5: textures load and stay within 256 x 256
func test_textures_load_within_size_limit() -> void:
	for file_name: String in _all_texture_files():
		var texture: Texture2D = load(TEXTURE_DIR + file_name) as Texture2D
		assert_object(texture).override_failure_message("cannot load " + file_name).is_not_null()
		if texture == null:
			continue
		assert_bool(texture.get_width() <= MAX_TEXTURE_SIZE).is_true()
		assert_bool(texture.get_height() <= MAX_TEXTURE_SIZE).is_true()


# Feature: ship-dressing, Requirement 1.3 and 1.4: no mipmaps, lossless compression
func test_import_settings_have_no_mipmaps_and_lossless() -> void:
	for file_name: String in _all_texture_files():
		var text: String = FileAccess.get_file_as_string(TEXTURE_DIR + file_name + ".import")
		assert_bool(text.is_empty()).override_failure_message("no .import: " + file_name).is_false()
		(
			assert_bool(text.contains("mipmaps/generate=false"))
			. override_failure_message(file_name + " generates mipmaps")
			. is_true()
		)
		(
			assert_bool(text.contains("compress/mode=0"))
			. override_failure_message(file_name + " is compressed")
			. is_true()
		)


# Feature: ship-dressing, Requirement 1.2, 1.5 and 11.2: the EXIT sign is exactly 32 x 12 and has
# at most 3 distinct RGB values (the 32 x 12 check shares this test to stay at 20 public methods)
func test_sign_textures_have_few_colours() -> void:
	for file_name: String in SIGN_TEXTURES:
		var texture: Texture2D = load(TEXTURE_DIR + file_name) as Texture2D
		assert_object(texture).is_not_null()
		assert_int(texture.get_width()).is_equal(SIGN_SIZE.x)
		assert_int(texture.get_height()).is_equal(SIGN_SIZE.y)
		var image: Image = _load_image(file_name)
		var colours: Dictionary = {}
		for y: int in image.get_height():
			for x: int in image.get_width():
				var pixel: Color = image.get_pixel(x, y)
				colours[pixel.to_html(false)] = true
		(
			assert_bool(colours.size() <= MAX_SIGN_COLOURS)
			. override_failure_message("%s has %d colours" % [file_name, colours.size()])
			. is_true()
		)


# Feature: ship-dressing, Requirement 1.9: the CREW and DECK C sign files are deleted
func test_removed_sign_files_are_gone() -> void:
	for file_name: String in REMOVED_SIGN_FILES:
		(
			assert_bool(FileAccess.file_exists(TEXTURE_DIR + file_name))
			. override_failure_message("still exists: " + file_name)
			. is_false()
		)


# ==================================================================================================
# Groups 5 and 6: shader parameters and shader text (Task 6.3)
# ==================================================================================================


func _ship_material(level: Node) -> ShaderMaterial:
	var floor_mesh: MeshInstance3D = level.get_node("Seg_Corridor_A/FloorMesh") as MeshInstance3D
	var material: ShaderMaterial = _effective_material(floor_mesh) as ShaderMaterial
	assert_object(material).is_not_null()
	return material


func _grey_tint(level: Node, node_path: String) -> Color:
	var mesh_node: MeshInstance3D = level.get_node(node_path) as MeshInstance3D
	var material: ShaderMaterial = _effective_material(mesh_node) as ShaderMaterial
	return material.get_shader_parameter("albedo_color") as Color


# Feature: ship-dressing, Requirement 2.2 and 2.3: shader path, band, scale and the four textures
func test_ship_material_parameters() -> void:
	var level: Node3D = _load_level()
	var material: ShaderMaterial = _ship_material(level)
	assert_str(material.shader.resource_path).is_equal(SHIP_SHADER_PATH)
	assert_float(material.get_shader_parameter("band_top") as float).is_equal(1.0)
	assert_float(material.get_shader_parameter("uv_scale") as float).is_equal(1.0)
	for param: String in SHIP_TEXTURE_PARAMS:
		var texture: Texture2D = material.get_shader_parameter(param) as Texture2D
		assert_object(texture).override_failure_message("no " + param).is_not_null()
		if texture == null:
			continue
		var expected: String = TEXTURE_DIR + String(SHIP_TEXTURE_PARAMS[param])
		assert_str(texture.resource_path).is_equal(expected)


# Feature: ship-dressing, Requirement 2.3 and 4.4: tints equal the Grey_Materials tints
func test_ship_tints_equal_grey_tints() -> void:
	var level: Node3D = _load_level()
	var material: ShaderMaterial = _ship_material(level)
	var wall_tint: Color = material.get_shader_parameter("wall_tint") as Color
	var floor_tint: Color = material.get_shader_parameter("floor_tint") as Color
	assert_bool(wall_tint.is_equal_approx(WALL_TINT)).is_true()
	assert_bool(floor_tint.is_equal_approx(FLOOR_TINT)).is_true()
	assert_bool(wall_tint.is_equal_approx(_grey_tint(level, CREW_WALL_PATH))).is_true()
	var grey_floor: Color = _grey_tint(level, "Room_Crew/FloorMesh")
	assert_bool(floor_tint.is_equal_approx(grey_floor)).is_true()


func _shader_texts() -> Dictionary:
	var ship: String = FileAccess.get_file_as_string(SHIP_SHADER_PATH)
	var inc: String = FileAccess.get_file_as_string(ADDON_INC_PATH)
	assert_bool(ship.is_empty()).override_failure_message("cannot read ship shader").is_false()
	assert_bool(inc.is_empty()).override_failure_message("cannot read addon include").is_false()
	return {"ship.gdshader": ship, "ps1_surface.gdshaderinc": inc}


# Feature: ship-dressing, Requirement 3.3: same snap, affine and depth-cue expressions as the addon
func test_shader_text_has_addon_expressions() -> void:
	var texts: Dictionary = _shader_texts()
	for file_name: String in texts:
		var text: String = texts[file_name] as String
		for expression: String in SHARED_EXPRESSIONS:
			(
				assert_bool(text.contains(expression))
				. override_failure_message("%s lacks: %s" % [file_name, expression])
				. is_true()
			)


# Feature: ship-dressing, Requirement 3.4: the same seven global uniforms in both files
func test_shader_text_has_same_global_uniforms() -> void:
	var texts: Dictionary = _shader_texts()
	for file_name: String in texts:
		var text: String = texts[file_name] as String
		for declaration: String in GLOBAL_UNIFORMS:
			(
				assert_bool(text.contains(declaration))
				. override_failure_message("%s lacks: %s" % [file_name, declaration])
				. is_true()
			)


# Feature: ship-dressing, Requirement 3.6 and 3.7: nearest samplers, vertex lighting, no engine fog
func test_ship_shader_render_modes_and_samplers() -> void:
	var text: String = FileAccess.get_file_as_string(SHIP_SHADER_PATH)
	assert_bool(text.contains("vertex_lighting")).is_true()
	assert_bool(text.contains("fog_disabled")).is_true()
	var sampler_lines: int = 0
	for line: String in text.split("\n"):
		if line.begins_with("uniform sampler2D"):
			sampler_lines += 1
			assert_bool(line.contains("filter_nearest")).override_failure_message(line).is_true()
	assert_int(sampler_lines).is_equal(SHIP_TEXTURE_PARAMS.size())


# ==================================================================================================
# Groups 7 and 8: mood record and brightness (Task 6.4)
# ==================================================================================================


func _all_lights(root: Node) -> Array[Light3D]:
	var result: Array[Light3D] = []
	var light: Light3D = root as Light3D
	if light != null:
		result.append(light)
	for child: Node in root.get_children():
		result.append_array(_all_lights(child))
	return result


func _parse_vec3(text: String) -> Vector3:
	var parts: PackedFloat64Array = text.split_floats(",")
	return Vector3(parts[0], parts[1], parts[2])


# Feature: ship-dressing, Requirement 4.1 and 4.2: exactly the 11 Existing_Lights, each equal to
# the Mood_Record
func test_existing_lights_equal_mood_record() -> void:
	var level: Node3D = _load_level()
	var lights: Array[Light3D] = _all_lights(level)
	assert_int(lights.size()).is_equal(LIGHT_COUNT)
	for light: Light3D in lights:
		assert_bool(light is OmniLight3D).override_failure_message(str(light.name)).is_true()
	for row: String in LIGHT_TABLE:
		_assert_light_row(level, row)


func _assert_light_row(level: Node, row: String) -> void:
	var parts: PackedStringArray = row.split("|")
	var light: OmniLight3D = level.find_child(parts[0], true, false) as OmniLight3D
	assert_object(light).override_failure_message("missing " + parts[0]).is_not_null()
	if light == null:
		return
	var eps: Vector3 = Vector3.ONE * POSITION_EPSILON
	var rgb: Vector3 = _parse_vec3(parts[2])
	var want_colour: Color = Color(rgb.x, rgb.y, rgb.z, 1.0)
	assert_vector(light.global_position).override_failure_message(parts[0]).is_equal_approx(
		_parse_vec3(parts[1]), eps
	)
	(
		assert_bool(light.light_color.is_equal_approx(want_colour))
		. override_failure_message(parts[0] + " colour " + str(light.light_color))
		. is_true()
	)
	assert_float(light.light_energy).override_failure_message(parts[0]).is_equal_approx(
		parts[3].to_float(), POSITION_EPSILON
	)
	assert_float(light.omni_range).override_failure_message(parts[0]).is_equal_approx(
		parts[4].to_float(), POSITION_EPSILON
	)
	assert_float(light.omni_attenuation).override_failure_message(parts[0]).is_equal_approx(
		parts[5].to_float(), POSITION_EPSILON
	)
	assert_bool(light.shadow_enabled).override_failure_message(parts[0] + " shadow").is_false()


# Feature: ship-dressing, Requirement 4.3: Environment_route equals the Mood_Record
func test_environment_equals_mood_record() -> void:
	var level: Node3D = _load_level()
	var found: Node = level.find_child("WorldEnvironment", true, false)
	var world: WorldEnvironment = found as WorldEnvironment
	assert_object(world).is_not_null()
	var env: Environment = world.environment
	assert_object(env).is_not_null()
	assert_int(env.background_mode).is_equal(ENV_BACKGROUND_MODE)
	assert_bool(env.background_color.is_equal_approx(ENV_BACKGROUND)).is_true()
	assert_int(env.ambient_light_source).is_equal(ENV_AMBIENT_SOURCE)
	assert_bool(env.ambient_light_color.is_equal_approx(ENV_AMBIENT)).is_true()
	assert_float(env.ambient_light_energy).is_equal_approx(ENV_AMBIENT_ENERGY, POSITION_EPSILON)


# Feature: ship-dressing, Requirement 4.4: the Grey_Materials parameters are unchanged
func test_grey_materials_equal_mood_record() -> void:
	var level: Node3D = _load_level()
	_assert_grey(level, GREY_FLOOR_PATH, FLOOR_TINT, GREY_FLOOR_UV)
	_assert_grey(level, CREW_WALL_PATH, WALL_TINT, GREY_WALL_UV)


func _assert_grey(level: Node, node_path: String, tint: Color, uv_scale: Vector2) -> void:
	var mesh_node: MeshInstance3D = level.get_node(node_path) as MeshInstance3D
	var material: ShaderMaterial = _effective_material(mesh_node) as ShaderMaterial
	var actual_tint: Color = material.get_shader_parameter("albedo_color") as Color
	(
		assert_bool(actual_tint.is_equal_approx(tint))
		. override_failure_message(node_path + " tint")
		. is_true()
	)
	var actual_uv: Vector2 = material.get_shader_parameter("uv_scale") as Vector2
	(
		assert_bool(actual_uv.is_equal_approx(uv_scale))
		. override_failure_message(node_path + " uv")
		. is_true()
	)
	var offset: Vector2 = material.get_shader_parameter("uv_offset") as Vector2
	assert_bool(offset.is_equal_approx(Vector2.ZERO)).is_true()
	assert_bool(material.get_shader_parameter("use_vertex_color") as bool).is_false()
	assert_bool(material.get_shader_parameter("alpha_cutout") as bool).is_false()
	var texture: Texture2D = material.get_shader_parameter("albedo_texture") as Texture2D
	assert_str(texture.resource_path).is_equal(GREY_TEXTURE_PATH)


# Feature: ship-dressing, Requirement 4.9: the PS1 depth fog range stays 2.0 to 15.0
func test_project_fog_range_is_unchanged() -> void:
	var near_setting: Dictionary = ProjectSettings.get_setting("shader_globals/ps1_fog_near")
	var far_setting: Dictionary = ProjectSettings.get_setting("shader_globals/ps1_fog_far")
	var near: float = near_setting["value"] as float
	var far: float = far_setting["value"] as float
	assert_float(near).is_equal(FOG_NEAR)
	assert_float(far).is_equal(FOG_FAR)


## Mean over all pixels of the average of the linear red, green and blue values.
func _mean_linear_albedo(image: Image) -> float:
	var total: float = 0.0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var pixel: Color = image.get_pixel(x, y).srgb_to_linear()
			total += (pixel.r + pixel.g + pixel.b) / 3.0
	return total / float(image.get_width() * image.get_height())


func _mean_of(file_name: String) -> float:
	return _mean_linear_albedo(_load_image(file_name))


func _grey_box_mean() -> float:
	var image: Image = Image.load_from_file(ProjectSettings.globalize_path(GREY_TEXTURE_PATH))
	assert_object(image).is_not_null()
	return _mean_linear_albedo(image)


# Feature: ship-dressing, Requirement 4.5: each texture mean is within 0.1 of its documented mean
func test_ship_texture_means_match_documentation() -> void:
	assert_bool(absf(_grey_box_mean() - GREY_DOCUMENTED_MEAN) <= MEAN_TOLERANCE).is_true()
	for file_name: String in DOCUMENTED_MEANS:
		var mean: float = _mean_of(file_name)
		var want: float = DOCUMENTED_MEANS[file_name] as float
		(
			assert_bool(absf(mean - want) <= MEAN_TOLERANCE)
			. override_failure_message("%s mean %.4f, documented %.2f" % [file_name, mean, want])
			. is_true()
		)


# Feature: ship-dressing, Requirement 4.6: weighted ship mean is within 0.1 of the grey box and
# at most 0.02 above it
func test_weighted_ship_mean_is_not_brighter_than_grey_box() -> void:
	var grey_mean: float = _grey_box_mean()
	var weighted: float = WEIGHT_FLOOR * _mean_of("ship_deck_tread.png")
	weighted += WEIGHT_CEILING * _mean_of("ship_ceiling.png")
	weighted += WEIGHT_WALL_LOWER * _mean_of("ship_wall_lower_navy.png")
	weighted += WEIGHT_WALL_UPPER * _mean_of("ship_wall_upper.png")
	var total_weight: float = WEIGHT_FLOOR + WEIGHT_CEILING + WEIGHT_WALL_LOWER + WEIGHT_WALL_UPPER
	var ship_mean: float = weighted / total_weight
	var message: String = "ship mean %.4f, grey box %.4f" % [ship_mean, grey_mean]
	(
		assert_bool(absf(ship_mean - grey_mean) <= MEAN_TOLERANCE)
		. override_failure_message(message)
		. is_true()
	)
	(
		assert_bool(ship_mean - grey_mean <= MEAN_MAX_ABOVE_GREY)
		. override_failure_message(message)
		. is_true()
	)
