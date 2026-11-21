# Implementation Plan: audio-atmosphere

## Overview

This plan gives the finished Day 1 level of *Atlantis: Lost Souls* a soundscape: a deep-water ambience
bed, positioned water drips, irregular hull groans, and a one-time burst of heavy stalker footsteps
when the player first enters the Atrium. The player is a ghost and makes no sound, so every footstep
the player hears is a threat. This spec **consumes the five earlier specs unchanged** (`ps1-renderer-core`,
`ps1-post-process`, `first-person-controller`, `flashlight`, `sunken-ship-day-1`). Nothing under
`game/addons/` is touched, and `player.gd` and `flashlight.gd` are never modified. All new code and
scenes live under `game/lost_souls/` and the tests under `game/tests/`.

**The audio files already exist.** `game/lost_souls/audio/` holds `ambience_deep_water.ogg`,
`drip_01.ogg`, `hull_groan_01.ogg`, `stalker_step_01.ogg` (all CC0, effects baked in offline) and a
`CREDITS.md` with four entries. The manual acquisition step was **done by the user**, and **no coding
task adds or creates an audio file or `CREDITS.md`**. The tasks only import the files, commit their
`.import` and `.uid` files, set Loop on the ambience, and verify the credits. As a robustness rule, a
cue whose file is missing is still a graceful silent no-op.

The order follows the design so a beginner can confirm progress one small step at a time:

1. Build the **pure logic** first: `AudioLogic.next_interval` and `AudioLogic.step_interval`, with no
   scene and no autoload.
2. Prove it with the gdUnit4 suite `test_audio_logic.gd` (properties at seed 42 with 500+ iterations,
   plus the truth-table cases), then checkpoint with the prior 69 tests still passing.
3. Build the `AudioManager` script in **six sequential steps that all edit the same file**
   (`audio_manager.gd`): declarations and buses, lifecycle, cue resolution, the timer system, stalker
   footsteps with the freed-emitter guards, and the ending fade. While the script is built, the level
   edits to `day1_level.tscn` (three sequential steps) run alongside, because they touch a different
   file.
4. Register the `AudioManager` autoload in `project.godot` (only after the script exists) and import
   to confirm it compiles.
5. Make the minimal `day1_scene.gd` edits (`_bind_audio()`, the Atrium trigger handler, one ending
   fade call).
6. Write the headless smoke test `test_audio_smoke.gd` (including a simulated restart by freeing and
   re-instantiating the Day 1 scene) and add one line to the existing `test_day1_smoke.gd` teardown.
7. A manual eye-and-ear checkpoint for the user, then the docs (`kiro-usage.md` bullet and a check of
   the existing `CREDITS.md`), then a final checkpoint.

**This spec has no optional tasks** (no sub-task is marked `*`): the headless smoke test is the only
automated check of the scene wiring and the timer contract, and the docs disclosure was required in
every prior spec.

**Implementation language: GDScript** (the design gives concrete GDScript, so no language question is
needed).

Design points every `audio_manager.gd` task must honor:
- **Timer contract.** The groan and step countdowns each have a field plus a separate `_scheduled`
  flag; there is no `-1.0` sentinel. The due-callback **returns the next countdown**, `_tick` stores
  exactly that value, and neither `_tick` nor the callback writes the countdown field afterwards. A
  callback that ends its timer sets the flag false.
