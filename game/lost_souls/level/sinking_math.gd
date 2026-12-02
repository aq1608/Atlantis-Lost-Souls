class_name SinkingMath
extends RefCounted
## Pure motion of the exterior shot (Requirements 15 to 21): the ship lit at anchor, a lightning
## strike, then an upright sinking by the bow with no roll. pose(t) is the whole animation. Values
## are the starting values; the tests assert relations (monotone, bounded, continuous), not
## literals.

## Timeline (Shot_Clock seconds). The only place the shot times are written, next to PrologueInfo.
const CUT_S: float = PrologueInfo.CUT_S
const DECK_END_S: float = CUT_S
const STRIKE_S: float = 7.5
const SINK_START_S: float = 8.0
const SINK_END_S: float = 16.0
const UNDERWATER_S: float = 16.5
const SETTLE_S: float = 19.0
const FLICKER_START_S: float = STRIKE_S
const LIGHTS_OUT_S: float = STRIKE_S + 0.5
const LIGHTNING_S: float = STRIKE_S
const FOAM_START_S: float = SINK_START_S
const FOAM_END_S: float = UNDERWATER_S
const FOG_REVEAL_START_S: float = PrologueInfo.SINKING_S - 3.0

const SURFACE_Y: float = 0.0
const SEABED_Y: float = -26.0
const SHIP_LENGTH_M: float = 28.0
const SHIP_BEAM_M: float = 4.0
const SHIP_HALF_LENGTH_M: float = 14.0
## Lowest point of the ship's bounding box in the ship's own frame.
const SHIP_KEEL_Y_M: float = -1.3
## Frame: the bow points along +X, the beam is Z, pitch is about Z (bow down is positive).
const BOW_DIRECTION: Vector3 = Vector3.RIGHT
const BEAM_AXIS: Vector3 = Vector3.BACK
## Highest point of the superstructure in the ship's own frame.
const SHIP_EXTENT_M: float = 6.0
## How far the lowest corner of the ship is below the seabed at rest.
const SHIP_BURY_M: float = 0.6
## Lowest corner at rest: the bow keel corner sits 2.273 m below the origin at 4 degrees.
const SHIP_REST_Y: float = -24.3
const CITY_CENTRE: Vector3 = Vector3(0.0, SEABED_Y, 0.0)
const CITY_RADIUS_M: float = 14.0

## Motion of the ship.
const PITCH_MAX_RAD: float = PI * 4.0 / 180.0
const HEAVE_AMPLITUDE_M: float = 0.12
const HEAVE_PERIOD_S: float = 3.0
## The heave fades to 0.0 over SINK_START_S - HEAVE_FADE_S .. SINK_START_S.
const HEAVE_FADE_S: float = 1.0
## Drop at SINK_END_S, then the speed at that moment (constant acceleration from rest).
const SINK_A_DROP_M: float = 7.3
const SINK_A_END_SPEED_MPS: float = 2.0 * SINK_A_DROP_M / (SINK_END_S - SINK_START_S)
const FOLLOW_OFFSET_Y: float = 2.0
## Funnel top in the ship's own frame (funnel centre (-4, 4.5, 0), height 3).
const FUNNEL_TOP_LOCAL: Vector3 = Vector3(-4.0, 6.0, 0.0)
const BOLT_VISIBLE_MIN: float = 0.5
const BOLT_WIDTH_M: float = 0.6

## Metres per second, the continuity bound for the camera.
const CAMERA_MAX_SPEED: float = 15.0
const CAMERA_FOV_DEG: float = 60.0
const DECK_COUNT: int = 4
const BUBBLE_COUNT: int = 24
const HULL_BUBBLE_COUNT: int = 16
const BUBBLE_EMIT_STEP_S: float = 0.15
const BUBBLE_RISE_MPS: float = 1.5
const BUBBLE_SWAY_M: float = 0.3
const FOAM_COUNT: int = 5
## Sea: calm values (kept) and the rough values reached at SINK_END_S.
const WAVE_AMPLITUDE_M: float = 0.8
const WAVE_AMPLITUDE_END_M: float = 1.6
const CREST_END: float = 0.4
const CAP_THRESHOLD_CALM: float = 1.0
const CAP_THRESHOLD_ROUGH: float = 0.7
## Whitecap specks: a fine second pattern (about 2 m across) that a crest must also pass.
const CAP_SPECK_MIN: float = 0.3
## Side of the sea plane and its cells per side (SinkingShot reads both).
const SEA_SIZE_M: float = 400.0
const SEA_CELLS: int = 6
## Foam quads: lift above the drawn sea, side at scale 1.0, and the |z| path inboard.
const FOAM_LIFT_M: float = 0.05
const FOAM_SIZE_M: float = 2.5
const FOAM_Z_OUT_M: float = 2.3
const FOAM_Z_IN_M: float = 0.3
const MAX_TRIANGLES: int = 800
## Light flicker rate while a deck is going out, in steps per second.
const FLICKER_RATE: float = 16.0

