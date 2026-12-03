# Feature: prologue -- property tests for the process_mode restore and the
# stage sequence (Task 6.1).
# One Day 1 scene is spawned with the prologue on and the card on; the scene's own _process is off
# (_spawn_manual), so every step is driven directly. No reload_current_scene() anywhere.
extends "res://tests/prologue_flow_base.gd"

## Fixed fuzzer seed so every property run is reproducible and replayable.
const FUZZER_SEED: int = 42
## Minimum fuzzer iterations per property test.
const FUZZER_ITERATIONS: int = 500
const MAX_EVENTS: int = 40
const MAX_DELTA_S: float = 3.0
## Event mix: below ADVANCE_CHANCE an advance step, below CLICK_CHANCE a click, else Esc.
const ADVANCE_CHANCE: float = 0.85
const CLICK_CHANCE: float = 0.95
const TAIL_SKIP_CHANCE: float = 0.5
const TAIL_ADVANCE_S: float = PrologueInfo.TOTAL_S + 1.0

var _stages: Array[int] = []
var _finished_flags: Array[bool] = []
var _card_opens: Array[int] = []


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


func _on_stage_changed(stage: int) -> void:
	_stages.append(stage)


func _on_finished(skipped: bool) -> void:
	_finished_flags.append(skipped)


func _on_card_opened(prologue: Prologue) -> void:
	# The scene opens the card from its own finished handler; the stage must already be DONE.
	var done: bool = prologue.stage() == PrologueInfo.Stage.DONE and not prologue.is_open()
	_card_opens.append(int(done))


