class_name SinkingMath
extends RefCounted
## Pure motion of the capsize shot (Requirement 20). pose(t) is the whole animation. Values are
## the starting values; the tests assert relations (monotone, bounded, continuous), not literals.

const LIST_START_S: float = 2.0
const ROCK_END_S: float = 2.0
const FAST_ROLL_START_S: float = 5.0
const FLICKER_START_S: float = FAST_ROLL_START_S
const LIGHTS_OUT_S: float = FLICKER_START_S + 0.5
const ROLL_END_S: float = 8.0
## The hull is still partly above the water here; the final drop begins (Requirement 21.5).
const SURFACE_BREAK_S: float = 8.0
## The hull is fully below the surface from here (Requirement 21.6).
const SUBMERGED_S: float = 9.8
const FOAM_END_S: float = 9.5
const UNDERWATER_S: float = 8.5
const FOG_REVEAL_START_S: float = PrologueInfo.SINKING_S - 3.0
const SETTLE_S: float = 11.0
const HOLD_START_S: float = 11.0
## The hull groan plays when the fast roll starts (Requirement 20.14).
const GROAN_S: float = FAST_ROLL_START_S

const SURFACE_Y: float = 0.0
const SEABED_Y: float = -26.0
const SHIP_LENGTH_M: float = 28.0
const SHIP_BEAM_M: float = 4.0
const SHIP_HALF_LENGTH_M: float = 14.0
## Lowest point of the ship's bounding box in the ship's own frame.
const SHIP_KEEL_Y_M: float = -1.3
## Frame: the bow points along +X, the beam is Z, a positive roll tips the up axis to +Z.
const BOW_DIRECTION: Vector3 = Vector3.RIGHT
const BEAM_AXIS: Vector3 = Vector3.BACK
const ROLL_TOWARD_SIGN: float = 1.0
## Highest point of the superstructure in the ship's own frame.
const SHIP_EXTENT_M: float = 6.0
## How far the lowest point of the ship is below the seabed at rest.
const SHIP_BURY_M: float = 2.5
const SHIP_REST_Y: float = SEABED_Y + SHIP_EXTENT_M - SHIP_BURY_M
const CITY_CENTRE: Vector3 = Vector3(0.0, SEABED_Y, 0.0)
const CITY_RADIUS_M: float = 14.0

const LIST_MAX_RAD: float = PI * 20.0 / 180.0
const ROLL_FINAL_RAD: float = PI * 100.0 / 180.0
const PITCH_REST_RAD: float = PI * 10.0 / 180.0
const ROCK_AMPLITUDE_RAD: float = PI * 1.5 / 180.0
const ROCK_PERIOD_S: float = 2.5
## Height lost during the fast roll; small, so the hull stays partly above the water.
const ROLL_SINK_M: float = 0.5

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
const WAVE_AMPLITUDE_M: float = 0.4
const MAX_TRIANGLES: int = 800
## Light flicker rate while a deck is going out, in steps per second.
const FLICKER_RATE: float = 16.0

## Lightning: one main flash at the fast roll, then one smaller flicker. Sky and fog only.
const LIGHTNING_S: float = FAST_ROLL_START_S
const LIGHTNING_MAIN_S: float = 0.1
const LIGHTNING_DECAY_S: float = 0.1
const LIGHTNING_GAP_S: float = 0.1
const LIGHTNING_SECOND_S: float = 0.1
const LIGHTNING_SECOND_PEAK: float = 0.4
const LIGHTNING_TOTAL_S: float = 0.4
## Rain fades in with the waves and stops at the dive.
const RAIN_FADE_IN_S: float = 0.5

## Camera keyframes: time, position, look-at target. Between keys: smootherstep of the segment.
## Three-quarter view off the bow (+X) on the roll-toward side (+Z). From ROLL_END_S the target
## is the ship itself (see camera_pose), so the targets of the later keys are not used.
const CAMERA_KEYS: Array[Dictionary] = [
	{"t": 0.0, "pos": Vector3(25.0, 4.0, 25.0), "target": Vector3(0.0, 2.0, 0.0)},
	{"t": 6.0, "pos": Vector3(25.0, 3.5, 24.0), "target": Vector3(0.0, 1.0, 0.0)},
	{"t": 8.0, "pos": Vector3(24.0, 3.0, 23.0), "target": Vector3(0.0, -0.5, 0.0)},
	{"t": 9.0, "pos": Vector3(22.0, -3.0, 21.0), "target": Vector3(0.0, -0.5, 0.0)},
	{"t": 11.0, "pos": Vector3(18.0, -16.0, 18.0), "target": Vector3(0.0, -22.5, 0.0)},
	{"t": 12.0, "pos": Vector3(18.0, -16.0, 18.0), "target": Vector3(0.0, -22.5, 0.0)},
]

