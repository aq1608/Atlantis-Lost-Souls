class_name PlayerMath
extends RefCounted
## Pure movement/look/footstep math for the first-person controller.
## No scene, physics, Input, or external mutable state — identical inputs give identical outputs,
## so gdUnit4 can test it headless. Mirrors the ps1_math.gd pure-function pattern.


## Camera-relative horizontal move direction.
## input.x = strafe (right positive, move_right - move_left); input.y = forward (forward positive).
## Camera forward = (-sin(yaw), 0, -cos(yaw)); right = (cos(yaw), 0, -sin(yaw)).
## Zero input -> exact Vector3.ZERO; non-zero input -> normalized (length 1, no faster diagonal).
static func direction(input: Vector2, yaw: float) -> Vector3:
	if input.x == 0.0 and input.y == 0.0:
		return Vector3.ZERO
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var v := right * input.x + forward * input.y
	return v.normalized()


## Clamp a proposed pitch (degrees) to [-limit, +limit]. Default limit 85 degrees.
static func clamp_pitch(deg: float, limit: float = 85.0) -> float:
	return clampf(deg, -limit, limit)


## Advance the footstep accumulator. Returns { "steps_crossed": int, "remainder": float }.
## interval <= 0 is a safe no-op: returns 0 steps and the input accum unchanged (no divide-by-zero).
## Otherwise new_total = accum + delta; steps = floor(new_total / interval);
## remainder = new_total - steps*interval, in [0, interval). A single large delta may cross many.
static func footstep_accumulate(accum: float, delta: float, interval: float) -> Dictionary:
	if interval <= 0.0:
		return {"steps_crossed": 0, "remainder": accum}
	var new_total := accum + delta
	var steps := int(floor(new_total / interval))
	var remainder := new_total - float(steps) * interval
	return {"steps_crossed": steps, "remainder": remainder}
