# Feature: flashlight — scene-driven headless smoke test for the Flashlight node (Task 8.1).
# Instances player.tscn under the test SceneTree so the Flashlight node's _ready/_process run,
# and drives the toggle through the REAL Input Map action (flashlight_toggle) rather than calling
# the node's private _try_toggle(). Verifies: starts OFF at full battery (Req 1.5); a real
# press+frame+release turns the SpotLight3D visible and emits toggled(true) (Req 1.1, 1.2, 1.4);
# a battery drained to 0 while ON auto-offs and emits toggled(false) (Req 3.3); and a press at
# empty battery leaves the state OFF, with no toggled(true) (Req 3.4). The node keeps _on/_battery
# private, so state is asserted through observable effects (the SpotLight3D visibility and the
# toggled signal) and the battery is forced empty by lowering the exported battery_full_seconds
# before toggling on, then awaiting a frame so _process drains it to 0 — no non-existent setter.
extends GdUnitTestSuite

## res:// path to the Player scene the smoke test instances (carries the Flashlight nodes).
const PLAYER_PATH := "res://lost_souls/player/player.tscn"

## The Input Map action the Flashlight polls (Req 1.1); driven via Input.action_press/release.
const TOGGLE_ACTION := "flashlight_toggle"

## Captured toggled(is_on) emissions, in order, so each test can assert exactly which transitions
## the node emitted. Reset in before_test(); filled by _on_toggled connected before each toggle.
var _toggles: Array[bool] = []


## Records each toggled(is_on) emission so tests read the real signal history deterministically.
func _on_toggled(is_on: bool) -> void:
	_toggles.append(is_on)


## Clear the capture and release the toggle action before every test, so no state or held action
## leaks between tests (the action is a global Input singleton flag).
func before_test() -> void:
	_toggles.clear()
	Input.action_release(TOGGLE_ACTION)


## Release the toggle action after every test so a half-pressed action never leaks into the next
## test or suite. Instanced scenes are handed to gdUnit4 via auto_free(), so no node is orphaned.
func after_test() -> void:
	Input.action_release(TOGGLE_ACTION)


## Instance player.tscn, add it to the test tree so _ready/_process run, let one frame settle, and
## return [player, flashlight, light] fully resolved. auto_free hands ownership to gdUnit4.
func _spawn_player() -> Array:
	var packed := load(PLAYER_PATH) as PackedScene
	assert_object(packed).is_not_null()
	var player: Node = auto_free(packed.instantiate())
	add_child(player)  # runs _ready() on the Flashlight: init OFF at full battery
	await get_tree().process_frame
	var flashlight := player.get_node("PitchPivot/Flashlight") as Flashlight
	var light := player.get_node("PitchPivot/Flashlight_Light") as SpotLight3D
	assert_object(flashlight).is_not_null()
	assert_object(light).is_not_null()
	return [player, flashlight, light]


## Drive one real toggle input edge: press the action, await a frame so _process sees
## is_action_just_pressed, then release it. Mirrors the design's Input.action_press/release path.
func _pulse_toggle() -> void:
	Input.action_press(TOGGLE_ACTION)
	await get_tree().process_frame
	Input.action_release(TOGGLE_ACTION)


# Feature: flashlight, Req 1.5: starts OFF at full battery.
## After _ready, the SpotLight3D must be hidden (OFF) and no toggled signal emitted yet. Full
## battery is observed indirectly: the flashlight can be turned ON (proven by the toggle test),
## which _try_toggle only permits when _battery > 0.0 — i.e. it started charged.
func test_starts_off_hidden() -> void:
	var parts := await _spawn_player()
	var light: SpotLight3D = parts[2]
	assert_bool(light.visible).is_false()  # OFF: no beam at startup (Req 1.5)
	assert_int(_toggles.size()).is_equal(0)  # nothing toggled yet


# Feature: flashlight, Req 1.1/1.2/1.4: toggle ON through the real Input Map action.
## Connect the capture, pulse the flashlight_toggle action once, and let the toggle-frame settle.
## The SpotLight3D must become visible and the node must have emitted exactly toggled(true).
func test_toggle_on_via_input_shows_light_and_emits() -> void:
	var parts := await _spawn_player()
	var flashlight: Flashlight = parts[1]
	var light: SpotLight3D = parts[2]
	flashlight.toggled.connect(_on_toggled)

	await _pulse_toggle()
	await get_tree().process_frame  # _apply_to_light runs after the toggle, pushing visible=true

	assert_bool(light.visible).is_true()  # beam on (Req 1.2)
	assert_bool(_toggles.has(true)).is_true()  # toggled(true) emitted (Req 1.4)
	assert_bool(_toggles.has(false)).is_false()  # no spurious off while charged


# Feature: flashlight, Req 3.3: auto-off at empty while ON.
## Set battery_full_seconds very low BEFORE toggling on (the only exposed way to empty the battery
## without a private setter), toggle ON, then advance frames so _process drains _battery to 0 and
## auto-offs. The light must hide again and toggled(false) must be emitted.
func test_auto_off_when_battery_empties() -> void:
	var parts := await _spawn_player()
	var flashlight: Flashlight = parts[1]
	var light: SpotLight3D = parts[2]
	# A tiny full-charge drains to 0 within one frame at DRAIN_RATE = 1.0; _ready already set
	# _battery to the default full, so re-run _ready to re-seed _battery from the low value.
	flashlight.battery_full_seconds = 0.001
	flashlight._ready()  # re-seed _battery = 0.001 and re-hide the light (still OFF here)
	flashlight.toggled.connect(_on_toggled)

	await _pulse_toggle()  # toggle ON (battery 0.001 > 0.0, so it turns on)
	# Advance frames so _process drains the tiny battery to 0.0 and auto-offs (Req 3.3).
	await get_tree().process_frame
	await get_tree().process_frame

	assert_bool(light.visible).is_false()  # auto-offed: beam hidden at empty (Req 3.3)
	assert_bool(_toggles.has(true)).is_true()  # it did turn on first
	assert_bool(_toggles.has(false)).is_true()  # then auto-offed (Req 3.3)


# Feature: flashlight, Req 3.4: an empty flashlight cannot be relit.
## Drain to empty (as above), then connect a FRESH capture and pulse the toggle again. The state
## must stay OFF: the light stays hidden and no toggled(true) is emitted, proving the empty-battery
## gate in _try_toggle (turn ON only if _battery > 0.0).
func test_empty_battery_cannot_relight() -> void:
	var parts := await _spawn_player()
	var flashlight: Flashlight = parts[1]
	var light: SpotLight3D = parts[2]
	flashlight.battery_full_seconds = 0.001
	flashlight._ready()
	await _pulse_toggle()  # ON then auto-off at empty (not captured yet)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_bool(light.visible).is_false()  # confirm it is empty and OFF before the relight attempt

	# Now watch for any emission and try to relight on an empty battery.
	flashlight.toggled.connect(_on_toggled)
	await _pulse_toggle()
	await get_tree().process_frame

	assert_bool(light.visible).is_false()  # stays OFF: empty cannot relight (Req 3.4)
	assert_bool(_toggles.has(true)).is_false()  # no toggled(true) while empty (Req 3.4)