## Fog keyframes: time, near, far. Night haze, murk under the water, then the last-3-s reveal.
const FOG_KEYS: Array[Dictionary] = [
	{"t": 0.0, "near": 30.0, "far": 160.0},
	{"t": 8.0, "near": 30.0, "far": 160.0},
	{"t": 8.5, "near": 3.0, "far": 32.0},
	{"t": 9.0, "near": 3.0, "far": 32.0},
	{"t": 12.0, "near": 4.0, "far": 80.0},
]


static func clamp_time(t: float) -> float:
	return clampf(t, 0.0, PrologueInfo.SINKING_S)


static func smoother(x: float) -> float:
	var u: float = clampf(x, 0.0, 1.0)
	return u * u * u * (u * (u * 6.0 - 15.0) + 10.0)


## Rock about the long axis, radians: 0.0 from ROCK_END_S. Requirements 20.2, 20.3, 21.4.
static func rock(t: float) -> float:
	var c: float = clamp_time(t)
	var fade: float = 1.0 - smoother(c - 1.0)
	return ROCK_AMPLITUDE_RAD * sin(TAU * c / ROCK_PERIOD_S) * fade


## Ease-out 0..1 over the list: starts moving at once (visible from about 2 s) and arrives at
## FAST_ROLL_START_S with zero slope, so it joins the fast roll without a kink.
static func list_ease(t: float) -> float:
	var u: float = clampf((t - LIST_START_S) / (FAST_ROLL_START_S - LIST_START_S), 0.0, 1.0)
	return sin(u * PI * 0.5)


## Roll without the rock, radians, never decreasing: the list to 20 degrees at FAST_ROLL_START_S,
## then the fast roll to about 100 degrees at ROLL_END_S (Req 20.2, 20.4, 20.5, 20.8).
static func roll(t: float) -> float:
	var c: float = clamp_time(t)
	var list: float = LIST_MAX_RAD * list_ease(c)
	var fast: float = (
		(ROLL_FINAL_RAD - LIST_MAX_RAD)
		* smoother((c - FAST_ROLL_START_S) / (ROLL_END_S - FAST_ROLL_START_S))
	)
	return list + fast


## Resting tilt, bow down, radians: 0 until ROLL_END_S, then up to PITCH_REST_RAD at SETTLE_S.
## Requirement 20.10.
static func pitch(t: float) -> float:
	var c: float = clamp_time(t)
	return PITCH_REST_RAD * smoother((c - ROLL_END_S) / (SETTLE_S - ROLL_END_S))


## Ship height: 0 to FAST_ROLL_START_S, down ROLL_SINK_M by ROLL_END_S, then the slow-then-fast
## drop smoother(u)^4 to SHIP_REST_Y at SETTLE_S, never rising (Req 20.6, 20.7, 20.9, 21.5, 21.6).
static func ship_y(t: float) -> float:
	var c: float = clamp_time(t)
	var roll_part: float = smoother((c - FAST_ROLL_START_S) / (ROLL_END_S - FAST_ROLL_START_S))
	var u: float = smoother((c - ROLL_END_S) / (SETTLE_S - ROLL_END_S))
	var drop: float = u * u * u * u
	return SURFACE_Y - ROLL_SINK_M * roll_part + (SHIP_REST_Y + ROLL_SINK_M - SURFACE_Y) * drop


## Highest world height of the eight corners of the ship's bounding box under ship_transform(t).
## Conservative on purpose: "partly above the water" is never reported too late (Req 21.5, 21.6).
static func hull_top_y(t: float) -> float:
	var xf: Transform3D = ship_transform(t)
	var top: float = -INF
	for sx: float in [-1.0, 1.0]:
		for y: float in [SHIP_KEEL_Y_M, SHIP_EXTENT_M]:
			for sz: float in [-1.0, 1.0]:
				var corner: Vector3 = Vector3(sx * SHIP_HALF_LENGTH_M, y, sz * SHIP_BEAM_M * 0.5)
				top = maxf(top, (xf * corner).y)
	return top


## Ship transform: roll plus rock about X, minus pitch about Z, origin (0, ship_y, 0) (Req 20.1).
static func ship_transform(t: float) -> Transform3D:
	var angles: Vector3 = Vector3(roll(t) + rock(t), 0.0, -pitch(t))
	return Transform3D(Basis.from_euler(angles), Vector3(0.0, ship_y(t), 0.0))


## {roll, rock, pitch, ship_y, camera_position, camera_target} for t clamped to 0 .. SINKING_S.
## Requirements 20.1 to 20.11.
static func pose(t: float) -> Dictionary:
	var cam: Dictionary = camera_pose(t)
	return {
		"roll": roll(t),
		"rock": rock(t),
		"pitch": pitch(t),
		"ship_y": ship_y(t),
		"camera_position": cam["position"],
		"camera_target": cam["target"],
	}


