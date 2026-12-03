# Feature: web-export-and-addon-release, Req 18.4: every shipped texture and sound is named in
# the CREDITS.md of its folder, and the root README names gdUnit4, the Godot MCP server and
# Claude's role.
extends GdUnitTestSuite
const AUDIO_DIR: String = "res://lost_souls/audio/"
const TEXTURE_DIR: String = "res://lost_souls/textures/"
const CREDITS_NAME: String = "CREDITS.md"
const PROLOGUE_FILES: PackedStringArray = [
	"prologue_waves.ogg",
	"prologue_rain.ogg",
	"prologue_thunder.ogg",
	"prologue_horn.ogg",
	"prologue_underwater.ogg",
	"prologue_surf.ogg",
]
const RAIN_ATTRIBUTION: String = (
	'"Thunder, Very Close, Rain, 01" by InspectorJ (www.jshaven.com), CC-BY 3.0, '
	+ "https://creativecommons.org/licenses/by/3.0/, edited (trimmed, looped, mono)."
)


## Pure. Returns the file names in files that do not appear in credits_text.
static func missing_names(files: PackedStringArray, credits_text: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for file_name: String in files:
		if not credits_text.contains(file_name):
			out.append(file_name)
	return out


## Lists the files in dir_path with the given extension (.import and .uid never match).
static func list_files(dir_path: String, extension: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return out
	for file_name: String in dir.get_files():
		if file_name.get_extension() == extension:
			out.append(file_name)
	return out


static func read_text(path: String) -> String:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


static func root_readme_path() -> String:
	return ProjectSettings.globalize_path("res://").path_join("../README.md").simplify_path()


func _check_folder(dir_path: String, extension: String) -> void:
	var files: PackedStringArray = list_files(dir_path, extension)
	(
		assert_bool(files.is_empty())
		. override_failure_message("No ." + extension + " files in " + dir_path)
		. is_false()
	)
	var credits: String = read_text(dir_path + CREDITS_NAME)
	(
		assert_bool(credits.is_empty())
		. override_failure_message(dir_path + CREDITS_NAME + " is missing")
		. is_false()
	)
	var missing: PackedStringArray = missing_names(files, credits)
	(
		assert_array(missing)
		. override_failure_message(
			"Missing from " + dir_path + CREDITS_NAME + ": " + ", ".join(missing)
		)
		. is_empty()
	)


func _check_mentions(text: String, needle: String) -> void:
	(
		assert_bool(text.contains(needle))
		. override_failure_message("Root README does not contain: " + needle)
		. is_true()
	)


func test_matcher_reports_only_the_uncredited_names() -> void:
	var files: PackedStringArray = PackedStringArray(["a.ogg", "b.ogg"])
	var found: PackedStringArray = missing_names(files, "| a.ogg | someone |")
	assert_array(found).is_equal(PackedStringArray(["b.ogg"]))
	assert_array(missing_names(files, "a.ogg b.ogg")).is_empty()


func test_every_audio_file_is_credited() -> void:
	_check_folder(AUDIO_DIR, "ogg")


func test_every_texture_file_is_credited() -> void:
	_check_folder(TEXTURE_DIR, "png")


func test_root_readme_names_tools_and_claude_role() -> void:
	var readme: String = read_text(root_readme_path())
	assert_bool(readme.is_empty()).override_failure_message("Root README.md is missing").is_false()
	_check_mentions(readme, "gdUnit4")
	_check_mentions(readme, "Godot MCP")
	_check_mentions(readme, "Claude")
	_check_mentions(readme, "supporting role")


func test_prologue_files_are_listed_and_credited() -> void:
	var listed: PackedStringArray = list_files(AUDIO_DIR, "ogg")
	var credits: String = read_text(AUDIO_DIR + CREDITS_NAME)
	for file_name: String in PROLOGUE_FILES:
		assert_bool(listed.has(file_name)).is_true()
		assert_bool(credits.contains(file_name)).is_true()


func test_thunder_row_has_the_exact_attribution_text() -> void:
	var credits: String = read_text(AUDIO_DIR + CREDITS_NAME)
	assert_bool(credits.contains(RAIN_ATTRIBUTION)).is_true()
	var rows: int = 0
	for line: String in credits.split("\n"):
		if line.contains("prologue_rain.ogg") and line.contains("prologue_thunder.ogg"):
			rows += 1
	assert_int(rows).is_equal(1)


func test_readme_credits_the_prologue_authors() -> void:
	var readme: String = read_text(root_readme_path())
	_check_mentions(readme, "RandomMind")
	_check_mentions(readme, "bretbernhoft")
	_check_mentions(readme, "Kinoton")
	_check_mentions(readme, RAIN_ATTRIBUTION)
