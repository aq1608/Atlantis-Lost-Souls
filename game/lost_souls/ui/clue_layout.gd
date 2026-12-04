class_name ClueLayout
extends RefCounted
## Pure geometry for the clue page. Heights and widths are in window pixels.
## No scene or autoload access.

const PAGE_W_PER_H: float = 0.46
const PAGE_H_PER_H: float = 0.78
const PAGE_TILT_DEG: float = -1.5
const BASE_FONT_PX: int = 22  # at WINDOW_H_REF
const WINDOW_H_REF: float = 648.0
const MIN_FONT_PX: int = 12
const PAD_RATIO: float = 0.06  # letter inset on all four sides, of the page width / height
const LINE_SEP_RATIO: float = 0.14  # negative line separation, of the font size


## Page rectangle centred in the window, 0.46 h wide and 0.78 h tall.
static func page_rect(window: Vector2) -> Rect2:
	var size: Vector2 = Vector2(window.y * PAGE_W_PER_H, window.y * PAGE_H_PER_H)
	return Rect2((window - size) * 0.5, size)


## Letter font size in px: max(MIN_FONT_PX, round(22 * h / 648)).
static func font_size(window_h: float) -> int:
	return maxi(MIN_FONT_PX, roundi(BASE_FONT_PX * window_h / WINDOW_H_REF))


## Line separation in px (negative): -round(0.14 * font_px).
static func line_separation(font_px: int) -> int:
	return -roundi(LINE_SEP_RATIO * font_px)


## Letter margins inside the page as (left, top, right, bottom) in px.
static func letter_margins(page: Vector2) -> Vector4:
	var pad_x: float = page.x * PAD_RATIO
	var pad_y: float = page.y * PAD_RATIO
	return Vector4(pad_x, pad_y, pad_x, pad_y)


## Escapes BBCode so a RichTextLabel shows the text literally.
static func escape_bbcode(text: String) -> String:
	return text.replace("[", "[lb]")
