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
| `test_one_shot_lengths_match_the_timeline` | Horn length within 0.1 s of `HORN_FILE_S`; thunder start plus length at least `DUCK_END_S` (changed in task 14.17: the thunder lasts until the end of the duck window, not `OUTDOOR_END_S`) |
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

## Change request (task 14): deck shot, lightning strike and upright sinking

This section supersedes the times, levels and shot rules of the sections above wherever they differ (the 5.0 s flash and groan, the 4.0 s thunder start, the 8.5 s dive, the 12 s shot, the one shot). Everything else stands: the five audio files, `PrologueAudio`, the Day 1 audio start, `RainLayer`, the Environment copy and the credits. The earlier sections stay as history. Every number below is a starting value; the tests assert relations, so tuning stays free as long as a relation holds. Files touched: `prologue_info.gd`, `sinking_math.gd`, `sinking_shot.gd` (+ `.tscn` unchanged), `prologue.gd`, `prologue_sound.gd`, `prologue_audio.gd`; new: `deck_math.gd`, `deck_shot.gd`, `deck_shot.tscn`. Not touched: `game/addons/`, the audio files, `audio_manager.gd`, `default_bus_layout.tres`, `day1_scene.gd`.

### Decisions

| # | Decision | Why |
|---|---|---|
| 1 | The deck shot is a separate scene and a separate pure class (`DeckShot`, `DeckMath`), not more code in `SinkingShot` or `SinkingMath` | `SinkingShot` is at 800 triangles and `SinkingMath` already has more than 20 static functions; each shot gets its own budget table |
| 2 | Both shots are children of the one `SubViewport` of the one `PS1Viewport`. Both are built at `begin()`. The Exterior_Shot is hidden (`visible = false`) until the cut. The Deck_Shot is freed at the cut. | One viewport keeps one post pass and one set of shader globals. Building both at the click moves the build cost off the cut, so the cut does not stall a frame. |
| 3 | The Deck_Shot has no `WorldEnvironment`. Its `Camera3D.environment` holds its own `Environment`. | Two `WorldEnvironment` nodes in one scene are an engine error. A camera environment overrides the world one while that camera is current. |
| 4 | The Exterior_Shot camera is not current until the cut. The Prologue calls `make_current()` on it at the cut, then frees the Deck_Shot. | One current camera at a time, no flicker between them. |
| 5 | `rock` is removed. A slow vertical `heave` (0.12 m) replaces it for the at-anchor motion. | A rock about the long axis is a roll, and the request is no roll at every t. `heave` is 0.0 from `SINK_START_S`, so the sinking stays monotone. |
| 6 | The bolt is two `QuadMesh` strips (4 triangles) in 3D, shown only while `lightning(t) >= 0.5`. One cliff box is cut (12 triangles) to pay for it. | It sits at the funnel in world space, gets the PS1 snap, and costs nothing when hidden. A 2D line would need a screen position that depends on the camera. |
| 7 | After the cut the waves and rain beds drop to a low exterior level (0.5 s ramp). | The sum of the file peaks has to stay below 0 dBFS at the crack with the +3.0 dB thunder gain. See "Sound". |
| 8 | The exterior sea amplitude rises from 0.4 m to 0.8 m (`WAVE_AMPLITUDE_M`) | The deck sea ends at 2.0 m, and a calm sea right after the cut would read as a mistake. |
| 9 | The deck fog comes from `DeckMath`, the exterior fog from `SinkingMath`, chosen by `PrologueInfo.shot_at` | The two shots need different haze, and a key with a step in `SinkingMath` would break its continuity test. |
| 10 | `PrologueInfo.CUT_S` and `SINKING_S` are the only clock literals in `PrologueInfo`; `SinkingMath` takes `CUT_S` from it | `SinkingMath` already reads `PrologueInfo`; the reverse would be a cyclic constant reference. |

### Timeline (prologue clock; the Shot_Clock is the same number)

```mermaid
gantt
    title Opening shot and sound (seconds since the title click)
    dateFormat  X
    axisFormat %s
    section Picture
    deck shot (first person)         :0, 6
    exterior, ship lit               :6, 8
    lightning strike (0.4 s)         :milestone, 7, 0
    upright sinking                  :8, 16
    underwater, city revealed        :16, 20
    text stage                       :20, 37
    section Sound
    waves and rain (rise to the cut) :0, 6
    waves and rain (exterior bed)    :6, 17
    horn                             :0, 5
    thunder (file starts 6.5, crack 7.5) :6, 12
    duck -3 dB                       :7, 9
    hull groan                       :8, 20
    drone                            :16, 36
```

| Time (s) | Event | Constant |
|---|---|---|
| 0.0 | Deck shot starts, the rain is on at full strength at once (`DeckMath.rain_strength`; only the rain sound fades in over 0.5 s), waves start, horn from 0.3 | |
| 0.0 to 6.0 | Waves and swells rise, sheets spread, sway grows | `DECK_END_S` |
| 6.0 | Hard cut to the exterior; bed levels ramp down over 0.5 s | `CUT_S` |
| 6.5 | Thunder file starts (crack 1.0 s into it) | `THUNDER_START_S` |
| 7.4 to 7.5 | Duck down to minus 3 dB | `DUCK_START_S` |
| 7.5 | Strike: flash, bolt, thunder crack, window flicker starts | `STRIKE_S` |
| 8.0 | Window lights out; ship starts to sink; hull groan | `SINK_START_S` |
| 8.5 to 9.0 | Duck back up | `DUCK_END_S` |
| about 15.8 | Last of the Hull_Top crosses the surface | `hull_top_y` |
| 16.0 | Pitch at its 4 degree maximum; sinking phase A ends | `SINK_END_S` |
| 16.5 | Camera crosses the surface; rain stops; bubbles start; waves and rain fade out over 0.3 s; drone fades in over 1.0 s | `UNDERWATER_S` |
| 19.0 | Ship at rest on the seabed (4 degrees bow down) | `SETTLE_S` |
| 17.0 to 20.0 | Fog and city reveal | `FOG_REVEAL_START_S` |
| 20.0 | Text stage; the drone has eased to its under-text level over 19.0 to 20.0 | `SINKING_S` |
| 36.0 | DAY 1 fade; reveal; the drone is silent | `DAY_START_S` plus 20.0 |
| 37.0 | End | `TOTAL_S` |

### `PrologueInfo` changes

```gdscript
enum Shot { DECK, EXTERIOR }
const CUT_S: float = 6.0
const SINKING_S: float = 20.0   # was 12.0
# TEXT_S stays DAY_START_S + DAY_FADE_S = 17.0; TOTAL_S = 37.0

## DECK below CUT_S (negative counts as 0.0), EXTERIOR from CUT_S on.
static func shot_at(elapsed: float) -> Shot:
	return Shot.DECK if maxf(elapsed, 0.0) < CUT_S else Shot.EXTERIOR
```

Line 2 of `TEXT_LINES` becomes `"The night she sank, all crew were trapped within."`. Line 1, 3, 4 and 5 stay.

### `SinkingMath` after the change

Removed (by name): the functions `rock`, `list_ease`, `roll`; the constants `LIST_START_S`, `ROCK_END_S`, `FAST_ROLL_START_S`, `ROLL_END_S`, `SURFACE_BREAK_S`, `SUBMERGED_S`, `HOLD_START_S`, `GROAN_S`, `ROLL_TOWARD_SIGN`, `LIST_MAX_RAD`, `ROLL_FINAL_RAD`, `PITCH_REST_RAD`, `ROCK_AMPLITUDE_RAD`, `ROCK_PERIOD_S`, `ROLL_SINK_M`; the `"roll"` and `"rock"` keys of `pose`; the roll-side wording of the camera comments. Kept: `clamp_time`, `smoother`, `pitch`, `ship_y`, `hull_top_y`, `ship_transform`, `pose`, `deck_out_time`, `deck_light`, `lights_on`, `lightning`, `rain_strength`, `camera_pose`, `fog_near`, `fog_far`, the bubble, foam and wave functions, `BOW_DIRECTION`, `BEAM_AXIS`, `SHIP_*`, `CITY_*`, `CAMERA_*`, `DECK_COUNT`, `BUBBLE_*`, `FOAM_COUNT`, `MAX_TRIANGLES`, `FLICKER_RATE`.

```gdscript
## Timeline (Shot_Clock seconds). The only place the shot times are written, next to PrologueInfo.
const CUT_S: float = PrologueInfo.CUT_S            # 6.0
const DECK_END_S: float = CUT_S
const STRIKE_S: float = 7.5
const SINK_START_S: float = 8.0
const SINK_END_S: float = 16.0
const UNDERWATER_S: float = 16.5
const SETTLE_S: float = 19.0
const FLICKER_START_S: float = STRIKE_S
const LIGHTS_OUT_S: float = STRIKE_S + 0.5
const LIGHTNING_S: float = STRIKE_S
const FOAM_START_S: float = SINK_START_S
const FOAM_END_S: float = SINK_END_S
const FOG_REVEAL_START_S: float = PrologueInfo.SINKING_S - 3.0   # 17.0

## Motion. Frame: the bow points along +X, the beam is Z, pitch is about Z (bow down is positive).
const PITCH_MAX_RAD: float = PI * 4.0 / 180.0
const HEAVE_AMPLITUDE_M: float = 0.12
const HEAVE_PERIOD_S: float = 3.0
const HEAVE_FADE_S: float = 1.0                # the heave fades to 0.0 over 7.0 s .. SINK_START_S
const SINK_A_DROP_M: float = 7.3               # drop at SINK_END_S
const SINK_A_END_SPEED_MPS: float = 2.0 * SINK_A_DROP_M / (SINK_END_S - SINK_START_S)   # 1.825
const SHIP_BURY_M: float = 0.6                 # the lowest corner at rest is this far below the seabed
const SHIP_REST_Y: float = -24.3               # was SEABED_Y + SHIP_EXTENT_M - SHIP_BURY_M
const FOLLOW_OFFSET_Y: float = 2.0
const FUNNEL_TOP_LOCAL: Vector3 = Vector3(-4.0, 6.0, 0.0)     # funnel centre (-4, 4.5, 0), height 3
const BOLT_VISIBLE_MIN: float = 0.5
const BOLT_WIDTH_M: float = 0.6
const WAVE_AMPLITUDE_M: float = 0.8            # was 0.4
```

`SHIP_REST_Y` follows from the lowest corner at rest: with 4 degrees of bow-down pitch the bow keel corner `(14, -1.3)` sits `14 sin 4 + 1.3 cos 4 = 2.273` m below the ship origin, so `-26 + 2.273 - 0.6 = -24.33`, rounded to -24.3 (the corner ends 0.57 m below the seabed).

```gdscript
## Slow vertical motion at anchor, in metres. 0.0 from SINK_START_S on, so the sinking is monotone.
static func heave(t: float) -> float:
	var c: float = clamp_time(t)
	var fade: float = 1.0 - smoother((c - (SINK_START_S - HEAVE_FADE_S)) / HEAVE_FADE_S)
	return HEAVE_AMPLITUDE_M * sin(TAU * c / HEAVE_PERIOD_S) * fade

## Metres below SURFACE_Y from the sinking, never decreasing.
## Phase A (SINK_START_S .. SINK_END_S): SINK_A_DROP_M * u^2, u the 0..1 position (constant acceleration;
## the waterline creeps up the hull). Phase B (SINK_END_S .. SETTLE_S): the cubic
## f(w) = mu*w + (3 - 2*mu)*w^2 + (mu - 2)*w^3 with mu chosen so the speed is continuous at SINK_END_S and
## is 0.0 at SETTLE_S. Then SURFACE_Y - SHIP_REST_Y is held.
static func drop(t: float) -> float:
	var c: float = clamp_time(t)
	if c <= SINK_START_S:
		return 0.0
	if c < SINK_END_S:
		var u: float = (c - SINK_START_S) / (SINK_END_S - SINK_START_S)
		return SINK_A_DROP_M * u * u
	var rest: float = SURFACE_Y - SHIP_REST_Y - SINK_A_DROP_M          # 17.0
	var w: float = clampf((c - SINK_END_S) / (SETTLE_S - SINK_END_S), 0.0, 1.0)
	var mu: float = SINK_A_END_SPEED_MPS * (SETTLE_S - SINK_END_S) / rest   # 0.322
	var f: float = mu * w + (3.0 - 2.0 * mu) * w * w + (mu - 2.0) * w * w * w
	return SINK_A_DROP_M + rest * f

static func ship_y(t: float) -> float:
	return SURFACE_Y + heave(t) - drop(t)

## Bow-down pitch, radians: 0.0 up to SINK_START_S, smoother to PITCH_MAX_RAD at SINK_END_S, then held.
static func pitch(t: float) -> float:
	var c: float = clamp_time(t)
	return PITCH_MAX_RAD * smoother((c - SINK_START_S) / (SINK_END_S - SINK_START_S))

## Pitch about Z only. No rotation about X (the long axis), so the roll is 0.0 at every t.
static func ship_transform(t: float) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(0.0, 0.0, -pitch(t))), Vector3(0.0, ship_y(t), 0.0))

## {pitch, ship_y, camera_position, camera_target}. There is no "roll" and no "rock" key.
static func pose(t: float) -> Dictionary

## Three points of the bolt, sky first, strike point last. The strike point is the funnel top at STRIKE_S.
static func bolt_points() -> PackedVector3Array:
	var strike: Vector3 = ship_transform(STRIKE_S) * FUNNEL_TOP_LOCAL
	return PackedVector3Array([
		strike + Vector3(-4.0, 26.0, -2.0), strike + Vector3(1.5, 11.0, 0.8), strike
	])
```

`hull_top_y(t)` keeps its body (the highest of the eight bounding-box corners under `ship_transform(t)`). With the numbers above: `hull_top_y(8.0)` is 6.0; at full pitch the stern top corner is `14 sin 4 + 6 cos 4 = 6.962` m above the origin; `hull_top_y(15.0)` is about +1.4, `hull_top_y(15.8)` about 0.0 and `hull_top_y(16.0)` about -0.34. So the last of the ship goes under at about 15.8 s, and the ship has been under for 0.7 s when the camera crosses the surface at 16.5 s.

| t (s) | `drop` (m) | `ship_y` speed (m/s) | `hull_top_y` (m) |
|---|---|---|---|
| 8.0 | 0.0 | 0.0 | 6.0 |
| 10.0 | 0.46 | 0.46 | 5.6 |
| 12.0 | 1.83 | 0.91 | 4.7 |
| 14.0 | 4.11 | 1.37 | 2.8 |
| 16.0 | 7.30 | 1.83 | -0.3 |
| 17.0 | 12.5 | 7.6 | |
| 18.0 | 20.3 | 7.0 | |
| 19.0 | 24.3 | 0.0 | |

The peak speed of phase B is about 8.1 m/s near 17.4 s, when the ship is already under water and the camera is below the surface in fog.

Lights and lightning: `FLICKER_START_S = STRIKE_S` and `LIGHTS_OUT_S = STRIKE_S + 0.5`, so the window flicker starts with the strike and every deck is dark by 8.0 s, when the ship starts to sink. `lightning` and `rain_strength` keep their bodies; `LIGHTNING_S` is now 7.5. `lightning` and `deck_light` read no common value other than `STRIKE_S`.

Foam: `foam_scale` is 0.0 outside `FOAM_START_S .. FOAM_END_S` (8.0 to 16.0) and a sine bump inside. Bubbles: `bubble_emit_time(i) = UNDERWATER_S + 0.15 i`, so bubble 0 starts at 16.5 s and bubble 23 at 19.95 s, inside the 20 s shot. The bubble functions are otherwise unchanged.

#### Camera keys (exterior; replaces the key table)

Three-quarter view off the bow (+X) on the +Z side, which is now simply the beam side. Between keys: smootherstep of the segment. Before `SINK_START_S` the target is keyed; from `SINK_START_S` the target is `(0, ship_y(t) + FOLLOW_OFFSET_Y, 0)`, which equals the keyed target `(0, 2, 0)` at 8.0 s, so there is no jump.

| t (s) | Position | Keyed target | Note |
|---|---|---|---|
| 0.0 | (25, 4, 25) | (0, 2, 0) | held to the cut, so the pose is defined on the whole clock |
| 6.0 | (25, 4, 25) | (0, 2, 0) | first exterior frame, the old opening view |
| 8.0 | (24, 3.6, 24) | (0, 2, 0) | slow push-in during the strike |
| 16.0 | (22, 3, 22) | follows the ship | above the surface; the ship goes under |
| 17.0 | (20, -3, 20) | follows the ship | the height is 0.0 at 16.5 s (`UNDERWATER_S`) |
| 19.0 | (16, -15, 16) | follows the ship | resting view among the columns |
| 20.0 | (16, -15, 16) | follows the ship | held |

Largest segment speeds (smootherstep peaks at 1.875 times the mean): 16 to 17 s: 6.6 m over 1 s, peak 12.4 m/s; 17 to 19 s: 13.4 m over 2 s, peak 12.6 m/s; both below `CAMERA_MAX_SPEED` (15). At 19.0 s the camera is 22.6 m horizontally and 7.3 m above the ship's origin line, 20 to 25 m from the five columns.

#### Fog keys (exterior; replaces the key table)

| t (s) | near | far |
|---|---|---|
| 0.0 | 30 | 160 |
| 16.0 | 30 | 160 |
| 16.5 | 3 | 32 |
| 17.0 | 3 | 32 |
| 20.0 | 4 | 80 |

`FOG_REVEAL_START_S` is 17.0, so the ship and the city are revealed in the last 3 s of the 20 s shot (far 32 to 80 m, never decreasing).

### `DeckMath`: `game/lost_souls/level/deck_math.gd`

`class_name DeckMath`, `extends RefCounted`. Static, typed, pure. Reads `SinkingMath.DECK_END_S` and `smoother`.

```gdscript
const DURATION_S: float = SinkingMath.DECK_END_S                 # 6.0
const CAMERA_BASE: Vector3 = Vector3(-9.0, 1.6, 1.8)             # eye height 1.6 m
const CAMERA_TARGET: Vector3 = Vector3(4.0, 1.0, -2.0)           # along the deck, toward the rail and sea
const DECK_LENGTH_M: float = 24.0
const DECK_WIDTH_M: float = 6.0
const RAIL_Z_M: float = -3.0
const RAIL_HEIGHT_M: float = 1.0
const SEA_BELOW_DECK_M: float = 2.4
const WAVE_AMP_START_M: float = 0.4
const WAVE_AMP_END_M: float = 2.0
const SWAY_MIN_RAD: float = PI * 0.6 / 180.0
const SWAY_MAX_RAD: float = PI * 2.5 / 180.0
const SWAY_ROLL_PERIOD_S: float = 4.0
const SWAY_PITCH_PERIOD_S: float = 3.3
const SWAY_PITCH_RATIO: float = 0.6
const SHEET_COUNT: int = 4
const SHEET_START_S: Array[float] = [0.0, 0.8, 1.6, 2.4]
const SHEET_START_EXTENT_M: Array[float] = [0.6, 0.0, 0.0, 0.0]
const SHEET_END_EXTENT_M: Array[float] = [2.0, 3.0, 4.0, 5.0]
const SHEET_LENGTH_M: Array[float] = [10.0, 13.0, 16.0, 19.0]
const SHEET_DEPTH_MAX_M: float = 0.07
const SPRAY_COUNT: int = 8
const SPRAY_PERIOD_S: float = 1.7
const FOG_NEAR_START: float = 8.0
const FOG_NEAR_END: float = 5.0
const FOG_FAR_START: float = 70.0
const FOG_FAR_END: float = 45.0

static func wave_norm(t: float) -> float          # smoother(t / DURATION_S), 0..1, never decreasing
static func wave_amplitude(t: float) -> float     # lerp(WAVE_AMP_START_M, WAVE_AMP_END_M, wave_norm)
static func wave_height(x: float, z: float, t: float) -> float   # mirror of the sea shader with wave_amplitude(t)
static func sway_amplitude(t: float) -> float     # lerp(SWAY_MIN_RAD, SWAY_MAX_RAD, wave_norm(t))
static func camera_pose(t: float) -> Dictionary   # {position, target, roll, pitch}: sway about the view axis
static func sheet_extent(i: int, t: float) -> float   # lerp(start, end, smoother((t - s_i) / (DURATION_S - s_i)))
static func sheet_coverage(t: float) -> float     # sum(extent_i * length_i) / (SHEET_COUNT * DECK_LENGTH_M * DECK_WIDTH_M)
static func sheet_depth(t: float) -> float        # SHEET_DEPTH_MAX_M * wave_norm(t)
static func sheet_tint(t: float) -> float         # wave_norm(t): 0 = wet deck colour, 1 = sea colour (the alpha stand-in)
static func spray_envelope(t: float) -> float     # wave_norm(t)
static func spray_scale(i: int, t: float) -> float    # spray_envelope(t) * max(0, sin(TAU * t / SPRAY_PERIOD_S + 0.9 * i))^2
static func spray_position(i: int, t: float) -> Vector3
static func fog_near(t: float) -> float           # lerp over 0 .. DURATION_S, FOG_NEAR_START to FOG_NEAR_END
static func fog_far(t: float) -> float
```

