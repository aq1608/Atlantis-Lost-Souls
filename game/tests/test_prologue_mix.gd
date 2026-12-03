# Feature: prologue-sound, the measured offline mix (change request 2, Requirements 22.4, 22.5).
# tools/audio/mix_prologue.py decodes the .ogg files, lays every cue on the prologue clock with the
# gains of the fixture and writes PrologueSound.MIX_PEAK_DBFS. These tests keep both honest.
extends GdUnitTestSuite

const TOLERANCE: float = 0.000002


static func _fixture() -> Dictionary:
	var text: String = FileAccess.get_file_as_string(PrologueMixSamples.FIXTURE_PATH)
	var parsed: Variant = JSON.parse_string(text)
	var data: Dictionary = parsed if parsed is Dictionary else {}
	return data


# Validates: Requirements 22.4, 22.5
func test_measured_worst_case_mix_peak_is_at_most_minus_1_dbfs() -> void:
	assert_float(PrologueSound.MIX_LIMIT_DBFS).is_equal(-1.0)
	assert_float(PrologueSound.MIX_PEAK_DBFS).is_less_equal(PrologueSound.MIX_LIMIT_DBFS)
	assert_float(PrologueSound.MIX_PEAK_DBFS).is_less(0.0)


# The fixture is what the mix check used. It must equal what the game computes now.
# Validates: Requirements 22.4, 22.5
func test_fixture_equals_the_levels_and_base_db_of_the_game() -> void:
	var fixture: Dictionary = _fixture()
	assert_bool(fixture.is_empty()).is_false()
	var now: Dictionary = PrologueMixSamples.build()
	assert_float(float(fixture["step_s"])).is_equal(PrologueMixSamples.STEP_S)
	assert_float(float(fixture["total_s"])).is_equal_approx(PrologueInfo.TOTAL_S, TOLERANCE)
	assert_dict(fixture["starts"] as Dictionary).is_equal(now["starts"] as Dictionary)
	var cues: Dictionary = fixture["cues"]
	assert_int(cues.size()).is_equal(PrologueMixSamples.CUES.size())
	for cue: StringName in PrologueMixSamples.CUES:
		_assert_same_gains(String(cue), cues[String(cue)] as Array, PrologueMixSamples.gains(cue))


func _assert_same_gains(cue: String, stored: Array, fresh: Array[float]) -> void:
	assert_int(stored.size()).is_equal(fresh.size())
	for i: int in range(mini(stored.size(), fresh.size())):
		var diff: float = absf(float(stored[i]) - fresh[i])
		if diff > TOLERANCE:
			var message: String = "%s gain at t=%.2f: fixture %f, game %f" % [
				cue, float(i) * PrologueMixSamples.STEP_S, float(stored[i]), fresh[i]
			]
			assert_bool(false).override_failure_message(message).is_true()
			return