## Lightning: one main flash at the strike, then one smaller flicker. Sky and fog only.
const LIGHTNING_MAIN_S: float = 0.1
const LIGHTNING_DECAY_S: float = 0.1
const LIGHTNING_GAP_S: float = 0.1
const LIGHTNING_SECOND_S: float = 0.1
const LIGHTNING_SECOND_PEAK: float = 0.4
const LIGHTNING_TOTAL_S: float = 0.4
## Rain fades in with the waves, holds, and falls linearly to 0.0 over the last RAIN_FADE_OUT_S
## before the dive. One constant shared by the rain picture and the rain sound.
const RAIN_FADE_IN_S: float = 0.5
const RAIN_FADE_OUT_S: float = 0.3

## Camera keyframes: time, position, look-at target. Between keys: smootherstep of the segment.
## Three-quarter view off the bow (+X) on the beam side (+Z). From SINK_START_S the target is the
## ship itself (see camera_pose), so the targets of the later keys are not used.
const CAMERA_KEYS: Array[Dictionary] = [
	{"t": 0.0, "pos": Vector3(25.0, 4.0, 25.0), "target": Vector3(0.0, 2.0, 0.0)},
	{"t": 6.0, "pos": Vector3(25.0, 4.0, 25.0), "target": Vector3(0.0, 2.0, 0.0)},
	{"t": 8.0, "pos": Vector3(24.0, 3.6, 24.0), "target": Vector3(0.0, 2.0, 0.0)},
	{"t": 16.0, "pos": Vector3(22.0, 3.0, 22.0), "target": Vector3(0.0, 2.0, 0.0)},
	{"t": 17.0, "pos": Vector3(20.0, -3.0, 20.0), "target": Vector3(0.0, 2.0, 0.0)},
	{"t": 19.0, "pos": Vector3(16.0, -15.0, 16.0), "target": Vector3(0.0, 2.0, 0.0)},
	{"t": 20.0, "pos": Vector3(16.0, -15.0, 16.0), "target": Vector3(0.0, 2.0, 0.0)},
]

## Fog keyframes: time, near, far. Night haze, murk under the water, then the last-3-s reveal.
const FOG_KEYS: Array[Dictionary] = [
	{"t": 0.0, "near": 30.0, "far": 160.0},
	{"t": 16.0, "near": 30.0, "far": 160.0},
	{"t": 16.5, "near": 3.0, "far": 32.0},
	{"t": 17.0, "near": 3.0, "far": 32.0},
	{"t": 20.0, "near": 4.0, "far": 80.0},
]


static func clamp_time(t: float) -> float:
	return clampf(t, 0.0, PrologueInfo.SINKING_S)


static func smoother(x: float) -> float:
	var u: float = clampf(x, 0.0, 1.0)
	return u * u * u * (u * (u * 6.0 - 15.0) + 10.0)


## Slow vertical motion at anchor, in metres. 0.0 from SINK_START_S on, so the sinking is monotone.
static func heave(t: float) -> float:
	var c: float = clamp_time(t)
	var fade: float = 1.0 - smoother((c - (SINK_START_S - HEAVE_FADE_S)) / HEAVE_FADE_S)
	return HEAVE_AMPLITUDE_M * sin(TAU * c / HEAVE_PERIOD_S) * fade


## Metres below SURFACE_Y from the sinking, never decreasing. Phase A (SINK_START_S .. SINK_END_S):
## SINK_A_DROP_M * u^2 (constant acceleration). Phase B (SINK_END_S .. SETTLE_S): a cubic with the
## speed continuous at SINK_END_S and 0.0 at SETTLE_S. Then SURFACE_Y - SHIP_REST_Y is held.
static func drop(t: float) -> float:
	var c: float = clamp_time(t)
	if c <= SINK_START_S:
		return 0.0
	if c < SINK_END_S:
		var u: float = (c - SINK_START_S) / (SINK_END_S - SINK_START_S)
		return SINK_A_DROP_M * u * u
	var rest: float = SURFACE_Y - SHIP_REST_Y - SINK_A_DROP_M
	var w: float = clampf((c - SINK_END_S) / (SETTLE_S - SINK_END_S), 0.0, 1.0)
	var mu: float = SINK_A_END_SPEED_MPS * (SETTLE_S - SINK_END_S) / rest
	var f: float = mu * w + (3.0 - 2.0 * mu) * w * w + (mu - 2.0) * w * w * w
	return SINK_A_DROP_M + rest * f


