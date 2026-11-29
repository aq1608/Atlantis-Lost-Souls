# Feature: controls-help -- property test for the Controls_Card process_mode restore (Task 3.4).
# One Day 1 scene is spawned with the card on and driven directly; the scene's own _process is off
# (_spawn_manual). No reload_current_scene() anywhere.
extends "res://tests/stalker_smoke_base.gd"

## Fixed fuzzer seed so every property run is reproducible and replayable.
const FUZZER_SEED: int = 42
## Minimum fuzzer iterations per property test.
const FUZZER_ITERATIONS: int = 500

## Cycles whose prior process_mode was DISABLED (proves Req 3.5 is exercised).
var _disabled_player_cycles: int = 0
var _disabled_stalker_cycles: int = 0


func before_test() -> void:
	super.before_test()
	_reset_seen()


func after_test() -> void:
	super.after_test()
	_reset_seen()


func _reset_seen() -> void:
	(load("res://lost_souls/level/day1_scene.gd") as GDScript).call("reset_controls_seen")


func _click() -> InputEventMouseButton:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	return event


func _index_from(value: float, count: int) -> int:
	return clampi(int(value * float(count)), 0, count - 1)


func _random_mode(fuzzer: Fuzzer) -> Node.ProcessMode:
	var modes: Array[Node.ProcessMode] = [
		Node.PROCESS_MODE_INHERIT,
		Node.PROCESS_MODE_PAUSABLE,
		Node.PROCESS_MODE_ALWAYS,
		Node.PROCESS_MODE_WHEN_PAUSED,
		Node.PROCESS_MODE_DISABLED,
	]
	return modes[_index_from(fuzzer.next_value() as float, modes.size())]


# gdlint: disable=max-line-length
# Feature: controls-help, Property 1: Opening then closing the card restores process_mode exactly
# gdlint: enable=max-line-length
# Validates: Requirements 3.1, 3.2, 3.3, 3.4, 3.5
# One scene, FUZZER_ITERATIONS fuzzed cases: awaiting a scene spawn per fuzzer iteration is not
# supported by the gdUnit4 fuzzed stage, so the seeded loop runs inside the test body.
func test_card_open_close_restores_process_mode_exactly() -> void:
	var scene: Control = await _spawn_manual(true)
	var card: Day1ControlsCard = scene.get("_controls_card") as Day1ControlsCard
	var player: Node = scene.get("_player") as Node
	var stalker: Node = scene.get("_stalker") as Node
	assert_object(card).is_not_null()
	assert_object(player).is_not_null()
	assert_object(stalker).is_not_null()
	# The card starts open; dismiss it so each iteration opens it from closed.
	scene.call("_input", _click())
	assert_bool(card.is_open()).is_false()
	_disabled_player_cycles = 0
	_disabled_stalker_cycles = 0
	seed(FUZZER_SEED)
	var fuzzer: Fuzzer = FloatFuzzer.new(0.0, 1.0)
	for iteration: int in range(FUZZER_ITERATIONS):
		var player_mode: Node.ProcessMode = _random_mode(fuzzer)
		var stalker_mode: Node.ProcessMode = _random_mode(fuzzer)
		player.process_mode = player_mode
		stalker.process_mode = stalker_mode
		if player_mode == Node.PROCESS_MODE_DISABLED:
			_disabled_player_cycles += 1
		if stalker_mode == Node.PROCESS_MODE_DISABLED:
			_disabled_stalker_cycles += 1
		card.open()
		assert_bool(card.is_open()).is_true()
		assert_int(player.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
		assert_int(stalker.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
		scene.call("_input", _click())
		assert_bool(card.is_open()).is_false()
		assert_int(player.process_mode).is_equal(player_mode)
		assert_int(stalker.process_mode).is_equal(stalker_mode)
	# Req 3.5 guard: the already-DISABLED prior value must have been exercised for both nodes.
	assert_int(_disabled_player_cycles).is_greater(0)
	assert_int(_disabled_stalker_cycles).is_greater(0)
