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
## Sea: calm values (kept) and the rough values reached at SWELL_END_S (task 16).
const WAVE_AMPLITUDE_M: float = 0.8
const SWELL_END_S: float = 12.0
const SWELL_AMPLITUDE_END_M: float = 3.6
const CREST_END: float = 0.6
const CAP_THRESHOLD_CALM: float = 1.0
const CAP_THRESHOLD_ROUGH: float = 0.7
## Whitecap specks: hashed world cells of CAP_CELL_M, a fraction CAP_COVERAGE of them white,
## redrawn at the foam flicker rate. A crest top must also land on a white cell.
const CAP_CELL_M: float = 0.4
const CAP_COVERAGE: float = 0.3
## Swell: crests run across the View_Axis (31 m apart) and travel toward the camera at 11 m/s.
const SWELL_K: float = 0.2
const SWELL_W: float = 2.2
const SWELL_NEAR_WEIGHT: float = 0.8
const SWELL_ENV_MIN: float = 0.25
const SWELL_ENV_R0_M: float = 14.0
const SWELL_ENV_R1_M: float = 40.0
## Cross swell that bends the horizon; weighted 0 near the ship and HORIZON_WEIGHT far away.
const HORIZON_K: float = 0.035
const HORIZON_WEIGHT: float = 0.8
const HORIZON_R0_M: float = 40.0
const HORIZON_R1_M: float = 120.0
const HORIZON_SAMPLE_M: float = 150.0
const HORIZON_POINTS: int = 129
## Silhouette rays (horizon_profile): distance sampled and steps along each ray.
const HORIZON_RAY_MAX_M: float = 230.0
const HORIZON_RAY_STEPS: int = 96
## View-aligned grid: a runs along VIEW_AXIS (toward the camera), c along CROSS_AXIS.
const VIEW_AXIS: Vector2 = Vector2(0.7071067811865476, 0.7071067811865476)
const CROSS_AXIS: Vector2 = Vector2(-0.7071067811865476, 0.7071067811865476)
## 10 cells along a (rows 8 m apart near the ship, wide apart far away) by 11 across (24 m apart
## around the ship, 30 to 70 m far out), so the horizon is a polyline of 11 segments.
const SEA_A_NODES: Array[float] = [
	-200.0, -120.0, -66.0, -36.0, -20.0, -10.0, -2.0, 6.0, 14.0, 22.0, 30.0, 200.0
]
const SEA_C_NODES: Array[float] = [
	-200.0, -130.0, -90.0, -60.0, -30.0, 0.0, 30.0, 60.0, 90.0, 130.0, 200.0
]
## Hills (change request 3, round 2): big swells added to the node heights on top of the Swell
## (not part of wave_norm, so the Swell bounds stay). Ridges run along the View_Axis and drift
## across it near the ship; they are 0.0 within HILL_IN_R0_M of the ship axis and inside the sight
## corridor |c| < HILL_LAT_C0_M, so the near crests that hide the hull stay those of the Swell and
## Breakers. HILL_OUT is past the grid edge: the far hills carry the wavy horizon.
const HILL_AMPLITUDE_M: float = 15.0
const HILL_KC: float = 0.07
const HILL_C_SPEED: float = 0.3
const HILL_KA: float = 0.06
const HILL_A_SPEED: float = 0.5
const HILL_A_DEPTH: float = 0.3
## The drift fades to 0.0 between HILL_DRIFT_R0_M and HILL_DRIFT_R1_M, so the far hills stay put.
const HILL_DRIFT_R0_M: float = 60.0
const HILL_DRIFT_R1_M: float = 90.0
## The hills are also 0.0 inside the sight corridor |c| < HILL_LAT_C0_M (the camera and the hull).
const HILL_LAT_C0_M: float = 12.0
const HILL_LAT_C1_M: float = 24.0
const HILL_IN_R0_M: float = 25.0
const HILL_IN_R1_M: float = 40.0
const HILL_OUT_R0_M: float = 300.0
const HILL_OUT_R1_M: float = 400.0
## Slope shading: the moon direction on the sea (the shader uniform default), the light vector
## (LIGHT_H across, LIGHT_Y up, unit length), the gain on the Lambert difference to a flat sea.
const MOON_DIR: Vector2 = Vector2(-0.7071067811865476, -0.7071067811865476)
const LIGHT_H: float = 0.8
const LIGHT_Y: float = 0.6
const SHADE_GAIN: float = 1.6
const SHADE_MIN: float = 0.3
const SHADE_MAX: float = 1.3
## Trough-to-crest tint: the height is divided by wave_amplitude / SEA_TINT_GAIN,
## so the tint reaches the crest colour at 1 / SEA_TINT_GAIN of the swell amplitude.
const SEA_TINT_GAIN: float = 1.2
const SLOPE_STEP_M: float = 1.0
## The silhouette peaks of the horizon must stand this far (degrees) above the dip between them.
const HORIZON_PEAK_SWING_DEG: float = 0.5
## Side of the sea plane (the grid spans -200 .. 200 on both axes).
const SEA_SIZE_M: float = 400.0
## Deck heights in the ship's own frame.
const MAIN_DECK_LOCAL_Y_M: float = 2.4
const TOP_DECK_LOCAL_Y_M: float = 5.2
## Sea tint: trough and crest colours mixed by sea_tint.
const SEA_TROUGH_COLOR: Color = Color(0.10, 0.14, 0.20)
const SEA_CREST_COLOR: Color = Color(0.26, 0.34, 0.44)
## Breakers: BREAK_HIT_S is when the crest line crosses the ship axis (a = 0).
const BREAK_HIT_S: Array[float] = [10.5, 12.5, 14.5]
const BREAK_HEIGHT_M: Array[float] = [3.0, 3.6, 4.2]
const BREAK_SPEED_MPS: float = 8.0
const BREAK_HALF_LENGTH_M: float = 6.0
const BREAK_HALF_WIDTH_M: float = 18.0
const BREAK_FADE_WIDTH_M: float = 40.0
const BREAK_WINDOW_S: float = 1.5
const BREAK_RISE_S: float = 1.0
const BREAK_FALL_START_S: float = 0.75
const BREAK_LIP_M: float = 1.4
## At a life of 1.0 the crest line stands this far above the main deck (level with the top deck).
const BREAK_CREST_OVER_DECK_M: float = 2.0
const BREAKER_QUADS: int = 6
const BREAK_SEGMENT_M: float = 12.0
const BREAK_FACE_M: float = 3.2
const BREAK_FACE_ANGLE_RAD: float = PI / 3.0
const BREAK_LIP_DEPTH_M: float = 2.0
const BREAK_LIP_ANGLE_RAD: float = PI / 12.0
const QUAD_HIDDEN_SCALE: float = 0.001
## Wash: flat quads that trail behind each crest and are held over the ship.
const WASH_QUADS: int = 2
const WASH_GAP_M: float = 3.0
const WASH_MAX_A_M: float = 5.0
const WASH_LEAD_S: float = 0.2
const WASH_HOLD_S: float = 1.8
const WASH_FADE_S: float = 0.5
const WASH_SIZE_M: Vector2 = Vector2(20.0, 5.0)
## Hull spray: one burst per breaker hit on the camera side of the hull.
const SPRAY_BURST_COUNT: int = 6
const SPRAY_DELAY_S: float = 0.15
const SPRAY_LIFE_S: float = 1.1
const SPRAY_RISE_M: float = 5.0
const SPRAY_SIZE_M: float = 2.4
## Spray quads are this many times taller than wide, so a burst reads as a rising plume.
const SPRAY_TALL_RATIO: float = 2.0
## Final surge around the ship.
const SURGE_HEIGHT_M: float = 3.0
const SURGE_START_S: float = 14.6
const SURGE_RISE_S: float = 1.2
const SURGE_R0_M: float = 16.0
const SURGE_R1_M: float = 30.0
## Foam cells (mirror of the Foam_Shader).
const FOAM_CELL_M: float = 0.25
const FOAM_FLICKER_HZ: float = 6.0
## Sight line tests: points on the segment from the camera.
const SIGHT_POINTS: int = 160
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


