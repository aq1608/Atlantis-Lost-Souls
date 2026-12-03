class_name DeckMath
extends RefCounted
## Pure motion of the deck shot (Requirements 16.4 to 16.9, 16.13): a first-person view along the
## deck in rain, with a sea that rises, a camera sway that grows, water sheets that creep across
## the deck and spray along the rail. Every function clamps t to 0 .. DURATION_S and reads no
## engine time, so the shot is deterministic. Values are starting values; tests assert relations.

const DURATION_S: float = SinkingMath.DECK_END_S
## Eye height 1.6 m.
const CAMERA_BASE: Vector3 = Vector3(-9.0, 1.6, 1.8)
## Along the deck, toward the rail and the sea.
const CAMERA_TARGET: Vector3 = Vector3(4.0, 1.0, -2.0)
const DECK_LENGTH_M: float = 24.0
const DECK_WIDTH_M: float = 6.0
const RAIL_Z_M: float = -3.0
const RAIL_HEIGHT_M: float = 1.0
const SEA_BELOW_DECK_M: float = 2.4
const WAVE_AMP_START_M: float = 0.4
const WAVE_AMP_END_M: float = 2.0
const SWAY_MIN_RAD: float = PI * 0.6 / 180.0
const SWAY_MAX_RAD: float = PI * 2.5 / 180.0
const SWAY_ROLL_PERIOD_S: float = 4.0
const SWAY_PITCH_PERIOD_S: float = 3.3
const SWAY_PITCH_RATIO: float = 0.6
const SHEET_COUNT: int = 4
const SHEET_START_S: Array[float] = [0.0, 0.8, 1.6, 2.4]
const SHEET_START_EXTENT_M: Array[float] = [0.6, 0.0, 0.0, 0.0]
const SHEET_END_EXTENT_M: Array[float] = [2.0, 3.0, 4.0, 5.0]
const SHEET_LENGTH_M: Array[float] = [10.0, 13.0, 16.0, 19.0]
const SHEET_DEPTH_MAX_M: float = 0.07
const SPRAY_COUNT: int = 8
const SPRAY_PERIOD_S: float = 1.7
const SPRAY_X_START_M: float = -9.0
const SPRAY_X_STEP_M: float = 2.6
const SPRAY_Y_M: float = 0.6
const SPRAY_PHASE_STEP: float = 0.9
## Foam on the swells beyond the rail: sixteen quads at fixed spots on the sea, each shown only
## near a wave crest and sized by the wave amplitude.
const FOAM_COUNT: int = 16
const FOAM_X_START_M: float = -11.0
const FOAM_X_STEP_M: float = 1.5
const FOAM_Z_NEAR_M: float = -5.0
const FOAM_Z_STEP_M: float = 1.1
const FOAM_Z_ROWS: int = 8
const FOAM_ROW_STRIDE: int = 5
const FOAM_SIZE_PER_AMP: float = 0.9
const FOG_NEAR_START: float = 8.0
const FOG_NEAR_END: float = 5.0
const FOG_FAR_START: float = 70.0
const FOG_FAR_END: float = 45.0


## Smoothed progress of the sea, 0 to 1, never decreasing.
static func wave_norm(t: float) -> float:
	return SinkingMath.smoother(_clamp_t(t) / DURATION_S)


static func wave_amplitude(t: float) -> float:
	return lerpf(WAVE_AMP_START_M, WAVE_AMP_END_M, wave_norm(t))


## Mirror of the sea shader wave with wave_amplitude(t), |h| <= wave_amplitude(t).
static func wave_height(x: float, z: float, t: float) -> float:
	var e: float = _clamp_t(t)
	var waves: float = sin(x * 0.21 + e * 0.9) + sin(z * 0.17 + e * 0.7)
	return wave_amplitude(e) * waves * 0.5


static func sway_amplitude(t: float) -> float:
	return lerpf(SWAY_MIN_RAD, SWAY_MAX_RAD, wave_norm(t))


