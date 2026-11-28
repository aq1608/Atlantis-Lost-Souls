# Feature: ship-dressing, headless smoke tests for the dressing structure (Task 6.6).
# Counts, MultiMesh data read from the .tscn text, and the visual-only rules (no collision, no
# script, no light, no emission, tint at most 0.6) for every node under ShipDressing.
extends "res://tests/stalker_smoke_base.gd"

const LEVEL_PATH := "res://lost_souls/level/day1_level.tscn"
const DRESSING_ROOT := "ShipDressing"
const SEGMENTS: Array[String] = ["A", "B", "C"]
const KINDS: Array[String] = ["Ribs", "Pipes", "Thresholds", "Lamps"]
const FLOATS_PER_INSTANCE := 12
const BUFFER_KEY := "buffer = PackedFloat32Array("
const MAX_TINT_CHANNEL := 0.6
const TINT_EPSILON := 0.0001
## Instance counts per segment in KINDS order: ribs, pipes, thresholds, lamp boxes.
const SEGMENT_COUNTS: Dictionary = {
	"A": [12, 2, 2, 6],
	"B": [16, 2, 4, 12],
	"C": [19, 2, 3, 12],
}
const TOTAL_COUNTS: Array[int] = [47, 6, 9, 30]
const FLOOR_STRIP_MAX_Y := 1.0
const FLOOR_STRIPS := 5
const HEADER_STRIPS := 4
const WALL_MIN_ABS_Z := 0.95
const CEILING_MIN_Y := 2.65
const FLOOR_MAX_Y := 0.03
const CLEAR_EPSILON := 0.001
const PIPE_MIN_Y := 2.79
const LAMP_MIN_Y := 2.72
const HEADER_MIN_Y := 2.97
const DOORWAY_XS: Array[float] = [15.0, 27.0, 47.0, 57.0, 82.0]
const DOORWAY_HALF_X := 0.2
const DOORWAY_HALF_Z := 1.0
const KEEP_OUT_MIN_X := 81.25
const KEEP_OUT_MAX_X := 82.25
const KEEP_OUT_GROW := 0.05
const RIB_PIPE_MIN_GAP := 0.40
const EXIT_THRESHOLD_MAX_GAP := 1.0
const SLAB_CLOSED_LOCAL_Y := 1.5
const LETTER_HEIGHT_M := 0.44
const SIGN_SIZE_TOLERANCE := 0.01
const SIGN_MAX_SIZE := Vector2(2.1, 0.8)
const SIGN_MIN_SUBDIVIDE_WIDTH := 8
const SIGN_WALL_Z := -1.2
const SIGN_MIN_OFFSET := 0.01
const SIGN_MAX_OFFSET := 0.05
const SIGN_MIN_CENTRE_Y := 1.4
const SIGN_MAX_CENTRE_Y := 1.8
const SIGN_COUNT := 1
## Tilted (-35 degrees) EXIT sign AABB: y 0.714 to 2.486, inside the 0.7 to 2.5 bounds.
const SIGN_BOX_MIN_Y := 0.714
const SIGN_BOX_MAX_Y := 2.486
const SIGN_BOX_Y_TOLERANCE := 0.01
const SIGN_BOX_Y_BOUNDS := Vector2(0.7, 2.5)


func _load_level() -> Node3D:
	var packed: PackedScene = load(LEVEL_PATH) as PackedScene
	assert_object(packed).is_not_null()
	var level: Node3D = auto_free(packed.instantiate()) as Node3D
	assert_object(level).is_not_null()
	return level


func _dressing(level: Node) -> Node:
	var root: Node = level.get_node_or_null(DRESSING_ROOT)
	assert_object(root).is_not_null()
	return root


func _segment(level: Node, segment: String) -> Node:
	var node: Node = _dressing(level).get_node_or_null("Dressing_Corridor_" + segment)
	assert_object(node).is_not_null()
	return node


