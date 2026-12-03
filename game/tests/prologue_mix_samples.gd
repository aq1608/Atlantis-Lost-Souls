class_name PrologueMixSamples
extends RefCounted
## The linear player gain of every prologue cue on the prologue clock, as the game sets it:
## db_to_linear(PrologueSound.base_db(cue)) * PrologueSound.levels(t)[cue].
## tools/audio/mix_prologue.py reads the JSON written from build(); test_prologue_mix.gd compares
## the committed fixture with build() so the measured mix cannot go stale.

const FIXTURE_PATH: String = "res://tests/fixtures/prologue_mix_levels.json"
const STEP_S: float = 0.02
const DECIMALS: float = 0.000001
const CUES: Array[StringName] = [
	PrologueSound.CUE_WAVES,
	PrologueSound.CUE_RAIN,
	PrologueSound.CUE_SURF,
	PrologueSound.CUE_DRONE,
	PrologueSound.CUE_HORN,
	PrologueSound.CUE_THUNDER,
	PrologueSound.CUE_GROAN,
]


static func sample_count() -> int:
	return int(round(PrologueInfo.TOTAL_S / STEP_S)) + 1


## One gain per sample t = i * STEP_S, rounded to 6 decimals.
static func gains(cue: StringName) -> Array[float]:
	var scale: float = db_to_linear(PrologueSound.base_db(cue))
	var out: Array[float] = []
	for i: int in range(sample_count()):
		var level: float = float(PrologueSound.levels(float(i) * STEP_S)[cue])
		out.append(snappedf(scale * level, DECIMALS))
	return out


static func build() -> Dictionary:
	var cues: Dictionary = {}
	for cue: StringName in CUES:
		cues[String(cue)] = gains(cue)
	var starts: Dictionary = {}
	for cue: StringName in PrologueSound.ONE_SHOT_CUES:
		starts[String(cue)] = PrologueSound.one_shot_start(cue)
	return {
		"step_s": STEP_S,
		"total_s": PrologueInfo.TOTAL_S,
		"starts": starts,
		"cues": cues,
	}