## 0.0 up to SINK_START_S, 1.0 from SWELL_END_S, smoother in between.
static func swell_ramp(t: float) -> float:
	return smoother((t - SINK_START_S) / (SWELL_END_S - SINK_START_S))


static func wave_amplitude(t: float) -> float:
	return lerpf(WAVE_AMPLITUDE_M, SWELL_AMPLITUDE_END_M, swell_ramp(t))


static func crest_sharpness(t: float) -> float:
	return lerpf(0.0, CREST_END, swell_ramp(t))


static func cap_threshold(t: float) -> float:
	return lerpf(CAP_THRESHOLD_CALM, CAP_THRESHOLD_ROUGH, sea_ramp(t))


## Mirror of the exterior sea shader speck hash, in [0, 1): one value per CAP_CELL_M world cell.
static func cap_speck(x: float, z: float, t: float) -> float:
	var cell: Vector3 = Vector3(floorf(x / CAP_CELL_M), 0.0, floorf(z / CAP_CELL_M))
	return foam_hash(cell, floorf(t * FOAM_FLICKER_HZ))


## Mirror of the sea shader whitecap: a crest top (wave at the threshold) on a white speck cell.
static func is_whitecap(x: float, z: float, t: float) -> bool:
	return wave_norm(x, z, t) >= cap_threshold(t) and cap_speck(x, z, t) < CAP_COVERAGE


