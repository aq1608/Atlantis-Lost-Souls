class_name PS1Math
extends RefCounted
## Pure GDScript copies of the shader math. Keep in sync with ps1_surface.gdshaderinc.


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
