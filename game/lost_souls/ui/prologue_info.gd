class_name PrologueInfo
extends RefCounted
## The one place the prologue timeline and strings are written down.
## Prologue, Day1Scene and the tests read it.
## The opening shot lasts SINKING_S (20 s): a deck shot until CUT_S (6 s), a hard cut, then the
## exterior shot. shot_at() says which one is on screen.
## The shot fades to black from FADE_START_S (18.0 s) to FADE_END_S (19.5 s), see fade_alpha().
## From FADE_END_S the shot is hidden (shot_visible_at()) and the screen is black until the text.
## Nothing real is named here (see docs/prologue-references.md).

enum Stage { TITLE, SINKING, TEXT, DONE }
enum Shot { DECK, EXTERIOR }

const TITLE_TEXT: String = "ATLANTIS: LOST SOULS"
const PROMPT_TEXT: String = "Click to begin"
const DAY_TEXT: String = "DAY 1"
const DAY_LINE_TEXT: String = "DAY 1 - 7 DAYS REMAIN"  # optional task 8 only

const TEXT_LINES: Array[String] = [
	"The Atlantis anchored inside the old caldera.",
	"The night she sank, all crew were trapped within.",
	"You wake to find yourself a soul.",
	"Seven days to find out what happened",
	"Before your soul gets trapped in the Atlantis forever...",
]

const SINKING_S: float = 20.0
## Clock time of the hard cut from the deck shot to the exterior shot.
const CUT_S: float = 6.0
## Clock time at which the black overlay starts to rise over the underwater shot.
const FADE_START_S: float = SINKING_S - 2.0
## Clock time at which the overlay is fully black and the shot is hidden.
const FADE_END_S: float = SINKING_S - 0.5
const LINE_SLOT_S: float = 3.0
const LAST_LINE_SLOT_S: float = 4.0
const LINE_FADE_S: float = 0.5
const DAY_FADE_S: float = 1.0
const CARD_GUARD_S: float = 0.4
const DAY_LINE_DURATION_S: float = 4.0  # optional task 8 only
## Text time at which the DAY 1 fade starts: 4 x 3.0 + 4.0 = 16.0
const DAY_START_S: float = 4.0 * LINE_SLOT_S + LAST_LINE_SLOT_S
const TEXT_S: float = DAY_START_S + DAY_FADE_S
const TOTAL_S: float = SINKING_S + TEXT_S


## SINKING, TEXT or DONE for the time since the Title_Click. Negative time counts as 0.0.
static func stage_at(elapsed: float) -> Stage:
	var t: float = maxf(elapsed, 0.0)
	if t < SINKING_S:
		return Stage.SINKING
	if t < TOTAL_S:
		return Stage.TEXT
	return Stage.DONE


## DECK below CUT_S (negative counts as 0.0), EXTERIOR from CUT_S on.
static func shot_at(elapsed: float) -> Shot:
	return Shot.DECK if maxf(elapsed, 0.0) < CUT_S else Shot.EXTERIOR


## 0.0 up to FADE_START_S, linear to 1.0 at FADE_END_S, 1.0 afterwards.
## Negative time counts as 0.0.
static func fade_alpha(elapsed: float) -> float:
	return clampf((maxf(elapsed, 0.0) - FADE_START_S) / (FADE_END_S - FADE_START_S), 0.0, 1.0)


## True below FADE_END_S: the shot is drawn only while it is not fully black.
static func shot_visible_at(elapsed: float) -> bool:
	return maxf(elapsed, 0.0) < FADE_END_S


## Seconds into the text stage, clamped to 0.0 .. TEXT_S.
static func text_time(elapsed: float) -> float:
	return clampf(elapsed - SINKING_S, 0.0, TEXT_S)


## Alpha of one line, 0.0 .. 1.0, for the text time t.
## In over LINE_FADE_S, hold, out over LINE_FADE_S.
## Line i owns the slot that starts at i * LINE_SLOT_S; it is 0.0 outside that slot.
static func line_alpha(index: int, t: float) -> float:
	var slot: float = LAST_LINE_SLOT_S if index == TEXT_LINES.size() - 1 else LINE_SLOT_S
	var local: float = t - float(index) * LINE_SLOT_S
	if local <= 0.0 or local >= slot:
		return 0.0
	return clampf(minf(local, slot - local) / LINE_FADE_S, 0.0, 1.0)


## The strongest alpha among the five lines.
static func lines_alpha(t: float) -> float:
	var best: float = 0.0
	for i: int in range(TEXT_LINES.size()):
		best = maxf(best, line_alpha(i, t))
	return best


## The "DAY 1" label: up to 1.0 at the middle of the fade, back to 0.0 at the end.
static func day_alpha(t: float) -> float:
	var u: float = clampf((t - DAY_START_S) / DAY_FADE_S, 0.0, 1.0)
	return 1.0 - absf(2.0 * u - 1.0)


## The black background: 1.0 until the DAY 1 fade, then clear, so the corridor shows.
static func black_alpha(t: float) -> float:
	return 1.0 - clampf((t - DAY_START_S) / DAY_FADE_S, 0.0, 1.0)