## Ship height: the anchor heave, minus the drop of the sinking.
static func ship_y(t: float) -> float:
	return SURFACE_Y + heave(t) - drop(t)


## Bow-down pitch, radians: 0.0 up to SINK_START_S, smoother to PITCH_MAX_RAD at SINK_END_S, held.
static func pitch(t: float) -> float:
	var c: float = clamp_time(t)
	return PITCH_MAX_RAD * smoother((c - SINK_START_S) / (SINK_END_S - SINK_START_S))


## Highest world height of the eight corners of the ship's bounding box under ship_transform(t).
## Conservative on purpose: "partly above the water" is never reported too late.
static func hull_top_y(t: float) -> float:
	var xf: Transform3D = ship_transform(t)
	var top: float = -INF
	for sx: float in [-1.0, 1.0]:
		for y: float in [SHIP_KEEL_Y_M, SHIP_EXTENT_M]:
			for sz: float in [-1.0, 1.0]:
				var corner: Vector3 = Vector3(sx * SHIP_HALF_LENGTH_M, y, sz * SHIP_BEAM_M * 0.5)
				top = maxf(top, (xf * corner).y)
	return top


## Pitch about Z only. No rotation about X (the long axis), so the roll is 0.0 at every t.
static func ship_transform(t: float) -> Transform3D:
	var basis: Basis = Basis.from_euler(Vector3(0.0, 0.0, -pitch(t)))
	return Transform3D(basis, Vector3(0.0, ship_y(t), 0.0))


## {pitch, ship_y, camera_position, camera_target} for t clamped to 0 .. SINKING_S. There is no
## "roll" and no "rock" key.
static func pose(t: float) -> Dictionary:
	var cam: Dictionary = camera_pose(t)
	return {
		"pitch": pitch(t),
		"ship_y": ship_y(t),
		"camera_position": cam["position"],
		"camera_target": cam["target"],
	}


## Three points of the bolt, sky first, strike point last. The strike point is the funnel top at
## STRIKE_S.
static func bolt_points() -> PackedVector3Array:
	var strike: Vector3 = ship_transform(STRIKE_S) * FUNNEL_TOP_LOCAL
	return PackedVector3Array(
		[strike + Vector3(-4.0, 26.0, -2.0), strike + Vector3(1.5, 11.0, 0.8), strike]
	)


## Time at which a deck goes out, inside FLICKER_START_S .. LIGHTS_OUT_S; deck 0 is lowest.
static func deck_out_time(deck: int) -> float:
	return FLICKER_START_S + float(deck + 1) * (LIGHTS_OUT_S - FLICKER_START_S) / float(DECK_COUNT)


## Light level of a deck, 0.0 .. 1.0: 1.0 before its flicker, a square flicker, 0.0 after.
static func deck_light(deck: int, t: float) -> float:
	var out: float = deck_out_time(deck)
	var start: float = out - (LIGHTS_OUT_S - FLICKER_START_S) / float(DECK_COUNT)
	if t < start:
		return 1.0
	if t >= out:
		return 0.0
	return 1.0 if int(floor((t - start) * FLICKER_RATE)) % 2 == 0 else 0.0


## True while the ship lights have not begun to flicker.
static func lights_on(t: float) -> bool:
	return t < FLICKER_START_S


## Brightness factor 0.0 .. 1.0. 1.0 for 0.1 s from LIGHTNING_S, a 0.1 s decay to 0.0, a 0.1 s
## gap, then LIGHTNING_SECOND_PEAK for 0.1 s, then 0.0. Two rising edges in all.
static func lightning(t: float) -> float:
	var local: float = t - LIGHTNING_S
	if local < 0.0 or local >= LIGHTNING_TOTAL_S:
		return 0.0
	if local < LIGHTNING_MAIN_S:
		return 1.0
	if local < LIGHTNING_MAIN_S + LIGHTNING_DECAY_S:
		return 1.0 - (local - LIGHTNING_MAIN_S) / LIGHTNING_DECAY_S
	if local < LIGHTNING_MAIN_S + LIGHTNING_DECAY_S + LIGHTNING_GAP_S:
		return 0.0
	return LIGHTNING_SECOND_PEAK