`camera_pose` returns `roll = sway_amplitude(t) * sin(TAU t / SWAY_ROLL_PERIOD_S)` and `pitch = SWAY_PITCH_RATIO * sway_amplitude(t) * sin(TAU t / SWAY_PITCH_PERIOD_S + 1.0)`. `|roll| <= sway_amplitude(t) <= 2.5` degrees at every t. `sheet_coverage(0)` is 0.0104 and `sheet_coverage(6)` is 0.378. All functions clamp `t` to `0 .. DURATION_S`.

### `DeckShot`: `game/lost_souls/level/deck_shot.gd` and `.tscn`

`class_name DeckShot`, `extends Node3D`. The scene holds `Camera3D` (with its own `Environment`, dark sky `Color(0.01, 0.03, 0.08)`) and one dim `DirectionalLight3D`. The script builds the rest in `_ready()` from primitive meshes and the `ps1_surface` shader, as `SinkingShot` does, and adds a `RainLayer`.

```gdscript
class_name DeckShot
extends Node3D
const MAX_TRIANGLES: int = SinkingMath.MAX_TRIANGLES
func set_time(t: float) -> void        # camera from DeckMath.camera_pose, sea elapsed and wave_amp, sheets, spray, rain
func triangle_counts() -> Dictionary   # the eight groups below
func triangle_total() -> int           # sum, counted with SinkingShot.count_triangles
func rain_layer() -> RainLayer
func camera() -> Camera3D
func sheet_node(i: int) -> MeshInstance3D
func spray_node(i: int) -> MeshInstance3D
```

Scene tree: `DeckShot / Camera3D, Moon (DirectionalLight3D), Deck, Rail, Wall, Props, Sheets (4), Spray (8), Foam (16), Sea (Sea + Horizon), RainLayer`. The deck plane lies at y = 0 (x from -12 to 12, z from -3 to 3), the rail at z = -3 (the sea side), the wall at z = +3. The sea plane is 80 m by 70 m at y = `-SEA_BELOW_DECK_M`, centred at z = -38, with `SinkingShot.SEA_SHADER_CODE` and `wave_amp = DeckMath.wave_amplitude(t)`. Water_Sheets are flat quads at y = 0.01 + 0.004 i + `sheet_depth(t)`, z from the rail to `RAIL_Z_M + sheet_extent(i, t)`, a scale of 0.001 at zero extent; each has its own `ShaderMaterial` whose `albedo_color` goes from the wet deck colour to the sea colour with `sheet_tint(t)`. Spray quads face the camera yaw, sit along the rail at x = -9 + 2.6 i and scale with `spray_scale`. The Prologue drives no per-frame code in `DeckShot` except `set_time(t)`.

#### Deck triangle table (cap 800, total 394)

| Group | Pieces | Triangles each | Group total |
|---|---|---|---|
| deck | plane 24 m by 6 m, `subdivide_width` 5, `subdivide_depth` 1 (12 cells) | 2 | 24 |
| rail | top bar box (1), mid bar box (1), post boxes (7) | 12 | 108 |
| wall | wall quad (1), window quads (3), lamp quads (2) | 2 | 12 |
| props | bollard cylinder, 6 segments, rings 1 (1) 36; bench boxes (2) 24; life ring torus, 6 by 4 (1) 48; crate box (1) 12 | | 120 |
| sheets | quads (4) | 2 | 8 |
| spray | quads (8) | 2 | 16 |
| foam | quads (16) on the sea beyond the rail, sized by `DeckMath.foam_scale(i, t)` (up to `FOAM_SIZE_PER_AMP` x `wave_amplitude(t)` on a crest, zero in a trough) | 2 | 32 |
| sea | sea plane 5 by 5 subdivisions (36 cells) 72; horizon quad (1) 2 | | 74 |
| **Total** | | | **394** |

The deck sea colour is lighter (`SEA_COLOR` 0.30, 0.42, 0.56) and its `albedo_color` lerps to `SEA_CREST_COLOR` with `wave_norm(t)`; the sea fog mix is 0.2. Both are pure functions of t.

The torus count (48) is the expected value; task 14.5 measures it with `count_triangles` and, if it differs, changes the life ring's segments until the total is at most 400. The 438 spare triangles are deliberate: the second viewport content stays cheap on a mid-range laptop.

### `SinkingShot` changes

- Triangle table (cap 800, total 792). The roll was never a geometry cost, so every group of the old table stays, except the cliffs (one box cut) and the new bolt group:

| Group | Pieces | Triangles each | Group total |
|---|---|---|---|
| ship | hull box (1), bow prism (1) | 12, 8 | 20 |
| decks | deck boxes (4) | 12 | 48 |
| lifeboats | boxes (5) | 12 | 60 |
| funnel_mast | funnel cylinder (1), mast box (1) | 36, 12 | 48 |
| windows | quads: 4 decks x 5 per side x 2 sides = 40 | 2 | 80 |
| cliffs | boxes (7, was 8) | 12 | 84 |
| ground | seabed plane (1) | 2 | 2 |
| water | sea plane 6 x 6 cells (72), horizon quad (2), foam quads (5 x 2 = 10) | | 84 |
| village | quads (14) | 2 | 28 |
| stars | quads (5) | 2 | 10 |
| city | column cylinders (5) 180, stone boxes (8) 96 | | 276 |
| bubbles | quads (24) | 2 | 48 |
| bolt | quad strips (2) | 2 | 4 |
| **Total** | | | **792** |

- The cut cliff box is the upper box of the last stack. Its three village lights move to the top of the lower box, so `VILLAGE_PER_STACK` and the 14 lights stay. If the measured total is above 800, cut further in this order: foam quads, then stars, then one lifeboat.
- A `Bolt` container with two `QuadMesh` nodes (width `BOLT_WIDTH_M`, near-white `ps1_surface` colour). `set_time` places them on the segments of `SinkingMath.bolt_points()` (faced to the camera yaw at the strike) and sets `visible = SinkingMath.lightning(t) >= BOLT_VISIBLE_MIN`. `triangle_counts()` gains `"bolt"`.
- The sea amplitude literal 0.4 in `_build_water()` becomes `SinkingMath.WAVE_AMPLITUDE_M`.
- `set_time` no longer applies a roll. Nothing else about the pose code changes.

### `Prologue` changes

- `signal cut` (emitted once). `const DECK_SCENE: PackedScene = preload("res://lost_souls/level/deck_shot.tscn")`.
- `_build_viewport()` adds both shots to `content_root()`: the Exterior_Shot first with `visible = false` and the Deck_Shot after it.
- `advance(delta)`: while `PrologueInfo.shot_at(_elapsed)` is DECK, call `_deck.set_time(_elapsed)`. On the first call that returns EXTERIOR: `_exterior.visible = true`, `_exterior.camera().make_current()`, free the Deck_Shot, emit `cut`, then call `_exterior.set_time(_elapsed)` every frame. A large `delta` that jumps over `CUT_S` still cuts once.
- `_apply_fog()`: DECK uses `DeckMath.fog_near(t)` and `fog_far(t)` and `FOG_COLOR`; EXTERIOR uses `SinkingMath` and the flash fog colour as now. `_restore_fog()` is unchanged.
- `_enter(TEXT)` and `skip()` free whichever shots exist. The audio update call is unchanged.

### Sound (`PrologueSound`, `PrologueAudio`)

```gdscript
const THUNDER_START_S: float = SinkingMath.STRIKE_S - THUNDER_CRACK_IN_FILE_S   # 6.5
const GROAN_START_S: float = SinkingMath.SINK_START_S                            # 8.0
const OUTDOOR_END_S: float = SinkingMath.UNDERWATER_S + OUTDOOR_FADE_OUT_S       # 16.8
const THUNDER_GAIN_DB: float = 3.0
const THUNDER_MAX: float = 0.75              # was 1.0, see the peak bound
const WAVES_DECK_START: float = 0.8
const WAVES_DECK_END: float = 0.95
const WAVES_EXTERIOR: float = 0.15
const RAIN_MAX: float = 0.6                  # deck level, unchanged
const RAIN_EXTERIOR: float = 0.12
const CUT_BED_FADE_S: float = 0.5
const DUCK_START_S: float = 7.4              # STRIKE_S - 0.1
const DUCK_DOWN_S: float = 0.1
const DUCK_END_S: float = 9.0
const DUCK_UP_S: float = 0.5
const DUCK_DB: float = -3.0                  # gain 0.7079
const DRONE_EASE_START_S: float = PrologueInfo.SINKING_S - 1.0                   # 19.0
const DRONE_FADE_OUT_START_S: float = PrologueInfo.SINKING_S + 13.0              # 33.0
const DRONE_END_S: float = PrologueInfo.SINKING_S + PrologueInfo.DAY_START_S     # 36.0
const FILE_PEAK_DBFS: Dictionary = { waves -0.53, rain -4.19, thunder -3.25, horn -3.28, groan -3.26, drone -8.11 }
const THUNDER_TAIL_PEAK_DBFS: float = -12.22   # thunder file from 1.5 s on
const FILE_RMS_DBFS: Dictionary = { waves -20.23, rain -20.18, thunder -17.25, horn -14.98, groan -24.74, drone -20.04 }
const THUNDER_TAIL_RMS_DBFS: float = -25.54
```

The peak and RMS values were measured on 2026-12-01 on the committed `.ogg` files with numpy (mono downmix); the thunder windows are 0.9 to 1.5 s (crack) and 1.5 to 2.0 s (tail) of the file. They are copied into the constants with a source comment; the Python `--check` already prints them.

| Cue | Level rule (t clamped to 0 .. 37) |
|---|---|
| `waves` | (`lerp(WAVES_DECK_START, WAVES_DECK_END, smoother(t / 6))` to `WAVES_EXTERIOR` over 6.0 .. 6.5) x fade-in (0 to 1 over 0.5 s) x fade-out (1 to 0 over 16.5 .. 16.8) x `duck_gain(t)` |
| `rain` | (`RAIN_MAX` to `RAIN_EXTERIOR` over 6.0 .. 6.5) x the same fades x `duck_gain(t)` |
| `horn` | `HORN_MAX` (0.7) from 0.3 s up to 4.8 s, else 0.0 |
| `thunder` | 0.0 before 6.5 s; from 6.5 s `THUNDER_MAX` x the fade-out (0 by 16.8 s) |
| `groan` | 0.0 before 8.0 s, 1.0 from 8.0 s |
| `drone` | (`DRONE_SHOT_MAX` to `DRONE_TEXT_MAX` over 19.0 .. 20.0) x fade-in (0 at 16.5 to 1 at 17.5) x fade-out (1 at 33.0 to 0 at 36.0) |

`duck_gain(t)`: 1.0 up to 7.4 s; linear to `db_to_linear(-3.0)` = 0.7079 over 7.4 .. 7.5; held to 8.5 s; linear back to 1.0 over 8.5 .. 9.0 s; 1.0 afterwards. It multiplies the waves and rain levels only, so the thunder, the groan and the horn are untouched.

`PrologueAudio._base_db(cue)` returns `AudioManager.GROAN_VOLUME_DB` for the groan, `PrologueSound.THUNDER_GAIN_DB` for the thunder and 0.0 for the rest. The thunder player therefore runs at `3.0 + to_db(0.75)` = +0.5 dB. The thunder file is not edited.

#### Peak bound and RMS estimate at the crack (7.5 s)

*(Removed: the sum-of-peaks bound is replaced by the measured mix, see "Measured mix".)* `peak_bound_dbfs(t, bus_db = 0.0)` was 20 log10 of the sum, over every active cue, of `10^((file_peak + base_db + to_db(level) + bus_db) / 20)`. Active means level above 0.0 and, for a one-shot, started and not past its file length. The thunder uses the tail peak from file time 1.5 s (prologue 8.0 s). The bus volumes of `Ambience`, `SFX` and `Master` are 0 dB in `default_bus_layout.tres`; the test reads them from `AudioServer`.

| Cue at 7.5 s | File peak (dBFS) | Base gain (dB) | Level | `to_db` (dB) | Duck (dB) | Peak (dBFS) | Linear |
|---|---|---|---|---|---|---|---|
| thunder | -3.25 | +3.0 | 0.75 | -2.50 | | -2.75 | 0.7285 |
| waves | -0.53 | 0 | 0.15 | -16.48 | -3.0 | -20.01 | 0.0999 |
| rain | -4.19 | 0 | 0.12 | -18.42 | -3.0 | -25.61 | 0.0525 |
| horn (ended 4.8 s), groan (starts 8.0 s), drone (starts 16.5 s) | | | 0 | | | silent | 0 |
| **Sum (worst case, all peaks coincide)** | | | | | | **-1.10** | **0.8809** |

Other instants of the same bound: 7.3 s (before the duck) -0.50 dBFS; 8.0 s (thunder tail -11.72, groan -13.26, ducked waves and rain) -4.04 dBFS; 9.0 s and later at most -3.2 dBFS. Over 6.5 s to 37 s the bound never reaches 0.0 dBFS; its maximum is at 7.3 to 7.4 s.

The realistic estimate adds powers: thunder crack window RMS `-17.25 + 3.0 - 2.50` = -16.75 dBFS, waves -39.71, rain -41.60, total -16.71 dBFS RMS. With the 14 dB crest of the thunder file (peak -3.25 against RMS -17.25) the expected peak is about -2.7 dBFS, which matches the thunder alone.

Why `THUNDER_MAX` is 0.75 and the exterior beds are 0.15 and 0.12: at level 1.0 the +3.0 dB thunder alone peaks at -0.25 dBFS (0.972 linear), which leaves 0.028 for everything else. A master limiter is not allowed and no bus effect may change at runtime, so the mitigation is pure gains. The thunder is 0.5 dB above the old thunder in absolute level and about 13 dB above the ducked beds. The cost is a quiet exterior bed from 6.0 s: the ship scene sounds hushed until the dive, with the thunder and the groan in front. The user tunes this by ear; the bound test keeps any retune below 0 dBFS.

The deck mix is not covered by the asserted bound: at 4.0 s the horn (0.480), waves (0.864) and rain (0.370) give a worst-case sum of +4.7 dBFS, the same kind of figure as the old mix (+5.2 dBFS at 5.0 s: thunder 0.688, waves 0.753, rain 0.370). The realistic RMS estimate at 4.0 s is -15.7 dBFS, and the three file peaks are not expected to coincide (the waves file has a 19.7 dB crest). `rms_estimate_dbfs(t)` is asserted at or below -10 dBFS at every t.

### Correctness Properties (task 14)

Properties 1 to 10 above stand, with these changes: Property 2 is replaced by Property 11 (the waves level now rises over the deck shot, so "equal to their maximum from 0.5 s" no longer holds); Properties 3, 4, 5, 6, 8, 9 and 10 read their times from constants and stay as written, with Property 4's literal 11.0 read as `PrologueSound.DRONE_EASE_START_S`. Each property below is one fuzzed test (seed 42, 500 iterations) tagged `# Feature: prologue-sound, Property N: <text>`.

### Property 11: Waves rise over the deck shot and rain is on
*For any* two times `a <= b` in [0.5, `CUT_S`], the `waves` Level at `b` is at least the Level at `a`, and *for any* `t` in [`RAIN_FADE_IN_S`, `CUT_S`] the `rain` Level equals `RAIN_MAX` times the fade-in, which is `RAIN_MAX`.
**Validates: Requirements 19.2, 16.10**

### Property 12: The duck is a bounded multiplier that touches only waves and rain
*For any* time `t`, `duck_gain(t)` lies in [0.7079, 1.0], is 1.0 for `t` below `DUCK_START_S` and at or above `DUCK_END_S`, equals 0.7079 on [`STRIKE_S`, `DUCK_END_S - DUCK_UP_S`], and the `thunder`, `groan`, `horn` and `drone` Levels do not depend on it.
**Validates: Requirements 19.5, 19.6**

### Property 13: The peak bound stays below 0 dBFS from the thunder start
*For any* time `t` in [`THUNDER_START_S`, `TOTAL_S`], `peak_bound_dbfs(t)` is below 0.0, and at `STRIKE_S` it is at most -1.0; *for any* `t` the `rms_estimate_dbfs(t)` is at most -10.0.
**Validates: Requirements 19.7, 19.8, 19.9**

### Property 14: The ship has no roll at any time
*For any* `t` in [0.0, `SINKING_S`], the basis of `ship_transform(t)` has `y.z` and `z.y` equal to 0.0 within 1e-6, the angle between the ship's up axis and world up is at most `PITCH_MAX_RAD`, and `pose(t)` has neither a `"roll"` nor a `"rock"` key.
**Validates: Requirements 17.5, 17.6**

### Property 15: The ship goes down and never rises
*For any* two times `a <= b` in [`SINK_START_S`, `SINKING_S`], `ship_y(b) <= ship_y(a)` and `pitch(b) >= pitch(a)`; `ship_y` equals `SHIP_REST_Y` for `t` in [`SETTLE_S`, `SINKING_S`]; and *for any* `t` in [`SINK_START_S`, `SINK_END_S`] the speed `(ship_y(t) - ship_y(t + 0.01)) / 0.01` is at most 3.0 m/s.
**Validates: Requirements 17.6, 17.7, 17.9**

### Property 16: The hull top crosses the surface between 15 s and 16 s
*For any* `t` at or below `SINK_END_S - 1.0`, `hull_top_y(t)` is above `SURFACE_Y`, and `hull_top_y(SINK_END_S)` is below `SURFACE_Y`.
**Validates: Requirements 17.8**

### Property 17: The exterior camera is continuous, bounded and on the bow and beam side
*For any* `t` in [0.0, `SINKING_S`], the camera position has x > 0 and z > 0, the speed between `t` and `t + 1/60` is at most `CAMERA_MAX_SPEED`, the target equals `(0, ship_y(t) + FOLLOW_OFFSET_Y, 0)` from `SINK_START_S`, and the camera height is 0.0 within 0.01 at `UNDERWATER_S`.
**Validates: Requirements 17.10, 17.11**

### Property 18: Exactly one flash at the strike
*For any* `t` the lightning is 0.0 outside [`STRIKE_S`, `STRIKE_S + 0.4`), the number of rising edges over the whole shot is at most 2, and *for any* `t` the Bolt is visible exactly when `lightning(t) >= BOLT_VISIBLE_MIN`.
**Validates: Requirements 17.1, 17.2**

### Property 19: The bolt ends on the funnel
*For any* instant, `bolt_points()` has 3 points, its last point equals `ship_transform(STRIKE_S) * FUNNEL_TOP_LOCAL`, and its first point is at least 20 m above the last.
**Validates: Requirements 17.3**

### Property 20: The deck waves, sway, sheets and spray only grow
*For any* two times `a <= b` in [0.0, `DECK_END_S`], `wave_amplitude`, `sway_amplitude`, `sheet_coverage`, `sheet_depth`, `sheet_tint`, `spray_envelope` and every `sheet_extent(i, ...)` at `b` are at least their values at `a`; `sway_amplitude` is an affine function of `wave_amplitude`; `|camera roll| <= sway_amplitude(t)`; and `0 < sheet_coverage(t) < 0.5`.
**Validates: Requirements 16.4, 16.6, 16.7, 16.8, 16.9**

### Property 21: The deck wave mirrors the sea shader and stays bounded
*For any* `x`, `z` and `t`, `|DeckMath.wave_height(x, z, t)| <= wave_amplitude(t)`, and two calls with the same arguments return the same value.
**Validates: Requirements 16.5, 15.7**

### Property 22: The shot at a time
*For any* `t` below 0.0 `shot_at(t)` is DECK; *for any* `t` in [0.0, `CUT_S`) it is DECK; *for any* `t` at or above `CUT_S` it is EXTERIOR; and over any increasing sequence of times the number of changes is at most 1.
**Validates: Requirements 15.3, 15.4**

### Tests replaced and changed (by file and name; none is weakened)

A "replaced" test asserted the roll, the capsize, the 12 s shot or the 5.0 s timing. Its replacement asserts the equivalent relation of the new behaviour. An "updated" test keeps its assertion and reads new constants.

