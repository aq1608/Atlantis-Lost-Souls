class_name PrologueSound
extends RefCounted
## The prologue sound timeline as pure functions of the prologue clock.
## Deck shot 0 .. CUT_S, exterior shot from CUT_S, strike at STRIKE_S, sinking from SINK_START_S.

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
const THUNDER_FILE_S: float = 6.0
const THUNDER_CRACK_IN_FILE_S: float = 1.0
## The flash starts with the strike; the crack lies 1.0 s into the thunder file.
const THUNDER_START_S: float = SinkingMath.STRIKE_S - THUNDER_CRACK_IN_FILE_S
const GROAN_START_S: float = SinkingMath.SINK_START_S
const OUTDOOR_END_S: float = SinkingMath.UNDERWATER_S + OUTDOOR_FADE_OUT_S
const DRONE_FADE_IN_S: float = 1.0
const DRONE_EASE_START_S: float = PrologueInfo.SINKING_S - 1.0
const DRONE_FADE_OUT_START_S: float = PrologueInfo.SINKING_S + 13.0
const DRONE_END_S: float = PrologueInfo.SINKING_S + PrologueInfo.DAY_START_S

## Starting levels, tuned by ear later. The tests assert order and bounds, never these values.
const WAVES_DECK_START: float = 0.8
const WAVES_DECK_END: float = 0.95
## Exterior beds after the cut. Quiet so the thunder crack keeps its headroom below 0 dBFS.
const WAVES_EXTERIOR: float = 0.15
const RAIN_MAX: float = 0.6
const RAIN_EXTERIOR: float = 0.12
const CUT_BED_FADE_S: float = 0.5
const HORN_MAX: float = 0.7
## Was 1.0. At 1.0 the +3 dB thunder alone peaks at -0.25 dBFS (see peak_bound_dbfs).
const THUNDER_MAX: float = 0.75
## Player gain added to the thunder (PrologueAudio._base_db). The file is not edited.
const THUNDER_GAIN_DB: float = 3.0
const DRONE_SHOT_MAX: float = 0.8
const DRONE_TEXT_MAX: float = 0.35

## Duck of the waves and rain only: down 3 dB over 0.1 s from just before the strike, back up
## over 0.5 s ending at DUCK_END_S.
const DUCK_START_S: float = SinkingMath.STRIKE_S - 0.1
const DUCK_DOWN_S: float = 0.1
const DUCK_END_S: float = 9.0
const DUCK_UP_S: float = 0.5
const DUCK_DB: float = -3.0

## Measured on 2026-12-01 on the committed .ogg files (numpy, mono downmix). The Python
## tools/audio/process_prologue_audio.py --check prints the same values. Thunder windows:
## crack 0.9 .. 1.5 s of the file, tail 1.5 .. 2.0 s of the file.
const FILE_PEAK_DBFS: Dictionary = {
	CUE_WAVES: -0.53,
	CUE_RAIN: -4.19,
	CUE_THUNDER: -3.25,
	CUE_HORN: -3.28,
	CUE_GROAN: -3.26,
	CUE_DRONE: -8.11,
}
const THUNDER_TAIL_PEAK_DBFS: float = -12.22
const FILE_RMS_DBFS: Dictionary = {
	CUE_WAVES: -20.23,
	CUE_RAIN: -20.18,
	CUE_THUNDER: -17.25,
	CUE_HORN: -14.98,
	CUE_GROAN: -24.74,
	CUE_DRONE: -20.04,
}
const THUNDER_TAIL_RMS_DBFS: float = -25.54
## File time from which the thunder tail values apply.
const THUNDER_TAIL_IN_FILE_S: float = 1.5


## One Level (0.0 .. 1.0) per cue for the clock t, clamped to 0.0 .. PrologueInfo.TOTAL_S.
static func levels(t: float) -> Dictionary:
	var c: float = clampf(t, 0.0, PrologueInfo.TOTAL_S)
	var fades: float = _fade_in(c) * _outdoor_fade_out(c) * duck_gain(c)
	var cut: float = clampf((c - PrologueInfo.CUT_S) / CUT_BED_FADE_S, 0.0, 1.0)
	var deck_waves: float = lerpf(
		WAVES_DECK_START, WAVES_DECK_END, SinkingMath.smoother(c / PrologueInfo.CUT_S)
	)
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
		CUE_WAVES: lerpf(deck_waves, WAVES_EXTERIOR, cut) * fades,
		CUE_RAIN: lerpf(RAIN_MAX, RAIN_EXTERIOR, cut) * fades,
		CUE_HORN: horn,
		CUE_THUNDER: thunder,
		CUE_GROAN: groan,
		CUE_DRONE: _drone_level(c),
	}


