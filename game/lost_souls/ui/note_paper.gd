class_name NotePaper
extends RefCounted
## Builds the stained, torn paper image in code. Pure: same arguments, same bytes.

const MIN_SIZE: int = 16
const MAX_SIZE: int = 128
const SHEET_SIZE: Vector2i = Vector2i(64, 80)
const PAGE_SIZE: Vector2i = Vector2i(48, 80)
const CLUE_SEED: int = 1983
const CLUE_BACK_SEED: int = 2003
# Paper_Colour_Range, 8-bit, inclusive, every opaque pixel.
const PAPER_MIN: Vector3i = Vector3i(96, 82, 56)
const PAPER_MAX: Vector3i = Vector3i(248, 236, 196)

const _MASK: int = 0xFFFFFFFF
const _BASE: Vector3i = Vector3i(236, 222, 182)
const _STAIN: Vector3i = Vector3i(150, 108, 60)
const _INK: Vector3i = Vector3i(80, 68, 52)
const _INK_AMOUNT: float = 0.55


static func build(width: int, height: int, paper_seed: int) -> Image:
	return _render(width, height, paper_seed, true)


static func build_base(width: int, height: int, paper_seed: int) -> Image:
	return _render(width, height, paper_seed, false)


## True when the pixel is cut away by the torn corner (alpha 0).
static func is_torn(x: int, y: int, width: int, height: int, paper_seed: int) -> bool:
	var corner: int = tear_corner(paper_seed)
	var dx: int = (width - 1 - x) if (corner == 1 or corner == 3) else x
	var dy: int = (height - 1 - y) if (corner == 2 or corner == 3) else y
	var jag: int = _hash(dx - dy + 256, 11, paper_seed) % 5 - 2
	return dx + dy + jag < tear_size(width, height)


## Corner chosen by the seed: 0 top-left, 1 top-right, 2 bottom-left, 3 bottom-right.
static func tear_corner(paper_seed: int) -> int:
	return _hash(paper_seed, 7, 1) % 4


static func tear_size(width: int, height: int) -> int:
	return maxi(3, roundi(0.22 * float(mini(width, height))))


## Water stain strength in 0..0.6: a dark ring with a fainter filled interior.
static func stain_strength(x: int, y: int, width: int, height: int, paper_seed: int) -> float:
	var u1: float = float(_hash(paper_seed, 101, 5) & 0xFFFF) / 65535.0
	var u2: float = float(_hash(paper_seed, 103, 9) & 0xFFFF) / 65535.0
	var centre: Vector2 = Vector2(
		float(width) * (0.3 + 0.4 * u1), float(height) * (0.35 + 0.4 * u2)
	)
	var radius: float = 0.28 * float(mini(width, height))
	var d: float = Vector2(float(x), float(y)).distance_to(centre) / radius
	var ring: float = maxf(0.0, 1.0 - absf(d - 1.0) / 0.2)
	return clampf(0.55 * ring + 0.35 * maxf(0.0, 1.0 - d), 0.0, 0.6)


## The y of each scribble row, 6 to 8 rows spread from 16% to 86% of the height.
static func scribble_rows(_width: int, height: int, paper_seed: int) -> PackedInt32Array:
	var count: int = 6 + _hash(paper_seed, 31, 3) % 3
	var top: int = roundi(0.16 * float(height))
	var bottom: int = roundi(0.86 * float(height))
	var rows: PackedInt32Array = PackedInt32Array()
	for i: int in count:
		var t: float = float(i) / float(count - 1)
		rows.append(clampi(roundi(lerpf(float(top), float(bottom), t)), 0, height - 1))
	return rows


## One-pixel-tall dash rectangles for every scribble row. Never glyphs.
static func scribble_dashes(width: int, height: int, paper_seed: int) -> Array[Rect2i]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = paper_seed
	var dashes: Array[Rect2i] = []
	for row_y: int in scribble_rows(width, height, paper_seed):
		dashes.append_array(_row_dashes(rng, row_y, width, height))
	return dashes


## Paper colour before any ink: base plus noise, blended toward the stain.
static func base_colour(x: int, y: int, width: int, height: int, paper_seed: int) -> Vector3i:
	var n: int = _hash(x, y, paper_seed) % 9 - 4
	var plain: Vector3 = Vector3(_BASE + Vector3i(n, n, n))
	var s: float = stain_strength(x, y, width, height, paper_seed)
	return _round_vec(plain.lerp(Vector3(_STAIN), s))


## The colour of a pixel with one layer of ink over it.
static func ink_over(colour: Vector3i) -> Vector3i:
	return _round_vec(Vector3(colour).lerp(Vector3(_INK), _INK_AMOUNT))


static func in_paper_range(r: int, g: int, b: int) -> bool:
	return (
		r >= PAPER_MIN.x
		and r <= PAPER_MAX.x
		and g >= PAPER_MIN.y
		and g <= PAPER_MAX.y
		and b >= PAPER_MIN.z
		and b <= PAPER_MAX.z
	)


static func _render(width: int, height: int, paper_seed: int, with_ink: bool) -> Image:
	var inked: PackedByteArray = PackedByteArray()
	inked.resize(width * height)
	if with_ink:
		for dash: Rect2i in scribble_dashes(width, height, paper_seed):
			for dx: int in dash.size.x:
				var px: int = dash.position.x + dx
				if px >= 0 and px < width and dash.position.y >= 0 and dash.position.y < height:
					inked[dash.position.y * width + px] = 1
	var data: PackedByteArray = PackedByteArray()
	data.resize(width * height * 4)
	for y: int in height:
		for x: int in width:
			_write_pixel(data, inked, x, y, width, height, paper_seed)
	return Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, data)


static func _write_pixel(
	data: PackedByteArray,
	inked: PackedByteArray,
	x: int,
	y: int,
	width: int,
	height: int,
	paper_seed: int
) -> void:
	var i: int = (y * width + x) * 4
	if is_torn(x, y, width, height, paper_seed):
		return  # resize() zero-fills, so r, g, b and alpha are already 0
	var c: Vector3i = base_colour(x, y, width, height, paper_seed)
	if inked[y * width + x] == 1:
		c = ink_over(c)
	data[i] = c.x
	data[i + 1] = c.y
	data[i + 2] = c.z
	data[i + 3] = 255


static func _row_dashes(
	rng: RandomNumberGenerator, row_y: int, width: int, height: int
) -> Array[Rect2i]:
	var margin: int = maxi(1, roundi(0.1 * float(width)))
	var limit: int = width - margin
	if rng.randf() < 0.3:
		limit = margin + roundi(float(width - 2 * margin) * rng.randf_range(0.4, 0.8))
	var x: int = margin + rng.randi_range(0, 2)
	var out: Array[Rect2i] = []
	while x < limit:
		var length: int = mini(rng.randi_range(2, 6), limit - x)
		var wobble: int = rng.randi_range(-1, 1) if rng.randf() < 0.25 else 0
		out.append(Rect2i(x, clampi(row_y + wobble, 0, height - 1), length, 1))
		x += length + rng.randi_range(1, 3)
	return out


static func _hash(a: int, b: int, c: int) -> int:
	var h: int = (
		((a & _MASK) * 374761393 + (b & _MASK) * 668265263 + (c & _MASK) * 2246822519) & _MASK
	)
	h = ((h ^ (h >> 13)) * 1274126177) & _MASK
	return h ^ (h >> 16)


static func _round_vec(v: Vector3) -> Vector3i:
	return Vector3i(roundi(v.x), roundi(v.y), roundi(v.z))