- **Freed emitters after a restart (`reload_current_scene()` in production).** `_stop_players()` (from `stop()`, `reset()` and the
  fade tween's `finished`) and `_positional_playing()` skip invalid instances (`is_instance_valid`).
  `stop()` and `reset()` clear the emitter caches; `start()` re-discovers emitters through the groups.
- **Randomize on reset.** `reset()` calls `randomize()` on both `RandomNumberGenerator` instances. The
  `AudioLogic` tests keep fuzzer seed 42; the smoke tests assert bounds and counts, never exact intervals.
- **Drips every 4 to 10 s**, groans every 20 to 60 s, four drip emitters.

Project code rules that apply to every GDScript task below:
- Static typing on all variables, parameters, and return values; explicitly type locals (a Variant
  inference is a parse error under warnings-as-errors).
- Keep every function under 40 lines.
- Use `@onready` for node references; never fetch nodes in `_process`. Use `delta` for all timers.
- Read input only through the Input Map; this spec adds no input action.
- Prefix private members with an underscore.
- `AudioLogic` gets `class_name`; `audio_manager.gd` must have **no `class_name`** (an autoload script
  with a `class_name` equal to its autoload name fails with "hides an autoload singleton").
- Load cue files only from `res://`, always `ResourceLoader.exists()` before `load()`, never
  `FileAccess`, never `user://`, no network call, no bus effect.

Repo gotchas carried from the prior specs (apply to every write):
- Write every `.gd` with **real tab** indentation, **UTF-8 without a BOM**, using the file-writing tool.
  **Never** use a PowerShell here-string (it strips tabs). Verify with the linter after writing:
  `C:/Users/lophiiformes/AppData/Local/Programs/Python/Python312/python.exe -m gdtoolkit.linter <file>`
  run from the repo root.
- Write `.tscn` and `.godot` files **UTF-8 without a BOM** with **LF** newlines. Edit `project.godot`
  with a BOM-free, precise edit that preserves the rest of the file.
- Run gdUnit4 headless via `addons/gdUnit4/runtest.cmd --ignoreHeadlessMode -a res://tests` with
  `GODOT_BIN` set. Redirect the output to a log in `cmd` (PowerShell truncates Godot output), **read the
  log with the file reader**, then delete the log and the generated `game/reports/` directory.
- Run `--headless --import` **twice** after adding scripts or scenes so Godot generates the `.uid`
  files, and commit them. Do not hand-write `.uid` files.
- Do not touch `player.gd`, `flashlight.gd`, or anything under `game/addons/`.

## Tasks

- [x] 1. Create the pure AudioLogic module (Req 9)
  - [x] 1.1 Implement `AudioLogic.next_interval` and `AudioLogic.step_interval`
    - Create `game/lost_souls/audio/audio_logic.gd` (this creates the folder) with
      `class_name AudioLogic` and `extends RefCounted`. Both functions are `static`, fully typed, read
      only their parameters, and are each under 40 lines.
    - `next_interval(min_s: float, max_s: float, roll: float) -> float`: `lo = minf(min_s, max_s)`,
      `hi = maxf(min_s, max_s)`, `r = clampf(roll, 0.0, 1.0)`; return `lo` when `r <= 0.0`, `hi` when
      `r >= 1.0`, otherwise `clampf(lo + (hi - lo) * r, lo, hi)`, exactly as in the design.
    - `step_interval(speed: float, stride_m: float, min_s: float, max_s: float) -> float`: return `0.0`
      unless `speed > 0.0 and stride_m > 0.0` (the guard also catches NaN); otherwise swap the bounds
      with `minf`/`maxf` and return `clampf(stride_m / speed, lo, hi)`.
    - Add no ducking function (Req 9.12 is satisfied vacuously). Lint after writing.
    - _Requirements: 9.1, 9.2, 9.3, 9.4, 9.5, 9.6, 9.7, 9.8, 9.9, 9.10, 9.11_

- [x] 2. Write the AudioLogic gdUnit4 suite (Req 10)
  - [x] 2.1 Write the `next_interval` properties and truth table in `test_audio_logic.gd`
    - Create `game/tests/test_audio_logic.gd` extending `GdUnitTestSuite`, with constants
      `FUZZER_SEED := 42` and `FUZZER_ITERATIONS := 500` at the top, mirroring `test_flashlight_math.gd`.
      Derive bounds in [-10, 70] and rolls in [-2, 3] from `FloatFuzzer` values with `lerpf`, so swapped
      bounds and out-of-range rolls occur. One test per property, each tagged
      `# Feature: audio-atmosphere, Property N: <text>`; assert relations, never recompute the formula.
    - Properties 1 (bounded), 2 (monotonic in roll), 3 (deterministic, covers `next_interval` here),
      4 (equal bounds give that value), 5 (swap symmetry), 6 (out-of-range rolls clamp).
    - Truth table: `(2, 6, 0.0) == 2`, `(2, 6, 1.0) == 6`, `(2, 6, 0.5) == 4`, `(3, 3, 0.7) == 3`,
      `(6, 2, 0.5) == 4`, rolls `-1` and `2` equal the roll-0 and roll-1 values.
    - _Requirements: 9.2, 9.3, 9.4, 9.5, 9.10, 10.1, 10.2, 10.5, 10.6, 10.7_
  - [x] 2.2 Add the `step_interval` properties and truth table to `test_audio_logic.gd`
    - Append to the same file. Properties 7 (zero for `speed <= 0` and for `stride_m <= 0`), 8 (bounded
      within the swapped-if-needed bounds for speed and stride above 0), 9 (non-increasing as speed
      increases, `0 < a <= b`), and the `step_interval` half of Property 3 (deterministic).
    - Truth table: `(0, 1.6, 0.4, 2.0) == 0.0`, speed `-1` gives `0.0`, stride `0` and `-1` give `0.0`,
      speed 100 gives `0.4` (lower clamp), speed 0.1 gives `2.0` (upper clamp), speed 2.0 gives `0.8`,
      and swapped cadence bounds `(…, 2.0, 0.4)` equal `(…, 0.4, 2.0)`.
    - _Requirements: 9.6, 9.7, 9.8, 9.9, 9.10, 10.3, 10.4, 10.5, 10.6, 10.7_

- [x] 3. Checkpoint — AudioLogic suite green
  - Run the suite headless via `addons/gdUnit4/runtest.cmd --ignoreHeadlessMode -a res://tests`
    (`GODOT_BIN` set, output redirected to a log and read with the file reader). Ensure
    `test_audio_logic.gd` passes and the **prior 69 tests still pass**. Delete the log and
    `game/reports/`. Ensure all tests pass, ask the user if questions arise.

- [x] 4. Build the AudioManager script (Req 1 to 7, 11, 12), six sequential edits to ONE file
  - Helper ordering: each helper is defined in the task before the first task that calls it
    (`_restore_buses`, `_kill_fade`, `_is_live` in 4.2; `_load_cue`, `_resolve_path` in 4.3;
    `_on_step_due` and the step tick in 4.5). Only the stubs listed in 4.2 are forward declarations.
  - [x] 4.1 Declarations, constants, cue slot table, buses in `_ready`, and groups
    - Create `game/lost_souls/audio/audio_manager.gd` with `extends Node` and **no `class_name`**.
      Constants per the design: `BUS_MASTER`, `BUS_AMBIENCE`, `BUS_SFX`, `DEFAULT_BUS_DB` (0.0),
      `SILENT_DB` (-80.0), `MAX_POSITIONAL_PLAYERS` (6), `DRIP_MIN_S` 4.0, `DRIP_MAX_S` 10.0,
      `GROAN_MIN_S` 20.0, `GROAN_MAX_S` 60.0, `STEP_STRIDE_M` 1.6, `STEP_MIN_S` 0.4, `STEP_MAX_S` 2.0,
      `DEMO_SPEED` 1.2, `DEMO_STEP_COUNT` 6, `GROUP_DRIP` (`drip_emitter`), `GROUP_STALKER`
      (`stalker_step_emitter`). **No `RNG_SEED` and no `UNSCHEDULED`.** Do not write the numeric fade
      length anywhere; the fade duration is a parameter.
    - `CUES: Dictionary` mapping `ambience_deep_water`, `drip`, `hull_groan`, `stalker_step` to
      `{"path": "res://lost_souls/audio/<name>.ogg", "bus": ...}` with the file names from the design
      (`ambience_deep_water.ogg`, `drip_01.ogg`, `hull_groan_01.ogg`, `stalker_step_01.ogg`).
    - State fields (all private, typed): `_running`, `_ending`, `_rng_drip`, `_rng_groan`,
      `_drip_timers: Dictionary`, `_groan_scheduled: bool`, `_groan_left: float`,
      `_step_scheduled: bool`, `_step_left: float`, `_stalker_speed`, `_demo_steps_left`, `_demo_fired`,
      `_drip_emitters: Array[AudioStreamPlayer3D]`, `_stalker_emitter`, `_ambience_player`,
      `_groan_player`, `_warned`, `_play_counts`, `_fade_tween`.
    - `_ready()` calls only `_ensure_buses()` and `set_process(false)`: it creates `Ambience` and `SFX`
      (send to `Master`) if missing, never duplicates a bus, adds no effect, starts no timer and plays
      nothing. `_process(delta)` calls `advance(delta)`. Add `advance()` as a stub that returns when not
      running, so the file parses.
    - Lint after writing.
    - _Requirements: 1.2, 1.4, 1.5, 2.1, 3.1, 3.9, 3.10, 12.3, 12.5, 12.6, 12.8, 13.9_
  - [x] 4.2 Lifecycle: `start()`, `stop()`, `reset()`, idle rule, randomize, cache clearing
    - Edit the same file. `start()` returns if `_running` or `_ending`; otherwise `_ensure_buses()`,
      `_ensure_players()` (creates the two `AudioStreamPlayer` children once), `_discover_emitters()`
      (group lookup with the `_is_live(node)` check; add `_is_live` here), `_running = true`,
      `_start_ambience()` (a thin call; the body arrives in 4.3), then `_schedule_drips()`,
      `_schedule_groan()`, `_schedule_step()` and `set_process(true)`. Add `is_running()`, `is_ending()`,
      `scheduled_timer_count()` (drip entries plus one per true `_scheduled` flag), and the small helpers
      `_cancel_timers()` (clears both flags and `_drip_timers`) and `_clear_emitter_caches()`.
    - Add the **full** helpers `_restore_buses()` (sets `Ambience` and `SFX` to `DEFAULT_BUS_DB`;
      `Master` is left untouched) and `_kill_fade()` (kills a valid `_fade_tween`, then nulls it) in this
      task, because `reset()` uses them. Task 4.6 only calls them.
    - `stop()`: `_running = false`, cancel timers, `_stop_players()`, `_clear_emitter_caches()`,
      `set_process(false)`. `reset()`: `_kill_fade()`, `stop()`, clear `_ending`, `_stalker_speed`,
      `_demo_steps_left`, `_demo_fired`, `_warned`, `_play_counts`, call `_restore_buses()`, and call
      **`randomize()` on both** `_rng_drip` and `_rng_groan`. Because `_restore_buses()` leaves `Master`
      untouched, `reset()` also sets `Master` to `DEFAULT_BUS_DB` itself (one inline line, Req 2.6).
      Calling `reset()` twice leaves the same Idle state.
    - Stub only the bodies that later tasks complete (`_stop_players` in 4.3, `_start_ambience` in 4.3,
      `_schedule_drips` and `_schedule_groan` in 4.4, `_schedule_step` in 4.5) as far as needed for the
      file to parse and lint.
    - _Requirements: 2.2, 2.3, 2.4, 2.5, 2.6, 2.8, 2.10, 4.4, 5.8, 11.6, 11.8_
  - [x] 4.3 Cue resolution: `resolve_stream`, once-per-slot warnings, play helpers, players cap
    - Edit the same file. Add the test-visible helper `_load_cue(path: String) -> AudioStream`: it
      returns `null` (logging no error) when the path is empty or `ResourceLoader.exists(path)` is
      false, otherwise `load(path) as AudioStream`. Add `_resolve_path(slot: StringName, path: String)
      -> AudioStream`, which calls `_load_cue` and records one `_warn_once` for the slot when it gets
      `null`. `resolve_stream(slot)` returns `null` for an unknown slot (one warning naming it) and
      otherwise returns `_resolve_path(slot, <registry path>)`. Add `_warn_once` (`push_warning`, never
      `push_error`), `has_warned()`, `play_count()`.
    - `_play_3d(slot, emitter)` counts the request, returns when the emitter is not valid or
      `_positional_playing() >= MAX_POSITIONAL_PLAYERS`, then sets stream and bus and plays.
      `_play_2d(slot, player)` mirrors it for `AudioStreamPlayer`. Add `_positional_playing()` that skips
      invalid instances with `is_instance_valid()`. Complete `_start_ambience()` (no second instance if
      already playing; sets the stream's `loop` property when the stream class exposes one, as an
      intentional backup to the Loop import setting; silent when the file is missing) and
      `_stop_players()` (skips invalid instances).
    - _Requirements: 3.3, 3.4, 3.5, 3.6, 3.7, 3.8, 3.9, 4.2, 4.3, 4.4, 4.5, 12.2, 12.3_
  - [x] 4.4 Timer system: `advance`, `_tick`, drips, groans (corrected contract)
    - Edit the same file. Implement the **timer contract**:
      `advance(delta)` returns if not running, calls `_tick_drips(delta)`, then
      `if _groan_scheduled: _groan_left = _tick(_groan_left, delta, _on_groan_due)`. The matching step
      line is added in 4.5, together with `_on_step_due`, so no callable refers to a function that does
      not exist yet. `_tick(left, delta, due: Callable) -> float` returns `left - delta` while it is
      above 0.0, otherwise `return due.call() as float`. `_tick` writes no field.
    - `_schedule_groan()` sets the flag and rolls `_groan_left`. `_on_groan_due() -> float` plays
      `hull_groan` through `_play_2d` only if the groan player is valid and not playing, and **returns**
      the next interval; it never writes `_groan_left`.
    - `_schedule_drips()` gives each cached emitter its own roll from `_rng_drip`;
      `_tick_drips(delta)` prunes freed emitters, plays `drip` through `_play_3d` when an emitter's
      countdown reaches 0, and stores one new roll in `DRIP_MIN_S`..`DRIP_MAX_S`. Add `_roll_interval`
      delegating to `AudioLogic.next_interval`. Timers keep running when the cue file is missing.
    - Leave `_schedule_step()`, `_next_step_countdown()` and the step tick to 4.5.
    - _Requirements: 1.4, 5.4, 5.5, 5.7, 5.8, 6.1, 6.2, 6.3, 6.5, 2.3_
  - [x] 4.5 Stalker footsteps, demo, one-time latch, and freed-emitter guards
    - Edit the same file. In `advance(delta)` add the step line
      `if _step_scheduled: _step_left = _tick(_step_left, delta, _on_step_due)` (after `_on_step_due`
      is defined below). `set_stalker_speed(speed)` stores `maxf(speed, 0.0)`, sets
      `_demo_steps_left = -1` (unlimited for a future stalker) and calls `_schedule_step()`;
      `get_stalker_speed()`. `play_stalker_demo() -> bool` returns `false` and does not latch unless
      running and not already fired; otherwise it latches `_demo_fired`, sets `_demo_steps_left =
      DEMO_STEP_COUNT` and `_stalker_speed = DEMO_SPEED`, schedules the step and returns `true`.
    - `_schedule_step()` stores `_step_left = _next_step_countdown()`. `_next_step_countdown() -> float`
      sets `_step_scheduled = seconds > 0.0` from `AudioLogic.step_interval(...)` (0.0 when not running)
      and returns the seconds; it writes no countdown field. `_on_step_due() -> float` plays
      `stalker_step` through `_play_3d(&"stalker_step", _stalker_emitter)`, decrements the bounded demo
      count, sets `_stalker_speed = 0.0` when it reaches 0, and **returns** `_next_step_countdown()`.
      Result: after the last demo step the flag is false and no further step plays.
    - Confirm the guards: `_stop_players()` and `_positional_playing()` use `is_instance_valid()`;
      `_clear_emitter_caches()` nulls `_stalker_emitter`; `_discover_emitters()` uses `_is_live` so a
      reload cannot pick up the old level's nodes. Add no stalker AI or movement.
    - _Requirements: 7.2, 7.3, 7.4, 7.5, 7.6, 7.7, 7.8, 7.10, 7.11, 12.3_
  - [x] 4.6 Ending fade, restore, and Master volume
    - Edit the same file. `begin_ending_fade(duration)` is idempotent; it sets `_ending`, clears
      `_running`, cancels timers, turns processing off, kills any earlier fade, and then either sets both
      buses to `SILENT_DB` and stops players at once (duration at most 0) or creates a tween that fades
      `Ambience` and `SFX` (never `Master`) from the current `Ambience` volume to `SILENT_DB`, with
      `finished` connected to `_stop_players` (guarded, so it is safe after a reload). Add
      `_set_fade_db`. The fade tween calls the existing `_kill_fade()`, and the restore is the existing
      `_restore_buses()` from 4.2 (do not redefine them here). The fade length is the argument only.
    - `set_master_volume(linear)` clamps to [0, 1] and applies `maxf(linear_to_db(clamped), SILENT_DB)`
      to `Master`. A missing ambience file leaves the fade valid with nothing playing.
    - Verify all functions are under 40 lines and lint the whole file.
    - _Requirements: 2.10, 11.1, 11.2, 11.3, 11.5, 11.6, 11.8, 11.9, 12.9_

- [x] 5. Register the AudioManager autoload (Req 1)
  - [x] 5.1 Add `AudioManager` to `[autoload]` in `project.godot`
    - Only after `audio_manager.gd` exists (4.6 done). With a BOM-free, precise edit, add
      `AudioManager="*res://lost_souls/audio/audio_manager.gd"` after the existing `GameState` line in
      `[autoload]`. Preserve the rest of the file byte for byte (LF newlines, spaces not tabs).
    - Verify `[autoload]` still holds `GameState` and adds only `AudioManager` (exactly two entries),
      nothing else was dropped, and no BOM was written.
    - _Requirements: 1.1, 1.3, 13.7_
  - [x] 5.2 Import twice, commit `.import` and `.uid` files, set Loop on the ambience, confirm the autoload compiles
    - Run `--headless --import` **twice** so the `.uid` files for `audio_logic.gd` and
      `audio_manager.gd` are generated and the four `.ogg` files in `game/lost_souls/audio/` are
      imported; read the output with the file reader. Confirm there is **no** "hides an autoload
      singleton" error and no parse error.
    - Confirm a `.ogg.import` file now exists next to each of the four audio files. **Commit those
      `.import` files together with the new `.uid` files.** The `.godot/imported/` cache stays ignored.
      The current `.gitignore` ignores `.godot/` and `game/.godot/` but not `*.import`; re-check it, and
      if `*.import` would be ignored, stop and ask the user for a `.gitignore` fix instead of editing
      it silently.
    - **Ambience loop, import setting:** edit only `game/lost_souls/audio/ambience_deep_water.ogg.import`
      so its `[params]` section has `loop=true`, keeping every other param unchanged, UTF-8 without a
      BOM, LF newlines. Re-run `--headless --import` and verify `loop=true` survived in that file. The
      other three cues keep `loop=false`.
    - The code also sets `loop` on the ambience stream when it loads it (Task 4.3), if the stream class
      exposes the property. The import setting and the code backup are both intentional.
    - _Requirements: 1.2, 1.3, 4.3, 13.5, 14.1_

- [x] 6. Add the audio nodes to the level (Req 5, 7, 12.3), sequential edits to `day1_level.tscn`
  - [x] 6.1 Add `AudioEmitters` and the four drip emitters
    - Edit `game/lost_souls/level/day1_level.tscn`. Add a `Node3D` named `AudioEmitters` under `ShipInterior`, and four
      `AudioStreamPlayer3D` children in group `drip_emitter`: `Drip_CorridorA` (5.0, 2.7, -0.8),
      `Drip_CorridorB1` (31.0, 2.7, 0.8), `Drip_CorridorB2` (44.0, 2.7, -0.8), `Drip_CorridorC`
      (68.0, 2.7, 0.8), each with `max_distance` 14, `unit_size` 2, `bus` `Ambience`, and **no stream
      assigned and no script**.
    - No geometry, collision, material or light changes. UTF-8 without BOM, LF.
    - _Requirements: 5.1, 5.2, 5.3, 5.6, 12.3, 13.8_
  - [x] 6.2 Add the `AtriumTrigger` Area3D
    - Edit `day1_level.tscn` (after 6.1). Add `AtriumTrigger` (`Area3D`) under `ShipInterior` at
      (16.0, 1.5, 0.0), group `atrium_trigger`, `collision_layer` 0, `collision_mask` 1, `monitoring`
      true, `monitorable` false, with child `AtriumTriggerShape` (`CollisionShape3D`, `BoxShape3D` size
      (2.0, 3.0, 2.4)). Add the one new sub-resource and increment `load_steps`. No script.
    - _Requirements: 7.8, 13.8_
  - [x] 6.3 Add the `StalkerStepEmitter` under `StalkerPlaceholder`
    - Edit `day1_level.tscn` (after 6.2). Add `StalkerStepEmitter` (`AudioStreamPlayer3D`) as a child of
      the existing `StalkerPlaceholder` at (0.0, 1.0, 0.0), group `stalker_step_emitter`, `max_distance`
      40, `unit_size` 6, `bus` `SFX`, no stream, no script. `StalkerPlaceholder` itself stays unchanged
      and inert.
    - Confirm the positional total is 5 (4 drips + 1 stalker), under the cap of 6.
    - _Requirements: 7.1, 7.9, 7.11, 12.3, 13.8_

- [x] 7. Wire the audio into the Day 1 scene (Req 2.7, 4, 7.8, 11)
  - [x] 7.1 Make the three minimal edits to `day1_scene.gd`
    - Edit `game/lost_souls/level/day1_scene.gd` only (after 5.2 and 6.2). Add `var _atrium_trigger:
      Area3D`. Call `_bind_audio()` in `_ready()` after `_resolve_nodes()` and before `_capture_mouse()`.
    - `_bind_audio()`: `AudioManager.reset()`, `AudioManager.start()`, then
      `_atrium_trigger = get_tree().get_first_node_in_group("atrium_trigger") as Area3D` and, if not
      null, connect `body_entered` to `_on_atrium_trigger_body_entered(body: Node3D)`. The handler returns
      when `_ended` or `body != _player`, otherwise calls `AudioManager.play_stalker_demo()`.
    - In `_run_ending()`, add one line after `_ended = true`:
      `AudioManager.begin_ending_fade(Day1Hud.ENDING_FADE_SECONDS)`. Do not alter the interact, gate,
      capture or restart logic. Add no numeric copy of the fade length. Lint the file.
    - _Requirements: 2.7, 4.1, 4.6, 7.8, 11.2, 11.4, 11.5, 11.7, 13.8_

- [x] 8. Headless smoke tests (Req 14, 2.9)
  - [x] 8.1 Write `test_audio_smoke.gd` with the non-scene cases
    - Create `game/tests/test_audio_smoke.gd` extending `GdUnitTestSuite`. `before_test()` and
      `after_test()` both call `AudioManager.reset()`. Drive time with `AudioManager.advance(delta)`; assert
      bounds and counts only, never exact intervals or the random sequence.
    - Cases from the design: 1 idle before start (not running, 0 timers, buses at default); 2 exactly two
      autoloads `GameState` and `AudioManager` read from `ProjectSettings`; 3 buses exist, `_ensure_buses`
      twice leaves `bus_count` unchanged, every bus has 0 effects; 4 real files and the missing-file
      path: `_load_cue("res://lost_souls/audio/__missing__.ogg")` returns `null` and logs no error;
      `_resolve_path(&"test_missing", <that path>)` returns `null` and `has_warned(&"test_missing")` is
      true; the unknown slot `&"nope"` returns `null` with exactly one warning and no crash; and for each
      of the four REAL slots `resolve_stream` returns a non-null stream with no error and no warning
      (never assert `null` for a real slot); 5 one warning per slot: `_resolve_path(&"test_missing", ...)`
      twice leaves one warned entry, and `reset()` clears it; 8 `GROAN_MIN_S >= DRIP_MAX_S`; 12 demo refused while idle and not latched;
      13 ending fade with duration 0 silences `Ambience` and `SFX`, leaves `Master`, schedules nothing,
      and `reset()` restores; 14 reset mid-fade with a live tween restores both buses; 17 master volume
      clamps.
    - _Requirements: 2.3, 2.8, 2.9, 3.6, 3.7, 3.8, 6.2, 11.1, 11.8, 12.5, 12.8, 12.9, 14.1, 14.2, 14.4, 14.5_
  - [x] 8.2 Add the scene-based cases to `test_audio_smoke.gd`
    - Append to the same file, instantiating `day1_scene.tscn`. Cases: 6 start and stop (5 timers after
      start, 0 after `stop()`, `advance(100.0)` plays nothing); 7 drips (advancing `DRIP_MAX_S + 1.0` s in
      0.1 s steps gives `play_count(&"drip") >= 4`); 9 cap (at most 6 `AudioStreamPlayer3D` nodes, exactly
      4 in `drip_emitter`, exactly 1 in `stalker_step_emitter`); 10 stalker speed (none scheduled at 0,
      one after `set_stalker_speed(1.0)`, none back at 0); 11 the demo fires once (6 steps, speed back to
      0) **and the timer contract**: once the step count is reached `scheduled_timer_count()` drops by one
      and a further `advance(10.0)` plays no more steps; re-entering plays nothing; after `reset()` and
      `start()` it can fire again; 15 the ending hook (`is_ending()` true, `is_running()` false); 19 no
      scheduling after `stop()`; plus cases 16 and 18 below.
    - Case 16, a **simulated restart** (do NOT call `get_tree().reload_current_scene()`: under gdUnit4
      the current scene is the test runner, so that would reload the runner): instantiate and add the
      Day 1 scene, trigger the ending with a NON-ZERO fade, `queue_free()` the Day 1 instance,
      `await get_tree().process_frame` so it is actually freed, then instantiate and add a NEW Day 1
      scene (its `_ready` runs `AudioManager.reset()` then `start()`). Assert no errors, both `Ambience`
      and `SFX` buses at their default volumes, running with the ambience player present, playing and not
      ending, the emitters re-discovered (4 drip and 1 stalker, all valid, in the tree, and instances of
      the NEW scene with none stale, 5 timers), `play_stalker_demo()` returns `true` again, and no faded
      or half-faded player surviving. The production restart (`reload_current_scene` on Enter in
      `day1_scene.gd`) stays unchanged.
    - Case 18 scene smoke: with the four shipped files present, spawning the scene logs no script or
      load error, and the four real slots resolve and play with no error.
    - _Requirements: 2.5, 2.7, 2.10, 5.1, 5.4, 5.8, 7.3, 7.4, 7.8, 7.9, 11.4, 11.5, 11.6, 11.8, 12.3, 14.1, 14.3, 14.5, 14.6_
  - [x] 8.3 Add `AudioManager.reset()` to `after_test()` in `test_day1_smoke.gd`
    - Edit the existing `game/tests/test_day1_smoke.gd` (after 7.1). Add only the one line
      `AudioManager.reset()` to its `after_test()` (create the function only if it does not exist), so the
      autoload never keeps running into later test files. Keep every other line unchanged.
    - _Requirements: 2.9_

- [x] 9. Checkpoint — full suite green
  - Run the whole suite headless via `addons/gdUnit4/runtest.cmd --ignoreHeadlessMode -a res://tests`
    (`GODOT_BIN` set, output redirected to a log and read with the file reader). Ensure the prior 69
    tests, `test_audio_logic.gd`, `test_audio_smoke.gd` and `test_day1_smoke.gd` all pass with no
    errors. Delete the log and `game/reports/`. Ensure all tests pass, ask the user if questions arise.

- [-] 10. Checkpoint — EYE-AND-EAR check (manual, user) (Req 14.7)
  - **Editor run with the four shipped files:** play `day1_scene.tscn` in the editor and confirm there
    are no audio errors in the output panel. Walking into the Atrium, finishing the ending, and pressing
    Enter to restart all behave normally.
  - **Listen:** a seamless ambience loop (Loop is set in the import settings of
    `ambience_deep_water.ogg`, with the code flag as backup); drips from their corridor positions (4 to 10 s apart, fading with distance); irregular groans,
    rarer than drips; about six heavy steps from the direction of Corridor B when first entering the
    Atrium, **once only**; the ending fade to near silence with the "6 days remain" screen; Enter during
    the fade restarting at full volume; and no sound from the player's own movement.
  - **Web build:** audio starts after the first click and 3D panning follows the head turn. If drips do
    not pan under Sample playback, the fallback is stream playback on the five emitters.
  - Ensure all checks pass, ask the user if questions arise.

- [x] 11. Document this spec's additions
  - [x] 11.1 Append the audio-atmosphere bullet to `docs/kiro-usage.md`
    - Append one bullet in the established style: the Kiro audio-atmosphere additions (`AudioLogic`,
      `AudioManager` autoload, level emitters and trigger, scene hooks, tests); the **ghost decision**
      (the player makes no footsteps; the flashlight is called the "soul-light"; only the stalker has
      footsteps); that the five earlier specs were **consumed unchanged**; and that **real third-party
      audio is now in the repo (four CC0 `.ogg` files with the effects baked in offline), credited in
      `game/lost_souls/audio/CREDITS.md`**. Do not touch `docs/progress.md`.
    - _Requirements: 8.7, 13.1, 13.5_
  - [x] 11.2 Check the existing `CREDITS.md` (read-only)
    - Do **not** create or overwrite `game/lost_souls/audio/CREDITS.md`; it already exists. Read it and
      verify it has exactly one entry for each of the four `.ogg` files (`ambience_deep_water.ogg`,
      `drip_01.ogg`, `hull_groan_01.ogg`, `stalker_step_01.ogg`), and that each entry has an author, a
      source URL, a licence and the modifications.
    - Verify no `.ogg` in `game/lost_souls/audio/` lacks an entry and no entry points at a missing file.
      Report any gap to the user. Do not invent or fill in data.
    - _Requirements: 13.5_

- [~] 12. Final checkpoint — everything wired and committed
  - Ensure the full suite is green, the autoload list is exactly `GameState` + `AudioManager`, the four
    `.ogg.import` files are committed (the ambience one with `loop=true`), and every
    new `.gd` has its `.uid` file (`audio_logic.gd.uid`, `audio_manager.gd.uid`, and the new test files'
    `.uid` files). `player.gd`, `flashlight.gd` and `game/addons/` have no diff. No `FileAccess`,
    `user://`, network call, bus effect or `class_name AudioManager` exists in the audio code. Delete the
    test log and `game/reports/`. Git status plan: commit on a `feature/audio-atmosphere` branch in small
    focused commits (logic and tests, manager, autoload, level, scene hooks, smoke tests, docs), with the
    `.uid` files included. Ensure all tests pass, ask the user if questions arise.

## Notes

- This spec has **no optional tasks** (no sub-task is marked `*`).
- **Manual asset step (already done by the user; the tasks only verify it).** The user confirmed each
  licence (CC0), converted to `.ogg`, baked every pitch-down, reverb or EQ effect in offline (buses carry
  volume only), named the files `ambience_deep_water.ogg`, `drip_01.ogg`, `hull_groan_01.ogg` and
  `stalker_step_01.ogg` in `game/lost_souls/audio/`, and wrote `CREDITS.md`. Remaining tasks that touch
  them: Task 5.2 imports them, commits the `.import` and `.uid` files and sets `loop=true` on the
  ambience import file; Task 11.2 checks `CREDITS.md`; Task 10 is the by-ear loop check. A missing cue
  file stays a graceful silent no-op (robustness rule).
- Each task references specific requirements for traceability.
- All `audio_manager.gd` leaves (4.1 to 4.6) are sequential because they edit the same file. The
  `day1_level.tscn` leaves (6.1 to 6.3) are sequential for the same reason. `day1_scene.gd` is edited
  only by 7.1, and `test_audio_smoke.gd` only by 8.1 then 8.2.
- Checkpoints and the manual task are not in the dependency graph below, which lists leaf tasks only.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1"] },
    { "id": 1, "tasks": ["2.1"] },
    { "id": 2, "tasks": ["2.2"] },
    { "id": 3, "tasks": ["4.1", "6.1"] },
    { "id": 4, "tasks": ["4.2", "6.2"] },
    { "id": 5, "tasks": ["4.3", "6.3"] },
    { "id": 6, "tasks": ["4.4"] },
    { "id": 7, "tasks": ["4.5"] },
    { "id": 8, "tasks": ["4.6"] },
    { "id": 9, "tasks": ["5.1"] },
    { "id": 10, "tasks": ["5.2"] },
    { "id": 11, "tasks": ["7.1", "8.1"] },
    { "id": 12, "tasks": ["8.2", "8.3", "11.1", "11.2"] }
  ]
}
```
