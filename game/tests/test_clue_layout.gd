# Feature: sunken-ship-day-1, Properties 15 to 17 for ClueLayout (task 14.7).
# Pure geometry and BBCode escaping. No scene or autoload access.
extends GdUnitTestSuite

## Fixed seed so every property run is reproducible.
const FUZZER_SEED: int = 42
## Minimum iterations per property.
const FUZZER_ITERATIONS: int = 500
## Token pool for Property 17: letters, space, brackets, slash, "b", "lb" and "color=".
const TOKENS: Array[String] = [
	"a", "Z", "q", "m", " ", "[", "]", "/", "b", "lb", "color=",
]
const MAX_TEXT_LEN: int = 40


# Feature: sunken-ship-day-1, Property 15: Page geometry scales with window height
# Validates: Requirements 12.19
func test_page_geometry_scales_with_window_height() -> void:
	seed(FUZZER_SEED)
	var heights: Fuzzer = Fuzzers.rangei(360, 2160)
	var aspects: Fuzzer = FloatFuzzer.new(1.0, 3.0)
	for iteration: int in range(FUZZER_ITERATIONS):
		var h: float = float(heights.next_value() as int)
		var aspect: float = aspects.next_value() as float
		var window: Vector2 = Vector2(h * aspect, h)
		var page: Rect2 = ClueLayout.page_rect(window)
		assert_float(page.size.x).is_between(h * 0.46 * 0.99, h * 0.46 * 1.01)
		assert_float(page.size.y).is_between(h * 0.78 * 0.99, h * 0.78 * 1.01)
		assert_float(page.get_center().distance_to(window * 0.5)).is_less_equal(1.0)
		assert_bool(Rect2(Vector2.ZERO, window).encloses(page)).is_true()


# Feature: sunken-ship-day-1, Property 16: Font size is proportional to window height and never
# below 22 at 648
# Validates: Requirements 12.23
func test_font_size_is_proportional_and_monotonic() -> void:
	seed(FUZZER_SEED)
	var heights: Fuzzer = Fuzzers.rangei(648, 4320)
	var steps: Fuzzer = Fuzzers.rangei(0, 600)
	for iteration: int in range(FUZZER_ITERATIONS):
		var h: float = float(heights.next_value() as int)
		var larger: float = h + float(steps.next_value() as int)
		var size: int = ClueLayout.font_size(h)
		assert_int(size).is_greater_equal(22)
		assert_float(absf(float(size) - 22.0 * h / 648.0)).is_less_equal(0.5)
		assert_int(ClueLayout.font_size(larger)).is_greater_equal(size)


func _random_text(rng: RandomNumberGenerator) -> String:
	var target: int = rng.randi_range(0, MAX_TEXT_LEN)
	var text: String = ""
	for attempt: int in range(MAX_TEXT_LEN):
		var token: String = TOKENS[rng.randi_range(0, TOKENS.size() - 1)]
		if text.length() + token.length() > target:
			break
		text += token
	return text


# Feature: sunken-ship-day-1, Property 17: Escaped text renders as itself
# Validates: Requirements 12.1, 12.24
func test_escaped_text_renders_as_itself() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = FUZZER_SEED
	for iteration: int in range(FUZZER_ITERATIONS):
		var text: String = _random_text(rng)
		var label: RichTextLabel = RichTextLabel.new()
		label.bbcode_enabled = true
		label.text = ClueLayout.escape_bbcode(text)
		assert_str(label.get_parsed_text()).is_equal(text)
		label.free()


func test_layout_at_1152_by_648() -> void:
	var page: Rect2 = ClueLayout.page_rect(Vector2(1152.0, 648.0))
	assert_float(page.size.x).is_equal_approx(298.08, 0.1)
	assert_float(page.size.y).is_equal_approx(505.44, 0.1)
	assert_int(ClueLayout.font_size(648.0)).is_equal(22)


func test_layout_at_1920_by_1080() -> void:
	var page: Rect2 = ClueLayout.page_rect(Vector2(1920.0, 1080.0))
	assert_float(page.size.x).is_equal_approx(496.8, 0.1)
	assert_float(page.size.y).is_equal_approx(842.4, 0.1)
	assert_int(ClueLayout.font_size(1080.0)).is_equal(37)
