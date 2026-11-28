# Feature: ship-dressing, headless smoke tests for the budgets and layout specifics (Task 6.9).
# Draw calls, light reach, rib, pipe, threshold, sign and lamp positions, all read from the level.
# MultiMesh data comes from the .tscn text because the dummy renderer keeps no instance transforms.
extends "res://tests/stalker_smoke_base.gd"

const LEVEL_PATH := "res://lost_souls/level/day1_level.tscn"
const SEGMENTS: Array[String] = ["A", "B", "C"]
const SEGMENT_STARTS: Dictionary = {"A": 0.0, "B": 27.0, "C": 57.0}
const SEGMENT_LENGTHS: Dictionary = {"A": 15.0, "B": 20.0, "C": 25.0}
const FLOATS_PER_INSTANCE := 12
const BUFFER_KEY := "buffer = PackedFloat32Array("
const EPS := 0.001
const DRAW_CALLS: Dictionary = {"A": 4, "B": 4, "C": 5}
const DRAW_CALLS_PER_SEGMENT_MAX := 8
const DRAW_CALLS_TOTAL_MAX := 24
const DRAW_CALLS_TOTAL := 13
const RIB_FIRST := 1.25
const RIB_PITCH := 2.5
const RIB_CENTER_ABS_Z := 1.16
const RIB_INNER_ABS_Z := 1.12
const HOLD_GAP_RIB_X := 68.25
const PIPE_CENTER_ABS_Z := 1.04
const PIPE_OUTER_ABS_Z := 1.10
const PIPE_SPANS: Dictionary = {
	"A": Vector2(0.4, 14.6), "B": Vector2(27.4, 46.6), "C": Vector2(57.4, 80.85)
}
const FLOOR_STRIP_XS: Array[float] = [15.0, 27.0, 47.0, 57.0, 80.9]
const HEADER_STRIP_XS: Array[float] = [15.0, 27.0, 47.0, 57.0]
const FLOOR_STRIP_Y: Array[float] = [0.0, 0.03]
const HEADER_STRIP_Y: Array[float] = [2.97, 3.0]
const STRIP_SIZE := Vector3(0.40, 0.03, 2.0)
const EXIT_SIGN_X_RANGE := Vector2(74.0, 80.0)
const SIGN_TILT_DEG := -35.0
const SIGN_TILT_TOLERANCE_DEG := 0.5
const SIGN_RIB_MIN_GAP := 0.10
const SIGN_RIB_EXPECTED_GAP := 0.110
const SIGN_RIB_GAP_TOLERANCE := 0.01
## Tilted sign AABB: x 75.96 to 78.04 (within 0.01), y inside 0.7 to 2.5, below the pipes (2.79).
const SIGN_BOX_X := Vector2(75.96, 78.04)
const SIGN_BOX_X_TOLERANCE := 0.01
const SIGN_BOX_Y_BOUNDS := Vector2(0.7, 2.5)
const PIPE_MIN_Y := 2.79
const HOLD_LINER_X := Vector2(63.8, 72.2)
const LAMP_XS: Array[float] = [7.5, 32.0, 42.0, 63.0, 77.0]
const LAMP_BOXES := 6
const LAMP_Y := Vector2(2.72, 3.0)
const LAMP_MAX_DISTANCE := 0.6
const LAMP_EXPECTED_DISTANCE := 0.22
const DRESSING_LIGHT_MAX := 6
const DOOR_RADIUS_M := 10.0


func _load_level() -> Node3D:
	var packed: PackedScene = load(LEVEL_PATH) as PackedScene
	assert_object(packed).is_not_null()
	var level: Node3D = auto_free(packed.instantiate()) as Node3D
	assert_object(level).is_not_null()
	return level


func _segment(level: Node, segment: String) -> Node:
	var node: Node = level.get_node_or_null("ShipDressing/Dressing_Corridor_" + segment)
	assert_object(node).is_not_null()
	return node


func _walk(node: Node, out: Array[Node]) -> void:
	out.append(node)
	for child: Node in node.get_children():
		_walk(child, out)


func _chain_transform(node: Node, root: Node) -> Transform3D:
	var result: Transform3D = Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != root:
		var spatial: Node3D = current as Node3D
		if spatial != null:
			result = spatial.transform * result
		current = current.get_parent()
	return result


