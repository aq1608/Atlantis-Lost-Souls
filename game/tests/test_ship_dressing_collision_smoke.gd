# Feature: ship-dressing, headless collision regression (Task 6.8, design group 12).
# The 70 CollisionShape3D nodes under the nine StaticBody3D nodes, and the gameplay nodes of the
# level, must equal the table recorded from the level at commit 17d42ba. Dressing never touches
# them.
# Row format: path|transform|key=value;key=value. The transform is an origin (3 numbers, identity
# basis) or a full Transform3D (12 numbers). Keys are listed in PROP_KEYS and special-cased below.
extends "res://tests/stalker_smoke_base.gd"
const LEVEL_PATH := "res://lost_souls/level/day1_level.tscn"
const EXIT_DOOR_SCRIPT := "res://lost_souls/level/exit_door.gd"
const BODY_COUNT := 9
const COLLISION_COUNT := 70
const EPSILON := 0.0001
const BODIES: Array[String] = [
	"Seg_Corridor_A",
	"Seg_Corridor_B",
	"Seg_Corridor_C",
	"Room_Atrium",
	"Room_Crew",
	"ExitChamber",
	"SideRoom_Cabin",
	"SideRoom_Galley",
	"SideRoom_Hold"
]
## Short row keys mapped to the node property they read.
const PROP_KEYS: Dictionary = {
	"lc": "light_color",
	"le": "light_energy",
	"rg": "omni_range",
	"at": "omni_attenuation",
	"sh": "shadow_enabled",
	"vol": "volume_db",
	"un": "unit_size",
	"md": "max_distance",
	"bus": "bus",
	"ly": "collision_layer",
	"mk": "collision_mask",
	"mon": "monitoring",
	"mbl": "monitorable",
}
## Recorded from 17d42ba: the 70 collision shapes (sz is the BoxShape3D size).
const COLLISION_ROWS: Array[String] = [
	"Seg_Corridor_A/FloorCollision|7.5,-0.1,0|sz=15.4,0.2,2.8",
	"Seg_Corridor_A/CeilingCollision|7.5,3.1,0|sz=15.4,0.2,2.8",
	"Seg_Corridor_A/Wall_z00Collision|7.5,1.5,-1.3|sz=15.4,3,0.2",
	"Seg_Corridor_A/Wall_z10Collision|7.5,1.5,1.3|sz=15.4,3,0.2",
	"Seg_Corridor_A/Wall_x00Collision|-0.1,1.5,0|sz=0.2,3,2.4",
	"Seg_Corridor_A/Wall_x10Collision|15.1,1.5,-1.1|sz=0.2,3,0.2",
	"Seg_Corridor_A/Wall_x11Collision|15.1,1.5,1.1|sz=0.2,3,0.2",
	"Room_Atrium/FloorCollision|21,-0.1,0|sz=12.4,0.2,10.4",
	"Room_Atrium/CeilingCollision|21,3.1,0|sz=12.4,0.2,10.4",
	"Room_Atrium/Wall_z00Collision|21,1.5,-5.1|sz=12.4,3,0.2",
	"Room_Atrium/Wall_z10Collision|17.5,1.5,5.1|sz=5.4,3,0.2",
	"Room_Atrium/Wall_z11Collision|24.5,1.5,5.1|sz=5.4,3,0.2",
	"Room_Atrium/Wall_x00Collision|14.9,1.5,-3|sz=0.2,3,4",
	"Room_Atrium/Wall_x01Collision|14.9,1.5,3|sz=0.2,3,4",
	"Room_Atrium/Wall_x10Collision|27.1,1.5,-3|sz=0.2,3,4",
	"Room_Atrium/Wall_x11Collision|27.1,1.5,3|sz=0.2,3,4",
	"Seg_Corridor_B/FloorCollision|37,-0.1,0|sz=20.4,0.2,2.8",
	"Seg_Corridor_B/CeilingCollision|37,3.1,0|sz=20.4,0.2,2.8",
	"Seg_Corridor_B/Wall_z00Collision|37,1.5,-1.3|sz=20.4,3,0.2",
	"Seg_Corridor_B/Wall_z10Collision|37,1.5,1.3|sz=20.4,3,0.2",
	"Seg_Corridor_B/Wall_x00Collision|26.9,1.5,-1.1|sz=0.2,3,0.2",
	"Seg_Corridor_B/Wall_x01Collision|26.9,1.5,1.1|sz=0.2,3,0.2",
	"Seg_Corridor_B/Wall_x10Collision|47.1,1.5,-1.1|sz=0.2,3,0.2",
	"Seg_Corridor_B/Wall_x11Collision|47.1,1.5,1.1|sz=0.2,3,0.2",
	"Room_Crew/FloorCollision|52,-0.1,0|sz=10.4,0.2,8.4",
	"Room_Crew/CeilingCollision|52,3.1,0|sz=10.4,0.2,8.4",
	"Room_Crew/Wall_z00Collision|52,1.5,-4.1|sz=10.4,3,0.2",
	"Room_Crew/Wall_z10Collision|49,1.5,4.1|sz=4.4,3,0.2",
	"Room_Crew/Wall_z11Collision|55,1.5,4.1|sz=4.4,3,0.2",
	"Room_Crew/Wall_x00Collision|46.9,1.5,-2.5|sz=0.2,3,3",
	"Room_Crew/Wall_x01Collision|46.9,1.5,2.5|sz=0.2,3,3",
	"Room_Crew/Wall_x10Collision|57.1,1.5,-2.5|sz=0.2,3,3",
	"Room_Crew/Wall_x11Collision|57.1,1.5,2.5|sz=0.2,3,3",
	"Seg_Corridor_C/FloorCollision|69.5,-0.1,0|sz=25.4,0.2,2.8",
	"Seg_Corridor_C/CeilingCollision|69.5,3.1,0|sz=25.4,0.2,2.8",
	"Seg_Corridor_C/Wall_z00Collision|62,1.5,-1.3|sz=10.4,3,0.2",
	"Seg_Corridor_C/Wall_z01Collision|75.5,1.5,-1.3|sz=13.4,3,0.2",
	"Seg_Corridor_C/Wall_z10Collision|69.5,1.5,1.3|sz=25.4,3,0.2",
	"Seg_Corridor_C/Wall_x00Collision|56.9,1.5,-1.1|sz=0.2,3,0.2",
	"Seg_Corridor_C/Wall_x01Collision|56.9,1.5,1.1|sz=0.2,3,0.2",
	"Seg_Corridor_C/Wall_x10Collision|82.1,1.5,-1.1|sz=0.2,3,0.2",
	"Seg_Corridor_C/Wall_x11Collision|82.1,1.5,1.1|sz=0.2,3,0.2",
	"ExitChamber/FloorCollision|86,-0.1,0|sz=8.4,0.2,6.4",
	"ExitChamber/CeilingCollision|86,3.1,0|sz=8.4,0.2,6.4",
	"ExitChamber/Wall_z00Collision|86,1.5,-3.1|sz=8.4,3,0.2",
	"ExitChamber/Wall_z10Collision|86,1.5,3.1|sz=8.4,3,0.2",
	"ExitChamber/Wall_x00Collision|81.9,1.5,-2|sz=0.2,3,2",
	"ExitChamber/Wall_x01Collision|81.9,1.5,2|sz=0.2,3,2",
	"ExitChamber/Wall_x10Collision|90.1,1.5,0|sz=0.2,3,6",
	"SideRoom_Cabin/FloorCollision|21,-0.1,8|sz=6.4,0.2,6.4",
	"SideRoom_Cabin/CeilingCollision|21,3.1,8|sz=6.4,0.2,6.4",
	"SideRoom_Cabin/Wall_z00Collision|19,1.5,4.9|sz=2.4,3,0.2",
	"SideRoom_Cabin/Wall_z01Collision|23,1.5,4.9|sz=2.4,3,0.2",
	"SideRoom_Cabin/Wall_z10Collision|21,1.5,11.1|sz=6.4,3,0.2",
	"SideRoom_Cabin/Wall_x00Collision|17.9,1.5,8|sz=0.2,3,6",
	"SideRoom_Cabin/Wall_x10Collision|24.1,1.5,8|sz=0.2,3,6",
	"SideRoom_Galley/FloorCollision|52,-0.1,7|sz=6.4,0.2,6.4",
	"SideRoom_Galley/CeilingCollision|52,3.1,7|sz=6.4,0.2,6.4",
	"SideRoom_Galley/Wall_z00Collision|50,1.5,3.9|sz=2.4,3,0.2",
	"SideRoom_Galley/Wall_z01Collision|54,1.5,3.9|sz=2.4,3,0.2",
	"SideRoom_Galley/Wall_z10Collision|52,1.5,10.1|sz=6.4,3,0.2",
	"SideRoom_Galley/Wall_x00Collision|48.9,1.5,7|sz=0.2,3,6",
	"SideRoom_Galley/Wall_x10Collision|55.1,1.5,7|sz=0.2,3,6",
	"SideRoom_Hold/FloorCollision|68,-0.1,-4.1|sz=8.4,0.2,6.2",
	"SideRoom_Hold/CeilingCollision|68,3.1,-4.1|sz=8.4,0.2,6.2",
	"SideRoom_Hold/Wall_z00Collision|68,1.5,-7.1|sz=8.4,3,0.2",
	"SideRoom_Hold/Wall_z10Collision|65.5,1.5,-1.1|sz=3.4,3,0.2",
	"SideRoom_Hold/Wall_z11Collision|70.5,1.5,-1.1|sz=3.4,3,0.2",
	"SideRoom_Hold/Wall_x00Collision|63.9,1.5,-4.1|sz=0.2,3,5.8",
	"SideRoom_Hold/Wall_x10Collision|72.1,1.5,-4.1|sz=0.2,3,5.8",
]
## Recorded from 17d42ba: markers, lights, door, zones, clue and audio emitters (ms is the BoxMesh
## size, sz the BoxShape3D size, g the sorted group list).
const GAMEPLAY_ROWS: Array[String] = [
	"SpawnPoint|0,0,-1,0,1,0,1,0,0,2,0.9,0|",
	"Lights/Omni_CorridorA|7.5,2.5,0|lc=0.74,0.82,0.95,1;le=0.9;rg=9;at=1.5",
	"Lights/Omni_AtriumW|18,2.5,0|lc=0.74,0.82,0.95,1;le=0.85;rg=8;at=1.5",
	"Lights/Omni_AtriumE|24,2.5,0|lc=0.74,0.82,0.95,1;le=0.85;rg=8;at=1.5",
	"Lights/Omni_CorridorB1|32,2.5,0|lc=0.72,0.8,0.92,1;le=0.9;rg=9;at=1.5",
	"Lights/Omni_CorridorB2|42,2.5,0|lc=0.72,0.8,0.92,1;le=0.9;rg=9;at=1.5",
	"Lights/Omni_Crew|52,2.5,0|lc=0.78,0.82,0.9,1;le=1;rg=9;at=1.5",
	"Lights/Omni_CorridorC1|63,2.5,0|lc=0.72,0.8,0.92,1;le=0.9;rg=9;at=1.5",
	"Lights/Omni_CorridorC2|77,2.5,0|lc=0.72,0.8,0.92,1;le=0.9;rg=9;at=1.5",
	"Lights/Omni_Exit|86,2.5,0|lc=0.8,0.8,0.88,1;le=0.9;rg=8;at=1.5",
	"ClueObject|0.994522,0.104528,0,-0.104528,0.994522,0,0,0,1,52,1.3,-3.96|g=clue",
	"Lights/Omni_ClueLamp|52,2.3,-3.3|lc=1,0.82,0.55,1;le=1.2;rg=3;at=1.5",
	"ExitZone|86,1.5,0|ly=0;mk=1;mon=true;mbl=false;g=exit_zone",
	"ExitZone/ExitZoneShape|0,0,0|sz=8,3,6",
	"AtriumTrigger|16,1.5,0|ly=0;mk=1;mon=true;mbl=false;g=atrium_trigger",
	"AtriumTrigger/AtriumTriggerShape|0,0,0|sz=2,3,2.4",
	"StalkerPlaceholder|38,0,1|",
	"StalkerPlaceholder/StalkerStepEmitter|0,1,0|vol=12;un=6;md=40;bus=SFX;g=stalker_step_emitter",
	"AudioEmitters/Drip_CorridorA|5,2.7,-0.8|un=2;md=14;bus=Ambience;g=drip_emitter",
	"AudioEmitters/Drip_CorridorB1|31,2.7,0.8|un=2;md=14;bus=Ambience;g=drip_emitter",
	"AudioEmitters/Drip_CorridorB2|44,2.7,-0.8|un=2;md=14;bus=Ambience;g=drip_emitter",
	"AudioEmitters/Drip_CorridorC|68,2.7,0.8|un=2;md=14;bus=Ambience;g=drip_emitter",
	"Spawn_B1|29,0,0|g=stalker_first_spawn,stalker_spawn",
	"Spawn_B2|36,0,0|g=stalker_spawn",
	"Spawn_C1|62,0,0|g=stalker_spawn",
	"Spawn_C2|70,0,0|g=stalker_spawn",
	"Spawn_C3|78,0,0|g=stalker_spawn",
	"ExitDoor|82,0,0|g=exit_door",
	"ExitDoor/Slab|0,4,0|ms=0.3,3,2.2",
	"ExitDoor/Slab/HazardBand|0,-1.4,0|ms=0.32,0.2,2.22",
	"ExitDoor/Frame|0,0,0|",
	"ExitDoor/Frame/JambL|-0.45,1.375,-1.15|ms=0.5,2.75,0.3",
	"ExitDoor/Frame/JambR|-0.45,1.375,1.15|ms=0.5,2.75,0.3",
	"ExitDoor/Frame/Lintel|-0.45,2.875,0|ms=0.5,0.25,2.6",
	"ExitDoor/DoorLamp|-0.6,2.6,0|lc=1,0.1,0.05,1;le=1;rg=5;at=1.5;sh=false",
	"ExitDoor/CloseEmitter|0,1.5,0|vol=0;un=6;md=40;bus=SFX",
	"ExitDoor/BangEmitter|-0.5,1.5,0|vol=6;un=6;md=40;bus=SFX",
]


