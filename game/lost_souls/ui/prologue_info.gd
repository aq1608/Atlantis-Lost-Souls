class_name PrologueInfo
extends RefCounted
## The one place the prologue timeline and strings are written down.
## Prologue, Day1Scene and the tests read it.
## Nothing real is named here (see docs/prologue-references.md).

enum Stage { TITLE, SINKING, TEXT, DONE }

const TITLE_TEXT: String = "ATLANTIS: LOST SOULS"
const PROMPT_TEXT: String = "Click to begin"
const DAY_TEXT: String = "DAY 1"
const DAY_LINE_TEXT: String = "DAY 1 - 7 DAYS REMAIN"  # optional task 8 only

const TEXT_LINES: Array[String] = [
	"The Atlantis anchored inside the old caldera.",
	"The night she overturned, all crew were trapped within.",
	"You wake to find yourself a soul.",
	"Seven days to find out what happened",
	"Before your soul gets trapped in the Atlantis forever...",
]

const SINKING_S: float = 12.0
const LINE_INTERVAL_S: float = 2.0
const LINE_FADE_IN_S: float = 0.5
const LAST_LINE_HOLD_S: float = 3.0
const LINES_FADE_OUT_S: float = 0.5
const DAY_FADE_S: float = 1.0
const CARD_GUARD_S: float = 0.4
const DAY_LINE_DURATION_S: float = 4.0  # optional task 8 only
## 4 x 2.0 + 3.0 + 1.0 = 12.0
const TEXT_S: float = 4.0 * LINE_INTERVAL_S + LAST_LINE_HOLD_S + DAY_FADE_S
## Text time at which the last line starts, and at which the DAY 1 fade starts.
const LAST_LINE_START_S: float = 4.0 * LINE_INTERVAL_S
const DAY_START_S: float = LAST_LINE_START_S + LAST_LINE_HOLD_S
const TOTAL_S: float = SINKING_S + TEXT_S


## SINKING, TEXT or DONE for the time since the Title_Click. Negative time counts as 0.0.
static func stage_at(elapsed: float) -> Stage:
	var t: float = maxf(elapsed, 0.0)
	if t < SINKING_S:
		return Stage.SINKING
	if t < TOTAL_S:
		return Stage.TEXT
	return Stage.DONE


## Seconds into the text stage, clamped to 0.0 .. TEXT_S.
static func text_time(elapsed: float) -> float:
	return clampf(elapsed - SINKING_S, 0.0, TEXT_S)


## Fade-in of one line, 0.0 .. 1.0, for the text time t. Line i starts at i * LINE_INTERVAL_S.
static func line_alpha(index: int, t: float) -> float:
	var start: float = float(index) * LINE_INTERVAL_S
	return clampf((t - start) / LINE_FADE_IN_S, 0.0, 1.0)


## Fade-out of the whole block of lines when the DAY 1 fade begins.
static func lines_alpha(t: float) -> float:
	return 1.0 - clampf((t - DAY_START_S) / LINES_FADE_OUT_S, 0.0, 1.0)


## The "DAY 1" label: up to 1.0 at the middle of the fade, back to 0.0 at the end.
static func day_alpha(t: float) -> float:
	var u: float = clampf((t - DAY_START_S) / DAY_FADE_S, 0.0, 1.0)
	return 1.0 - absf(2.0 * u - 1.0)


## The black background: 1.0 until the DAY 1 fade, then clear, so the corridor shows.
static func black_alpha(t: float) -> float:
	return 1.0 - clampf((t - DAY_START_S) / DAY_FADE_S, 0.0, 1.0)