## Every node strictly below root, in tree order.
func _descendants(root: Node) -> Array[Node]:
	var result: Array[Node] = []
	for child: Node in root.get_children():
		result.append(child)
		result.append_array(_descendants(child))
	return result


func _multimesh_id(kind: String, segment: String) -> String:
	return "MultiMesh_%s_%s" % [kind.to_lower(), segment.to_lower()]


## The buffer of one MultiMesh sub-resource, read from the .tscn text (12 floats per instance).
## The dummy renderer does not keep instance transforms, so the data is parsed from the file.
func _buffer_of(sub_resource_id: String) -> PackedFloat64Array:
	var text: String = FileAccess.get_file_as_string(LEVEL_PATH)
	var marker: String = '[sub_resource type="MultiMesh" id="%s"]' % sub_resource_id
	var start: int = text.find(marker)
	assert_int(start).is_greater_equal(0)
	var key_at: int = text.find(BUFFER_KEY, start)
	assert_int(key_at).is_greater_equal(0)
	var body_start: int = key_at + BUFFER_KEY.length()
	var body_end: int = text.find(")", body_start)
	return text.substr(body_start, body_end - body_start).split_floats(",")


## The y origin of each instance in a buffer (row 2 of the 3 x 4 matrix, last column).
func _instance_ys(buffer: PackedFloat64Array) -> Array[float]:
	var result: Array[float] = []
	for i: int in range(buffer.size() / FLOATS_PER_INSTANCE):
		result.append(buffer[i * FLOATS_PER_INSTANCE + 7])
	return result


func _multimesh_node(level: Node, kind: String, segment: String) -> MultiMeshInstance3D:
	var node: Node = _segment(level, segment).get_node_or_null(kind)
	assert_object(node).is_not_null()
	return node as MultiMeshInstance3D


# ==================================================================================================
# Group 9: structure and counts
# ==================================================================================================


# Feature: ship-dressing, Requirement 5.1: ShipDressing has exactly three Dressing_Corridor_* nodes
func test_dressing_root_has_three_segment_nodes() -> void:
	var level: Node3D = _load_level()
	var names: Array[String] = []
	for child: Node in _dressing(level).get_children():
		names.append(String(child.name))
	names.sort()
	assert_array(names).is_equal(
		["Dressing_Corridor_A", "Dressing_Corridor_B", "Dressing_Corridor_C"]
	)


# Feature: ship-dressing, Requirement 5.1 and 9.2: one Ribs, Pipes, Thresholds and Lamps per segment
func test_each_segment_has_four_multimesh_nodes() -> void:
	var level: Node3D = _load_level()
	for segment: String in SEGMENTS:
		var seg_node: Node = _segment(level, segment)
		var multimesh_children: int = 0
		for child: Node in seg_node.get_children():
			if child is MultiMeshInstance3D:
				multimesh_children += 1
		assert_int(multimesh_children).is_equal(KINDS.size())
		for kind: String in KINDS:
			var node: Node = seg_node.get_node_or_null(kind)
			assert_object(node).is_not_null()
			assert_bool(node is MultiMeshInstance3D).is_true()


# Feature: ship-dressing, Requirement 5.1: counts per segment (12/2/2/6, 16/2/4/12, 19/2/3/12)
func test_instance_counts_per_segment() -> void:
	var level: Node3D = _load_level()
	for segment: String in SEGMENTS:
		var expected: Array = SEGMENT_COUNTS[segment]
		for k: int in range(KINDS.size()):
			var node: MultiMeshInstance3D = _multimesh_node(level, KINDS[k], segment)
			assert_int(node.multimesh.instance_count).is_equal(expected[k] as int)


# Feature: ship-dressing, Requirement 5.1: totals are 47 ribs, 6 pipes, 9 thresholds, 30 lamp boxes
func test_instance_totals() -> void:
	var level: Node3D = _load_level()
	for k: int in range(KINDS.size()):
		var total: int = 0
		for segment: String in SEGMENTS:
			total += _multimesh_node(level, KINDS[k], segment).multimesh.instance_count
		assert_int(total).is_equal(TOTAL_COUNTS[k])