# ==================================================================================================
# Tests
# ==================================================================================================
func test_nine_bodies_hold_exactly_seventy_collision_shapes() -> void:
	var level: Node = _load_level()
	var total: int = 0
	for body_name: String in BODIES:
		var body: StaticBody3D = level.get_node_or_null(body_name) as StaticBody3D
		assert_object(body).is_not_null()
		total += _shapes_under(body).size()
	assert_int(total).is_equal(COLLISION_COUNT)
	assert_int(COLLISION_ROWS.size()).is_equal(COLLISION_COUNT)
	assert_int(BODIES.size()).is_equal(BODY_COUNT)


func test_every_collision_shape_matches_the_recorded_table() -> void:
	var level: Node = _load_level()
	var mismatches: Array[String] = _mismatches(level, COLLISION_ROWS)
	assert_array(mismatches).is_empty()


func test_bodies_hold_no_collision_shape_outside_the_table() -> void:
	var level: Node = _load_level()
	var known: Dictionary = {}
	for row: String in COLLISION_ROWS:
		known[row.split("|")[0]] = true
	var extras: Array[String] = []
	for body_name: String in BODIES:
		var body: StaticBody3D = level.get_node(body_name) as StaticBody3D
		for shape: CollisionShape3D in _shapes_under(body):
			var path: String = str(level.get_path_to(shape))
			if not known.has(path):
				extras.append(path)
	assert_array(extras).is_empty()


