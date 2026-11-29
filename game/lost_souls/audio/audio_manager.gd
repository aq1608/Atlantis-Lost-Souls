extends Node
## Thin audio singleton. Owns the buses, the players, every timer and the ending fade.
## Delegates every interval and cadence rule to AudioLogic. Idle until start().
## No class_name: it would clash with the autoload name.

const BUS_MASTER: StringName = &"Master"
const BUS_AMBIENCE: StringName = &"Ambience"
const BUS_SFX: StringName = &"SFX"
const DEFAULT_BUS_DB: float = 0.0
const SILENT_DB: float = -80.0
## Hull groan player level. The groan peaked near -1.3 dBFS, about 20 dB over the ambience.
const GROAN_VOLUME_DB: float = -10.0

const MAX_POSITIONAL_PLAYERS: int = 6

const DRIP_MIN_S: float = 4.0
const DRIP_MAX_S: float = 10.0
const GROAN_MIN_S: float = 20.0
const GROAN_MAX_S: float = 60.0
const STEP_STRIDE_M: float = 1.6
const STEP_MIN_S: float = 0.4
const STEP_MAX_S: float = 2.0
const DEMO_SPEED: float = 1.2
const DEMO_STEP_COUNT: int = 6

const GROUP_DRIP: StringName = &"drip_emitter"
const GROUP_STALKER: StringName = &"stalker_step_emitter"

## Cue slot table: slot name -> {path, bus}. Paths are res:// only.
const CUES: Dictionary = {
	&"ambience_deep_water":
	{
		"path": "res://lost_souls/audio/ambience_deep_water.ogg",
		"bus": BUS_AMBIENCE,
	},
	&"drip":
	{
		"path": "res://lost_souls/audio/drip_01.ogg",
		"bus": BUS_AMBIENCE,
	},
	&"hull_groan":
	{
		"path": "res://lost_souls/audio/hull_groan_01.ogg",
		"bus": BUS_SFX,
	},
	&"stalker_step":
	{
		"path": "res://lost_souls/audio/stalker_step_01.ogg",
		"bus": BUS_SFX,
	},
	&"door_close":
	{
		"path": "res://lost_souls/audio/door_close_01.ogg",
		"bus": BUS_SFX,
	},
	&"door_bang":
	{
		"path": "res://lost_souls/audio/door_bang_01.ogg",
		"bus": BUS_SFX,
	},
}

var _running: bool = false
var _ending: bool = false
var _rng_drip: RandomNumberGenerator = RandomNumberGenerator.new()
var _rng_groan: RandomNumberGenerator = RandomNumberGenerator.new()
var _drip_timers: Dictionary = {}
var _groan_scheduled: bool = false
var _groan_left: float = 0.0
var _step_scheduled: bool = false
var _step_left: float = 0.0
var _stalker_speed: float = 0.0
var _demo_steps_left: int = -1
var _demo_fired: bool = false
# Emitter caches are untyped on purpose: the scene can free them, and a typed Array or var
# would reject the freed instance. Always test is_instance_valid() before use.
var _drip_emitters: Array = []
var _stalker_emitter: Variant = null
var _ambience_player: AudioStreamPlayer
var _groan_player: AudioStreamPlayer
var _warned: Dictionary = {}
var _play_counts: Dictionary = {}
var _fade_tween: Tween


func _ready() -> void:
	_ensure_buses()
	set_process(false)


func _process(delta: float) -> void:
	advance(delta)


## Ticks the drip and groan countdowns. Does nothing while idle or once the ending started.
## Timer contract: each due-callback returns the next countdown and it is stored unchanged.
func advance(delta: float) -> void:
	if not _running or _ending:
		return
	_tick_drips(delta)
	if _groan_scheduled:
		_groan_left = _tick(_groan_left, delta, _on_groan_due)
	if _step_scheduled:
		_step_left = _tick(_step_left, delta, _on_step_due)


## Returns the new countdown. When expired, returns the callback's value unchanged.
func _tick(left: float, delta: float, due: Callable) -> float:
	var remaining: float = left - delta
	if remaining > 0.0:
		return remaining
	return due.call() as float


## Ticks every drip timer. Freed emitters are pruned.
func _tick_drips(delta: float) -> void:
	for key: Variant in _drip_timers.keys():
		if not _is_live(key):
			_drip_timers.erase(key)
			continue
		var left: float = _drip_timers[key] as float
		_drip_timers[key] = _tick(left, delta, _on_drip_due.bind(key))


