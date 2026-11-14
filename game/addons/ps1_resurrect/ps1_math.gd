class_name PS1Math
extends RefCounted
## Pure GDScript copies of the shader math. Keep in sync with ps1_surface.gdshaderinc.

## 4x4 Bayer ordered-dither matrix (Req 4.1). BAYER[row][col].
const BAYER: Array = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


## Vertex jitter. Snaps a normalized device position to the pixel grid.
static func snap_ndc(ndc: Vector2, resolution: Vector2) -> Vector2:
	# Mirror the shader's "no divide by a non-positive value" contract: the shader only
	# snaps when ps1_snap_enabled && clip.w > 0.0, so a non-positive resolution never reaches
	# its division. Pass ndc through unchanged here to keep the GDScript mirror safe for
	# degenerate resolutions (this is a safety path, not a change to the snap formula).
	if resolution.x <= 0.0 or resolution.y <= 0.0:
		return ndc
	var half_res := resolution * 0.5
	return (ndc * half_res + Vector2(0.5, 0.5)).floor() / half_res


## Depth cueing. Returns 0 at the near distance and 1 at the far distance.
static func fog_factor(depth: float, near: float, far: float) -> float:
	return clampf((depth - near) / maxf(far - near, 0.0001), 0.0, 1.0)


## 15-bit color banding. Snaps a channel in [0,1] to the nearest of n evenly spaced levels.
static func quantize(c: float, n: int) -> float:
	var m := maxi(n, 2)  # n < 2 guard: never divide by zero (Req 3.9)
	var steps := float(m - 1)
	# round-half-up via floor(x + 0.5), never roundf/round() so shader + float32 ref agree (Req 3.4)
	return clampf(floor(c * steps + 0.5) / steps, 0.0, 1.0)


## Ordered-dither threshold for a pixel, in internal-resolution coords (Req 4.2).
static func bayer_threshold(col: int, row: int) -> float:
	# posmod(.., 4) == mod 4 for all ints; matches the shader's `px & 3` for the non-negative
	# FRAGCOORD coords it actually receives, and stays correct (no negative index) for any int.
	var v: int = BAYER[posmod(row, 4)][posmod(col, 4)]
	return (float(v) + 0.5) / 16.0


## Dither offset applied BEFORE quantize, clamped to [0,1] (Req 4.5, 4.6).
static func dither(c: float, col: int, row: int, strength: float) -> float:
	return clampf(c + (bayer_threshold(col, row) - 0.5) * strength, 0.0, 1.0)