## Rain strength 0.0 .. 1.0: fades in over RAIN_FADE_IN_S, holds at 1.0, falls linearly over the
## last RAIN_FADE_OUT_S (ending at UNDERWATER_S), and is 0.0 from UNDERWATER_S on.
static func rain_strength(t: float) -> float:
	if t < 0.0 or t >= UNDERWATER_S:
		return 0.0
	var fade_in: float = clampf(t / RAIN_FADE_IN_S, 0.0, 1.0)
	var fade_out: float = clampf((UNDERWATER_S - t) / RAIN_FADE_OUT_S, 0.0, 1.0)
	return fade_in * fade_out


## {position, target} of the camera at t: eased between keys, held after the last key. From
## SINK_START_S the target is exactly (0, ship_y(t) + FOLLOW_OFFSET_Y, 0).
static func camera_pose(t: float) -> Dictionary:
	var seg: Dictionary = _segment(CAMERA_KEYS, clamp_time(t))
	var a: Dictionary = CAMERA_KEYS[seg["index"]]
	var b: Dictionary = CAMERA_KEYS[seg["index"] + 1]
	var k: float = seg["k"]
	var from: Vector3 = a["pos"]
	var to: Vector3 = b["pos"]
	var from_target: Vector3 = a["target"]
	var to_target: Vector3 = b["target"]
	var target: Vector3 = from_target.lerp(to_target, k)
	if clamp_time(t) >= SINK_START_S:
		target = Vector3(0.0, ship_y(t) + FOLLOW_OFFSET_Y, 0.0)
	return {"position": from.lerp(to, k), "target": target}


## Fog near distance at t.
static func fog_near(t: float) -> float:
	return _fog_value("near", t)


## Fog far distance at t; grows over the last three seconds.
static func fog_far(t: float) -> float:
	return _fog_value("far", t)


## Time at which bubble i leaves the ship.
static func bubble_emit_time(i: int) -> float:
	return UNDERWATER_S + BUBBLE_EMIT_STEP_S * float(i)


## Ship-local start point of bubble i: along the hull for the first 16, else the funnel top.
static func bubble_origin(i: int) -> Vector3:
	if i < HULL_BUBBLE_COUNT:
		var k: float = float(i) / float(HULL_BUBBLE_COUNT - 1)
		return Vector3(lerpf(-10.0, 10.0, k), 0.5, 0.0)
	var j: float = float(i - HULL_BUBBLE_COUNT)
	return Vector3(-2.0 + 0.25 * j, SHIP_EXTENT_M - 0.5, 0.0)


## World position of bubble i at t. No camera argument: it starts on the ship at its emission time,
## rises at BUBBLE_RISE_MPS and sways at most BUBBLE_SWAY_M sideways.
static func bubble_world(i: int, t: float) -> Vector3:
	var emit: float = bubble_emit_time(i)
	var age: float = maxf(clamp_time(t) - emit, 0.0)
	var start: Vector3 = ship_transform(emit) * bubble_origin(i)
	var dir: Vector3 = Vector3(cos(float(i)), 0.0, sin(float(i)))
	var sway: Vector3 = dir * (0.5 * BUBBLE_SWAY_M) * sin(2.0 * age + float(i))
	return start + Vector3.UP * (BUBBLE_RISE_MPS * age) + sway


## Side length of bubble i, 0.1 .. 0.3 metres.
static func bubble_size(i: int) -> float:
	return 0.1 + 0.02 * float((i * 7) % 11)


## 0.0 before emission and once the bubble is above SURFACE_Y; 1.0 otherwise.
static func bubble_scale(i: int, t: float) -> float:
	if clamp_time(t) < bubble_emit_time(i):
		return 0.0
	return 1.0 if bubble_world(i, t).y <= SURFACE_Y else 0.0


## 0.0 up to SINK_START_S, 1.0 from SINK_END_S, smoother in between.
static func sea_ramp(t: float) -> float:
	return smoother((t - SINK_START_S) / (SINK_END_S - SINK_START_S))


static func wave_amplitude(t: float) -> float:
	return lerpf(WAVE_AMPLITUDE_M, WAVE_AMPLITUDE_END_M, sea_ramp(t))


static func crest_sharpness(t: float) -> float:
	return lerpf(0.0, CREST_END, sea_ramp(t))


static func cap_threshold(t: float) -> float:
	return lerpf(CAP_THRESHOLD_CALM, CAP_THRESHOLD_ROUGH, sea_ramp(t))


## Mirror of the sea shader speck pattern, in [-1, 1]. Fixed in space, drifting with t.
static func cap_speck(x: float, z: float, t: float) -> float:
	return sin(x * 2.9 + t * 1.1) * sin(z * 3.3 - t * 0.8)


