# Feature: prologue -- shared helpers for the prologue flow suites (Task 5.3).
# Not a test_ file, so gdUnit4 does not collect it. The scene's own _process is off (_spawn_manual).
extends "res://tests/stalker_smoke_base.gd"

const HINT_NODE: String = "HintLine"
const SCENE_SCRIPT_PATH: String = "res://lost_souls/level/day1_scene.gd"
const TOGGLE_ACTION: String = "ps1_toggle_panel"
const QUIRK_ACTION_NAMES: Array[String] = [
	"ps1_toggle_snap",
	"ps1_toggle_affine",
	"ps1_toggle_fog",
	"ps1_toggle_post",
	"ps1_toggle_quant",
	"ps1_toggle_dither",
]
const STEP_S: float = 0.25
const GUARD_STEP_S: float = 0.1
const GROAN_SLOT: StringName = &"hull_groan"


func before_test() -> void:
	super.before_test()
	_reset_flags()


func after_test() -> void:
	super.after_test()
	_reset_flags()
	Input.action_release(TOGGLE_ACTION)
	for action: String in QUIRK_ACTION_NAMES:
		Input.action_release(action)


func _reset_flags() -> void:
	var script: GDScript = load(SCENE_SCRIPT_PATH) as GDScript
	script.call("reset_prologue_seen")
	script.call("reset_controls_seen")


# ==================================================================================================
# Helpers
# ==================================================================================================


func _prologue_of(scene: Control) -> Prologue:
	return scene.get("_prologue") as Prologue


func _card_of(scene: Control) -> Day1ControlsCard:
	return scene.get("_controls_card") as Day1ControlsCard


func _hint_label(scene: Control) -> Label:
	return _hud_of(scene).get_node(HINT_NODE) as Label


func _captured(scene: Control) -> bool:
	return scene.call("is_mouse_capture_requested") as bool


func _click(button: MouseButton = MOUSE_BUTTON_LEFT, pressed: bool = true) -> InputEventMouseButton:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	return event


func _cancel_event() -> InputEventAction:
	var event: InputEventAction = InputEventAction.new()
	event.action = "ui_cancel"
	event.pressed = true
	return event


func _send(scene: Control, event: InputEvent) -> void:
	scene.call("_input", event)


func _advance(scene: Control, seconds: float, step: float = STEP_S) -> void:
	var prologue: Prologue = _prologue_of(scene)
	var steps: int = roundi(seconds / step)
	for i: int in range(steps):
		prologue.advance(step)


func _begin(scene: Control) -> void:
	_send(scene, _click())


## Click the title, then run to the elapsed time (seconds since the click).
func _begin_and_run_to(scene: Control, elapsed_s: float) -> void:
	_begin(scene)
	_advance(scene, elapsed_s)


func _pass_guard(scene: Control) -> void:
	for i: int in range(5):  # 0.5 s: 4 x 0.1 leaves a float residue above 0.4 s
		scene.call("_process", GUARD_STEP_S)


func _record_stages(scene: Control) -> Array[int]:
	var stages: Array[int] = []
	_prologue_of(scene).stage_changed.connect(func(stage: int) -> void: stages.append(stage))
	return stages


func _count_finished(scene: Control) -> Array[int]:
	var counter: Array[int] = [0]
	_prologue_of(scene).finished.connect(func(_skipped: bool) -> void: counter[0] += 1)
	return counter


## Free the scene, forget the seen flags, and spawn a new scene that shows the prologue again.
func _respawn_fresh(old_scene: Control, with_card: bool) -> Control:
	old_scene.queue_free()
	await get_tree().process_frame
	_reset_flags()
	return await _spawn_manual(with_card, true)


func _assert_skipped_to_card(scene: Control) -> void:
	assert_bool(_prologue_of(scene).is_open()).is_false()
	assert_bool(_card_of(scene).is_open()).is_true()