func _buffer_of(kind: String, segment: String) -> PackedFloat64Array:
	var text: String = FileAccess.get_file_as_string(LEVEL_PATH)
	var id: String = "MultiMesh_%s_%s" % [kind.to_lower(), segment.to_lower()]
	var start: int = text.find('[sub_resource type="MultiMesh" id="%s"]' % id)
	assert_int(start).is_greater_equal(0)
	var key_at: int = text.find(BUFFER_KEY, start)
	assert_int(key_at).is_greater_equal(0)
	var body_start: int = key_at + BUFFER_KEY.length()
	var body_end: int = text.find(")", body_start)
	return text.substr(body_start, body_end - body_start).split_floats(",")


func _instance_transform(buffer: PackedFloat64Array, i: int) -> Transform3D:
	var o: int = i * FLOATS_PER_INSTANCE
	var basis: Basis = Basis(
		Vector3(buffer[o], buffer[o + 4], buffer[o + 8]),
		Vector3(buffer[o + 1], buffer[o + 5], buffer[o + 9]),
		Vector3(buffer[o + 2], buffer[o + 6], buffer[o + 10])
	)
	return Transform3D(basis, Vector3(buffer[o + 3], buffer[o + 7], buffer[o + 11]))


## One level-space AABB per instance of the MultiMesh `kind` of a segment.
func _boxes(level: Node, kind: String, segment: String) -> Array[AABB]:
	var seg_node: Node = _segment(level, segment)
	var node: MultiMeshInstance3D = seg_node.get_node_or_null(kind) as MultiMeshInstance3D
	assert_object(node).is_not_null()
	var seg_transform: Transform3D = _chain_transform(seg_node, level)
	var unit: AABB = node.multimesh.mesh.get_aabb()
	var buffer: PackedFloat64Array = _buffer_of(kind, segment)
	var result: Array[AABB] = []
	for i: int in range(buffer.size() / FLOATS_PER_INSTANCE):
		result.append(seg_transform * _instance_transform(buffer, i) * unit)
	return result


func _union(boxes: Array[AABB]) -> AABB:
	var result: AABB = boxes[0]
	for box: AABB in boxes:
		result = result.merge(box)
	return result


func _sign_nodes(level: Node, segment: String) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for child: Node in _segment(level, segment).get_children():
		if child is MeshInstance3D:
			result.append(child as MeshInstance3D)
	return result


func _sign_box(level: Node, sign_mesh: MeshInstance3D) -> AABB:
	return _chain_transform(sign_mesh, level) * sign_mesh.get_aabb()


func _all_rib_boxes(level: Node) -> Array[AABB]:
	var result: Array[AABB] = []
	for segment: String in SEGMENTS:
		result.append_array(_boxes(level, "Ribs", segment))
	return result


func _distance_to_aabb(point: Vector3, box: AABB) -> float:
	var lo: Vector3 = box.position
	var hi: Vector3 = box.end
	var closest: Vector3 = Vector3(
		clampf(point.x, lo.x, hi.x), clampf(point.y, lo.y, hi.y), clampf(point.z, lo.z, hi.z)
	)
	return point.distance_to(closest)


## Position and range of every OmniLight3D in the level (the DoorLamp included).
func _lights(level: Node) -> Array[Dictionary]:
	var nodes: Array[Node] = []
	_walk(level, nodes)
	var result: Array[Dictionary] = []
	for node: Node in nodes:
		var omni: OmniLight3D = node as OmniLight3D
		if omni != null:
			var at: Vector3 = _chain_transform(omni, level).origin
			result.append({"name": String(omni.name), "pos": at, "range": omni.omni_range})
	return result


func _light_count(box: AABB, lights: Array[Dictionary]) -> int:
	var count: int = 0
	for light: Dictionary in lights:
		if _distance_to_aabb(light["pos"] as Vector3, box) <= (light["range"] as float):
			count += 1
	return count


func _assert_xs(actual: Array[float], expected: Array[float]) -> void:
	var sorted_actual: Array[float] = actual.duplicate()
	sorted_actual.sort()
	assert_int(sorted_actual.size()).is_equal(expected.size())
	for i: int in range(mini(sorted_actual.size(), expected.size())):
		assert_float(sorted_actual[i]).is_equal_approx(expected[i], EPS)