# Feature: ship-dressing, Requirement 5.1: each buffer holds 12 floats per instance
func test_buffers_match_instance_counts() -> void:
	var level: Node3D = _load_level()
	for segment: String in SEGMENTS:
		for kind: String in KINDS:
			var node: MultiMeshInstance3D = _multimesh_node(level, kind, segment)
			var buffer: PackedFloat64Array = _buffer_of(_multimesh_id(kind, segment))
			assert_int(buffer.size()).is_equal(node.multimesh.instance_count * FLOATS_PER_INSTANCE)


# Feature: ship-dressing, Requirement 5.6 and 5.12: 5 floor strips and 4 ceiling header strips
func test_thresholds_split_into_floor_and_header_strips() -> void:
	var floor_strips: int = 0
	var header_strips: int = 0
	for segment: String in SEGMENTS:
		for y: float in _instance_ys(_buffer_of(_multimesh_id("Thresholds", segment))):
			if y < FLOOR_STRIP_MAX_Y:
				floor_strips += 1
			else:
				header_strips += 1
	assert_int(floor_strips).is_equal(FLOOR_STRIPS)
	assert_int(header_strips).is_equal(HEADER_STRIPS)


# ==================================================================================================
# Group 10: visual data only
# ==================================================================================================


## Paths (relative to ShipDressing) of every descendant for which the predicate returns true.
func _paths_where(level: Node, predicate: Callable) -> Array[String]:
	var root: Node = _dressing(level)
	var result: Array[String] = []
	for node: Node in _descendants(root):
		if predicate.call(node) as bool:
			result.append(String(root.get_path_to(node)))
	return result


func _is_collision(node: Node) -> bool:
	return node is CollisionObject3D or node is CollisionShape3D or node is CollisionPolygon3D


func _has_script(node: Node) -> bool:
	return node.get_script() != null


func _is_light(node: Node) -> bool:
	return node is Light3D


func _has_group(node: Node) -> bool:
	return not node.get_groups().is_empty()


# Feature: ship-dressing, Requirement 6.7: no collision node anywhere under ShipDressing
func test_no_collision_under_dressing() -> void:
	var level: Node3D = _load_level()
	assert_array(_paths_where(level, _is_collision)).is_empty()


# Feature: ship-dressing, Requirement 5.8: no script and no group on any dressing node
func test_no_script_or_group_under_dressing() -> void:
	var level: Node3D = _load_level()
	assert_array(_paths_where(level, _has_script)).is_empty()
	assert_array(_paths_where(level, _has_group)).is_empty()
	assert_object(_dressing(level).get_script()).is_null()


# Feature: ship-dressing, Requirement 8.3: no Light3D under ShipDressing
func test_no_light_under_dressing() -> void:
	var level: Node3D = _load_level()
	assert_array(_paths_where(level, _is_light)).is_empty()


## Materials a dressing node draws with: its override and the material of its mesh.
func _materials_of(node: Node) -> Array[Material]:
	var result: Array[Material] = []
	var mesh: Mesh = null
	var geometry: GeometryInstance3D = node as GeometryInstance3D
	if geometry == null:
		return result
	if geometry.material_override != null:
		result.append(geometry.material_override)
	if node is MeshInstance3D:
		mesh = (node as MeshInstance3D).mesh
	elif node is MultiMeshInstance3D:
		var multimesh: MultiMesh = (node as MultiMeshInstance3D).multimesh
		mesh = multimesh.mesh if multimesh != null else null
	var primitive: PrimitiveMesh = mesh as PrimitiveMesh
	if primitive != null and primitive.material != null:
		result.append(primitive.material)
	return result


func _renderable_nodes(level: Node) -> Array[Node]:
	var result: Array[Node] = []
	for node: Node in _descendants(_dressing(level)):
		if node is MeshInstance3D or node is MultiMeshInstance3D:
			result.append(node)
	return result


