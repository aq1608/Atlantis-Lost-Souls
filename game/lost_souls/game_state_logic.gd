class_name GameStateLogic
extends RefCounted
## Pure Day-1 progress + ending-gate rules.
## No scene, physics, Input, autoload, or clock state — identical inputs give identical outputs,
## so gdUnit4 can test it headless. Mirrors the player_math.gd / flashlight_math.gd pattern.


## Decides which exit nudge text to show: the "Close the door." nudge only when the clue is found
## AND the player is inside the exit zone. The ending itself is triggered by the exit door.
## Exhaustive truth table: true only for (true, true); false for every other combination.
static func can_end(clue_found: bool, in_exit_zone: bool) -> bool:
	return clue_found and in_exit_zone


## Pure progress transition: returns a NEW state dict with clue_found = true, never mutating input.
## Deep-duplicates first, so the caller's input dict is unchanged — a value-in / value-out mapping.
static func mark_clue_found(state: Dictionary) -> Dictionary:
	var next: Dictionary = state.duplicate(true)
	next["clue_found"] = true
	return next


## Day-1 default progress state. Used by GameState.reset() and by tests as a known starting point.
static func default_state() -> Dictionary:
	return {"clue_found": false, "current_day": 1}