## {position, target, roll, pitch}: the sway is a roll about the view axis and a pitch about the
## right axis, both in radians.
static func camera_pose(t: float) -> Dictionary:
	var e: float = _clamp_t(t)
	var amp: float = sway_amplitude(e)
	return {
		"position": CAMERA_BASE,
		"target": CAMERA_TARGET,
		"roll": amp * sin(TAU * e / SWAY_ROLL_PERIOD_S),
		"pitch": SWAY_PITCH_RATIO * amp * sin(TAU * e / SWAY_PITCH_PERIOD_S + 1.0),
	}


## How far sheet i has crept from the rail across the deck, in metres.
static func sheet_extent(i: int, t: float) -> float:
	var k: int = clampi(i, 0, SHEET_COUNT - 1)
	var s: float = SHEET_START_S[k]
	var u: float = (_clamp_t(t) - s) / (DURATION_S - s)
	return lerpf(SHEET_START_EXTENT_M[k], SHEET_END_EXTENT_M[k], SinkingMath.smoother(u))


## Fraction of the deck covered by water, 0 to 1.
static func sheet_coverage(t: float) -> float:
	var area: float = 0.0
	for i: int in SHEET_COUNT:
		area += sheet_extent(i, t) * SHEET_LENGTH_M[i]
	return area / (SHEET_COUNT * DECK_LENGTH_M * DECK_WIDTH_M)


static func sheet_depth(t: float) -> float:
	return SHEET_DEPTH_MAX_M * wave_norm(t)


## 0 is the wet deck colour and 1 is the sea colour (the stand-in for alpha).
static func sheet_tint(t: float) -> float:
	return wave_norm(t)


static func spray_envelope(t: float) -> float:
	return wave_norm(t)


static func spray_scale(i: int, t: float) -> float:
	var e: float = _clamp_t(t)
	var s: float = maxf(0.0, sin(TAU * e / SPRAY_PERIOD_S + SPRAY_PHASE_STEP * float(i)))
	return spray_envelope(e) * s * s


## Spray sits along the rail, just on the sea side of it.
static func spray_position(i: int, _t: float) -> Vector3:
	var k: int = clampi(i, 0, SPRAY_COUNT - 1)
	return Vector3(SPRAY_X_START_M + SPRAY_X_STEP_M * float(k), SPRAY_Y_M, RAIL_Z_M - 0.2)


## World position of foam quad i: on the sea surface at its fixed x and z.
static func foam_position(i: int, t: float) -> Vector3:
	var k: int = clampi(i, 0, FOAM_COUNT - 1)
	var x: float = FOAM_X_START_M + FOAM_X_STEP_M * float(k)
	var row: int = (k * FOAM_ROW_STRIDE) % FOAM_Z_ROWS
	var z: float = FOAM_Z_NEAR_M - FOAM_Z_STEP_M * float(row)
	return Vector3(x, wave_height(x, z, t) - SEA_BELOW_DECK_M, z)


## Size of foam quad i in metres: zero in a trough, up to FOAM_SIZE_PER_AMP times the wave
## amplitude on a crest, so rougher water throws more foam.
static func foam_scale(i: int, t: float) -> float:
	var h: float = foam_position(i, t).y + SEA_BELOW_DECK_M
	var crest: float = clampf(h / wave_amplitude(t), 0.0, 1.0)
	return FOAM_SIZE_PER_AMP * wave_amplitude(t) * crest


## Visual rain on the deck is at full strength from t = 0.
## The sound fades in; the picture does not.
static func rain_strength(_t: float) -> float:
	return 1.0


static func fog_near(t: float) -> float:
	return lerpf(FOG_NEAR_START, FOG_NEAR_END, _clamp_t(t) / DURATION_S)


static func fog_far(t: float) -> float:
	return lerpf(FOG_FAR_START, FOG_FAR_END, _clamp_t(t) / DURATION_S)


static func _clamp_t(t: float) -> float:
	return clampf(t, 0.0, DURATION_S)