# Feature: ship-dressing, Requirement 4.7 and 4.8: every dressing node has a ShaderMaterial whose
# albedo_color channels are at most 0.6
func test_dressing_tints_are_at_most_0_6() -> void:
	var level: Node3D = _load_level()
	var renderables: Array[Node] = _renderable_nodes(level)
	assert_int(renderables.size()).is_equal(13)
	for node: Node in renderables:
		var materials: Array[Material] = _materials_of(node)
		assert_int(materials.size()).is_greater(0)
		for material: Material in materials:
			var shader_material: ShaderMaterial = material as ShaderMaterial
			assert_object(shader_material).is_not_null()
			_assert_tint(shader_material)


func _assert_tint(material: ShaderMaterial) -> void:
	var value: Variant = material.get_shader_parameter("albedo_color")
	if value == null:
		return
	assert_bool(value is Color).is_true()
	var tint: Color = value as Color
	assert_bool(tint.r <= MAX_TINT_CHANNEL + TINT_EPSILON).is_true()
	assert_bool(tint.g <= MAX_TINT_CHANNEL + TINT_EPSILON).is_true()
	assert_bool(tint.b <= MAX_TINT_CHANNEL + TINT_EPSILON).is_true()


# Feature: ship-dressing, Requirement 8.3: no emission uniform on any dressing shader or material
func test_dressing_has_no_emission() -> void:
	var level: Node3D = _load_level()
	for node: Node in _renderable_nodes(level):
		for material: Material in _materials_of(node):
			var shader_material: ShaderMaterial = material as ShaderMaterial
			assert_object(shader_material).is_not_null()
			assert_object(shader_material.shader).is_not_null()
			_assert_no_emission(shader_material.shader)


func _assert_no_emission(shader: Shader) -> void:
	for uniform: Dictionary in shader.get_shader_uniform_list():
		var uniform_name: String = String(uniform.get("name", ""))
		assert_bool(uniform_name.to_lower().contains("emission")).is_false()
	assert_bool(shader.code.to_lower().contains("emission")).is_false()


# ==================================================================================================
# Group 11: route clearance and door keep-out (Task 6.7)
# ==================================================================================================


## Transform of a node relative to the level root, composed from the local transforms.
func _chain_transform(node: Node, root: Node) -> Transform3D:
	var result: Transform3D = Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != root:
		var spatial: Node3D = current as Node3D
		if spatial != null:
			result = spatial.transform * result
		current = current.get_parent()
	return result


## The instance transform stored at index i of a buffer (row-major 3 x 4).
func _instance_transform(buffer: PackedFloat64Array, i: int) -> Transform3D:
	var o: int = i * FLOATS_PER_INSTANCE
	var basis: Basis = Basis(
		Vector3(buffer[o], buffer[o + 4], buffer[o + 8]),
		Vector3(buffer[o + 1], buffer[o + 5], buffer[o + 9]),
		Vector3(buffer[o + 2], buffer[o + 6], buffer[o + 10])
	)
	return Transform3D(basis, Vector3(buffer[o + 3], buffer[o + 7], buffer[o + 11]))


## One dictionary per dressing instance: kind, segment and the AABB in level space.
func _instance_boxes(level: Node) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for segment: String in SEGMENTS:
		var seg_node: Node = _segment(level, segment)
		var seg_transform: Transform3D = _chain_transform(seg_node, level)
		for kind: String in KINDS:
			var node: MultiMeshInstance3D = _multimesh_node(level, kind, segment)
			var unit: AABB = node.multimesh.mesh.get_aabb()
			var buffer: PackedFloat64Array = _buffer_of(_multimesh_id(kind, segment))
			for i: int in range(buffer.size() / FLOATS_PER_INSTANCE):
				var box: AABB = seg_transform * _instance_transform(buffer, i) * unit
				result.append({"kind": kind, "segment": segment, "box": box})
		for child: Node in seg_node.get_children():
			var sign_mesh: MeshInstance3D = child as MeshInstance3D
			if sign_mesh != null:
				var sign_box: AABB = _chain_transform(sign_mesh, level) * sign_mesh.get_aabb()
				result.append({"kind": "Sign", "segment": segment, "box": sign_box})
	return result


