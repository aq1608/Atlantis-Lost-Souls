# Feature: web-export-and-addon-release, Req 1.1 to 1.5, 1.7, 6.1: the committed Web preset
# and the project settings stay single-threaded, Compatibility, and without window stretch.
# Reads game/export_presets.cfg and game/project.godot as text; no scene is needed.
extends GdUnitTestSuite

const PRESET_PATH: String = "res://export_presets.cfg"
const PROJECT_PATH: String = "res://project.godot"
const PRESET: String = "preset.0"
const OPTIONS: String = "preset.0.options"
const EXCLUDES: PackedStringArray = [
	"tests/*",
	"addons/gdUnit4/*",
	"reports/*",
	"addons/ps1_resurrect/demo/*",
	"*.md",
]

var _presets: ConfigFile
var _project: ConfigFile


func before_test() -> void:
	_presets = _load_cfg(PRESET_PATH)
	_project = _load_cfg(PROJECT_PATH)


## Reads a config file as text and parses it. res:// is tried first, then the real path.
func _load_cfg(path: String) -> ConfigFile:
	var cfg: ConfigFile = ConfigFile.new()
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		file = FileAccess.open(ProjectSettings.globalize_path(path), FileAccess.READ)
	if file == null:
		return cfg
	var text: String = file.get_as_text()
	file.close()
	cfg.parse(text)
	return cfg


func _val(cfg: ConfigFile, section: String, key: String) -> Variant:
	return cfg.get_value(section, key, null)


func _check(cfg: ConfigFile, section: String, key: String, expected: Variant) -> void:
	var actual: Variant = _val(cfg, section, key)
	assert_that(actual).override_failure_message(
		"%s/%s expected %s but was %s" % [section, key, str(expected), str(actual)]
	).is_equal(expected)


func test_files_parse() -> void:
	assert_bool(_presets.has_section(PRESET)).override_failure_message(
		"export_presets.cfg is missing or has no [preset.0]"
	).is_true()
	assert_bool(_project.has_section("rendering")).override_failure_message(
		"project.godot is missing or has no [rendering]"
	).is_true()


func test_preset_identity() -> void:
	_check(_presets, PRESET, "name", "Web")
	_check(_presets, PRESET, "platform", "Web")


func test_preset_export_path() -> void:
	_check(_presets, PRESET, "export_path", "../build/web/index.html")


func test_preset_export_filter() -> void:
	_check(_presets, PRESET, "export_filter", "all_resources")


func test_preset_exclude_filter_holds_five_patterns() -> void:
	var raw: String = str(_val(_presets, PRESET, "exclude_filter"))
	var parts: PackedStringArray = raw.split(",", false)
	var found: PackedStringArray = PackedStringArray()
	for part: String in parts:
		found.append(part.strip_edges())
	for pattern: String in EXCLUDES:
		assert_bool(found.has(pattern)).override_failure_message(
			"preset.0/exclude_filter lacks pattern '%s' (has: %s)" % [pattern, raw]
		).is_true()


func test_threads_off() -> void:
	_check(_presets, OPTIONS, "variant/thread_support", false)


func test_extensions_off() -> void:
	_check(_presets, OPTIONS, "variant/extensions_support", false)


func test_canvas_resize_policy_adaptive() -> void:
	_check(_presets, OPTIONS, "html/canvas_resize_policy", 2)


func test_focus_canvas_on_start() -> void:
	_check(_presets, OPTIONS, "html/focus_canvas_on_start", true)


func test_pwa_disabled() -> void:
	_check(_presets, OPTIONS, "progressive_web_app/enabled", false)


func test_html_overrides_empty() -> void:
	_check(_presets, OPTIONS, "html/head_include", "")
	_check(_presets, OPTIONS, "html/custom_html_shell", "")
	_check(_presets, OPTIONS, "custom_template/debug", "")
	_check(_presets, OPTIONS, "custom_template/release", "")


func test_no_encryption() -> void:
	_check(_presets, PRESET, "encrypt_pck", false)
	_check(_presets, PRESET, "encryption_include_filters", "")
	_check(_presets, PRESET, "encryption_exclude_filters", "")
	assert_bool(_presets.has_section_key(PRESET, "script_encryption_key")).override_failure_message(
		"preset.0/script_encryption_key must not exist"
	).is_false()


func test_renderer_is_compatibility() -> void:
	_check(_project, "rendering", "renderer/rendering_method", "gl_compatibility")


func test_autoloads_are_exactly_two() -> void:
	var keys: PackedStringArray = _project.get_section_keys("autoload")
	var sorted_keys: Array = Array(keys)
	sorted_keys.sort()
	assert_array(sorted_keys).override_failure_message(
		"[autoload] must hold exactly AudioManager and GameState, found %s" % str(keys)
	).is_equal(["AudioManager", "GameState"])


func test_no_window_stretch_settings() -> void:
	assert_bool(_project.has_section("display")).override_failure_message(
		"project.godot has a [display] section; stretch must stay disabled (Req 6.1)"
	).is_false()