func _roll_interval(min_s: float, max_s: float, rng: RandomNumberGenerator) -> float:
	return AudioLogic.next_interval(min_s, max_s, rng.randf())


## Due-callback: plays one drip and returns the next countdown. Writes no timer field.
func _on_drip_due(emitter: Variant) -> float:
	_play_3d(&"drip", emitter)
	return _roll_interval(DRIP_MIN_S, DRIP_MAX_S, _rng_drip)


## Due-callback: plays the groan unless one is playing. Returns the next countdown.
func _on_groan_due() -> float:
	if _is_live(_groan_player) and not _groan_player.playing:
		_play_2d(&"hull_groan", _groan_player)
	return _roll_interval(GROAN_MIN_S, GROAN_MAX_S, _rng_groan)


## Starts the soundscape. Does nothing when already running or ending.
func start() -> void:
	if _running or _ending:
		return
	_ensure_buses()
	_ensure_players()
	_discover_emitters()
	_running = true
	_start_ambience()
	_schedule_drips()
	_schedule_groan()
	_schedule_step()
	set_process(true)


## Stops all scheduling and playback and drops the emitter caches.
func stop() -> void:
	_running = false
	_cancel_timers()
	_stop_players()
	_clear_emitter_caches()
	set_process(false)


## Returns to the idle state: no fade, no timers, default buses, fresh randomness.
func reset() -> void:
	_kill_fade()
	stop()
	_ending = false
	_stalker_speed = 0.0
	_demo_steps_left = -1
	_demo_fired = false
	_warned.clear()
	_play_counts.clear()
	_restore_buses()
	var master_index: int = AudioServer.get_bus_index(BUS_MASTER)
	AudioServer.set_bus_volume_db(master_index, DEFAULT_BUS_DB)
	_rng_drip.randomize()
	_rng_groan.randomize()


func is_running() -> bool:
	return _running


func is_ending() -> bool:
	return _ending


## Fades Ambience and SFX (never Master) to silence over duration seconds, then stops the
## players. Idempotent. Nothing is scheduled afterwards. reset() cancels it and restores.
func begin_ending_fade(duration: float) -> void:
	if _ending:
		return
	_ending = true
	_running = false
	_cancel_timers()
	set_process(false)
	_kill_fade()
	if duration <= 0.0:
		_set_fade_db(SILENT_DB)
		_stop_players()
		return
	var start_db: float = DEFAULT_BUS_DB
	var ambience_index: int = AudioServer.get_bus_index(BUS_AMBIENCE)
	if ambience_index != -1:
		start_db = AudioServer.get_bus_volume_db(ambience_index)
	_fade_tween = create_tween()
	_fade_tween.tween_method(_set_fade_db, start_db, SILENT_DB, duration)
	_fade_tween.finished.connect(_on_fade_finished)


## Applies one volume to both faded buses. Master is never touched.
func _set_fade_db(db: float) -> void:
	for bus_name: StringName in [BUS_AMBIENCE, BUS_SFX]:
		var index: int = AudioServer.get_bus_index(bus_name)
		if index != -1:
			AudioServer.set_bus_volume_db(index, db)


## Fade-finished callback. _stop_players() skips freed instances.
func _on_fade_finished() -> void:
	_stop_players()


## Sets the Master volume from a linear 0..1 value; 0 mutes. reset() restores Master to
## DEFAULT_BUS_DB, so a future quirk menu must re-apply the saved volume after reset().
func set_master_volume(linear: float) -> void:
	var clamped: float = clampf(linear, 0.0, 1.0)
	var index: int = AudioServer.get_bus_index(BUS_MASTER)
	if index == -1:
		return
	AudioServer.set_bus_volume_db(index, maxf(linear_to_db(clamped), SILENT_DB))


## Drip entries plus one for each scheduled groan or step countdown.
func scheduled_timer_count() -> int:
	return _drip_timers.size() + int(_groan_scheduled) + int(_step_scheduled)


## Sets Ambience and SFX to the default volume. Master is left untouched.
func _restore_buses() -> void:
	for bus_name: StringName in [BUS_AMBIENCE, BUS_SFX]:
		var index: int = AudioServer.get_bus_index(bus_name)
		if index != -1:
			AudioServer.set_bus_volume_db(index, DEFAULT_BUS_DB)