## The Door_Keep_Out boxes: Slab (both poses), HazardBand, Frame meshes, DoorLamp, plus the x range.
func _keep_out_boxes(level: Node) -> Array[AABB]:
	var result: Array[AABB] = []
	var door: Node = level.get_node("ExitDoor")
	var slab: MeshInstance3D = door.get_node("Slab") as MeshInstance3D
	var band: MeshInstance3D = slab.get_node("HazardBand") as MeshInstance3D
	var lift: float = SLAB_CLOSED_LOCAL_Y - slab.position.y
	for part: MeshInstance3D in [slab, band]:
		var open_box: AABB = _chain_transform(part, level) * part.get_aabb()
		var closed_box: AABB = open_box
		closed_box.position.y += lift
		result.append(open_box.grow(KEEP_OUT_GROW))
		result.append(closed_box.grow(KEEP_OUT_GROW))
	for frame_part: Node in door.get_node("Frame").get_children():
		var jamb: MeshInstance3D = frame_part as MeshInstance3D
		result.append((_chain_transform(jamb, level) * jamb.get_aabb()).grow(KEEP_OUT_GROW))
	var lamp: Node3D = door.get_node("DoorLamp") as Node3D
	var lamp_at: Vector3 = _chain_transform(lamp, level).origin
	result.append(AABB(lamp_at, Vector3.ZERO).grow(KEEP_OUT_GROW))
	var x_range: AABB = AABB(
		Vector3(KEEP_OUT_MIN_X, -10.0, -10.0), Vector3(KEEP_OUT_MAX_X - KEEP_OUT_MIN_X, 20.0, 20.0)
	)
	result.append(x_range)
	return result


func _min_abs_z(box: AABB) -> float:
	if box.position.z < 0.0 and box.end.z > 0.0:
		return 0.0
	return minf(absf(box.position.z), absf(box.end.z))


func _boxes_of_kind(boxes: Array[Dictionary], kind: String) -> Array[AABB]:
	var result: Array[AABB] = []
	for entry: Dictionary in boxes:
		if entry["kind"] == kind:
			result.append(entry["box"] as AABB)
	return result


# Feature: ship-dressing, Requirement 6.1, 6.2, 6.3 and 8.4: each instance is wall, ceiling or
# floor mounted, with the per-kind limits
func test_each_instance_is_mounted_on_wall_ceiling_or_floor() -> void:
	var level: Node3D = _load_level()
	var boxes: Array[Dictionary] = _instance_boxes(level)
	assert_int(boxes.size()).is_equal(47 + 6 + 9 + 30 + 1)
	for entry: Dictionary in boxes:
		var box: AABB = entry["box"] as AABB
		var on_wall: bool = _min_abs_z(box) >= WALL_MIN_ABS_Z - CLEAR_EPSILON
		var on_ceiling: bool = box.position.y >= CEILING_MIN_Y - CLEAR_EPSILON
		var on_floor: bool = box.end.y <= FLOOR_MAX_Y + CLEAR_EPSILON
		assert_bool(on_wall or on_ceiling or on_floor).is_true()
	for box: AABB in _boxes_of_kind(boxes, "Ribs"):
		assert_float(_min_abs_z(box)).is_greater_equal(WALL_MIN_ABS_Z)
	_assert_tilted_sign_box(_boxes_of_kind(boxes, "Sign"))
	for box: AABB in _boxes_of_kind(boxes, "Pipes"):
		assert_float(box.position.y).is_greater_equal(PIPE_MIN_Y - CLEAR_EPSILON)
	for box: AABB in _boxes_of_kind(boxes, "Lamps"):
		assert_float(box.position.y).is_greater_equal(LAMP_MIN_Y - CLEAR_EPSILON)
	_assert_threshold_levels(_boxes_of_kind(boxes, "Thresholds"))


