class_name FlashlightMath
extends RefCounted
## Pure battery/flicker math for the flashlight.
## No scene, physics, Input, clock, or external mutable state — identical inputs give identical
## outputs, so gdUnit4 can test it headless. Mirrors the player_math.gd / ps1_math.gd pattern.

const TICK_RATE := 12.0  # flicker ticks per second (frame-rate independent)
const DIP_CHANCE_MIN := 0.05  # dip probability per tick at full battery
const DIP_CHANCE_MAX := 0.6  # dip probability per tick at empty battery
const DIP_DEPTH_MIN := 0.1  # dip magnitude at full battery
const DIP_DEPTH_MAX := 0.6  # dip magnitude at empty (bottoms at 0.4, not black)


## Battery level after one frame of drain, clamped to [0.0, battery_max].
## While OFF, returns the input unchanged (still clamped defensively). While ON, subtracts
## drain_rate * delta. The constant rate does not scale with battery, so drain is identical near
## full and near empty. For non-negative drain_rate/delta the result is >= 0.0 and <= battery (ON).
static func drain(
	battery: float, drain_rate: float, delta: float, is_on: bool, battery_max: float
) -> float:
	if not is_on:
		return clampf(battery, 0.0, battery_max)
	var next := battery - drain_rate * delta
	return clampf(next, 0.0, battery_max)


## Deterministic, tick-based brightness multiplier in [0.0, 1.0].
## Steady within a tick (frame-rate independent). Most ticks return 1.0; a dip occurs when the
## tick's noise falls below dip_chance (quadratic in severity: calmer above ~30%, worse near empty).
## Dip depth is linear in severity and bounded so a dip never reaches pure black (photosensitivity).
static func flicker(phase: float, battery_fraction: float, seed_value: int) -> float:
	var frac := clampf(battery_fraction, 0.0, 1.0)
	var severity := 1.0 - frac
	var tick: float = floor(phase * TICK_RATE)
	var raw: float = sin(tick * 37.0 + float(seed_value) * 12.9898) * 43758.5453
	var noise: float = raw - floor(raw)
	var dip_chance := DIP_CHANCE_MIN + (DIP_CHANCE_MAX - DIP_CHANCE_MIN) * (severity * severity)
	if noise >= dip_chance:
		return 1.0
	var dip_depth := DIP_DEPTH_MIN + (DIP_DEPTH_MAX - DIP_DEPTH_MIN) * severity
	return clampf(1.0 - dip_depth, 0.0, 1.0)