## Time at which a deck goes out, inside FLICKER_START_S .. LIGHTS_OUT_S; deck 0 is lowest.
## Requirement 20.13.
static func deck_out_time(deck: int) -> float:
	return FLICKER_START_S + float(deck + 1) * (LIGHTS_OUT_S - FLICKER_START_S) / float(DECK_COUNT)


## Light level of a deck, 0.0 .. 1.0: 1.0 before its flicker, a square flicker, 0.0 after.
## Requirements 20.12, 20.13.
static func deck_light(deck: int, t: float) -> float:
	var out: float = deck_out_time(deck)
	var start: float = out - (LIGHTS_OUT_S - FLICKER_START_S) / float(DECK_COUNT)
	if t < start:
		return 1.0
	if t >= out:
		return 0.0
	return 1.0 if int(floor((t - start) * FLICKER_RATE)) % 2 == 0 else 0.0


## True while the ship lights have not begun to flicker (Req 20.12).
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


## Rain strength 0.0 .. 1.0: fades in over RAIN_FADE_IN_S, holds, and is 0.0 from UNDERWATER_S on.
static func rain_strength(t: float) -> float:
	if t < 0.0 or t >= UNDERWATER_S:
		return 0.0
	return clampf(t / RAIN_FADE_IN_S, 0.0, 1.0)


## {position, target} of the camera at t: eased between keys, held after the last key. From
## ROLL_END_S the target is exactly (0, ship_y(t), 0). Requirements 20.15 to 20.17, 21.1 to 21.3.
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
	if clamp_time(t) >= ROLL_END_S:
		target = Vector3(0.0, ship_y(t), 0.0)
	return {"position": from.lerp(to, k), "target": target}


## Fog near distance at t (Req 20.18).
static func fog_near(t: float) -> float:
	return _fog_value("near", t)


## Fog far distance at t; grows over the last three seconds (Req 20.19).
static func fog_far(t: float) -> float:
	return _fog_value("far", t)


## Time at which bubble i leaves the ship (Req 20.28).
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
## rises at BUBBLE_RISE_MPS and sways at most BUBBLE_SWAY_M sideways (Req 20.28).
static func bubble_world(i: int, t: float) -> Vector3:
	var emit: float = bubble_emit_time(i)
	var age: float = maxf(clamp_time(t) - emit, 0.0)
	var start: Vector3 = ship_transform(emit) * bubble_origin(i)
	var dir: Vector3 = Vector3(cos(float(i)), 0.0, sin(float(i)))
	var sway: Vector3 = dir * (0.5 * BUBBLE_SWAY_M) * sin(2.0 * age + float(i))
	return start + Vector3.UP * (BUBBLE_RISE_MPS * age) + sway


## Side length of bubble i, 0.1 .. 0.3 metres (Req 20.27).
static func bubble_size(i: int) -> float:
	return 0.1 + 0.02 * float((i * 7) % 11)


## 0.0 before emission and once the bubble is above SURFACE_Y; 1.0 otherwise (Req 20.29).
static func bubble_scale(i: int, t: float) -> float:
	if clamp_time(t) < bubble_emit_time(i):
		return 0.0
	return 1.0 if bubble_world(i, t).y <= SURFACE_Y else 0.0


## Foam quad scale: 0.0 outside FAST_ROLL_START_S .. FOAM_END_S, a bump inside (Req 20.23).
static func foam_scale(i: int, t: float) -> float:
	if t <= FAST_ROLL_START_S or t >= FOAM_END_S:
		return 0.0
	var u: float = (t - FAST_ROLL_START_S) / (FOAM_END_S - FAST_ROLL_START_S)
	return sin(PI * u) * (0.8 + 0.1 * float(i % 3))


## World position of foam quad i on the waterline along the ship's length (Req 20.23).
static func foam_position(i: int, t: float) -> Vector3:
	var k: float = float(i) / float(FOAM_COUNT - 1)
	var x: float = lerpf(-10.0, 10.0, k)
	var side: float = 1.0 if i % 2 == 0 else -1.0
	var z: float = side * (SHIP_BEAM_M * 0.5 + 0.3)
	return Vector3(x, SURFACE_Y + wave_height(x, z, t) + 0.05, z)


## Mirror of the sea shader wave, |h| <= WAVE_AMPLITUDE_M (Req 20.21).
static func wave_height(x: float, z: float, elapsed: float) -> float:
	var waves: float = sin(x * 0.21 + elapsed * 0.9) + sin(z * 0.17 + elapsed * 0.7)
	return WAVE_AMPLITUDE_M * waves * 0.5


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