## The one slanted sign: its tilted AABB is on the wall, at most 2.1 m wide,
## with a y span of about 0.714 to 2.486 (inside 0.7 to 2.5, below the pipe runs).
func _assert_tilted_sign_box(sign_boxes: Array[AABB]) -> void:
	assert_int(sign_boxes.size()).is_equal(1)
	for box: AABB in sign_boxes:
		assert_float(_min_abs_z(box)).is_greater_equal(WALL_MIN_ABS_Z)
		assert_float(box.size.x).is_less_equal(SIGN_MAX_SIZE.x)
		assert_float(box.position.y).is_equal_approx(SIGN_BOX_MIN_Y, SIGN_BOX_Y_TOLERANCE)
		assert_float(box.end.y).is_equal_approx(SIGN_BOX_MAX_Y, SIGN_BOX_Y_TOLERANCE)
		assert_float(box.position.y).is_greater_equal(SIGN_BOX_Y_BOUNDS.x)
		assert_float(box.end.y).is_less_equal(SIGN_BOX_Y_BOUNDS.y)
		assert_float(box.end.y).is_less(PIPE_MIN_Y)


func _assert_threshold_levels(strips: Array[AABB]) -> void:
	var floor_count: int = 0
	var header_count: int = 0
	for box: AABB in strips:
		if box.position.y < FLOOR_STRIP_MAX_Y:
			floor_count += 1
			assert_float(box.end.y).is_less_equal(FLOOR_MAX_Y + CLEAR_EPSILON)
		else:
			header_count += 1
			assert_float(box.position.y).is_greater_equal(HEADER_MIN_Y - CLEAR_EPSILON)
	assert_int(floor_count).is_equal(FLOOR_STRIPS)
	assert_int(header_count).is_equal(HEADER_STRIPS)


# Feature: ship-dressing, Requirement 6.4: no instance overlaps the Route_Envelope
func test_no_instance_overlaps_route_envelope() -> void:
	var level: Node3D = _load_level()
	var envelope: AABB = AABB(
		Vector3(-1000.0, FLOOR_MAX_Y + CLEAR_EPSILON, -(WALL_MIN_ABS_Z - CLEAR_EPSILON)),
		Vector3(
			2000.0,
			CEILING_MIN_Y - CLEAR_EPSILON - FLOOR_MAX_Y - CLEAR_EPSILON,
			2.0 * (WALL_MIN_ABS_Z - CLEAR_EPSILON)
		)
	)
	for entry: Dictionary in _instance_boxes(level):
		assert_bool(envelope.intersects(entry["box"] as AABB)).is_false()


# Feature: ship-dressing, Requirement 6.5: the five doorway openings stay clear from y 0.03 to 2.65
func test_doorway_openings_stay_clear() -> void:
	var level: Node3D = _load_level()
	var boxes: Array[Dictionary] = _instance_boxes(level)
	for doorway_x: float in DOORWAY_XS:
		var opening: AABB = AABB(
			Vector3(doorway_x - DOORWAY_HALF_X, FLOOR_MAX_Y + CLEAR_EPSILON, -DOORWAY_HALF_Z),
			Vector3(
				2.0 * DOORWAY_HALF_X,
				CEILING_MIN_Y - FLOOR_MAX_Y - 2.0 * CLEAR_EPSILON,
				2.0 * DOORWAY_HALF_Z
			)
		)
		for entry: Dictionary in boxes:
			assert_bool(opening.intersects(entry["box"] as AABB)).is_false()