| File | Old test | Disposition |
|---|---|---|
| `test_sinking_math.gd` | `test_roll_never_decreases_and_is_clamped` | Replaced by `test_roll_is_zero_at_every_time` (Property 14) |
| | `test_roll_is_zero_before_the_list_and_ends_near_100_degrees` | Replaced by `test_pitch_is_zero_before_the_sinking_and_ends_at_the_maximum` |
| | `test_list_reaches_about_20_degrees_before_the_fast_roll` | Replaced by `test_ship_never_lists_beyond_the_pitch_maximum` |
| | `test_rocking_stays_within_2_degrees_and_stops` | Replaced by `test_heave_is_bounded_and_stops_before_the_sinking` |
| | `test_ship_never_rises_and_is_falling_during_the_fast_roll` | Replaced by `test_ship_goes_down_and_never_rises_from_8_to_20` (Property 15) |
| | `test_pose_holds_for_the_last_second` | Updated (holds from `SETTLE_S`) |
| | `test_duration_is_twelve_seconds` | Replaced by `test_duration_is_twenty_seconds_and_the_times_are_ordered` |
| | `test_camera_moves_without_jumps`, `test_camera_starts_above_and_ends_below_the_water`, `test_camera_follows_the_ship_and_keeps_it_in_frame`, `test_ship_fills_about_a_third_of_the_frame_at_the_start` (read at `CUT_S`) | Updated |
| | `test_fog_reveals_the_city_in_the_last_three_seconds`, `test_lights_are_on_before_and_off_after_the_flicker`, `test_lights_go_out_deck_by_deck_within_half_a_second` | Updated (constants) |
| | `test_bubble_count_is_between_20_and_30_and_sizes_are_small`, `test_bubbles_are_world_space_and_rise` | Updated (emit from `UNDERWATER_S`) |
| | `test_foam_only_during_the_roll` | Replaced by `test_foam_only_during_the_sinking` |
| | `test_wave_is_bounded_and_pure` | Updated (0.8 m) |
| | `test_ship_rests_tilted_partly_buried_among_the_city` | Replaced by `test_ship_rests_upright_on_the_seabed` (lowest corner 0.3 to 1.0 m below the seabed, tilt at most 4 degrees) |
| | `test_pose_is_pure` | Updated |
| `test_sinking_camera_timing.gd` | `test_frame_constants_state_bow_and_roll_sign` | Replaced by `test_frame_constants_state_the_bow_and_no_roll_constant_exists` |
| | `test_camera_is_three_quarter_off_the_bow` | Updated (6.0 to 16.0 s) |
| | `test_camera_is_on_the_roll_toward_side` | Replaced by `test_camera_stays_on_the_bow_and_beam_side` (Property 17) |
| | `test_key_times_follow_the_request` | Replaced by `test_key_times_follow_the_new_timeline` (6, 8, 16, 17, 19, 20; strike 7.5; underwater 16.5) |
| | `test_hull_is_partly_above_the_water_at_8_seconds` | Replaced by `test_hull_top_is_above_the_water_until_15_s_and_under_at_16_s` (Property 16) |
| | `test_final_drop_takes_at_least_one_and_a_half_seconds` | Replaced by `test_waterline_creeps_up_the_hull_at_most_3_mps` and `test_the_last_drop_ends_at_the_settle_time` |
| | `test_camera_speed_is_bounded_and_follows_the_ship` | Updated (Property 17) |
| `test_sinking_shot.gd` | `test_total_triangles_within_the_cap`, `test_group_triangles_within_the_table` | Updated (cliffs 84, bolt 4, sum 792) |
| | `test_set_time_applies_the_pose`, `test_lights_go_out_per_deck`, `test_bubbles_in_world_space` | Updated (times; no roll) |
| | `test_foam_quads_only_during_the_roll` | Replaced by `test_foam_quads_only_during_the_sinking` |
| | `test_cliffs_are_irregular_and_graded` | Updated (7 boxes; still graded dark below, light above) |
| | New tests | None here: the file already has 19 tests and gdlint allows 20. The two bolt tests go to `test_sinking_shot_weather.gd` (8 + 2 = 10), which holds the flash tests. |
| `test_sinking_shot_weather.gd` | `test_rain_is_visible_before_the_dive_and_hidden_after`, `test_sky_brightens_at_the_flash_and_returns`, `test_exactly_one_main_flash_and_a_smaller_flicker`, `test_window_colours_ignore_the_flash`, `test_deck_flicker_does_not_touch_sky_or_fog` | Updated (7.5 s, 16.5 s) |
| `test_sinking_lightning.gd` | `test_flash_starts_with_the_fast_roll`, `test_one_main_peak_at_the_fast_roll` | Replaced by `test_flash_starts_at_the_strike`, `test_one_main_peak_at_the_strike` |
| | `test_rain_is_one_before_the_dive_and_zero_from_it`, `test_lightning_and_deck_light_do_not_read_each_other` | Updated (16.5 s; share only `STRIKE_S`) |
| `test_prologue_info.gd` | `EXPECTED_LINES` line 2; lines 45, 53, 65, 67 (12.0, 29.0, stage 12.0, done 29.0) | Updated (the new line 2; 20.0, 37.0) |
| `test_prologue_sound.gd` | `test_horn_starts_at_0_3_and_ends_before_the_fast_roll`, `test_thunder_starts_so_the_crack_lands_on_the_flash`, `test_groan_start_equals_groan_s`, `test_waves_and_rain_fade_in_without_decreasing`, the literal 29.0 in `test_unknown_cue_has_no_start_and_is_never_due` | Renamed `test_horn_ends_before_the_strike`, `test_thunder_crack_lands_on_the_strike`, `test_groan_starts_with_the_sinking`; replaced by Property 11 `test_waves_rise_over_the_deck_shot_and_rain_is_on`; the literal becomes `TOTAL_S`. `test_drone_follows_the_dive_and_leaves_by_day_start`, `test_drone_is_lower_under_the_text` and `test_timeline_constants_follow_the_prologue_timeline` are updated to the new constants. |
| `test_prologue_audio.gd` | line 110 `test_groan_plays_once_at_groan_s_while_the_manager_is_idle`, line 130 `audio.update(28.0)` | Updated (8.0 s; 36.0 s) |
| `test_prologue_flow_view.gd` | `test_hull_groan_requested_once_during_the_roll` (line 11 reads `GROAN_S`) | Renamed `..._at_the_start_of_the_sinking`, reads `SINK_START_S` |
| `test_prologue_gating_view.gd` | lines 98 and 99 (`fog_near(2.0)` at 2 s) | Updated: at 2.0 s the deck fog is expected (`DeckMath.fog_near(2.0)`); an added assertion for 7.0 s expects `SinkingMath.fog_near(7.0)` |
| `test_prologue_sound_flow.gd` | `test_groan_is_requested_once_by_the_prologue_audio` (lines 141, 146), `test_thunder_plays_at_4_seconds`, `test_rain_is_visible_in_the_shot_before_the_dive_and_gone_after` (lines 173 to 180) | Updated (`SINK_START_S`); renamed `test_thunder_plays_at_6_5_seconds`; reads the exterior shot's total |
| `test_prologue_flow.gd`, `test_prologue_gating.gd`, `test_day_line.gd`, `test_prologue_layout.gd` | use `PrologueInfo.SINKING_S` plus an offset | Updated by constants only; run to confirm |
| `test_prologue_forbidden_names.gd` | scene scan | Also scans `deck_shot.tscn` and `deck_shot.gd` |
| `test_prologue_gating_view.gd`, `test_prologue_sound_flow.gd` | `test_prologue_nodes_freed_after_finish`, the rain test: `get("_shot")` | Task 14.12 renamed the field: they read `_exterior` / `exterior_shot()`; the freed test also asserts `deck_shot()` is null (added in 14.13) |
| `test_prologue_properties.gd` | `TAIL_ADVANCE_S` 30.0 | Found by the whole suite in 14.17: the single tail step of 30 s no longer reaches the end of the 37 s timeline, so `test_stage_sequence_and_single_finish_for_any_deltas_and_skip` never finished (200 failures). The constant is now `PrologueInfo.TOTAL_S + 1.0`; no assertion changed |
| (code) `sinking_shot.gd` | `camera()` accessor | Added in 14.13: `Prologue._do_cut()` (14.12) calls `_exterior.camera()`, which did not exist, so every flow past 6.0 s failed |
| `test_prologue_files.gd` | `test_one_shot_lengths_match_the_timeline` | Rule changed in task 14: the thunder start plus its length must reach `DUCK_END_S` (9.0 s), not `OUTDOOR_END_S`. The 6 s file starting at 6.5 s ends at 12.5 s, so it passes. |

Every other reference found by `Select-String` for `SINKING_S`, `GROAN_S`, `FAST_ROLL_START_S`, `UNDERWATER_S`, `ROLL_END_S`, `SETTLE_S`, `capsiz` and the literals 12.0, 28.0 and 29.0 in `game/tests` is a different identifier (`ROLL_LOW` of the audio logic test, the `PANEL_MARGIN` of 12.0, the stalker `roll`) and does not change.

### New test groups (task 14)

| Group | File | Tests |
|---|---|---|
| H | `test_deck_math.gd` (pure) | Properties 20, 21; `test_constants_state_the_eye_height_and_the_duration`; `test_fog_thins_over_the_deck_shot`; `test_functions_are_pure_and_clamped` |
| I | `test_deck_shot.gd` (scene) | `test_deck_shot_is_within_the_cap_and_matches_the_table`; `test_every_mesh_uses_ps1_surface_except_the_sea`; `test_sea_uses_the_sea_shader_and_the_amplitude_rises`; `test_sheets_grow_and_spray_follows_the_envelope`; `test_camera_is_at_eye_height_and_sways`; `test_rain_layer_is_visible_from_the_fade_in_to_the_cut`; `test_no_new_shader_file_and_no_tween`; `test_no_player_and_no_hud_nodes` |
| J | `test_prologue_shots.gd` (extends `prologue_flow_base.gd`) | `test_deck_shot_shows_from_0_to_6_and_the_exterior_from_6`; `test_the_cut_happens_once`; `test_a_large_step_over_the_cut_cuts_once`; `test_text_starts_at_20_seconds`; `test_rain_is_visible_before_16_5_and_gone_after`; `test_underwater_at_16_5`; `test_skip_during_the_deck_shot_frees_both_shots`; `test_both_shots_are_within_800_triangles`; `test_fog_follows_the_active_shot` |
| A (extended) | `test_prologue_sound.gd` (13 tests, limit 20) | Properties 11, 12, 13 and the replaced cue-time tests |
| D (extended) | `test_prologue_audio.gd` | `test_thunder_gain_is_applied_in_base_db` |
| K | `test_sinking_strike.gd` (pure; `test_sinking_math.gd` has 20 tests, the gdlint limit) | `test_sinking_math_has_no_roll_constants`; Property 19 (bolt points); `test_heave_is_zero_from_the_sinking_start`; `test_drop_is_continuous_in_position_and_speed` |
| L | `test_prologue_info.gd` (extended) | Property 22 (`shot_at`); the exact new line 2 inside the existing line test |

Property tests use seed 42 and 500 iterations. The `test_sinking_math_has_no_roll_constants` test reads `SinkingMath.new().get_script().get_script_constant_map()` and `get_script_method_list()` and asserts that none of the removed names exists.

### Windowed contact sheet (reported, not asserted)

A script outside the repo, `%TEMP%\prologue_contact\contact.gd` (extends `SceneTree`), uses the same setup as the earlier renders (task 13.8 of the prologue spec): `res://addons/ps1_resurrect/nodes/ps1_viewport.tscn`, `own_world_3d = true` on its `content_root()`, a `PS1Settings` duplicate with `Prologue.FOG_COLOR`, and it drives the fog every frame (the earlier lesson: undriven fog makes the ship black): for the deck shot `DeckMath.fog_near(t)` and `fog_far(t)`, for the exterior `SinkingMath.fog_near(t)` and `fog_far(t)`, with the fog colour lerped to the flash fog colour by `SinkingMath.lightning(t)`. It mounts `deck_shot.tscn` for the deck frames and `sinking_shot.tscn` for the exterior frames, calls `set_time(t)`, awaits three process frames and saves `get_root().get_texture().get_image()`.

Frames (17): deck 0.0, 1.5, 3.0, 4.5, 5.9; exterior 6.0, 7.0, 7.5, 7.55, 8.0, 10.0, 12.0, 14.0, 16.0, 16.5, 18.0, 19.9. Output: `%TEMP%\prologue_contact\frame_<t>.png` and `contact_sheet.png`, a grid of 5 columns with the time as a label on every frame. The sheet is composed with Python 3.12 (`C:\Users\lophiiformes\AppData\Local\Programs\Python\Python312\python.exe`), where Pillow 12.3.0 and numpy 2.1.1 are installed (checked 2026-12-01); if the import fails the script composes the sheet in GDScript with `Image.blit_rect`. The report lists the mean luminance of each frame and the path of the sheet. It says nothing about how the frames look. No PNG is copied into the repo.

### Risks (task 14)

