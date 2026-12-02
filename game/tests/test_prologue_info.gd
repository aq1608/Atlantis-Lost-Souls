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
	"The night she sank, all crew were trapped within.",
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
	assert_float(PrologueInfo.SINKING_S).is_equal(20.0)
	assert_float(PrologueInfo.LINE_SLOT_S).is_equal(3.0)
	assert_float(PrologueInfo.LAST_LINE_SLOT_S).is_equal(4.0)
	assert_float(PrologueInfo.LINE_FADE_S).is_equal(0.5)
	assert_float(PrologueInfo.DAY_FADE_S).is_equal(1.0)
	assert_float(PrologueInfo.CARD_GUARD_S).is_equal_approx(0.4, EPS)
	assert_float(PrologueInfo.DAY_START_S).is_equal(16.0)
	assert_float(PrologueInfo.TEXT_S).is_equal(17.0)
	assert_float(PrologueInfo.TOTAL_S).is_equal(37.0)
	var day_start: float = 4.0 * PrologueInfo.LINE_SLOT_S + PrologueInfo.LAST_LINE_SLOT_S
	assert_float(PrologueInfo.DAY_START_S).is_equal(day_start)
	assert_float(PrologueInfo.TEXT_S).is_equal(day_start + PrologueInfo.DAY_FADE_S)
	assert_float(PrologueInfo.TOTAL_S).is_equal(PrologueInfo.SINKING_S + PrologueInfo.TEXT_S)


# Feature: prologue, Req 1.4
func test_stage_at_boundaries_and_negative_time() -> void:
	assert_int(PrologueInfo.stage_at(-5.0)).is_equal(PrologueInfo.Stage.SINKING)
	assert_int(PrologueInfo.stage_at(0.0)).is_equal(PrologueInfo.Stage.SINKING)
	assert_int(PrologueInfo.stage_at(19.999)).is_equal(PrologueInfo.Stage.SINKING)
	assert_int(PrologueInfo.stage_at(20.0)).is_equal(PrologueInfo.Stage.TEXT)
	assert_int(PrologueInfo.stage_at(36.999)).is_equal(PrologueInfo.Stage.TEXT)
	assert_int(PrologueInfo.stage_at(37.0)).is_equal(PrologueInfo.Stage.DONE)
	assert_int(PrologueInfo.stage_at(1000.0)).is_equal(PrologueInfo.Stage.DONE)
	assert_float(PrologueInfo.text_time(3.0)).is_equal(0.0)
	assert_float(PrologueInfo.text_time(22.0)).is_equal(2.0)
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


