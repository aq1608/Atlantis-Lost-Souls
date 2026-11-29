# Feature: web-export-and-addon-release, Req 21.1: the game and the addon make no network
# calls and never load from user://. Scans the GDScript source text; no scene is needed.
extends GdUnitTestSuite

const SCAN_ROOTS: PackedStringArray = [
	"res://lost_souls/",
	"res://addons/ps1_resurrect/",
]

const FORBIDDEN_TOKENS: PackedStringArray = [
	"user://",
	"HTTPRequest",
	"HTTPClient",
	"WebSocketPeer",
	"StreamPeerTCP",
	"PacketPeer",
	"ENetMultiplayerPeer",
	"JavaScriptBridge",
	"OS.shell_open",
]


## Pure. Returns one "line N: token" entry for each forbidden token on a code line.
## Lines whose first non-blank characters are "#" (comments and doc comments) are skipped.
static func find_violations(text: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var lines: PackedStringArray = text.split("\n")
	for i: int in range(lines.size()):
		var line: String = lines[i].strip_edges()
		if line.begins_with("#"):
			continue
		for token: String in FORBIDDEN_TOKENS:
			if line.contains(token):
				found.append("line %d: %s" % [i + 1, token])
	return found


## Collects every .gd path under dir_path, recursively.
static func collect_scripts(dir_path: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return out
	for sub: String in dir.get_directories():
		out.append_array(collect_scripts(dir_path.path_join(sub)))
	for file_name: String in dir.get_files():
		if file_name.ends_with(".gd"):
			out.append(dir_path.path_join(file_name))
	return out


## Scans every script under SCAN_ROOTS. Returns "file: line N: token" entries.
static func scan_tree() -> PackedStringArray:
	var report: PackedStringArray = PackedStringArray()
	for root: String in SCAN_ROOTS:
		for path: String in collect_scripts(root):
			var text: String = FileAccess.get_file_as_string(path)
			for hit: String in find_violations(text):
				report.append("%s: %s" % [path, hit])
	return report


# Req 21.1: the matcher catches a token and reports its line.
func test_matcher_catches_token_and_accepts_clean_text() -> void:
	var dirty: String = "var a: int = 1\nvar f := FileAccess.open(\"user://x\", FileAccess.READ)\n"
	var hits: PackedStringArray = find_violations(dirty)
	assert_int(hits.size()).is_equal(1)
	assert_str(hits[0]).is_equal("line 2: user://")
	var clean: String = "var a: int = 1\nfunc f() -> void:\n\tpass\n"
	assert_int(find_violations(clean).size()).is_equal(0)


# Req 21.1: comment-only lines are ignored, code lines are not.
func test_matcher_skips_comment_lines() -> void:
	var text: String = "# no HTTPRequest here\n\t## user:// is not used\nvar x: int = 0\n"
	assert_int(find_violations(text).size()).is_equal(0)
	assert_int(find_violations("OS.shell_open(url)").size()).is_equal(1)


# Req 21.1: the scan finds the scripts it is meant to scan.
func test_scan_roots_contain_scripts() -> void:
	for root: String in SCAN_ROOTS:
		assert_bool(collect_scripts(root).size() > 0).override_failure_message(
			"no .gd files found under %s" % root
		).is_true()


# Req 21.1: no game or addon script has network, user:// or shell calls.
func test_game_and_addon_have_no_network_or_user_path_access() -> void:
	var report: PackedStringArray = scan_tree()
	assert_array(Array(report)).override_failure_message(
		"forbidden tokens found:\n%s" % "\n".join(report)
	).is_empty()
