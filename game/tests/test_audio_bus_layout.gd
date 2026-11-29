# gdlint: ignore=max-public-methods
# Feature: web-audio-bus-layout
# Guards game/default_bus_layout.tres. The AudioManager autoload runs its fallback before any
# test, so the live-bus test cannot tell the layout from the fallback. The apply test can: it
# replaces every bus with the file content and never calls the fallback.
extends GdUnitTestSuite

const LAYOUT_PATH: String = "res://default_bus_layout.tres"
const BUS_NAMES: Array[StringName] = [&"Master", &"Ambience", &"SFX"]

var _saved: AudioBusLayout


func before_test() -> void:
	_saved = AudioServer.generate_bus_layout()


func after_test() -> void:
	AudioServer.set_bus_layout(_saved)


func _load_layout() -> AudioBusLayout:
	return load(LAYOUT_PATH) as AudioBusLayout


func _check_buses() -> void:
	assert_int(AudioServer.bus_count).is_equal(3)
	for i: int in range(BUS_NAMES.size()):
		assert_str(String(AudioServer.get_bus_name(i))).is_equal(String(BUS_NAMES[i]))
		assert_float(AudioServer.get_bus_volume_db(i)).is_equal(0.0)
		assert_int(AudioServer.get_bus_effect_count(i)).is_equal(0)
	assert_str(String(AudioServer.get_bus_send(0))).is_empty()
	assert_str(String(AudioServer.get_bus_send(1))).is_equal("Master")
	assert_str(String(AudioServer.get_bus_send(2))).is_equal("Master")


func test_layout_file_exists_and_loads() -> void:
	assert_bool(FileAccess.file_exists(LAYOUT_PATH)).is_true()
	assert_object(_load_layout()).is_not_null()
	assert_bool(_load_layout() is AudioBusLayout).is_true()


func test_layout_text_declares_both_buses_and_no_effect() -> void:
	var file: FileAccess = FileAccess.open(LAYOUT_PATH, FileAccess.READ)
	assert_object(file).is_not_null()
	if file == null:
		return
	var text: String = file.get_as_text()
	file.close()
	assert_str(text).contains('[gd_resource type="AudioBusLayout" format=3]')
	assert_str(text).contains('bus/1/name = &"Ambience"')
	assert_str(text).contains('bus/2/name = &"SFX"')
	assert_str(text).contains('bus/1/send = &"Master"')
	assert_str(text).contains('bus/2/send = &"Master"')
	assert_str(text).contains("bus/1/volume_db = 0.0")
	assert_str(text).contains("bus/2/volume_db = 0.0")
	assert_bool(text.contains("effect")).is_false()
	assert_bool(text.contains("bus/0/send")).is_false()


func test_live_buses_match_before_start() -> void:
	_check_buses()


func test_master_has_no_send() -> void:
	assert_str(String(AudioServer.get_bus_send(0))).is_empty()
	AudioServer.set_bus_layout(_load_layout())
	assert_str(String(AudioServer.get_bus_send(0))).is_empty()


func test_applied_layout_gives_three_buses_without_fallback() -> void:
	var layout: AudioBusLayout = _load_layout()
	assert_object(layout).is_not_null()
	AudioServer.set_bus_layout(layout)
	_check_buses()


func test_fallback_keeps_bus_count_after_layout() -> void:
	AudioServer.set_bus_layout(_load_layout())
	AudioManager.start()
	AudioManager.start()
	AudioManager.stop()
	_check_buses()


func test_layout_restored_after_apply() -> void:
	AudioServer.set_bus_layout(_load_layout())
	AudioServer.set_bus_layout(_saved)
	_check_buses()