func _kill_fade() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null


## Untyped on purpose: a typed Object parameter rejects a freed instance before the body runs.
func _is_live(node: Variant) -> bool:
	return is_instance_valid(node)


## Creates the two 2D players once; reuses live ones so start() never stacks them.
func _ensure_players() -> void:
	if not _is_live(_ambience_player):
		_ambience_player = AudioStreamPlayer.new()
		_ambience_player.name = "AmbiencePlayer"
		_ambience_player.bus = BUS_AMBIENCE
		add_child(_ambience_player)
	if not _is_live(_groan_player):
		_groan_player = AudioStreamPlayer.new()
		_groan_player.name = "GroanPlayer"
		_groan_player.bus = BUS_SFX
		_groan_player.volume_db = GROAN_VOLUME_DB
		add_child(_groan_player)


## Finds emitters through groups, skipping freed instances.
func _discover_emitters() -> void:
	_clear_emitter_caches()
	for node: Node in get_tree().get_nodes_in_group(GROUP_DRIP):
		var drip: AudioStreamPlayer3D = node as AudioStreamPlayer3D
		if drip != null and _is_live(drip):
			_drip_emitters.append(drip)
	for node: Node in get_tree().get_nodes_in_group(GROUP_STALKER):
		var stalker: AudioStreamPlayer3D = node as AudioStreamPlayer3D
		if stalker != null and _is_live(stalker):
			_stalker_emitter = stalker
			break


func _clear_emitter_caches() -> void:
	_drip_emitters.clear()
	_stalker_emitter = null


## Clears every countdown flag and the per-emitter drip timers.
func _cancel_timers() -> void:
	_groan_scheduled = false
	_step_scheduled = false
	_drip_timers.clear()


## Stops the 2D players and every cached emitter, skipping freed instances.
func _stop_players() -> void:
	if _is_live(_ambience_player):
		_ambience_player.stop()
	if _is_live(_groan_player):
		_groan_player.stop()
	for drip in _drip_emitters:
		if _is_live(drip):
			(drip as AudioStreamPlayer3D).stop()
	if _is_live(_stalker_emitter):
		(_stalker_emitter as AudioStreamPlayer3D).stop()


## Starts the looping ambience once. Silent when the file is missing.
func _start_ambience() -> void:
	if not _is_live(_ambience_player) or _ambience_player.playing:
		return
	var stream: AudioStream = resolve_stream(&"ambience_deep_water")
	if stream == null:
		return
	if "loop" in stream:
		stream.set("loop", true)
	_ambience_player.stream = stream
	_ambience_player.bus = BUS_AMBIENCE
	_ambience_player.play()


## Loads a cue only when the path exists. Returns null for an empty or missing path.
func _load_cue(path: String) -> AudioStream:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var stream: AudioStream = load(path) as AudioStream
	return stream


## Loads a cue and records one warning for the slot when it is missing.
func _resolve_path(slot: StringName, path: String) -> AudioStream:
	var stream: AudioStream = _load_cue(path)
	if stream == null:
		_warn_once(slot, "AudioManager: missing audio file for slot '%s' (%s)" % [slot, path])
	return stream


## Resolves a slot name to its stream. Unknown slots warn once and return null.
func resolve_stream(slot: StringName) -> AudioStream:
	if not CUES.has(slot):
		_warn_once(slot, "AudioManager: unknown cue slot '%s'" % slot)
		return null
	var entry: Dictionary = CUES[slot]
	var path: String = entry["path"]
	return _resolve_path(slot, path)


func has_warned(slot: StringName) -> bool:
	return _warned.has(slot)


func play_count(slot: StringName) -> int:
	return int(_play_counts.get(slot, 0))


## Warns at most once per slot until reset() clears the record.
func _warn_once(slot: StringName, message: String) -> void:
	if _warned.has(slot):
		return
	_warned[slot] = true
	push_warning(message)


## Number of live positional emitters currently playing.
func _positional_playing() -> int:
	var count: int = 0
	for drip in _drip_emitters:
		if _is_live(drip) and (drip as AudioStreamPlayer3D).playing:
			count += 1
	if _is_live(_stalker_emitter) and (_stalker_emitter as AudioStreamPlayer3D).playing:
		count += 1
	return count


