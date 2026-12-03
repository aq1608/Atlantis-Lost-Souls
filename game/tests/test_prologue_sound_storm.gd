# Feature: prologue-sound -- thunder, rain and wave levels of change request 2 (Group N).
# Asserts relations (bounds, monotone, equal to the shared constants), not the level numbers.
extends GdUnitTestSuite
## Fixed fuzzer seed so every property run is reproducible.
const FUZZER_SEED: int = 42
## Minimum fuzzer iterations per property test.
const FUZZER_ITERATIONS: int = 500
const EPS: float = 1e-9
## Played RMS of the thunder before change request 2, in dBFS (commit 1a2d75e).
const OLD_PLAYED_RMS_DBFS: float = -23.13
## The designed ceiling of the thunder file peak, in dBFS (tools/audio/process_prologue_audio.py).
const THUNDER_CEILING_DB: float = -10.5
## The Python --check accepts a decoded peak within this distance of the ceiling.
const THUNDER_CEILING_TOLERANCE_DB: float = 0.1
const SOUND_SOURCE: String = "res://lost_souls/audio/prologue_sound.gd"
const MATH_SOURCE: String = "res://lost_souls/level/sinking_math.gd"


static func _level(cue: StringName, t: float) -> float:
	var all: Dictionary = PrologueSound.levels(t)
	var value: float = all[cue]
	return value


## A fuzzer value 0..1 mapped into [from, to].
static func _span(unit: float, from: float, to: float) -> float:
	return lerpf(from, to, unit)


## The bus volume the thunder plays through: Master plus the louder of Ambience and SFX.
static func _bus_db() -> float:
	var master: float = AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Master"))
	var ambience: float = AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Ambience"))
	var sfx: float = AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"SFX"))
	return master + maxf(ambience, sfx)


