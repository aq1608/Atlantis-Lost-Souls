# Feature: prologue-sound, Group F: the six processed prologue sounds exist, are mono, loop as
# planned, have the planned length and stay small.
extends GdUnitTestSuite

const DIR: String = "res://lost_souls/audio/"
const LOOPS: Dictionary = {
	"prologue_waves.ogg": true,
	"prologue_rain.ogg": true,
	"prologue_underwater.ogg": true,
	"prologue_thunder.ogg": false,
	"prologue_horn.ogg": false,
	"prologue_surf.ogg": true,
}
const LENGTHS: Dictionary = {
	"prologue_waves.ogg": [10.0, 0.25],
	"prologue_underwater.ogg": [10.0, 0.25],
	"prologue_rain.ogg": [3.0, 0.25],
	"prologue_thunder.ogg": [6.0, 0.1],
	"prologue_horn.ogg": [4.5, 0.1],
	"prologue_surf.ogg": [10.0, 0.25],
}
const MAX_FILE_BYTES: int = 400000
const MAX_TOTAL_BYTES: int = 1500000


## Pure. Channel count from the first Vorbis identification header, or 0 without the marker.
static func vorbis_channels(bytes: PackedByteArray) -> int:
	var marker: PackedByteArray = PackedByteArray([0x01])
	marker.append_array("vorbis".to_ascii_buffer())
	for i: int in range(0, bytes.size() - marker.size() - 5):
		var found: bool = true
		for k: int in marker.size():
			if bytes[i + k] != marker[k]:
				found = false
				break
		if found:
			return bytes[i + 11]
	return 0


static func _synthetic_header(channels: int) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray([0x00, 0x00, 0x01])
	out.append_array("vorbis".to_ascii_buffer())
	out.append_array(PackedByteArray([0, 0, 0, 0, channels, 0x44, 0xAC, 0, 0]))
	return out


static func _read_bytes(path: String) -> PackedByteArray:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return PackedByteArray()
	return file.get_buffer(file.get_length())


static func _import_loop(file_name: String) -> bool:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(DIR + file_name + ".import") != OK:
		return false
	return bool(cfg.get_value("params", "loop", false))


func _stream(file_name: String) -> AudioStreamOggVorbis:
	return load(DIR + file_name) as AudioStreamOggVorbis


func test_the_six_files_exist_and_load_as_ogg_vorbis() -> void:
	for file_name: String in LOOPS:
		assert_bool(ResourceLoader.exists(DIR + file_name)).is_true()
		assert_object(_stream(file_name)).is_not_null()


func test_each_file_is_mono() -> void:
	for file_name: String in LOOPS:
		assert_int(vorbis_channels(_read_bytes(DIR + file_name))).is_equal(1)


func test_vorbis_channel_parser_reads_synthetic_headers() -> void:
	assert_int(vorbis_channels(_synthetic_header(1))).is_equal(1)
	assert_int(vorbis_channels(_synthetic_header(2))).is_equal(2)
	assert_int(vorbis_channels(PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]))).is_equal(
		0
	)


func test_loop_flags_in_the_import_files() -> void:
	for file_name: String in LOOPS:
		assert_bool(_import_loop(file_name)).is_equal(LOOPS[file_name])


func test_loaded_stream_loop_matches_the_flag() -> void:
	for file_name: String in LOOPS:
		assert_bool(_stream(file_name).loop).is_equal(_import_loop(file_name))


func test_durations_are_within_tolerance() -> void:
	for file_name: String in LENGTHS:
		var spec: Array = LENGTHS[file_name]
		var length: float = _stream(file_name).get_length()
		assert_float(length).is_between(
			float(spec[0]) - float(spec[1]), float(spec[0]) + float(spec[1])
		)


func test_one_shot_lengths_match_the_timeline() -> void:
	var horn: float = _stream("prologue_horn.ogg").get_length()
	assert_float(absf(horn - PrologueSound.HORN_FILE_S)).is_less_equal(0.1)
	var thunder: float = _stream("prologue_thunder.ogg").get_length()
	# The 6 s file plays out on its own (ends at 12.5 s); the cue is not cut before the end
	# of the duck window, which is the last moment the strike sound is audible.
	assert_float(PrologueSound.THUNDER_START_S + thunder).is_greater_equal(PrologueSound.DUCK_END_S)


func test_cue_table_points_at_existing_files() -> void:
	for cue: StringName in PrologueAudio.CUE_TABLE:
		var path: String = String(PrologueAudio.CUE_TABLE[cue]["path"])
		if not path.is_empty():
			assert_bool(ResourceLoader.exists(path)).is_true()


func test_files_stay_under_the_size_budget() -> void:
	var total: int = 0
	for file_name: String in LOOPS:
		var size: int = _read_bytes(DIR + file_name).size()
		assert_int(size).is_less(MAX_FILE_BYTES)
		total += size
	assert_int(total).is_less(MAX_TOTAL_BYTES)
