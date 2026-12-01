# Design Document

## Overview

The prologue gets its own soundscape and a storm. A small `PrologueAudio` node, owned by the `Prologue` overlay, plays six cues on the existing `Ambience` and `SFX` buses: sea waves and rain (loops), a ship horn, thunder and the hull groan (one-shots), and an underwater drone (loop). Their volumes are a pure function of the prologue clock, `PrologueSound.levels(t)`, so the whole sound timeline is tested without any audio device. In the sinking shot, screen-space rain streaks fall until the dive, and one short lightning flash lights the sky and fog at 5.0 s, shaped by the pure function `SinkingMath.lightning(t)`.

The Day 1 audio (`AudioManager.start()`) no longer starts on the title click. It starts at the corridor reveal, at the end of the text stage or at a skip. `AudioManager`, `AudioLogic`, the bus layout and the Day 1 `.ogg` files are not edited.

Five `.ogg` files are produced offline by a committed Python script from four source files that stay on the author's machine (`audio_src/` is git-ignored). Every effect is baked into the files, because the web build cannot use bus effects.

### Key design decisions

1. **One pure timeline, `PrologueSound.levels(t)`.** Every cue time and level constant is written once in `prologue_sound.gd`. `PrologueAudio` applies the result and plays one-shots when the clock crosses their start time. There is no `Tween`, `Timer` or `AnimationPlayer`; the only clock is the `delta` the `Prologue` already accumulates (steering: use `delta` for any timer).
2. **The players live in `PrologueAudio`, a `Node` child of the `Prologue`.** The `Prologue` is a `CanvasLayer` that is freed with the scene, so the sounds cannot outlive it. The Day 1 `AudioManager` autoload stays untouched, and the only autoloads remain `GameState` and `AudioManager`.
3. **The groan moves.** `AudioManager.play_hull_groan()` returns false while the manager is idle, and it is idle during the whole prologue now. `PrologueAudio` plays the `hull_groan` stream (`AudioManager.resolve_stream(&"hull_groan")`, which works while idle) on its own player at `AudioManager.GROAN_VOLUME_DB`. `play_hull_groan()` and its tests stay.
4. **Day 1 audio starts in `_show_corridor()`.** `_show_corridor()` already runs once, at the natural reveal and at every skip (through `_on_prologue_finished`). Calling `_ensure_audio_started()` there makes it the only place. The old calls (the `began` connection and the call in `_on_prologue_finished`) are removed.
5. **Thunder is positioned by the script, not by the game.** The Processing_Script trims the file so the main crack lies 1.0 s into `prologue_thunder.ogg`. Then `THUNDER_START_S = LIGHTNING_S - 1.0 = 4.0` exactly.
6. **Rain is a 2D layer in the shot's own `SubViewport`.** The shot is full at 800 triangles. A shader `ColorRect` under a `CanvasLayer` inside the 320 x 240 `SubViewport` is drawn at the PS1 internal resolution and passes through the post pass (dither and 15-bit quantise), so the streaks get the PS1 look for free.
7. **Lightning touches the sky colour and the fog colour only.** The existing deck-light flicker touches only the window materials. They share no value and no function. Both start at 5.0 s because the fast roll starts there.
8. **The shot copies its `Environment`.** A scene sub-resource is shared by every instance of the scene. Writing the flash colour to the shared resource would leave a bright sky after a skip during the flash.
9. **Loops are set at import.** `loop=true` in the three `.import` files. `PrologueAudio` also sets `loop` on the loaded stream when the class exposes the property, as `AudioManager` does for the ambience, as an intentional backup.
10. **The processing script is committed** (`tools/audio/process_prologue_audio.py`, pinned `requirements.txt`) and the sources are not.

### Checked facts

| Fact | Source |
|---|---|
| `SinkingMath`: `FAST_ROLL_START_S` 5.0, `FLICKER_START_S` = 5.0, `GROAN_S` = 5.0, `UNDERWATER_S` 8.5, `MAX_TRIANGLES` 800, `FLICKER_RATE` 16 | `sinking_math.gd` |
| `PrologueInfo`: `SINKING_S` 12, `DAY_START_S` 16 (text time), `TEXT_S` 17, `TOTAL_S` 29. `reveal_started` fires when text time reaches `DAY_START_S`, which is Prologue_Clock 28 | `prologue_info.gd`, `prologue.gd` |
| `Prologue.finished(skipped)` calls `_show_corridor()` and `_ensure_audio_started()` today; `began` is connected to `_ensure_audio_started` | `day1_scene.gd` lines 192 to 238 |
| `AudioManager.play_hull_groan()` needs `_running`; `resolve_stream(slot)` and `GROAN_VOLUME_DB` (-10) are public and work while idle | `audio_manager.gd` |
| `default_bus_layout.tres` defines `Ambience` and `SFX`, both sending to `Master`, volume 0 dB | `game/default_bus_layout.tres` |
| Day 1 loudness (numpy, mono downmix): `ambience_deep_water.ogg` RMS -20.1 dBFS, peak -6.4 dBFS (stereo); `hull_groan_01.ogg` peak -3.3 dBFS; `drip_01.ogg` peak -3.4 dBFS | measured 2026-12-01 |
| Sources: `VistulaShort.mp3` 300.0 s stereo 44.1 kHz; thunder 12.79 s stereo 44.1 kHz; `drone53.wav` 120 s stereo 44.1 kHz; horn 28.0 s stereo 48 kHz | measured 2026-12-01 |
| `soundfile` 0.13.1 lists format `OGG` and subtype `VORBIS`; it reads MP3 | checked 2026-12-01 |
| Tests that assert audio starts on the title click: see "Existing tests that change" | grep of `game/tests` |
| `docs/progress.md` whole-suite total after the prologue fixes: 546 tests | `docs/progress.md` task 14 |
| Previous publication: pck 603,956 B, total 40,453,333 B, zip 10,628,921 B | `docs/web-build.md` |
| `.gitignore` lists `.godot/`, `build/`, `game/reports/`; it does not list `audio_src/` | `.gitignore` |
| Docs and specs use CRLF line endings in the working tree (`core.autocrlf` true) | byte count of `docs/progress.md` |

## Architecture

### Timeline (prologue clock)

```mermaid
gantt
    title Prologue sound and weather (seconds since the title click)
    dateFormat  X
    axisFormat %s
    section Sound
    waves + rain (loops)        :0, 9
    horn (one-shot)             :0, 5
    thunder (one-shot, crack at 5.0) :4, 9
    hull groan (existing cue)   :5, 14
    underwater drone            :8, 28
    section Picture
    rain streaks                :0, 9
    lightning flash (0.4 s)     :5, 6
    Day 1 audio starts          :milestone, 28, 0
```

