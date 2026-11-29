# Feature: controls-help -- ControlsInfo table, summary line and Input Map checks (Task 1.2).
# Pure data, no scene. The Input Map checks are static helpers that return problem lists, so the
# guard tests can feed them a copied row set with a wrong entry and prove they fail.
extends GdUnitTestSuite

const GAME_SCRIPT_ROOT: String = "res://lost_souls"
const CONTROLS_INFO_FILE: String = "controls_info.gd"
const EXPECTED_KEYS: Array[String] = ["W A S D", "Mouse", "Shift", "F", "E", "Tab", "1-6", "Esc"]
const EXPECTED_LABELS: Array[String] = [
	"Move",
	"Look",
	"Sprint",
	"Flashlight",
	"Interact",
	"PS1 settings",
	"Toggle PS1 quirks",
	"Release the mouse",
]


## Key text of one action list as the card shows it: key names joined by a space, "first-last" for
## consecutive digits, "Escape" shown as "Esc". Uses physical_keycode, or keycode when it is 0.
static func derive_keys(actions: Array) -> String:
	var names: Array[String] = []
	for action: Variant in actions:
		for event: InputEvent in InputMap.action_get_events(StringName(action)):
			var key: InputEventKey = event as InputEventKey
			if key == null:
				continue
			var code: Key = key.physical_keycode
			if code == KEY_NONE:
				code = key.keycode
			var key_name: String = OS.get_keycode_string(code)
			if key_name == "Escape":
				key_name = "Esc"
			if not names.has(key_name):
				names.append(key_name)
	return _join_key_names(names)


static func _join_key_names(names: Array[String]) -> String:
	if names.size() > 1 and _is_digit_run(names):
		return "%s-%s" % [names[0], names[names.size() - 1]]
	return " ".join(PackedStringArray(names))


static func _is_digit_run(names: Array[String]) -> bool:
	for i: int in range(names.size()):
		if not names[i].is_valid_int() or names[i].length() != 1:
			return false
		if i > 0 and names[i].to_int() != names[i - 1].to_int() + 1:
			return false
	return true


## Actions named by the rows that are missing from the Input Map.
static func missing_actions(rows: Array) -> Array[String]:
	var missing: Array[String] = []
	for row: Dictionary in rows:
		for action: Variant in row["actions"] as Array:
			if not InputMap.has_action(StringName(action)):
				missing.append(String(action))
	return missing


## Rows with actions whose derived key text differs from their keys text.
static func key_mismatches(rows: Array) -> Array[String]:
	var bad: Array[String] = []
	for row: Dictionary in rows:
		var actions: Array = row["actions"] as Array
		if actions.is_empty():
			continue
		var derived: String = derive_keys(actions)
		if derived != (row["keys"] as String):
			bad.append("%s: shown '%s', bound '%s'" % [row["label"], row["keys"], derived])
	return bad


## Actions named by the rows that no source text mentions as a quoted name.
static func unread_actions(rows: Array, sources: Array[String]) -> Array[String]:
	var unread: Array[String] = []
	for row: Dictionary in rows:
		for action: Variant in row["actions"] as Array:
			var quoted: String = '"%s"' % String(action)
			if not _any_contains(sources, quoted):
				unread.append(String(action))
	return unread


static func _any_contains(sources: Array[String], needle: String) -> bool:
	for text: String in sources:
		if text.contains(needle):
			return true
	return false


## Text of every .gd file under root, except ControlsInfo itself (it names every action).
static func read_game_scripts(root: String) -> Array[String]:
	var texts: Array[String] = []
	for sub: String in DirAccess.get_directories_at(root):
		texts.append_array(read_game_scripts(root.path_join(sub)))
	for file_name: String in DirAccess.get_files_at(root):
		if file_name.ends_with(".gd") and file_name != CONTROLS_INFO_FILE:
			var file: FileAccess = FileAccess.open(root.path_join(file_name), FileAccess.READ)
			if file != null:
				texts.append(file.get_as_text())
	return texts


static func _copy_rows() -> Array:
	return ControlsInfo.ROWS.duplicate(true)


# Feature: controls-help, Req 1.1
func test_table_has_the_eight_rows_in_order() -> void:
	assert_int(ControlsInfo.ROWS.size()).is_equal(8)
	for i: int in range(ControlsInfo.ROWS.size()):
		var row: Dictionary = ControlsInfo.ROWS[i]
		assert_str(row["keys"] as String).is_equal(EXPECTED_KEYS[i])
		assert_str(row["label"] as String).is_equal(EXPECTED_LABELS[i])
	assert_str(ControlsInfo.TITLE).is_equal("CONTROLS")
	assert_str(ControlsInfo.FOOTER).is_equal("Click to start")