| Risk | Handling |
|---|---|
| Both shots live in one world: the hidden Exterior_Shot's lights or sea could show in the deck frames | The exterior root is `visible = false` until the cut; `test_deck_shot_shows_from_0_to_6_and_the_exterior_from_6` and the contact sheet frames 0 to 5.9 check it. Not verified in a browser. |
| The Exterior_Shot's `RainLayer` is a `CanvasLayer`, which does not inherit the hidden state | Its strength is 0.0 and it is hidden until the first `set_time` at the cut; a test asserts it is hidden before the cut |
| Flash, bolt and the 8 steps per second window flicker follow each other within 0.6 s | The flash and its flicker are unchanged (at most two rising edges, 0.4 s); the window flicker is the pre-existing 16 steps per second on small quads. No formal photosensitivity analysis was run. Flagged for the user. |
| The bed drops at the cut from 0.95 to 0.15 (waves) | A deliberate, bounded change that the user can retune; the bound test keeps the crack below 0 dBFS |
| The deck worst-case peak sum is +4.7 dBFS | Same kind as the old mix; the RMS estimate is asserted; the real peaks rarely coincide. Loudness by ear stays the user's check. |
| The ship drops 17 m in 3 s after 16.0 s | It is under water and in fog by then; the camera speed is bounded; the contact sheet frames 16.0 to 19.9 are the check |
| Cutting a cliff box changes the skyline | One box of eight, on the farthest stack; the contact sheet frames 6.0 to 8.0 show it |
| Affine texture warp is not visible because both shots use flat colours | Same as the exterior today; no texture is added |
| The thunder is only +0.5 dB louder in absolute terms | Stated above; relative to the ducked beds it is about 13 dB louder |
| Real browser behaviour (two viewports' worth of nodes, the hitch at the cut, the sound at the strike, the frame rate) | NOT VERIFIED; row G of `docs/web-build.md`. Firefox deferred by the user. |

### Traceability (task 14)

| Requirement | Design section | Tests | Tasks |
|---|---|---|---|
| 15 Timeline | Timeline; PrologueInfo; SinkingMath | Properties 14, 15, 22; Group J | 14.1, 14.2, 14.3, 14.10 |
| 16 Deck shot | DeckMath; DeckShot; Prologue | Properties 11, 20, 21; Groups H, I, J | 14.4, 14.5, 14.6, 14.7 |
| 17 Exterior | SinkingMath; SinkingShot | Properties 14 to 19; changed tests | 14.2, 14.3, 14.8, 14.9 |
| 18 Budgets | Both triangle tables | `test_sinking_shot.gd`, Group I, Group J | 14.5, 14.8 |
| 19 Sound | Sound | Properties 11 to 13; Group A; `test_prologue_audio.gd` | 14.11, 14.12 |
| 20 Text | PrologueInfo | `test_prologue_info.gd` | 14.1 |
| 21 Tests, docs, publication | Tests; contact sheet | the whole suite | 14.13 to 14.19 |

## Change request 2 (task 15): louder thunder, rain to the end, rougher sea, fade to black

This section supersedes the numbers of the sections above wherever they differ: the thunder gain and level, the duck depth, the exterior rain level, the exterior waves level, the sea amplitude, the foam window, the peak bound range and the hard cut from the underwater shot to the text. Everything else stands. Files touched: `prologue_sound.gd`, `prologue_audio.gd`, `prologue_info.gd`, `prologue.gd`, `sinking_math.gd`, `sinking_shot.gd`, `tools/audio/process_prologue_audio.py`, `CREDITS.md`, `prologue_thunder.ogg` (rebuilt), and one new file `prologue_surf.ogg` (+ import). Not touched: `game/addons/`, `audio_manager.gd`, `default_bus_layout.tres`, `day1_scene.gd`, `deck_shot.gd`, `deck_math.gd`, `product.md`. Every number below was computed on 2026-12-02 from the committed files and the local sources with numpy, on the float signal before Vorbis coding (called the prototype). Task 15.3 builds the real files and copies the measured values into the constants; the relations (peak, RMS floor, bound) must hold with the stated margins.

### Decisions (task 15)

| # | Decision | Why |
|---|---|---|
| 1 | The thunder gain is +6.0 dB with `THUNDER_MAX` 1.0, and the file is processed to a peak of -10.5 dBFS, not -1 dBFS | A file at -1 dBFS plus 6 dB would peak at +5 dBFS. The hard targets are the combined peak bound at 7.5 s (at most -1 dBFS) and +5 dB of RMS. See "Thunder arithmetic". |
| 2 | The "louder tail" is made by a `tanh` soft limiter (k = 2.0) in the file, with the 0.5 s exponential decay removed | The decay of the first build cut the rumble after the crack. The limiter lifts the rumble against the crack, so the RMS rises while the peak stays at the ceiling. |
| 3 | The Peak_Bound is asserted at most -1.0 dBFS over the whole prologue, 0 to `TOTAL_S` (replaced by the measured offline mix, Property 29: the sum-of-peaks bound was removed) | The first build left the worst case, up to +5.5 dBFS, unasserted. That is not shippable. The requested levels were kept and the files changed instead. See "Measured mix". |
| 4 | The rain Level is `RAIN_MAX` x `SinkingMath.rain_strength(t)` x `duck_gain(t)`, and the rain picture and the rain sound fade over the last `RAIN_FADE_OUT_S` before `UNDERWATER_S` | One function and one constant, so sound and picture cannot drift apart. The rain picture must stay 0.0 from `UNDERWATER_S` on (Requirement 17.14), so the fade ends at `UNDERWATER_S` and does not start there. The deck level therefore holds until 16.2 s, 0.3 s shorter than the request. A fade that starts at `UNDERWATER_S` would draw rain streaks under water until 16.8 s. |
| 5 | A second wave layer `prologue_surf.ogg` is added | It is cheap: 77,127 bytes in the prototype (about 9 percent of the 878,316 byte pack, 1 percent of the 8 MB budget), no new processing step beyond a low-shelf filter, one table row in `PrologueAudio`, the same CC0 source. A louder `waves` alone would be only louder, not rougher. |
| 6 | The crest is sharpened with a zero-mean second harmonic in the vertex and in the fragment, and the white comes from per-pixel whitecaps | The sea plane has 6 x 6 cells of 66.7 m. Its vertices cannot show a 30 m crest, and extra triangles are not free (exterior at 792 of 800). The per-pixel wave value costs no triangle. |
| 7 | The foam quads sit on `sea_mesh_height`, not on `wave_height` | The drawn mesh is the interpolation of the node heights. The CPU wave height differs from it by up to 1.36 m at 1.6 m amplitude (measured at the foam positions, 7.5 s to 16.5 s). A foam quad on `wave_height` would sink into the mesh. |
| 8 | The fade is a black `ColorRect` above the viewport, and the viewport is hidden from 19.5 s | A `modulate` on the PS1Viewport may be overwritten by its post shader (not checked). A sibling rect cannot. Hiding the viewport from 19.5 s draws no underwater frame and stops its rendering. |
| 9 | The fade is linear | One thing less to explain. The ramp is 1.5 s long and monotone. |

### Timeline (changes only; prologue clock)

| Time (s) | Event | Constant |
|---|---|---|
| 0.5 to 16.2 | Rain Level 0.6 (deck level), ducked only 7.4 to 9.0 s | `RAIN_MAX` |
| 6.5 to 8.0 | Waves hold 0.15 (ducked 7.4 to 9.0 s) | `WAVES_EXTERIOR` |
| 7.4 to 7.5 | Duck down to -6.0 dB (gain 0.5012) | `DUCK_DB` |
| 7.5 | Strike; the thunder crack peaks at -4.5 dBFS as played | `STRIKE_S` |
| 8.0 to 16.0 | Waves 0.15 to 0.95, surf 0 to 0.7, sea amplitude 0.8 to 1.6 m, crest 0 to 0.4, whitecap threshold 1.0 to 0.7, foam grows and moves inboard (foam shown 8.0 to 16.5) | `SINK_START_S`, `SINK_END_S` |
| 16.2 to 16.5 | Rain picture and rain Level fall from 1.0 to 0.0 | `UNDERWATER_S - RAIN_FADE_OUT_S` |
| 16.5 | Waves, surf and thunder start their 0.3 s fade-out; the drone starts | `UNDERWATER_S` |
| 18.0 to 19.5 | Black overlay 0 to 1 over the underwater shot; the drone carries on | `FADE_START_S`, `FADE_END_S` |
| 19.5 to 20.0 | Shot viewport hidden; black screen | `FADE_END_S` |
| 20.0 | Text stage (black background, line 1 fades in) | `SINKING_S` |

### Thunder arithmetic

Notation: a Level `L` gives `to_db(L)` = 20 log10 L. A played peak is `file peak + base gain + to_db(L) + duck`.

Cues active at the crack (7.5 s), duck -6.0 dB, all file peaks assumed to coincide:

| Cue | File peak (dBFS) | Base gain (dB) | Level | `to_db` (dB) | Duck (dB) | Peak (dBFS) | Linear |
|---|---|---|---|---|---|---|---|
| rain | -4.19 | 0 | 0.6 | -4.44 | -6.0 | -14.63 | 0.1851 |
| waves | -0.53 | 0 | 0.15 | -16.48 | -6.0 | -23.01 | 0.0708 |
| surf, groan, horn, drone | | | 0 | | | silent | 0 |
| **Sum without the thunder** | | | | | | | **0.2559** |

A bound of -1.0 dBFS is a linear sum of 0.8913. The thunder may therefore add at most 0.8913 - 0.2559 = 0.6354, which is -3.94 dBFS as played. With `THUNDER_GAIN_DB` 6.0 and `THUNDER_MAX` 1.0 the file peak may be at most -9.94 dBFS.

| Option | Thunder played (dBFS) | Sum | Bound at 7.5 s |
|---|---|---|---|
| File at -1.0 dBFS (request) | +5.0 | 1.8 + 0.2559 | +6.4 dBFS |
| File at -9.94 dBFS (limit) | -3.94 | 0.8913 | -1.00 dBFS (no margin for the Vorbis trim of 0.05 dB) |
| **File at -10.5 dBFS (chosen, Thunder_Ceiling)** | **-4.50** | 0.5957 + 0.2559 = 0.8516 | **-1.39 dBFS** |
| Commit `1a2d75e` (file -3.25, +3.0 dB, level 0.75) | -2.75 | 0.8809 | -1.10 dBFS |

So the request "peak-limit the file to -1 dBFS and raise the gain to +6.0" cannot hold with the loud rain. The two hard targets hold with the ceiling at -10.5 dBFS: the bound at 7.5 s is -1.39 dBFS (0.39 dB margin) and the thunder is clearly louder (below). The offline limiter is therefore part of the recipe with the ceiling -10.5 dBFS, and the number -1 dBFS belongs to the combined bound.

Thunder loudness as played, RMS over 7.5 s to 10.0 s (file window 1.0 s to 3.5 s):

| Build | File window RMS (dBFS) | Gain (dB) | Level (dB) | Played RMS (dBFS) |
|---|---|---|---|---|
| `1a2d75e` (measured on the committed file) | -23.63 | +3.0 | -2.50 | -23.13 |
| New (prototype: `tanh` k = 2.0, ceiling -10.5) | -20.43 | +6.0 | 0.0 | -14.43 |
| **Difference** | | | | **+8.70 dB** (the request needs at least +5.0) |

The file RMS needs to be at least -24.13 dBFS for +5.0 dB. The `--check` of the script enforces that floor, so a retuned recipe cannot fall below the request. The tail after the crack, window 1.5 s to 2.0 s of the file, is -25.54 dBFS in the old file and -18.26 dBFS in the new one: as played, -25.04 against -12.26, 12.8 dB louder. Other values tried: k = 1 gave +6.7 dB, k = 3 gave +10.4 dB (the RMS estimate then approaches the -10 dBFS limit), a downward compressor on the crack lowered the RMS and was dropped.

Recipe (`make_thunder`): source section and crack position as in the first build (crack 1.0 s into the file), 5 ms fade-in, `y = tanh(k * y / max|y|) / tanh(k)` with `THUNDER_SOFT_K` 2.0, 1.0 s fade-out, `gain_to_peak(y, THUNDER_CEILING_DB)` with `THUNDER_CEILING_DB` -10.5, write, decode, trim once so the decoded peak is -10.5 within 0.05 dB (as `write_one_shot` does for the reference peak, now with the ceiling as target). `--check` replaces the one-shot peak rule for the thunder by: decoded peak within 0.1 dB of -10.5, and file RMS 1.0 s to 3.5 s at least -24.13 dBFS (`THUNDER_WINDOW_RMS_MIN_DBFS`).

### Peak bound

`peak_bound_dbfs` (removed later, see "Measured mix") had this form: the sum of the linear peaks of every active cue. The thunder file is now measured in three windows, because the crack is short and the rumble after it is quieter. Values from the prototype:

| Thunder file window (file time) | Prologue time | Peak (dBFS) | RMS (dBFS) |
|---|---|---|---|
| pre-crack, 0.0 to 0.95 s | 6.5 to 7.45 s | -16.27 | -39.15 (0.0 to 0.9 s; re-measured over 0.0 to 0.95 s in task 15.3) |
| crack, 0.95 to 2.25 s | 7.45 to 8.75 s | -10.50 | -18.38 |
| tail, 2.25 to 6.0 s | 8.75 to 12.5 s | -11.21 | -29.00 |

Played, the three windows peak at -10.27, -4.50 and -5.21 dBFS. Surf (prototype): peak -6.21 dBFS, RMS -20.06 dBFS. Bound and RMS estimate at representative instants (all peaks coincide; levels from the rules below):

| t (s) | Active cues (peak dBFS, played) | Bound (dBFS) | RMS estimate (dBFS) |
|---|---|---|---|
| 6.5 to 7.4 | rain -8.63, waves -17.01, thunder pre-crack -10.27 | -1.74 | below -23 |
| 7.45 | rain -11.12, waves -19.50, thunder -4.50 | -0.18 (the maximum of 6.5 to 8.0 s) | -12.2 |
| **7.5 to 7.99** | rain -14.63, waves -23.01, thunder -4.50 | **-1.39** | -12.3 |
| 8.0 | the same plus groan -13.26 | +0.58 | -12.3 |
| 9.0 | rain -8.63, waves -16.29, thunder tail -5.21, groan -13.26, surf -45.2 | +2.25 | -20.4 |
| 12.0 | rain -8.63, waves -5.72, surf -15.33, thunder tail -5.21, groan -13.26 | +5.23 | -18.9 |
| 16.0 | rain -8.63, waves -0.98, surf -9.31, groan -13.26 | +5.22 | -17.65 |

The table above is the first build (the levels before the headroom fix). Its worst case was not limited to the +0.58 dBFS at 8.0 s: the maximum was about +5.5 dBFS (at 12.5 s, the end of the thunder tail), and the deck shot reached +4.7 dBFS at 4.0 s. The assumption that every peak coincides is deliberately pessimistic, but the requirement is a bound over the whole prologue, so a measured offline mix replaced the bound. See "Measured mix".

### Measured mix (replaces the "Headroom fix")

The worst-case peak of the whole prologue, 0 to `TOTAL_S`, is at most -1.0 dBFS (`MIX_LIMIT_DBFS`). It is measured, not bounded. The sum-of-peaks bound `peak_bound_dbfs` assumes that the peaks of independent noise loops coincide with the one-shots; kept as a gate it forced the beds 8 to 12 dB down (commit `b240a79`). That commit is undone for the levels: the requested values are back (`THUNDER_GAIN_DB` 6.0, `THUNDER_MAX` 1.0, `DUCK_DB` -6.0, `RAIN_MAX` 0.6, deck waves 0.8 to 0.95, `HORN_MAX` 0.7, `WAVES_EXTERIOR` 0.15, `WAVES_SINK_END` 0.95, `SURF_MAX` 0.7). `GROAN_PROLOGUE_DB` is gone (the groan plays at `AudioManager.GROAN_VOLUME_DB`, -10, as on Day 1). The public `PrologueSound.base_db(cue)` stays; `PrologueAudio` uses it.

`tools/audio/mix_prologue.py` does the measurement:

1. It decodes the committed `.ogg` files (mono, 44.1 kHz) and lays each cue on the prologue clock: loops from 0, horn at 0.3 s, thunder at 6.5 s, groan at 8.0 s.
2. The player gain of each cue at each time comes from `game/tests/fixtures/prologue_mix_levels.json`: 1851 samples, one every 0.02 s, of `db_to_linear(PrologueSound.base_db(cue)) * PrologueSound.levels(t)[cue]`, interpolated linearly. The buses are at 0 dB (`default_bus_layout.tres`).
3. Phase 0 is what the game does. For the worst case the loop start offsets of waves, rain, surf and drone are swept: a coordinate descent over 12 phases per loop, 3 passes, from 18 starting points (phase 0, the loops aligned so their loudest samples fall on 2.6, 7.5, 8.5, 10.0 and 12.5 s, and 12 seeded random points).
4. It sums the cues and reports the sample peak and the 4x oversampled peak (`resample_poly`) with the time and the contribution of every cue at the peak sample. `--write` stores the larger of the two, rounded up to 0.01 dB, in `PrologueSound.MIX_PEAK_DBFS`. The exit code is 1 above -1.0.

The fixture is written by `game/tests/export_prologue_mix_fixture.gd` (`godot --headless --path game --script res://tests/export_prologue_mix_fixture.gd`) from `PrologueMixSamples.build()`. It is the only link between the game levels and the Python script, so a test compares it with the game (Properties below).

First measurement with the requested levels and the files of `1a2d75e`'s successors (before any file change): phase 0 gave -2.01 dBFS (2.74 s), but the worst case over loop phases was +1.52 dBFS at 12.50 s (waves 0.605, rain 0.370 and surf 0.207 at the same sample, the thunder tail just ended). That is above the requirement, so the files were changed and the requested levels were kept.

File changes (recipes in `tools/audio/process_prologue_audio.py`; the horn, the drone and every game level are unchanged):

| File | Change | Peak / RMS after (dBFS) | Bytes |
|---|---|---|---|
| `prologue_waves.ogg` | `soft_limit` k 3.0, then peak -9.0 (`LOOP_SHAPE`) | -8.09 / -20.54 (was -0.53 / -20.23) | 85,880 (was 83,523) |
| `prologue_rain.ogg` | `soft_limit` k 2.0, peak -9.0 | -8.93 / -19.75 (was -4.19 / -20.18) | 31,157 (was 31,119) |
| `prologue_surf.ogg` | `soft_limit` k 1.5, peak -9.0 (replaces the -1 dBFS `limit_peak`) | -8.60 / -19.44 (was -6.38 / -20.24) | 82,660 (was 77,127) |
| `prologue_thunder.ogg` | tail from 2.25 s soft-limited a second time (k 2.0, peak -17.0, blended in over 0.25 s); crack untouched | crack -10.47 / -19.55; tail 2.25 to 4.0 s -17.51 / -29.39, 4.0 to 6.0 s -17.98 / -34.06 (was tail -12.39 / -28.28 and -13.01 / -33.43) | 57,469 (was 57,474) |

The loop RMS values stay within 1.5 dB of the Day 1 bed (-20.06), so the loudness of the beds is unchanged. The crest factor of the waves drops from 19.7 dB to about 12 dB.

Thunder loudness: the played RMS of the window 1.0 to 3.5 s is -21.90 + 6.0 = -15.90 dBFS against -23.13 for `1a2d75e`, a gain of **+7.23 dB** (the request: at least +5, aim about +7). The crack window is the same as before.

Result: worst case over loop phases **-1.36 dBFS (sample) and -1.35 dBFS (4x oversampled) at 3.269 s** (horn 0.370, waves 0.339, rain 0.146; the loops are phase-shifted by waves 5.83 s, rain 2.91 s, surf 4.46 s, drone 8.93 s), `MIX_PEAK_DBFS` -1.34. At phase 0, the game as it plays: -3.47 dBFS at 2.74 s (4x: -3.42 dBFS at 2.257 s). The search is a heuristic; the margin to -1.0 is 0.34 dB. A second run with 24 phases per loop gave the same worst case.

Vorbis note: the decoded peak is up to 1 dB above the shaped value, so `--check` accepts a loop peak up to `SHAPE_TOLERANCE_DB` (1.2) above its `LOOP_SHAPE` target and a thunder tail peak up to the same amount above -17.0.

### The old sum-of-peaks bound

`peak_bound_dbfs`, `FILE_PEAK_DBFS`-based, and `PEAK_BOUND_LIMIT_DBFS` are removed: with the requested levels the bound is +4.7 dBFS on the deck shot (horn, waves and rain) and is not a useful gate, because the peaks of the loops are independent. Its role moved to the measured mix. `rms_estimate_dbfs` stays and is asserted at or below -10 dBFS. `FILE_PEAK_DBFS` stays for the thunder peak test.
### `PrologueSound` after the change

```gdscript
const CUE_SURF: StringName = &"surf"
const LOOP_CUES: Array[StringName] = [CUE_WAVES, CUE_RAIN, CUE_SURF, CUE_DRONE]
const THUNDER_MAX: float = 1.0          # was 0.75
const THUNDER_GAIN_DB: float = 6.0      # was 3.0; the headroom fix lowered it to 3.8, the measured mix restored it
const MIX_PEAK_DBFS: float = -1.34     # written by tools/audio/mix_prologue.py --write
const MIX_LIMIT_DBFS: float = -1.0
const DUCK_DB: float = -6.0             # was -3.0, window unchanged
const WAVES_EXTERIOR: float = 0.15      # hold from the cut fade to SINK_START_S
const WAVES_SINK_END: float = WAVES_DECK_END  # 0.95, at SINK_END_S
const SURF_MAX: float = 0.7
# RAIN_EXTERIOR is removed. RAIN_MAX 0.6, HORN_MAX 0.7, deck waves 0.8 to 0.95 (the requested levels).
const THUNDER_CRACK_FROM_FILE_S: float = 0.95
const THUNDER_TAIL_IN_FILE_S: float = 2.25   # was 1.5
```

| Cue | Level rule (t clamped to 0 .. 37) |
|---|---|
| `waves` | deck: `lerp(WAVES_DECK_START, WAVES_DECK_END, smoother(t / 6))` to `WAVES_EXTERIOR` over 6.0 .. 6.5; from `SINK_START_S`: `lerp(WAVES_EXTERIOR, WAVES_SINK_END, smoother((t - SINK_START_S) / (SINK_END_S - SINK_START_S)))`; times fade-in, fade-out (`UNDERWATER_S`, 0.3 s) and `duck_gain(t)` |
| `rain` | `RAIN_MAX` x `SinkingMath.rain_strength(t)` x `duck_gain(t)` (rain_strength includes the 0.5 s fade-in) |
| `surf` | 0.0 before `SINK_START_S`; then `SURF_MAX` x the same smoother curve x the fade-out; no duck |
| `thunder` | 0.0 before 6.5 s; from 6.5 s `THUNDER_MAX` x the fade-out |
| `horn`, `groan`, `drone` | unchanged |

`FILE_PEAK_DBFS` and `FILE_RMS_DBFS` get the surf row and the thunder rows above (the dictionary holds the crack window; `THUNDER_PRE_PEAK_DBFS`, `THUNDER_PRE_RMS_DBFS`, `THUNDER_TAIL_PEAK_DBFS`, `THUNDER_TAIL_RMS_DBFS` hold the other two windows). `rms_estimate_dbfs` picks the thunder window by file time (`peak_bound_dbfs` did too, until the measured mix removed it). `THUNDER_WINDOW_RMS_DBFS` (-20.43, prototype) holds the 1.0 s to 3.5 s value. The value of `1a2d75e` (-23.13 dBFS) is recorded in the test, not in game code. `end_time(surf)` is `OUTDOOR_END_S`. The click rule (Requirement 26.6) holds: the steepest Level slope is the rain duck, 0.6 x (1.0 - 0.5012) / 0.1 s = 2.99 per second, below 4.0.

`PrologueAudio`: one table row, `&"surf": {"name": "Surf", "path": "res://lost_souls/audio/prologue_surf.ogg", "bus": BUS_AMBIENCE, "loop": true}`; `_base_db` is unchanged (thunder gain now 6.0).

### `prologue_surf.ogg` (decision 5)

Recipe `make_surf`: mono, resample, the 1 s short-term RMS of the whole 300 s file, the 12 s window with the highest mean RMS whose spread is at most 6 dB (prototype: starts at 154 s, mean -13.0 dBFS, spread 5.7 dB; the waves window at 120 s has mean -21.6 dBFS), low-shelf +6 dB at 250 Hz (RBJ biquad, one pass), `crossfade_loop(x, sr, 10.0, 1.0)`, `gain_to_rms` to the Day 1 reference, `limit_peak(-1.0)`. Prototype: RMS -20.06, peak -6.21 dBFS (the limit did not apply), seam inside the limit, 77,127 bytes. Credits: one new row (RandomMind, CC0, same URL as the waves row, modifications). The licence of the source is unchanged, so the README needs no new name.

Size: pck 878,316 bytes plus about 77,000 plus the change of the thunder file (about 43,590 bytes before) is expected near 0.96 MB, 12 percent of the 8 MB budget. Task 15.16 records the measured sizes.

### `SinkingMath` additions

```gdscript
const WAVE_AMPLITUDE_M: float = 0.8            # calm value, kept
const WAVE_AMPLITUDE_END_M: float = 1.6
const CREST_END: float = 0.4
const CAP_THRESHOLD_CALM: float = 1.0
const CAP_THRESHOLD_ROUGH: float = 0.7
const RAIN_FADE_OUT_S: float = 0.3
const SEA_SIZE_M: float = 400.0                # SinkingShot reads these two
const SEA_CELLS: int = 6
const FOAM_END_S: float = UNDERWATER_S         # was SINK_END_S
const FOAM_LIFT_M: float = 0.05
const FOAM_SIZE_M: float = 2.5                 # quad side at foam_scale 1.0 (was 5.0, 1.6 before)
const FOAM_Z_OUT_M: float = 2.3                # SHIP_BEAM_M / 2 + 0.3
const FOAM_Z_IN_M: float = 0.3

## 0.0 up to SINK_START_S, 1.0 from SINK_END_S, smoother in between.
static func sea_ramp(t: float) -> float
static func wave_amplitude(t: float) -> float   # lerp(0.8, 1.6, sea_ramp)
static func crest_sharpness(t: float) -> float  # lerp(0.0, 0.4, sea_ramp)
static func cap_threshold(t: float) -> float    # lerp(1.0, 0.7, sea_ramp)
## (v + c (2 v^2 - 1)) / (1 + c): |result| <= 1 for v in [-1, 1] and c in [0, 1], mean 0.0 over a sine.
static func crest_shape(v: float, c: float) -> float
## Mirror of the sea shader, in [-1, 1].
static func wave_norm(x: float, z: float, t: float) -> float
static func wave_height(x: float, z: float, t: float) -> float   # wave_amplitude(t) * wave_norm
## Height of the drawn plane: wave_height at the four grid nodes of the cell, interpolated.
static func sea_mesh_height(x: float, z: float, t: float) -> float
static func rain_strength(t: float) -> float   # fade over RAIN_FADE_OUT_S ending at UNDERWATER_S
```

`crest_shape` with c = 0.4 turns a sine (crest 1.0, trough -1.0) into crest 1.0 and trough -0.43 before the division by 1.4, i.e. a narrow crest and a wide shallow trough, with the same zero mean. `wave_norm(x, z, t) = 0.5 * (crest_shape(sin(0.21 x + 0.9 t), c) + crest_shape(sin(0.17 z + 0.7 t), c))` with `c = crest_sharpness(t)`.

`sea_mesh_height`: the wave is a sum of a function of x and a function of z, so the interpolation of the four node heights is exact for either triangle split (the twist term is 0.0 and was confirmed numerically, difference 0.0). With `cell = SEA_SIZE_M / SEA_CELLS`, nodes at `-200 + k cell`, it returns the linear interpolation of the x term between the two x nodes plus the linear interpolation of the z term between the two z nodes. At a node it equals `wave_height`.

Foam (`foam_scale`, `foam_position`): `u = clamp((t - SINK_START_S) / (SINK_END_S - SINK_START_S), 0, 1)`; `foam_scale(i, t)` is 0.0 for `t <= FOAM_START_S` or `t >= FOAM_END_S`, else `(0.8 + 0.1 * (i % 3)) * smoother(u)` (positive just after 8.0 s, growing to 16.0 s, held until 16.5 s). `foam_position`: x as before, `z = side * lerp(FOAM_Z_OUT_M, FOAM_Z_IN_M, smoother(u))`, `y = SURFACE_Y + sea_mesh_height(x, z, t) + FOAM_LIFT_M`. `SinkingShot._place_foam` sizes the quad `foam_scale * FOAM_SIZE_M` (up to 2.5 m, small spray patches clustered within the hull length and beam). As the ship drops, the decks pass under the sea level (the hull top is below it from about 15 s, deck tops sooner), and the white quads over the beam are the water washing over them. The group stays 5 quads, 10 triangles, total 792.

Measured at the five foam positions for 7.5 s to 16.5 s (amplitude, crest and ramp as above): the largest difference between `wave_height` and the drawn mesh is 1.36 m. That is the error decision 7 removes.

`rain_strength(t)`: `t < 0` or `t >= UNDERWATER_S`: 0.0; else `clamp(t / RAIN_FADE_IN_S, 0, 1) * clamp((UNDERWATER_S - t) / RAIN_FADE_OUT_S, 0, 1)`. Pure, at most 1.0.

### `SinkingShot` changes

- The sea shader gets the uniforms `crest` (default 0.0) and `cap_threshold` (default 1.0), a function `float shape(float v) { return (v + crest * (2.0 * v * v - 1.0)) / (1.0 + crest); }`, the vertex wave `wave_amp * (shape(sin(VERTEX.x * 0.21 + elapsed * 0.9)) + shape(sin(VERTEX.z * 0.17 + elapsed * 0.7))) * 0.5`, and in the fragment `n = 0.5 * (shape(sin(world_xz.x * 0.21 + elapsed * 0.9)) + shape(sin(world_xz.y * 0.17 + elapsed * 0.7)))`, `cap = FRONT_FACING ? step(cap_threshold, n) : 0.0`, and `ALBEDO = mix(mix(base, moon_color.rgb, band), FOAM_COLOR.rgb, cap) * (1.0 - fog_amount)`. No `TIME`. The back-face branch and the moon band stay (the sea-underside test still reads them). The wave function is the one mirrored in `SinkingMath`; it is not one of the addon quirks, so `ps1_math.gd` is not involved.
- `set_time(t)` writes `wave_amp`, `crest`, `cap_threshold` and `elapsed` on the sea material (index 0 of `_sea_materials`); the horizon material keeps `wave_amp` 0.0. A new `_apply_sea(t)` holds it (function length).
- `_place_foam(t)` uses `FOAM_SIZE_M` and `foam_position`. `SEA_SIZE_M` and `SEA_SUBDIVIDE` come from `SinkingMath.SEA_SIZE_M` and `SinkingMath.SEA_CELLS - 1`.
- New accessors: `sea_material() -> ShaderMaterial`, `foam_node(i) -> Transform3D` (reads the MultiMesh).
- The camera is at 16.0 s at (22, 3, 22) and at 17.0 s at (20, -3, 20): the sea there moves up to about 1 m, so the camera crosses the drawn surface between about 16.3 s and 16.7 s, not exactly at 16.5 s. The cliffs, village and stars still hide at 16.5 s. Checked by the contact sheet at 16.0, 16.5 and 18.0 s, not by a test.

### `PrologueInfo` and `Prologue` (fade)

```gdscript
const FADE_START_S: float = SINKING_S - 2.0   # 18.0
const FADE_END_S: float = SINKING_S - 0.5     # 19.5

## 0.0 up to FADE_START_S, linear to 1.0 at FADE_END_S, 1.0 afterwards. Negative time counts as 0.0.
static func fade_alpha(elapsed: float) -> float:
return clampf((maxf(elapsed, 0.0) - FADE_START_S) / (FADE_END_S - FADE_START_S), 0.0, 1.0)

## True below FADE_END_S: the shot is drawn only while it is not fully black.
static func shot_visible_at(elapsed: float) -> bool:
return maxf(elapsed, 0.0) < FADE_END_S
```

`Prologue`: `_build_viewport()` adds `_fade_black` (a `ColorRect`, black, alpha 0.0, full-rect anchors, mouse filter ignore) to `_root` right above the viewport. `_update_visuals()` in the SINKING stage: set `_fade_black.color.a = PrologueInfo.fade_alpha(_elapsed)`; if `PrologueInfo.shot_visible_at(_elapsed)` is false, set `_viewport.visible = false` and return before `_update_shots()` and `_apply_fog()`; else as now. The `_background` rect behind is black (alpha 1.0 since `open()`), so a hidden viewport shows black. `_free_shot()` frees the overlay with the viewport and sets `_fade_black = null`. Accessors `fade_black() -> ColorRect` and `shot_visible() -> bool` (viewport visible, false when freed) for the tests. The TEXT stage, `black_alpha`, the skip path, the audio calls and `_restore_fog()` are unchanged. The fog is not driven while the viewport is hidden; `_restore_fog()` runs at the end as before. No `Tween`, `Timer` or `AnimationPlayer`.

The drone is unchanged: it eases to its under-text level over 19.0 s to 20.0 s and carries on through the fade. The luminance of the fade frames follows `1 - fade_alpha`: 0.5 at 18.75 s, 0.0 at 19.5 s.

### Correctness Properties (task 15)

Properties 1 to 22 stand, except: Property 12 reads its lower bound from `db_to_linear(DUCK_DB)` (now 0.5012) and its beds from the new rules; Property 13 is replaced by Property 25; Property 10 (rain strength) now reads the fade (Property 23 gives the shape). Each property below is one fuzzed test (seed 42, 500 iterations) tagged `# Feature: prologue-sound, Property N: <text>`.

### Property 23: The rain sound follows the rain picture
*For any* time `t`, `levels(t)[rain]` equals `RAIN_MAX * SinkingMath.rain_strength(t) * duck_gain(t)` within 1e-9; *for any* `t` in [`RAIN_FADE_IN_S`, `UNDERWATER_S - RAIN_FADE_OUT_S`] the Level equals `RAIN_MAX * duck_gain(t)`; *for any* `t` at or after `UNDERWATER_S` it is 0.0; and `rain_strength` is non-increasing on [`UNDERWATER_S - RAIN_FADE_OUT_S`, `UNDERWATER_S`].
**Validates: Requirements 24.1 to 24.4**

### Property 24: Waves and surf rise over the sinking
*For any* two times `a <= b` in [`SINK_START_S`, `SINK_END_S`], the `waves` and `surf` Levels at `b` are at least their Levels at `a`; the `waves` Level at `SINK_END_S` equals `WAVES_SINK_END` and at `SINK_START_S` equals `WAVES_EXTERIOR * duck_gain`; the `surf` Level is 0.0 before `SINK_START_S`, `SURF_MAX` at `SINK_END_S` and 0.0 from `UNDERWATER_S + OUTDOOR_FADE_OUT_S`.
**Validates: Requirements 26.1 to 26.3**

### Property 25: The estimated RMS stays at or below -10 dBFS
*For any* `t` in [0.0, `TOTAL_S`] the `rms_estimate_dbfs(t)` is at most -10.0 (the fuzzed test `test_rms_estimate_holds_through_the_crack` and the grid test `test_rms_estimate_stays_under_minus_10_through_the_crack`). The peak half of this property moved to Properties 29 and 30.

### Property 29: The measured worst-case mix peak is at most -1.0 dBFS
*The* `PrologueSound.MIX_PEAK_DBFS`, written by `tools/audio/mix_prologue.py --write` from the decoded files, is at most `MIX_LIMIT_DBFS` (-1.0) and below 0.0. Test `test_measured_worst_case_mix_peak_is_at_most_minus_1_dbfs` in `test_prologue_mix.gd`. Not fuzzed: it reads a constant. **Validates: Requirements 22.4, 22.5**

### Property 30: The mix fixture equals the game levels
*For every* cue and every sample time `i * 0.02` s in [0, `TOTAL_S`], the gain stored in `game/tests/fixtures/prologue_mix_levels.json` equals `db_to_linear(base_db(cue)) * levels(t)[cue]` within 2e-6, and the one-shot start times equal `one_shot_start`. Test `test_fixture_equals_the_levels_and_base_db_of_the_game` (all 7 x 1851 samples, exhaustive instead of fuzzed). Changing any level or base gain fails it until the fixture is regenerated and `mix_prologue.py --write` is run again. **Validates: Requirements 22.4, 22.5**
**Validates: Requirements 22.4, 22.5**

### Property 26: The sea grows rougher and stays bounded
*For any* two times `a <= b`, `wave_amplitude` and `crest_sharpness` at `b` are at least their values at `a` and `cap_threshold` at `b` is at most its value at `a`; the values are 0.8, 0.0 and 1.0 up to `SINK_START_S` and 1.6, 0.4 and 0.7 from `SINK_END_S`; and *for any* `x`, `z`, `t` the `|wave_height(x, z, t)|` is at most `wave_amplitude(t)` and `|crest_shape(v, c)|` is at most 1.0 for `v` in [-1, 1] and `c` in [0, 1].
**Validates: Requirements 25.1 to 25.3**

### Property 27: The foam grows and never sinks into the sea
*For any* `i` and any two times `a <= b` in [`SINK_START_S`, `SINK_END_S`], `foam_scale(i, b) >= foam_scale(i, a)` and `|foam_position(i, b).z| <= |foam_position(i, a).z|`; `foam_scale` is 0.0 outside (`FOAM_START_S`, `FOAM_END_S`) and above 0.0 inside; and *for any* `i` and `t` the `foam_position(i, t).y` is at least `sea_mesh_height(x, z, t) + FOAM_LIFT_M` at the same `x` and `z`, with `sea_mesh_height` equal to `wave_height` at the grid nodes.
**Validates: Requirements 25.6, 25.7**

### Property 28: The fade is a monotone ramp and the shot ends with it
*For any* two times `a <= b`, `fade_alpha(a) <= fade_alpha(b)`; `fade_alpha` is 0.0 at and below `FADE_START_S`, 1.0 at and after `FADE_END_S` and in [0.0, 1.0] everywhere; `shot_visible_at(t)` is true exactly when `t < FADE_END_S`.
**Validates: Requirements 27.1, 27.2**

### Tests replaced and changed (one for one; none is weakened)

| File | Old test or assertion | Disposition |
|---|---|---|
| `test_prologue_sound.gd` | `test_timeline_constants_follow_the_prologue_timeline`: `RAIN_EXTERIOR < RAIN_MAX`; `THUNDER_GAIN_DB == 3.0`; `THUNDER_MAX <= 0.75` | Replaced by `WAVES_SINK_END > WAVES_EXTERIOR`; `THUNDER_GAIN_DB == 3.8`; `THUNDER_MAX == 1.0`; the other assertions stay |
| | Property 12 `test_duck_is_a_bounded_multiplier_on_waves_and_rain_only`: beds `WAVES_EXTERIOR * duck` and `RAIN_EXTERIOR * duck` for t in 6.5 to 16.49 | Same relation for t in 6.5 to `SINK_START_S`, rain `RAIN_MAX * duck`; the lower bound already reads `DUCK_DB` |
| | Property 13 `test_peak_bound_is_below_zero_from_the_thunder_start` (bound below 0 over 6.5 to 37 s) | First replaced by Property 25 `test_peak_bound_holds_through_the_crack` (bound at most -1.0 over 0 to 37 s). Now: its peak assertions are removed (the sum-of-peaks bound is not a gate, see "The old sum-of-peaks bound"); the RMS assertion stays as `test_rms_estimate_stays_under_minus_10_through_the_crack`; the peak role moved to Properties 29 and 30 |
| | `test_duck_window_matches_the_request`: `low = 0.7079`, mid 0.8540 | `low = db_to_linear(DUCK_DB)` (0.5012), mid 0.7506; the window times stay |
| | `test_exterior_beds_follow_the_cut`: rain equals `RAIN_EXTERIOR` | Rain equals `RAIN_MAX`, waves equal `WAVES_EXTERIOR`, for t in 6.5 to 7.4 s |
| `test_prologue_audio.gd` | `LEVEL_CUES` list; loops over `CUE_TABLE` | `LEVEL_CUES` gains `&"surf"`; the loops follow the table; `test_thunder_gain_is_applied_in_base_db` reads the constants and is unchanged |
| `test_sinking_math.gd` (20 tests, the gdlint limit) | `test_foam_only_during_the_sinking` (foam 0.0 at or after `SINK_END_S`) | Replaced by `test_foam_only_while_she_settles_and_grows` (0.0 outside 8.0 to 16.5 s, above 0.0 inside) |
| | `test_wave_is_bounded_and_pure` (`WAVE_AMPLITUDE_M == 0.8`, `|h| <= 0.8`) | Replaced by `test_wave_is_bounded_by_the_rising_amplitude_and_pure` (`|h| <= wave_amplitude(t)`; `WAVE_AMPLITUDE_M` 0.8 stays the calm value) |
| `test_sinking_lightning.gd` | `test_rain_strength_shape`: 1.0 at `UNDERWATER_S - 0.01`; `test_rain_is_one_before_the_dive_and_zero_from_it` | The same relations at `UNDERWATER_S - RAIN_FADE_OUT_S` (1.0), strength inside (0, 1) between, 0.0 from `UNDERWATER_S` |
| `test_sinking_shot.gd` (19 tests) | `test_foam_quads_only_during_the_sinking` (window 8.0 to 16.0 s) | Replaced by `test_foam_quads_only_during_the_sinking_and_the_dive` (8.0 to 16.5 s, size grows) |
| `test_prologue_files.gd` | `test_the_five_files_exist_and_load_as_ogg_vorbis`; `LOOPS`, `LENGTHS` | Renamed `test_the_six_files_...`; tables gain `prologue_surf.ogg` (loop true, 10.0 s plus or minus 0.25); the size budgets stay |
| `test_credits_coverage.gd` | `PROLOGUE_FILES` (five names) | Gains `prologue_surf.ogg` |
| `test_prologue_sound_flow.gd`, `test_prologue_shots.gd`, `test_sinking_shot_weather.gd` | rain visible until 16.5 s and gone after | Run to confirm: strength is above 0.0 at 16.49 s, so they should stay green; a literal changes only if a run fails, with a row here |

Values that appear only in history text stay as they are: the thunder file peak -3.25 dBFS and the bound -1.10 dBFS in the task 14 section, and the old file-peak constants until task 15.11 replaces them.

### New test groups (task 15)

| Group | File | Tests |
|---|---|---|
| M | `test_sea_rough.gd` (pure) | Property 26; Property 27; `test_sea_mesh_height_is_exact_at_the_nodes_and_between`; `test_constants_state_the_calm_and_rough_values`; `test_rain_strength_fades_over_the_shared_constant`; `test_foam_position_moves_inboard_while_she_settles` |
| N | `test_prologue_sound_storm.gd` (pure) | Property 23; Property 24; Property 25 (RMS only); `test_thunder_constants_are_the_requested_values` (1.0, 6.0, `base_db(groan)` equal to `GROAN_VOLUME_DB` -10, duck -6.0 with the window times of the first build); `test_thunder_file_peak_constant_is_at_the_ceiling_and_below_minus_1` (the constant -10.5 and at most -1.0, since gdUnit4 cannot decode Ogg samples; the Python `--check` measures the file); `test_thunder_rms_gain_over_1a2d75e_is_at_least_5_db` (constant `OLD_PLAYED_RMS_DBFS` -23.13, the new played RMS from the file window constant, +7.23 dB); `test_rain_fade_has_one_shared_constant` (reads both sources for `RAIN_FADE_OUT_S`, no `RAIN_EXTERIOR`); `test_surf_has_no_duck_and_no_level_before_the_sinking`. `test_combined_peak_at_the_strike_is_at_most_minus_1` is removed (its role moved to the measured mix). |
| O | `test_prologue_fade_flow.gd` (extends `prologue_flow_base.gd`) | `test_screen_fades_between_18_and_19_5`; `test_black_screen_and_no_underwater_frame_from_19_5` (the viewport is hidden, the overlay alpha is 1.0, the exterior camera and the sea uniforms do not change between 19.5 s and 20.0 s); `test_skip_during_the_fade_frees_everything`; `test_text_starts_at_20_seconds_after_the_black_screen` (also the drone Level is above 0.0 at 19.0, 19.5 and 20.0 s) |
| M2 | `test_sinking_shot_weather.gd` (10 tests, limit 20) | `test_sea_uniforms_follow_the_clock` (the three uniforms equal the functions at 7.5, 8.0, 12.0, 16.0 and 18.0 s; the horizon amplitude stays 0.0); `test_foam_is_never_below_the_drawn_sea` (builds the node heights from the `PlaneMesh` arrays of the sea and checks the quad centre y); `test_exterior_total_stays_792_with_the_rough_sea` |
| L2 | `test_prologue_info.gd` (12 tests) | Property 28 (`test_fade_is_a_monotone_ramp_and_the_shot_ends_with_it`); `test_fade_constants_state_the_request` (18.0, 19.5, 20.0, black for 0.5 s); `test_fade_is_pure_and_clamped` |
| A2 | `test_prologue_audio.gd` | `test_surf_player_loops_on_the_ambience_bus_and_stops_after_the_dive` |

Net new tests: 6 + 9 + 4 + 3 + 3 + 1 = 26 (the baseline is the whole-suite total recorded in 15.1, 659 after task 14). Python: `--selftest` gains checks for `soft_limit` (bounded, monotone, peak preserved by `gain_to_peak`) and `low_shelf` (+6 dB within 1 dB at 50 Hz, 0 dB within 0.5 dB at 4 kHz).

### Windowed contact sheet (task 15)

Frames (21): the 17 of task 14 (deck 0.0, 1.5, 3.0, 4.5, 5.9; exterior 6.0, 7.0, 7.5, 7.55, 8.0, 10.0, 12.0, 14.0, 16.0, 16.5, 18.0, 19.9) plus 15.5, 18.75, 19.5 and 20.0 s. The request lists 8, 10, 12, 14, 15.5, 18, 18.75, 19.5 and 20 s; 8, 10, 12, 14 and 18 are in the prior set. Same script as task 14 (`%TEMP%\prologue_contact\contact.gd`, a new run folder `%TEMP%\prologue_contact2`), with these changes: the exterior frames from 8.0 s drive the sea uniforms through `set_time`; frames 18.0, 18.75 and 19.5 are multiplied by `1 - PrologueInfo.fade_alpha(t)`; frame 19.9 is a raw render of the shot kept for comparison (the game shows black there); frame 20.0 is black (the text stage starts, line 1 has alpha 0.0). Output as before: `frame_<t>.png`, `contact_sheet.png` (5 columns), `report.txt` with the mean luminance. The report says nothing about how the frames look; it states the expected luminance relations as numbers: frame 18.75 luminance is half of the raw render, frames 19.5 and 20.0 are 0.

### Risks (task 15)

| Risk | Handling |
|---|---|
| The Peak_Bound was above 0 dBFS from 8.0 s on (up to +5.5 dBFS) | Replaced by the measured offline mix: worst case -1.36 dBFS over loop phases (at 3.269 s), `MIX_PEAK_DBFS` -1.34, asserted at most -1.0. The requested levels are back; the waves, rain, surf and thunder tail files were soft-limited. See "Measured mix". |
| The thunder is distorted by the `tanh` limiter | `k` 2.0 is moderate; `k` is one constant; the user tunes it by ear. The `--check` floor (-24.13 dBFS) and ceiling stay. |
| The rain Level holds the deck level until 16.2 s, not 16.5 s | Decision 4. Changing the window to start at `UNDERWATER_S` needs the rain picture to run to 16.8 s. |
| The surf file adds a seventh loop and about 77 KB | Measured in 15.16; the budget is 8 MB. |
| Whitecaps and the sharper crest are not resolved by the 6 x 6 cell mesh | Whitecaps are per pixel. The vertex wave only moves the sea near the ship as a slow swell. The look is the user's check. |
| The camera crosses the rougher sea between 16.3 s and 16.7 s | The picture at 16.0, 16.5 and 18.0 s is on the contact sheet. |
| The ship is mostly white at 15 to 16.5 s (five 2 to 2.5 m foam quads along the hull) | By design ("wash over the decks"); `FOAM_SIZE_M` is one constant. |
| The fade rect is not part of the PS1 post pass, so it is not dithered | A flat black fade is acceptable; noted for the write-up. |
| Hiding the viewport at 19.5 s stops the shot, so a skip at 19.6 s still frees it | Same free path as before; Group O tests the skip. |
| Real browser behaviour of all of this | NOT VERIFIED; row G of `docs/web-build.md`. Firefox is NOT VERIFIED (deferred by the user). |

### Traceability (task 15)

| Requirement | Design section | Tests | Tasks |
|---|---|---|---|
| 22 Thunder | Thunder arithmetic; Peak bound; `PrologueSound` | Property 25; Group N | 15.2, 15.3, 15.11, 15.13 |
| 23 Files | `prologue_surf.ogg`; Thunder arithmetic (recipe) | Python `--selftest`, `--check`; `test_prologue_files.gd`; `test_credits_coverage.gd` | 15.2, 15.3, 15.4 |
| 24 Rain | `SinkingMath` additions; `PrologueSound` | Property 23; Groups M, N | 15.6, 15.7, 15.11 |
| 25 Sea | `SinkingMath` additions; `SinkingShot` changes | Properties 26, 27; Groups M, M2 | 15.5, 15.7, 15.8 |
| 26 Waves | `PrologueSound`; `prologue_surf.ogg` | Property 24; Group A2 | 15.11, 15.12, 15.13 |
| 27 Fade | `PrologueInfo` and `Prologue` | Property 28; Groups L2, O | 15.9, 15.10 |
| 28 Tests, docs, publication | Tests; contact sheet | the whole suite | 15.14 to 15.19 |

## Change request 3 (task 16): swells that engulf the ship

A Chrome check of commit `e55eefd` found the sea still far too calm from 8 s to 16 s: a flat plane with the ship sliding into it. This section supersedes the sea amplitude 1.6 m and crest 0.4 of task 15, the 6 by 6 cell sea plane, the horizon quad of the exterior shot, the seven cliff boxes, the 14 village lights, the ten windows per deck and the 792 total. Everything else stands, including `sea_ramp(t)`, `cap_threshold(t)`, the whitecap speck rule (`CAP_THRESHOLD_ROUGH` 0.7, `CAP_SPECK_MIN` 0.3), the camera, the fog, the rain, the fade and every sound.

Files touched: `sinking_math.gd`, `sinking_shot.gd`, tests. New: `game/tests/export_deck_fixture.gd`, `game/tests/fixtures/deck_shot_e55eefd.json`, `game/tests/fixtures/sea_shader_e55eefd.txt`, five test suites. Not touched: `deck_shot.gd`, `deck_shot.tscn`, `deck_math.gd`, `rain_layer.gd`, `sinking_shot.tscn`, `prologue.gd`, `prologue_info.gd`, `prologue_sound.gd`, `prologue_audio.gd`, every `.ogg` and `.import`, `tools/audio/*`, `game/addons/`, `product.md`.

Every number below was measured on 2026-12-03 with headless Godot 4.7.2 scripts in `%TEMP%` (deleted afterwards) on the code of `b9f383b` (the same game code as `e55eefd`), or with a GDScript prototype of the new sea in `%TEMP%`. The prototype values are starting values. The tests assert the relations of Requirements 29 to 33, so the implementing task may tune a constant as long as every relation holds.

### Decisions (task 16)

| # | Decision | Why |
|---|---|---|
| 1 | A separate shader string for the exterior sea; `SEA_SHADER_CODE` stays byte for byte | The deck reads `SinkingShot.SEA_SHADER_CODE`. With the string untouched, "the deck is unchanged" is proved by string equality with the `e55eefd` text, `test_deck_shot.gd` stays valid as it is, and the deck pays no extra vertex work. Default-off uniforms in one shared string were rejected: the exterior wave is a different function (view-aligned grid, envelope, breakers, surge, tint), and one wrong default would change the deck with no test failing. |
| 2 | The exterior sea is a 14 by 6 `PlaneMesh` whose vertices the shader moves onto a non-uniform grid aligned to the View_Axis | Rows 6 m apart near the ship give the swells real shape; cells up to 120 m far away cost little. It stays a `PrimitiveMesh`, so `count_triangles` and `test_only_primitive_meshes_and_no_imported_assets` keep working. The `PlaneMesh` is 1 m by 1 m, so the node gets a `custom_aabb` or the renderer would cull it. A radial grid was rejected: it needs an `ArrayMesh` and 16 sectors already cost 272 triangles. |
| 3 | The swell crests run across the View_Axis and travel toward the camera | A crest parallel to the grid rows keeps its height on the mesh. A swell turned 25 degrees off the rows lost the crest between the nodes (drawn 0.2 m against 2.1 m exact on the sight line at 12 s) and never hid the hull. |
| 4 | The horizon waviness comes from a cross swell that grows with the distance from the ship | The near swell only moves the far edge up and down as a whole. A cross term across `c`, weighted 0 near the ship and 0.8 beyond 120 m, bends the edge. It is fixed in space, so the waviness rises with the amplitude alone. |
| 5 | The horizon quad is removed | It is a flat bright strip at z = -200 m, the straight line on the right of the `e55eefd` frames. The moving edge of the grid is the horizon now. |
| 6 | Breakers, Wash and Hull_Spray are `MultiMesh` quads placed by pure functions of t | The same pattern as the foam, bubbles and bolt. No `Tween`, `Timer` or `TIME`. |
| 7 | Every white-water mesh uses a new Foam_Shader with 0.25 m world-space cells and `discard` | The lesson of task 15: large flat white areas read as pale blobs. Cells of 0.25 m are about 2 pixels at 32 m in the 320 by 240 view, like the rain. Hard edges come from `discard`, not alpha. The five existing foam quads switch to it as well; their 2.5 m white squares were the same kind of blob. |
| 8 | The Exterior_Budget stays the total of all nodes, and triangles are freed instead | The cap test sums every node whatever its visibility. A per-phase budget would let the 324 underwater-only triangles (city 276, bubbles 48) drop out of the surface count, but it is a different rule. Freeing is enough: total 786. |
| 9 | No crash one-shot | Not cheap. See "Sound (task 16)". |

### Measured: groups, visibility and the budget rule

`SinkingShot.triangle_counts()` on `b9f383b`: ship 20, decks 48, lifeboats 60, funnel_mast 48, windows 80, cliffs 84, ground 2, water 84 (sea 72, horizon 2, foam 10), village 28, stars 10, city 276, bubbles 48, bolt 4, total 792.

Visibility was measured by testing every mesh node and every `MultiMesh` instance AABB against the camera frustum (60 degrees vertical, 4:3, near 0.05 m, far 500 m) every 0.25 s, and then reasoning about occlusion where the frustum is not enough:

| Group | Tris | In the frustum 6.0 to 16.5 s | Actually drawn 6.0 to 16.5 s | From 16.5 s |
|---|---|---|---|---|
| ship, decks, lifeboats, funnel_mast | 176 | yes | yes | yes |
| windows | 80 | all 40 quads | the 20 quads on the camera side only. The 20 far-side quads face -z (`Basis(UP, PI)`); `ps1_surface` is `cull_back`; the camera `z` is at least 16.0 m at every t (measured over 0 to 20 s) and the ship is 2 m wide, so those 40 triangles are never drawn | the same |
| cliffs | 84 | yes | 87 to 142 m from the camera with fog 30 to 160 m, so 45 to 85 percent fogged | hidden (`visible = false`) |
| ground | 2 | yes | no: under the opaque sea while the camera is above it | yes |
| water (sea, horizon, foam) | 84 | yes | yes (foam from 8.0 s) | yes |
| village | 28 | all 14 quads | yes, small and fogged | hidden |
| stars | 10 | yes | yes | hidden |
| city | 276 | 10 of 13 nodes from about 16 s (Block4, Column2, Column3 only after 16.5 s) | no: 26 m under the opaque sea | yes |
| bubbles | 48 | yes | no: scale 0.0001 until their emit time (16.5 s and later) | yes |
| bolt | 4 | yes | only while `lightning(t) >= 0.5` (7.5 to 7.6 s) | no |

The budget is the total of all nodes. 324 triangles (city 276 and bubbles 48, 41 percent of 792) are drawn only under water but count against the same 800. So does the never-drawn half of the windows.

Primitive counts measured with `SinkingShot.mesh_triangles`: `CylinderMesh` radial 6 has 36 triangles with `rings` 1 and 24 with `rings` 0 (radial 5: 30 and 20; radial 4: 24 and 16). `rings` only subdivides the side, so `rings` 0 looks the same. A `PlaneMesh` of 14 by 6 cells (subdivide 13 and 5) has 105 vertices and 168 triangles.

`PlaneMesh` triangle split (measured from `get_mesh_arrays()`): each cell with corners `(x0, z0)` to `(x1, z1)` has the triangles `(x1, z1), (x0, z1), (x1, z0)` and `(x0, z1), (x0, z0), (x1, z0)`, so the diagonal runs from `(x0, z1)` to `(x1, z0)`. In cell coordinates `u`, `v` (0 to 1 along x and z) the split is the line `u + v = 1`.

### Camera, hull and crest geometry

From `SinkingMath` (unchanged): the camera is at (24, 3.6, 24) at 8 s, (23, 3.3, 23) at 12 s, (22.2, 3.06, 22.2) at 14 s and (22, 3, 22) at 16 s, 31 to 34 m from the ship axis on the diagonal `x = z`, which is the View_Axis. `ship_y` is 0.0 at 8 s, -0.46 at 10 s, -1.82 at 12 s, -4.11 at 14 s, -5.59 at 15 s, -6.42 at 15.5 s and -7.30 at 16 s. `hull_top_y` is 6.0, 5.64, 4.66, 2.76, 1.36, 0.54 and -0.34 at the same times.

The top deck in the ship frame is at `TOP_DECK_LOCAL_Y_M` 5.2 (hull top 2.4 plus four decks of 0.7) and the main deck at `MAIN_DECK_LOCAL_Y_M` 2.4. At 12 s the top deck on the camera side is at 3.38 m, so the Lower_Half_Point is at 1.69 m. The sight line from the camera (3.3 m) to that point drops 1.6 m over about 31 m: 6 m in front of the hull it is at 2.0 m. A crest therefore has to rise about 2 m close to the hull to hide the lower half, and more the further out it is. With the task 15 sea (1.6 m at 16 s, 66.7 m cells) the drawn crest never reached that height.

The prototype (the model below, the `PlaneMesh` split of the previous section, 30 samples per second):

| Measure | Prototype result | Requirement |
|---|---|---|
| Lower_Half_Point hidden, 11.0 to 14.5 s | 69 percent of the samples, 7 state changes; first hidden at about 10.6 s; hidden 10.6 to 12.2 s, shown 12.2 to 13.4 s with short hides, hidden from about 13.6 s as she settles | 29.1: 25 to 85 percent, at least 4 changes |
| All four Hull_Top_Corners hidden from then to 16.5 s | from 14.73 s (last visible sample 14.70 s); without the Final_Surge from 15.03 s | 33.2: a `t_close` in [14.0, 16.0] |
| Camera above the drawn sea, 6.0 to 16.0 s | at least 1.78 m | 29.11: at least 1.0 m |
| Horizon_Waviness at 8, 10, 12, 14, 16 s | 1.05, 2.23, 3.14, 3.16, 3.17 m; the 0.5 s sequence from 8 to 16 s is non-decreasing | 29.4: non-decreasing, 16 s at least 2.5 x 8 s (3.0 x), 12 s at least 2.0 m |
| Measured by `test_sinking_engulf.gd` on the real `SinkingMath` (task 16.6, no constant tuned) | Lower_Half_Point hidden at 72 of 105 samples (68.6 percent) from 11.0 to 14.5 s with 6 state changes; the last sample with a visible Hull_Top_Corner is 14.733 s, so `t_close` is 14.767 s; four corners visible at 8.0 s | 33.1: 25 to 85 percent, at least 4 changes; 33.2: `t_close` in [14.0, 16.0]; 33.3: at least one corner visible |
| Largest drawn sea height within 20 m of the ship along the View_Axis at 8, 10, 12, 14, 16 s | 0.64, 2.60, 2.88, 2.01, 5.83 m | none |
| Largest `|wave_norm|` on a 2 m grid out to 200 m | 1.000 | 29.3: at most 1.0 |
| Largest `|exact - drawn|` within 39 m of the ship | 2.92 m | none: everything that sits on the sea uses `sea_mesh_height` |

For comparison, the task 15 sea with only a larger amplitude (2.4 m at 16 s, nodes every 12 m near the ship) hid the lower half at 32 percent of the samples from 12 s to 15 s with one state change and the hull top only from 16.23 s. A larger amplitude alone does not make the crests rise and fall in front of the hull.

### `SinkingMath` additions and changes

```gdscript
## Exterior swell (task 16). wave_amplitude and crest_sharpness ramp over SINK_START_S .. SWELL_END_S.
const SWELL_END_S: float = 12.0
const SWELL_AMPLITUDE_END_M: float = 3.6     # was WAVE_AMPLITUDE_END_M 1.6 (removed)
const CREST_END: float = 0.6                 # was 0.4
const SWELL_K: float = 0.2                   # rad per metre along the View_Axis (31 m crest to crest)
const SWELL_W: float = 2.2                   # rad per second (2.9 s period, 11 m/s toward the camera)
const SWELL_NEAR_WEIGHT: float = 0.8
const SWELL_ENV_MIN: float = 0.25
const SWELL_ENV_R0_M: float = 14.0
const SWELL_ENV_R1_M: float = 40.0
const HORIZON_K: float = 0.035               # rad per metre across the View_Axis (180 m)
const HORIZON_WEIGHT: float = 0.8
const HORIZON_R0_M: float = 40.0
const HORIZON_R1_M: float = 120.0
const HORIZON_SAMPLE_M: float = 150.0
## View-aligned grid. a is along VIEW_AXIS (toward the camera), c along CROSS_AXIS.
const VIEW_AXIS: Vector2 = Vector2(0.70710678, 0.70710678)
const CROSS_AXIS: Vector2 = Vector2(-0.70710678, 0.70710678)
const SEA_A_NODES: Array[float] = [-200.0, -120.0, -60.0, -30.0, -18.0, -10.0, -4.0, 2.0, 8.0,
	14.0, 20.0, 28.0, 40.0, 80.0, 200.0]
const SEA_C_NODES: Array[float] = [-200.0, -90.0, -30.0, 0.0, 30.0, 90.0, 200.0]
const SEA_SIZE_M: float = 400.0              # kept: the grid spans -200 .. 200 on both axes
## SEA_CELLS is removed (replaced by the two node arrays).
const MAIN_DECK_LOCAL_Y_M: float = 2.4
const TOP_DECK_LOCAL_Y_M: float = 5.2
## Breakers: hit = the crest line crosses the ship axis (a = 0).
const BREAK_HIT_S: Array[float] = [10.5, 12.5, 14.5]
const BREAK_HEIGHT_M: Array[float] = [1.6, 2.0, 2.6]
const BREAK_SPEED_MPS: float = 8.0
const BREAK_HALF_LENGTH_M: float = 6.0       # hump half length along a
const BREAK_HALF_WIDTH_M: float = 18.0       # full height for |c| <= 18
const BREAK_FADE_WIDTH_M: float = 40.0       # 0.0 for |c| >= 40
const BREAK_WINDOW_S: float = 1.5            # life 0.0 outside hit +- 1.5 s
const BREAK_RISE_S: float = 1.0              # life rises over hit - 1.5 .. hit - 0.5
const BREAK_FALL_START_S: float = 0.75       # life falls over hit + 0.75 .. hit + 1.5
const BREAK_LIP_M: float = 0.8
const BREAKER_QUADS: int = 6                 # 3 along the crest x (face, lip)
const BREAK_FACE_M: float = 2.0
const BREAK_LIP_DEPTH_M: float = 1.5
## Wash: two flat quads per breaker behind the crest, held over the ship.
const WASH_QUADS: int = 2
const WASH_GAP_M: float = 3.0
const WASH_MAX_A_M: float = 2.0
const WASH_HOLD_S: float = 1.5
const WASH_FADE_S: float = 0.5
const WASH_SIZE_M: Vector2 = Vector2(16.0, 4.0)
## Hull spray: one burst per breaker hit, on the camera side of the hull.
const SPRAY_BURST_COUNT: int = 6
const SPRAY_DELAY_S: float = 0.15
const SPRAY_LIFE_S: float = 0.8
const SPRAY_RISE_M: float = 4.0
const SPRAY_SIZE_M: float = 1.6
## Final surge around the ship.
const SURGE_HEIGHT_M: float = 3.0
const SURGE_START_S: float = 14.6
const SURGE_RISE_S: float = 1.2
const SURGE_R0_M: float = 16.0
const SURGE_R1_M: float = 30.0
## Foam cells (Foam_Shader mirror).
const FOAM_CELL_M: float = 0.25
const FOAM_FLICKER_HZ: float = 6.0
## Sea tint.
const SEA_TROUGH_COLOR: Color = Color(0.10, 0.14, 0.20)
const SEA_CREST_COLOR: Color = Color(0.34, 0.44, 0.56)
```

Functions (all static, typed, pure, each under 40 lines; `ss(a, b, v)` is the GLSL `smoothstep` Hermite, `hump(u) = (1 - u^2)^2` for `|u| < 1`, else 0):

| Function | Rule |
|---|---|
| `swell_ramp(t)` | `smoother((t - SINK_START_S) / (SWELL_END_S - SINK_START_S))` |
| `wave_amplitude(t)` | `lerp(WAVE_AMPLITUDE_M, SWELL_AMPLITUDE_END_M, swell_ramp(t))` (0.8 to 3.6) |
| `crest_sharpness(t)` | `lerp(0.0, CREST_END, swell_ramp(t))` |
| `sea_ac(x, z)` / `sea_xz(a, c)` | `(dot(xz, VIEW_AXIS), dot(xz, CROSS_AXIS))` and the inverse |
| `wave_norm(x, z, t)` | `env(r) * SWELL_NEAR_WEIGHT * crest_shape(sin(SWELL_K a - SWELL_W t), cs) + ss(HORIZON_R0_M, HORIZON_R1_M, r) * HORIZON_WEIGHT * crest_shape(sin(HORIZON_K c), cs)`, with `r = length(x, z)`, `env(r) = lerp(SWELL_ENV_MIN, 1, 1 - ss(SWELL_ENV_R0_M, SWELL_ENV_R1_M, r))`, `cs = crest_sharpness(t)`. The near weight is at most 0.25 x 0.8 = 0.2 where the far weight is above 0.0, so `|wave_norm| <= 1` |
| `wave_height(x, z, t)` | `wave_amplitude(t) * wave_norm(x, z, t)` (the Swell; `|h| <= wave_amplitude`) |
| `breaker_life(k, t)` | `ss(hit - 1.5, hit - 0.5, t) * (1 - ss(hit + 0.75, hit + 1.5, t))`, 0.0 outside hit plus or minus `BREAK_WINDOW_S` |
| `breaker_centre_a(k, t)` | `(t - BREAK_HIT_S[k]) * BREAK_SPEED_MPS` |
| `breaker_height(a, c, t)` | `sum_k BREAK_HEIGHT_M[k] * breaker_life(k, t) * hump((a - centre_k) / BREAK_HALF_LENGTH_M) * (1 - ss(BREAK_HALF_WIDTH_M, BREAK_FADE_WIDTH_M, |c|))` |
| `surge_height(r, t)` | `SURGE_HEIGHT_M * smoother((t - SURGE_START_S) / SURGE_RISE_S) * (1 - ss(SURGE_R0_M, SURGE_R1_M, r))` |
| `sea_node_height(i, j, t)` | `wave_height + breaker_height + surge_height` at node `(SEA_A_NODES[i], SEA_C_NODES[j])` |
| `sea_mesh_height(x, z, t)` | find the cell `(i, j)` of `(a, c)` (clamped to the grid), `u`, `v` in it; if `u + v <= 1`: `h00 + u (h10 - h00) + v (h01 - h00)`, else `h11 + (1 - u)(h01 - h11) + (1 - v)(h10 - h11)` (the `PlaneMesh` split). Index `i` runs along the plane's local x, `j` along its local z |
| `sea_tint(h, t)` | `clamp((h / max(wave_amplitude(t), 0.01) + 1) / 2, 0, 1)` |
| `horizon_waviness(t)` | peak-to-peak of `sea_mesh_height` over the 129 points of the Horizon_Waviness segment |
| `main_deck_y(t)` | the larger `y` of `ship_transform(t) * (+-SHIP_HALF_LENGTH_M, MAIN_DECK_LOCAL_Y_M, 0)` |
| `breaker_crest_y(k, t)` | `max(sea_mesh_height at the centre line point (centre_k, 0), main_deck_y(t)) + BREAK_LIP_M * breaker_life(k, t)` |
| `breaker_quad_transform(k, q, t)` | quad `q` (0 to 5): segment `q % 3` centred at `c` = -12, 0, 12 (12 m wide); row `q / 3`: 0 = face (`BREAK_FACE_M` high, tilted 60 degrees from the horizontal, facing +a, top edge on the crest line), 1 = lip (`BREAK_LIP_DEPTH_M` deep, from the crest line forward and 30 degrees down). Height scaled by the life; scale 0.001 when the life is 0.0 |
| `wash_life(k, t)` | 1.0 on [hit - 0.2, hit + `WASH_HOLD_S`], then down to 0.0 over `WASH_FADE_S`; 0.0 before hit - 0.2 |
| `wash_quad_transform(k, j, t)` | flat `WASH_SIZE_M` quad at `a = min(centre_k - WASH_GAP_M (j + 1), WASH_MAX_A_M)`, `c = 0`, `y = max(sea_mesh_height, main_deck_y) + FOAM_LIFT_M`; scale 0.001 when the life is 0.0 |
| `spray_burst_scale(i, t)` | for the burst whose age `u = t - (hit_k + SPRAY_DELAY_S)` is in [0, `SPRAY_LIFE_S`): `SPRAY_SIZE_M * sin(PI u / SPRAY_LIFE_S)`; else 0.0. The hits are 2 s apart, so bursts never overlap |
| `spray_burst_position(i, t)` | `ship_transform(t) * (lerp(-9, 9, i / 5), MAIN_DECK_LOCAL_Y_M - 1.0 + SPRAY_RISE_M * smoother(u / SPRAY_LIFE_S), SHIP_BEAM_M / 2 + 0.3)` |
| `foam_hash(cell: Vector3, step: float)` | `fract(sin(dot(cell + Vector3(step * 17.0, 0, 0), Vector3(12.9898, 78.233, 37.719))) * 43758.5453)` |
| `foam_cell_on(p, t, coverage)` | `foam_hash(floor(p / FOAM_CELL_M), floor(t * FOAM_FLICKER_HZ)) < coverage` |
| `sight_clearance(p, t)` | Sight_Clearance from `camera_pose(t).position` to `p`, 160 points |
| `lower_half_point(t)`, `hull_top_corners(t)` | the glossary points |

`is_whitecap(x, z, t)` keeps its rule; it now reads the new `wave_norm`. `foam_position` and `foam_scale` keep their rules; `foam_position` reads the new `sea_mesh_height`. `wave_height` is the Swell only; the Breakers and the Final_Surge are in `sea_node_height` and `sea_mesh_height`.

The shader evaluates the Swell, Breakers and Final_Surge only at the 105 grid nodes, as the GDScript mirror does, so `sea_mesh_height` is exactly the drawn surface up to float precision. The CPU passes the time-dependent factors as uniforms (amplitude, crest, the three Breaker centres and heights x life, the surge factor). The shader holds only the spatial formula, as the task 15 sea did.

### `SinkingShot` changes

- `EXTERIOR_SEA_TEMPLATE: String` and `static func exterior_sea_code() -> String`, which formats `SEA_A_NODES`, `SEA_C_NODES`, `VIEW_AXIS`, `CROSS_AXIS` and the swell, envelope, horizon, breaker and surge shape constants into the template (`%.4f`), so the numbers are written once, in `SinkingMath`. `SEA_SHADER_CODE` is not touched.
- The template, in outline (same globals, render mode and snap as `SEA_SHADER_CODE`):

```glsl
uniform float elapsed = 0.0;
uniform float wave_amp = 0.8;
uniform float crest : hint_range(0.0, 1.0) = 0.0;
uniform float cap_threshold = 1.0;
uniform float surge = 0.0;          // SURGE_HEIGHT_M x smoother(...)
uniform vec3 breaker_a;             // the three centres along a
uniform vec3 breaker_h;             // BREAK_HEIGHT_M[k] x breaker_life(k, t)
uniform vec4 trough_color : source_color;
uniform vec4 crest_color : source_color;
uniform vec4 foam_color : source_color;
uniform vec4 moon_color : source_color;
uniform vec2 moon_dir;
uniform float back_face_dim : hint_range(0.0, 1.0) = 0.25;
uniform float fog_mix = 1.0;
const float A_NODES[15] = float[](%s);
const float C_NODES[7] = float[](%s);
varying float tint;
varying float fog_amount;
varying vec2 world_xz;
float shape(float v) { return (v + crest * (2.0 * v * v - 1.0)) / (1.0 + crest); }
float swell_norm(vec2 ac) { /* env, near swell along a, far cross swell along c */ }
float sea_height(vec2 ac) { /* wave_amp * swell_norm + breakers (hump) + surge (radial) */ }
void vertex() {
	int i = int(round((VERTEX.x + 0.5) * 14.0));
	int j = int(round((VERTEX.z + 0.5) * 6.0));
	vec2 ac = vec2(A_NODES[i], C_NODES[j]);
	float h = sea_height(ac);
	vec2 xz = VIEW_AXIS * ac.x + CROSS_AXIS * ac.y;
	VERTEX = vec3(xz.x, h, xz.y);
	tint = clamp((h / max(wave_amp, 0.01) + 1.0) * 0.5, 0.0, 1.0);
	/* view_pos, clip, the PS1 snap, POSITION, world_xz, fog_amount as in SEA_SHADER_CODE */
}
void fragment() {
	/* moon band as in SEA_SHADER_CODE */
	float band = FRONT_FACING ? moon_band : 0.0;
	vec3 sea_rgb = mix(trough_color.rgb, crest_color.rgb, tint);
	vec3 base = FRONT_FACING ? sea_rgb : sea_rgb * back_face_dim;
	float n = swell_norm(vec2(dot(world_xz, VIEW_AXIS), dot(world_xz, CROSS_AXIS)));
	float speck = sin(world_xz.x * 2.9 + elapsed * 1.1) * sin(world_xz.y * 3.3 - elapsed * 0.8);
	float cap = FRONT_FACING ? step(cap_threshold, n) * step(0.3, speck) : 0.0;
	ALBEDO = mix(base, moon_color.rgb, band);
	ALBEDO = mix(ALBEDO, foam_color.rgb, cap) * (1.0 - fog_amount);
	EMISSION = ps1_fog_color.rgb * fog_amount + moon_color.rgb * band * 0.35 * (1.0 - fog_amount);
	ROUGHNESS = 1.0;
}
```

  The tint is a per-vertex varying, interpolated like Gouraud shading on the PS1. The lines `float band = FRONT_FACING ? moon_band : 0.0;`, `ALBEDO = mix(base, moon_color.rgb, band)`, `moon_color.rgb * band` and the `back_face_dim` branch are kept as text, so `test_sinking_sea_underside.gd` reads them in both strings. Whitecaps use the new `wave_norm` and the unchanged speck and threshold.
- `_build_water()`: `PlaneMesh` size (1, 1), `subdivide_width` 13, `subdivide_depth` 5, the exterior material (fog_mix 0.35 as now, `trough_color` and `crest_color` from `SinkingMath`), and on the `MeshInstance3D` `custom_aabb = AABB(Vector3(-300, -15, -300), Vector3(600, 40, 600))`. No horizon quad. The foam `MultiMesh` keeps its 5 instances and switches to a Foam_Shader material.
- `_apply_sea(t)` writes `elapsed`, `wave_amp`, `crest`, `cap_threshold`, `surge`, `breaker_a` and `breaker_h` from `SinkingMath` to the one sea material. `_sea_materials` holds only that material.
- `FOAM_SHADER_CODE`: spatial, `cull_disabled, unshaded, fog_disabled`, the snap and fog globals; uniforms `elapsed`, `coverage`, `foam_color`; varying world position; fragment `if (!(hash(floor(world_pos / 0.25), floor(elapsed * 6.0)) < coverage)) { discard; }`, `ALBEDO = foam_color.rgb * (1.0 - fog_amount)`, `EMISSION = ps1_fog_color.rgb * fog_amount`. No `smoothstep`, no `ALPHA`, no `TIME`. The cell size and flicker rate are formatted from `SinkingMath` as for the sea. One material per group with its own `coverage`: Breakers 0.55, Wash 0.40, Hull_Spray 0.60, foam 0.45.
- `_build_breakers()`, `_build_wash()`, `_build_hull_spray()`: three new groups (`Breakers`, `Wash`, `HullSpray` nodes, children of the shot), each one `MultiMesh` of unit `QuadMesh` instances (18, 6 and 6). `_place_breakers(t)`, `_place_wash(t)`, `_place_hull_spray(t)` set the transforms from `SinkingMath`; the spray quads face the camera as the bubbles do. Called from `set_time` through a helper, so `set_time` stays under 40 lines. All three are hidden from `UNDERWATER_S`, like the cliffs.
- Frees: the funnel and the five columns get `rings = 0`; `_build_deck_windows` places only the `WINDOWS_PER_SIDE` quads on the camera side (`MultiMesh` of 5); `_build_cliffs` builds one box per stack, `Vector3(w, low_h + up_h, 14)`, centred at half that height on the seabed, colour `CLIFF_BASE_COLOR` (`CLIFF_TOP_COLOR`, `_upper_transform`, `_upper_size` and `CLIFF_COUNT` are removed); `VILLAGE_COUNT` 8 and `VILLAGE_PER_STACK` [2, 2, 2, 2] on the top edge of each stack box.
- `triangle_counts()` returns sixteen groups (the thirteen and `breakers`, `wash`, `hull_spray`).

### Triangle budget (task 16)

| Group | Old | New | Change | Where the triangles came from |
|---|---|---|---|---|
| ship | 20 | 20 | 0 | |
| decks | 48 | 48 | 0 | |
| lifeboats | 60 | 60 | 0 | Kept. The two far-side boxes are mostly behind deck 1, but that is not proven for every t, so they stay. |
| funnel_mast | 48 | 36 | -12 | funnel `rings` 1 to 0, same shape |
| windows | 80 | 40 | -40 | the far-side quads, never drawn (back faces, camera `z` at least 16 m) |
| cliffs | 84 | 48 | -36 | three upper boxes; each stack is one box of the old full height, 87 to 142 m away in 45 to 85 percent fog |
| ground | 2 | 2 | 0 | |
| water | 84 | 178 | +94 | sea 72 to 168 (+96); horizon quad -2; foam 10 kept |
| village | 28 | 16 | -12 | 14 to 8 lights, small and fogged |
| stars | 10 | 10 | 0 | |
| city | 276 | 216 | -60 | five columns `rings` 1 to 0, same shape; drawn only under water but counted |
| bubbles | 48 | 48 | 0 | |
| bolt | 4 | 4 | 0 | |
| breakers (new) | 0 | 36 | +36 | 3 x 6 quads |
| wash (new) | 0 | 12 | +12 | 3 x 2 quads |
| hull_spray (new) | 0 | 12 | +12 | 6 quads |
| **Total** | **792** | **786** | **-6** | freed 234 (162 from unseen or barely seen parts, 72 from the old sea plane), added 228 (sea 168, breakers 36, wash 12, spray 12); 14 below the cap |

Intermediate totals, for the tasks that change the table step by step: after the frees (16.7) 632; after the sea grid and the horizon removal (16.8) 726; after the Breakers, Wash and Hull_Spray (16.9) 786.

### Making the swells read (task 16.9 follow-up)

The windowed frames of `ae6064d` (10.5, 12.5, 14.5, 15.5 s) showed a smooth tilted sheet: no crest or trough shading, and a horizon that was flat or a single straight-sided inverted V. Measured on `ae6064d` before any change, with the new pure `horizon_profile(t, 41)` (the highest elevation angle of the drawn sea along 41 ground rays across the 4:3 view, 96 steps out to 230 m) and `profile_peaks(profile, 0.5)` (bumps standing 0.5 degrees above the dips around them):

| t (s) | silhouette peak-to-peak | bumps of 0.5 deg | Horizon_Waviness |
|---|---|---|---|
| 8.0 | 0.28 deg (1.1 px of 480) | 1 | 1.05 m |
| 10.0 | 0.58 deg (2.3 px) | 1 | 2.23 m |
| 12.0 | 0.87 deg (3.5 px) | 1 | 3.14 m |
| 14.0 | 0.97 deg (3.9 px) | 1 | 3.16 m |

So the horizon had one bump at every t. The causes, in order of weight: the cross swell (`HORIZON_K` 0.035, about 180 m crest to crest) gives at most one bump across a 230 m wide view; the 6 c-cells make the far edge a polyline of about 5 segments; the tint spans the full swell amplitude, so the drawn heights only move it between 0.4 and 0.6; and the per-vertex tint has no slope term, so a face toward the moon and a face away from it look the same. The camera does not sit in a trough: its clearance over the drawn sea is at least 1.71 m.

Changes (exterior sea shader only; `SEA_SHADER_CODE` is unchanged and `test_deck_unchanged.gd` stays green; no `TIME`):

| Change | Value | Mirror in `SinkingMath` |
|---|---|---|
| Grid rebalanced | 11 a-cells by 10 c-cells, 132 nodes, 220 triangles (was 14 by 6, 168). a: -200, -120, -66, -36, -20, -10, -2, 6, 14, 22, 30, 200 (rows 8 m apart from -10 to 30). c: -200, -130, -90, -60, -30, 0, 30, 60, 90, 130, 200 | `SEA_A_NODES`, `SEA_C_NODES`, `sea_mesh_height` (unchanged code) |
| Hills on top of the Swell | `hill_height(a, c, t)`: amplitude `HILL_AMPLITUDE_M` 7.5 ramped linearly over 8 to 16 s, a crest-shaped ridge `sin(0.07 c - 0.3 t drift)` times `0.7 + 0.3 sin(0.06 a - 0.5 t drift)`. Zero within 25 to 40 m of the ship axis and inside the sight corridor \|c\| < 12 to 24 m, so the crests that hide the hull stay those of the Swell and the Breakers. `drift` falls from 1 to 0 over 60 to 90 m, so the far hills are fixed in space and the Horizon_Waviness only grows with the ramp. Not part of `wave_norm`, so the Swell bounds of Property 31 stand | `hill_height`, `hill_amplitude`, `swell_surface`, `sea_node_height` |
| Per-fragment slope shading | the fragment shader recomputes `swell_surface` (Swell plus hills) at the fragment and takes central differences of 1 m along a and c; normal `(-gx, 1, -gz)`, light `(0.8 moon, 0.6)`; shade `clamp(1 + 2.2 (N.L - 0.6), 0.3, 1.8)` multiplies the tint colour | `swell_slope`, `slope_shade`, `sea_shade` |
| Per-fragment height tint | the tint is now computed per fragment from `swell_surface` plus the per-vertex Breaker and surge height (`extra_h` varying), with `SEA_TINT_GAIN` 1.8 (full crest colour at 0.56 of the swell amplitude) | `sea_tint` |
| Crest colour | `SEA_CREST_COLOR` (0.50, 0.62, 0.76), was (0.34, 0.44, 0.56); trough unchanged | the constant |

Measured after the change (`SinkingMath`, the same scripts):

| t (s) | silhouette peak-to-peak | bumps of 0.5 deg | Horizon_Waviness |
|---|---|---|---|
| 8.0 | 0.32 deg (1.3 px) | 1 | 1.08 m |
| 10.0 | 1.10 deg (4.4 px) | 2 | 3.25 m |
| 11.0 | 1.40 deg (5.6 px) | 2 | 4.14 m |
| 12.0 | 1.62 deg (6.5 px) | 3 | 4.94 m |
| 13.0 | 1.75 deg (7.0 px) | 3 | 5.43 m |
| 14.0 | 1.78 deg (7.1 px) | 2 | 5.89 m |
| 15.0 | 2.14 deg (8.6 px) | 3 | 6.36 m |

Horizon_Waviness over the 0.5 s steps from 8 to 16 s is non-decreasing (1.08 to 6.82 m, 6.3 x). Lower_Half_Point hidden at 71 of 105 samples (67.6 percent) from 11.0 to 14.5 s with 4 state changes. Last sample with a visible Hull_Top_Corner 14.767 s, so `t_close` is 14.80 s. Camera clearance over the drawn sea from 6 to 16 s at least 1.71 m. The thresholds of Groups P, Q and R are unchanged.

Triangle budget (786 to 794, cap 800). The grid needs +52; the frees come from parts the camera does not see during 6 to 16.5 s:

| Group | Before | After | Change | Why it is safe |
|---|---|---|---|---|
| water | 178 | 230 | +52 | sea grid 168 to 220 |
| lifeboats | 60 | 36 | -24 | the two far-side boxes (z = -1.95) are removed. A segment test from the camera (in the ship frame) to all 8 corners of both boxes against the hull and the four deck boxes, every 0.05 s from 0 to 20 s, found no unblocked corner. The three camera-side boxes stay |
| city | 216 | 196 | -20 | five columns `radial_segments` 6 to 5 (`COLUMN_SIDES`); drawn only from 16.5 s, 26 m under the sea |
| **Total** | **786** | **794** | **+8** | 6 below the cap |

Tests replaced one for one: `test_sea_swell.gd` node count 105 to 132, triangles 168 to 220 (twice), the dense-row check now -20 to 30 m with rows at most 10 m apart (was -18 to 20 m, 8 m); `test_sinking_shot.gd` group table (lifeboats 60 to 36, water 178 to 230, city 216 to 196, total 786 to 794), the sea mesh 14 x 6 x 2 to 11 x 10 x 2, lifeboats 5 to 3, column sides 6 to 5; `test_sinking_shot_sea.gd` and `test_sinking_shot_weather.gd` (two tests) total 786 to 794. New in `test_sea_swell.gd`: Property 40 (slope shading mirrors the lit faces, 500 iterations, seed 42: the shade is `slope_shade(swell_slope)`, within its bounds, 1.0 when flat, above 1.0 on a face falling toward the moon and below on one rising toward it, and `swell_slope` is the gradient of `swell_surface`); `test_horizon_silhouette_has_several_bumps` (at least 3 bumps of 0.5 degrees at 12.0, 12.5 and 13.0 s, exactly 1 at 8.0 s, and no unfilled `@NAME@` token in the exterior shader); a unit test of `profile_peaks`.

Limit seen in the frames: the four cliff boxes stand across the middle of the view at 87 to 142 m, so the far horizon shows only to the left and right of them; in the middle the sea edge runs along the foot of the cliffs.

### Breakers, spray and glare tuning (task 16.9 follow-up 2)

A frame check of the exterior shot found a glaring pale wall at 16.0 s (mean luminance 46 against 20 to 27 around it), breakers that read as a ragged band at the waterline, spray that could not be seen and a hull that only seemed to go lower. Only constants and the shading of the exterior shot changed. `SEA_SHADER_CODE` is unchanged, the exterior stays at 794 triangles, and every shot is still a pure function of `t`.

| Constant | Before | After | Why |
|---|---|---|---|
| `SEA_CREST_COLOR` | (0.50, 0.62, 0.76) | (0.26, 0.34, 0.44) | the surge saturated the tint to a lit pale blue; crest minus trough luminance is still 0.19 (test needs 0.15) |
| `SEA_TINT_GAIN` | 1.8 | 1.2 | the tint reaches the crest colour later |
| `SHADE_GAIN`, `SHADE_MAX` | 2.2, 1.8 | 1.6, 1.3 | slope shading no longer doubles the face brightness |
| `BREAK_HEIGHT_M` | 1.6, 2.0, 2.6 | 3.0, 3.6, 4.2 | the crest rises over the deck |
| `BREAK_LIP_M` | 0.8 | 1.4 | lip above the crest point |
| `BREAK_CREST_OVER_DECK_M` (new) | none | 2.0 | `breaker_crest_y` is at least `main_deck_y + 2.0 life` before the lip, so the white line passes over the top deck at the hit (5.26, 4.09 and 3.26 m world height against a hull top of 5.46, 4.29 and 2.10 m) |
| `BREAK_FACE_M`, `BREAK_LIP_DEPTH_M`, `BREAK_LIP_ANGLE_RAD` | 2.0, 1.5, 30 deg | 3.2, 2.0, 15 deg | taller face, flatter and longer lip |
| `BREAKER_COVERAGE` | 0.55 | 0.55 | unchanged |
| `WASH_SIZE_M`, `WASH_MAX_A_M`, `WASH_HOLD_S` | (16, 4), 2.0, 1.5 | (20, 5), 5.0, 1.8 | the wash trails farther and stays on deck longer |
| `WASH_COVERAGE` | 0.40 | 0.30 | the hull shows through the wash |
| `SPRAY_SIZE_M`, `SPRAY_RISE_M`, `SPRAY_LIFE_S` | 1.6, 4.0, 0.8 | 2.4, 5.0, 1.1 | bigger and higher bursts |
| `SPRAY_TALL_RATIO` (new) | none | 2.0 | spray quads are twice as tall as wide (`facing * Basis.from_scale`, so the quad still faces the camera) |
| `SPRAY_COVERAGE`, `SPRAY_COLOR` (new) | 0.60, `FOAM_COLOR` | 0.50, (0.96, 0.98, 1.0) | sparser, crisp and whiter |
| `HILL_AMPLITUDE_M` | 7.5 | 15.0 | the horizon sides are wavier from 10 s |

Measured after the change (`SinkingMath`): Horizon_Waviness 1.08, 4.26, 5.51, 6.82, 7.80, 8.73, 9.66 m at 8, 10, 11, 12, 13, 14, 15 s, and 10.60 m at 16 s, non-decreasing over the 0.5 s steps. Silhouette peaks of 0.5 deg: 2 at 10 s, 3 from 12 s (peak to peak 1.61 deg at 10 s, 2.29 deg at 12 s). Lower_Half_Point hidden at 77 of 105 samples (73.3 percent) from 11.0 to 14.5 s, with 4 state changes. Windowed frame mean luminance: 24.8 at 16.0 s (was 46.0), 32.3 at 13.5 s (was 42.0), and no frame from 10 to 16 s above 32.3 (the 13 s frame was 34.6).

Not solved: the breaker foam reads as a white band with a lip over the ship, not as a curl; the spray bursts read as tall white blocks above the band; the hull reappears under the foam at about 11.7 s and 12.25 to 12.75 s, but only as the top deck and cabin, because the ship has sunk 2.1 to 2.6 m by then.
### Sound (task 16)

No crash cue is added. The measurement (2026-12-03, a prototype in `%TEMP%` that imports `tools/audio/mix_prologue.py`, deleted afterwards):

- The whole-prologue worst case without a crash is -1.36 dBFS, as recorded in task 15 (`MIX_PEAK_DBFS` -1.34, margin 0.34 dB).
- The only allowed source, `prologue_surf.ogg`, is soft-limited. Its loudest 1.2 s (20 ms fade-in, 0.6 s fade-out) has a peak of -8.60 dBFS and an RMS of -19.59 dBFS, the same RMS as the surf bed it would play over. At a gain of 0.35, 0.5 or 0.7 at 10.4, 12.4 and 14.4 s the worst case stays -1.36 dBFS, because the added sound is no louder than the bed and would not be heard as a crash. At a gain of 1.0, where it starts to stand out, the worst case rises to -1.26 dBFS at 14.67 s, a margin of 0.26 dB.
- The cost: the one-shot model plays each cue once (Requirement 4.3), so three hits need three cues or a re-trigger rule; then `prologue_sound.gd`, `prologue_audio.gd`, `mix_prologue.py`, `export_prologue_mix_fixture.gd`, the fixture JSON, `test_prologue_sound.gd`, `test_prologue_audio.gd`, `test_prologue_mix.gd` and the docs all change, and the mix margin shrinks to 0.26 dB for a sound that is barely distinct from the bed.

So the crash is not cheap. The levels fixture, `MIX_PEAK_DBFS` and every sound file stay as they are. Task 16.12 re-runs `mix_prologue.py` without `--write` to confirm -1.36 dBFS and exit code 0.

### Deck shot unchanged (Requirement 30)

Task 16.1 runs before any game change. It adds `game/tests/export_deck_fixture.gd` (`extends SceneTree`, run with `godot --headless --path game --script res://tests/export_deck_fixture.gd`, ending with `quit()`). It instantiates `deck_shot.tscn` in a `SubViewport` and, for t = 0.0 to 6.0 s every 0.25 s, records the camera transform, the sea uniforms `elapsed`, `wave_amp` and `albedo_color`, and the transforms of the 4 sheets, 8 spray quads and the foam quads. It writes them to `game/tests/fixtures/deck_shot_e55eefd.json` through `res://` (the only file write, done once by the export tool and never by the game). It also writes `SinkingShot.SEA_SHADER_CODE` to `game/tests/fixtures/sea_shader_e55eefd.txt`. The test compares the shader text after normalising `\r\n` to `\n`, so a CRLF checkout cannot fail it. `git diff --quiet e55eefd -- game/lost_souls/level/deck_shot.gd game/lost_souls/level/deck_shot.tscn game/lost_souls/level/deck_math.gd game/lost_souls/level/rain_layer.gd` is a step of tasks 16.10 and 16.15.

### Correctness Properties (task 16)

Properties 1 to 30 stand, except: Property 26 (the sea grows rougher, 1.6 m and 0.4) is replaced by Property 31, and the node-exactness part of Property 27 reads the new `sea_mesh_height` (its foam relations stand). Each property below is one fuzzed test (seed 42, 500 iterations) tagged `# Feature: prologue-sound, Property N: <text>`, unless it says otherwise.

### Property 31: The swells grow and stay bounded
*For any* two times `a <= b`, `wave_amplitude(b) >= wave_amplitude(a)` and `crest_sharpness(b) >= crest_sharpness(a)`; the values are 0.8 and 0.0 up to `SINK_START_S` and 3.6 and 0.6 from `SWELL_END_S`; `cap_threshold` is unchanged (1.0 to 0.7 over `sea_ramp`); and *for any* `x`, `z`, `t`, `|wave_norm(x, z, t)| <= 1` and `|wave_height(x, z, t)| <= wave_amplitude(t)`.
**Validates: Requirements 29.1, 29.2, 29.3, 29.12**

### Property 32: The horizon gets wavier
*For any* two indices `m <= n` of the sample times 8.0 + 0.5 k (k = 0 to 16), `horizon_waviness` at `n` is at least its value at `m` minus 1e-6; and `horizon_waviness(16.0) >= 2.5 * horizon_waviness(8.0)` and `horizon_waviness(12.0) >= 2.0`.
**Validates: Requirements 29.4**

### Property 33: The mirror height is the drawn grid
*For any* `x`, `z` in [-199, 199] and `t` in [0, 20], `sea_mesh_height(x, z, t)` equals the linear interpolation over the `PlaneMesh` triangle (split `u + v = 1`) of the three `sea_node_height` values of the cell that holds `sea_ac(x, z)`, within 1e-6, and equals `sea_node_height(i, j, t)` at every node. A second, scene-free check builds a `PlaneMesh` (1 by 1, subdivide 13 and 5), maps each vertex to its node and compares the interpolation over its real index triangles with `sea_mesh_height` at the triangle centroids.
**Validates: Requirements 29.5, 29.6, 31.6**

### Property 34: The tint follows the height
*For any* `t` and two heights `h1 <= h2`, `0 <= sea_tint(h1, t) <= sea_tint(h2, t) <= 1`; and the luminance of `SEA_CREST_COLOR` minus that of `SEA_TROUGH_COLOR` is at least 0.15.
**Validates: Requirements 29.7**

### Property 35: Breakers cross the deck on time
*For any* `k` in 0 to 2 and `t`, `breaker_life(k, t)` lies in [0, 1], is 0.0 when `|t - BREAK_HIT_S[k]| >= BREAK_WINDOW_S` and 1.0 at the hit; `breaker_centre_a(k, t)` is strictly increasing in `t` and 0.0 at the hit; and at `t = BREAK_HIT_S[k]`, `breaker_crest_y(k, t)` is above `main_deck_y(t)` and above `sea_mesh_height` at the centre.
**Validates: Requirements 31.1, 31.2, 31.3, 31.5**

### Property 36: Wash stays on top
*For any* `k`, `j` and `t` with `wash_life(k, t) > 0`, the wash quad origin `y` is at least `max(sea_mesh_height, main_deck_y(t)) + FOAM_LIFT_M - 1e-6` at its `x`, `z`; `wash_life(k, t)` is 1.0 at `BREAK_HIT_S[k] + 1.0`.
**Validates: Requirements 31.7**

### Property 37: Foam cells are on or off at the asked density
*For any* `t` in [0, 20], coverage in [0.2, 0.8] and patch origin, the share of `foam_cell_on` over a 40 by 40 cell patch lies within 0.1 of the coverage, and `foam_cell_on` returns the same value for every point inside one cell at the same flicker step.
**Validates: Requirements 31.8, 31.9**

### Property 38: Spray bursts only after a hit, on the camera side, rising
*For any* `i` and `t`, `spray_burst_scale(i, t) > 0` only when `t - (BREAK_HIT_S[k] + SPRAY_DELAY_S)` lies in (0, `SPRAY_LIFE_S`) for some `k`; then the position in the ship frame has `z >= SHIP_BEAM_M / 2`, and for two ages `u1 < u2` of the same burst its `y` (ship frame) at `u2` is at least at `u1`.
**Validates: Requirements 32.1, 32.2**

### Property 39: The final surge is bounded and only rises
*For any* `r >= 0` and two times `a <= b`, `0 <= surge_height(r, a) <= surge_height(r, b) <= SURGE_HEIGHT_M`; it is 0.0 for `t <= SURGE_START_S` and for `r >= SURGE_R1_M`.
**Validates: Requirements 33.4**

Example tests (exhaustive over the Sample_Clock, not fuzzed): the hide and show of the Lower_Half_Point (33.1), the final close (33.2), the visible ship at 8.0 s (33.3), the camera clearance (29.11), with a guard that proves `sight_clearance` reports a wall placed on the line as hidden and an empty line as clear.

### Tests replaced and changed (task 16, one for one; none is weakened)

| File | Old test or assertion | Disposition |
|---|---|---|
| `test_sinking_shot.gd` (19 tests) | `GROUP_COUNTS` (13 groups), `GROUP_SUM` 792, used by `test_total_triangles_within_the_cap` and `test_group_triangles_within_the_table` | The new table (16 groups, 786) at the end of 16.9 (632 after 16.7, 726 after 16.8). The guards stay: +12 for an extra box, +32 for ten quads and then over the cap (818 > 800) |
| | `test_every_material_uses_the_ps1_surface_shader_except_the_sea` (two sea meshes, both `SEA_SHADER_CODE`, `Water/Horizon` exists) | Renamed `..._except_the_sea_and_the_foam`: one sea mesh with `exterior_sea_code()`, every foam-group mesh with `FOAM_SHADER_CODE`, `Water/Horizon` absent, every other mesh `ps1_surface` |
| | `test_water_plane_is_double_sided_with_a_wave_shader` (6 by 6 cells, 72 triangles, horizon quad at z < -100) | Renamed `test_exterior_sea_is_a_view_axis_grid_with_its_own_shader`: subdivide 13 and 5, 168 triangles, `custom_aabb` holds (-200, -200) to (200, 200), `cull_disabled`, `uniform float elapsed`, no horizon |
| | `test_sea_shader_uses_the_elapsed_uniform_and_the_snap` | Same assertions for `SEA_SHADER_CODE` and, added, for `exterior_sea_code()` |
| | `test_shot_has_its_own_camera_light_and_environment` (sea colour from the `SEA_SHADER_CODE` default) | The sea colour is `SEA_TROUGH_COLOR`; the luminance difference to the sky stays at least 0.1 |
| | `test_drowned_city_is_complete` (`city` 276) | `city` 216, and every column `CylinderMesh` has `radial_segments` 6 and `rings` 0 |
| | `test_ship_has_four_decks_and_windows_on_every_deck` (10 window quads per deck) | 5 per deck, every quad at ship-frame `z` above 0.0, same height rule |
| | `test_cliffs_are_irregular_and_graded` (7 boxes, dark below, light above) | Renamed `test_cliffs_are_irregular_one_box_per_stack`: 4 boxes, at least 3 yaws and 3 heights, each top at `SEABED_Y + low_h + up_h`; the star assertions stay |
| | `test_village_lights_on_the_rim_without_omni_lights` (10 to 20 lights, on `CliffUp`) | `VILLAGE_COUNT` 8, two per stack within 1.0 m of the top of `CliffLow%d`; no omni or spot light |
| | `_assert_funnel_mast_and_colours` | Adds `rings` 0 for the funnel; the other assertions stay |
| `test_sinking_shot_weather.gd` (13 tests) | `test_rain_adds_no_triangle` (792, 13 groups) | 786 and 16 groups (632 and 13 after 16.7, 726 after 16.8) |
| | `test_sea_uniforms_follow_the_clock` (three uniforms, horizon `wave_amp` 0.0 and its clock) | The seven uniforms equal their `SinkingMath` values at 7.5, 8.0, 10.5, 12.0, 14.5, 16.0 and 18.0 s; `Water/Horizon` absent |
| | `test_exterior_total_stays_792_with_the_rough_sea` | Renamed `test_exterior_total_stays_786_with_the_swells`, times 0.0, 8.0, 10.5, 12.5, 14.5, 16.0 and 18.0 s |
| `test_sinking_sea_underside.gd` (3 tests) | `test_back_face_dim_is_at_most_035` (nodes `Sea` and `Horizon`) | `Sea` only, plus `Horizon` absent; the value rules stay |
| | `test_sea_shader_has_the_back_face_branch` (`SEA_SHADER_CODE`) | Runs on both strings; the injection guard runs on both |
| `test_sea_rough.gd` (7 tests) | Property 26 `test_the_sea_grows_rougher_and_stays_bounded` | Replaced in place by Property 31 `test_the_swells_grow_and_stay_bounded` |
| | `test_sea_mesh_height_is_exact_at_the_nodes_and_between` (uniform 6 by 6 cells, `_cell_nodes`) | Replaced in place by Property 33 `test_sea_mesh_height_matches_the_drawn_grid` |
| | `test_constants_state_the_calm_and_rough_values` (1.6, 0.4) | 3.6, 0.6 and `SWELL_END_S` 12.0; 0.8, 1.0, 0.7, 8.0, 16.0, 16.5 stay |
| `test_prologue_fade_flow.gd`, `test_sinking_math.gd`, `test_sea_rough.gd` (foam, whitecap and rain tests), `test_prologue_shots.gd`, `test_prologue_sound_flow.gd` | read `sea_material()`, `wave_height`, `sea_mesh_height`, `is_whitecap` | Run to confirm green. A failure is reported, not loosened; a literal changes only with a row here |

`test_deck_shot.gd` is not changed: it asserts `SEA_SHADER_CODE` on the deck sea, which stays true.

### New test groups (task 16)

| Group | File | Tests |
|---|---|---|
| T | `test_deck_unchanged.gd` (16.1) | `test_sea_shader_code_equals_the_e55eefd_text`; `test_deck_shot_matches_the_e55eefd_fixture` (every recorded time and value within 1e-5) |
| P | `test_sea_swell.gd` (pure) | Property 32; Property 34; `test_swell_constants_state_the_request` (0.8, 3.6, 0.6, 8.0, 12.0, 150 m, 105 nodes, 168 triangles); `test_sea_grid_nodes_are_ordered_and_dense_near_the_ship` (strictly increasing, span 400 m, every `a` step from -18 m to 20 m at most 8 m); `test_plane_mesh_split_matches_the_mirror` (the second half of Property 33); `test_camera_stays_a_metre_above_the_sea` |
| Q | `test_sea_breakers.gd` (pure) | Property 35; Property 36; Property 37; Property 38; Property 39; `test_break_hits_start_near_10_s_and_end_before_the_dive`; `test_breakers_reach_across_the_deck` (at the hit the crest line spans `|c| <= BREAK_HALF_WIDTH_M`, which covers the 28 m ship on the diagonal) |
| R | `test_sinking_engulf.gd` (pure) | `test_sight_clearance_sees_a_wall_and_a_clear_line`; `test_crests_hide_and_show_the_lower_half_from_11_s`; `test_last_crest_closes_over_her_before_the_dive`; `test_she_is_visible_when_the_sinking_starts` |
| S | `test_sinking_shot_sea.gd` (scene) | `test_breaker_quads_follow_sinking_math`; `test_wash_quads_follow_sinking_math`; `test_hull_spray_quads_follow_sinking_math_and_face_the_camera`; `test_foam_shader_is_hard_edged` (contains `discard`, no `smoothstep`, no `ALPHA`, no `TIME`; every foam-group material uses it); `test_exterior_budget_is_at_most_800_at_every_second` (0 to 20 s every 0.5 s and the three hits); `test_foam_groups_hide_under_water`; `test_exterior_sea_code_holds_the_grid_constants` |

Net new tests: 2 + 6 + 7 + 4 + 7 = 26. Property 31 and Property 33 replace two tests in place, so they add none. The Mix_Peak test (Requirement 36.1) is the existing `test_measured_worst_case_mix_peak_is_at_most_minus_1_dbfs`, unchanged.

### Windowed contact sheet (task 16)

Same script pattern as task 15 (`%TEMP%\prologue_contact\contact.gd`), copied to a new folder `%TEMP%\prologue_contact3`. It drives the PS1 fog for every frame from `SinkingMath.fog_near`, `fog_far` and the flash colour before each capture, as the task 15 script does. Frames (14): context 6.0, 7.5, 16.5, 18.0 s and the request 8, 9, 10, 11, 12, 13, 14, 15, 15.5, 16 s. Output: `frame_<t>.png`, `contact_sheet.png` (5 columns), `report.txt` with the mean luminance. The report also lists, for each frame from 8 s to 16 s, the numbers from `SinkingMath` at that t: Horizon_Waviness, whether the Lower_Half_Point is hidden, how many Hull_Top_Corners are hidden, and which Breakers have a life above 0.0. It says nothing about how the frames look. Run windowed with `--rendering-driver opengl3`, never `--headless`, with no other Godot instance running.

### Risks (task 16)

| Risk | Handling |
|---|---|
| The prototype numbers move once the shader is real (float precision, `round()` of the vertex index) | The tests read the mirror functions, which share the node rule. The index uses `round((VERTEX.x + 0.5) * 14.0)` on exact `PlaneMesh` positions (multiples of 1/14), and `test_plane_mesh_split_matches_the_mirror` checks the mapping on the real arrays. |
| A crest hides the hull at fewer than 25 percent or more than 85 percent of the samples after tuning | `SWELL_K`, `SWELL_W`, `SWELL_AMPLITUDE_END_M` and `BREAK_HEIGHT_M` are the tuning knobs; Group R fails until the relation holds. |
| The camera passes through a crest between 16.0 s and 16.5 s as it descends | Accepted (the camera dives at 16.5 s); the clearance requirement covers 6.0 to 16.0 s. The contact sheet shows 16.0 and 16.5 s. |
| The breaker quads pass through the superstructure boxes | Intended: the water washes through the decks. The picture is the user's check. |
| A Foam_Shader cell flicker at 6 Hz | Small specks, not a flash; no area changes brightness as a whole. Noted for the user's photosensitivity check. |
| The hash in the shader differs from the GDScript mirror on some GPUs (`sin` precision) | The tests check the CPU statistics (density, cell constancy); the look is the user's check. |
| The far-side lifeboats may show through gaps | They are kept, so nothing changes there. |
| Removing the horizon quad leaves a gap at the edge of the grid against the sky | The edge is at 200 m, beyond the fog far of 160 m, so it has the fog colour. Checked by the contact sheet, not by a test. |
| Real browser look and frame rate | NOT VERIFIED; row G of `docs/web-build.md`. Firefox is NOT VERIFIED (deferred by the user, not tested yet). |

### Traceability (task 16)

| Requirement | Design section | Tests | Tasks |
|---|---|---|---|
| 29 Swells, horizon | `SinkingMath` additions; `SinkingShot` changes | Properties 31 to 34; Groups P, S | 16.2, 16.3, 16.8 |
| 30 Deck unchanged | Deck shot unchanged | Group T; `test_deck_shot.gd` | 16.1, 16.10 |
| 31 Breakers, Wash, Foam_Shader | `SinkingMath` additions; `SinkingShot` changes | Properties 35 to 37; Groups Q, S | 16.4, 16.5, 16.9 |
| 32 Hull_Spray | `SinkingMath` additions | Property 38; Groups Q, S | 16.4, 16.5, 16.9 |
| 33 Under a crest | Camera, hull and crest geometry | Property 39 (Group Q); Group R | 16.4, 16.6 |
| 34 Budget | Measured groups; Triangle budget | Groups S; replaced tests | 16.7, 16.8, 16.9 |
| 35 Sound | Sound (task 16) | `test_prologue_mix.gd`; `mix_prologue.py` | 16.12 |
| 36 Tests, docs, publication | Contact sheet; Risks | the whole suite | 16.10 to 16.16 |