## Mirror of the sea shader whitecap: a crest top (wave value at the threshold) that is also a speck.
static func is_whitecap(x: float, z: float, t: float) -> bool:
	return wave_norm(x, z, t) >= cap_threshold(t) and cap_speck(x, z, t) >= CAP_SPECK_MIN


## (v + c (2 v^2 - 1)) / (1 + c): |result| <= 1 for v in [-1, 1] and c in [0, 1].
## Mean is 0 over a sine.
static func crest_shape(v: float, c: float) -> float:
	return (v + c * (2.0 * v * v - 1.0)) / (1.0 + c)


## Mirror of the sea shader wave, in [-1, 1].
static func wave_norm(x: float, z: float, t: float) -> float:
	var c: float = crest_sharpness(t)
	return 0.5 * (_shape_x(x, t, c) + _shape_z(z, t, c))


## Mirror of the sea shader wave, |h| <= wave_amplitude(t).
static func wave_height(x: float, z: float, elapsed: float) -> float:
	return wave_amplitude(elapsed) * wave_norm(x, z, elapsed)


## Height of the drawn plane: the four grid nodes of the cell, interpolated. The wave is a sum of
## an x term and a z term, so this is exact for either triangle split. Equals wave_height at nodes.
static func sea_mesh_height(x: float, z: float, t: float) -> float:
	var c: float = crest_sharpness(t)
	var cell: float = SEA_SIZE_M / float(SEA_CELLS)
	var half: float = SEA_SIZE_M * 0.5
	var kx: int = clampi(int(floor((x + half) / cell)), 0, SEA_CELLS - 1)
	var kz: int = clampi(int(floor((z + half) / cell)), 0, SEA_CELLS - 1)
	var x0: float = -half + float(kx) * cell
	var z0: float = -half + float(kz) * cell
	var fx: float = lerpf(_shape_x(x0, t, c), _shape_x(x0 + cell, t, c), (x - x0) / cell)
	var fz: float = lerpf(_shape_z(z0, t, c), _shape_z(z0 + cell, t, c), (z - z0) / cell)
	return wave_amplitude(t) * 0.5 * (fx + fz)


## Foam quad scale: 0.0 outside FOAM_START_S .. FOAM_END_S; inside it grows with the sinking and
## is held until the dive.
static func foam_scale(i: int, t: float) -> float:
	if t <= FOAM_START_S or t >= FOAM_END_S:
		return 0.0
	return (0.8 + 0.1 * float(i % 3)) * smoother(_foam_u(t))


## World position of foam quad i: along the ship, moving inboard while she settles, resting on
## the drawn sea.
static func foam_position(i: int, t: float) -> Vector3:
	var k: float = float(i) / float(FOAM_COUNT - 1)
	var x: float = lerpf(-10.0, 10.0, k)
	var side: float = 1.0 if i % 2 == 0 else -1.0
	var z: float = side * lerpf(FOAM_Z_OUT_M, FOAM_Z_IN_M, smoother(_foam_u(t)))
	return Vector3(x, SURFACE_Y + sea_mesh_height(x, z, t) + FOAM_LIFT_M, z)


static func _foam_u(t: float) -> float:
	return clampf((t - SINK_START_S) / (SINK_END_S - SINK_START_S), 0.0, 1.0)


static func _shape_x(x: float, t: float, c: float) -> float:
	return crest_shape(sin(x * 0.21 + t * 0.9), c)


static func _shape_z(z: float, t: float, c: float) -> float:
	return crest_shape(sin(z * 0.17 + t * 0.7), c)


static func _fog_value(key: String, t: float) -> float:
	var seg: Dictionary = _segment(FOG_KEYS, clamp_time(t))
	var a: Dictionary = FOG_KEYS[seg["index"]]
	var b: Dictionary = FOG_KEYS[seg["index"] + 1]
	var from: float = a[key]
	var to: float = b[key]
	return lerpf(from, to, seg["k"])


## Finds the key segment holding t. Returns {"index": i, "k": eased 0..1}; after the last key the
## last segment is returned with k = 1.0, so the final key is held.
static func _segment(keys: Array[Dictionary], t: float) -> Dictionary:
	var last: int = keys.size() - 2
	for i: int in range(last + 1):
		var t0: float = keys[i]["t"]
		var t1: float = keys[i + 1]["t"]
		if t < t1 or i == last:
			return {"index": i, "k": smoother((t - t0) / (t1 - t0))}
	return {"index": last, "k": 1.0}
