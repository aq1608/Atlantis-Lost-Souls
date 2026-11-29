class_name SinkingMath
extends RefCounted
## Pure motion of the sinking shot. pose(t) is the whole animation. Values are the starting
## values; the tests assert relations (monotone, bounded, continuous), not literals.

const HEEL_START_S: float = 1.0
const ROLL_END_S: float = 3.5
const SETTLE_S: float = 6.5
const HOLD_START_S: float = 7.0
const GROAN_S: float = 1.5
const UNDERWATER_S: float = 4.5
const FOG_THIN_START_S: float = 5.5
const FOG_THIN_END_S: float = 7.0

const SURFACE_Y: float = 0.0
const SEABED_Y: float = -26.0
## Highest point of the ship in its own frame (the funnel top).
## Rolled over, it touches the seabed.
const SHIP_EXTENT_M: float = 11.0
const SHIP_REST_Y: float = SEABED_Y + SHIP_EXTENT_M
const CITY_CENTRE: Vector3 = Vector3(0.0, SEABED_Y, 0.0)
const CITY_RADIUS_M: float = 14.0
## Metres per second, the continuity bound for the camera.
const CAMERA_MAX_SPEED: float = 30.0
const MAX_TRIANGLES: int = 480

## Camera keyframes: time, position, look-at target. Between keys: smootherstep of the segment.
const CAMERA_KEYS: Array[Dictionary] = [
	{"t": 0.0, "pos": Vector3(46.0, 9.0, 52.0), "target": Vector3(0.0, 2.0, 0.0)},
	{"t": 3.5, "pos": Vector3(30.0, 8.0, 34.0), "target": Vector3(0.0, 0.0, 0.0)},
	{"t": 4.6, "pos": Vector3(20.0, -1.0, 24.0), "target": Vector3(0.0, -4.0, 0.0)},
	{"t": 6.5, "pos": Vector3(14.0, -12.0, 18.0), "target": Vector3(0.0, -15.0, 0.0)},
	{"t": 7.0, "pos": Vector3(12.0, -14.0, 16.0), "target": Vector3(0.0, -15.0, 0.0)},
]

## Fog keyframes: time, near, far. Night haze, then murk at the dive, then thinning (5.5 to 7.0).
const FOG_KEYS: Array[Dictionary] = [
	{"t": 0.0, "near": 20.0, "far": 140.0},
	{"t": 4.2, "near": 20.0, "far": 140.0},
	{"t": 4.6, "near": 1.0, "far": 12.0},
	{"t": 5.5, "near": 1.0, "far": 12.0},
	{"t": 7.0, "near": 1.0, "far": 34.0},
]


static func clamp_time(t: float) -> float:
	return clampf(t, 0.0, PrologueInfo.SINKING_S)


static func smoother(x: float) -> float:
	var u: float = clampf(x, 0.0, 1.0)
	return u * u * u * (u * (u * 6.0 - 15.0) + 10.0)


## Roll about the ship's long axis, radians: 0 at anchor, PI at ROLL_END_S, never decreasing.
static func roll(t: float) -> float:
	var c: float = clamp_time(t)
	return PI * smoother((c - HEEL_START_S) / (ROLL_END_S - HEEL_START_S))


## Ship height: 0 until the roll is done, then down to SHIP_REST_Y by SETTLE_S, never rising.
static func ship_y(t: float) -> float:
	var c: float = clamp_time(t)
	return lerpf(SURFACE_Y, SHIP_REST_Y, smoother((c - ROLL_END_S) / (SETTLE_S - ROLL_END_S)))


## {"roll", "ship_y", "camera_position", "camera_target"} for the time t, clamped to 0 .. SINKING_S.
static func pose(t: float) -> Dictionary:
	var cam: Dictionary = camera_pose(t)
	return {
		"roll": roll(t),
		"ship_y": ship_y(t),
		"camera_position": cam["position"],
		"camera_target": cam["target"],
	}


## {"position", "target"} of the camera at t: eased between keys, held after the last key.
static func camera_pose(t: float) -> Dictionary:
	var seg: Dictionary = _segment(CAMERA_KEYS, clamp_time(t))
	var a: Dictionary = CAMERA_KEYS[seg["index"]]
	var b: Dictionary = CAMERA_KEYS[seg["index"] + 1]
	var k: float = seg["k"]
	var from: Vector3 = a["pos"]
	var to: Vector3 = b["pos"]
	var from_target: Vector3 = a["target"]
	var to_target: Vector3 = b["target"]
	return {"position": from.lerp(to, k), "target": from_target.lerp(to_target, k)}


## Fog near distance at t.
static func fog_near(t: float) -> float:
	return _fog_value("near", t)


## Fog far distance at t.
static func fog_far(t: float) -> float:
	return _fog_value("far", t)


## Bubble height in metres above the camera's view centre for bubble i; rises with t, no wrap.
static func bubble_height(i: int, t: float) -> float:
	return -3.0 + 0.5 * float(i) + 1.6 * maxf(clamp_time(t) - UNDERWATER_S, 0.0)


## 0.0 before UNDERWATER_S, 1.0 after: a bubble is scaled to nothing until the dive.
static func bubble_scale(t: float) -> float:
	return 1.0 if clamp_time(t) >= UNDERWATER_S else 0.0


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
