# Feature: prologue -- PrologueInfo strings, timings and fade functions (Task 1.3).
# Pure data and pure functions, no scene. The exact-string check is a static helper that returns a
# problem list, so the guard can feed it an altered copy and prove it fails.
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible.
const FUZZER_SEED: int = 42
## Minimum fuzzer iterations per property test (500+ per the testing rule).
const FUZZER_ITERATIONS: int = 500
const EPS: float = 0.0001

## The five lines, written out here on purpose. Line 4 has no full stop; line 5 ends with three
## ASCII dots. Do not read these from PrologueInfo.
const EXPECTED_LINES: Array[String] = [
	"The Atlantis anchored inside the old caldera.",
	"The night she overturned, all crew were trapped within.",
	"You wake to find yourself a soul.",
	"Seven days to find out what happened",
	"Before your soul gets trapped in the Atlantis forever...",
]


## Problems found when comparing actual lines with expected lines, character for character.
static func line_mismatches(actual: Array[String], expected: Array[String]) -> Array[String]:
	var bad: Array[String] = []
	if actual.size() != expected.size():
		bad.append("count: have %d, want %d" % [actual.size(), expected.size()])
	for i: int in range(mini(actual.size(), expected.size())):
		if actual[i] != expected[i]:
			bad.append("line %d: have '%s', want '%s'" % [i + 1, actual[i], expected[i]])
	return bad


# Feature: prologue, Req 1.1
func test_stage_enum_order() -> void:
	assert_int(PrologueInfo.Stage.TITLE).is_equal(0)
	assert_int(PrologueInfo.Stage.SINKING).is_equal(1)
	assert_int(PrologueInfo.Stage.TEXT).is_equal(2)
	assert_int(PrologueInfo.Stage.DONE).is_equal(3)
	assert_int(PrologueInfo.Stage.size()).is_equal(4)


# Feature: prologue, Req 1.2, 1.3
func test_timing_constants_and_text_total() -> void:
	assert_float(PrologueInfo.SINKING_S).is_equal(12.0)
	assert_float(PrologueInfo.LINE_INTERVAL_S).is_equal(2.0)
	assert_float(PrologueInfo.LINE_FADE_IN_S).is_equal(0.5)
	assert_float(PrologueInfo.LAST_LINE_HOLD_S).is_equal(3.0)
	assert_float(PrologueInfo.LINES_FADE_OUT_S).is_equal(0.5)
	assert_float(PrologueInfo.DAY_FADE_S).is_equal(1.0)
	assert_float(PrologueInfo.CARD_GUARD_S).is_equal_approx(0.4, EPS)
	assert_float(PrologueInfo.TEXT_S).is_equal(12.0)
	assert_float(PrologueInfo.LAST_LINE_START_S).is_equal(8.0)
	assert_float(PrologueInfo.DAY_START_S).is_equal(11.0)
	assert_float(PrologueInfo.TOTAL_S).is_equal(24.0)
	var sum: float = 4.0 * PrologueInfo.LINE_INTERVAL_S
	sum += PrologueInfo.LAST_LINE_HOLD_S + PrologueInfo.DAY_FADE_S
	assert_float(PrologueInfo.TEXT_S).is_equal(sum)
	assert_float(PrologueInfo.TOTAL_S).is_equal(PrologueInfo.SINKING_S + PrologueInfo.TEXT_S)


# Feature: prologue, Req 1.4
func test_stage_at_boundaries_and_negative_time() -> void:
	assert_int(PrologueInfo.stage_at(-5.0)).is_equal(PrologueInfo.Stage.SINKING)
	assert_int(PrologueInfo.stage_at(0.0)).is_equal(PrologueInfo.Stage.SINKING)
	assert_int(PrologueInfo.stage_at(11.999)).is_equal(PrologueInfo.Stage.SINKING)
	assert_int(PrologueInfo.stage_at(12.0)).is_equal(PrologueInfo.Stage.TEXT)
	assert_int(PrologueInfo.stage_at(23.999)).is_equal(PrologueInfo.Stage.TEXT)
	assert_int(PrologueInfo.stage_at(24.0)).is_equal(PrologueInfo.Stage.DONE)
	assert_int(PrologueInfo.stage_at(1000.0)).is_equal(PrologueInfo.Stage.DONE)
	assert_float(PrologueInfo.text_time(3.0)).is_equal(0.0)
	assert_float(PrologueInfo.text_time(14.0)).is_equal(2.0)
	assert_float(PrologueInfo.text_time(500.0)).is_equal(PrologueInfo.TEXT_S)


# Feature: prologue, Req 6.1
# Guard: an altered copy of the real lines must be flagged by the same comparison.
func test_text_lines_match_the_exact_strings() -> void:
	assert_array(line_mismatches(PrologueInfo.TEXT_LINES, EXPECTED_LINES)).is_empty()
	assert_int(PrologueInfo.TEXT_LINES.size()).is_equal(5)
	for i: int in range(EXPECTED_LINES.size()):
		assert_str(PrologueInfo.TEXT_LINES[i]).is_equal(EXPECTED_LINES[i])
	var stop_added: Array[String] = PrologueInfo.TEXT_LINES.duplicate()
	stop_added[3] = stop_added[3] + "."
	assert_array(line_mismatches(stop_added, EXPECTED_LINES)).has_size(1)
	var unicode_dots: Array[String] = PrologueInfo.TEXT_LINES.duplicate()
	unicode_dots[4] = unicode_dots[4].trim_suffix("...") + char(0x2026)
	assert_array(line_mismatches(unicode_dots, EXPECTED_LINES)).has_size(1)
	var one_char_off: Array[String] = PrologueInfo.TEXT_LINES.duplicate()
	one_char_off[0] = one_char_off[0].replace("anchored", "anchorad")
	assert_array(line_mismatches(one_char_off, EXPECTED_LINES)).has_size(1)
	var short_copy: Array[String] = PrologueInfo.TEXT_LINES.duplicate()
	short_copy.remove_at(2)
	assert_array(line_mismatches(short_copy, EXPECTED_LINES)).is_not_empty()


