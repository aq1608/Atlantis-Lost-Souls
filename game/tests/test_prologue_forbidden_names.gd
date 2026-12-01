# Feature: prologue -- real-world names stay out of the game (Task 1.4, Requirement 12).
# The twelve names are written ONLY in this file. The scan reads game/lost_souls (.gd, .tscn, .tres)
# and never docs/, tests/ or .kiro/. Kea matches as a whole word only.
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible.
const FUZZER_SEED: int = 42
## Minimum fuzzer iterations per property test (500+ per the testing rule).
const FUZZER_ITERATIONS: int = 500

const FORBIDDEN_NAMES: PackedStringArray = [
	"Sea Diamond",
	"Concordia",
	"Antikythera",
	"Samina",
	"Britannic",
	"Mercedes",
	"Sapona",
	"Santorini",
	"Giglio",
	"Kea",
	"Paros",
	"Bimini",
]

## The one name that is matched as a whole word.
const WHOLE_WORD_NAME: String = "Kea"
const PROLOGUE_SCENE_PATH: String = "res://lost_souls/ui/prologue.tscn"
const SHOT_SCENE_PATH: String = "res://lost_souls/level/sinking_shot.tscn"
const DECK_SCENE_PATH: String = "res://lost_souls/level/deck_shot.tscn"
const SCAN_ROOT: String = "res://lost_souls/"
const SCAN_EXTENSIONS: PackedStringArray = ["gd", "tscn", "tres"]

## Clean filler words. Several contain "kea" inside a longer word on purpose.
const CLEAN_WORDS: PackedStringArray = [
	"ship",
	"hull",
	"keaton",
	"break",
	"Keane",
	"sneakers",
	"Atlantis",
	"caldera",
	"corridor",
	"soul",
	"peaked",
	"weaker",
]