## (v + c (2 v^2 - 1)) / (1 + c): |result| <= 1 for v in [-1, 1] and c in [0, 1].
## Mean is 0 over a sine.
static func crest_shape(v: float, c: float) -> float:
	return (v + c * (2.0 * v * v - 1.0)) / (1.0 + c)


## (a, c) of a world point: along the View_Axis and across it.
static func sea_ac(x: float, z: float) -> Vector2:
	return Vector2(x * VIEW_AXIS.x + z * VIEW_AXIS.y, x * CROSS_AXIS.x + z * CROSS_AXIS.y)


## World (x, z) of the point (a, c); the inverse of sea_ac.
static func sea_xz(a: float, c: float) -> Vector2:
	return Vector2(a * VIEW_AXIS.x + c * CROSS_AXIS.x, a * VIEW_AXIS.y + c * CROSS_AXIS.y)


## Mirror of the exterior sea shader swell, in [-1, 1]. Near the ship a swell along a (travelling
## toward the camera) with weight at most 0.8; far away that weight falls to 0.2 and a fixed cross
## swell along c rises to 0.8, so the two weights never add up to more than 1.
static func wave_norm(x: float, z: float, t: float) -> float:
	var cs: float = crest_sharpness(t)
	var ac: Vector2 = sea_ac(x, z)
	var r: float = sqrt(x * x + z * z)
	var env: float = lerpf(SWELL_ENV_MIN, 1.0, 1.0 - smoothstep(SWELL_ENV_R0_M, SWELL_ENV_R1_M, r))
	var near: float = crest_shape(sin(SWELL_K * ac.x - SWELL_W * t), cs)
	var far: float = crest_shape(sin(HORIZON_K * ac.y), cs)
	var far_weight: float = smoothstep(HORIZON_R0_M, HORIZON_R1_M, r) * HORIZON_WEIGHT
	return env * SWELL_NEAR_WEIGHT * near + far_weight * far


## The Swell only, |h| <= wave_amplitude(t). Breakers and the surge come with sea_node_height.
static func wave_height(x: float, z: float, elapsed: float) -> float:
	return wave_amplitude(elapsed) * wave_norm(x, z, elapsed)


## Height of grid node (i, j): i indexes SEA_A_NODES, j indexes SEA_C_NODES. The Swell plus the
## Breakers plus the Final_Surge.
static func sea_node_height(i: int, j: int, t: float) -> float:
	var a: float = SEA_A_NODES[i]
	var c: float = SEA_C_NODES[j]
	var xz: Vector2 = sea_xz(a, c)
	return swell_surface(a, c, t) + breaker_height(a, c, t) + surge_height(xz.length(), t)


## Hill height at (a, c): HILL_AMPLITUDE_M ramped like the swell, times the ring window, times a
## slow variation along a (0.7 .. 1.0), times a crest-shaped ridge across c that drifts at
## HILL_C_SPEED.
static func hill_height(a: float, c: float, t: float) -> float:
	var r: float = sqrt(a * a + c * c)
	var window: float = smoothstep(HILL_IN_R0_M, HILL_IN_R1_M, r)
	window *= 1.0 - smoothstep(HILL_OUT_R0_M, HILL_OUT_R1_M, r)
	window *= smoothstep(HILL_LAT_C0_M, HILL_LAT_C1_M, absf(c))
	if window <= 0.0:
		return 0.0
	var drift: float = 1.0 - smoothstep(HILL_DRIFT_R0_M, HILL_DRIFT_R1_M, r)
	var ridge: float = crest_shape(sin(HILL_KC * c - HILL_C_SPEED * t * drift), crest_sharpness(t))
	var along: float = (
		1.0 - HILL_A_DEPTH + HILL_A_DEPTH * sin(HILL_KA * a - HILL_A_SPEED * t * drift)
	)
	return hill_amplitude(t) * window * along * ridge


