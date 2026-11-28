# Feature: quirk-toggle-menu -- Day 1 scene tests for the Hint_Line (Task 5.4).
# The scene's own _process is off (_spawn_manual), so the hint timer is driven through advance_hint.
extends "res://tests/stalker_smoke_base.gd"

const HINT_NODE: String = "HintLine"


func _hint_label(scene: Control) -> Label:
	return _hud_of(scene).get_node(HINT_NODE) as Label


func test_hint_visible_after_scene_ready() -> void:
	var scene: Control = await _spawn_manual()
	var label: Label = _hint_label(scene)
	assert_bool(label.visible).is_true()
	assert_str(label.text).is_equal(Day1Hud.HINT_TEXT)
	assert_str(label.text).is_equal("Tab: PS1 settings")


func test_hint_stays_until_duration_then_hides() -> void:
	var scene: Control = await _spawn_manual()
	var hud: Day1Hud = _hud_of(scene)
	var label: Label = _hint_label(scene)
	# 0.25 s steps are exactly representable, so the sum reaches 5.0 without rounding drift.
	var steps: int = roundi(Day1Hud.HINT_DURATION_S / STEP_EXACT_S)
	for i: int in range(steps - 1):
		hud.advance_hint(STEP_EXACT_S)
	assert_bool(label.visible).is_true()
	hud.advance_hint(STEP_EXACT_S)
	assert_bool(label.visible).is_false()


func test_hint_hides_after_one_large_delta() -> void:
	var scene: Control = await _spawn_manual()
	_hud_of(scene).advance_hint(Day1Hud.HINT_DURATION_S + 1.0)
	assert_bool(_hint_label(scene).visible).is_false()


func test_hint_stays_hidden_after_expiry() -> void:
	var scene: Control = await _spawn_manual()
	var hud: Day1Hud = _hud_of(scene)
	hud.advance_hint(Day1Hud.HINT_DURATION_S)
	hud.advance_hint(1.0)
	assert_bool(_hint_label(scene).visible).is_false()


func test_opening_panel_hides_hint_immediately() -> void:
	var scene: Control = await _spawn_manual()
	assert_bool(_hint_label(scene).visible).is_true()
	scene.call("_toggle_quirk_panel")
	var panel: Variant = scene.get("_quirk_panel")
	assert_bool((panel as Day1QuirkPanel).is_open()).is_true()
	assert_bool(_hint_label(scene).visible).is_false()


func test_hint_does_not_return_after_panel_closes() -> void:
	var scene: Control = await _spawn_manual()
	scene.call("_toggle_quirk_panel")
	scene.call("_toggle_quirk_panel")
	_hud_of(scene).advance_hint(1.0)
	assert_bool(_hint_label(scene).visible).is_false()