## Pure. Returns every forbidden name found in text (case-insensitive). Kea counts only as a word.
static func _find_forbidden(text: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var lower: String = text.to_lower()
	var kea_regex: RegEx = RegEx.create_from_string("(?i)\\bkea\\b")
	for forbidden: String in FORBIDDEN_NAMES:
		if forbidden == WHOLE_WORD_NAME:
			if kea_regex.search(text) != null:
				found.append(forbidden)
		elif lower.contains(forbidden.to_lower()):
			found.append(forbidden)
	return found


## Applies a letter case: 0 as written, 1 lower, 2 upper, 3 alternating.
static func _apply_case(text: String, mode: int) -> String:
	if mode == 1:
		return text.to_lower()
	if mode == 2:
		return text.to_upper()
	if mode == 3:
		var out: String = ""
		for i: int in range(text.length()):
			out += text[i].to_upper() if i % 2 == 0 else text[i].to_lower()
		return out
	return text


## Picks a clean word from a fuzzer value in 0..1.
static func _word(value: float) -> String:
	var index: int = mini(int(value * CLEAN_WORDS.size()), CLEAN_WORDS.size() - 1)
	return CLEAN_WORDS[index]


## Recursively lists every file under dir_path whose extension is in SCAN_EXTENSIONS.
static func _collect_files(dir_path: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return out
	for sub: String in dir.get_directories():
		out.append_array(_collect_files(dir_path.path_join(sub)))
	for file_name: String in dir.get_files():
		if SCAN_EXTENSIONS.has(file_name.get_extension()):
			out.append(dir_path.path_join(file_name))
	return out


## Returns "path: name" for every forbidden name found in the scanned files.
static func _scan_game() -> PackedStringArray:
	var report: PackedStringArray = PackedStringArray()
	for path: String in _collect_files(SCAN_ROOT):
		var text: String = FileAccess.get_file_as_string(path)
		for hit: String in _find_forbidden(text):
			report.append("%s: %s" % [path, hit])
	return report


# Feature: prologue, Property 11: The name matcher hits every injected name and no clean text
# Validates: Requirements 12.3, 12.6
func test_matcher_hits_every_injected_name(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var name_index: int = mini(int(fuzzer.next_value() * FORBIDDEN_NAMES.size()), 11)
	var mode: int = mini(int(fuzzer.next_value() * 4.0), 3)
	var injected: String = _apply_case(FORBIDDEN_NAMES[name_index], mode)
	var text: String = (
		"%s %s %s" % [_word(fuzzer.next_value()), injected, _word(fuzzer.next_value())]
	)
	(
		assert_bool(_find_forbidden(text).size() > 0)
		. override_failure_message("no hit for '%s'" % text)
		. is_true()
	)


# Validates: Requirements 12.2
func test_matcher_ignores_case() -> void:
	for forbidden: String in FORBIDDEN_NAMES:
		for mode: int in range(4):
			var text: String = "the %s was here" % _apply_case(forbidden, mode)
			(
				assert_bool(_find_forbidden(text).has(forbidden))
				. override_failure_message("missed '%s'" % text)
				. is_true()
			)


# Validates: Requirements 12.3
func test_kea_matches_whole_word_only() -> void:
	assert_bool(_find_forbidden("Kea").has("Kea")).is_true()
	assert_bool(_find_forbidden("KEA.").has("Kea")).is_true()
	assert_bool(_find_forbidden("near kea, far").has("Kea")).is_true()
	for clean: String in ["keaton", "break", "Keane", "sneakers"]:
		(
			assert_int(_find_forbidden(clean).size())
			. override_failure_message("false hit for '%s'" % clean)
			. is_equal(0)
		)


# Feature: prologue, Property 11: The name matcher hits every injected name and no clean text
# Validates: Requirements 12.3, 12.6
func test_clean_text_never_matches(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var words: PackedStringArray = PackedStringArray()
	for i: int in range(6):
		words.append(
			_apply_case(_word(fuzzer.next_value()), mini(int(fuzzer.next_value() * 4.0), 3))
		)
	var text: String = " ".join(words)
	(
		assert_int(_find_forbidden(text).size())
		. override_failure_message("false hit for '%s'" % text)
		. is_equal(0)
	)


# Validates: Requirements 12.4
func test_atlantis_and_caldera_are_allowed() -> void:
	assert_int(_find_forbidden("Atlantis").size()).is_equal(0)
	assert_int(_find_forbidden("the old caldera").size()).is_equal(0)
	assert_int(_find_forbidden("ATLANTIS CALDERA").size()).is_equal(0)


# Validates: Requirements 12.5
func test_list_has_the_twelve_names() -> void:
	assert_int(FORBIDDEN_NAMES.size()).is_equal(12)
	var seen: Dictionary = {}
	for forbidden: String in FORBIDDEN_NAMES:
		assert_bool(seen.has(forbidden.to_lower())).is_false()
		seen[forbidden.to_lower()] = true
	assert_bool(FORBIDDEN_NAMES.has("Sea Diamond")).is_true()
	assert_bool(FORBIDDEN_NAMES.has("Kea")).is_true()
	assert_bool(FORBIDDEN_NAMES.has("Bimini")).is_true()


# Validates: Requirements 12.1
func test_no_prologue_string_has_a_forbidden_name() -> void:
	var script: GDScript = PrologueInfo
	var constants: Dictionary = script.get_script_constant_map()
	var checked: int = 0
	for key: Variant in constants.keys():
		var value: Variant = constants[key]
		var strings: Array[String] = []
		if value is String:
			strings.append(value as String)
		elif value is Array:
			for item: Variant in value as Array:
				if item is String:
					strings.append(item as String)
		for text: String in strings:
			checked += 1
			(
				assert_array(_find_forbidden(text))
				. override_failure_message("%s has a forbidden name: '%s'" % [key, text])
				. is_empty()
			)
	assert_bool(checked >= 9).is_true()
	for line: String in PrologueInfo.TEXT_LINES:
		assert_array(_find_forbidden(line)).is_empty()
	_assert_scene_strings_clean(PROLOGUE_SCENE_PATH)
	_assert_scene_strings_clean(SHOT_SCENE_PATH)
	_assert_scene_strings_clean(DECK_SCENE_PATH)


## Instances a scene and checks every node name and every Label text.
func _assert_scene_strings_clean(scene_path: String) -> void:
	var root: Node = (load(scene_path) as PackedScene).instantiate()
	add_child(root)
	var strings: PackedStringArray = PackedStringArray()
	_collect_scene_strings(root, strings)
	assert_bool(strings.size() > 0).is_true()
	for text: String in strings:
		(
			assert_array(_find_forbidden(text))
			. override_failure_message("%s has a forbidden name: '%s'" % [scene_path, text])
			. is_empty()
		)
	root.free()


static func _collect_scene_strings(node: Node, out: PackedStringArray) -> void:
	out.append(String(node.name))
	if node is Label:
		out.append((node as Label).text)
	for child: Node in node.get_children():
		_collect_scene_strings(child, out)


# Validates: Requirements 12.2
func test_no_forbidden_name_in_game_lost_souls() -> void:
	var report: PackedStringArray = _scan_game()
	(
		assert_array(report)
		. override_failure_message("forbidden names in game files: %s" % ", ".join(report))
		. is_empty()
	)


# Validates: Requirements 12.5
func test_scan_reads_only_game_lost_souls_scripts_scenes_and_resources() -> void:
	assert_str(SCAN_ROOT).is_equal("res://lost_souls/")
	assert_array(SCAN_EXTENSIONS).is_equal(["gd", "tscn", "tres"])
	var files: PackedStringArray = _collect_files(SCAN_ROOT)
	assert_bool(files.has("res://lost_souls/ui/prologue_info.gd")).is_true()
	assert_bool(files.has("res://lost_souls/level/deck_shot.gd")).is_true()
	assert_bool(files.has(DECK_SCENE_PATH)).is_true()
	for path: String in files:
		assert_bool(path.begins_with(SCAN_ROOT)).is_true()
		assert_bool(SCAN_EXTENSIONS.has(path.get_extension())).is_true()
		assert_bool(path.begins_with("res://tests/")).is_false()
		assert_bool(path.begins_with("res://docs/")).is_false()