# ==================================================================================================
# Group 13: draw-call and light budgets
# ==================================================================================================


# Feature: ship-dressing, Requirement 9.1 and 9.2: 4, 4 and 5 draw calls, 13 in all, one Ribs each
func test_draw_call_budget() -> void:
	var level: Node3D = _load_level()
	var total: int = 0
	for segment: String in SEGMENTS:
		var calls: int = 0
		var ribs: int = 0
		for child: Node in _segment(level, segment).get_children():
			if child is MeshInstance3D or child is MultiMeshInstance3D:
				calls += 1
			if child is MultiMeshInstance3D and child.name == &"Ribs":
				ribs += 1
		assert_int(calls).is_equal(DRAW_CALLS[segment] as int)
		assert_int(calls).is_less_equal(DRAW_CALLS_PER_SEGMENT_MAX)
		assert_int(ribs).is_equal(1)
		total += calls
	assert_int(total).is_equal(DRAW_CALLS_TOTAL)
	assert_int(total).is_less_equal(DRAW_CALLS_TOTAL_MAX)


# Feature: ship-dressing, Requirement 9.3: at most 6 omni lights reach any dressing mesh
func test_dressing_light_reach_at_most_six() -> void:
	var level: Node3D = _load_level()
	var lights: Array[Dictionary] = _lights(level)
	assert_int(lights.size()).is_equal(11)
	var checked: int = 0
	for segment: String in SEGMENTS:
		for kind: String in ["Ribs", "Pipes", "Thresholds", "Lamps"]:
			var count: int = _light_count(_union(_boxes(level, kind, segment)), lights)
			assert_int(count).is_greater(0)
			assert_int(count).is_less_equal(DRESSING_LIGHT_MAX)
			checked += 1
		for sign_mesh: MeshInstance3D in _sign_nodes(level, segment):
			var sign_count: int = _light_count(_sign_box(level, sign_mesh), lights)
			assert_int(sign_count).is_less_equal(DRESSING_LIGHT_MAX)
			checked += 1
	assert_int(checked).is_equal(12 + 1)


# Feature: ship-dressing, Requirement 9.4: meshes within 10 m of x 82 stay at 6 lights or fewer
func test_existing_meshes_near_door_stay_within_light_budget() -> void:
	var level: Node3D = _load_level()
	var lights: Array[Dictionary] = _lights(level)
	var nodes: Array[Node] = []
	_walk(level, nodes)
	var checked: int = 0
	for node: Node in nodes:
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		var box: AABB = _chain_transform(mesh, level) * mesh.get_aabb()
		if absf(box.get_center().x - DOOR_X) > DOOR_RADIUS_M:
			continue
		checked += 1
		assert_int(_light_count(box, lights)).is_less_equal(LIGHT_BUDGET_MAX)
	assert_int(checked).is_greater(0)


# ==================================================================================================
# Group 14: layout specifics
# ==================================================================================================


func _expected_rib_xs(segment: String, skip_hold_gap: bool) -> Array[float]:
	var start: float = SEGMENT_STARTS[segment] as float
	var length: float = SEGMENT_LENGTHS[segment] as float
	var result: Array[float] = []
	var k: int = 0
	while k * RIB_PITCH + RIB_FIRST < length:
		var x: float = start + RIB_FIRST + RIB_PITCH * k
		if not (skip_hold_gap and is_equal_approx(x, HOLD_GAP_RIB_X)):
			result.append(x)
		k += 1
	return result


# Feature: ship-dressing, Requirement 5.2, 5.3 and 5.4: rib x per wall, x 68.25 skipped on -z only
func test_rib_positions_per_wall() -> void:
	var level: Node3D = _load_level()
	for segment: String in SEGMENTS:
		var west: Array[float] = []
		var east: Array[float] = []
		for box: AABB in _boxes(level, "Ribs", segment):
			var centre: Vector3 = box.get_center()
			assert_float(absf(centre.z)).is_equal_approx(RIB_CENTER_ABS_Z, EPS)
			assert_float(box.size.z).is_equal_approx(0.08, EPS)
			if centre.z < 0.0:
				west.append(centre.x)
			else:
				east.append(centre.x)
		_assert_xs(west, _expected_rib_xs(segment, segment == "C"))
		_assert_xs(east, _expected_rib_xs(segment, false))
	assert_bool(_expected_rib_xs("C", true).has(HOLD_GAP_RIB_X)).is_false()
	assert_bool(_expected_rib_xs("C", false).has(HOLD_GAP_RIB_X)).is_true()


