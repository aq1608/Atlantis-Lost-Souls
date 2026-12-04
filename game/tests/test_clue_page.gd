extends GdUnitTestSuite
## Font-fit gate for the clue letter on the real Caveat font (Req 12.22, 12.23, 12.26).
## Task 14.12 swaps the local letter copy for Day1Hud.CLUE_BBCODE.

const FONT_PATH: String = "res://lost_souls/fonts/Caveat[wght].ttf"
const WGHT_TAG: int = 2003265652
const WINDOWS: Array[Vector2] = [
	Vector2(1152, 648),
	Vector2(1280, 720),
	Vector2(1920, 1080),
	Vector2(2560, 1440),
]

# Test-local copy of Req 12.26.
const LETTER_BBCODE: String = (
	"To whoever finds this \u2014\n\n"
	+ "The Atlantis went down wrong. Fast, and [color=#291c1466]in stages,[/color] "
	+ "like the sea was taking her a deck at a time.\n\n"
	+ "Water came through bulkheads that were sealed an hour ago.\n\n"
	+ "Whatever drowned the old land [color=#291c1466]under us[/color] "
	+ "is taking the ship the same way.\n\n"
	+ "[b]This was no accident.[/b]\n\n"
	+ "[right]\u2014 crew[/right]"
)


func _build_label(window: Vector2) -> RichTextLabel:
	var font: FontFile = load(FONT_PATH) as FontFile
	var bold: FontVariation = FontVariation.new()
	bold.base_font = font
	bold.variation_opentype = {WGHT_TAG: 700.0}
	var page: Rect2 = ClueLayout.page_rect(window)
	var m: Vector4 = ClueLayout.letter_margins(page.size)
	var px: int = ClueLayout.font_size(window.y)
	var label: RichTextLabel = RichTextLabel.new()
	label.bbcode_enabled = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("normal_font", font)
	label.add_theme_font_override("bold_font", bold)
	label.add_theme_font_size_override("normal_font_size", px)
	label.add_theme_font_size_override("bold_font_size", px)
	label.add_theme_constant_override("line_separation", ClueLayout.line_separation(px))
	label.size = Vector2(page.size.x - m.x - m.z, page.size.y - m.y - m.w)
	label.custom_minimum_size = label.size
	label.text = LETTER_BBCODE
	return label


func test_letter_fits_real_caveat_at_every_window_size() -> void:
	assert_object(load(FONT_PATH)).is_not_null()
	for window: Vector2 in WINDOWS:
		var label: RichTextLabel = auto_free(_build_label(window))
		add_child(label)
		await get_tree().process_frame
		await get_tree().process_frame
		var content: int = label.get_content_height()
		var avail: float = label.size.y
		print("CLUE_FIT %dx%d content=%d avail=%.1f width=%.1f font=%d" % [
			int(window.x), int(window.y), content, avail, label.size.x,
			ClueLayout.font_size(window.y)])
		assert_bool(float(content) <= avail).is_true()
