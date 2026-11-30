class_name PrologueSound
extends RefCounted
## The prologue sound timeline as pure functions of the prologue clock.

const CUE_WAVES: StringName = &"waves"
const CUE_RAIN: StringName = &"rain"
const CUE_HORN: StringName = &"horn"
const CUE_THUNDER: StringName = &"thunder"
const CUE_GROAN: StringName = &"groan"
const CUE_DRONE: StringName = &"drone"
const LOOP_CUES: Array[StringName] = [CUE_WAVES, CUE_RAIN, CUE_DRONE]
const ONE_SHOT_CUES: Array[StringName] = [CUE_HORN, CUE_THUNDER, CUE_GROAN]
const SILENT_DB: float = -80.0

const FADE_IN_S: float = 0.5
const OUTDOOR_FADE_OUT_S: float = 0.3
const HORN_START_S: float = 0.3
const HORN_FILE_S: float = 4.5
const THUNDER_CRACK_IN_FILE_S: float = 1.0
## The flash starts with the fast roll; the crack lies 1.0 s into the thunder file.
const THUNDER_START_S: float = SinkingMath.FAST_ROLL_START_S - THUNDER_CRACK_IN_FILE_S
const GROAN_START_S: float = SinkingMath.GROAN_S
const OUTDOOR_END_S: float = SinkingMath.UNDERWATER_S + OUTDOOR_FADE_OUT_S
const DRONE_FADE_IN_S: float = 1.0
const DRONE_EASE_START_S: float = 11.0
const DRONE_FADE_OUT_START_S: float = 25.0
const DRONE_END_S: float = PrologueInfo.SINKING_S + PrologueInfo.DAY_START_S
## Starting levels, tuned by ear later. The tests assert order and bounds, never these values.
const WAVES_MAX: float = 0.8
const RAIN_MAX: float = 0.6
const HORN_MAX: float = 0.7
const THUNDER_MAX: float = 1.0
const DRONE_SHOT_MAX: float = 0.8
const DRONE_TEXT_MAX: float = 0.35


## One Level (0.0 .. 1.0) per cue for the clock t, clamped to 0.0 .. PrologueInfo.TOTAL_S.
static func levels(t: float) -> Dictionary:
	var c: float = clampf(t, 0.0, PrologueInfo.TOTAL_S)
	var outdoor: float = _outdoor_factor(c)
	var thunder: float = 0.0
	if c >= THUNDER_START_S:
		thunder = THUNDER_MAX * _outdoor_fade_out(c)
	var horn: float = 0.0
	if c >= HORN_START_S and c < end_time(CUE_HORN):
		horn = HORN_MAX
	var groan: float = 0.0
	if c >= GROAN_START_S:
		groan = 1.0
	return {
		CUE_WAVES: WAVES_MAX * outdoor,
		CUE_RAIN: RAIN_MAX * outdoor,
		CUE_HORN: horn,
		CUE_THUNDER: thunder,
		CUE_GROAN: groan,
		CUE_DRONE: _drone_level(c),
	}


## Start time of a one-shot cue. Unknown cue: -1.0.
static func one_shot_start(cue: StringName) -> float:
	match cue:
		CUE_HORN:
			return HORN_START_S
		CUE_THUNDER:
			return THUNDER_START_S
		CUE_GROAN:
			return GROAN_START_S
	return -1.0


## True exactly when previous_t < start and start <= t. Unknown cue: false.
static func one_shot_due(cue: StringName, previous_t: float, t: float) -> bool:
	var start: float = one_shot_start(cue)
	if start < 0.0:
		return false
	return previous_t < start and start <= t


## Time from which the cue is silent and its player can stop.
static func end_time(cue: StringName) -> float:
	match cue:
		CUE_WAVES, CUE_RAIN, CUE_THUNDER:
			return OUTDOOR_END_S
		CUE_HORN:
			return HORN_START_S + HORN_FILE_S
		CUE_DRONE:
			return DRONE_END_S
	return PrologueInfo.TOTAL_S


## Volume in dB for a linear level: SILENT_DB at 0.0 or below, 0 dB at 1.0.
static func to_db(level: float) -> float:
	if level <= 0.0:
		return SILENT_DB
	return maxf(linear_to_db(clampf(level, 0.0, 1.0)), SILENT_DB)


static func _outdoor_fade_out(t: float) -> float:
	return 1.0 - clampf((t - SinkingMath.UNDERWATER_S) / OUTDOOR_FADE_OUT_S, 0.0, 1.0)


static func _outdoor_factor(t: float) -> float:
	return clampf(t / FADE_IN_S, 0.0, 1.0) * _outdoor_fade_out(t)


static func _drone_level(t: float) -> float:
	var ease_amount: float = clampf(
		(t - DRONE_EASE_START_S) / (PrologueInfo.SINKING_S - DRONE_EASE_START_S), 0.0, 1.0
	)
	var base: float = lerpf(DRONE_SHOT_MAX, DRONE_TEXT_MAX, ease_amount)
	var fade_in: float = clampf((t - SinkingMath.UNDERWATER_S) / DRONE_FADE_IN_S, 0.0, 1.0)
	var out_span: float = DRONE_END_S - DRONE_FADE_OUT_START_S
	var fade_out: float = 1.0 - clampf((t - DRONE_FADE_OUT_START_S) / out_span, 0.0, 1.0)
	return base * fade_in * fade_out