# Feature: controls-help, Req 1.7
func test_only_the_mouse_row_has_no_actions() -> void:
	var empty_rows: Array[String] = []
	for row: Dictionary in ControlsInfo.ROWS:
		if (row["actions"] as Array).is_empty():
			empty_rows.append(row["keys"] as String)
	assert_array(empty_rows).is_equal(["Mouse"])


# Feature: controls-help, Req 1.3
func test_summary_line_text() -> void:
	assert_str(ControlsInfo.summary_line()).is_equal(
		"WASD move, Shift sprint, F flashlight, E interact, Esc release the mouse"
	)


# Feature: controls-help, Property 3: The summary line is exactly the flagged rows
# Validates: Requirements 1.3
func test_summary_line_is_exactly_the_flagged_rows() -> void:
	var expected: Array[String] = []
	var unflagged: Array[String] = []
	for row: Dictionary in ControlsInfo.ROWS:
		var compact: String = (
			"%s %s"
			% [(row["keys"] as String).replace(" ", ""), (row["label"] as String).to_lower()]
		)
		if row["summary"] as bool:
			expected.append(compact)
		else:
			unflagged.append(compact)
	var parts: PackedStringArray = ControlsInfo.summary_line().split(", ")
	assert_array(Array(parts)).is_equal(expected)
	for compact: String in unflagged:
		assert_bool(Array(parts).has(compact)).is_false()


# Feature: controls-help, Req 8.1
func test_panel_line_has_the_prefix() -> void:
	assert_str(ControlsInfo.panel_line()).is_equal(
		ControlsInfo.SUMMARY_PREFIX + ControlsInfo.summary_line()
	)
	assert_str(ControlsInfo.panel_line()).starts_with("Controls: ")


# Feature: controls-help, Req 1.5
func test_every_action_exists_in_the_input_map() -> void:
	assert_array(missing_actions(ControlsInfo.ROWS)).is_empty()


# Feature: controls-help, Property 2: The key text of every row matches the Input Map
# Validates: Requirements 1.5
func test_key_text_matches_the_input_map_bindings() -> void:
	assert_array(key_mismatches(ControlsInfo.ROWS)).is_empty()


# Feature: controls-help, Property 4: Every listed action is read by the game
# Validates: Requirements 1.6
func test_every_listed_action_is_read_by_game_code() -> void:
	var sources: Array[String] = read_game_scripts(GAME_SCRIPT_ROOT)
	assert_int(sources.size()).is_greater(0)
	assert_array(unread_actions(ControlsInfo.ROWS, sources)).is_empty()


# Feature: controls-help, Req 1.2, 7.5
func test_controls_info_is_not_an_autoload() -> void:
	var names: Array[String] = []
	for info: Dictionary in ProjectSettings.get_property_list():
		var prop: String = info["name"]
		if prop.begins_with("autoload/"):
			names.append(prop.trim_prefix("autoload/"))
	names.sort()
	assert_array(names).is_equal(["AudioManager", "GameState"])


# Guard: a wrong action name in a copied row set must fail the existence and the reading checkers.
func test_guard_rejects_an_injected_unknown_action() -> void:
	var rows: Array = _copy_rows()
	(rows[3] as Dictionary)["actions"] = [&"flashlight_togle"]
	assert_array(missing_actions(rows)).is_equal(["flashlight_togle"])
	var sources: Array[String] = read_game_scripts(GAME_SCRIPT_ROOT)
	assert_array(unread_actions(rows, sources)).is_equal(["flashlight_togle"])
	assert_array(key_mismatches(rows)).has_size(1)


# Guard: wrong key text, or an action bound to a different key, must fail the key checker.
func test_guard_rejects_wrong_key_text_and_wrong_action() -> void:
	var wrong_text: Array = _copy_rows()
	(wrong_text[3] as Dictionary)["keys"] = "G"
	assert_array(key_mismatches(wrong_text)).has_size(1)
	var wrong_action: Array = _copy_rows()
	(wrong_action[2] as Dictionary)["actions"] = [&"interact"]
	assert_array(key_mismatches(wrong_action)).has_size(1)
	assert_array(missing_actions(wrong_action)).is_empty()
