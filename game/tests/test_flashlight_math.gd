# Feature: flashlight — FlashlightMath property suite.
extends GdUnitTestSuite

## Fixed fuzzer seed so every property run is reproducible and replayable.
const FUZZER_SEED := 42
## Minimum fuzzer iterations per property test (500+ per the testing rule).
const FUZZER_ITERATIONS := 500
## Fixed flicker seed for the deterministic Properties 4 and 5 so every call replays the same ticks.
const FLICKER_SEED := 1
## Number of integer ticks sampled by the deterministic dip-depth/dip-count tests (ticks 0..N-1).
const TICK_SAMPLE_COUNT := 1000


## Builds a fixed phase sample for each integer tick in [0, TICK_SAMPLE_COUNT), mapping the tick
## back to a phase via tick / FlashlightMath.TICK_RATE so flicker() quantizes to exactly that tick.
## Used by the deterministic Properties 4 and 5, which iterate the same tick range at a fixed seed.
func _tick_phases() -> PackedFloat64Array:
	var phases := PackedFloat64Array()
	for tick in TICK_SAMPLE_COUNT:
		phases.append(float(tick) / FlashlightMath.TICK_RATE)
	return phases


# Feature: flashlight, Property 1: Battery never drops below zero
## For any battery in [0, battery_max], any non-negative drain_rate and delta, and either is_on
## value, FlashlightMath.drain never returns a value below 0.0 (the lower clamp bound holds on both
## the ON and OFF paths). Fuzzed, seed 42, 500 iterations.
func test_drain_never_below_zero(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var battery_max := lerpf(0.0, 500.0, fuzzer.next_value())
	var battery := lerpf(0.0, battery_max, fuzzer.next_value())
	var drain_rate := lerpf(0.0, 1000.0, fuzzer.next_value())
	var delta := lerpf(0.0, 1000.0, fuzzer.next_value())
	var is_on := fuzzer.next_value() >= 0.5
	(
		assert_float(FlashlightMath.drain(battery, drain_rate, delta, is_on, battery_max))
		. is_greater_equal(0.0)
	)
	(
		assert_float(FlashlightMath.drain(battery, drain_rate, delta, true, battery_max))
		. is_greater_equal(0.0)
	)
	(
		assert_float(FlashlightMath.drain(battery, drain_rate, delta, false, battery_max))
		. is_greater_equal(0.0)
	)


# Feature: flashlight, Property 2: Battery never increases while on
## While the light is ON, for any battery in [0, battery_max] and any non-negative drain_rate and
## delta, FlashlightMath.drain returns a value less than or equal to the input battery (draining can
## only lower or hold the level, never raise it). Fuzzed, seed 42, 500 iterations.
func test_drain_never_increases_while_on(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var battery_max := lerpf(0.0, 500.0, fuzzer.next_value())
	var battery := lerpf(0.0, battery_max, fuzzer.next_value())
	var drain_rate := lerpf(0.0, 1000.0, fuzzer.next_value())
	var delta := lerpf(0.0, 1000.0, fuzzer.next_value())
	assert_float(FlashlightMath.drain(battery, drain_rate, delta, true, battery_max)).is_less_equal(
		battery
	)


# Feature: flashlight, Property 3: Flicker is always a valid brightness multiplier
## For any phase, any battery_fraction in [0, 1], and any seed, FlashlightMath.flicker returns a
## value inside the closed range [0.0, 1.0] (every return path is 1.0 or a clamped dip). Fuzzed,
## seed 42, 500 iterations.
func test_flicker_is_valid_brightness_multiplier(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var phase := lerpf(0.0, 1000.0, fuzzer.next_value())
	var battery_fraction := fuzzer.next_value()
	var seed_value := int(lerpf(0.0, 1000.0, fuzzer.next_value()))
	assert_float(FlashlightMath.flicker(phase, battery_fraction, seed_value)).is_between(0.0, 1.0)


# Feature: flashlight, Property 4: Flicker dips are deeper at low battery
## Deterministic example test (not fuzzed): over the shared fixed tick/phase set and FLICKER_SEED,
## the minimum flicker value at a low battery_fraction is less than or equal to the minimum at a
## high battery_fraction, so dips reach lower brightness as the battery dies.
func test_flicker_dips_deeper_at_low_battery() -> void:
	var phases := _tick_phases()
	var low_min := 1.0
	var high_min := 1.0
	for phase in phases:
		low_min = minf(low_min, FlashlightMath.flicker(phase, 0.1, FLICKER_SEED))
		high_min = minf(high_min, FlashlightMath.flicker(phase, 0.9, FLICKER_SEED))
	assert_float(low_min).is_less_equal(high_min)


# Feature: flashlight, Property 5: Flicker dips are more frequent at low battery
## Deterministic example test (not fuzzed): over the same fixed tick/phase set and FLICKER_SEED, the
## count of ticks whose flicker value is strictly below 1.0 at a low battery_fraction is greater
## than or equal to the count at a high battery_fraction (>=, ties allowed at the boundary).
func test_flicker_dips_more_frequent_at_low_battery() -> void:
	var phases := _tick_phases()
	var low_dips := 0
	var high_dips := 0
	for phase in phases:
		if FlashlightMath.flicker(phase, 0.1, FLICKER_SEED) < 1.0:
			low_dips += 1
		if FlashlightMath.flicker(phase, 0.9, FLICKER_SEED) < 1.0:
			high_dips += 1
	assert_int(low_dips).is_greater_equal(high_dips)


# Feature: flashlight, Property 6: Flashlight math is pure and deterministic
## Each function reads only its parameters (no node, physics, Input, clock, or external state), so
## calling drain twice and flicker twice with identical arguments yields identical results. Exact
## equality throughout. Fuzzed, seed 42, 500 iterations.
func test_flashlight_math_functions_are_pure(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	var battery_max := lerpf(0.0, 500.0, fuzzer.next_value())
	var battery := lerpf(0.0, battery_max, fuzzer.next_value())
	var drain_rate := lerpf(0.0, 1000.0, fuzzer.next_value())
	var delta := lerpf(0.0, 1000.0, fuzzer.next_value())
	var is_on := fuzzer.next_value() >= 0.5
	var drain1 := FlashlightMath.drain(battery, drain_rate, delta, is_on, battery_max)
	var drain2 := FlashlightMath.drain(battery, drain_rate, delta, is_on, battery_max)
	assert_bool(drain1 == drain2).is_true()
	var phase := lerpf(0.0, 1000.0, fuzzer.next_value())
	var battery_fraction := fuzzer.next_value()
	var seed_value := int(lerpf(0.0, 1000.0, fuzzer.next_value()))
	var flicker1 := FlashlightMath.flicker(phase, battery_fraction, seed_value)
	var flicker2 := FlashlightMath.flicker(phase, battery_fraction, seed_value)
	assert_bool(flicker1 == flicker2).is_true()
