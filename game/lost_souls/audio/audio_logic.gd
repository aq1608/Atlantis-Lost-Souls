class_name AudioLogic
extends RefCounted
## Pure audio timing rules. No scene, Input Map, autoload, clock, or random state, so gdUnit4
## tests it headless. Mirrors game_state_logic.gd and flashlight_math.gd.


## Interval in seconds between min_s and max_s for a roll in [0, 1].
## Bounds are swapped when min_s > max_s. A roll outside [0, 1] is clamped first.
## Roll 0 returns the lower bound and roll 1 returns the upper bound exactly.
## Linear in the roll, so the result never decreases as the roll increases.
static func next_interval(min_s: float, max_s: float, roll: float) -> float:
	var lo: float = minf(min_s, max_s)
	var hi: float = maxf(min_s, max_s)
	var r: float = clampf(roll, 0.0, 1.0)
	if r <= 0.0:
		return lo
	if r >= 1.0:
		return hi
	return clampf(lo + (hi - lo) * r, lo, hi)


## Seconds between two stalker steps: stride_m / speed, clamped to [min_s, max_s].
## Returns 0.0 ("no steps") when speed <= 0 or stride_m <= 0. A NaN input also returns 0.0,
## because the guard is written as not (speed > 0 and stride_m > 0).
## Bounds are swapped when min_s > max_s, the same rule as next_interval.
## Never increases as speed increases, because stride_m / speed falls and clampf is monotonic.
static func step_interval(speed: float, stride_m: float, min_s: float, max_s: float) -> float:
	if not (speed > 0.0 and stride_m > 0.0):
		return 0.0
	var lo: float = minf(min_s, max_s)
	var hi: float = maxf(min_s, max_s)
	var seconds: float = stride_m / speed
	return clampf(seconds, lo, hi)