# Feature: prologue-sound, Property 23: The rain sound follows the rain picture
# Validates: Requirements 24.1 to 24.4
func test_rain_sound_follows_the_rain_picture(
	fuzzer := FloatFuzzer.new(0.0, 20.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var t: float = fuzzer.next_value()
	var rain: float = _level(PrologueSound.CUE_RAIN, t)
	var strength: float = SinkingMath.rain_strength(t)
	assert_float(rain).is_equal_approx(
		PrologueSound.RAIN_MAX * strength * PrologueSound.duck_gain(t), EPS
	)
	var hold_end: float = SinkingMath.UNDERWATER_S - SinkingMath.RAIN_FADE_OUT_S
	if t >= SinkingMath.RAIN_FADE_IN_S and t <= hold_end:
		assert_float(rain).is_equal_approx(PrologueSound.RAIN_MAX * PrologueSound.duck_gain(t), EPS)
	if t >= SinkingMath.UNDERWATER_S:
		assert_float(rain).is_equal(0.0)
	var a: float = _span(fuzzer.next_value(), hold_end, SinkingMath.UNDERWATER_S)
	var b: float = _span(fuzzer.next_value(), hold_end, SinkingMath.UNDERWATER_S)
	var early: float = SinkingMath.rain_strength(minf(a, b))
	var late: float = SinkingMath.rain_strength(maxf(a, b))
	assert_bool(late <= early + EPS).is_true()


# Feature: prologue-sound, Property 24: Waves and surf rise over the sinking
# Validates: Requirements 26.1 to 26.3
func test_waves_surf_and_sea_rise_over_the_sinking(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var start: float = SinkingMath.SINK_START_S
	var end: float = SinkingMath.SINK_END_S
	var a: float = minf(
		_span(fuzzer.next_value(), start, end), _span(fuzzer.next_value(), start, end)
	)
	var b: float = _span(fuzzer.next_value(), a, end)
	for cue: StringName in [PrologueSound.CUE_WAVES, PrologueSound.CUE_SURF]:
		assert_bool(_level(cue, a) <= _level(cue, b) + EPS).is_true()
	assert_bool(SinkingMath.wave_amplitude(a) <= SinkingMath.wave_amplitude(b) + EPS).is_true()
	assert_float(_level(PrologueSound.CUE_WAVES, end)).is_equal_approx(
		PrologueSound.WAVES_SINK_END, EPS
	)
	assert_float(_level(PrologueSound.CUE_WAVES, start)).is_equal_approx(
		PrologueSound.WAVES_EXTERIOR * PrologueSound.duck_gain(start), EPS
	)
	(
		assert_float(_level(PrologueSound.CUE_SURF, _span(fuzzer.next_value(), 0.0, start - 0.01)))
		. is_equal(0.0)
	)
	assert_float(_level(PrologueSound.CUE_SURF, end)).is_equal_approx(PrologueSound.SURF_MAX, EPS)
	assert_float(_level(PrologueSound.CUE_SURF, PrologueSound.OUTDOOR_END_S)).is_equal(0.0)


# Feature: prologue-sound, Property 25: The thunder crack stays under the combined bound
# Validates: Requirements 22.4, 22.5
func test_peak_bound_holds_through_the_crack(
	fuzzer := FloatFuzzer.new(0.0, 1.0),
	fuzzer_iterations := FUZZER_ITERATIONS,
	fuzzer_seed := FUZZER_SEED,
) -> void:
	assert_int(fuzzer_iterations).is_equal(FUZZER_ITERATIONS)
	assert_int(fuzzer_seed).is_equal(FUZZER_SEED)
	seed(FUZZER_SEED)
	var limit: float = PrologueSound.PEAK_BOUND_LIMIT_DBFS
	var t: float = _span(fuzzer.next_value(), 0.0, PrologueInfo.TOTAL_S)
	assert_float(PrologueSound.peak_bound_dbfs(t)).is_less_equal(limit)
	var thunder_end: float = PrologueSound.THUNDER_START_S + PrologueSound.THUNDER_FILE_S
	var tail: float = _span(fuzzer.next_value(), thunder_end - 1.0, thunder_end - 0.0001)
	assert_float(PrologueSound.peak_bound_dbfs(tail)).is_less_equal(limit)
	var strike: float = _span(fuzzer.next_value(), SinkingMath.STRIKE_S, SinkingMath.SINK_START_S)
	assert_float(PrologueSound.peak_bound_dbfs(strike)).is_less_equal(limit)
	var any: float = _span(fuzzer.next_value(), 0.0, PrologueInfo.TOTAL_S)
	assert_float(PrologueSound.rms_estimate_dbfs(any)).is_less_equal(-10.0)


func test_thunder_constants_are_the_requested_values() -> void:
	assert_float(PrologueSound.THUNDER_MAX).is_equal(1.0)
	assert_float(PrologueSound.THUNDER_GAIN_DB).is_equal(3.8)
	assert_float(PrologueSound.GROAN_PROLOGUE_DB).is_less(0.0)
	assert_float(AudioManager.GROAN_VOLUME_DB).is_equal(-10.0)
	var groan: float = PrologueSound.base_db(PrologueSound.CUE_GROAN)
	assert_float(groan).is_equal(AudioManager.GROAN_VOLUME_DB + PrologueSound.GROAN_PROLOGUE_DB)
	assert_float(PrologueSound.DUCK_DB).is_equal(-6.0)
	assert_float(PrologueSound.DUCK_START_S).is_equal_approx(SinkingMath.STRIKE_S - 0.1, EPS)
	assert_float(PrologueSound.DUCK_DOWN_S).is_equal(0.1)
	assert_float(PrologueSound.DUCK_END_S).is_equal(9.0)
	assert_float(PrologueSound.DUCK_UP_S).is_equal(0.5)
	var low: float = PrologueSound.duck_gain(SinkingMath.STRIKE_S)
	assert_float(low).is_equal_approx(db_to_linear(-6.0), EPS)
	assert_float(_level(PrologueSound.CUE_THUNDER, SinkingMath.STRIKE_S)).is_equal(1.0)


func test_thunder_file_peak_constant_is_at_the_ceiling_and_below_minus_1() -> void:
	# gdUnit4 cannot decode Ogg samples; the Python --check measures the file itself.
	var peak: float = PrologueSound.FILE_PEAK_DBFS[PrologueSound.CUE_THUNDER]
	assert_float(peak).is_equal_approx(THUNDER_CEILING_DB, THUNDER_CEILING_TOLERANCE_DB)
	assert_float(peak).is_less_equal(-1.0)


func test_combined_peak_at_the_strike_is_at_most_minus_1() -> void:
	var bound: float = PrologueSound.peak_bound_dbfs(SinkingMath.STRIKE_S, _bus_db())
	var message: String = "combined peak bound at 7.5 s: %.2f dBFS" % bound
	assert_float(bound).override_failure_message(message).is_less_equal(-1.0)


func test_thunder_rms_gain_over_1a2d75e_is_at_least_5_db() -> void:
	var played: float = (
		PrologueSound.THUNDER_WINDOW_RMS_DBFS
		+ PrologueSound.THUNDER_GAIN_DB
		+ PrologueSound.to_db(PrologueSound.THUNDER_MAX)
	)
	assert_float(played - OLD_PLAYED_RMS_DBFS).is_greater_equal(5.0)


func test_rain_fade_has_one_shared_constant() -> void:
	var sound: String = FileAccess.get_file_as_string(SOUND_SOURCE)
	var sinking: String = FileAccess.get_file_as_string(MATH_SOURCE)
	assert_str(sinking).contains("const RAIN_FADE_OUT_S")
	assert_str(sound).not_contains("const RAIN_FADE_OUT_S")
	assert_str(sound).not_contains("RAIN_EXTERIOR")
	assert_str(sinking).not_contains("RAIN_EXTERIOR")


func test_surf_has_no_duck_and_no_level_before_the_sinking() -> void:
	var t: float = SinkingMath.SINK_START_S + 0.25
	var ramp: float = SinkingMath.sea_ramp(t)
	assert_float(PrologueSound.duck_gain(t)).is_less(1.0)
	assert_float(ramp).is_greater(0.0)
	assert_float(_level(PrologueSound.CUE_SURF, t)).is_equal_approx(
		PrologueSound.SURF_MAX * ramp, EPS
	)
	for before: float in [0.0, 3.0, SinkingMath.STRIKE_S, SinkingMath.SINK_START_S - 0.01]:
		assert_float(_level(PrologueSound.CUE_SURF, before)).is_equal(0.0)