# Feature: ship-dressing, Requirement 6.6: no instance intersects the Door_Keep_Out
func test_no_instance_intersects_door_keep_out() -> void:
	var level: Node3D = _load_level()
	var keep_out: Array[AABB] = _keep_out_boxes(level)
	assert_int(keep_out.size()).is_equal(9)
	for entry: Dictionary in _instance_boxes(level):
		for blocked: AABB in keep_out:
			assert_bool(blocked.intersects(entry["box"] as AABB)).is_false()


# Feature: ship-dressing, Requirement 5.7, 5.9 and 5.10: rib and pipe ends at least 0.40 m west of
# the keep-out, and the exit threshold west of it within 1.0 m
func test_door_side_gaps_and_exit_threshold() -> void:
	var level: Node3D = _load_level()
	var boxes: Array[Dictionary] = _instance_boxes(level)
	var limit: float = KEEP_OUT_MIN_X - RIB_PIPE_MIN_GAP + CLEAR_EPSILON
	for kind: String in ["Ribs", "Pipes"]:
		var east_most: float = -INF
		for box: AABB in _boxes_of_kind(boxes, kind):
			east_most = maxf(east_most, box.end.x)
		assert_float(east_most).is_less_equal(limit)
	var threshold_east: float = -INF
	for entry: Dictionary in boxes:
		var box: AABB = entry["box"] as AABB
		if entry["kind"] == "Thresholds" and box.position.y < FLOOR_STRIP_MAX_Y:
			threshold_east = maxf(threshold_east, box.end.x)
	assert_float(threshold_east).is_less_equal(KEEP_OUT_MIN_X)
	assert_float(KEEP_OUT_MIN_X - threshold_east).is_less_equal(EXIT_THRESHOLD_MAX_GAP)


# ==================================================================================================
# Group 15: sign meshes (Task 6.10)
# ==================================================================================================


## Every Sign_* MeshInstance3D below the three segment nodes.
func _sign_nodes(level: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for segment: String in SEGMENTS:
		for child: Node in _segment(level, segment).get_children():
			var sign_mesh: MeshInstance3D = child as MeshInstance3D
			if sign_mesh != null and String(child.name).begins_with("Sign_"):
				result.append(sign_mesh)
	return result


# Feature: ship-dressing, Requirement 7.7, 7.8, 7.14 and 11.9: every sign is a QuadMesh of the
# letter-height size, subdivided in width, 0.01 to 0.05 m in front of the wall, centred 1.4 to 1.8 m
func test_sign_meshes_size_subdivision_and_placement() -> void:
	var level: Node3D = _load_level()
	var signs: Array[MeshInstance3D] = _sign_nodes(level)
	assert_int(signs.size()).is_equal(SIGN_COUNT)
	var expected: Vector2 = Vector2(LETTER_HEIGHT_M * 32.0 / 7.0, LETTER_HEIGHT_M * 12.0 / 7.0)
	for sign_mesh: MeshInstance3D in signs:
		var quad: QuadMesh = sign_mesh.mesh as QuadMesh
		assert_object(quad).is_not_null()
		assert_float(quad.size.x).is_equal_approx(expected.x, SIGN_SIZE_TOLERANCE)
		assert_float(quad.size.y).is_equal_approx(expected.y, SIGN_SIZE_TOLERANCE)
		assert_float(quad.size.x).is_less_equal(SIGN_MAX_SIZE.x)
		assert_float(quad.size.y).is_less_equal(SIGN_MAX_SIZE.y)
		assert_int(quad.subdivide_width).is_greater_equal(SIGN_MIN_SUBDIVIDE_WIDTH)
		var centre: Vector3 = _chain_transform(sign_mesh, level).origin
		var offset: float = centre.z - SIGN_WALL_Z
		assert_float(offset).is_greater_equal(SIGN_MIN_OFFSET - CLEAR_EPSILON)
		assert_float(offset).is_less_equal(SIGN_MAX_OFFSET + CLEAR_EPSILON)
		assert_float(centre.y).is_between(SIGN_MIN_CENTRE_Y, SIGN_MAX_CENTRE_Y)
