# Feature: web-export-and-addon-release, Req 11 and 13: the addon release files are present,
# carry the right holder and version, hold no placeholder or email, and the README is clean.
extends GdUnitTestSuite

const ADDON_DIR: String = "res://addons/ps1_resurrect/"
const README_PATH: String = "res://addons/ps1_resurrect/README.md"
const TEXT_EXTENSIONS: PackedStringArray = [
	"md", "cfg", "gd", "gdshader", "gdshaderinc", "tscn", "tres", "txt",
]
const PLACEHOLDER: String = "<YOUR NAME>"
const EMAIL_PATTERN: String = "[A-Za-z0-9._%+\\-]+@[A-Za-z0-9\\-]+(\\.[A-Za-z0-9\\-]+)+"


## Pure. True when the text holds something shaped like an email address.
## "@tool" and "@export" do not match: they have no text before the @ and no dotted domain.
static func has_email(text: String) -> bool:
	var regex: RegEx = RegEx.new()
	regex.compile(EMAIL_PATTERN)
	return regex.search(text) != null


## Collects the text files under dir_path, recursively (extension list, plus files named LICENSE).
static func collect_text_files(dir_path: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return out
	for sub: String in dir.get_directories():
		out.append_array(collect_text_files(dir_path.path_join(sub)))
	for file_name: String in dir.get_files():
		if file_name == "LICENSE" or TEXT_EXTENSIONS.has(file_name.get_extension()):
			out.append(dir_path.path_join(file_name))
	return out


## Absolute path of the repository root LICENSE (the parent of the game/ project folder).
static func root_license_path() -> String:
	return ProjectSettings.globalize_path("res://").path_join("../LICENSE").simplify_path()


## Returns the PS1Settings field names named in the first backticks of each quirks-table row.
## Cells that start with "(" are explanations, not fields, and are skipped.
static func readme_quirk_fields(readme: String) -> PackedStringArray:
	var fields: PackedStringArray = PackedStringArray()
	var in_table: bool = false
	for line: String in readme.split("\n"):
		if line.begins_with("## "):
			in_table = line.strip_edges() == "## The quirks"
			continue
		if not in_table or not line.begins_with("|"):
			continue
		var cells: PackedStringArray = line.split("|")
		if cells.size() < 3 or cells[2].strip_edges().begins_with("("):
			continue
		var regex: RegEx = RegEx.new()
		regex.compile("`([a-z_0-9]+)`")
		for hit: RegExMatch in regex.search_all(cells[2]):
			fields.append(hit.get_string(1))
	return fields


func _plugin_cfg() -> ConfigFile:
	var cfg: ConfigFile = ConfigFile.new()
	assert_int(cfg.load(ADDON_DIR + "plugin.cfg")).is_equal(OK)
	return cfg


func test_plugin_cfg_fields() -> void:
	var cfg: ConfigFile = _plugin_cfg()
	assert_str(str(cfg.get_value("plugin", "name", ""))).is_equal("PS1 Resurrect")
	assert_str(str(cfg.get_value("plugin", "description", ""))).is_not_empty()
	assert_str(str(cfg.get_value("plugin", "author", ""))).is_equal("aq1608")
	assert_str(str(cfg.get_value("plugin", "version", ""))).is_equal("1.0.0")
	var script_name: String = str(cfg.get_value("plugin", "script", ""))
	assert_str(script_name).is_not_empty()
	assert_bool(FileAccess.file_exists(ADDON_DIR + script_name)).override_failure_message(
		"plugin.cfg script '%s' does not exist" % script_name
	).is_true()


func test_addon_license_and_changelog_exist() -> void:
	assert_bool(FileAccess.file_exists(ADDON_DIR + "LICENSE")).is_true()
	assert_bool(FileAccess.file_exists(ADDON_DIR + "CHANGELOG.md")).is_true()
	var license_text: String = FileAccess.get_file_as_string(ADDON_DIR + "LICENSE")
	assert_bool(license_text.contains("aq1608")).is_true()
	var changelog: String = FileAccess.get_file_as_string(ADDON_DIR + "CHANGELOG.md")
	assert_bool(changelog.contains("[1.0.0]")).is_true()


func test_root_license_has_holder() -> void:
	var text: String = FileAccess.get_file_as_string(root_license_path())
	assert_str(text).override_failure_message("root LICENSE unreadable").is_not_empty()
	assert_bool(text.contains("aq1608")).is_true()


func test_no_placeholder_in_license_or_addon_text() -> void:
	var offenders: PackedStringArray = PackedStringArray()
	var paths: PackedStringArray = collect_text_files(ADDON_DIR)
	paths.append(root_license_path())
	for path: String in paths:
		if FileAccess.get_file_as_string(path).contains(PLACEHOLDER):
			offenders.append(path)
	assert_array(Array(offenders)).override_failure_message(
		"placeholder found in:\n%s" % "\n".join(offenders)
	).is_empty()


func test_no_email_in_license_or_addon_text() -> void:
	var offenders: PackedStringArray = PackedStringArray()
	var paths: PackedStringArray = collect_text_files(ADDON_DIR)
	paths.append(root_license_path())
	for path: String in paths:
		if has_email(FileAccess.get_file_as_string(path)):
			offenders.append(path)
	assert_array(Array(offenders)).override_failure_message(
		"email address found in:\n%s" % "\n".join(offenders)
	).is_empty()


func test_email_matcher_self_test() -> void:
	assert_bool(has_email("@tool\n@export var a: int")).is_false()
	assert_bool(has_email("@onready var _n: Node = $N")).is_false()
	assert_bool(has_email("someone@example.com")).is_true()


func test_readme_has_no_mojibake() -> void:
	var text: String = FileAccess.get_file_as_string(README_PATH)
	assert_str(text).is_not_empty()
	var a_circumflex: String = String.chr(0xE2)
	var a_tilde_cap: String = String.chr(0xC3)
	assert_bool(text.contains(a_circumflex + String.chr(0x20AC))).override_failure_message(
		"README holds the mojibake sequence a-circumflex + euro"
	).is_false()
	assert_bool(text.contains(a_tilde_cap)).override_failure_message(
		"README holds an A-tilde character (mojibake)"
	).is_false()


func test_readme_has_no_bom() -> void:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(README_PATH)
	assert_bool(bytes.size() > 3).is_true()
	var has_bom: bool = bytes[0] == 0xEF and bytes[1] == 0xBB and bytes[2] == 0xBF
	assert_bool(has_bom).override_failure_message("README starts with a UTF-8 BOM").is_false()


func test_readme_quirk_fields_exist_on_settings() -> void:
	var fields: PackedStringArray = readme_quirk_fields(FileAccess.get_file_as_string(README_PATH))
	assert_bool(fields.size() >= 10).override_failure_message(
		"expected the quirks table to name at least 10 fields, found %d" % fields.size()
	).is_true()
	var settings: PS1Settings = PS1Settings.new()
	var names: PackedStringArray = PackedStringArray()
	for prop: Dictionary in settings.get_property_list():
		names.append(str(prop["name"]))
	for field: String in fields:
		assert_bool(names.has(field)).override_failure_message(
			"README names '%s' but PS1Settings has no such property" % field
		).is_true()


func test_readme_mentions_install_steps() -> void:
	var text: String = FileAccess.get_file_as_string(README_PATH)
	assert_bool(text.contains("## Install")).is_true()
	assert_bool(text.contains("addons/ps1_resurrect/")).is_true()
	assert_bool(text.contains("Enable")).is_true()
	assert_bool(text.contains("Compatibility")).is_true()
