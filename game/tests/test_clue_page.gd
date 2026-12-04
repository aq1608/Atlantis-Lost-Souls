extends GdUnitTestSuite
## Clue page tests: font-fit gate on the real Caveat font with Day1Hud.CLUE_BBCODE, and the static
## HUD page, dim and letter (Req 12.1, 12.2, 12.6, 12.19 to 12.31, 12.34, 12.35).

const FONT_PATH: String = "res://lost_souls/fonts/Caveat[wght].ttf"
const WGHT_TAG: int = 2003265652
const WINDOWS: Array[Vector2] = [
	Vector2(1152, 648),
	Vector2(1280, 720),
	Vector2(1920, 1080),
	Vector2(2560, 1440),
]
const HUD_SCENE: String = "res://lost_souls/ui/day1_hud.tscn"
const FADE_HEX: String = "291c1466"
const CLUE_TEXT_EXPECTED: String = (
	"The Atlantis went down wrong \u2014 fast, and in stages, like the sea was taking her "
	+ "a deck at a time. Water came through bulkheads that were sealed an hour ago. "
	+ "Whatever drowned the old land under us is taking the ship the same way. "
	+ "This was no accident. \u2014 crew, to whoever finds this"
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
	label.text = Day1Hud.CLUE_BBCODE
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
		print(
			(
				"CLUE_FIT %dx%d content=%d avail=%.1f width=%.1f font=%d"
				% [
					int(window.x),
					int(window.y),
					content,
					avail,
					label.size.x,
					ClueLayout.font_size(window.y)
				]
			)
		)
		assert_bool(float(content) <= avail).is_true()


# ---- Static HUD page, dim and letter (task 14.12) ----


func _spawn_hud() -> Day1Hud:
	var hud: Day1Hud = auto_free((load(HUD_SCENE) as PackedScene).instantiate()) as Day1Hud
	add_child(hud)
	await get_tree().process_frame
	return hud


func _words(text: String) -> PackedStringArray:
	var tag: RegEx = RegEx.create_from_string("\\[[^\\]]*\\]")
	var plain: RegEx = RegEx.create_from_string("[^a-z0-9 ]")
	var s: String = tag.sub(text, "", true).to_lower().replace("\n", " ")
	return plain.sub(s, "", true).split(" ", false)


func _faded_spans(code: String) -> Array[String]:
	var re: RegEx = RegEx.create_from_string("\\[color=#([0-9a-f]{8})\\]([^\\[]*)\\[/color\\]")
	var out: Array[String] = []
	for m: RegExMatch in re.search_all(code):
		out.append(m.get_string(2))
	return out


func test_clue_text_unchanged() -> void:
	assert_str(Day1Hud.CLUE_TEXT).is_equal(CLUE_TEXT_EXPECTED)


func test_node_tree_has_dim_page_letter_and_no_hint() -> void:
	var hud: Day1Hud = await _spawn_hud()
	var display: Control = hud.get_node("ClueDisplay") as Control
	var dim: Node = display.get_node("ClueDim")
	var page: Node = display.get_node("CluePage")
	assert_object(page.get_node("ClueLetter")).is_instanceof(RichTextLabel)
	assert_bool(dim.get_index() < page.get_index()).is_true()
	assert_int(display.find_children("*", "Label", true, false).size()).is_equal(0)
	assert_int(display.find_children("*", "Button", true, false).size()).is_equal(0)
	hud.show_clue()
	var shown: String = (page.get_node("ClueLetter") as RichTextLabel).get_parsed_text().to_lower()
	for word: String in ["close", "press", "esc", "[e]"]:
		assert_bool(shown.contains(word)).is_false()


func test_dim_is_black_45_full_rect_ignore_and_follows_open_state() -> void:
	var hud: Day1Hud = await _spawn_hud()
	var dim: ColorRect = hud.get_node("ClueDisplay/ClueDim") as ColorRect
	assert_that(dim.color).is_equal(Color(0, 0, 0, 0.45))
	assert_int(dim.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
	assert_float(dim.anchor_left).is_equal(0.0)
	assert_float(dim.anchor_top).is_equal(0.0)
	assert_float(dim.anchor_right).is_equal(1.0)
	assert_float(dim.anchor_bottom).is_equal(1.0)
	assert_float(dim.offset_right).is_equal(0.0)
	assert_float(dim.offset_bottom).is_equal(0.0)
	assert_bool(dim.is_visible_in_tree()).is_false()
	hud.show_clue()
	assert_bool(dim.is_visible_in_tree()).is_true()
	hud.hide_clue()
	assert_bool(dim.is_visible_in_tree()).is_true()
	_finish_tween(hud)
	assert_bool(dim.is_visible_in_tree()).is_false()


func test_page_size_and_centre_at_two_window_sizes() -> void:
	var hud: Day1Hud = await _spawn_hud()
	var page: TextureRect = hud.get_node("ClueDisplay/CluePage") as TextureRect
	for window: Vector2 in [Vector2(1152, 648), Vector2(1920, 1080)]:
		hud.layout_for(window)
		assert_float(page.size.x).is_equal_approx(window.y * 0.46, window.y * 0.46 * 0.01)
		assert_float(page.size.y).is_equal_approx(window.y * 0.78, window.y * 0.78 * 0.01)
		var centre: Vector2 = page.position + page.size * 0.5
		assert_float(centre.x).is_equal_approx(window.x * 0.5, window.x * 0.01)
		assert_float(centre.y).is_equal_approx(window.y * 0.5, window.y * 0.01)


func test_page_rotation_filter_and_letter_style() -> void:
	var hud: Day1Hud = await _spawn_hud()
	var page: TextureRect = hud.get_node("ClueDisplay/CluePage") as TextureRect
	var letter: RichTextLabel = page.get_node("ClueLetter") as RichTextLabel
	assert_float(page.rotation_degrees).is_equal_approx(-1.5, 0.1)
	assert_int(page.texture_filter).is_equal(CanvasItem.TEXTURE_FILTER_NEAREST)
	assert_object(page.texture).is_not_null()
	assert_bool(letter.bbcode_enabled).is_true()
	assert_that(letter.get_theme_color("default_color")).is_equal(Day1Hud.INK_COLOUR)
	var font: Font = letter.get_theme_font("normal_font")
	assert_bool(font.resource_path.ends_with("Caveat[wght].ttf")).is_true()


func test_page_texture_is_scribble_free_base_paper() -> void:
	var hud: Day1Hud = await _spawn_hud()
	var page: TextureRect = hud.get_node("ClueDisplay/CluePage") as TextureRect
	var data: PackedByteArray = page.texture.get_image().get_data()
	var base: PackedByteArray = NotePaper.build_base(48, 80, NotePaper.CLUE_SEED).get_data()
	var inked: PackedByteArray = NotePaper.build(48, 80, NotePaper.CLUE_SEED).get_data()
	assert_bool(data == base).is_true()
	assert_bool(data == inked).is_false()


func test_default_show_clue_shows_letter_and_other_text_is_escaped() -> void:
	var hud: Day1Hud = await _spawn_hud()
	var letter: RichTextLabel = hud.get_node("ClueDisplay/CluePage/ClueLetter") as RichTextLabel
	hud.show_clue()
	assert_str(letter.text).is_equal(Day1Hud.CLUE_BBCODE)
	hud.show_clue("x [b]y")
	assert_str(letter.get_parsed_text()).is_equal("x [b]y")


func test_clue_bbcode_line_layout() -> void:
	var lines: PackedStringArray = Day1Hud.CLUE_BBCODE.split("\n")
	var expected: Array[String] = [
		"To whoever finds this \u2014",
		"",
		(
			"The Atlantis went down wrong. Fast, and [color=#%s]in stages,[/color] " % FADE_HEX
			+ "like the sea was taking her a deck at a time."
		),
		"",
		"Water came through bulkheads that were sealed an hour ago.",
		"",
		(
			"Whatever drowned the old land [color=#%s]under us[/color] " % FADE_HEX
			+ "is taking the ship the same way."
		),
		"",
		"[b]This was no accident.[/b]",
		"",
		"[right]\u2014 crew[/right]",
	]
	assert_int(lines.size()).is_equal(expected.size())
	for i: int in expected.size():
		assert_str(lines[i]).is_equal(expected[i])


func test_letter_words_match_clue_text_with_greeting_and_signature_moved() -> void:
	var l: PackedStringArray = _words(Day1Hud.CLUE_BBCODE)
	var t: PackedStringArray = _words(Day1Hud.CLUE_TEXT)
	assert_int(l.size()).is_equal(53)
	assert_int(t.size()).is_equal(53)
	assert_array(l.slice(0, 4)).is_equal(t.slice(t.size() - 4))
	assert_array(l.slice(4, l.size() - 1)).is_equal(t.slice(0, t.size() - 5))
	assert_str(l[l.size() - 1]).is_equal(t[t.size() - 5])


func test_only_two_phrases_are_water_damaged_at_40_percent() -> void:
	var spans: Array[String] = _faded_spans(Day1Hud.CLUE_BBCODE)
	assert_array(spans).is_equal(["in stages,", "under us"])
	var tags: RegEx = RegEx.create_from_string("\\[color=#([0-9a-f]{8})\\]")
	var found: Array[RegExMatch] = tags.search_all(Day1Hud.CLUE_BBCODE)
	assert_int(found.size()).is_equal(2)
	assert_str(Color(Day1Hud.INK_COLOUR, 0.40).to_html(true)).is_equal(FADE_HEX)
	for m: RegExMatch in found:
		var alpha: float = m.get_string(1).substr(6, 2).hex_to_int() / 255.0
		assert_bool(alpha >= 0.35 and alpha <= 0.45).is_true()
	for phrase: String in ["water", "bulkheads", "no accident"]:
		for span: String in spans:
			assert_bool(span.to_lower().contains(phrase)).is_false()
		assert_bool(Day1Hud.CLUE_BBCODE.to_lower().contains(phrase)).is_true()


# Feature: sunken-ship-day-1, Req 12.34, 12.35
# Validates: show_clue makes is_clue_open() true in the same frame and hide_clue makes it false at
# once while the display fades out. The HUD only owns this flag: it never touches GameState. The
# GameState flag is set by day1_scene.gd (covered by the interact flow in test_day1_smoke.gd).
func test_open_and_close_flags_are_instant_display_fades_out() -> void:
	var hud: Day1Hud = await _spawn_hud()
	var display: Control = hud.get_node("ClueDisplay") as Control
	var dim: ColorRect = hud.get_node("ClueDisplay/ClueDim") as ColorRect
	var before: bool = GameState.clue_found
	hud.show_clue()
	assert_bool(hud.is_clue_open()).is_true()
	assert_bool(display.visible).is_true()
	assert_bool(GameState.clue_found).is_equal(before)
	hud.hide_clue()
	assert_bool(hud.is_clue_open()).is_false()
	assert_bool(display.visible).is_true()
	assert_bool(dim.visible).is_true()
	assert_bool(GameState.clue_found).is_equal(before)
	_finish_tween(hud)
	assert_bool(display.visible).is_false()
	assert_bool(hud.is_clue_open()).is_false()
	GameState.mark_clue_found()
	assert_bool(GameState.clue_found).is_true()
	GameState.reset()


# ---- Tween timing, driven by custom_step (task 14.14) ----


## Pause the clue tween so only custom_step advances it, and return it.
func _pause_tween(hud: Day1Hud) -> Tween:
	var tween: Tween = hud.clue_tween()
	assert_object(tween).is_not_null()
	tween.pause()
	return tween


## Run the current clue tween to its end with no real waiting.
func _finish_tween(hud: Day1Hud) -> void:
	var tween: Tween = _pause_tween(hud)
	tween.custom_step(1.0)


func test_open_fade_and_slide_midpoint_and_end() -> void:
	var hud: Day1Hud = await _spawn_hud()
	var page: TextureRect = hud.get_node("ClueDisplay/CluePage") as TextureRect
	var dim: ColorRect = hud.get_node("ClueDisplay/ClueDim") as ColorRect
	hud.show_clue()
	var rest_y: float = page.position.y - Day1Hud.CLUE_SLIDE_PX
	assert_float(Day1Hud.CLUE_SLIDE_PX).is_equal(24.0)
	assert_float(page.modulate.a).is_equal_approx(0.0, 0.001)
	var tween: Tween = _pause_tween(hud)
	tween.custom_step(0.125)
	assert_bool(hud.is_clue_open()).is_true()
	assert_float(page.modulate.a).is_equal_approx(0.5, 0.02)
	assert_float(dim.modulate.a).is_equal_approx(0.5, 0.02)
	assert_float(page.position.y - rest_y).is_equal_approx(12.0, 0.5)
	tween.custom_step(0.105)
	assert_float(page.modulate.a).is_less(1.0)
	tween.custom_step(0.04)
	assert_float(page.modulate.a).is_equal_approx(1.0, 0.001)
	assert_float(dim.modulate.a).is_equal_approx(1.0, 0.001)
	assert_float(page.position.y).is_equal_approx(rest_y, 0.01)
	assert_bool(_display_visible(hud)).is_true()


func _display_visible(hud: Day1Hud) -> bool:
	return (hud.get_node("ClueDisplay") as Control).visible


func test_close_fade_goes_1_to_0_then_hides() -> void:
	var hud: Day1Hud = await _spawn_hud()
	var page: TextureRect = hud.get_node("ClueDisplay/CluePage") as TextureRect
	var dim: ColorRect = hud.get_node("ClueDisplay/ClueDim") as ColorRect
	hud.show_clue()
	_finish_tween(hud)
	assert_float(page.modulate.a).is_equal_approx(1.0, 0.001)
	hud.hide_clue()
	assert_bool(hud.is_clue_open()).is_false()
	var tween: Tween = _pause_tween(hud)
	tween.custom_step(0.075)
	assert_float(page.modulate.a).is_equal_approx(0.5, 0.02)
	assert_float(dim.modulate.a).is_equal_approx(0.5, 0.02)
	assert_bool(_display_visible(hud)).is_true()
	tween.custom_step(0.085)
	assert_bool(_display_visible(hud)).is_false()
	assert_bool(dim.visible).is_false()
	assert_bool(hud.is_clue_open()).is_false()


func test_rapid_show_hide_show_leaves_page_open_visible_and_at_rest() -> void:
	var hud: Day1Hud = await _spawn_hud()
	var page: TextureRect = hud.get_node("ClueDisplay/CluePage") as TextureRect
	var dim: ColorRect = hud.get_node("ClueDisplay/ClueDim") as ColorRect
	hud.show_clue()
	var rest_y: float = page.position.y - Day1Hud.CLUE_SLIDE_PX
	hud.hide_clue()
	hud.show_clue()
	assert_bool(hud.is_clue_open()).is_true()
	assert_bool(hud.clue_tween().is_valid()).is_true()
	var tween: Tween = _pause_tween(hud)
	tween.custom_step(0.3)
	assert_bool(hud.is_clue_open()).is_true()
	assert_bool(_display_visible(hud)).is_true()
	assert_bool(page.visible).is_true()
	assert_bool(dim.visible).is_true()
	assert_float(page.modulate.a).is_equal_approx(1.0, 0.001)
	assert_float(dim.modulate.a).is_equal_approx(1.0, 0.001)
	assert_float(page.position.y).is_equal_approx(rest_y, 0.01)


func test_show_ending_closes_page_instantly() -> void:
	var hud: Day1Hud = await _spawn_hud()
	hud.show_clue()
	hud.show_ending()
	assert_bool(hud.is_clue_open()).is_false()
	assert_bool(_display_visible(hud)).is_false()


func test_show_catch_closes_page_instantly() -> void:
	var hud: Day1Hud = await _spawn_hud()
	hud.show_clue()
	hud.show_catch(1.0)
	assert_bool(hud.is_clue_open()).is_false()
	assert_bool(_display_visible(hud)).is_false()


func test_clue_tweens_use_engine_delta_not_timers() -> void:
	var source: String = FileAccess.get_file_as_string("res://lost_souls/ui/day1_hud.gd")
	assert_str(source).is_not_empty()
	assert_bool(source.contains("create_timer")).is_false()
	var hud: Day1Hud = await _spawn_hud()
	hud.show_clue()
	var tween: Tween = hud.clue_tween()
	assert_bool(tween.is_running()).is_true()
	assert_bool(tween.is_valid()).is_true()


func test_show_clue_hides_hint_and_close_does_not_restore_it() -> void:
	var hud: Day1Hud = await _spawn_hud()
	var hint: Label = hud.get("_hint_line") as Label
	hud.show_hint()
	assert_bool(hint.visible).is_true()
	hud.show_clue()
	assert_bool(hint.visible).is_false()
	hud.hide_clue()
	_finish_tween(hud)
	assert_bool(hint.visible).is_false()