## Multiplier for the waves and rain: 1.0, a 3 dB dip around the strike, 1.0 again.
static func duck_gain(t: float) -> float:
	var low: float = db_to_linear(DUCK_DB)
	var down: float = clampf((t - DUCK_START_S) / DUCK_DOWN_S, 0.0, 1.0)
	var up: float = clampf((t - (DUCK_END_S - DUCK_UP_S)) / DUCK_UP_S, 0.0, 1.0)
	return lerpf(lerpf(1.0, low, down), 1.0, up)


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


## Worst case peak in dBFS at t: every active cue's file peak adds up as if all coincided.
## bus_db is the summed Ambience/SFX and Master volume. SILENT_DB when nothing is active.
static func peak_bound_dbfs(t: float, bus_db: float = 0.0) -> float:
	var c: float = clampf(t, 0.0, PrologueInfo.TOTAL_S)
	var lv: Dictionary = levels(c)
	var total: float = 0.0
	for cue: StringName in lv:
		if not _is_active(cue, c, lv[cue]):
			continue
		var peak: float = FILE_PEAK_DBFS[cue]
		if cue == CUE_THUNDER and c - THUNDER_START_S >= THUNDER_TAIL_IN_FILE_S:
			peak = THUNDER_TAIL_PEAK_DBFS
		total += db_to_linear(peak + _base_db(cue) + to_db(lv[cue]) + bus_db)
	if total <= 0.0:
		return SILENT_DB
	return linear_to_db(total)


## Estimated RMS in dBFS at t: the cue powers add. SILENT_DB when nothing is active.
static func rms_estimate_dbfs(t: float) -> float:
	var c: float = clampf(t, 0.0, PrologueInfo.TOTAL_S)
	var lv: Dictionary = levels(c)
	var power: float = 0.0
	for cue: StringName in lv:
		if not _is_active(cue, c, lv[cue]):
			continue
		var rms: float = FILE_RMS_DBFS[cue]
		if cue == CUE_THUNDER and c - THUNDER_START_S >= THUNDER_TAIL_IN_FILE_S:
			rms = THUNDER_TAIL_RMS_DBFS
		power += db_to_linear(rms + _base_db(cue) + to_db(lv[cue])) ** 2.0
	if power <= 0.0:
		return SILENT_DB
	return linear_to_db(sqrt(power))


static func _base_db(cue: StringName) -> float:
	match cue:
		CUE_GROAN:
			return AudioManager.GROAN_VOLUME_DB
		CUE_THUNDER:
			return THUNDER_GAIN_DB
	return 0.0


static func _is_active(cue: StringName, t: float, level: float) -> bool:
	if level <= 0.0:
		return false
	if cue == CUE_THUNDER:
		return t - THUNDER_START_S < THUNDER_FILE_S
	return true


static func _fade_in(t: float) -> float:
	return clampf(t / FADE_IN_S, 0.0, 1.0)


static func _outdoor_fade_out(t: float) -> float:
	return 1.0 - clampf((t - SinkingMath.UNDERWATER_S) / OUTDOOR_FADE_OUT_S, 0.0, 1.0)


static func _drone_level(t: float) -> float:
	var ease_amount: float = clampf(
		(t - DRONE_EASE_START_S) / (PrologueInfo.SINKING_S - DRONE_EASE_START_S), 0.0, 1.0
	)
	var base: float = lerpf(DRONE_SHOT_MAX, DRONE_TEXT_MAX, ease_amount)
	var fade_in: float = clampf((t - SinkingMath.UNDERWATER_S) / DRONE_FADE_IN_S, 0.0, 1.0)
	var out_span: float = DRONE_END_S - DRONE_FADE_OUT_START_S
	var fade_out: float = 1.0 - clampf((t - DRONE_FADE_OUT_START_S) / out_span, 0.0, 1.0)
	return base * fade_in * fade_out
