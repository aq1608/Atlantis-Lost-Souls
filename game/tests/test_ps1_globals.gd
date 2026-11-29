# Feature: web-export-and-addon-release, Req 12: PS1Globals definitions and the pure
# missing() / server_type() functions. Reads project.godot as text; writes nothing.
extends GdUnitTestSuite
const PROJECT_FILE: String = "res://project.godot"
const FUZZER_SEED: int = 42
const ITERATIONS: int = 500
const EXTRA_NAMES: PackedStringArray = [
	"ps1_other",
	"ps1_fog_extra",
	"foo",
	"bar_baz",
	"",
	"PS1_FOG_NEAR",
	"ps1_snap",
]


func _all_names() -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for def: Dictionary in PS1Globals.DEFS:
		names.append(str(def["name"]))
	return names


## Parses the [shader_globals] block into { name: { "type": String, "value": Variant } }.
func _parse_block() -> Dictionary:
	var text: String = FileAccess.get_file_as_string(PROJECT_FILE)
	var result: Dictionary = {}
	var in_block: bool = false
	var current: String = ""
	for raw: String in text.split("\n"):
		var line: String = raw.strip_edges()
		if line.begins_with("["):
			in_block = line == "[shader_globals]"
			continue
		if not in_block or line.is_empty():
			continue
		if line.ends_with("={"):
			current = line.trim_suffix("={")
			result[current] = {}
		elif current != "" and line.begins_with('"type":'):
			var raw_type: String = line.trim_prefix('"type":').strip_edges()
			result[current]["type"] = raw_type.trim_suffix(",").trim_prefix('"').trim_suffix('"')
		elif current != "" and line.begins_with('"value":'):
			result[current]["value"] = str_to_var(line.trim_prefix('"value":').strip_edges())
	return result


func _values_match(expected: Variant, actual: Variant) -> bool:
	if typeof(expected) == TYPE_BOOL or typeof(actual) == TYPE_BOOL:
		return typeof(expected) == typeof(actual) and expected == actual
	if typeof(expected) == TYPE_VECTOR2 and typeof(actual) == TYPE_VECTOR2:
		return (expected as Vector2).is_equal_approx(actual as Vector2)
	if typeof(expected) == TYPE_COLOR and typeof(actual) == TYPE_COLOR:
		return (expected as Color).is_equal_approx(actual as Color)
	if (
		(typeof(expected) == TYPE_FLOAT or typeof(expected) == TYPE_INT)
		and (typeof(actual) == TYPE_FLOAT or typeof(actual) == TYPE_INT)
	):
		return is_equal_approx(float(expected), float(actual))
	return false


func _random_names(rng: RandomNumberGenerator) -> PackedStringArray:
	var picked: PackedStringArray = PackedStringArray()
	for name_in_defs: String in _all_names():
		if rng.randf() < 0.5:
			picked.append(name_in_defs)
	for i: int in range(rng.randi_range(0, 5)):
		picked.append(EXTRA_NAMES[rng.randi_range(0, EXTRA_NAMES.size() - 1)])
	return picked


func test_property_1_missing_is_exact_complement() -> void:
	# Feature: web-export-and-addon-release, Property 1
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = FUZZER_SEED
	var all_names: PackedStringArray = _all_names()
	for i: int in range(ITERATIONS):
		var existing: PackedStringArray = _random_names(rng)
		var expected: Array = []
		for def: Dictionary in PS1Globals.DEFS:
			if not existing.has(str(def["name"])):
				expected.append(def)
		var got: Array = PS1Globals.missing(existing)
		assert_array(got).is_equal(expected)
		var union: PackedStringArray = PackedStringArray()
		for def: Dictionary in got:
			union.append(str(def["name"]))
		for n: String in all_names:
			if existing.has(n):
				union.append(n)
		union.sort()
		var sorted_all: PackedStringArray = all_names.duplicate()
		sorted_all.sort()
		assert_array(union).is_equal(sorted_all)


func test_missing_edges() -> void:
	assert_int(PS1Globals.missing(_all_names()).size()).is_equal(0)
	assert_int(PS1Globals.missing(PackedStringArray()).size()).is_equal(12)
	assert_array(PS1Globals.missing(PackedStringArray())).is_equal(PS1Globals.DEFS)


func test_property_2_defs_match_project_block() -> void:
	# Feature: web-export-and-addon-release, Property 2
	var block: Dictionary = _parse_block()
	assert_int(PS1Globals.DEFS.size()).is_equal(12)
	assert_int(block.size()).is_equal(12)
	for def: Dictionary in PS1Globals.DEFS:
		var key: String = str(def["name"])
		assert_bool(block.has(key)).override_failure_message("missing in project: " + key).is_true()
		if not block.has(key):
			continue
		assert_str(str(block[key]["type"])).is_equal(str(def["type"]))
		(
			assert_bool(_values_match(def["value"], block[key]["value"]))
			. override_failure_message("value differs: " + key)
			. is_true()
		)


func test_property_2_defs_match_settings_defaults() -> void:
	# Feature: web-export-and-addon-release, Property 2
	var settings: PS1Settings = PS1Settings.new()
	for def: Dictionary in PS1Globals.DEFS:
		var prop: String = str(def["name"]).trim_prefix("ps1_")
		var actual: Variant = settings.get(prop)
		assert_bool(actual != null).override_failure_message("no property " + prop).is_true()
		(
			assert_bool(_values_match(def["value"], actual))
			. override_failure_message("default differs: " + prop)
			. is_true()
		)


func test_server_type_mapping() -> void:
	assert_int(PS1Globals.server_type("bool")).is_equal(RenderingServer.GLOBAL_VAR_TYPE_BOOL)
	assert_int(PS1Globals.server_type("vec2")).is_equal(RenderingServer.GLOBAL_VAR_TYPE_VEC2)
	assert_int(PS1Globals.server_type("color")).is_equal(RenderingServer.GLOBAL_VAR_TYPE_COLOR)
	assert_int(PS1Globals.server_type("float")).is_equal(RenderingServer.GLOBAL_VAR_TYPE_FLOAT)
	assert_int(PS1Globals.server_type("unknown")).is_equal(RenderingServer.GLOBAL_VAR_TYPE_FLOAT)
