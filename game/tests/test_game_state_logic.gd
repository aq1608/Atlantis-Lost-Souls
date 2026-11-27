# Feature: sunken-ship-day-1 — GameStateLogic truth table, purity, and determinism suite.
extends GdUnitTestSuite


# Feature: sunken-ship-day-1, Property 1: can_end exhaustive four-case truth table.
## Example test (NOT fuzzed): the ending gate is true only when the clue is found AND the player
## is in the exit zone. Asserting all four boolean combinations explicitly is stronger than
## fuzzing two booleans — it proves every row of the truth table.
func test_can_end_truth_table() -> void:
	assert_bool(GameStateLogic.can_end(false, false)).is_false()
	assert_bool(GameStateLogic.can_end(false, true)).is_false()
	assert_bool(GameStateLogic.can_end(true, false)).is_false()
	assert_bool(GameStateLogic.can_end(true, true)).is_true()


# Feature: sunken-ship-day-1, Property 2: mark_clue_found is a pure, non-mutating transition.
## Start from default_state(); mark_clue_found returns a NEW dict with clue_found == true and
## current_day unchanged, while the INPUT dict is left untouched (its clue_found is still false) —
## proving the deep-duplicate / no-mutation contract. Re-marking an already-found state stays true
## (idempotent).
func test_mark_clue_found_purity_and_idempotence() -> void:
	var state: Dictionary = GameStateLogic.default_state()
	var result: Dictionary = GameStateLogic.mark_clue_found(state)
	assert_bool(result["clue_found"]).is_true()
	assert_int(result["current_day"]).is_equal(1)
	assert_bool(state["clue_found"]).is_false()
	var again: Dictionary = GameStateLogic.mark_clue_found(result)
	assert_bool(again["clue_found"]).is_true()
	assert_int(again["current_day"]).is_equal(1)


# Feature: sunken-ship-day-1, default_state returns the Day-1 defaults as independent dicts.
## Asserts default_state() is {clue_found: false, current_day: 1}, and that two calls return
## equal-but-independent dicts — mutating one must not affect the other (determinism + no shared
## reference).
func test_default_state_defaults_and_independence() -> void:
	var state: Dictionary = GameStateLogic.default_state()
	assert_bool(state["clue_found"]).is_false()
	assert_int(state["current_day"]).is_equal(1)
	var first: Dictionary = GameStateLogic.default_state()
	var second: Dictionary = GameStateLogic.default_state()
	first["clue_found"] = true
	assert_bool(first["clue_found"]).is_true()
	assert_bool(second["clue_found"]).is_false()
