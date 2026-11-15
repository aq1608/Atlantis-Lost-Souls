class_name Flashlight
extends Node
## Handheld flashlight controller mounted under the Player's PitchPivot. Owns the on/off state, a
## battery that drains only while ON (clamped, no recharge on Day 1), and a tick-based flicker that
## worsens as the battery dies. All arithmetic is delegated to the pure FlashlightMath module; this
## script holds only scene/Input state and pushes energy/visibility to the sibling SpotLight3D.

## Emitted whenever the Light_State changes, carrying the new state. No audio dependency, so the
## audio spec can connect it later (Req 1.4), mirroring player.gd's decoupled footstep signal.
signal toggled(is_on: bool)

const DRAIN_RATE: float = 1.0  ## battery-seconds drained per real second while ON (Req 2.4)

@export var battery_full_seconds: float = 120.0  ## full charge in battery-seconds; also Battery_Max
@export var base_energy: float = 5.0  ## SpotLight3D base energy the flicker multiplies
@export var spot_range: float = 12.0  ## SpotLight3D reach in metres, assigned onto the light once
@export var spot_angle: float = 30.0  ## SpotLight3D cone half-angle in degrees, assigned once
@export var flicker_seed: int = 1  ## seed passed to the deterministic flicker

var _on: bool = false
var _battery: float = 0.0
var _phase: float = 0.0

@onready var _light: SpotLight3D = $"../Flashlight_Light"


## Start OFF at full battery; make the Flashlight node the single source of truth for beam geometry.
func _ready() -> void:
	_battery = battery_full_seconds
	_light.spot_range = spot_range
	_light.spot_angle = spot_angle
	_light.visible = false  # scene always starts dark at full battery (Req 1.5)


## Poll the toggle, drain + flicker while ON (auto-off at empty), then push state to the light.
func _process(delta: float) -> void:
	if Input.is_action_just_pressed("flashlight_toggle"):
		_try_toggle()  # Input Map only, never a hardcoded key (Req 1.1)
	var flicker_value: float = 1.0
	if _on:
		_battery = FlashlightMath.drain(_battery, DRAIN_RATE, delta, true, battery_full_seconds)
		if _battery <= 0.0:
			_on = false  # auto-off the moment the battery empties (Req 3.3)
			toggled.emit(false)
		_phase += delta  # advance flicker by delta so it is frame-rate independent (Req 5.5)
		flicker_value = FlashlightMath.flicker(_phase, _battery_fraction(), flicker_seed)
	_apply_to_light(flicker_value)  # always, so OFF/auto-off actually hide the light


## Turn ON only if OFF and the battery has charge; turn OFF always. Emit only on an actual change.
func _try_toggle() -> void:
	var next_on: bool = false if _on else _battery > 0.0  # empty battery cannot relight (Req 3.4)
	if next_on == _on:
		return
	_on = next_on
	toggled.emit(_on)  # carry the new Light_State (Req 1.2, 1.3, 1.4)


## Normalized charge in [0.0, 1.0]; returns 0.0 (empty) when full-charge is zero/negative (guard).
func _battery_fraction() -> float:
	if battery_full_seconds <= 0.0:
		return 0.0
	return clampf(_battery / battery_full_seconds, 0.0, 1.0)


## Show/hide the light to match state every frame; drive energy from the flicker only while ON.
func _apply_to_light(flicker_value: float) -> void:
	_light.visible = _on
	if _on:
		_light.light_energy = base_energy * flicker_value  # flicker multiplies energy only (Req 5.4)