# Feature: prologue, Property 9: One line at a time
# Validates: Requirements 22.10, 22.11
func test_line_alpha_fades_in_one_at_a_time(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var t: float = fuzzer.next_value() * PrologueInfo.TEXT_S
	var visible_count: int = 0
	for i: int in range(PrologueInfo.TEXT_LINES.size()):
		var alpha: float = PrologueInfo.line_alpha(i, t)
		assert_float(alpha).is_between(0.0, 1.0)
		if alpha > 0.0:
			visible_count += 1
	assert_int(visible_count).is_less_equal(1)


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
	if lo <= PrologueInfo.DAY_START_S:
		assert_float(PrologueInfo.day_alpha(lo)).is_equal(0.0)
	if lo >= PrologueInfo.DAY_START_S + PrologueInfo.DAY_FADE_S:
		assert_float(PrologueInfo.day_alpha(lo)).is_equal(0.0)


# Feature: prologue, Req 22.10, 22.12
func test_each_line_reaches_one_during_its_hold_and_order_is_unchanged() -> void:
	var last: int = PrologueInfo.TEXT_LINES.size() - 1
	for i: int in range(PrologueInfo.TEXT_LINES.size()):
		var start: float = float(i) * PrologueInfo.LINE_SLOT_S
		var slot: float = PrologueInfo.LAST_LINE_SLOT_S if i == last else PrologueInfo.LINE_SLOT_S
		assert_float(PrologueInfo.line_alpha(i, start)).is_equal(0.0)
		assert_float(PrologueInfo.line_alpha(i, start + slot)).is_equal(0.0)
		assert_float(PrologueInfo.line_alpha(i, start + 0.25)).is_equal_approx(0.5, EPS)
		var t: float = start + PrologueInfo.LINE_FADE_S
		while t <= start + slot - PrologueInfo.LINE_FADE_S:
			assert_float(PrologueInfo.line_alpha(i, t)).is_equal(1.0)
			assert_float(PrologueInfo.black_alpha(t)).is_equal(1.0)
			t += 0.25
		assert_str(PrologueInfo.TEXT_LINES[i]).is_equal(EXPECTED_LINES[i])
	assert_float(PrologueInfo.DAY_START_S).is_equal(
		float(last) * PrologueInfo.LINE_SLOT_S + PrologueInfo.LAST_LINE_SLOT_S
	)
	assert_float(PrologueInfo.black_alpha(PrologueInfo.TEXT_S)).is_equal(0.0)


# Feature: prologue-sound, Property 22: The shot at a time
# Validates: Requirements 15.3, 15.4
func test_shot_at_is_deck_before_the_cut_and_exterior_from_it(
	fuzzer := FloatFuzzer.new(-5.0, 45.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var a: float = fuzzer.next_value()
	var b: float = fuzzer.next_value()
	var lo: float = minf(a, b)
	var hi: float = maxf(a, b)
	for t: float in [lo, hi]:
		var want: PrologueInfo.Shot = (
			PrologueInfo.Shot.DECK if t < PrologueInfo.CUT_S else PrologueInfo.Shot.EXTERIOR
		)
		assert_int(PrologueInfo.shot_at(t)).is_equal(want)
	# Over an increasing sequence the shot changes at most once.
	var changes: int = 0
	var previous: int = PrologueInfo.shot_at(lo)
	var t_seq: float = lo
	for _i: int in range(50):
		t_seq += (hi - lo) / 50.0 + 0.01
		var now: int = PrologueInfo.shot_at(t_seq)
		if now != previous:
			changes += 1
		previous = now
	assert_int(changes).is_less_equal(1)
	assert_int(PrologueInfo.shot_at(-1.0)).is_equal(PrologueInfo.Shot.DECK)
	assert_int(PrologueInfo.shot_at(PrologueInfo.CUT_S)).is_equal(PrologueInfo.Shot.EXTERIOR)


# Feature: prologue-sound, Req 15.1
func test_cut_is_before_the_end_of_the_shot() -> void:
	assert_float(PrologueInfo.CUT_S).is_equal(6.0)
	assert_bool(PrologueInfo.CUT_S > 0.0).is_true()
	assert_bool(PrologueInfo.CUT_S < PrologueInfo.SINKING_S).is_true()


# Feature: prologue-sound, Property 28: The fade is a monotone ramp and the shot ends with it
# Validates: Requirements 27.1, 27.2
func test_fade_is_a_monotone_ramp_and_the_shot_ends_with_it(
	fuzzer := FloatFuzzer.new(-5.0, 45.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var a: float = fuzzer.next_value()
	var b: float = fuzzer.next_value()
	var lo: float = minf(a, b)
	var hi: float = maxf(a, b)
	assert_bool(PrologueInfo.fade_alpha(lo) <= PrologueInfo.fade_alpha(hi)).is_true()
	for t: float in [lo, hi]:
		assert_float(PrologueInfo.fade_alpha(t)).is_between(0.0, 1.0)
		if t <= PrologueInfo.FADE_START_S:
			assert_float(PrologueInfo.fade_alpha(t)).is_equal(0.0)
		if t >= PrologueInfo.FADE_END_S:
			assert_float(PrologueInfo.fade_alpha(t)).is_equal(1.0)
		assert_bool(PrologueInfo.shot_visible_at(t)).is_equal(t < PrologueInfo.FADE_END_S)


# Feature: prologue-sound, Req 27.1, 27.2
func test_fade_constants_state_the_request() -> void:
	assert_float(PrologueInfo.FADE_START_S).is_equal(18.0)
	assert_float(PrologueInfo.FADE_END_S).is_equal(19.5)
	assert_float(PrologueInfo.SINKING_S).is_equal(20.0)
	assert_float(PrologueInfo.SINKING_S - PrologueInfo.FADE_END_S).is_equal_approx(0.5, EPS)
	assert_float(PrologueInfo.FADE_END_S - PrologueInfo.FADE_START_S).is_equal_approx(1.5, EPS)


# Feature: prologue-sound, Req 27.1, 27.2
func test_fade_is_pure_and_clamped() -> void:
	assert_float(PrologueInfo.fade_alpha(-3.0)).is_equal(0.0)
	assert_float(PrologueInfo.fade_alpha(0.0)).is_equal(0.0)
	assert_float(PrologueInfo.fade_alpha(18.0)).is_equal(0.0)
	assert_float(PrologueInfo.fade_alpha(18.75)).is_equal_approx(0.5, EPS)
	assert_float(PrologueInfo.fade_alpha(19.5)).is_equal(1.0)
	assert_float(PrologueInfo.fade_alpha(500.0)).is_equal(1.0)
	assert_float(PrologueInfo.fade_alpha(18.75)).is_equal(PrologueInfo.fade_alpha(18.75))
	assert_bool(PrologueInfo.shot_visible_at(-1.0)).is_true()
	assert_bool(PrologueInfo.shot_visible_at(19.499)).is_true()
	assert_bool(PrologueInfo.shot_visible_at(19.5)).is_false()
	assert_bool(PrologueInfo.shot_visible_at(20.0)).is_false()


# Feature: prologue, Req 1.5
func test_prologue_info_is_not_an_autoload() -> void:
	var names: Array[String] = []
	for info: Dictionary in ProjectSettings.get_property_list():
		var prop: String = info["name"]
		if prop.begins_with("autoload/"):
			names.append(prop.trim_prefix("autoload/"))
	names.sort()
	assert_array(names).is_equal(["AudioManager", "GameState"])
