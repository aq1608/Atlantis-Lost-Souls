extends GdUnitTestSuite
## Properties 9 to 14 of NotePaper, the code-built paper image (Requirement 12).

const FUZZER_SEED: int = 42
const FUZZER_ITERATIONS: int = 500
const MAX_SEED: int = 2147483647
const CLUE_W: int = 64
const CLUE_H: int = 80


func _luma(c: Color) -> float:
	return 0.299 * c.r8 + 0.587 * c.g8 + 0.114 * c.b8


## Corner-relative distances (dx, dy) of a pixel from the torn corner.
func _corner_offsets(x: int, y: int, w: int, h: int, paper_seed: int) -> Vector2i:
	var corner: int = NotePaper.tear_corner(paper_seed)
	var dx: int = (w - 1 - x) if (corner == 1 or corner == 3) else x
	var dy: int = (h - 1 - y) if (corner == 2 or corner == 3) else y
	return Vector2i(dx, dy)


# Feature: sunken-ship-day-1, Property 9: Image size and format
# Validates: Requirements 12.13, 12.40, 12.44
func test_property_9_image_size_and_format(
	fuzzer_w := Fuzzers.rangei(16, 128),
	fuzzer_h := Fuzzers.rangei(16, 128),
	fuzzer_s := Fuzzers.rangei(0, MAX_SEED),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var w: int = fuzzer_w.next_value()
	var h: int = fuzzer_h.next_value()
	var img: Image = NotePaper.build(w, h, fuzzer_s.next_value())
	assert_int(img.get_width()).is_equal(w)
	assert_int(img.get_height()).is_equal(h)
	assert_int(img.get_format()).is_equal(Image.FORMAT_RGBA8)
	assert_bool(img.has_mipmaps()).is_false()


# Feature: sunken-ship-day-1, Property 10: Same seed and size give identical bytes
# Validates: Requirements 12.41, 12.45
func test_property_10_same_seed_same_bytes(
	fuzzer_w := Fuzzers.rangei(16, 128),
	fuzzer_h := Fuzzers.rangei(16, 128),
	fuzzer_s := Fuzzers.rangei(0, MAX_SEED),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var w: int = fuzzer_w.next_value()
	var h: int = fuzzer_h.next_value()
	var s: int = fuzzer_s.next_value()
	var a: PackedByteArray = NotePaper.build(w, h, s).get_data()
	var b: PackedByteArray = NotePaper.build(w, h, s).get_data()
	assert_bool(a == b).is_true()
	var other: PackedByteArray = NotePaper.build(CLUE_W, CLUE_H, s + 1).get_data()
	var base: PackedByteArray = NotePaper.build(CLUE_W, CLUE_H, s).get_data()
	assert_bool(other == base).is_false()


# Feature: sunken-ship-day-1, Property 11: Opaque pixels are opaque and in the paper colour range
# Validates: Requirements 12.42, 12.46
func test_property_11_opaque_pixels_in_paper_range(
	fuzzer_w := Fuzzers.rangei(16, 128),
	fuzzer_h := Fuzzers.rangei(16, 128),
	fuzzer_s := Fuzzers.rangei(0, MAX_SEED),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var w: int = fuzzer_w.next_value()
	var h: int = fuzzer_h.next_value()
	var img: Image = NotePaper.build(w, h, fuzzer_s.next_value())
	for y: int in h:
		for x: int in w:
			var c: Color = img.get_pixel(x, y)
			if c.a8 == 0:
				continue
			assert_int(c.a8).is_equal(255)
			assert_bool(NotePaper.in_paper_range(c.r8, c.g8, c.b8)).is_true()


# Feature: sunken-ship-day-1, Property 12: Alpha-0 pixels are exactly the torn corner
# Validates: Requirements 12.42, 12.47
func test_property_12_alpha_zero_is_exactly_torn(
	fuzzer_w := Fuzzers.rangei(16, 128),
	fuzzer_h := Fuzzers.rangei(16, 128),
	fuzzer_s := Fuzzers.rangei(0, MAX_SEED),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var w: int = fuzzer_w.next_value()
	var h: int = fuzzer_h.next_value()
	var s: int = fuzzer_s.next_value()
	var img: Image = NotePaper.build(w, h, s)
	var reach: int = NotePaper.tear_size(w, h) + 2  # jag is at most 2
	for y: int in h:
		for x: int in w:
			var torn: bool = NotePaper.is_torn(x, y, w, h, s)
			assert_bool(img.get_pixel(x, y).a8 == 0).is_equal(torn)
			if torn:
				var d: Vector2i = _corner_offsets(x, y, w, h, s)
				assert_bool(d.x + d.y < reach).is_true()


# Feature: sunken-ship-day-1, Property 13: The torn corner is never empty
# Validates: Requirements 12.48
func test_property_13_torn_corner_never_empty(
	fuzzer_w := Fuzzers.rangei(64, 128),
	fuzzer_h := Fuzzers.rangei(80, 128),
	fuzzer_s := Fuzzers.rangei(0, MAX_SEED),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var w: int = fuzzer_w.next_value()
	var h: int = fuzzer_h.next_value()
	var s: int = fuzzer_s.next_value()
	var img: Image = NotePaper.build(w, h, s)
	var zero_count: int = 0
	for y: int in h:
		for x: int in w:
			if img.get_pixel(x, y).a8 == 0:
				zero_count += 1
	assert_int(zero_count).is_greater(0)
	# The stronger fact, for every size in 16 to 128.
	var side: int = 16 + (w + h) % 113
	var corner: int = NotePaper.tear_corner(s)
	var cx: int = side - 1 if (corner == 1 or corner == 3) else 0
	var cy: int = side - 1 if (corner == 2 or corner == 3) else 0
	assert_bool(NotePaper.is_torn(cx, cy, side, side, s)).is_true()


# Feature: sunken-ship-day-1, Property 14: Scribble rows are 6 to 8 and darker than the paper
# Validates: Requirements 12.42
func test_property_14_scribbles_darker_than_paper(
	fuzzer_w := Fuzzers.rangei(16, 128),
	fuzzer_h := Fuzzers.rangei(16, 128),
	fuzzer_s := Fuzzers.rangei(0, MAX_SEED),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var w: int = fuzzer_w.next_value()
	var h: int = fuzzer_h.next_value()
	var s: int = fuzzer_s.next_value()
	var rows: PackedInt32Array = NotePaper.scribble_rows(w, h, s)
	assert_int(rows.size()).is_between(6, 8)
	for row_y: int in rows:
		assert_int(row_y).is_between(0, h - 1)
	var inked: Image = NotePaper.build(w, h, s)
	var base: Image = NotePaper.build_base(w, h, s)
	for dash: Rect2i in NotePaper.scribble_dashes(w, h, s):
		for x: int in range(dash.position.x, dash.position.x + dash.size.x):
			_assert_ink_darker(inked, base, x, dash.position.y, w, h, s)


func _assert_ink_darker(inked: Image, base: Image, x: int, y: int, w: int, h: int, s: int) -> void:
	if x < 0 or x >= w or y < 0 or y >= h or NotePaper.is_torn(x, y, w, h, s):
		return
	var a: Color = inked.get_pixel(x, y)
	assert_bool(_luma(a) < _luma(base.get_pixel(x, y))).is_true()
	assert_bool(NotePaper.in_paper_range(a.r8, a.g8, a.b8)).is_true()


# 64 x 80 examples for the clue seed.
func test_clue_seed_examples() -> void:
	var img: Image = NotePaper.build(CLUE_W, CLUE_H, NotePaper.CLUE_SEED)
	assert_bool(NotePaper.is_torn(0, 79, CLUE_W, CLUE_H, NotePaper.CLUE_SEED)).is_true()
	assert_int(img.get_pixel(0, 79).a8).is_equal(0)
	assert_int(img.get_pixel(32, 40).a8).is_equal(255)
	var rows: PackedInt32Array = NotePaper.scribble_rows(CLUE_W, CLUE_H, NotePaper.CLUE_SEED)
	assert_int(rows.size()).is_equal(7)
	var torn: int = 0
	for y: int in CLUE_H:
		for x: int in CLUE_W:
			if img.get_pixel(x, y).a8 == 0:
				torn += 1
	var share: float = float(torn) / float(CLUE_W * CLUE_H)
	assert_float(share).is_between(0.01, 0.04)
