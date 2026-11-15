extends Node
## Thin Day-1 progress singleton. Holds the mutable fields and delegates every rule to
## GameStateLogic, so the autoload node stays trivial and the rules stay headless-testable.
## Registered as the GameState autoload. No class_name: it would clash with that name.

## Fired whenever clue_found changes, so the HUD/level can react without polling (signals rule).
signal clue_found_changed(found: bool)

var clue_found: bool = false
var current_day: int = 1


func _ready() -> void:
	# Start at Day-1 defaults even before a level calls reset(), so a fresh run is known-state.
	reset()


## Restore the Day-1 default progress state from the pure default_state(), so each run and each
## isolated test begins from a known state regardless of autoload state carried over (Req 5.4, 5.5).
func reset() -> void:
	var s: Dictionary = GameStateLogic.default_state()
	clue_found = s["clue_found"]
	current_day = s["current_day"]
	clue_found_changed.emit(clue_found)


## Record the clue via the pure transition and store its result, rather than flipping the boolean
## inline, so the state change is delegated to GameStateLogic and stays testable (Req 5.2, 5.3).
func mark_clue_found() -> void:
	var next: Dictionary = GameStateLogic.mark_clue_found(_state())
	clue_found = next["clue_found"]
	clue_found_changed.emit(clue_found)


## Snapshot the mutable fields as a plain progress dict for the pure logic.
func _state() -> Dictionary:
	return {"clue_found": clue_found, "current_day": current_day}
