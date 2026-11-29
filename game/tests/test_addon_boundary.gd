# Feature: web-export-and-addon-release, Req 14 and 17.4: the ps1_resurrect addon never
# refers to game code. The matcher is a pure static function shared by the property test,
# the self-tests and the scan of the real addon folder.
extends GdUnitTestSuite

const ADDON_ROOT: String = "res://addons/ps1_resurrect/"
const FUZZER_SEED: int = 42
const ITERATIONS: int = 500

const SCAN_EXTENSIONS: PackedStringArray = [
	"gd", "tscn", "tres", "gdshader", "gdshaderinc",
]
const WORD_TOKENS: PackedStringArray = [
	"GameState", "AudioManager", "Day1Scene", "Player", "Stalker", "Flashlight",
]
const SUBSTRING_TOKENS: PackedStringArray = [
	"res://lost_souls", "res://tests",
]
const PATH_PATTERN: String = "res://[^\\s\"')\\]]*"
const LOWER_CHARS: String = "abcdefghijklmnopqrstuvwxyz0123456789  "

static var _regex_cache: Dictionary = { }


static func _regex(pattern: String) -> RegEx:
	if not _regex_cache.has(pattern):
		var compiled: RegEx = RegEx.new()
		compiled.compile(pattern)
		_regex_cache[pattern] = compiled
	return _regex_cache[pattern]


static func _line_violations(line: String, line_no: int) -> Array:
	var hits: Array = []
	for token: String in WORD_TOKENS:
		if _regex("\\b" + token + "\\b").search(line) != null:
			hits.append({ "line": line_no, "token": token })
	for token: String in SUBSTRING_TOKENS:
		if line.contains(token):
			hits.append({ "line": line_no, "token": token })
	for found: RegExMatch in _regex(PATH_PATTERN).search_all(line):
		var path: String = found.get_string()
		if not path.begins_with(ADDON_ROOT):
			hits.append({ "line": line_no, "token": path })
	return hits


## Pure. Returns one { "line": int, "token": String } entry per violation (1-based lines).
static func find_violations(text: String) -> Array:
	var hits: Array = []
	var lines: PackedStringArray = text.split("\n")
	for i: int in range(lines.size()):
		hits.append_array(_line_violations(lines[i], i + 1))
	return hits


## Every scanned file under dir_path, recursively.
static func collect_files(dir_path: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return out
	for sub: String in dir.get_directories():
		out.append_array(collect_files(dir_path.path_join(sub)))
	for file_name: String in dir.get_files():
		if SCAN_EXTENSIONS.has(file_name.get_extension()):
			out.append(dir_path.path_join(file_name))
	return out


static func _random_clean_line(rng: RandomNumberGenerator) -> String:
	var length: int = rng.randi_range(0, 40)
	var line: String = ""
	for i: int in range(length):
		line += LOWER_CHARS[rng.randi_range(0, LOWER_CHARS.length() - 1)]
	return line


static func _all_tokens() -> PackedStringArray:
	var tokens: PackedStringArray = PackedStringArray()
	tokens.append_array(WORD_TOKENS)
	tokens.append_array(SUBSTRING_TOKENS)
	tokens.append("res://other/thing.gd")
	tokens.append("res://project_root.gd")
	return tokens


# Property 3. Feature: web-export-and-addon-release, Property 3
# Validates: Requirements 14.1, 14.2, 14.3, 14.4
# The loop is in the body so no fuzzer argument can stall the runner.
func test_property_matcher_flags_inserted_token_with_its_line() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = FUZZER_SEED
	var tokens: PackedStringArray = _all_tokens()
	for iteration: int in range(ITERATIONS):
		var lines: PackedStringArray = PackedStringArray()
		for i: int in range(rng.randi_range(1, 12)):
			lines.append(_random_clean_line(rng))
		var clean_hits: Array = find_violations("\n".join(lines))
		assert_int(clean_hits.size()).override_failure_message(
			"clean text flagged at iteration %d" % iteration
		).is_equal(0)
		var at: int = rng.randi_range(0, lines.size() - 1)
		var token: String = tokens[rng.randi_range(0, tokens.size() - 1)]
		lines[at] = "%s %s %s" % [lines[at], token, lines[at]]
		var hits: Array = find_violations("\n".join(lines))
		assert_bool(hits.size() > 0).override_failure_message(
			"token %s missed at iteration %d" % [token, iteration]
		).is_true()
		for hit: Dictionary in hits:
			assert_int(int(hit["line"])).override_failure_message(
				"wrong line for %s at iteration %d" % [token, iteration]
			).is_equal(at + 1)


# Req 14.4, Property 3: tokens that are only part of a longer word are not reported.
func test_longer_words_are_not_reported() -> void:
	var text: String = "var a: PlayerLike\nvar b: GameStateful\nvar c: MyStalker\nvar d: Flashlights\n"
	assert_int(find_violations(text).size()).is_equal(0)


# Req 14.2, 14.4: addon paths are accepted, outside paths and game paths are flagged.
func test_res_paths_inside_and_outside_addon() -> void:
	var ok: String = "load(\"res://addons/ps1_resurrect/ps1_math.gd\")\n"
	assert_int(find_violations(ok).size()).is_equal(0)
	var bad: String = "ok\n[ext_resource path=\"res://elsewhere/a.tscn\"]\n"
	var hits: Array = find_violations(bad)
	assert_int(hits.size()).is_equal(1)
	assert_int(int(hits[0]["line"])).is_equal(2)
	assert_str(String(hits[0]["token"])).is_equal("res://elsewhere/a.tscn")


# Req 14.1, 14.4: each forbidden token, injected as in-memory text, is caught on its line.
func test_each_forbidden_token_is_caught() -> void:
	for token: String in _all_tokens():
		var hits: Array = find_violations("clean\nvar x = %s\n" % token)
		assert_bool(hits.size() > 0).override_failure_message(token).is_true()
		assert_int(int(hits[0]["line"])).override_failure_message(token).is_equal(2)


# Req 14.1, 14.3, 17.4: the addon, including demo/ and nodes/, has no reference to game code.
func test_real_addon_has_no_game_references() -> void:
	var files: PackedStringArray = collect_files(ADDON_ROOT)
	assert_bool(files.size() > 0).override_failure_message("no addon files found").is_true()
	var report: PackedStringArray = PackedStringArray()
	for path: String in files:
		var text: String = FileAccess.get_file_as_string(path)
		for hit: Dictionary in find_violations(text):
			report.append("%s: line %d: %s" % [path, int(hit["line"]), String(hit["token"])])
	assert_array(Array(report)).override_failure_message(
		"boundary violations:\n%s" % "\n".join(report)
	).is_empty()


# Req 17.4: the scan covers the demo and nodes folders.
func test_scan_covers_demo_and_nodes() -> void:
	var files: PackedStringArray = collect_files(ADDON_ROOT)
	var has_demo: bool = false
	var has_nodes: bool = false
	for path: String in files:
		has_demo = has_demo or path.contains("/demo/")
		has_nodes = has_nodes or path.contains("/nodes/")
	assert_bool(has_demo).override_failure_message("no demo file scanned").is_true()
	assert_bool(has_nodes).override_failure_message("no nodes file scanned").is_true()