# Feature: ship-dressing, Requirement 5.5 and 5.10: pipe centre |z| 1.04, three x spans, 0.02 m
# between the pipe outer face (1.10) and the rib inner face (1.12)
func test_pipe_runs() -> void:
	var level: Node3D = _load_level()
	var rib_inner: float = INF
	for rib: AABB in _all_rib_boxes(level):
		rib_inner = minf(rib_inner, minf(absf(rib.position.z), absf(rib.end.z)))
	assert_float(rib_inner).is_equal_approx(RIB_INNER_ABS_Z, EPS)
	for segment: String in SEGMENTS:
		var pipes: Array[AABB] = _boxes(level, "Pipes", segment)
		assert_int(pipes.size()).is_equal(2)
		var signs_of_z: Array[float] = []
		for pipe: AABB in pipes:
			var span: Vector2 = PIPE_SPANS[segment] as Vector2
			assert_float(pipe.position.x).is_equal_approx(span.x, EPS)
			assert_float(pipe.end.x).is_equal_approx(span.y, EPS)
			assert_float(absf(pipe.get_center().z)).is_equal_approx(PIPE_CENTER_ABS_Z, EPS)
			var outer: float = maxf(absf(pipe.position.z), absf(pipe.end.z))
			assert_float(outer).is_equal_approx(PIPE_OUTER_ABS_Z, EPS)
			assert_float(rib_inner - outer).is_equal_approx(0.02, EPS)
			signs_of_z.append(signf(pipe.get_center().z))
		assert_float(signs_of_z[0] + signs_of_z[1]).is_equal_approx(0.0, EPS)


# Feature: ship-dressing, Requirement 5.6, 5.11 and 5.12: nine strips, 0.40 x 0.03 x 2.0 m
func test_threshold_and_header_strips() -> void:
	var level: Node3D = _load_level()
	var floor_xs: Array[float] = []
	var header_xs: Array[float] = []
	for segment: String in SEGMENTS:
		for box: AABB in _boxes(level, "Thresholds", segment):
			assert_float(box.size.x).is_equal_approx(STRIP_SIZE.x, EPS)
			assert_float(box.size.y).is_equal_approx(STRIP_SIZE.y, EPS)
			assert_float(box.size.z).is_equal_approx(STRIP_SIZE.z, EPS)
			assert_float(box.get_center().z).is_equal_approx(0.0, EPS)
			if box.position.y < 1.0:
				assert_float(box.position.y).is_equal_approx(FLOOR_STRIP_Y[0], EPS)
				assert_float(box.end.y).is_equal_approx(FLOOR_STRIP_Y[1], EPS)
				floor_xs.append(box.get_center().x)
			else:
				assert_float(box.position.y).is_equal_approx(HEADER_STRIP_Y[0], EPS)
				assert_float(box.end.y).is_equal_approx(HEADER_STRIP_Y[1], EPS)
				header_xs.append(box.get_center().x)
	_assert_xs(floor_xs, FLOOR_STRIP_XS)
	_assert_xs(header_xs, HEADER_STRIP_XS)


