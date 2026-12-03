# Feature: prologue-sound -- the deck shot scene (Task 14.9, Group I, Req 16, 18.2, 18.3, 21.2).
# Triangles come from the real mesh arrays. Tests assert relations; the table is the one in the
# design (deck 24, rail 108, wall 12, props 120, sheets 8, spray 16, foam 32, sea 74 = 394).
extends GdUnitTestSuite

const SHOT_SCENE: PackedScene = preload("res://lost_souls/level/deck_shot.tscn")
const SURFACE_SHADER_PATH: String = "res://addons/ps1_resurrect/shaders/ps1_surface.gdshader"
const SHOT_SCRIPT_PATH: String = "res://lost_souls/level/deck_shot.gd"
const SHADER_DIRS: Array[String] = ["res://lost_souls", "res://addons/ps1_resurrect/shaders"]
## The .gdshader files that existed before the deck shot was added.
const KNOWN_SHADERS: PackedStringArray = [
	"res://addons/ps1_resurrect/shaders/ps1_post.gdshader",
	"res://addons/ps1_resurrect/shaders/ps1_surface.gdshader",
	"res://addons/ps1_resurrect/shaders/ps1_surface_pixel_lit.gdshader",
	"res://lost_souls/level/ps1_ship_surface.gdshader",
]
const GROUP_COUNTS: Dictionary = {
	"deck": 24,
	"rail": 108,
	"wall": 12,
	"props": 120,
	"sheets": 8,
	"spray": 16,
	"foam": 32,
	"sea": 74,
}
const GROUP_SUM: int = 394
const SAMPLE_COUNT: int = 25
const EYE_HEIGHT_M: float = 1.6
const EPS: float = 0.0001
const FORBIDDEN_SCRIPT_WORDS: PackedStringArray = [
	"create_tween", "Tween", "Timer", "AnimationPlayer", "Input."
]
const FORBIDDEN_NODE_WORDS: PackedStringArray = ["player", "hud"]


func _make_shot() -> DeckShot:
	var viewport: SubViewport = auto_free(SubViewport.new()) as SubViewport
	add_child(viewport)
	var shot: DeckShot = SHOT_SCENE.instantiate() as DeckShot
	viewport.add_child(shot)
	return shot


func _sample_time(k: int) -> float:
	return DeckMath.DURATION_S * float(k) / float(SAMPLE_COUNT - 1)