func test_gameplay_nodes_keep_transforms_and_properties() -> void:
	var level: Node = _load_level()
	var mismatches: Array[String] = _mismatches(level, GAMEPLAY_ROWS)
	assert_array(mismatches).is_empty()


func test_exit_door_keeps_its_script_and_group() -> void:
	var level: Node = _load_level()
	var door: Node = level.get_node("ExitDoor")
	var script: Script = door.get_script() as Script
	assert_object(script).is_not_null()
	assert_str(script.resource_path).is_equal(EXIT_DOOR_SCRIPT)
	assert_bool(door.is_in_group(&"exit_door")).is_true()
	assert_object(door.get_node_or_null("Slab/HazardBand")).is_not_null()
	assert_object(door.get_node_or_null("Frame/JambL")).is_not_null()
	assert_object(door.get_node_or_null("DoorLamp")).is_not_null()


# ==================================================================================================
# Helpers
# ==================================================================================================
func _load_level() -> Node:
	var packed: PackedScene = load(LEVEL_PATH) as PackedScene
	assert_object(packed).is_not_null()
	var level: Node = auto_free(packed.instantiate()) as Node
	add_child(level)
	return level


func _shapes_under(body: Node) -> Array[CollisionShape3D]:
	var result: Array[CollisionShape3D] = []
	for child: Node in body.get_children():
		var shape: CollisionShape3D = child as CollisionShape3D
		if shape != null:
			result.append(shape)
	return result


