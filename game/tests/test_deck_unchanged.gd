# Feature: prologue-sound -- the deck shot and the sea shader text stay as recorded at commit
# e55eefd (Task 16.1, Group T, Requirement 30). The fixtures come from export_deck_fixture.gd.
extends GdUnitTestSuite

const SHOT_SCENE: PackedScene = preload("res://lost_souls/level/deck_shot.tscn")
const JSON_PATH: String = "res://tests/fixtures/deck_shot_e55eefd.json"
const SHADER_PATH: String = "res://tests/fixtures/sea_shader_e55eefd.txt"
const EPS: float = 0.00001


func _normal(text: String) -> String:
	return text.replace("\r\n", "\n")


func _flat(xf: Transform3D) -> Array:
	var b: Basis = xf.basis
	var o: Vector3 = xf.origin
	return [b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z, o.x, o.y, o.z]


func _group(shot: DeckShot, label: String) -> Array:
	var found: Array = []
	for child: Node in shot.get_node(label).get_children():
		found.append(_flat((child as Node3D).transform))
	return found


func _expect_close(want: Array, got: Array, label: String) -> void:
	assert_int(got.size()).override_failure_message("%s size" % label).is_equal(want.size())
	for i: int in range(mini(want.size(), got.size())):
		if want[i] is Array:
			_expect_close(want[i] as Array, got[i] as Array, "%s[%d]" % [label, i])
		else:
			(
				assert_float(float(got[i]))
				. override_failure_message("%s[%d]" % [label, i])
				. is_equal_approx(float(want[i]), EPS)
			)


func test_sea_shader_code_equals_the_e55eefd_text() -> void:
	var recorded: String = FileAccess.get_file_as_string(SHADER_PATH)
	assert_str(recorded).is_not_empty()
	assert_str(_normal(SinkingShot.SEA_SHADER_CODE)).is_equal(_normal(recorded))


func test_deck_shot_matches_the_e55eefd_fixture() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(JSON_PATH))
	assert_bool(parsed is Dictionary).is_true()
	var samples: Array = (parsed as Dictionary)["samples"]
	assert_int(samples.size()).is_equal(25)
	var viewport: SubViewport = auto_free(SubViewport.new()) as SubViewport
	add_child(viewport)
	var shot: DeckShot = SHOT_SCENE.instantiate() as DeckShot
	viewport.add_child(shot)
	var sea: MeshInstance3D = shot.get_node("Sea/Sea") as MeshInstance3D
	var material: ShaderMaterial = sea.mesh.material as ShaderMaterial
	for entry: Variant in samples:
		var rec: Dictionary = entry as Dictionary
		var t: float = rec["t"]
		shot.set_time(t)
		var colour: Color = material.get_shader_parameter("albedo_color")
		var label: String = "t=%.2f" % t
		_expect_close(rec["camera"], _flat(shot.camera().transform), label + " camera")
		assert_float(float(material.get_shader_parameter("elapsed"))).is_equal_approx(
			float(rec["elapsed"]), EPS
		)
		assert_float(float(material.get_shader_parameter("wave_amp"))).is_equal_approx(
			float(rec["wave_amp"]), EPS
		)
		_expect_close(rec["albedo"], [colour.r, colour.g, colour.b, colour.a], label + " albedo")
		_expect_close(rec["sheets"], _group(shot, "Sheets"), label + " sheets")
		_expect_close(rec["spray"], _group(shot, "Spray"), label + " spray")
		_expect_close(rec["foam"], _group(shot, "Foam"), label + " foam")
