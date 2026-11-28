# Feature: ship-dressing, smoke tests for the optional Seam_Fix (Task 8.2, Requirements 10.1,
# 10.2, 11.16). This file lives apart from the other suites so that reverting the seam commit
# removes it together with the five subdivide_width values.
extends "res://tests/stalker_smoke_base.gd"

const LEVEL_PATH := "res://lost_souls/level/day1_level.tscn"
const ROOMS: Array[String] = [
	"Room_Atrium", "Room_Crew", "ExitChamber", "SideRoom_Cabin", "SideRoom_Galley", "SideRoom_Hold"
]
const ROOM_MESH_COUNT := 46
const SIZE_EPSILON := 0.001
## Long_Wall_Meshes: "node path|subdivide_width|size x|size y|size z|subdivide_height|depth".
## The width is ceil(size.x * 2) (Requirement 10.1). Size, height and depth are the original ones.
const LONG_WALL_TABLE: Array[String] = [
	"Seg_Corridor_A/Wall_z00Mesh|31|15.4|3.0|0.2|6|1",
	"Seg_Corridor_A/Wall_z10Mesh|31|15.4|3.0|0.2|6|1",
	"Seg_Corridor_B/Wall_z00Mesh|41|20.4|3.0|0.2|6|1",
	"Seg_Corridor_B/Wall_z10Mesh|41|20.4|3.0|0.2|6|1",
	"Seg_Corridor_C/Wall_z00Mesh|21|10.4|3.0|0.2|6|1",
	"Seg_Corridor_C/Wall_z01Mesh|27|13.4|3.0|0.2|6|1",
	"Seg_Corridor_C/Wall_z10Mesh|51|25.4|3.0|0.2|6|1",
]
## Every Room_Mesh keeps its original width, which the level was generated as
## max(1, floor(size.x)) (12.4 m is 12, a 0.2 m wall is 1). The seam fix must not change it.


func test_long_walls_have_seam_fix_widths() -> void:
	var level: Node3D = _load_level()
	for row: String in LONG_WALL_TABLE:
		var parts: PackedStringArray = row.split("|")
		var mesh: BoxMesh = _box_at(level, parts[0])
		assert_object(mesh).is_not_null()
		if mesh == null:
			continue
		assert_int(mesh.subdivide_width).is_equal(int(parts[1]))


func test_long_walls_keep_size_height_and_depth() -> void:
	var level: Node3D = _load_level()
	for row: String in LONG_WALL_TABLE:
		var parts: PackedStringArray = row.split("|")
		var mesh: BoxMesh = _box_at(level, parts[0])
		assert_object(mesh).is_not_null()
		if mesh == null:
			continue
		var expected: Vector3 = Vector3(float(parts[2]), float(parts[3]), float(parts[4]))
		assert_bool(mesh.size.is_equal_approx(expected)).is_true()
		assert_int(mesh.subdivide_height).is_equal(int(parts[5]))
		assert_int(mesh.subdivide_depth).is_equal(int(parts[6]))


func test_seam_widths_are_two_per_metre() -> void:
	var level: Node3D = _load_level()
	for row: String in LONG_WALL_TABLE:
		var parts: PackedStringArray = row.split("|")
		var mesh: BoxMesh = _box_at(level, parts[0])
		assert_object(mesh).is_not_null()
		if mesh == null:
			continue
		assert_int(mesh.subdivide_width).is_equal(ceili(mesh.size.x * 2.0))


func test_corridor_c_west_wall_has_its_own_mesh() -> void:
	var level: Node3D = _load_level()
	var west: BoxMesh = _box_at(level, "Seg_Corridor_C/Wall_z00Mesh")
	var crew: BoxMesh = _box_at(level, "Room_Crew/Wall_z00Mesh")
	assert_object(west).is_not_null()
	assert_object(crew).is_not_null()
	assert_bool(west == crew).is_false()
	assert_int(crew.subdivide_width).is_equal(10)


func test_room_meshes_keep_original_subdivide_width() -> void:
	var level: Node3D = _load_level()
	var count: int = 0
	for room: String in ROOMS:
		var body: Node = level.get_node_or_null(room)
		assert_object(body).is_not_null()
		if body == null:
			continue
		for node: MeshInstance3D in _meshes_under(body):
			var box: BoxMesh = node.mesh as BoxMesh
			if box == null:
				continue
			count += 1
			var original: int = maxi(1, floori(box.size.x + SIZE_EPSILON))
			assert_int(box.subdivide_width).is_equal(original)
	assert_int(count).is_equal(ROOM_MESH_COUNT)


func test_no_room_mesh_uses_a_seam_fix_resource() -> void:
	var level: Node3D = _load_level()
	var seam: Array[BoxMesh] = []
	for row: String in LONG_WALL_TABLE:
		var mesh: BoxMesh = _box_at(level, row.split("|")[0])
		if mesh != null and not seam.has(mesh):
			seam.append(mesh)
	assert_int(seam.size()).is_equal(5)
	for room: String in ROOMS:
		var body: Node = level.get_node_or_null(room)
		if body == null:
			continue
		for node: MeshInstance3D in _meshes_under(body):
			assert_bool(seam.has(node.mesh as BoxMesh)).is_false()


# ==================================================================================================
# Helpers
# ==================================================================================================


func _load_level() -> Node3D:
	var packed: PackedScene = load(LEVEL_PATH) as PackedScene
	assert_object(packed).is_not_null()
	var level: Node3D = auto_free(packed.instantiate()) as Node3D
	assert_object(level).is_not_null()
	add_child(level)
	return level


## The BoxMesh of the MeshInstance3D at a path below the level root, or null.
func _box_at(level: Node3D, path: String) -> BoxMesh:
	var node: MeshInstance3D = level.get_node_or_null(path) as MeshInstance3D
	if node == null:
		return null
	return node.mesh as BoxMesh


## Every MeshInstance3D below root, in tree order.
func _meshes_under(root: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	var mesh_node: MeshInstance3D = root as MeshInstance3D
	if mesh_node != null:
		result.append(mesh_node)
	for child: Node in root.get_children():
		result.append_array(_meshes_under(child))
	return result