### Flow

```mermaid
sequenceDiagram
    participant U as User
    participant D as Day1Scene
    participant P as Prologue
    participant A as PrologueAudio
    participant M as AudioManager
    U->>D: left click on the title (user gesture)
    D->>P: begin()
    P->>A: begin() (players created, loops start at silence)
    loop every frame, Prologue.advance(delta)
        P->>A: update(Prologue_Clock)
        A->>A: levels(t) to volumes; one-shots when t crosses a start time
    end
    alt natural end (clock 28 s)
        P->>D: reveal_started
        D->>D: _show_corridor()
        D->>M: reset() and start()  (only here)
        P->>A: stop_all() at finish
    else skip (Esc or click)
        P->>A: stop_all() (first, same call)
        P->>D: finished(true)
        D->>D: _show_corridor()
        D->>M: reset() and start()
    end
```

### Where the new parts sit

```
Day1Scene (day1_scene.gd)                      edit: _show_corridor starts the audio
└─ Prologue (CanvasLayer 30, prologue.gd)      edit: owns PrologueAudio, update, stop, flash fog
   ├─ PrologueAudio (Node, NEW)                 six AudioStreamPlayer children, made in begin()
   └─ Root/PS1Viewport (own world)              existing
      └─ SubViewport 320x240
         └─ SinkingShot (sinking_shot.gd)       edit: RainLayer, sky flash, Environment copy
            ├─ RainLayer (CanvasLayer, NEW)
            │  └─ Rain (ColorRect + ShaderMaterial)
            └─ (existing ship, sea, cliffs ...)
```

## Components and Interfaces

### `SinkingMath` additions: `game/lost_souls/level/sinking_math.gd`

Pure. Added beside `deck_light`. The tests assert relations, not literals.

```gdscript
## Lightning: one main flash at the fast roll, then one smaller flicker. Sky and fog only.
const LIGHTNING_S: float = FAST_ROLL_START_S
const LIGHTNING_MAIN_S: float = 0.1
const LIGHTNING_DECAY_S: float = 0.1
const LIGHTNING_GAP_S: float = 0.1
const LIGHTNING_SECOND_S: float = 0.1
const LIGHTNING_SECOND_PEAK: float = 0.4
const LIGHTNING_TOTAL_S: float = 0.4
## Rain fades in with the waves and stops at the dive.
const RAIN_FADE_IN_S: float = 0.5

## Brightness factor 0.0 .. 1.0. 1.0 for 0.1 s from LIGHTNING_S, a 0.1 s decay to 0.0, a 0.1 s gap,
## then LIGHTNING_SECOND_PEAK for 0.1 s, then 0.0. Two rising edges in all. Reads no other function.
static func lightning(t: float) -> float:
	var local: float = t - LIGHTNING_S
	if local < 0.0 or local >= LIGHTNING_TOTAL_S:
		return 0.0
	if local < LIGHTNING_MAIN_S:
		return 1.0
	if local < LIGHTNING_MAIN_S + LIGHTNING_DECAY_S:
		return 1.0 - (local - LIGHTNING_MAIN_S) / LIGHTNING_DECAY_S
	if local < LIGHTNING_MAIN_S + LIGHTNING_DECAY_S + LIGHTNING_GAP_S:
		return 0.0
	return LIGHTNING_SECOND_PEAK

## Rain strength 0.0 .. 1.0: fades in over RAIN_FADE_IN_S, holds, and is 0.0 from UNDERWATER_S on.
static func rain_strength(t: float) -> float:
	if t < 0.0 or t >= UNDERWATER_S:
		return 0.0
	return clampf(t / RAIN_FADE_IN_S, 0.0, 1.0)
```

`rain_strength(0.0)` is 0.0 and `lightning` and `deck_light` do not call each other or share a constant other than `FAST_ROLL_START_S`.

### `PrologueSound`: `game/lost_souls/audio/prologue_sound.gd`

`class_name PrologueSound extends RefCounted`. Static, typed, reads only its parameters and constants.

```gdscript
class_name PrologueSound
extends RefCounted
## The prologue sound timeline as pure functions of the prologue clock.

const CUE_WAVES: StringName = &"waves"
const CUE_RAIN: StringName = &"rain"
const CUE_HORN: StringName = &"horn"
const CUE_THUNDER: StringName = &"thunder"
const CUE_GROAN: StringName = &"groan"
const CUE_DRONE: StringName = &"drone"
const LOOP_CUES: Array[StringName] = [CUE_WAVES, CUE_RAIN, CUE_DRONE]
const ONE_SHOT_CUES: Array[StringName] = [CUE_HORN, CUE_THUNDER, CUE_GROAN]
const SILENT_DB: float = -80.0

const FADE_IN_S: float = 0.5
const OUTDOOR_FADE_OUT_S: float = 0.3
const HORN_START_S: float = 0.3
const HORN_FILE_S: float = 4.5
const THUNDER_CRACK_IN_FILE_S: float = 1.0
const THUNDER_START_S: float = SinkingMath.LIGHTNING_S - THUNDER_CRACK_IN_FILE_S
const GROAN_START_S: float = SinkingMath.GROAN_S
const OUTDOOR_END_S: float = SinkingMath.UNDERWATER_S + OUTDOOR_FADE_OUT_S
const DRONE_FADE_IN_S: float = 1.0
const DRONE_EASE_START_S: float = 11.0
const DRONE_FADE_OUT_START_S: float = 25.0
const DRONE_END_S: float = PrologueInfo.SINKING_S + PrologueInfo.DAY_START_S
## Starting levels, tuned by ear later. The tests assert order and bounds, never these values.
const WAVES_MAX: float = 0.8
const RAIN_MAX: float = 0.6
const HORN_MAX: float = 0.7
const THUNDER_MAX: float = 1.0
const DRONE_SHOT_MAX: float = 0.8
const DRONE_TEXT_MAX: float = 0.35

## One Level (0.0 .. 1.0) per Cue for the clock t. t is clamped to 0.0 .. PrologueInfo.TOTAL_S.
static func levels(t: float) -> Dictionary:
	pass  # body in task 5.1: outdoor = fade-in x fade-out; drone = (shot to text ease) x fade-in x fade-out

## Start time of a One_Shot_Cue. Unknown cue: -1.0.
static func one_shot_start(cue: StringName) -> float:
	pass

## True exactly when previous_t < start and start <= t.
static func one_shot_due(cue: StringName, previous_t: float, t: float) -> bool:
	pass

## Time from which the cue must be silent and its player can stop.
static func end_time(cue: StringName) -> float:
	pass

## Volume in dB for a linear Level: SILENT_DB at 0.0 or below, never below SILENT_DB, 0 dB at 1.0.
static func to_db(level: float) -> float:
	pass
```