## HILL_AMPLITUDE_M ramped linearly: 0.0 up to SINK_START_S, full from SINK_END_S. Still growing
## after SWELL_END_S, so the static far hills keep the horizon getting wavier to the end.
static func hill_amplitude(t: float) -> float:
	return HILL_AMPLITUDE_M * clampf((t - SINK_START_S) / (SINK_END_S - SINK_START_S), 0.0, 1.0)


## The smooth sea the fragment shader lights: the Swell plus the hills (no Breakers, no surge).
static func swell_surface(a: float, c: float, t: float) -> float:
	var xz: Vector2 = sea_xz(a, c)
	return wave_height(xz.x, xz.y, t) + hill_height(a, c, t)


## Gradient of swell_surface in world (x, z): central differences of SLOPE_STEP_M along a and c, the
## same four samples the sea fragment shader takes.
static func swell_slope(x: float, z: float, t: float) -> Vector2:
	var ac: Vector2 = sea_ac(x, z)
	var e: float = SLOPE_STEP_M
	var da: float = swell_surface(ac.x + e, ac.y, t) - swell_surface(ac.x - e, ac.y, t)
	var dc: float = swell_surface(ac.x, ac.y + e, t) - swell_surface(ac.x, ac.y - e, t)
	return (VIEW_AXIS * da + CROSS_AXIS * dc) / (2.0 * e)


## Brightness factor of a sea face with world slope g, lit from the moon: 1.0 on a flat sea,
## lower when the face turns away from the moon, higher when it turns toward it.
static func slope_shade(g: Vector2) -> float:
	var n: Vector3 = Vector3(-g.x, 1.0, -g.y).normalized()
	var light: Vector3 = Vector3(MOON_DIR.x * LIGHT_H, LIGHT_Y, MOON_DIR.y * LIGHT_H).normalized()
	var lit: float = clampf(n.dot(light), 0.0, 1.0)
	return clampf(1.0 + SHADE_GAIN * (lit - light.y), SHADE_MIN, SHADE_MAX)


## Brightness factor of the sea at (x, z): slope_shade of swell_slope.
static func sea_shade(x: float, z: float, t: float) -> float:
	return slope_shade(swell_slope(x, z, t))


## Height of the drawn PlaneMesh: node heights interpolated over the triangle of the cell that
## holds (x, z). The split follows the PlaneMesh index order (diagonal u + v = 1, u along i).
static func sea_mesh_height(x: float, z: float, t: float) -> float:
	var ac: Vector2 = sea_ac(x, z)
	var i: int = _node_cell(SEA_A_NODES, ac.x)
	var j: int = _node_cell(SEA_C_NODES, ac.y)
	var u: float = clampf((ac.x - SEA_A_NODES[i]) / (SEA_A_NODES[i + 1] - SEA_A_NODES[i]), 0.0, 1.0)
	var v: float = clampf((ac.y - SEA_C_NODES[j]) / (SEA_C_NODES[j + 1] - SEA_C_NODES[j]), 0.0, 1.0)
	var h00: float = sea_node_height(i, j, t)
	var h10: float = sea_node_height(i + 1, j, t)
	var h01: float = sea_node_height(i, j + 1, t)
	if u + v <= 1.0:
		return h00 + u * (h10 - h00) + v * (h01 - h00)
	var h11: float = sea_node_height(i + 1, j + 1, t)
	return h11 + (1.0 - u) * (h01 - h11) + (1.0 - v) * (h10 - h11)


## Sea tint 0.0 (trough) .. 1.0 (crest), non-decreasing in the height h.
static func sea_tint(h: float, t: float) -> float:
	return clampf((SEA_TINT_GAIN * h / maxf(wave_amplitude(t), 0.01) + 1.0) * 0.5, 0.0, 1.0)


