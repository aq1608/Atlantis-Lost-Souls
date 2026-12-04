# Feature: sunken-ship-day-1, Req 12.36 to 12.39: the Caveat font, its licence, its credit and
# the README row are all present, and the fonts folder holds nothing else.
extends GdUnitTestSuite

const FONT_DIR: String = "res://lost_souls/fonts/"
const FONT_NAME: String = "Caveat[wght].ttf"
const OFL_NAME: String = "OFL.txt"
const CREDITS_NAME: String = "CREDITS.md"
const MAX_FONT_BYTES: int = 409600
const SOURCE_URL: String = "https://github.com/google/fonts/tree/main/ofl/caveat"
const SIDECAR_EXTENSIONS: PackedStringArray = ["import", "uid"]


func _read_text(path: String) -> String:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _readme_path() -> String:
	return ProjectSettings.globalize_path("res://").path_join("../README.md").simplify_path()


func test_font_and_licence_files_exist() -> void:
	assert_bool(FileAccess.file_exists(FONT_DIR + FONT_NAME)).is_true()
	assert_bool(FileAccess.file_exists(FONT_DIR + OFL_NAME)).is_true()
	assert_bool(FileAccess.file_exists(FONT_DIR + CREDITS_NAME)).is_true()


func test_font_is_within_size_limit() -> void:
	var file: FileAccess = FileAccess.open(FONT_DIR + FONT_NAME, FileAccess.READ)
	assert_object(file).is_not_null()
	var size: int = file.get_length()
	assert_int(size).is_greater(0)
	assert_int(size).is_less_equal(MAX_FONT_BYTES)


func test_licence_file_is_not_empty() -> void:
	assert_bool(_read_text(FONT_DIR + OFL_NAME).strip_edges().is_empty()).is_false()


func test_credits_name_font_author_licence_and_source() -> void:
	var credits: String = _read_text(FONT_DIR + CREDITS_NAME)
	assert_bool(credits.contains("Caveat")).is_true()
	assert_bool(credits.contains("Pablo Impallari")).is_true()
	assert_bool(credits.contains("SIL Open Font License 1.1")).is_true()
	assert_bool(credits.contains(SOURCE_URL)).is_true()


func test_credits_hold_a_40_character_commit_hash() -> void:
	var regex: RegEx = RegEx.create_from_string("(?<![0-9a-f])[0-9a-f]{40}(?![0-9a-f])")
	var found: RegExMatch = regex.search(_read_text(FONT_DIR + CREDITS_NAME))
	assert_object(found).is_not_null()


func test_readme_has_exactly_one_caveat_credit_row() -> void:
	var rows: int = 0
	for line: String in _read_text(_readme_path()).split("\n"):
		if line.contains("Caveat") and line.contains("Pablo Impallari"):
			rows += 1
	assert_int(rows).is_equal(1)


func test_fonts_folder_holds_only_expected_files() -> void:
	var dir: DirAccess = DirAccess.open(FONT_DIR)
	assert_object(dir).is_not_null()
	var allowed: PackedStringArray = [FONT_NAME, OFL_NAME, CREDITS_NAME]
	for file_name: String in dir.get_files():
		var ok: bool = allowed.has(file_name)
		if not ok and SIDECAR_EXTENSIONS.has(file_name.get_extension()):
			ok = allowed.has(file_name.get_basename())
		(
			assert_bool(ok)
			. override_failure_message("Unexpected file in fonts/: " + file_name)
			. is_true()
		)