The `pass` bodies above are placeholders in this document only; task 5.1 writes the bodies with the rules in the table below.

| Cue | Level rule (t clamped to 0 .. 29) |
|---|---|
| `waves` | `WAVES_MAX` x fade-in (0 at 0 s to 1 at 0.5 s) x fade-out (1 at 8.5 s to 0 at 8.8 s) |
| `rain` | `RAIN_MAX` x the same fade-in and fade-out |
| `horn` | `HORN_MAX` for 0.3 s up to (not including) 4.8 s, else 0.0 |
| `thunder` | 0.0 before 4.0 s; from 4.0 s `THUNDER_MAX` x the fade-out (0 by 8.8 s) |
| `groan` | 0.0 before 5.0 s, 1.0 from 5.0 s (the player's own base volume sets the real level) |
| `drone` | (ease from `DRONE_SHOT_MAX` to `DRONE_TEXT_MAX` over 11.0 s to 12.0 s) x fade-in (0 at 8.5 s to 1 at 9.5 s) x fade-out (1 at 25.0 s to 0 at 28.0 s) |

`end_time`: `waves`, `rain`, `thunder` = `OUTDOOR_END_S` (8.8); `horn` = `HORN_START_S + HORN_FILE_S` (4.8); `drone` = `DRONE_END_S` (28.0); `groan` = `PrologueInfo.TOTAL_S` (the file ends itself; `stop_all()` cuts it at finish).

### `PrologueAudio`: `game/lost_souls/audio/prologue_audio.gd`

`class_name PrologueAudio extends Node`. Tab indentation, typed, each function under 40 lines.

```gdscript
class_name PrologueAudio
extends Node
## Plays the prologue cues on the Ambience and SFX buses. Driven only by update(t) calls.

const BUS_AMBIENCE: StringName = &"Ambience"
const BUS_SFX: StringName = &"SFX"
const CUE_TABLE: Dictionary = {
	&"waves": {"path": "res://lost_souls/audio/prologue_waves.ogg", "bus": BUS_AMBIENCE, "loop": true},
	&"rain": {"path": "res://lost_souls/audio/prologue_rain.ogg", "bus": BUS_AMBIENCE, "loop": true},
	&"drone": {"path": "res://lost_souls/audio/prologue_underwater.ogg", "bus": BUS_AMBIENCE, "loop": true},
	&"horn": {"path": "res://lost_souls/audio/prologue_horn.ogg", "bus": BUS_SFX, "loop": false},
	&"thunder": {"path": "res://lost_souls/audio/prologue_thunder.ogg", "bus": BUS_SFX, "loop": false},
	&"groan": {"path": "", "bus": BUS_SFX, "loop": false},  # the stream comes from AudioManager.resolve_stream
}

func begin() -> void            # Title_Click: create players once, start the loops at silence, set active
func update(t: float) -> void   # apply levels(t); play due one-shots; stop finished players; remember t
func stop_all() -> void         # stop every player, clear active; idempotent
func is_active() -> bool
func play_count(cue: StringName) -> int
func is_playing(cue: StringName) -> bool
func playing_count() -> int
func player_of(cue: StringName) -> AudioStreamPlayer
func set_cue_path(cue: StringName, path: String) -> void   # test seam, used before begin()
```

Rules:
- `begin()` is idempotent while active. It creates the six `AudioStreamPlayer` children once (named `Waves`, `Rain`, `Horn`, `Thunder`, `Groan`, `Drone`), resolves each stream with `ResourceLoader.exists(path)` before `load(path)` (the groan through `AudioManager.resolve_stream(&"hull_groan")`), assigns the bus, sets `volume_db` to `SILENT_DB`, starts the three loops, clears the play counts and sets `_previous_t = -1.0`. A missing file leaves the stream null, plays nothing and calls `push_warning` once for that cue.
- `update(t)` returns at once when not active. Otherwise: take `levels(t)`; for each One_Shot_Cue with `one_shot_due(cue, _previous_t, t)`, play it once and count it; set every player's `volume_db` to `base_db + to_db(level)` (`base_db` is `AudioManager.GROAN_VOLUME_DB` for the groan, else 0.0); stop each player whose `end_time` is at or before `t`; store `_previous_t = t`.
- `stop_all()` stops every player, clears the active flag and keeps the play counts (tests read them after a skip). `open()` of the Prologue calls it to reset between runs; `begin()` clears the counts.
- No `Tween`, `Timer` or `create_timer`. No bus call except reading bus names. `AudioServer` is never written.

### `RainLayer`: `game/lost_souls/level/rain_layer.gd`

`class_name RainLayer extends CanvasLayer`. Built in code by `SinkingShot._build_rain()`; holds one `ColorRect` named `Rain` with a `ShaderMaterial` made from the inline string `RAIN_SHADER_CODE` (the same pattern as the sea shader, no new `.gdshader` file).

```gdscript
func set_strength(strength: float) -> void   # sets the uniform; visible = strength > 0.0
func set_elapsed(t: float) -> void           # sets the uniform `elapsed` (no TIME)
func strength() -> float
```

Shader (canvas_item, one flat colour, one alpha, hard edges, fixed slant; the post pass dithers and quantises it):

```glsl
shader_type canvas_item;
uniform float strength = 0.0;
uniform float elapsed = 0.0;
uniform vec2 grid = vec2(320.0, 240.0);       // the PS1 internal resolution: one cell per pixel
uniform float slant = 0.35;                   // columns shift with height: a fixed slant
uniform vec4 rain_color : source_color = vec4(0.62, 0.70, 0.80, 0.5);
float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }
void fragment() {
	float column = floor(UV.x * grid.x + UV.y * grid.y * slant);
	float speed = mix(0.9, 1.7, hash(column));
	float fall = fract(UV.y - elapsed * speed + hash(column + 7.0));
	bool lit = fall < 0.10 && hash(column + 13.0) < 0.20 * strength;
	COLOR = lit ? rain_color : vec4(0.0);
}
```

Cost: one full-viewport quad at 320 x 240 (76,800 fragments), no texture, no overdraw. The shader cost in a browser is NOT VERIFIED.

### `SinkingShot` edits: `game/lost_souls/level/sinking_shot.gd`

- `_ready()` adds `_copy_environment()` (duplicates the `WorldEnvironment` resource, keeps `_sky_base` from its background colour) and `_build_rain()` (adds the `RainLayer` as a child).
- `set_time(t)` calls a new `_apply_weather(t)`: `_rain.set_elapsed(t)`, `_rain.set_strength(SinkingMath.rain_strength(t))`, and `_environment.background_color = _sky_base.lerp(SKY_FLASH_COLOR, SinkingMath.lightning(t))`.
- New: `const SKY_FLASH_COLOR: Color = Color(0.28, 0.34, 0.46)`, `rain_layer() -> RainLayer`, `sky_color() -> Color`, `window_color(deck: int) -> Color` (read by tests).
- `triangle_counts()` and `triangle_total()` are unchanged: the rain has no 3D mesh.

### `Prologue` edits: `game/lost_souls/ui/prologue.gd`

- `_ready()` creates the `PrologueAudio` child. New `audio() -> PrologueAudio`.
- `open()` calls `_audio.stop_all()`.
- `begin()` calls `_audio.begin()` before `_enter(SINKING)`, before `began.emit()`. `began` stays a signal.
- `advance(delta)`: replace `_play_groan_once()` with `_audio.update(_elapsed)` (not in the TITLE stage, which already returns early).
- `_finish(skipped)`: `_audio.stop_all()` right after `_open = false`, before `finished.emit`.
- `_apply_fog()`: `_settings.fog_color = FOG_COLOR.lerp(FLASH_FOG_COLOR, SinkingMath.lightning(_elapsed))` with `const FLASH_FOG_COLOR: Color = Color(0.16, 0.20, 0.28)`.
- Remove `_groan_played`, `_play_groan_once()` and the `AudioManager.play_hull_groan()` call.

### `Day1Scene` edits: `game/lost_souls/level/day1_scene.gd`

- `_bind_prologue()`: delete `_prologue.began.connect(_ensure_audio_started)`.
- `_show_corridor()`: after `settings.apply_to(_viewport)` add `_ensure_audio_started()` (the one call in the prologue flow).
- `_on_prologue_finished()`: delete the `_ensure_audio_started()` line (`_show_corridor()` right above it already ran it).
- Update the comments of `_ensure_audio_started()` and `_bind_audio()`: the audio starts at the corridor reveal.
- `_bind_audio()` is unchanged: with no prologue open it still starts the audio at once.

### Existing tests that change

| Test | File | Change |
|---|---|---|
| `test_title_click_starts_audio` | `test_prologue_gating_view.gd` | Renamed `test_title_click_starts_the_prologue_sounds_not_day1_audio`: `AudioManager.is_running()` is false and the prologue waves player is playing |
| `test_title_click_begins_and_does_not_skip` | `test_prologue_flow.gd` | Line 61: `AudioManager.is_running()` `is_true()` becomes `is_false()` |
| `test_hull_groan_requested_once_during_the_roll` | `test_prologue_flow_view.gd` | Reads `PrologueAudio.play_count(&"groan")` through `_prologue_of(scene).audio()` instead of `AudioManager.play_count(GROAN_SLOT)`; the `GROAN_SLOT` const in `prologue_flow_base.gd` is removed if unused |
| `test_esc_skip_at_the_title_starts_audio` | `test_prologue_gating_view.gd` | Unchanged and still true (the skip reaches `_show_corridor`); comment updated |
| `test_esc_at_the_title_skips_to_the_card`, `test_seam_off_gives_the_old_start`, `test_audio_idle_before_the_title_click` | `test_prologue_flow.gd`, `test_prologue_gating_view.gd` | Unchanged and still true |
| `test_audio_hull_groan.gd` (all) | | Unchanged: `AudioManager.play_hull_groan()` stays |
| `test_credits_coverage.gd` | | Gains three tests (Group F) |

If the first whole-suite run after the wiring shows any other failing test, that test is added to this table, its failure is explained, and no assertion is loosened.

## Data Models

### Processed files (`game/lost_souls/audio/`)

| File | Source | Length | Loop | Bus | Level target |
|---|---|---|---|---|---|
| `prologue_waves.ogg` | `VistulaShort.mp3` | 10.0 s | yes | Ambience | RMS -20 dBFS (Day 1 bed) |
| `prologue_rain.ogg` | thunder file, tail 8.5 to 12.3 s | 3.0 s | yes | Ambience | RMS -20 dBFS |
| `prologue_underwater.ogg` | `drone53.wav`, low-pass | 10.0 s | yes | Ambience | RMS -20 dBFS |
| `prologue_thunder.ogg` | thunder file, crack at 1.0 s | 6.0 s | no | SFX | peak -3.3 dBFS |
| `prologue_horn.ogg` | horn file, first blast | 4.5 s | no | SFX | peak -3.3 dBFS |

All five: mono, 44100 Hz, Ogg Vorbis. Tolerances in `--check` and in the file tests: waves, underwater 10.0 s plus or minus 0.25 s; rain 3.0 s plus or minus 0.25 s; thunder 6.0 s plus or minus 0.1 s; horn 4.5 s plus or minus 0.1 s.

### Processing recipes (`tools/audio/process_prologue_audio.py`)

Pure helpers (all numpy, tested by `--selftest` on synthetic signals): `to_mono`, `resample_to`, `crossfade_loop(x, sr, loop_s, xfade_s)`, `fade_out(x, sr, fade_s)`, `rms_db`, `peak_db`, `gain_to_rms`, `gain_to_peak`, `find_peak_time`, `lowpass`, `seam_jump`.

| Output | Recipe |
|---|---|
| waves | Mono downmix; pick a 12 s window from the middle of the 300 s file where the 1 s short-term RMS stays within plus or minus 3 dB (surf swells too much for 0.25 s windows); `crossfade_loop(x, sr, 10.0, 1.0)` (take 11 s, equal-power fade the last 1.0 s into the first 1.0 s); gain to the reference RMS |
| rain | Mono; the tail from 8.6 s to 12.3 s; fail if the 0.5 s short-term RMS spread exceeds 6 dB, i.e. plus or minus 3 dB (thunder still present); `crossfade_loop(x, sr, 3.0, 0.5)` takes 3.5 s; gain to the reference RMS |
| thunder | Mono; find the crack onset `p` (first sample at 90 percent of the peak, because the source crack has a flat top); start at `p - 1.0 s` (left-pad with zeros if `p` is under 1.0 s); keep 6.0 s; exponential decay from 1.0 s with a 0.5 s time constant so the loudest sample is the crack; `fade_out` 1.0 s; 5 ms fade-in; gain to the reference peak |
| horn | Mono; resample 48 to 44.1 kHz; first blast: the 4.5 s from the first sample above -40 dBFS; `fade_out` 0.5 s; 5 ms fade-in; gain to the reference peak |
| underwater | Mono; a 12 s window where the 1 s short-term RMS is steady (within plus or minus 3 dB); 4th-order Butterworth low-pass at 400 Hz; `crossfade_loop(x, sr, 10.0, 1.0)`; gain to the reference RMS; a peak limit at -1 dBFS (the report names it if it applied) |

Loop seam rule: a loop passes when the jump from its last to its first sample is at most 3 times the 99th percentile of the absolute differences of adjacent samples of the same signal (a fixed 0.02 limit only suits tonal signals, not waves or rain). One-shots are written, decoded, and trimmed once so the decoded peak hits the reference (Vorbis overshoots by about 1 dB).

Reference levels come from `ambience_deep_water.ogg` (RMS of the mono downmix) and `hull_groan_01.ogg` (peak), measured at run time. The report line per file: `name  duration  rms_db  peak_db  bytes  seam_jump` plus the two reference values.

### Lightning envelope (`SinkingMath.lightning(t)`, local = t - 5.0)

| Local time (s) | Value | Note |
|---|---|---|
| below 0.0 | 0.0 | before the flash |
| 0.0 to 0.1 | 1.0 | main peak, rising edge 1 |
| 0.1 to 0.2 | 1.0 falling to 0.0 | decay |
| 0.2 to 0.3 | 0.0 | gap |
| 0.3 to 0.4 | 0.4 | second flicker, rising edge 2 |
| 0.4 and later | 0.0 | total 0.4 s |

Photosensitivity: two rising edges in all, and two in any 1.0 s window, below the usual limit of three per second. The flash lifts the sky background colour from (0.008, 0.01, 0.022) to (0.28, 0.34, 0.46) and the fog colour from (0.01, 0.03, 0.08) to (0.16, 0.20, 0.28). These are starting values, and the user judges them by eye. No formal photosensitivity analysis was run.

The existing `deck_light` flicker (16 steps per second, from 5.0 s to 5.5 s on small window quads) is more than three changes per second. It is not part of this spec and is not changed. It is flagged as a pre-existing risk in the docs for the user to decide.

### Prologue sound state

| Field | Type | Meaning |
|---|---|---|
| `PrologueAudio._active` | bool | true from `begin()` to `stop_all()` |
| `PrologueAudio._previous_t` | float | the clock of the last `update`, -1.0 after `begin()` |
| `PrologueAudio._players` | Dictionary | cue to `AudioStreamPlayer` |
| `PrologueAudio._counts` | Dictionary | cue to times played since `begin()` |
| `PrologueAudio._warned` | Dictionary | cue to true after one warning |
| `SinkingShot._sky_base` | Color | background colour of the copied `Environment` |

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system-essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

Reflection on redundancy: the bounded, deterministic and clamped rules of `levels(t)` are one property. The hold, fade-out and zero-afterwards rules of the three outdoor cues are one property. The drone's three window rules are one property. The lightning range and the zero-outside rule are one property. Criteria about files, scenes, credits, process and export are examples in the test groups, not properties.

### Property 1: Levels are bounded, deterministic and clamped

*For any* finite time `t`, every Level returned by `PrologueSound.levels(t)` lies in [0.0, 1.0], two calls with the same `t` return equal results, and `levels(t)` equals `levels(0.0)` for `t` below 0.0 and `levels(PrologueInfo.TOTAL_S)` for `t` above `PrologueInfo.TOTAL_S`.

**Validates: Requirements 3.1, 3.2**

### Property 2: Waves and rain fade in without decreasing

*For any* two times `a <= b` in [0.0, 0.5], the `waves` and `rain` Levels at `b` are at least their Levels at `a`; both are 0.0 at 0.0 and both equal their maximum from 0.5 s until `SinkingMath.UNDERWATER_S`.

**Validates: Requirements 3.3, 3.4**

### Property 3: Outdoor cues end with the dive

*For any* time `t` at or after `SinkingMath.UNDERWATER_S + 0.3`, the `waves`, `rain` and `thunder` Levels are 0.0, and *for any* two times `a <= b` in [`SinkingMath.UNDERWATER_S`, `SinkingMath.UNDERWATER_S + 0.3`], the Levels at `b` are at most the Levels at `a`.

**Validates: Requirements 3.5**

### Property 4: The drone follows the dive and leaves by the DAY 1 fade

*For any* time `t` below `SinkingMath.UNDERWATER_S` the `drone` Level is 0.0; *for any* `t` in [`SinkingMath.UNDERWATER_S + 1.0`, 11.0] it is the shot Level and greater than its Level *for any* `t` in [`PrologueInfo.SINKING_S`, `PrologueSound.DRONE_FADE_OUT_START_S`], where it is greater than 0.0; and *for any* `t` at or after `PrologueSound.DRONE_END_S` it is 0.0.

**Validates: Requirements 3.6, 3.7, 3.8**

### Property 5: Each one-shot is due exactly once

*For any* strictly increasing sequence of clock values that starts below 0.0 and ends at or above `PrologueInfo.SINKING_S`, the number of consecutive pairs `(p, t)` for which `one_shot_due(cue, p, t)` is true equals 1 for each of `horn`, `thunder` and `groan`.

**Validates: Requirements 3.10, 4.3**

### Property 6: Loop levels never click

*For any* time `t` and any `dt` in [0.0, 0.05], the `waves`, `rain` and `drone` Levels at `t + dt` differ from their Levels at `t` by at most `dt` times 4.0.

**Validates: Requirements 3.11**

### Property 7: The dB conversion is silent at zero and monotonic

*For any* two Levels `a <= b` in [0.0, 1.0], `to_db(a) <= to_db(b)`, `to_db(0.0)` equals `SILENT_DB`, `to_db(1.0)` equals 0.0, and no result is below `SILENT_DB`.

**Validates: Requirements 4.2**

### Property 8: Lightning is bounded and exists only in its window

*For any* finite time `t`, `SinkingMath.lightning(t)` lies in [0.0, 1.0], and it is 0.0 for `t` below `SinkingMath.LIGHTNING_S` and for `t` at or above `SinkingMath.LIGHTNING_S + 0.5`.

**Validates: Requirements 9.1, 9.2, 9.5**

### Property 9: At most two flashes in any one second

*For any* window start `s`, the number of rising edges (a sample at or below 0.05 followed by a sample above 0.05, sampled every 1/240 s) of `SinkingMath.lightning` over [`s`, `s` + 1.0] is at most 2.

**Validates: Requirements 9.6**

### Property 10: Rain strength shape

*For any* time `t`, `SinkingMath.rain_strength(t)` lies in [0.0, 1.0], is 0.0 for `t` at or after `SinkingMath.UNDERWATER_S` and for `t` at or below 0.0, is greater than 0.0 for `t` in (0.0, `SinkingMath.UNDERWATER_S`), and for any `a <= b` in [0.0, 0.5] the strength at `b` is at least the strength at `a`.

**Validates: Requirements 8.4**

## Error Handling

| Situation | Behaviour |
|---|---|
| A Prologue_File is missing or fails to load | `PrologueAudio` leaves that stream null, plays nothing for the cue, raises no error and calls `push_warning` once for the cue. The prologue continues. |
| `AudioManager.resolve_stream(&"hull_groan")` returns null | The groan is skipped; `play_count(groan)` stays 0 and one warning is recorded by the manager |
| `update(t)` before `begin()` or after `stop_all()` | Returns at once; nothing plays |
| `begin()` twice | The second call does nothing while active (no stacked players) |
| `stop_all()` twice, or on a freed player | Safe: it skips players that are not valid (`is_instance_valid`) and ends in the same state |
| One big `delta` (a frame hitch or a test) crosses several cue times | Every one-shot whose start is crossed is requested once; players whose `end_time` has passed stop in the same call |
| Skip during the flash | The shot and its `Environment` copy are freed; the next shot starts from the unflashed colour; `_restore_fog()` puts the game's fog back |
| Web audio still locked when the corridor starts (Esc key at the title is not a user activation in some browsers) | `AudioManager.start()` runs as today; the browser starts the sound after the next click. Recorded as a risk. |
| `reload_current_scene()` after a catch | The static `_prologue_seen` is true, so the prologue and its sounds do not run; `_bind_audio()` starts the Day 1 audio as before |
| The Processing_Script cannot find a source file | Exit code 2 with the missing path; no partial output is left (it writes to a temporary file, then replaces) |
| `--check` finds a file out of tolerance | Exit code 1 with one line per failed check |

## Testing Strategy

Property-based testing applies to the pure functions `PrologueSound.levels`, `one_shot_due`, `to_db`, `SinkingMath.lightning` and `SinkingMath.rain_strength`. It does not apply to the scene wiring, the files, the shader, the credits or the export; those get example-based tests and scripted checks.

- Library: gdUnit4 fuzzers. Fixed seed 42 and 500 or more iterations for each property (`FUZZER_SEED := 42`, `FUZZER_ITERATIONS := 500`).
- Each property is one test, tagged `# Feature: prologue-sound, Property N: <text>`.
- Tests assert relations (order, bounds, counts), not recomputed formulas.
- Scene tests run headless. The rain shader cannot compile headless, so tests read its parameters and its source text.
- Loudness is checked by `process_prologue_audio.py --check` and the report is recorded in `docs/progress.md`.
- `AudioManager` is an autoload, so every scene test resets it before and after (`AudioManager.reset()`), as the existing suites do.

### Group A: `test_prologue_sound.gd` (pure, 13 tests)

| Test | Checks |
|---|---|
| `test_levels_are_bounded_deterministic_and_clamped` | Property 1 |
| `test_waves_and_rain_fade_in_without_decreasing` | Property 2 |
| `test_outdoor_cues_end_with_the_dive` | Property 3 |
| `test_drone_follows_the_dive_and_leaves_by_day_start` | Property 4 |
| `test_each_one_shot_is_due_exactly_once` | Property 5 |
| `test_loop_levels_never_jump` | Property 6 |
| `test_to_db_is_silent_at_zero_and_monotonic` | Property 7 |
| `test_horn_starts_at_0_3_and_ends_before_the_fast_roll` | `horn` Level 0 before 0.3, above 0 at 0.3, 0 from 4.8; `end_time(horn)` below `FAST_ROLL_START_S` |
| `test_thunder_starts_so_the_crack_lands_on_the_flash` | `THUNDER_START_S + THUNDER_CRACK_IN_FILE_S` equals `SinkingMath.LIGHTNING_S` and `FAST_ROLL_START_S`; `thunder` Level 0 before 4.0 and above 0 at 4.0 |
| `test_groan_start_equals_groan_s` | `one_shot_start(groan)` equals `SinkingMath.GROAN_S` |
| `test_drone_is_lower_under_the_text` | `drone(12.5)` below `drone(10.5)` and above 0 |
| `test_timeline_constants_follow_the_prologue_timeline` | `DRONE_END_S` equals `SINKING_S + DAY_START_S`; every one-shot start is below `SINKING_S`; `OUTDOOR_END_S` above `UNDERWATER_S` |
| `test_unknown_cue_has_no_start_and_is_never_due` | `one_shot_start(&"nope")` is -1.0 and `one_shot_due` is false |

### Group B: `test_sinking_lightning.gd` (pure, 10 tests)

| Test | Checks |
|---|---|
| `test_lightning_is_bounded_and_zero_outside_its_window` | Property 8 |
| `test_at_most_two_flashes_in_any_one_second` | Property 9 |
| `test_rain_strength_shape` | Property 10 |
| `test_one_main_peak_at_the_fast_roll` | Sampled every 1/240 s: maximum 1.0, reached first at 5.0, held for 0.1 s, exactly one run of samples at the maximum |
| `test_one_smaller_second_flicker` | After the main peak returns to 0.0 there is exactly one more positive run, its maximum below half of the main peak |
| `test_total_duration_is_at_most_half_a_second` | Last positive sample minus first positive sample is 0.5 s or less |
| `test_exactly_two_rising_edges_in_the_whole_run` | Edge count over [0, 29] is 2 |
| `test_flash_starts_with_the_fast_roll` | `LIGHTNING_S` equals `FAST_ROLL_START_S` and `FLICKER_START_S` |
| `test_lightning_and_deck_light_do_not_read_each_other` | Reads `sinking_math.gd`; the body of `lightning` has no `deck`, and the body of `deck_light` has no `lightning` |
| `test_lightning_and_rain_are_pure_and_repeatable` | Same input, same output, across a shuffled order of calls |

### Group C: `test_sinking_shot_weather.gd` (scene, 8 tests)

| Test | Checks |
|---|---|
| `test_rain_layer_is_a_canvas_layer_with_a_shader_rect` | One `RainLayer` child of the shot; one `ColorRect` with a `ShaderMaterial`; the shader source has no `TIME` and has the uniforms `strength` and `elapsed` |
| `test_rain_is_visible_before_the_dive_and_hidden_after` | `set_time(2.0)` visible with strength above 0; `set_time(SinkingMath.UNDERWATER_S - 0.1)` visible; `set_time(SinkingMath.UNDERWATER_S + 0.1)` hidden with strength 0 |
| `test_rain_adds_no_triangle` | `triangle_total()` at most 800 at `set_time(0.0)`, 2.0 and 9.0; `triangle_counts()` has the same keys as the guard table in `test_sinking_shot.gd` |
| `test_sky_brightens_at_the_flash_and_returns` | `sky_color()` at 5.05 is brighter than at 4.9; at 5.6 equals the 4.9 value |
| `test_window_colours_ignore_the_flash` | At 5.05, `window_color(d)` equals the colour for `deck_light(d, 5.05)` for every deck; the sky differs from 4.9 |
| `test_environment_is_a_copy_per_shot` | After `set_time(5.05)` on one shot and freeing it, a new shot's `sky_color()` equals the unflashed colour |
| `test_rain_layer_is_freed_with_the_shot` | After `free()` of the shot the rain layer instance is no longer valid |
| `test_shader_parameters_follow_set_time` | After `set_time(3.0)` the layer `strength()` equals `rain_strength(3.0)` and the shader `elapsed` equals 3.0 |

### Group D: `test_prologue_audio.gd` (node, 12 tests)

| Test | Checks |
|---|---|
| `test_silent_before_begin` | After `add_child` and `update(1.0)`, `playing_count()` is 0 and `is_active()` is false |
| `test_begin_starts_the_three_loops_at_silence` | `is_playing` true for waves, rain, drone; their `volume_db` equals `SILENT_DB`; one-shots not playing |
| `test_volumes_follow_the_levels` | At t = 0.25, 3.0, 9.0, 12.5 the player volumes equal `to_db(level)` within 0.01 dB (groan base excluded) |
| `test_horn_plays_once_at_its_time` | Stepping by 0.05 s: count 0 at 0.25, 1 at 0.35, 1 at 10.0 |
| `test_thunder_plays_once_at_4_s` | Count 0 at 3.95, 1 at 4.05, 1 at 10.0 |
| `test_groan_plays_once_at_groan_s_while_the_manager_is_idle` | `AudioManager.is_running()` false; count 1 after 5.0; stream equals the `hull_groan` stream; bus `SFX`; `volume_db` equals `AudioManager.GROAN_VOLUME_DB`; `AudioManager.play_count(hull_groan)` stays 0 |
| `test_outdoor_players_stop_after_the_dive_and_the_drone_at_day_start` | At 9.0 waves, rain, thunder stopped, drone playing; at 28.0 drone stopped |
| `test_stop_all_silences_every_player_at_once_and_is_idempotent` | After updates to 6.0, `stop_all()` gives `playing_count()` 0; again gives the same |
| `test_update_after_stop_all_does_nothing_until_begin` | `update(7.0)` plays nothing; `begin()` re-arms and the one-shot counts restart at 0 |
| `test_missing_file_is_silent_and_warns_once` | `set_cue_path(horn, "res://lost_souls/audio/__missing__.ogg")`; no crash, horn count 0, no player playing for it |
| `test_buses_and_effects_are_unchanged` | `AudioServer.bus_count`, every bus volume, mute and effect count are equal before `begin()` and after `update(30.0)` and `stop_all()`; each player is on `Ambience` or `SFX` |
| `test_sources_use_no_tween_timer_or_bus_write` | Reads `prologue_audio.gd` and `prologue_sound.gd`; neither contains `create_tween`, `Timer`, `create_timer`, `add_bus`, `set_bus_volume` or `AudioServer.add_bus_effect` |

### Group E: `test_prologue_sound_flow.gd` (extends `prologue_flow_base.gd`, 13 tests)

| Test | Checks |
|---|---|
| `test_day1_audio_stays_idle_through_title_shot_and_text` | `AudioManager.is_running()` false at the title and at every `STEP_S` from the click to 27.75 s |
| `test_title_click_starts_the_prologue_sounds_not_day1_audio` | After `_begin(scene)`: the waves player plays; `AudioManager.is_running()` false |
| `test_day1_audio_starts_at_the_corridor_reveal` | Idle at 27.75 s; running at 28.0 s; the corridor viewport is visible at that time |
| `test_day1_audio_runs_after_the_natural_end` | Run to `TOTAL_S`; `AudioManager.is_running()` true; `PrologueAudio.playing_count()` 0 |
| `test_esc_at_the_title_starts_day1_audio_and_no_prologue_sound` | Esc: running; `playing_count()` 0 |
| `test_click_skip_in_the_shot_stops_every_prologue_player_and_starts_day1` | Click at 6.0 s: `playing_count()` 0 and running |
| `test_esc_skip_in_the_text_stops_the_drone_and_starts_day1` | Esc at 20.0 s: drone not playing and running |
| `test_prologue_stops_its_sounds_before_it_emits_finished` | A standalone `Prologue` (no Day1Scene) with a test handler on `finished` that records `playing_count()`; the record is 0 |
| `test_groan_is_requested_once_by_the_prologue_audio` | `PrologueAudio.play_count(groan)` 0 before 5.0, 1 after, still 1 at the end; `AudioManager.play_count(hull_groan)` 0 |
| `test_rain_is_visible_in_the_shot_before_the_dive_and_gone_after` | At 8.4 s the shot's rain layer is visible; at 8.6 s hidden |
| `test_seen_prologue_session_starts_day1_in_bind_audio` | A second scene with the seen flag set: `AudioManager.is_running()` true at once; `PrologueAudio.is_active()` false |
| `test_seam_off_starts_day1_audio_at_once` | `show_prologue` false: running at once, no prologue player |
| `test_began_is_not_connected_to_ensure_audio_started` | The connection list of `Prologue.began` has no callable named `_ensure_audio_started` |

### Group F: `test_prologue_files.gd` (files and pure parser, 9 tests) and the credits tests

| Test | Checks |
|---|---|
| `test_the_five_files_exist_and_load_as_ogg_vorbis` | `ResourceLoader.exists` and `load() as AudioStreamOggVorbis` not null for each |
| `test_each_file_is_mono` | `vorbis_channels(bytes)` equals 1 for each file (reads the Vorbis identification header) |
| `test_vorbis_channel_parser_reads_synthetic_headers` | A synthetic header with 1 and with 2 channels parses; a buffer without the marker returns 0 |
| `test_loop_flags_in_the_import_files` | `ConfigFile` reads `[params] loop`: true for waves, rain, underwater; false for thunder, horn |
| `test_loaded_stream_loop_matches_the_flag` | `AudioStreamOggVorbis.loop` equals the import flag for each |
| `test_durations_are_within_tolerance` | `get_length()` per the tolerance table |
| `test_one_shot_lengths_match_the_timeline` | Horn length within 0.1 s of `HORN_FILE_S`; thunder start plus length at least `OUTDOOR_END_S` |
| `test_cue_table_points_at_existing_files` | Every `PrologueAudio.CUE_TABLE` path that is not empty passes `ResourceLoader.exists` |
| `test_files_stay_under_the_size_budget` | Each file under 400,000 bytes and the five together under 1,500,000 bytes |

Added to `test_credits_coverage.gd` (3 tests): `test_prologue_files_are_listed_and_credited` (the five names are in the `.ogg` list and in `CREDITS.md`), `test_thunder_row_has_the_exact_attribution_text` (the exact string of Requirement 10.2 is in `CREDITS.md`, and one table row names both `prologue_rain.ogg` and `prologue_thunder.ogg`), `test_readme_credits_the_prologue_authors` (README names RandomMind, InspectorJ with the exact text, bretbernhoft and Kinoton).

### Counts

New tests: A 13 + B 10 + C 8 + D 12 + E 13 + F 9 + credits 3 = 68. Three existing tests are changed in place (no count change). The whole-suite baseline B is measured in task 1.1 (546 per `docs/progress.md`), so the final total is B + 68.

### Not tested by gdUnit4 (recorded as NOT VERIFIED)

The look of the rain and the flash, the loudness balance by ear, sample-playback looping in the browser, the audio unlock timing, the rain shader cost and the frame rate in a browser. These are the user's checks (row G in `docs/web-build.md`).

## Risks

| Risk | Detail | Mitigation |
|---|---|---|
| Web sample playback and loops | Sample playback may loop with a gap or ignore live volume changes on a looping `AudioStreamPlayer` | The loops are crossfaded offline. Fallback if a gap or a stuck volume is heard: set `playback_type` of the six players to stream playback (`AudioServer.PLAYBACK_TYPE_STREAM`). NOT VERIFIED in a browser. |
| Audio unlock now that `AudioManager.start()` runs later | The Day 1 audio starts at clock 28 s inside `_process`, not inside an input event. The title click already unlocked the page, because the prologue players start on that click. After an Esc skip from the title the first gesture may be only a key press, which some browsers do not count | Prologue players start on the click; the Esc case behaves as before. Check in Chrome: after a natural end the corridor bed is audible. NOT VERIFIED. |
| File size | Five mono files, about 33.5 s in all | Expected well under 0.5 MB; the file test caps it at 1.5 MB; the export reports the real growth against the previous publication |
| Photosensitivity | One flash with two rising edges and a 0.4 s total; the existing deck flicker is 16 steps per second on small window quads | The envelope is a tested pure function. The deck flicker is pre-existing and not changed; the user decides. No formal analysis was run. |
| Rain shader cost | One 320 x 240 shader rect, no texture | Cheap by construction; the frame rate in a browser is NOT VERIFIED |
| Rain loop repetition | The rain loop is only 3.0 s | Masked by the waves (10 s) and the thunder; the user listens |
| CC-BY attribution | No in-game credits list exists, and the web page shows no credits | Attribution lives in `CREDITS.md` and `README.md`; the user may add it to the Pages or itch.io page text. Not built. |
| Source files missing on another machine | `audio_src/` is not committed | The five `.ogg` files are committed; only a re-run of the script needs the sources |
| Existing suites that rely on the old start order | Tests above change; others may fail on the first run | The first whole-suite run after the wiring is read in full; any new failure is added to the table with its reason |

## Resolved Decisions

1. **The levels are linear gains in one dictionary**, so a future mix change edits constants only.
2. **Only the groan gets a base volume** (`AudioManager.GROAN_VOLUME_DB`), because the cue peaks near -3.3 dBFS and sat 20 dB over the bed in the earlier listening check.
3. **Thunder fades with the outdoor cues** at 8.5 to 8.8 s, although its file is 6 s long (ends at 10 s). Rain and waves are outdoor sounds; the dive cuts them all.
4. **The horn gain is constant** inside its window; the file carries its own 0.5 s fade-out, so the cut at 4.8 s makes no click.
5. **No new autoload and no `AudioManager` edit.** The test for the two autoloads still passes.
6. **`began` stays** on the `Prologue` as an unused signal, so no other script changes.
7. **Credits row:** one row for the thunder file with both outputs and the exact text; the README repeats the exact text.
8. **Row G** is added to the browser checklist, with Chrome NOT VERIFIED and Firefox deferred.

## Traceability

| Requirement | Design section | Tests | Tasks |
|---|---|---|---|
| 1 Processing | Processing recipes; Data Models | Python `--selftest`, `--check`; Group F | 1.2, 2.1, 2.2, 2.3 |
| 2 Import and buses | Data Models; PrologueAudio | Group F, Group D | 3.1, 7.1, 7.2 |
| 3 Timeline function | PrologueSound | Group A (P1 to P7) | 5.1, 5.2 |
| 4 PrologueAudio | PrologueAudio | Group D | 7.1, 7.2 |
| 5 Stop | PrologueAudio; Prologue edits | Groups D and E | 7.1, 9.1, 9.4 |
| 6 Day 1 start | Day1Scene edits | Group E; changed tests | 9.2, 9.3, 9.4 |
| 7 Groan | PrologueAudio | Groups D and E | 7.1, 7.2, 9.1, 9.3 |
| 8 Rain | RainLayer; SinkingShot edits | Groups B (P10) and C | 4.1, 4.2, 8.1, 8.2, 8.3 |
| 9 Lightning | SinkingMath additions; SinkingShot; Prologue | Groups B (P8, P9) and C | 4.1, 4.2, 8.2, 8.3, 9.1 |
| 10 Credits | Resolved Decisions | `test_credits_coverage.gd` | 11.1, 11.2 |
| 11 Tests | Testing Strategy | all | all test sub-tasks, 6, 10, 12 |
| 12 Web | Risks | export script exit codes | 13.1, 13.3 |
| 13 Docs | Risks | none | 13.2 |
| 14 Scope | Prologue and Day1Scene edits | `git diff` checks | 1.1, 12, 13.3 |