## Peak-to-peak sea_mesh_height over HORIZON_POINTS points on the segment HORIZON_SAMPLE_M from
## the camera along its horizontal view direction, across it, as wide as the horizontal view.
static func horizon_waviness(t: float) -> float:
	var cam: Dictionary = camera_pose(t)
	var pos: Vector3 = cam["position"]
	var tgt: Vector3 = cam["target"]
	var dir: Vector2 = Vector2(tgt.x - pos.x, tgt.z - pos.z).normalized()
	var side: Vector2 = Vector2(-dir.y, dir.x)
	var centre: Vector2 = Vector2(pos.x, pos.z) + dir * HORIZON_SAMPLE_M
	var half: float = HORIZON_SAMPLE_M * tan(deg_to_rad(CAMERA_FOV_DEG * 0.5)) * 4.0 / 3.0
	var lo: float = INF
	var hi: float = -INF
	for n: int in range(HORIZON_POINTS):
		var k: float = lerpf(-half, half, float(n) / float(HORIZON_POINTS - 1))
		var p: Vector2 = centre + side * k
		var h: float = sea_mesh_height(p.x, p.y, t)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return hi - lo


## The sea silhouette seen by the camera: for each of `columns` directions across the horizontal
## field of view, the highest elevation angle in degrees of the drawn sea (sea_mesh_height) along
## that ground ray, sampled HORIZON_RAY_STEPS times out to HORIZON_RAY_MAX_M.
static func horizon_profile(t: float, columns: int) -> PackedFloat32Array:
	var cam: Dictionary = camera_pose(t)
	var pos: Vector3 = cam["position"]
	var tgt: Vector3 = cam["target"]
	var dir: Vector2 = Vector2(tgt.x - pos.x, tgt.z - pos.z).normalized()
	var half: float = atan(tan(deg_to_rad(CAMERA_FOV_DEG * 0.5)) * 4.0 / 3.0)
	var out: PackedFloat32Array = PackedFloat32Array()
	for n: int in range(columns):
		var ray: Vector2 = dir.rotated(lerpf(-half, half, float(n) / float(columns - 1)))
		var best: float = -90.0
		for s: int in range(1, HORIZON_RAY_STEPS + 1):
			var dist: float = HORIZON_RAY_MAX_M * float(s) / float(HORIZON_RAY_STEPS)
			var p: Vector2 = Vector2(pos.x, pos.z) + ray * dist
			best = maxf(best, rad_to_deg(atan2(sea_mesh_height(p.x, p.y, t) - pos.y, dist)))
		out.append(best)
	return out


## Number of local maxima of `profile` that stand at least `swing` above the lowest value between
## them and the next maximum or the ends (a zig-zag filter with hysteresis `swing`).
static func profile_peaks(profile: PackedFloat32Array, swing: float) -> int:
	var peaks: int = 0
	var rising: bool = true
	var extreme: float = profile[0]
	for v: float in profile:
		if rising and v > extreme:
			extreme = v
		elif rising and v < extreme - swing:
			peaks += 1
			rising = false
			extreme = v
		elif not rising and v < extreme:
			extreme = v
		elif not rising and v > extreme + swing:
			rising = true
			extreme = v
	return peaks + (1 if rising else 0)


## Higher end of the main deck, world y: the larger y of the two ends of the deck centre line.
static func main_deck_y(t: float) -> float:
	var xf: Transform3D = ship_transform(t)
	var bow: Vector3 = xf * Vector3(SHIP_HALF_LENGTH_M, MAIN_DECK_LOCAL_Y_M, 0.0)
	var stern: Vector3 = xf * Vector3(-SHIP_HALF_LENGTH_M, MAIN_DECK_LOCAL_Y_M, 0.0)
	return maxf(bow.y, stern.y)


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


## Life of Breaker k, 0.0 .. 1.0: 1.0 at the hit, 0.0 outside hit +- BREAK_WINDOW_S.
static func breaker_life(k: int, t: float) -> float:
	var hit: float = BREAK_HIT_S[k]
	if absf(t - hit) >= BREAK_WINDOW_S:
		return 0.0
	var rise_from: float = hit - BREAK_WINDOW_S
	var rising: float = smoothstep(rise_from, rise_from + BREAK_RISE_S, t)
	var falling: float = smoothstep(hit + BREAK_FALL_START_S, hit + BREAK_WINDOW_S, t)
	return rising * (1.0 - falling)


## Position of the crest line of Breaker k along the View_Axis; 0.0 at the hit, then toward the
## camera.
static func breaker_centre_a(k: int, t: float) -> float:
	return (t - BREAK_HIT_S[k]) * BREAK_SPEED_MPS