# Feature: prologue, Req 6.1
func test_line_four_has_no_full_stop_and_line_five_has_three_ascii_dots() -> void:
	var line4: String = PrologueInfo.TEXT_LINES[3]
	var line5: String = PrologueInfo.TEXT_LINES[4]
	assert_bool(line4.ends_with(".")).is_false()
	assert_bool(line5.ends_with("...")).is_true()
	assert_bool(line5.ends_with("....")).is_false()
	assert_bool(line5.contains(char(0x2026))).is_false()
	for line: String in PrologueInfo.TEXT_LINES:
		for i: int in range(line.length()):
			assert_bool(line.unicode_at(i) < 128).is_true()


# Feature: prologue, Req 2.2, 6.6
func test_title_prompt_and_day_strings() -> void:
	assert_str(PrologueInfo.TITLE_TEXT).is_equal("ATLANTIS: LOST SOULS")
	assert_str(PrologueInfo.PROMPT_TEXT).is_equal("Click to begin")
	assert_str(PrologueInfo.DAY_TEXT).is_equal("DAY 1")
	assert_str(PrologueInfo.DAY_LINE_TEXT).is_equal("DAY 1 - 7 DAYS REMAIN")


# Feature: prologue, Property 9: The lines appear one at a time and stay
# Validates: Requirements 6.3, 6.4
func test_line_alpha_fades_in_one_at_a_time(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var index: int = mini(int(fuzzer.next_value() * 5.0), 4)
	var a: float = fuzzer.next_value() * PrologueInfo.TEXT_S
	var b: float = fuzzer.next_value() * PrologueInfo.TEXT_S
	var lo: float = minf(a, b)
	var hi: float = maxf(a, b)
	var start: float = float(index) * PrologueInfo.LINE_INTERVAL_S
	var alpha_lo: float = PrologueInfo.line_alpha(index, lo)
	var alpha_hi: float = PrologueInfo.line_alpha(index, hi)
	assert_float(alpha_lo).is_between(0.0, 1.0)
	assert_float(alpha_hi).is_between(0.0, 1.0)
	assert_bool(alpha_lo <= alpha_hi).is_true()
	if lo <= start:
		assert_float(alpha_lo).is_equal(0.0)
	if lo >= start + PrologueInfo.LINE_FADE_IN_S:
		assert_float(alpha_lo).is_equal(1.0)
	if alpha_lo > 0.0:
		assert_bool(lo > start).is_true()


# Feature: prologue, Property 10: The DAY 1 fade values stay in range and the black never returns
# Validates: Requirements 6.6
func test_fade_alphas_stay_in_range_and_black_never_returns(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var a: float = fuzzer.next_value() * PrologueInfo.TEXT_S
	var b: float = fuzzer.next_value() * PrologueInfo.TEXT_S
	var lo: float = minf(a, b)
	var hi: float = maxf(a, b)
	for t: float in [lo, hi]:
		assert_float(PrologueInfo.lines_alpha(t)).is_between(0.0, 1.0)
		assert_float(PrologueInfo.day_alpha(t)).is_between(0.0, 1.0)
		assert_float(PrologueInfo.black_alpha(t)).is_between(0.0, 1.0)
	assert_bool(PrologueInfo.black_alpha(hi) <= PrologueInfo.black_alpha(lo)).is_true()
	assert_bool(PrologueInfo.lines_alpha(hi) <= PrologueInfo.lines_alpha(lo)).is_true()
	if lo <= PrologueInfo.DAY_START_S:
		assert_float(PrologueInfo.day_alpha(lo)).is_equal(0.0)
	if lo >= PrologueInfo.DAY_START_S + PrologueInfo.DAY_FADE_S:
		assert_float(PrologueInfo.day_alpha(lo)).is_equal(0.0)


# Feature: prologue, Req 6.5
func test_last_line_holds_three_seconds_before_the_day_one_fade() -> void:
	var start: float = PrologueInfo.LAST_LINE_START_S
	assert_float(PrologueInfo.DAY_START_S - start).is_equal(PrologueInfo.LAST_LINE_HOLD_S)
	assert_float(PrologueInfo.line_alpha(4, start)).is_equal(0.0)
	var t: float = start + PrologueInfo.LINE_FADE_IN_S
	while t <= PrologueInfo.DAY_START_S:
		assert_float(PrologueInfo.line_alpha(4, t)).is_equal(1.0)
		assert_float(PrologueInfo.lines_alpha(t)).is_equal(1.0)
		assert_float(PrologueInfo.black_alpha(t)).is_equal(1.0)
		t += 0.25
	var gone: float = PrologueInfo.DAY_START_S + PrologueInfo.LINES_FADE_OUT_S
	assert_float(PrologueInfo.lines_alpha(gone)).is_equal(0.0)
	assert_float(PrologueInfo.black_alpha(PrologueInfo.TEXT_S)).is_equal(0.0)


# Feature: prologue, Req 1.5
func test_prologue_info_is_not_an_autoload() -> void:
	var names: Array[String] = []
	for info: Dictionary in ProjectSettings.get_property_list():
		var prop: String = info["name"]
		if prop.begins_with("autoload/"):
			names.append(prop.trim_prefix("autoload/"))
	names.sort()
	assert_array(names).is_equal(["AudioManager", "GameState"])