# Feature: prologue, Property 1: Opening then finishing the prologue
# restores process_mode exactly
# Validates: Requirements 10.1, 10.2
# One scene, FUZZER_ITERATIONS fuzzed cases: the seeded loop runs inside the test body.
func test_prologue_open_finish_restores_process_mode_exactly() -> void:
	var scene: Control = await _spawn_manual(false, true)
	var prologue: Prologue = _prologue_of(scene)
	var player: Node = scene.get("_player") as Node
	var stalker: Node = scene.get("_stalker") as Node
	assert_object(prologue).is_not_null()
	assert_object(player).is_not_null()
	assert_object(stalker).is_not_null()
	prologue.skip()  # the scene opened it at the start; begin each cycle from closed
	var disabled_player_cycles: int = 0
	var disabled_stalker_cycles: int = 0
	seed(FUZZER_SEED)
	var fuzzer: Fuzzer = FloatFuzzer.new(0.0, 1.0)
	for iteration: int in range(FUZZER_ITERATIONS):
		var player_mode: Node.ProcessMode = _random_mode(fuzzer)
		var stalker_mode: Node.ProcessMode = _random_mode(fuzzer)
		player.process_mode = player_mode
		stalker.process_mode = stalker_mode
		disabled_player_cycles += int(player_mode == Node.PROCESS_MODE_DISABLED)
		disabled_stalker_cycles += int(stalker_mode == Node.PROCESS_MODE_DISABLED)
		prologue.open()
		assert_bool(prologue.is_open()).is_true()
		assert_int(player.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
		assert_int(stalker.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
		prologue.skip()
		assert_bool(prologue.is_open()).is_false()
		assert_int(player.process_mode).is_equal(player_mode)
		assert_int(stalker.process_mode).is_equal(stalker_mode)
	# A prior DISABLED value must have been exercised for both nodes.
	assert_int(disabled_player_cycles).is_greater(0)
	assert_int(disabled_stalker_cycles).is_greater(0)


## One random advance step, click or Esc, sent the way the real game sends them.
func _random_event(scene: Control, fuzzer: Fuzzer) -> void:
	var pick: float = fuzzer.next_value() as float
	if pick < ADVANCE_CHANCE:
		_prologue_of(scene).advance((fuzzer.next_value() as float) * MAX_DELTA_S)
	elif pick < CLICK_CHANCE:
		_send(scene, _click())
	else:
		_send(scene, _cancel_event())


## Close last cycle's card, forget the seen flags and open the prologue again at the title.
func _prepare_iteration(scene: Control) -> void:
	var card: Day1ControlsCard = _card_of(scene)
	if card.is_open():
		card.close()
	_reset_flags()
	_prologue_of(scene).open()
	_stages.clear()
	_finished_flags.clear()
	_card_opens.clear()


## Checks after every event: stage never goes back, the title keeps elapsed at 0.0, and the card is
## open exactly when finished has been emitted (so only after DONE). Returns the new stage.
func _check_step(scene: Control, previous: int) -> int:
	var prologue: Prologue = _prologue_of(scene)
	var now: int = prologue.stage()
	assert_bool(now >= previous).is_true()
	if now == PrologueInfo.Stage.TITLE:
		assert_float(prologue.elapsed()).is_equal(0.0)
	assert_bool(_finished_flags.size() <= 1).is_true()
	assert_bool(_card_of(scene).is_open()).is_equal(_finished_flags.size() == 1)
	if _card_of(scene).is_open():
		assert_int(now).is_equal(PrologueInfo.Stage.DONE)
		assert_bool(prologue.is_open()).is_false()
	return now


## Up to MAX_EVENTS random events; stops as soon as the prologue is finished.
func _run_events(scene: Control, fuzzer: Fuzzer) -> void:
	var prologue: Prologue = _prologue_of(scene)
	var count: int = 1 + _index_from(fuzzer.next_value() as float, MAX_EVENTS)
	var stage: int = prologue.stage()
	for i: int in range(count):
		if not prologue.is_open():
			break
		_random_event(scene, fuzzer)
		stage = _check_step(scene, stage)


## If the events left it open, end it: by a skip or by running the timeline to its natural end.
func _finish_iteration(scene: Control, fuzzer: Fuzzer) -> void:
	var prologue: Prologue = _prologue_of(scene)
	if not prologue.is_open():
		return
	if (fuzzer.next_value() as float) < TAIL_SKIP_CHANCE:
		prologue.skip()
	else:
		if prologue.stage() == PrologueInfo.Stage.TITLE:
			_begin(scene)
		prologue.advance(TAIL_ADVANCE_S)


## Stages strictly increase through legal steps only and end at DONE; finished fired once.
func _assert_legal_sequence() -> void:
	assert_array(_stages).is_not_empty()
	var previous: int = PrologueInfo.Stage.TITLE
	for stage: int in _stages:
		assert_bool(stage > previous).is_true()
		if stage == PrologueInfo.Stage.TEXT:
			assert_int(previous).is_equal(PrologueInfo.Stage.SINKING)
		previous = stage
	assert_int(previous).is_equal(PrologueInfo.Stage.DONE)
	assert_int(_finished_flags.size()).is_equal(1)
	assert_array(_card_opens).is_equal([1])  # opened once, and only when the stage was DONE


## After DONE nothing changes: no new stage, no second finished, no second card.
func _assert_inert_after_done(scene: Control) -> void:
	var prologue: Prologue = _prologue_of(scene)
	var stage_count: int = _stages.size()
	prologue.advance(1.0)
	prologue.skip()
	assert_int(_stages.size()).is_equal(stage_count)
	assert_int(_finished_flags.size()).is_equal(1)
	assert_int(prologue.stage()).is_equal(PrologueInfo.Stage.DONE)
	assert_bool(prologue.is_open()).is_false()


# Feature: prologue, Property 2: The stage machine enters each stage once,
# in order, and finishes exactly once
# Validates: Requirements 1.4, 2.3, 8.4, 8.5, 8.8
# Any mix of advance steps, clicks and Esc: only TITLE->SINKING->TEXT->DONE (skips jump forward),
# never backwards, finished once, and the controls card opens only after DONE.
func test_stage_sequence_and_single_finish_for_any_deltas_and_skip() -> void:
	var scene: Control = await _spawn_manual(true, true)
	var prologue: Prologue = _prologue_of(scene)
	prologue.stage_changed.connect(_on_stage_changed)
	prologue.finished.connect(_on_finished)
	_card_of(scene).card_opened.connect(_on_card_opened.bind(prologue))
	var natural: int = 0
	var skipped: int = 0
	seed(FUZZER_SEED)
	var fuzzer: Fuzzer = FloatFuzzer.new(0.0, 1.0)
	for iteration: int in range(FUZZER_ITERATIONS):
		_prepare_iteration(scene)
		_run_events(scene, fuzzer)
		_finish_iteration(scene, fuzzer)
		_assert_legal_sequence()
		_assert_inert_after_done(scene)
		natural += int(not _finished_flags[0])
		skipped += int(_finished_flags[0])
		await get_tree().process_frame  # lets the freed shot viewports go
	# Both ways of finishing must have been exercised.
	assert_int(natural).is_greater(0)
	assert_int(skipped).is_greater(0)