# Feature: ship-dressing, Requirement 7.1 to 7.5: one slanted EXIT sign in C, no CREW or DECK signs
func test_sign_set() -> void:
	var level: Node3D = _load_level()
	var total: int = 0
	for segment: String in SEGMENTS:
		var signs: Array[MeshInstance3D] = _sign_nodes(level, segment)
		total += signs.size()
		if segment != "C":
			assert_int(signs.size()).is_equal(0)
			continue
		assert_int(signs.size()).is_equal(1)
		var sign_mesh: MeshInstance3D = signs[0]
		assert_str(String(sign_mesh.name)).is_equal("Sign_Exit_77")
		assert_float(sign_mesh.position.x).is_greater_equal(EXIT_SIGN_X_RANGE.x)
		assert_float(sign_mesh.position.x).is_less_equal(EXIT_SIGN_X_RANGE.y)
		var basis: Basis = _chain_transform(sign_mesh, level).basis
		var tilt_deg: float = rad_to_deg(atan2(basis.x.y, basis.x.x))
		assert_float(tilt_deg).is_equal_approx(SIGN_TILT_DEG, SIGN_TILT_TOLERANCE_DEG)
		assert_float(basis.x.x).is_greater(0.0)
	assert_int(total).is_equal(1)
	var nodes: Array[Node] = []
	_walk(level, nodes)
	for node: Node in nodes:
		var node_name: String = String(node.name)
		assert_bool(node_name.begins_with("Sign_Crew")).is_false()
		assert_bool(node_name.begins_with("Sign_Deck")).is_false()


# Feature: ship-dressing, Requirement 7.7 and 7.11: each sign is 0.10 m from every rib and
# outside the Hold_Liner x range
func test_sign_clearance_from_ribs_and_hold_liner() -> void:
	var level: Node3D = _load_level()
	var ribs: Array[AABB] = _all_rib_boxes(level)
	for segment: String in SEGMENTS:
		for sign_mesh: MeshInstance3D in _sign_nodes(level, segment):
			var box: AABB = _sign_box(level, sign_mesh)
			assert_float(box.size.x).is_less_equal(2.1)
			assert_float(box.position.x).is_equal_approx(SIGN_BOX_X.x, SIGN_BOX_X_TOLERANCE)
			assert_float(box.end.x).is_equal_approx(SIGN_BOX_X.y, SIGN_BOX_X_TOLERANCE)
			assert_float(box.position.y).is_greater_equal(SIGN_BOX_Y_BOUNDS.x)
			assert_float(box.end.y).is_less_equal(SIGN_BOX_Y_BOUNDS.y)
			assert_float(box.end.y).is_less(PIPE_MIN_Y)
			var min_gap: float = INF
			for rib: AABB in ribs:
				var gap: float = maxf(box.position.x - rib.end.x, rib.position.x - box.end.x)
				assert_float(gap).is_greater_equal(SIGN_RIB_MIN_GAP)
				min_gap = minf(min_gap, gap)
			assert_float(min_gap).is_equal_approx(SIGN_RIB_EXPECTED_GAP, SIGN_RIB_GAP_TOLERANCE)
			var outside: bool = box.end.x <= HOLD_LINER_X.x or box.position.x >= HOLD_LINER_X.y
			assert_bool(outside).is_true()


# Feature: ship-dressing, Requirement 8.1 and 8.2: six boxes per lamp, AABB y 2.72 to 3.00,
# at most 0.6 m (expected 0.22 m) from the paired light
func test_lamp_boxes_and_light_distance() -> void:
	var level: Node3D = _load_level()
	var lamp_boxes: Array[AABB] = []
	for segment: String in SEGMENTS:
		lamp_boxes.append_array(_boxes(level, "Lamps", segment))
	var lights: Array[Dictionary] = _lights(level)
	for lamp_x: float in LAMP_XS:
		var parts: Array[AABB] = []
		for box: AABB in lamp_boxes:
			if absf(box.get_center().x - lamp_x) < 0.2:
				parts.append(box)
		assert_int(parts.size()).is_equal(LAMP_BOXES)
		var lamp: AABB = _union(parts)
		assert_float(lamp.position.y).is_equal_approx(LAMP_Y.x, EPS)
		assert_float(lamp.end.y).is_equal_approx(LAMP_Y.y, EPS)
		var paired: Dictionary = {}
		for light: Dictionary in lights:
			if absf((light["pos"] as Vector3).x - lamp_x) < EPS:
				paired = light
		assert_bool(paired.is_empty()).is_false()
		var distance: float = _distance_to_aabb(paired["pos"] as Vector3, lamp)
		assert_float(distance).is_less_equal(LAMP_MAX_DISTANCE)
		assert_float(distance).is_equal_approx(LAMP_EXPECTED_DISTANCE, EPS)
	assert_int(lamp_boxes.size()).is_equal(LAMP_XS.size() * LAMP_BOXES)