func _mismatches(level: Node, rows: Array[String]) -> Array[String]:
	var result: Array[String] = []
	for row: String in rows:
		var problem: String = _check_row(level, row)
		if problem != "":
			result.append(problem)
	return result


## Empty string when the node matches the row, else a one-line description of the first mismatch.
func _check_row(level: Node, row: String) -> String:
	var parts: PackedStringArray = row.split("|")
	var node: Node3D = level.get_node_or_null(parts[0]) as Node3D
	if node == null:
		return "%s: missing" % parts[0]
	if not _transform_of(parts[1]).is_equal_approx(node.transform):
		return "%s: transform differs" % parts[0]
	for pair: String in parts[2].split(";", false):
		var kv: PackedStringArray = pair.split("=", true, 1)
		if not _matches(kv[1], _read(node, kv[0])):
			return "%s: %s differs" % [parts[0], kv[0]]
	return ""


func _transform_of(text: String) -> Transform3D:
	var values: PackedFloat64Array = text.split_floats(",")
	if values.size() == 3:
		return Transform3D(Basis.IDENTITY, Vector3(values[0], values[1], values[2]))
	var parsed: Variant = str_to_var("Transform3D(" + text + ")")
	return parsed as Transform3D


## Read the value a row key names. Unknown keys return null, which never matches.
func _read(node: Node3D, key: String) -> Variant:
	match key:
		"sz":
			return ((node as CollisionShape3D).shape as BoxShape3D).size
		"ms":
			return ((node as MeshInstance3D).mesh as BoxMesh).size
		"g":
			return _public_groups(node)
	if PROP_KEYS.has(key):
		return node.get(PROP_KEYS[key] as String)
	return null


func _public_groups(node: Node) -> String:
	var names: Array[String] = []
	for group: StringName in node.get_groups():
		if not str(group).begins_with("_"):
			names.append(str(group))
	names.sort()
	return ",".join(names)


func _matches(expected: String, actual: Variant) -> bool:
	if actual == null:
		return false
	if actual is String or actual is StringName or actual is bool:
		return str(actual) == expected
	var want: PackedFloat64Array = expected.split_floats(",")
	var got: PackedFloat64Array = _floats_of(actual)
	if want.size() != got.size():
		return false
	for i: int in range(want.size()):
		if absf(want[i] - got[i]) > EPSILON:
			return false
	return true


func _floats_of(value: Variant) -> PackedFloat64Array:
	if value is Vector3:
		var v: Vector3 = value as Vector3
		return PackedFloat64Array([v.x, v.y, v.z])
	if value is Color:
		var c: Color = value as Color
		return PackedFloat64Array([c.r, c.g, c.b, c.a])
	return PackedFloat64Array([float(value)])
