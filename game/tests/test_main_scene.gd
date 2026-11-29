# Feature: web-export-and-addon-release, Req 24.1 to 24.4: project.godot names the Day 1
# scene as the main scene, and that scene exists, loads and instantiates. The node is never
# added to the tree. A headless run proves nothing about shaders (dummy renderer).
extends GdUnitTestSuite

const PROJECT_PATH: String = "res://project.godot"
const EXPECTED_SCENE: String = "res://lost_souls/level/day1_scene.tscn"

var _project: ConfigFile


func before_test() -> void:
	_project = ConfigFile.new()
	var file: FileAccess = FileAccess.open(PROJECT_PATH, FileAccess.READ)
	if file == null:
		file = FileAccess.open(ProjectSettings.globalize_path(PROJECT_PATH), FileAccess.READ)
	if file == null:
		return
	var text: String = file.get_as_text()
	file.close()
	_project.parse(text)


func _main_scene() -> Variant:
	return _project.get_value("application", "run/main_scene", null)


func test_project_file_has_application_section() -> void:
	(
		assert_bool(_project.has_section("application"))
		. override_failure_message("project.godot is missing or has no [application] section")
		. is_true()
	)


func test_run_main_scene_is_set() -> void:
	(
		assert_bool(_project.has_section_key("application", "run/main_scene"))
		. override_failure_message("application/run/main_scene is absent from project.godot")
		. is_true()
	)


func test_run_main_scene_equals_day1_scene() -> void:
	var actual: Variant = _main_scene()
	(
		assert_that(actual)
		. override_failure_message(
			"application/run/main_scene expected %s but was %s" % [EXPECTED_SCENE, str(actual)]
		)
		. is_equal(EXPECTED_SCENE)
	)


func test_main_scene_file_exists() -> void:
	(
		assert_bool(ResourceLoader.exists(EXPECTED_SCENE))
		. override_failure_message("main scene file does not exist: %s" % EXPECTED_SCENE)
		. is_true()
	)


func test_main_scene_loads_as_packed_scene() -> void:
	var res: Resource = load(EXPECTED_SCENE)
	(
		assert_bool(res is PackedScene)
		. override_failure_message("%s did not load as a PackedScene" % EXPECTED_SCENE)
		. is_true()
	)


func test_main_scene_instantiates_and_frees() -> void:
	var packed: PackedScene = load(EXPECTED_SCENE) as PackedScene
	(
		assert_object(packed)
		. override_failure_message("%s did not load as a PackedScene" % EXPECTED_SCENE)
		. is_not_null()
	)
	if packed == null:
		return
	var node: Node = packed.instantiate()
	(
		assert_object(node)
		. override_failure_message("%s instantiated to null" % EXPECTED_SCENE)
		. is_not_null()
	)
	if node != null:
		node.free()
