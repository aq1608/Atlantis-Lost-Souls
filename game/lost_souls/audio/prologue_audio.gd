class_name PrologueAudio
extends Node
## Plays the prologue cues on the Ambience and SFX buses. Driven only by update(t) calls.

const BUS_AMBIENCE: StringName = &"Ambience"
const BUS_SFX: StringName = &"SFX"
const GROAN_SLOT: StringName = &"hull_groan"
const CUE_TABLE: Dictionary = {
	&"waves":
	{
		"name": "Waves",
		"path": "res://lost_souls/audio/prologue_waves.ogg",
		"bus": BUS_AMBIENCE,
		"loop": true,
	},
	&"rain":
	{
		"name": "Rain",
		"path": "res://lost_souls/audio/prologue_rain.ogg",
		"bus": BUS_AMBIENCE,
		"loop": true,
	},
	&"surf":
	{
		"name": "Surf",
		"path": "res://lost_souls/audio/prologue_surf.ogg",
		"bus": BUS_AMBIENCE,
		"loop": true,
	},
	&"drone":
	{
		"name": "Drone",
		"path": "res://lost_souls/audio/prologue_underwater.ogg",
		"bus": BUS_AMBIENCE,
		"loop": true,
	},
	&"horn":
	{
		"name": "Horn",
		"path": "res://lost_souls/audio/prologue_horn.ogg",
		"bus": BUS_SFX,
		"loop": false,
	},
	&"thunder":
	{
		"name": "Thunder",
		"path": "res://lost_souls/audio/prologue_thunder.ogg",
		"bus": BUS_SFX,
		"loop": false,
	},
	# The groan stream comes from AudioManager.resolve_stream.
	&"groan":
	{
		"name": "Groan",
		"path": "",
		"bus": BUS_SFX,
		"loop": false,
	},
}

var _active: bool = false
var _previous_t: float = -1.0
var _players: Dictionary = {}
var _counts: Dictionary = {}
var _warned: Dictionary = {}
var _path_overrides: Dictionary = {}


## Title click: creates the players once, starts the loops at silence and marks the node active.
func begin() -> void:
	if _active:
		return
	_counts.clear()
	_previous_t = -1.0
	_ensure_players()
	for cue: StringName in CUE_TABLE:
		var player: AudioStreamPlayer = _players[cue]
		player.volume_db = _base_db(cue) + PrologueSound.SILENT_DB
	for cue: StringName in PrologueSound.LOOP_CUES:
		_start(cue)
	_active = true


## Applies the levels for the clock t, plays due one-shots once and stops finished players.
func update(t: float) -> void:
	if not _active:
		return
	var levels: Dictionary = PrologueSound.levels(t)
	for cue: StringName in PrologueSound.ONE_SHOT_CUES:
		if PrologueSound.one_shot_due(cue, _previous_t, t):
			_start(cue)
	for cue: StringName in CUE_TABLE:
		var player: AudioStreamPlayer = _players[cue]
		var level: float = float(levels.get(cue, 0.0))
		player.volume_db = _base_db(cue) + PrologueSound.to_db(level)
		if PrologueSound.end_time(cue) <= t and player.playing:
			player.stop()
	_previous_t = t


## Stops every player and clears the active flag. Play counts are kept. Safe to call twice.
func stop_all() -> void:
	for cue: StringName in _players:
		var player: AudioStreamPlayer = _players[cue]
		if is_instance_valid(player):
			player.stop()
	_active = false


func is_active() -> bool:
	return _active


func play_count(cue: StringName) -> int:
	return int(_counts.get(cue, 0))


func is_playing(cue: StringName) -> bool:
	var player: AudioStreamPlayer = player_of(cue)
	return player != null and player.playing


func playing_count() -> int:
	var count: int = 0
	for cue: StringName in _players:
		if is_playing(cue):
			count += 1
	return count


func player_of(cue: StringName) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = _players.get(cue) as AudioStreamPlayer
	if player == null or not is_instance_valid(player):
		return null
	return player


## Test seam: replaces a cue's file path. Use before begin().
func set_cue_path(cue: StringName, path: String) -> void:
	_path_overrides[cue] = path


func _base_db(cue: StringName) -> float:
	match cue:
		PrologueSound.CUE_GROAN:
			return AudioManager.GROAN_VOLUME_DB
		PrologueSound.CUE_THUNDER:
			return PrologueSound.THUNDER_GAIN_DB
	return 0.0


func _ensure_players() -> void:
	for cue: StringName in CUE_TABLE:
		if player_of(cue) != null:
			continue
		var entry: Dictionary = CUE_TABLE[cue]
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = String(entry["name"])
		player.bus = entry["bus"]
		player.volume_db = PrologueSound.SILENT_DB
		add_child(player)
		_players[cue] = player
		player.stream = _load_stream(cue)


func _load_stream(cue: StringName) -> AudioStream:
	var entry: Dictionary = CUE_TABLE[cue]
	var stream: AudioStream = null
	if cue == PrologueSound.CUE_GROAN and not _path_overrides.has(cue):
		stream = AudioManager.resolve_stream(GROAN_SLOT)
	else:
		var path: String = String(_path_overrides.get(cue, entry["path"]))
		if ResourceLoader.exists(path):
			stream = load(path) as AudioStream
		if stream == null:
			_warn_once(cue, "PrologueAudio: missing audio file for '%s' (%s)" % [cue, path])
	if stream != null and bool(entry["loop"]) and "loop" in stream:
		stream.set("loop", true)
	return stream


func _start(cue: StringName) -> void:
	var player: AudioStreamPlayer = player_of(cue)
	if player == null or player.stream == null:
		return
	player.play()
	_counts[cue] = play_count(cue) + 1


func _warn_once(cue: StringName, message: String) -> void:
	if _warned.has(cue):
		return
	_warned[cue] = true
	push_warning(message)
