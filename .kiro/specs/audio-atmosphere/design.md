# Design Document

## Overview

The `audio-atmosphere` feature gives the finished Day 1 level of *Atlantis: Lost Souls* a soundscape: a looping deep-water bed, positioned water drips in the corridors, irregular hull groans, and the heavy footsteps of the stalker. The player is a ghost and makes no sound. The ship stays quiet except for water and metal, so when the player hears a footstep it is never their own. The silence between sounds is the scare.

Following the house pattern of `GameStateLogic` and `FlashlightMath`, every timing decision is a pure function in `AudioLogic` (`next_interval`, `step_interval`) that gdUnit4 proves before any scene uses it. A thin `AudioManager` autoload (the second and last autoload allowed by steering) owns the buses, the players, every timer, and the ending fade, and delegates all interval math to `AudioLogic`. Emitters in the level are passive `AudioStreamPlayer3D` nodes found through groups. The shipped build has all four CC0 `.ogg` files in `game/lost_souls/audio/` (credited in `CREDITS.md`). Every cue still degrades to a silent no-op when its file is missing, so the game runs silently only if a file is missing.

All new code lives under `game/lost_souls/` and `game/tests/`. Nothing is created or modified under `game/addons/ps1_resurrect/`, and `player.gd` and `flashlight.gd` are not edited.

### Key design decisions