## Height added to the sea at (a, c) by all three Breakers.
static func breaker_height(a: float, c: float, t: float) -> float:
	var across: float = 1.0 - smoothstep(BREAK_HALF_WIDTH_M, BREAK_FADE_WIDTH_M, absf(c))
	var total: float = 0.0
	for k: int in range(BREAK_HIT_S.size()):
		var life: float = breaker_life(k, t)
		if life <= 0.0:
			continue
		var u: float = (a - breaker_centre_a(k, t)) / BREAK_HALF_LENGTH_M
		total += BREAK_HEIGHT_M[k] * life * _hump(u) * across
	return total


## World y of the crest line of Breaker k at its centre line: above the drawn sea and the main deck.
static func breaker_crest_y(k: int, t: float) -> float:
	var xz: Vector2 = sea_xz(breaker_centre_a(k, t), 0.0)
	var over_deck: float = main_deck_y(t) + BREAK_CREST_OVER_DECK_M * breaker_life(k, t)
	var base: float = maxf(sea_mesh_height(xz.x, xz.y, t), over_deck)
	return base + BREAK_LIP_M * breaker_life(k, t)


## Transform of unit quad q (0 to 5) of Breaker k: q % 3 picks the 12 m segment across the crest,
## q / 3 picks the face (0) or the lip (1). Scale QUAD_HIDDEN_SCALE when the life is 0.0.
static func breaker_quad_transform(k: int, q: int, t: float) -> Transform3D:
	var life: float = breaker_life(k, t)
	var c: float = BREAK_SEGMENT_M * float((q % 3) - 1)
	var xz: Vector2 = sea_xz(breaker_centre_a(k, t), c)
	var top: Vector3 = Vector3(xz.x, breaker_crest_y(k, t), xz.y)
	if life <= 0.0:
		return Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * QUAD_HIDDEN_SCALE), top)
	if q < 3:
		return _slope_quad(top, BREAK_FACE_ANGLE_RAD, BREAK_FACE_M * life)
	return _slope_quad(top, BREAK_LIP_ANGLE_RAD, BREAK_LIP_DEPTH_M * life)


## Life of the Wash of Breaker k: 1.0 from just before the hit for WASH_HOLD_S, then a linear fade.
static func wash_life(k: int, t: float) -> float:
	var hit: float = BREAK_HIT_S[k]
	if t < hit - WASH_LEAD_S:
		return 0.0
	return clampf(1.0 - (t - hit - WASH_HOLD_S) / WASH_FADE_S, 0.0, 1.0)


## Transform of flat Wash quad j of Breaker k: behind the crest, on the sea or the main deck.
static func wash_quad_transform(k: int, j: int, t: float) -> Transform3D:
	var a: float = minf(breaker_centre_a(k, t) - WASH_GAP_M * float(j + 1), WASH_MAX_A_M)
	var xz: Vector2 = sea_xz(a, 0.0)
	var y: float = maxf(sea_mesh_height(xz.x, xz.y, t), main_deck_y(t)) + FOAM_LIFT_M
	var origin: Vector3 = Vector3(xz.x, y, xz.y)
	if wash_life(k, t) <= 0.0:
		return Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * QUAD_HIDDEN_SCALE), origin)
	var across: Vector3 = Vector3(CROSS_AXIS.x, 0.0, CROSS_AXIS.y) * WASH_SIZE_M.x
	var along: Vector3 = Vector3(VIEW_AXIS.x, 0.0, VIEW_AXIS.y) * WASH_SIZE_M.y
	return Transform3D(Basis(across, along, Vector3.UP), origin)


## Side length of the spray quads of the burst that is alive at t, else 0.0.
static func spray_burst_scale(_i: int, t: float) -> float:
	var u: float = _spray_age(t)
	if u <= 0.0 or u >= SPRAY_LIFE_S:
		return 0.0
	return SPRAY_SIZE_M * sin(PI * u / SPRAY_LIFE_S)


## World position of spray quad i (0 .. SPRAY_BURST_COUNT - 1): along the hull on the camera side,
## rising with the age of the burst.
static func spray_burst_position(i: int, t: float) -> Vector3:
	var u: float = clampf(_spray_age(t), 0.0, SPRAY_LIFE_S)
	var x: float = lerpf(-9.0, 9.0, float(i) / float(SPRAY_BURST_COUNT - 1))
	var y: float = MAIN_DECK_LOCAL_Y_M - 1.0 + SPRAY_RISE_M * smoother(u / SPRAY_LIFE_S)
	return ship_transform(t) * Vector3(x, y, SHIP_BEAM_M * 0.5 + 0.3)