## Plays a slot on a positional emitter when it is live and under the players cap.
func _play_3d(slot: StringName, target: Variant) -> void:
	if not _is_live(target) or _positional_playing() >= MAX_POSITIONAL_PLAYERS:
		return
	var emitter: AudioStreamPlayer3D = target as AudioStreamPlayer3D
	var stream: AudioStream = resolve_stream(slot)
	if stream == null:
		return
	var entry: Dictionary = CUES[slot]
	emitter.stream = stream
	emitter.bus = entry["bus"]
	emitter.play()
	_play_counts[slot] = play_count(slot) + 1


## Plays a slot on a 2D player when it is live.
func _play_2d(slot: StringName, player: AudioStreamPlayer) -> void:
	if not _is_live(player):
		return
	var stream: AudioStream = resolve_stream(slot)
	if stream == null:
		return
	var entry: Dictionary = CUES[slot]
	player.stream = stream
	player.bus = entry["bus"]
	player.play()
	_play_counts[slot] = play_count(slot) + 1


## Rolls one drip countdown per live cached emitter.
func _schedule_drips() -> void:
	_drip_timers.clear()
	for emitter in _drip_emitters:
		if _is_live(emitter):
			_drip_timers[emitter] = _roll_interval(DRIP_MIN_S, DRIP_MAX_S, _rng_drip)


## Schedules the first hull groan.
func _schedule_groan() -> void:
	_groan_scheduled = true
	_groan_left = _roll_interval(GROAN_MIN_S, GROAN_MAX_S, _rng_groan)


## Stores the first footstep countdown. Clears the flag when nothing should be scheduled.
func _schedule_step() -> void:
	_step_left = _next_step_countdown()


## Returns the seconds to the next step and sets the scheduled flag from it.
## Returns 0.0 (flag cleared) while idle, ending, or at speed 0. Writes no countdown field.
func _next_step_countdown() -> float:
	var seconds: float = 0.0
	if _running and not _ending:
		seconds = AudioLogic.step_interval(_stalker_speed, STEP_STRIDE_M, STEP_MIN_S, STEP_MAX_S)
	_step_scheduled = seconds > 0.0
	return seconds


## Due-callback: plays one step and returns the next countdown. A bounded demo that reaches
## zero steps zeroes the speed, so the returned 0.0 comes with a cleared scheduled flag.
func _on_step_due() -> float:
	_play_3d(&"stalker_step", _stalker_emitter)
	if _demo_steps_left > 0:
		_demo_steps_left -= 1
		if _demo_steps_left == 0:
			_stalker_speed = 0.0
			_demo_steps_left = -1
	return _next_step_countdown()


## Sets the stalker speed in m/s. Zero or less cancels the footsteps. Unlimited steps.
func set_stalker_speed(speed: float) -> void:
	_stalker_speed = maxf(speed, 0.0)
	_demo_steps_left = -1
	_schedule_step()


func get_stalker_speed() -> float:
	return _stalker_speed


## One-time scripted moment: a bounded run of footsteps. Returns false without latching
## while idle, stopped or ending, and on every call after the first successful one.
func play_stalker_demo() -> bool:
	if not _running or _ending or _demo_fired:
		return false
	_demo_fired = true
	_stalker_speed = DEMO_SPEED
	_demo_steps_left = DEMO_STEP_COUNT
	_schedule_step()
	return true


## Plays the door shutting on a positional emitter. The parameter is untyped on purpose: a
## freed instance cannot be passed to a Node or Object parameter, so _play_3d guards it.
func play_door_close(emitter: Variant) -> void:
	_play_3d(&"door_close", emitter)


## Plays the stalker hitting the door from the other side. Same rules as play_door_close.
func play_door_bang(emitter: Variant) -> void:
	_play_3d(&"door_bang", emitter)


## Plays the hull groan now (the prologue asks for it during the roll). Returns false, and plays nothing,
## while idle or ending, when the player node is gone or when the cue file is missing.
func play_hull_groan() -> bool:
	if not _running or _ending or not _is_live(_groan_player):
		return false
	var before: int = play_count(&"hull_groan")
	_play_2d(&"hull_groan", _groan_player)
	return play_count(&"hull_groan") > before


## Creates Ambience and SFX (sending to Master) only when missing. Adds no effect.
func _ensure_buses() -> void:
	for bus_name: StringName in [BUS_AMBIENCE, BUS_SFX]:
		if AudioServer.get_bus_index(bus_name) != -1:
			continue
		AudioServer.add_bus()
		var index: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, BUS_MASTER)