1. **Pure `AudioLogic` plus a thin `AudioManager`, split like `GameStateLogic` and `GameState`.** `AudioLogic` is `class_name AudioLogic extends RefCounted` with static functions that read only their parameters. `AudioManager` is `extends Node` with no `class_name` (a `class_name` equal to the autoload name fails with "Class hides an autoload singleton"). The autoload holds mutable state and calls the pure functions; it never computes an interval inline (Req 1.4).
2. **Script path `game/lost_souls/audio/audio_manager.gd`.** Requirement 1.1 fixes this path. It also fits `structure.md`, which lists `audio/` under `lost_souls/` as the home of audio code and assets. `GameState` sits at the `lost_souls/` root because it is not tied to one subsystem. `AudioManager` and `AudioLogic` live beside the `.ogg` files they play.
3. **AudioManager owns every timer and runs them by `delta`.** Drip, groan and footstep timers are float countdowns advanced in one `advance(delta)` function, called from `_process` only while running. This follows the steering rule "use delta for any timer", needs no `SceneTreeTimer` (which cannot be cancelled cleanly), and lets tests drive time deterministically by calling `advance()` directly. `scheduled_timer_count()` reports how many countdowns are live, which makes "nothing scheduled" a direct assertion. Each groan and step countdown has a separate `_scheduled` flag, and the timer contract (see [Timer contract](#timer-contract)) makes the due-callback return the next countdown so an expired timer can never keep firing.
4. **Passive emitters discovered by group, cached at `start()`.** Drips are `AudioStreamPlayer3D` nodes in group `drip_emitter`. The stalker emitter is one `AudioStreamPlayer3D` in group `stalker_step_emitter`. They have no script and no timer. Discovery runs once in `start()`, so there is no group lookup per step or per frame.
5. **The stalker footstep demo is a one-time scripted moment (user decision).** When the Player first enters a small `AtriumTrigger` Area3D at the Atrium entrance, six heavy steps play from the `StalkerPlaceholder` position, then stop. It fires once per run (latched, cleared by `reset()`). It drives the same passive `stalker_step_emitter` and the same `AudioLogic.step_interval` cadence a future stalker will use. It is not a debug key and adds no Input Map action.
6. **Buses are created in code.** `Master` exists already. `_ready` adds `Ambience` and `SFX` if missing, both sending to `Master`. No bus layout resource, so there is nothing to keep in sync, and creating twice cannot duplicate a bus. No bus has an effect.
7. **Randomized generators.** AudioManager holds one `RandomNumberGenerator` for drips and one for groans. `reset()` calls `randomize()` on both, so every run drips and groans differently. Rolls come from `randf()`. Two drip emitters draw different rolls from the same generator, so they do not drip in lockstep (Req 5.5). The `AudioLogic` property tests keep the fixed fuzzer seed 42, because they use gdUnit4 fuzzers and never touch these generators. The smoke tests assert bounds and counts only, never an exact interval or a random sequence.
8. **No ducking, no player swish.** Both are optional and both stay off. `AudioLogic` has no ducking function, which satisfies Req 9.12 vacuously.

### Why silence is the scare

The pillar is "atmosphere over action". A horror game with constant noise gives the player nothing to listen for. Here the bed is low, drips arrive every 4 to 10 s from known places, and groans arrive every 20 to 60 s. Gaps of silence between them are long enough that a footstep from the dark stands out. The Player makes no footsteps, and `Player.footstep` stays unconnected (Req 8).

### Web constraints (background)

The single-threaded web export plays audio with Sample playback by default, and audio bus effects are not supported there. Consequences for this design:

- Every effect (pitch-down, reverb, EQ) is baked into the `.ogg` offline. Buses carry volume and mute only.
- Cue files are checked with `ResourceLoader.exists(path)` before `load(path)`. `FileAccess` is never used, because an exported build remaps imported `.ogg` files and the source path does not exist on disk.
- Browsers hold audio until the first user gesture. `start()` is called in the scene `_ready`; playback requested before the gesture raises no error, and the browser starts it after the first click (the existing click-to-capture is that gesture). This is the "start the players and tolerate the hold" option of Req 12.1.
- Risk to verify in the web build: Sample playback may treat 3D spatialization more coarsely than stream playback. If drips do not pan, set `playback_type` on the emitters to stream playback. See [Manual check](#manual-eye-and-ear-check).

References: [Godot audio streams](https://docs.godotengine.org/en/4.4/tutorials/audio/audio_streams.html), [audio buses](https://docs.godotengine.org/en/4.4/tutorials/audio/audio_buses.html), [web export progress report for 4.3](https://godotengine.org/article/progress-report-web-export-in-4-3/).

## Architecture

### Lifecycle

```mermaid
stateDiagram-v2
    [*] --> Idle : _ready (buses only)
    Idle --> Running : start()
    Running --> Idle : stop() / reset()
    Running --> Ending : begin_ending_fade(duration)
    Ending --> Idle : reset()
    Idle --> Idle : reset() (idempotent)
```

- **Idle**: no timer, no playing player, buses at default volume. Initial state and state after `reset()`.
- **Running**: `_process` advances timers and the ambience loop plays.
- **Ending**: timers cancelled, a tween fades `Ambience` and `SFX` to silent. `start()` is refused until `reset()`.

### Where audio sits in the Day 1 scene

```
/root
├─ GameState (autoload)
├─ AudioManager (autoload, NEW)                      ← owns timers, buses, ambience + groan players
│  ├─ AmbiencePlayer (AudioStreamPlayer, created in start())
│  └─ GroanPlayer    (AudioStreamPlayer, created in start(), volume_db GROAN_VOLUME_DB)
└─ Day1Scene (Control, day1_scene.gd)                ← 3 small edits (see Level wiring)
   └─ PS1Viewport → SubViewportA (content_root())
      └─ ShipInterior (day1_level.tscn)
         ├─ AudioEmitters (Node3D, NEW)
         │  ├─ Drip_CorridorA   AudioStreamPlayer3D  group drip_emitter
         │  ├─ Drip_CorridorB1  AudioStreamPlayer3D  group drip_emitter
         │  ├─ Drip_CorridorB2  AudioStreamPlayer3D  group drip_emitter
         │  └─ Drip_CorridorC   AudioStreamPlayer3D  group drip_emitter
         ├─ AtriumTrigger (Area3D, NEW)               group atrium_trigger
         │  └─ AtriumTriggerShape (CollisionShape3D)
         └─ StalkerPlaceholder (Marker3D, existing, inert)
            └─ StalkerStepEmitter AudioStreamPlayer3D (NEW) group stalker_step_emitter
```

The groan player uses `GROAN_VOLUME_DB` (-10 dB) because the groan peaked at about -1.3 dBFS and sat about 20 dB over the ambience in the user's headphone check; the SFX bus is untouched because the stalker steps share it.

### Per-frame flow

```mermaid
flowchart TD
  proc["_process(delta)"] --> adv["advance(delta)"]
  adv -->|not running| stop1["return"]
  adv --> d["tick drips: each emitter countdown -= delta"]
  adv --> g["tick groan countdown"]
  adv --> s["tick step countdown"]
  d -->|expired| pd["play drip on emitter\nreschedule: AudioLogic.next_interval(DRIP_MIN_S, DRIP_MAX_S, rng.randf())"]
  g -->|expired| pg["play groan if GroanPlayer idle\nreschedule: AudioLogic.next_interval(GROAN_MIN_S, GROAN_MAX_S, rng.randf())"]
  s -->|expired| ps["play step on StalkerStepEmitter\nreschedule: AudioLogic.step_interval(speed, STRIDE_M, STEP_MIN_S, STEP_MAX_S)"]
```

### Scripted footstep moment

```mermaid
sequenceDiagram
    participant P as Player
    participant T as AtriumTrigger
    participant S as Day1Scene
    participant A as AudioManager
    P->>T: body_entered (first time into Atrium)
    T->>S: signal
    S->>A: play_stalker_demo()
    A->>A: latch _demo_fired, speed = DEMO_SPEED, 6 steps
    loop every AudioLogic.step_interval seconds
        A->>A: play stalker_step on StalkerStepEmitter
    end
    A->>A: after 6th step: speed = 0, no more steps
    Note over P,A: Walking back and forth never replays it until reset()
```

## Components and Interfaces

### `AudioLogic` pure module: `game/lost_souls/audio/audio_logic.gd`

`class_name AudioLogic extends RefCounted`. Static, fully typed, reads only its parameters (Req 9.10).

```gdscript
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
```

Notes on the formulas:

- `next_interval` returns the exact bound at roll 0 and roll 1 through the two early returns, because `lo + (hi - lo) * 1.0` can differ from `hi` by one rounding step. For `0 < r < 1` the value is `lo + (hi - lo) * r`, which is monotonic in `r` for `hi >= lo` (multiplication and addition by a non-negative amount are monotonic in floating point), and the final `clampf` keeps rounding inside the bounds. Equal bounds give `lo` for every roll.
- Swapping with `minf`/`maxf` makes `next_interval(a, b, r) == next_interval(b, a, r)` exact, because both calls compute the same `lo` and `hi`.
- A speed so small that `stride_m / speed` overflows to infinity is clamped to `hi`.
- Locals are explicitly typed (`: float`) so no Variant inference occurs. Both functions are under 15 lines.

### `AudioManager` autoload: `game/lost_souls/audio/audio_manager.gd`

Registered in `project.godot` as `AudioManager="*res://lost_souls/audio/audio_manager.gd"` under `[autoload]`, after `GameState`. `extends Node`, no `class_name`.

#### Constants

```gdscript
extends Node
## Thin audio singleton. Owns the buses, the players, every timer and the ending fade.
## Delegates every interval and cadence rule to AudioLogic. Idle until start().
## No class_name: it would clash with the autoload name.

const BUS_MASTER: StringName = &"Master"
const BUS_AMBIENCE: StringName = &"Ambience"
const BUS_SFX: StringName = &"SFX"
const DEFAULT_BUS_DB: float = 0.0   # every bus rests at 0 dB; per-cue level is set in the .ogg
const SILENT_DB: float = -80.0

const MAX_POSITIONAL_PLAYERS: int = 6   # cap on AudioStreamPlayer3D playing or placed (Req 12.3)

const DRIP_MIN_S: float = 4.0
const DRIP_MAX_S: float = 10.0
const GROAN_MIN_S: float = 20.0
const GROAN_MAX_S: float = 60.0
const STEP_STRIDE_M: float = 1.6    # metres per stalker stride
const STEP_MIN_S: float = 0.4       # fastest cadence
const STEP_MAX_S: float = 2.0       # slowest cadence
const DEMO_SPEED: float = 1.2       # m/s; cadence 1.6 / 1.2 = about 1.33 s per step
const DEMO_STEP_COUNT: int = 6      # about 8 s of footsteps, then silence

const GROUP_DRIP: StringName = &"drip_emitter"
const GROUP_STALKER: StringName = &"stalker_step_emitter"

## Cue_Registry: slot name -> {path, bus}. Paths are res:// only (Req 3.9).
const CUES: Dictionary = {
	&"ambience_deep_water": {"path": "res://lost_souls/audio/ambience_deep_water.ogg", "bus": &"Ambience"},
	&"drip": {"path": "res://lost_souls/audio/drip_01.ogg", "bus": &"Ambience"},
	&"hull_groan": {"path": "res://lost_souls/audio/hull_groan_01.ogg", "bus": &"SFX"},
	&"stalker_step": {"path": "res://lost_souls/audio/stalker_step_01.ogg", "bus": &"SFX"},
}
```

`DRIP_MAX_S` (10) is below `GROAN_MIN_S` (20), so groans are always rarer than drips (Req 6.2). `ENDING_FADE_SECONDS` is deliberately absent: the fade duration is a parameter supplied by the caller.

#### State

```gdscript
var _running: bool = false
var _ending: bool = false
var _rng_drip: RandomNumberGenerator = RandomNumberGenerator.new()
var _rng_groan: RandomNumberGenerator = RandomNumberGenerator.new()
var _drip_timers: Dictionary = {}          # AudioStreamPlayer3D -> float seconds remaining
var _groan_scheduled: bool = false         # explicit flag: "not scheduled" is never a magic number
var _groan_left: float = 0.0               # seconds remaining; meaningful only while scheduled
var _step_scheduled: bool = false
var _step_left: float = 0.0
var _stalker_speed: float = 0.0
var _demo_steps_left: int = -1             # -1 = unlimited (future stalker); >= 0 = scripted demo
var _demo_fired: bool = false
var _drip_emitters: Array[AudioStreamPlayer3D] = []
var _stalker_emitter: AudioStreamPlayer3D
var _ambience_player: AudioStreamPlayer
var _groan_player: AudioStreamPlayer
var _warned: Dictionary = {}               # StringName slot -> true; the once-per-slot warning set
var _play_counts: Dictionary = {}          # StringName slot -> int; play requests, counted even when silent
var _fade_tween: Tween
```

#### Public API

```gdscript
## Lifecycle
func start() -> void                        # Idle -> Running; refused while ending
func stop() -> void                         # cancel timers, stop players, schedule nothing
func reset() -> void                        # back to Idle with buses restored (idempotent)
func is_running() -> bool
func scheduled_timer_count() -> int         # live drip + groan + step countdowns
func advance(delta: float) -> void          # drives all timers; _process calls it

## Stalker footsteps
func set_stalker_speed(speed: float) -> void    # for the future stalker; 0 = no steps
func get_stalker_speed() -> float
func play_stalker_demo() -> bool                # the one-time scripted moment; true if it fired

## Ending and mixer
func begin_ending_fade(duration: float) -> void # Ambience + SFX to silent; Master untouched
func is_ending() -> bool
func set_master_volume(linear: float) -> void   # clamp to [0, 1], applied to Master

## Cues and diagnostics
func resolve_stream(slot: StringName) -> AudioStream   # null when missing; warns once per slot
func has_warned(slot: StringName) -> bool
func play_count(slot: StringName) -> int
```

Behaviour of each function (every function below is under 40 lines; the longest, `start()`, is a sequence of calls to helpers):

```gdscript
func _ready() -> void:
	_ensure_buses()          # creates Ambience and SFX only; no timer, no playback
	set_process(false)       # Idle: _process is off until start()


func _process(delta: float) -> void:
	advance(delta)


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


func stop() -> void:
	_running = false
	_cancel_timers()
	_stop_players()
	set_process(false)


func reset() -> void:
	_kill_fade()
	stop()
	_ending = false
	_stalker_speed = 0.0
	_demo_steps_left = -1
	_demo_fired = false
	_warned.clear()
	_play_counts.clear()
	_restore_buses()                            # Ambience and SFX; defined with the lifecycle
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS_MASTER), DEFAULT_BUS_DB)
	_rng_drip.randomize()                       # each run varies (see decision 7)
	_rng_groan.randomize()
```

`reset()` called twice leaves the same observable Idle state, because every line assigns a fixed value, clears a collection, or re-randomizes a generator that no Idle assertion reads (Req 2.8). `stop()` is safe when already stopped. `stop()` also clears the emitter caches (`_drip_emitters`, `_drip_timers`, `_stalker_emitter`) so a stale reference to a freed node cannot be used, and `start()` re-discovers the emitters through the groups:

```gdscript
func stop() -> void:
	_running = false
	_cancel_timers()                            # clears flags and _drip_timers
	_stop_players()                             # skips freed instances
	_clear_emitter_caches()                     # _drip_emitters.clear(); _stalker_emitter = null
	set_process(false)
```

#### Timer contract

The groan and step countdowns each have a field (`_groan_left`, `_step_left`) and a separate scheduled flag (`_groan_scheduled`, `_step_scheduled`). "Not scheduled" is the flag being false, never a special countdown value, so "not scheduled" and "expired" cannot be confused. `scheduled_timer_count()` counts the flags that are true plus the live drip entries.

`_tick` advances one countdown. When the countdown expires it calls the due-callback, and **the callback returns the next countdown value**. `_tick` returns exactly that value and the caller stores it. `_tick` and `advance` never write the countdown field again afterwards, and the callbacks never write the countdown field themselves, so a callback cannot be overwritten by `_tick` and an expired timer cannot stay at or below zero while still scheduled. A callback that ends the timer sets its scheduled flag to false and returns 0.0, which is then ignored.

```gdscript
func advance(delta: float) -> void:
	if not _running:
		return
	_tick_drips(delta)
	if _groan_scheduled:
		_groan_left = _tick(_groan_left, delta, _on_groan_due)
	if _step_scheduled:
		_step_left = _tick(_step_left, delta, _on_step_due)


## Returns the new countdown. The callback's return value is stored by the caller unchanged.
func _tick(left: float, delta: float, due: Callable) -> float:
	var remaining: float = left - delta
	if remaining > 0.0:
		return remaining
	return due.call() as float
```

Every callback that keeps its timer scheduled returns a value greater than 0 (`next_interval` and `step_interval` bounds are positive constants), so the next `advance` does not fire it again. The scripted demo relies on this: after the sixth step `_on_step_due` clears `_step_scheduled`, so no further step plays and `scheduled_timer_count()` drops.

**Drips**

```gdscript
func _schedule_drips() -> void:
	_drip_timers.clear()
	for emitter: AudioStreamPlayer3D in _drip_emitters:
		_drip_timers[emitter] = _roll_interval(DRIP_MIN_S, DRIP_MAX_S, _rng_drip)


func _tick_drips(delta: float) -> void:
	for emitter: Variant in _drip_timers.keys():
		if not is_instance_valid(emitter):
			_drip_timers.erase(emitter)         # scene freed or reloaded: prune
			continue
		var left: float = (_drip_timers[emitter] as float) - delta
		if left <= 0.0:
			_play_3d(&"drip", emitter as AudioStreamPlayer3D)
			left = _roll_interval(DRIP_MIN_S, DRIP_MAX_S, _rng_drip)
		_drip_timers[emitter] = left


func _roll_interval(min_s: float, max_s: float, rng: RandomNumberGenerator) -> float:
	return AudioLogic.next_interval(min_s, max_s, rng.randf())
```

The timer is rescheduled even when the cue is missing (Req 5.7). With no emitters, `_drip_timers` is empty and nothing happens (Req 5.8).

**Groans**

```gdscript
func _schedule_groan() -> void:
	_groan_scheduled = true
	_groan_left = _roll_interval(GROAN_MIN_S, GROAN_MAX_S, _rng_groan)


## Returns the next countdown. Does not write _groan_left (see Timer contract).
func _on_groan_due() -> float:
	if is_instance_valid(_groan_player) and not _groan_player.playing:   # never overlap (Req 6.3)
		_play_2d(&"hull_groan", _groan_player)
	return _roll_interval(GROAN_MIN_S, GROAN_MAX_S, _rng_groan)
```

**Stalker footsteps**

```gdscript
func set_stalker_speed(speed: float) -> void:
	_stalker_speed = maxf(speed, 0.0)
	_demo_steps_left = -1                       # a real stalker drives it: unlimited steps
	_schedule_step()


func play_stalker_demo() -> bool:
	if not _running or _demo_fired:
		return false
	_demo_fired = true
	_demo_steps_left = DEMO_STEP_COUNT
	_stalker_speed = DEMO_SPEED
	_schedule_step()
	return true


## Called outside a tick (start, set_stalker_speed, play_stalker_demo). Sets flag and field.
func _schedule_step() -> void:
	_step_left = _next_step_countdown()


## Sets _step_scheduled and returns the countdown. Writes no countdown field itself.
func _next_step_countdown() -> float:
	var seconds: float = 0.0
	if _running:
		seconds = AudioLogic.step_interval(_stalker_speed, STEP_STRIDE_M, STEP_MIN_S, STEP_MAX_S)
	_step_scheduled = seconds > 0.0
	return seconds


## Due-callback: returns the next countdown. Does not write _step_left (see Timer contract).
func _on_step_due() -> float:
	_play_3d(&"stalker_step", _stalker_emitter)
	if _demo_steps_left > 0:
		_demo_steps_left -= 1
		if _demo_steps_left == 0:
			_stalker_speed = 0.0                # demo over: next countdown unschedules
	return _next_step_countdown()
```

- `play_stalker_demo()` returns `false` and does not latch while Idle, stopped or ending, so Req 7.7 holds and a press before `start()` cannot burn the one-time moment.
- The step plays from `_stalker_emitter`, a node under `StalkerPlaceholder`. A 3D player follows its parent's transform, so the next step plays from the new position when the parent moves (Req 7.5).
- When `_stalker_speed` is 0, `step_interval` returns `0.0`, `_next_step_countdown` clears `_step_scheduled`, and no step plays (Req 7.4).
- `set_stalker_speed()` is the only function a future stalker needs to call (Req 7.2).

**Cues and the player cap**

```gdscript
func resolve_stream(slot: StringName) -> AudioStream:
	if not CUES.has(slot):
		_warn_once(slot, "unknown cue slot '%s'" % slot)
		return null
	return _resolve_path(slot, (CUES[slot] as Dictionary)["path"] as String)


## Resolves one path for a slot. A missing file returns null and records one warning for the slot.
## Test-visible so the missing-file path can be driven with a path that can never exist.
func _resolve_path(slot: StringName, path: String) -> AudioStream:
	var stream: AudioStream = _load_cue(path)
	if stream == null:
		_warn_once(slot, "cue '%s' has no file at %s" % [slot, path])
	return stream


## Returns null when the resource does not exist, otherwise the loaded stream.
## load() is called only after ResourceLoader.exists() returned true. Logs no error.
func _load_cue(path: String) -> AudioStream:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as AudioStream


func _warn_once(slot: StringName, message: String) -> void:
	if _warned.has(slot):
		return
	_warned[slot] = true
	push_warning("AudioManager: " + message)


func _play_3d(slot: StringName, emitter: AudioStreamPlayer3D) -> void:
	_play_counts[slot] = play_count(slot) + 1
	if not is_instance_valid(emitter) or _positional_playing() >= MAX_POSITIONAL_PLAYERS:
		return
	var stream: AudioStream = resolve_stream(slot)
	if stream == null:
		return
	emitter.stream = stream
	emitter.bus = (CUES[slot] as Dictionary)["bus"] as StringName
	emitter.play()


func _play_2d(slot: StringName, player: AudioStreamPlayer) -> void:
	_play_counts[slot] = play_count(slot) + 1
	var stream: AudioStream = resolve_stream(slot)
	if stream == null:
		return
	player.stream = stream
	player.bus = (CUES[slot] as Dictionary)["bus"] as StringName
	player.play()
```

- The cap of 6 is enforced two ways. **Statically**: the level holds 5 positional players (see [budget](#player-budget)), checked by the smoke test. **At run time**: `_positional_playing()` counts how many cached 3D emitters report `playing`, and `_play_3d` skips a new play at 6 or more. The guard protects against a future level adding emitters without checking the budget.
- `_play_counts` counts requests, not audible plays, so tests can verify scheduling whether or not a file loads.
- Unknown and missing slots warn once each and never raise (Req 3.6 to 3.8). `push_warning` is not a gdUnit4 failure; `push_error` would be.

**Ambience**

```gdscript
func _start_ambience() -> void:
	if _ambience_player.playing:
		return                                  # already playing: start no second instance (Req 4.4)
	var stream: AudioStream = resolve_stream(&"ambience_deep_water")
	if stream == null:
		return                                  # silent run, no error (Req 4.5)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true   # intentional backup; the import setting is the primary
	_ambience_player.stream = stream
	_ambience_player.bus = BUS_AMBIENCE
	_ambience_player.play()
```

**Ending fade and buses**

```gdscript
func begin_ending_fade(duration: float) -> void:
	if _ending:
		return                                  # idempotent
	_ending = true
	_running = false
	_cancel_timers()                            # no new drip, groan or step from here on
	set_process(false)
	_kill_fade()
	if duration <= 0.0:
		_set_fade_db(SILENT_DB)
		_stop_players()
		return
	var from_db: float = AudioServer.get_bus_volume_db(AudioServer.get_bus_index(BUS_AMBIENCE))
	_fade_tween = create_tween()
	_fade_tween.tween_method(_set_fade_db, from_db, SILENT_DB, duration)
	_fade_tween.finished.connect(_stop_players)  # silent already; stop the loop so it stops decoding


func _set_fade_db(db: float) -> void:
	for bus_name: StringName in [BUS_AMBIENCE, BUS_SFX]:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus_name), db)


func _restore_buses() -> void:
	for bus_name: StringName in [BUS_AMBIENCE, BUS_SFX]:   # Master is restored by reset() itself
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus_name), DEFAULT_BUS_DB)


func _kill_fade() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null


func _ensure_buses() -> void:
	for bus_name: StringName in [BUS_AMBIENCE, BUS_SFX]:
		if AudioServer.get_bus_index(bus_name) != -1:
			continue                            # never duplicate a bus (Req 12.8)
		AudioServer.add_bus()
		var index: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, BUS_MASTER)


func set_master_volume(linear: float) -> void:
	var clamped: float = clampf(linear, 0.0, 1.0)
	var db: float = maxf(linear_to_db(clamped), SILENT_DB)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS_MASTER), db)
```

- The fade is linear in decibels from the current `Ambience` volume to `SILENT_DB` over `duration`. Both buses move together. `Master` is never touched by the fade (Req 11.1).
- The duration is the argument. AudioManager contains no copy of `3.0`; the only place the value is written is `Day1Hud.ENDING_FADE_SECONDS` (Req 11.2, 11.3).
- `DEFAULT_BUS_DB` is the stored default each bus is restored to. Because `reset()` always runs `_restore_buses()`, a restart after the ending (or Enter pressed mid-fade) starts at full volume (Req 11.5, 11.8).
- A missing ambience file makes the fade tween over buses with nothing playing, so it finishes silently with no error (Req 11.9).
- `_stop_players()` stops `_ambience_player` and `_groan_player` and every cached emitter, skipping any instance for which `is_instance_valid()` is false. After `reset()` + `start()` the ambience restarts from the beginning (Req 11.5, 11.6).
- The fade tween's `finished` signal calls `_stop_players()`. That can run after `get_tree().reload_current_scene()` freed the level's emitters while the autoload survived, so the same `is_instance_valid()` guard is required there. `reset()` kills the tween first, so a reload through `_bind_audio()` never reaches a stale `finished`.
- Players are created in `_ensure_players()` (`AudioStreamPlayer.new()`, `add_child`), once, on first `start()`. `_ready` creates no players (Req 2.1).

**Emitter discovery**

```gdscript
func _discover_emitters() -> void:
	_drip_emitters.clear()
	for node: Node in get_tree().get_nodes_in_group(GROUP_DRIP):
		if _is_live(node) and node is AudioStreamPlayer3D:
			_drip_emitters.append(node as AudioStreamPlayer3D)
	_stalker_emitter = null
	for node: Node in get_tree().get_nodes_in_group(GROUP_STALKER):
		if _is_live(node) and node is AudioStreamPlayer3D:
			_stalker_emitter = node as AudioStreamPlayer3D
			break


func _is_live(node: Node) -> bool:
	return is_instance_valid(node) and node.is_inside_tree() and not node.is_queued_for_deletion()
```

`_drip_emitters` is the private cache declared with the state above. The liveness check skips emitters of a scene that is being replaced during `reload_current_scene()`, so a reload cannot pick up the old level's nodes.

**Freed-emitter guards (after a scene reload)**

After `get_tree().reload_current_scene()` the cached drip and stalker emitters are freed while the autoload survives. These rules apply:

```gdscript
func _stop_players() -> void:
	for player: Variant in [_ambience_player, _groan_player, _stalker_emitter] + _drip_emitters:
		if is_instance_valid(player):
			(player as Node).call("stop")      # AudioStreamPlayer and AudioStreamPlayer3D both have stop()


func _positional_playing() -> int:
	var count: int = 0
	for emitter: Variant in _drip_emitters + [_stalker_emitter]:
		if is_instance_valid(emitter) and (emitter as AudioStreamPlayer3D).playing:
			count += 1
	return count


func _clear_emitter_caches() -> void:
	_drip_emitters.clear()
	_stalker_emitter = null
```

- `_stop_players()` (called from `reset()`, `stop()` and the fade tween's `finished`) and `_positional_playing()` skip invalid instances.
- `stop()` and `reset()` clear the emitter caches (`_drip_emitters`, `_drip_timers`, `_stalker_emitter`) so a stale reference cannot be used.
- `start()` re-discovers the emitters through the groups, so the reloaded level's new nodes are cached.
- `_cancel_timers()` clears both scheduled flags and `_drip_timers`.

### Level wiring: `day1_level.tscn`

Only audio nodes are added. No geometry, collision or material changes (Req 5.2, 13.8). Corridor interior is z -1.2 to 1.2, floor top at y 0, ceiling underside at y 3.0.

| Node | Type | Parent | Position (parent space) | Groups | Settings |
|---|---|---|---|---|---|
| `AudioEmitters` | `Node3D` | `ShipInterior` | (0, 0, 0) | none | grouping node only |
| `Drip_CorridorA` | `AudioStreamPlayer3D` | `AudioEmitters` | (5.0, 2.7, -0.8) | `drip_emitter` | `max_distance` 14, `unit_size` 2, `bus` Ambience |
| `Drip_CorridorB1` | `AudioStreamPlayer3D` | `AudioEmitters` | (31.0, 2.7, 0.8) | `drip_emitter` | same |
| `Drip_CorridorB2` | `AudioStreamPlayer3D` | `AudioEmitters` | (44.0, 2.7, -0.8) | `drip_emitter` | same |
| `Drip_CorridorC` | `AudioStreamPlayer3D` | `AudioEmitters` | (68.0, 2.7, 0.8) | `drip_emitter` | same |
| `AtriumTrigger` | `Area3D` | `ShipInterior` | (16.0, 1.5, 0.0) | `atrium_trigger` | `collision_layer` 0, `collision_mask` 1, `monitoring` true, `monitorable` false |
| `AtriumTriggerShape` | `CollisionShape3D` | `AtriumTrigger` | (0, 0, 0) | none | `BoxShape3D` size (2.0, 3.0, 2.4) |
| `StalkerStepEmitter` | `AudioStreamPlayer3D` | `StalkerPlaceholder` | (0.0, 1.0, 0.0) | `stalker_step_emitter` | `volume_db` 12.0, `max_distance` 40, `unit_size` 6, `bus` SFX |

- Drips sit under the ceiling in the corridors, one in Corridor A, two in Corridor B and one in Corridor C, near existing `Omni_Corridor*` lights so the player sees where the water might be. `Drip_CorridorB2` is 6 m from the stalker spot, so it also fits the area where the footsteps are heard. The Atrium is left without a drip so its size stays quiet and open.
- **Drip coverage: the Atrium is deliberately the quietest area, not a gap.** Each drip has `max_distance` 14 and `unit_size` 2, so by range alone the drips reach x -9 to 19 (A), x 17 to 45 (B1), x 30 to 58 (B2) and x 54 to 82 (C). They overlap, so no corridor stretch is fully silent. The Atrium (x 15 to 27, centre x 21) is only reached at the far edge of A and B1: its nearest drip is about 10 m from the centre, where the inverse-distance falloff leaves it faint. That keeps the Atrium quiet for the one-time footstep moment. Please do not file this as a bug.
- **Stalker footstep level (settled by listening).** The emitter at x 38 is about 22 m from the Atrium trigger at x 16. At the first estimate (`unit_size` 6, `volume_db` 0) the steps were too quiet, and the early distant ones were lost under the ambience. Two headphone listens moved `volume_db` to 6 and then to 12, with `unit_size` kept at 6 and `max_distance` 40. A recording at 12 dB measured each of the six steps at about -30.8 dB(A) against -41.6 for the ambience, with a peak of -9.4 dBFS, and the user signed it off. The `.ogg` is never edited for level, because the effects are baked into it.
- **The Day-1 scene must enable `audio_listener_enable_3d` on `content_root()`.** The level renders inside a `SubViewport`, whose default for this property is off, and without a 3D listener in that viewport every `AudioStreamPlayer3D` is inaudible (measured about -93 dB) even though `playing` is true. `day1_scene.gd` sets it game-side in `_enable_audio_listener()`, and the Player's current `Camera3D` is the listener. Setting it on `SubViewportA` in the addon scene was rejected because it would change the addon.
- `AtriumTrigger` covers x 15 to 17, z -1.2 to 1.2. Corridor A ends at x 15 and the Atrium floor starts there, so the Player crosses the volume as it first steps into the Atrium. It uses the same `collision_layer 0` and `collision_mask 1` as `ExitZone`, so it detects only the Player's layer.
- `StalkerStepEmitter` is a child of the existing `StalkerPlaceholder` (world position about (38, 0, 1)), giving a world position of about (38, 1, 1) in Corridor B. From the Atrium trigger it is about 22 m away, inside `max_distance` 40, in the direction of travel. `StalkerPlaceholder` itself is unchanged and stays inert (Req 7.11).
- The new `BoxShape3D` is added as one new sub-resource and `load_steps` in the `.tscn` header is incremented.

#### Player budget

The cap of 6 applies to `AudioStreamPlayer3D` nodes (Req 12.3). The two non-positional players are listed for completeness.

| Player | Type | Count | Counts toward cap of 6 |
|---|---|---|---|
| Drip emitters | `AudioStreamPlayer3D` | 4 | yes |
| Stalker footstep emitter | `AudioStreamPlayer3D` | 1 | yes |
| Optional creak (not built) | `AudioStreamPlayer3D` | 0 (1 reserved) | yes, reserved |
| Ambience bed | `AudioStreamPlayer` (created by AudioManager) | 1 | no |
| Hull groan | `AudioStreamPlayer` (created by AudioManager) | 1 | no |
| **Positional total** | | **5 of 6** | one spare |
| **All players** | | **7** | worst case, all sounding at once |

The user asked for 4 to 6 drips. Requirement 5.1 allows 3 to 4, and a fifth drip would leave no spare under the cap of 6 once the ambience and groan are counted, so the design places 4.

### `day1_scene.gd` edits (minimal)

Three additions. Existing interact logic, `_bind_ending`, the gate (`GameStateLogic.can_end`), capture handling, and restart on `ui_accept` are unchanged (Req 4.6, 11.4, 13.8).

1. `_ready()` gains one call after `_resolve_nodes()` (content is mounted, so the emitters are in the tree):

```gdscript
func _ready() -> void:
	GameState.reset()
	_apply_settings()
	_resolve_nodes()
	_bind_audio()              # NEW
	_capture_mouse()
```

2. Two new functions, using a new `var _atrium_trigger: Area3D` field:

```gdscript
## Reset then start audio after the level is mounted, and wire the one-time Atrium footsteps.
func _bind_audio() -> void:
	AudioManager.reset()
	AudioManager.start()
	_atrium_trigger = get_tree().get_first_node_in_group("atrium_trigger") as Area3D
	if _atrium_trigger != null:
		_atrium_trigger.body_entered.connect(_on_atrium_trigger_body_entered)


## Only the Player counts. AudioManager latches the moment, so re-entering does nothing.
func _on_atrium_trigger_body_entered(body: Node3D) -> void:
	if _ended or body != _player:
		return
	AudioManager.play_stalker_demo()
```

3. `_run_ending()` gains one line after `_ended = true` so the audio fades with the screen:

```gdscript
	_ended = true
	AudioManager.begin_ending_fade(Day1Hud.ENDING_FADE_SECONDS)   # NEW: the only ending hook
	_hud.show_prompt(false)
```

`reset()` then `start()` on every `_ready` covers first load, restart after the ending, and Enter pressed while the fade is still running (the ending sets `_ended` immediately, so the existing `ui_accept` restart is already allowed; the reload runs `_ready`, which resets the tween and the buses).

### Assets and the manual step

The folder `game/lost_souls/audio/` holds the two scripts, the four CC0 `.ogg` files and `CREDITS.md`. The user acquired and credited the files already (the manual step is done). No coding task adds or creates an audio file or `CREDITS.md` (Req 13.1); the tasks only import and verify them.

| Slot | File name | Notes |
|---|---|---|
| `ambience_deep_water` | `ambience_deep_water.ogg` | Loop is set to ON in the import settings: `ambience_deep_water.ogg.import` has `loop=true` in `[params]`. The code also sets `loop` on the loaded stream as a backup; both are intentional. Verify the loop point by ear. |
| `drip` | `drip_01.ogg` | Short one-shot (`loop=false`), reverb baked in. |
| `hull_groan` | `hull_groan_01.ogg` | One-shot (`loop=false`), pitch-down and reverb baked in. |
| `stalker_step` | `stalker_step_01.ogg` | One heavy metal step (`loop=false`), pitch-down and reverb baked in. |

Rules: only `.ogg`; every effect baked offline; CC0. The `.ogg.import` files and `.uid` files are committed; the `.godot/imported/` cache stays ignored (`.gitignore` ignores `.godot/` and does not ignore `*.import`).

`game/lost_souls/audio/CREDITS.md` already exists with one row per file (file, author, source URL, licence, modifications). The docs task checks it against the four `.ogg` files and reports any gap; it does not create or overwrite it. `docs/kiro-usage.md` states that real third-party CC0 audio is in the repo, credited in `CREDITS.md`.

## Data Models

### Cue_Registry entry

`CUES[slot] = {"path": String, "bus": StringName}`. The slot key is a `StringName`. A path that is empty, or for which `ResourceLoader.exists()` is false, is a Missing_Cue.

### Timers

| Field | Type | Meaning |
|---|---|---|
| `_drip_timers` | `Dictionary` (`AudioStreamPlayer3D` to `float`) | seconds until each emitter drips |
| `_groan_scheduled` / `_groan_left` | `bool` / `float` | flag and seconds until the next groan; `_groan_left` is meaningful only while the flag is true |
| `_step_scheduled` / `_step_left` | `bool` / `float` | flag and seconds until the next stalker step; same rule |

`scheduled_timer_count()` = number of drip entries + 1 if `_groan_scheduled` + 1 if `_step_scheduled`. There is no sentinel countdown value.

### State snapshot used by tests

Idle means: `is_running()` false, `scheduled_timer_count()` 0, `get_stalker_speed()` 0, `is_ending()` false, every bus at `DEFAULT_BUS_DB`, `has_warned()` false for every slot, `play_count()` 0 for every slot, no player playing.

### Tuning constants

| Constant | Value | Source |
|---|---|---|
| Drip interval | 4 to 10 s (still below the 20 s groan minimum) | user decision |
| Groan interval | 20 to 60 s | user decision |
| Stride | 1.6 m | design choice |
| Cadence bounds | 0.4 to 2.0 s | design choice |
| Demo speed and length | 1.2 m/s, 6 steps (about 8 s) | design choice within the user's 4 to 8 steps |
| RNG | `randomize()` on both generators in `reset()` | varies per run; tests assert bounds and counts only |
| Fuzzer seed (tests only) | 42 | `AudioLogic` property tests stay reproducible |
| Positional cap | 6 | Req 12.3 |

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system-essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

Properties 1 to 9 are pure-function properties of `AudioLogic`, tested with gdUnit4 fuzzers (seed 42, 500 or more iterations). Properties 10 and 11 are lifecycle invariants of `AudioManager`; they are checked by example-based smoke tests because the autoload is one stateful object with few states, not a function over a large input space.

### Property 1: next_interval stays within its bounds

For any `min_s`, `max_s` and `roll` (including rolls outside [0, 1] and `min_s > max_s`), `next_interval(min_s, max_s, roll)` lies between `minf(min_s, max_s)` and `maxf(min_s, max_s)` inclusive.

**Validates: Requirements 9.2, 9.3, 9.5**

### Property 2: next_interval is monotonic in the roll

For any bounds and any two rolls `a <= b`, `next_interval(min_s, max_s, a) <= next_interval(min_s, max_s, b)`.

**Validates: Requirements 9.2**

### Property 3: Pure functions are deterministic

For any inputs, two calls of `next_interval` with the same arguments return identical values, and two calls of `step_interval` with the same arguments return identical values.

**Validates: Requirements 9.10**

### Property 4: Equal bounds give that value

For any value `v` and any roll, `next_interval(v, v, roll) == v`.

**Validates: Requirements 9.4**

### Property 5: next_interval is symmetric in its bounds

For any `a`, `b` and `roll`, `next_interval(a, b, roll) == next_interval(b, a, roll)`.

**Validates: Requirements 9.5**

### Property 6: Out-of-range rolls clamp

For any bounds and any roll below 0, the result equals the roll-0 result; for any roll above 1, the result equals the roll-1 result.

**Validates: Requirements 9.3**

### Property 7: step_interval returns zero for no movement

For any `speed <= 0` with any stride and bounds, and for any `stride_m <= 0` with any speed and bounds, `step_interval` returns `0.0`.

**Validates: Requirements 9.7, 9.8**

### Property 8: step_interval stays within its bounds

For any `speed > 0`, `stride_m > 0` and bounds (including `min_s > max_s`), `step_interval` lies between the lower and upper bound inclusive.

**Validates: Requirements 9.9**

### Property 9: step_interval never increases as speed increases

For any `stride_m > 0`, bounds, and speeds `0 < a <= b`, `step_interval(a, stride_m, ..) >= step_interval(b, stride_m, ..)`.

**Validates: Requirements 9.9**

### Property 10: Nothing is scheduled outside the Running state

For any sequence of `start()`, `stop()`, `reset()` and `begin_ending_fade()` calls, whenever the manager is Idle, stopped, or Ending, `scheduled_timer_count()` is 0, and `play_stalker_demo()` returns `false`.

**Validates: Requirements 2.3, 2.5, 2.10, 7.7**

### Property 11: reset restores the Idle state

For any sequence of lifecycle calls ending in `reset()`, the manager equals the Idle snapshot (buses at default, Stalker_Speed 0, demo latch cleared, no running fade), and a second `reset()` leaves the same snapshot.

**Validates: Requirements 2.6, 2.8, 11.5, 11.8**

## Error Handling

| Situation | Behaviour |
|---|---|
| Cue file missing, path empty, or `ResourceLoader.exists()` false | `resolve_stream` returns `null`; nothing plays; scheduling continues; one `push_warning` per slot until `reset()` (Req 3.6, 3.7) |
| Unknown slot name | `null`, one warning naming the slot (Req 3.8) |
| `load()` on a path | Only after `exists()` returned true (Req 3.4). Never `FileAccess`, never `user://` (Req 3.5, 3.9) |
| No `drip_emitter` nodes | No drip timers, no error (Req 5.8) |
| No `stalker_step_emitter` node | `_play_3d` returns early on a null emitter; steps are counted but silent |
| Emitter freed (scene restart or reload) | `_stop_players()` and `_positional_playing()` skip invalid instances (`is_instance_valid`), including when called from the fade tween's `finished`. Pruned in `_tick_drips`; guard in `_play_3d`. `stop()` and `reset()` clear the emitter caches; `start()` re-discovers emitters through the groups |
| Due-callback fires again every frame | Prevented by the Timer contract: the callback returns the next countdown, `_tick` stores exactly that value and never writes the field afterwards; "not scheduled" is a flag, not a countdown value |
| Cue requested before the browser audio unlock | `play()` is called anyway; the browser holds it until the first gesture; no error (Req 12.2) |
| `start()` while already Running | No-op; no second ambience instance (Req 4.4) |
| `start()` after the ending fade began | No-op until `reset()` (Req 2.10) |
| `begin_ending_fade(duration <= 0)` | Buses set silent at once; no tween |
| `begin_ending_fade()` called twice | Second call ignored |
| `set_master_volume` outside [0, 1] | Clamped; 0 maps to the `SILENT_DB` floor, not negative infinity |
| Positional cap reached | New 3D plays are skipped, not queued |
| `play_stalker_demo()` while Idle, stopped, ending, or already fired | Returns `false`; the latch is not set unless the demo actually starts |
| `AtriumTrigger` missing from the level | `_bind_audio` skips the connection; the game runs without the footstep moment |

The audio code never raises an error for a missing asset, so the game stays correct, and silent for that cue, if a file is ever missing. The shipped build has all four files. The restart path (`reload_current_scene()` on Enter) is unchanged production code; the smoke test covers it by a simulated restart (free and re-instantiate the Day 1 scene) because under gdUnit4 the current scene is the test runner.

## Testing Strategy

PBT applies to `AudioLogic`, which is pure with a continuous input space. It does not apply to `AudioManager` (one stateful autoload, engine audio output) or the level wiring, which use example-based smoke tests and a manual check.

**Library and settings.** gdUnit4, using `FloatFuzzer` with `fuzzer_iterations := 500` and `fuzzer_seed := 42`, constants `FUZZER_SEED` and `FUZZER_ITERATIONS` at the top of the file, as in `test_flashlight_math.gd`. Each test derives its inputs from `fuzzer.next_value()` in [0, 1] with `lerpf`, for example bounds in [-10, 70] and rolls in [-2, 3] so out-of-range rolls and swapped bounds occur. Each property is one test. Each test is tagged `# Feature: audio-atmosphere, Property N: <text>`. The tests assert relations (bounded, monotonic, symmetric, equal) and never recompute the formula.

### `game/tests/test_audio_logic.gd`

- Properties 1 to 9, one test each.
- Truth-table examples (not fuzzed):
  - `next_interval(2, 6, 0.0) == 2`, `(2, 6, 1.0) == 6`, `(2, 6, 0.5) == 4`.
  - Equal bounds: `next_interval(3, 3, 0.7) == 3`.
  - Swapped: `next_interval(6, 2, 0.5) == 4`.
  - Rolls `-1` and `2` give the roll-0 and roll-1 values.
  - `step_interval(0, 1.6, 0.4, 2.0) == 0.0`, speed `-1` gives `0.0`, stride `0` gives `0.0`, stride `-1` gives `0.0`.
  - Lower clamp: speed 100 gives `0.4`. Upper clamp: speed 0.1 gives `2.0`. Interior: speed 2.0 gives `0.8`.
  - Swapped cadence bounds `(…, 2.0, 0.4)` behave like `(…, 0.4, 2.0)`.
- The tests are written and passing before any scene uses the functions (Req 10.6).

### `game/tests/test_audio_smoke.gd`

`before_test()` and `after_test()` both call `AudioManager.reset()` (Req 2.9). Time is driven with `AudioManager.advance(delta)`, not by waiting. The tests never depend on the random sequence: because `reset()` calls `randomize()`, they assert bounds and counts (for example "at least 4 drips after the maximum interval has passed"), never exact intervals. Cases:

1. Idle before start: `is_running()` false, `scheduled_timer_count()` 0, buses at default (Properties 10, 11).
2. Project has exactly two autoloads, `GameState` and `AudioManager`, read from `ProjectSettings` (Req 14.2).
3. Buses: `Master`, `Ambience`, `SFX` exist; calling `_ensure_buses` twice leaves `AudioServer.bus_count` unchanged; every bus has `get_bus_effect_count() == 0` (Req 12.5, 12.8).
4. Real files and the missing-file path (the four files now ship, so this case never assumes they are absent):
   - Missing path: `_load_cue("res://lost_souls/audio/__missing__.ogg")` returns `null` and logs no error. `_resolve_path(&"test_missing", "res://lost_souls/audio/__missing__.ogg")` returns `null` and `has_warned(&"test_missing")` is true.
   - Unknown slot: `resolve_stream(&"nope")` returns `null`, records exactly one warning, and does not crash.
   - Four real slots: for each of `ambience_deep_water`, `drip`, `hull_groan`, `stalker_step`, `resolve_stream(slot)` returns a non-null `AudioStream`, raises or logs no error, and `has_warned(slot)` is false (Req 3.3, 3.6, 3.8, 14.4).
5. One warning per slot: call `_resolve_path(&"test_missing", <missing path>)` twice; the warned set holds one entry for it. After `reset()`, `has_warned` is false again (Req 3.7).
6. Start and stop: after `start()` in a spawned Day 1 scene, `scheduled_timer_count()` is 4 drips + 1 groan = 5; after `stop()` it is 0 and `advance(100.0)` plays nothing (Properties 10, Req 2.5).
7. Drip scheduling: after `start()`, advancing `DRIP_MAX_S + 1.0` seconds in 0.1 s steps gives `play_count(&"drip") >= 4` (every emitter dripped at least once, since the maximum interval is 10 s). `play_count` counts requests, so it holds whether or not a file loads. A bound, not an exact sequence.
8. Groan range: `AudioManager.GROAN_MIN_S >= AudioManager.DRIP_MAX_S` (Req 6.2).
9. Cap: the spawned level has at most `MAX_POSITIONAL_PLAYERS` `AudioStreamPlayer3D` nodes (found by group and by tree walk), exactly 4 in `drip_emitter` and exactly 1 in `stalker_step_emitter` (Req 5.1, 7.9, 12.3).
10. Stalker speed: with speed 0 after `start()` no step timer is scheduled; after `set_stalker_speed(1.0)` one is, and `advance(3.0)` gives `play_count(&"stalker_step") >= 1`; back to 0 schedules none (Req 14.6).
11. Scripted moment fires once: with the scene spawned, emit `AtriumTrigger.body_entered` with the Player; `advance` in 0.1 s steps for 12 s; `play_count(&"stalker_step") == DEMO_STEP_COUNT` and `get_stalker_speed() == 0.0`. Timer contract: once the step count is reached, the step cadence timer is no longer scheduled (`scheduled_timer_count()` drops by one, from 6 to 5 with the 4 drips and the groan) and a further `advance(10.0)` plays no more steps. Emit the signal again and advance 12 s; the count is unchanged. After `reset()` and `start()`, the moment can fire again (Req 7.3, 7.8).
12. Demo refused while idle: `play_stalker_demo()` returns `false` before `start()` and does not latch.
13. Ending fade: `begin_ending_fade(0.0)` sets `Ambience` and `SFX` to `SILENT_DB`, leaves `Master` at default, and `scheduled_timer_count()` is 0 (Req 11.1, 2.10). `reset()` restores both to default (Req 11.5).
14. Reset mid-fade: `begin_ending_fade(5.0)`, then `reset()`; both buses are back to default and no further change occurs after a frame (Req 11.8).
15. Day 1 ending hook: spawn the scene, mark the clue, emit `ExitZone.body_entered`; `is_ending()` is true and `is_running()` is false (Req 11.4).
16. Ending then simulated restart (the ending/restart case). The test must NOT call `get_tree().reload_current_scene()`, because under gdUnit4 the current scene is the test runner and that would reload the runner. Instead: instantiate the Day 1 scene and add it to the tree, trigger the ending with a non-zero fade (so the tween is live), `queue_free()` the Day 1 instance, `await get_tree().process_frame` so the instance is actually freed, then instantiate and add a NEW Day 1 scene (its `_ready` runs `AudioManager.reset()` then `start()`). Assert no errors (no freed-instance access), both `Ambience` and `SFX` buses at their default volumes, `is_running()` true with the ambience player created and not ending, ambience running, the emitters re-discovered (4 in `drip_emitter`, 1 in `stalker_step_emitter`, every cached reference is an instance of the NEW scene and none is stale, all valid and in the tree, `scheduled_timer_count()` is 5), the one-time demo available again (`play_stalker_demo()` returns `true`), and no faded or half-faded player surviving (Req 2.7, 11.5, 11.6, 11.8). The production path (`reload_current_scene()` on Enter in `day1_scene.gd`) is unchanged; only the test is simulated.
17. Master volume setter: `-1`, `0.5`, `2` clamp to 0, 0.5, 1 (as dB) (Req 12.9).
18. Scene smoke: spawning the Day 1 scene with the four shipped audio files present logs no script or load error, and the four real slots resolve and play with no error (Req 14.1).
19. No scheduling after stop: after `stop()` with a live scene, `scheduled_timer_count()` is 0, `advance(100.0)` leaves `play_count` unchanged for every slot, and a second `stop()` is harmless.
### Teardown in the existing day-1 smoke test

The existing `game/tests/test_day1_smoke.gd` (from `sunken-ship-day-1`) spawns the Day 1 scene, which now calls `AudioManager.start()`. Its `after_test()` therefore gets one added line, `AudioManager.reset()`, so the autoload never keeps running into later test files. Only that one line is added; everything else in the file stays. It still passes because `_bind_audio()` raises no error, with the shipped files or with a missing file.

### Manual eye-and-ear check

Done by the user with the four shipped `.ogg` files, in the editor and in a web build:

- The ambience loops with no audible seam at the loop point (loop is set in the import settings, with the code flag as backup).
- Each drip comes from its corridor position and fades with distance; panning follows the head turn. If panning is absent in the web build, switch the emitters to stream playback.
- Groans are irregular (no two gaps feel the same) and rarer than drips.
- Crossing into the Atrium triggers about six heavy steps that clearly come from the direction of Corridor B, once only, and the Player's own movement makes no sound.
- On the ending, the sound fades with the "6 days remain" screen and ends in near silence.
- Pressing Enter during the fade restarts at once with full volume and the ambience restarting from the start.
- In the web build, audio begins after the first click, with no console errors.

### Verification by review and grep

- `player.gd` and `flashlight.gd` have no diff (Req 8.3).
- No `connect` to the `footstep` signal exists anywhere (Req 8.2).
- No `FileAccess` call in `game/lost_souls/audio/` (Req 3.5).
- No `user://` string and no network or analytics call in audio code (Req 3.9, 3.10, 13.6).
- No `AudioEffect` or `add_bus_effect` call (Req 12.5).
- `ENDING_FADE_SECONDS` appears only in `day1_hud.gd` and as a reference in `day1_scene.gd` (Req 11.2).
- No file under `game/addons/ps1_resurrect/` is changed, and the addon references no `AudioManager` (Req 1.6, 13.7).
- `CREDITS.md` lists every `.ogg` in `game/lost_souls/audio/` (Req 13.5).

## Steering and Requirements Compliance

### Steering compliance

| Rule | How the design complies |
|---|---|
| Godot 4, Compatibility renderer, single-threaded web export | No threads, no bus effects, Sample playback tolerated |
| GDScript with static typing on every variable and function | All code blocks are typed, with explicit local types |
| gdUnit4 with fuzzers, 500 or more iterations, fixed seed | `test_audio_logic.gd`, seed 42, 500 iterations |
| Any pure logic function gets a test before it is used in a scene | `AudioLogic` tests precede scene wiring |
| Addon must not depend on game code; no addon changes | Nothing under `addons/ps1_resurrect/` is touched |
| Only two autoloads: GameState and AudioManager | `AudioManager` is the second; the smoke test asserts exactly two |
| Functions under 40 lines | All functions short; helpers split out |
| Input through the Input Map, no hardcoded keys | The footstep moment is a trigger volume, not a key; no new action |
| Signals between nodes where practical | The Atrium trigger uses `body_entered`; emitters are passive nodes found once at `start()` |
| Prefix private members with an underscore | All fields and helpers use `_` |
| `@onready` for node references; never `get_node` in `_process` | AudioManager creates its two players in code and caches emitters at `start()`; `_process` only calls `advance()` |
| Use delta for any movement or timer | Every countdown is advanced by `delta` |
| `class_name` if other scripts use it | `AudioLogic` has it; `AudioManager` deliberately has none |
| snake_case files, PascalCase node names | `audio_logic.gd`, `audio_manager.gd`, `AtriumTrigger`, `Drip_CorridorA` |
| No API keys, no network, no analytics, nothing from `user://` | Audio code makes no network call and loads only `res://` |
| Do not install addons or MCP servers | None used |
| Keep `docs/progress.md` and `docs/kiro-usage.md` current | Updated when audio files and tasks complete |

### Requirements coverage

| Requirement | Design element | Verified by |
|---|---|---|
| 1. Thin second autoload | AudioManager script path, no `class_name`, delegation to `AudioLogic` | Smoke case 2; review and grep |
| 2. Lifecycle | `start`, `stop`, `reset`, Idle state, `_ready` creates buses only | Smoke cases 1, 6, 12, 13, 14, 16, 19; Properties 10, 11 |
| 3. Cue slots and missing files | `CUES`, `resolve_stream`, `_warn_once` | Smoke cases 4, 5; review and grep |
| 4. Ambience loop | `_start_ambience`, loop flag, single instance | Smoke cases 6, 16, 18; manual check |
| 5. Positioned drips | Four `drip_emitter` nodes, per-emitter countdowns, shared randomized RNG | Smoke cases 7, 9; manual check |
| 6. Hull groans | `_on_groan_due`, 20 to 60 s range, no overlap | Smoke cases 6, 8; manual check |
| 7. Stalker footsteps | `StalkerStepEmitter`, `set_stalker_speed`, `play_stalker_demo`, `AtriumTrigger` | Smoke cases 9 to 12; manual check |
| 8. Silent player | No player audio, `footstep` unconnected, no surface lookup, no swish built | Review and grep |
| 9. Pure math | `AudioLogic.next_interval` and `step_interval` | Properties 1 to 9; truth table |
| 10. Math tests | `test_audio_logic.gd`, seed 42, 500 iterations | Test file itself |
| 11. Ending fade and restart | `begin_ending_fade`, `Day1Hud.ENDING_FADE_SECONDS`, `reset` restore | Smoke cases 13 to 16; manual check |
| 12. Web, mixer, cap | Code-created buses, no effects, cap of 6, `set_master_volume` | Smoke cases 3, 9, 17; manual web check |
| 13. Assets and credits | Asset slots table, `CREDITS.md`, `kiro-usage.md` | Review and grep |
| 14. Verification | `test_audio_smoke.gd` and the manual check | The tests and the manual list above |

## Notes for the user to double-check

- Four drips, not 4 to 6: Requirement 5.1 allows 3 to 4, and the budget leaves one spare positional player.
- `_stop_players()` runs at the end of the fade, so the ambience stops once it is silent.
- `reset()` randomizes both generators, so every run drips and groans differently. The `AudioLogic` property tests still use the fixed fuzzer seed 42, and the smoke tests assert bounds and counts only.
- Drips arrive every 4 to 10 s (four emitters, so about one drip every 1 to 3 s somewhere on the ship). Retune `DRIP_MIN_S` and `DRIP_MAX_S` by ear; keep `DRIP_MAX_S` below `GROAN_MIN_S`.
- The demo cadence (1.2 m/s, 1.6 m stride, about 1.33 s per step, six steps) is a design choice within your 4 to 8 range.
- If the web build does not spatialize 3D audio under Sample playback, the fallback is stream playback on the four drip and one stalker emitters.