## Height of the Final_Surge at distance r from the ship axis.
static func surge_height(r: float, t: float) -> float:
	var rise: float = smoother((t - SURGE_START_S) / SURGE_RISE_S)
	return SURGE_HEIGHT_M * rise * (1.0 - smoothstep(SURGE_R0_M, SURGE_R1_M, r))


## Mirror of the Foam_Shader hash, in [0, 1).
static func foam_hash(cell: Vector3, step: float) -> float:
	var shifted: Vector3 = cell + Vector3(step * 17.0, 0.0, 0.0)
	var s: float = sin(shifted.dot(Vector3(12.9898, 78.233, 37.719))) * 43758.5453
	return s - floorf(s)


## True when the foam cell holding world point p is white at time t for the asked coverage.
static func foam_cell_on(p: Vector3, t: float, coverage: float) -> bool:
	var cell: Vector3 = (p / FOAM_CELL_M).floor()
	return foam_hash(cell, floorf(t * FOAM_FLICKER_HZ)) < coverage


## Sight_Clearance: the highest the drawn sea rises above the sight line from the camera to p,
## over SIGHT_POINTS points of the open segment. p is hidden when it is 0.0 or more.
static func sight_clearance(p: Vector3, t: float) -> float:
	var cam: Vector3 = camera_pose(t)["position"]
	var best: float = -INF
	for n: int in range(1, SIGHT_POINTS + 1):
		var q: Vector3 = cam.lerp(p, float(n) / float(SIGHT_POINTS + 1))
		best = maxf(best, sea_mesh_height(q.x, q.z, t) - q.y)
	return best


## The point on the camera side of the top deck, at half its height above SURFACE_Y.
static func lower_half_point(t: float) -> Vector3:
	var p: Vector3 = ship_transform(t) * Vector3(0.0, TOP_DECK_LOCAL_Y_M, SHIP_BEAM_M * 0.5)
	return Vector3(p.x, SURFACE_Y + 0.5 * maxf(p.y - SURFACE_Y, 0.0), p.z)


## The four upper corners of the ship's bounding box in world space.
static func hull_top_corners(t: float) -> PackedVector3Array:
	var xf: Transform3D = ship_transform(t)
	var out: PackedVector3Array = PackedVector3Array()
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			out.append(xf * Vector3(sx * SHIP_HALF_LENGTH_M, SHIP_EXTENT_M, sz * SHIP_BEAM_M * 0.5))
	return out


## (1 - u^2)^2 for |u| < 1, else 0.0.
static func _hump(u: float) -> float:
	if absf(u) >= 1.0:
		return 0.0
	var w: float = 1.0 - u * u
	return w * w


## Age of the current spray burst: t minus the first hit plus delay that is at most t, but only
## while the burst is within SPRAY_LIFE_S; otherwise -1.0.
static func _spray_age(t: float) -> float:
	for hit: float in BREAK_HIT_S:
		var u: float = t - (hit + SPRAY_DELAY_S)
		if u > 0.0 and u < SPRAY_LIFE_S:
			return u
	return -1.0


## Unit quad hanging from the crest point `top`, tilted `angle` from the horizontal, going down
## and toward the camera, `length` along the slope and BREAK_SEGMENT_M wide.
static func _slope_quad(top: Vector3, angle: float, length: float) -> Transform3D:
	var fwd: Vector3 = Vector3(VIEW_AXIS.x, 0.0, VIEW_AXIS.y)
	var side: Vector3 = Vector3(CROSS_AXIS.x, 0.0, CROSS_AXIS.y)
	var down: Vector3 = fwd * cos(angle) + Vector3.DOWN * sin(angle)
	var normal: Vector3 = fwd * sin(angle) + Vector3.UP * cos(angle)
	var basis: Basis = Basis(-side * BREAK_SEGMENT_M, -down * length, normal)
	return Transform3D(basis, top + down * (0.5 * length))


static func _foam_u(t: float) -> float:
	return clampf((t - SINK_START_S) / (SINK_END_S - SINK_START_S), 0.0, 1.0)


## Index i of the cell [nodes[i], nodes[i + 1]) that holds v, clamped to the grid.
static func _node_cell(nodes: Array[float], v: float) -> int:
	var last: int = nodes.size() - 2
	for i: int in range(last):
		if v < nodes[i + 1]:
			return i
	return last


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