func _meshes(root: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		found.append(node as MeshInstance3D)
	return found


func _shader_files(dir_path: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for sub: String in DirAccess.get_directories_at(dir_path):
		found.append_array(_shader_files(dir_path.path_join(sub)))
	for file: String in DirAccess.get_files_at(dir_path):
		if file.ends_with(".gdshader"):
			found.append(dir_path.path_join(file))
	return found


func test_deck_shot_is_within_the_cap_and_matches_the_table() -> void:
	var shot: DeckShot = _make_shot()
	var counts: Dictionary = shot.triangle_counts()
	assert_int(shot.triangle_total()).is_less_equal(DeckShot.MAX_TRIANGLES)
	assert_int(counts.size()).is_equal(GROUP_COUNTS.size())
	for key: String in GROUP_COUNTS:
		assert_int(int(counts[key])).is_equal(int(GROUP_COUNTS[key]))
	assert_int(shot.triangle_total()).is_equal(GROUP_SUM)


func test_every_mesh_uses_ps1_surface_except_the_sea() -> void:
	var shot: DeckShot = _make_shot()
	var sea: Node = shot.get_node("Sea")
	var checked: int = 0
	for inst: MeshInstance3D in _meshes(shot):
		var mat: ShaderMaterial = inst.mesh.material as ShaderMaterial
		assert_object(mat).is_not_null()
		if sea.is_ancestor_of(inst):
			assert_str(mat.shader.resource_path).is_not_equal(SURFACE_SHADER_PATH)
			continue
		assert_str(mat.shader.resource_path).is_equal(SURFACE_SHADER_PATH)
		checked += 1
	assert_int(checked).is_greater(10)


func test_sea_uses_the_sea_shader_and_the_amplitude_rises() -> void:
	var shot: DeckShot = _make_shot()
	var plane: MeshInstance3D = shot.get_node("Sea/Sea") as MeshInstance3D
	var mat: ShaderMaterial = plane.mesh.material as ShaderMaterial
	assert_str(mat.shader.code).is_equal(SinkingShot.SEA_SHADER_CODE)
	assert_str(mat.shader.code).contains("cull_disabled")
	var previous: float = -1.0
	for k: int in range(SAMPLE_COUNT):
		shot.set_time(_sample_time(k))
		var amp: float = mat.get_shader_parameter("wave_amp") as float
		assert_float(amp).is_greater_equal(previous - EPS)
		assert_float(amp).is_equal_approx(DeckMath.wave_amplitude(_sample_time(k)), EPS)
		previous = amp
	shot.set_time(0.0)
	var start: float = mat.get_shader_parameter("wave_amp") as float
	assert_float(previous).is_greater(start)


func test_sheets_grow_and_spray_follows_the_envelope() -> void:
	var shot: DeckShot = _make_shot()
	var last_extent: Array[float] = []
	last_extent.resize(DeckMath.SHEET_COUNT)
	last_extent.fill(0.0)
	for k: int in range(SAMPLE_COUNT):
		var t: float = _sample_time(k)
		shot.set_time(t)
		for i: int in range(DeckMath.SHEET_COUNT):
			var extent: float = shot.sheet_node(i).basis.get_scale().y
			assert_float(extent).is_greater_equal(last_extent[i] - EPS)
			last_extent[i] = extent
		for i: int in range(DeckMath.SPRAY_COUNT):
			var size: float = shot.spray_node(i).basis.get_scale().x
			assert_float(size).is_less_equal(
				DeckMath.spray_envelope(t) * DeckShot.SPRAY_SIZE_M + 0.01
			)
	for i: int in range(DeckMath.SHEET_COUNT):
		assert_float(last_extent[i]).is_equal_approx(DeckMath.SHEET_END_EXTENT_M[i], 0.01)


func test_sea_lightens_and_foam_follows_the_swell() -> void:
	var shot: DeckShot = _make_shot()
	var plane: MeshInstance3D = shot.get_node("Sea/Sea") as MeshInstance3D
	var mat: ShaderMaterial = plane.mesh.material as ShaderMaterial
	shot.set_time(0.0)
	var start: Color = mat.get_shader_parameter("albedo_color") as Color
	shot.set_time(DeckMath.DURATION_S)
	var end: Color = mat.get_shader_parameter("albedo_color") as Color
	assert_float(end.get_luminance()).is_greater(start.get_luminance())
	assert_float(start.get_luminance()).is_greater(0.2)
	for i: int in range(DeckMath.FOAM_COUNT):
		var size: float = shot.foam_node(i).basis.get_scale().x
		var want: float = maxf(DeckMath.foam_scale(i, DeckMath.DURATION_S), 0.001)
		assert_float(size).is_equal_approx(want, 0.01)


func test_camera_is_at_eye_height_and_sways() -> void:
	var shot: DeckShot = _make_shot()
	var early: float = 0.0
	var late: float = 0.0
	for k: int in range(SAMPLE_COUNT * 4):
		var t: float = DeckMath.DURATION_S * float(k) / float(SAMPLE_COUNT * 4 - 1)
		shot.set_time(t)
		assert_float(shot.camera().position.y).is_equal_approx(EYE_HEIGHT_M, EPS)
		var tilt: float = absf(shot.camera().basis.x.y)
		if t <= DeckMath.DURATION_S * 0.25:
			early = maxf(early, tilt)
		elif t >= DeckMath.DURATION_S * 0.75:
			late = maxf(late, tilt)
	assert_float(late).is_greater(early)
	assert_float(late).is_greater(0.0)
	assert_float(late).is_less_equal(sin(DeckMath.SWAY_MAX_RAD) + EPS)


func test_rain_layer_is_at_full_strength_from_t_zero_to_the_cut() -> void:
	var shot: DeckShot = _make_shot()
	var rain: RainLayer = shot.rain_layer()
	assert_object(rain).is_not_null()
	assert_bool(shot.is_ancestor_of(rain)).is_true()
	for k: int in range(SAMPLE_COUNT):
		var t: float = _sample_time(k)
		shot.set_time(t)
		assert_bool(rain.visible).is_true()
		assert_float(rain.strength()).is_equal_approx(1.0, EPS)
	shot.set_time(0.0)
	assert_float(rain.strength()).is_equal_approx(1.0, EPS)


func test_no_new_shader_file_and_no_tween() -> void:
	var source: String = FileAccess.get_file_as_string(SHOT_SCRIPT_PATH)
	assert_str(source).is_not_empty()
	for word: String in FORBIDDEN_SCRIPT_WORDS:
		assert_bool(source.contains(word)).is_false()
	var found: PackedStringArray = PackedStringArray()
	for dir_path: String in SHADER_DIRS:
		found.append_array(_shader_files(dir_path))
	found.sort()
	var known: PackedStringArray = KNOWN_SHADERS.duplicate()
	known.sort()
	assert_array(Array(found)).is_equal(Array(known))


func test_no_player_and_no_hud_nodes() -> void:
	var shot: DeckShot = _make_shot()
	var rain: Node = shot.rain_layer()
	for node: Node in shot.find_children("*", "", true, false):
		var lowered: String = String(node.name).to_lower()
		for word: String in FORBIDDEN_NODE_WORDS:
			assert_bool(lowered.contains(word)).is_false()
		assert_bool(node is CharacterBody3D).is_false()
		assert_bool(node is AnimationPlayer).is_false()
		assert_bool(node is Timer).is_false()
		if node is Control:
			assert_bool(rain.is_ancestor_of(node)).is_true()
	assert_bool(shot.is_in_group("player")).is_false()
