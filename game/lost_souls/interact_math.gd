class_name InteractMath
extends RefCounted
## Pure look-at targeting for the walk-up interact.
## No raycast, no occlusion, no scene, physics, Input, clock, or external mutable state — identical
## inputs give identical outputs, so gdUnit4 can test it headless. Mirrors the player_math.gd /
## flashlight_math.gd pattern.


## True iff the clue is within max_range metres AND within max_angle_deg degrees of cam_forward.
## max_range is in metres; max_angle_deg is in degrees; the angle is compared in degrees. The range
## test runs first. cam_forward is normalized internally, so the caller need not pre-normalize.
## Edge cases are defined via Vector3.angle_to returning 0 for a zero argument: clue_pos == cam_pos
## (zero direction) and a zero cam_forward both take the angle-0 path, so the result reduces to the
## range test — which passes at distance 0 — giving the defined true.
static func is_targetable(
	cam_pos: Vector3, cam_forward: Vector3, clue_pos: Vector3,
	max_range: float, max_angle_deg: float
) -> bool:
	var to_clue := clue_pos - cam_pos
	if to_clue.length() > max_range:
		return false
	var fwd := cam_forward.normalized()  # zero vector normalizes to zero; angle_to then returns 0
	var angle_deg := rad_to_deg(fwd.angle_to(to_clue))
	return angle_deg <= max_angle_deg
