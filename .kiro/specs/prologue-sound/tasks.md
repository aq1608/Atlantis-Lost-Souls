# Implementation Plan: prologue-sound

## Overview

This plan gives the prologue of *Atlantis: Lost Souls* its own soundscape, rain and one lightning flash, and moves the start of the Day 1 audio from the title click to the corridor reveal. It consumes the `prologue`, `audio-atmosphere`, `stalker-enemy` and `web-export-and-addon-release` specs. `game/addons/`, `player.gd`, `flashlight.gd`, `audio_manager.gd`, `audio_logic.gd` and `default_bus_layout.tres` are never edited.

The order follows the design so every step can be confirmed on its own:

1. Housekeeping: the branch, the baseline test count, and `audio_src/` in `.gitignore`.
2. The offline audio script `tools/audio/process_prologue_audio.py` (helpers and self-test first, then the five recipes, then a run that produces the five `.ogg` files) and the import flags.
3. The pure functions first, each with its tests before any scene uses it: `SinkingMath.lightning` and `rain_strength` (Group B), then `PrologueSound` (Group A).
4. The `PrologueAudio` node and its tests (Group D).
5. Rain and the sky flash in the sinking shot, with tests (Group C).
6. The wiring in `prologue.gd` and `day1_scene.gd`, the three changed existing tests, and the flow tests (Group E).
7. The credits and the file tests (Group F).
8. Export, size budget, docs, publish (the Orchestrator) and the push of `feature/prologue-sound` only.

**There are no optional tasks.** No sub-task is marked with `*`, and every test is a required task.

**Implementation language: GDScript** for the game, **Python 3.12** for the offline script (the design gives concrete code, so no language question is needed).

**What this plan does not prove:** the look of the rain and the flash, the loudness balance by ear, sample-playback looping in a browser, the audio unlock timing, the rain shader cost and the frame rate. They are the user's checks (row G in `docs/web-build.md`) and stay NOT VERIFIED.

Project code rules that apply to every GDScript task:

- Static typing on all variables, parameters and return values; explicitly type locals (a Variant inference is a parse error under warnings-as-errors).
- Keep every function under 40 lines. Use `@onready` for node references and never fetch nodes in `_process`. Use `delta` for every timer.
- Prefix private members with an underscore. Give a script a `class_name` when other scripts use it.
- Read input only through the Input Map. This spec adds no input action.
- No `FileAccess` writes, no `user://` (not even in a comment: `test_web_safety_scan.gd` scans for it), no network call, no analytics, no `Tween` in the new audio code, no bus effect, no bus change.
- Load audio only from `res://`, and call `ResourceLoader.exists()` before `load()`.
- The twelve forbidden names of `test_prologue_forbidden_names.gd` must not appear in any file under `game/lost_souls`.
- gdlint order in `day1_scene.gd`: consts, then static vars, then public vars, then private vars.

Repo gotchas carried from the prior specs:

- Write every `.gd` with **real tab** indentation, **UTF-8 without a BOM**, using the file-writing tool. **Never** use a PowerShell here-string for GDScript. Write `.tscn` and `.import` files UTF-8 without a BOM. Docs and specs in the working tree use CRLF (`core.autocrlf` is true); match the existing file when editing.
- **Lint recipe** (from the repo root, for each edited `.gd`; gdlint limits: at most 20 public methods per class, 1000 lines per file, at most 20 public test methods per test file): `C:/Users/lophiiformes/AppData/Local/Programs/Python/Python312/python.exe -m gdtoolkit.formatter <file>` then `C:/Users/lophiiformes/AppData/Local/Programs/Python/Python312/python.exe -m gdtoolkit.linter <file>`. Fix every error. For a Python file, run `python -m py_compile <file>` instead and keep lines under 100 characters.
- **Run recipe.** Set `GODOT_BIN` to `C:/Users/lophiiformes/AppData/Local/Programs/Godot/Godot_v4.7.2-stable_win64.exe` and run `addons/gdUnit4/runtest.cmd --ignoreHeadlessMode -a res://tests/<file>.gd` from `game/` for one suite, or `-a res://tests` for the whole suite. Redirect the output to a log **in `cmd`** (PowerShell truncates Godot output) and **read the log with the file reader**. Then delete the log and `game/reports/` with a **separate** `Remove-Item -Recurse -Force` command.
- **Import recipe.** After adding or changing a script, scene or audio file, run `& $env:GODOT_BIN --headless --path game --import` **twice** so `.uid` and `.import` files are generated. Commit the `.uid` and `.import` files. Do not hand-write `.uid` files. Never run Godot concurrently (no editor and no second headless instance while a task runs), which is why the dependency graph has one task per wave.
- **Never call `get_tree().reload_current_scene()` in a test.** Simulate a restart by freeing and re-instantiating the scene, as `test_audio_smoke.gd` does.
- Reset `GameState` and `AudioManager` in `before_test` and `after_test` (the base class `stalker_smoke_base.gd` does). Prologue and card tests also call `reset_prologue_seen` and `reset_controls_seen` through the `GDScript` resource, and release every action a test pressed.
- Python: use `C:\Users\lophiiformes\AppData\Local\Programs\Python\Python312\python.exe` (numpy 2.1.1, scipy 1.14.1, soundfile 0.13.1). `audio_src/` exists locally and is never committed. Never `git add -A` or `git add .`; stage named paths.
- Git: work on `feature/prologue-sound`. Push only `refs/heads/feature/prologue-sound:refs/heads/feature/prologue-sound`. Never push `main`, never force, no `+` refspec, no pull request.
- **Baseline.** `docs/progress.md` records 546 tests after the prologue fixes. Task 1.1 measures the real total B. Running totals: 4.2 gives B + 10, 5.2 gives B + 23, 7.2 gives B + 35, 8.3 gives B + 43, 9.4 gives B + 56, 11.2 gives B + 68 (the three changed tests keep their count).

## Tasks

- [x] 1. Housekeeping (Req 1.14, 11.8, 14)
  - [x] 1.1 Confirm the branch, fetch, and record the baseline test count
    - Run `git fetch origin`, `git branch --show-current` (expect `feature/prologue-sound`) and `git merge-base --is-ancestor 1fe9f14 HEAD`; both must succeed or stop and report.
    - Run `git status --porcelain`; the only entry may be the untracked `audio_src/`. Anything else: stop and report.
    - Run the whole suite once with the run recipe. Record the total B, 0 failures, 0 orphans. Delete the log and `game/reports/`.
    - Run `git diff origin/main --name-only -- game`; it must be empty.
    - Lint: none. Run: the whole suite. Commit: none (nothing changes).
    - _Requirements: 11.8, 14.1_
  - [x] 1.2 Add `audio_src/` to `.gitignore`
    - Append the lines `# Third-party source audio for the prologue (never committed; see tools/audio/)` and `audio_src/` to `.gitignore`. Match the CRLF endings of the file.
    - Run `git check-ignore -v audio_src/prologue/drone53.wav`; it must print the new rule. Run `git status --porcelain`; `audio_src/` must no longer appear.
    - Lint: none. Run: the two git commands.
    - Commit: `chore(prologue-sound): ignore audio_src`. Stage `.gitignore` only.
    - _Requirements: 1.1, 1.14_

- [x] 2. Offline audio processing script (Req 1)
  - [x] 2.1 Create `tools/audio/requirements.txt` and the pure helpers with `--selftest`
    - Create `tools/audio/requirements.txt` with `numpy==2.1.1`, `scipy==1.14.1`, `soundfile==0.13.1` (pinned, no "latest").
    - Create `tools/audio/process_prologue_audio.py` with a module docstring that says: the four sources live in `audio_src/prologue/` and are never committed; outputs go to `game/lost_souls/audio/`; no secret; usage. Add `argparse` with `--src` (default `audio_src/prologue`), `--out` (default `game/lost_souls/audio`), `--check` and `--selftest`.
    - Write the pure numpy helpers from the design: `to_mono`, `resample_to`, `crossfade_loop(x, sr, loop_s, xfade_s)` (take `loop_s + xfade_s`, equal-power fade the last `xfade_s` into the first `xfade_s`, return exactly `loop_s`), `fade_in`, `fade_out`, `rms_db`, `peak_db`, `gain_to_rms`, `gain_to_peak`, `find_peak_time`, `short_term_rms_db(x, sr, window_s)`, `steady_window(x, sr, length_s, tolerance_db)`, `lowpass(x, sr, hz)` (4th-order Butterworth, `sosfiltfilt`) and `seam_jump(x)` (absolute difference between the last and the first sample).
    - `--selftest` checks, on synthetic signals, that: `crossfade_loop` returns exactly the requested length and `seam_jump` of a looped sine is below 0.02; `gain_to_rms` and `gain_to_peak` hit their target within 0.01 dB; `fade_out` ends at 0.0; `find_peak_time` finds an inserted spike within 1 ms; `lowpass` lowers a 4 kHz tone by more than 20 dB and keeps a 100 Hz tone within 1 dB; `to_mono` of a stereo array has one channel. Exit 0 when all pass, 1 otherwise with one line per failure.
    - Lint: `python -m py_compile tools/audio/process_prologue_audio.py`. Run: `python tools/audio/process_prologue_audio.py --selftest` (expect exit 0).
    - Commit: `feat(prologue-sound): audio processing helpers and self-test`. Stage the two new files.
    - _Requirements: 1.1, 1.12, 1.13_
  - [x] 2.2 Add the five recipes, the loudness reference, the report and `--check`
    - Edit the same file. Add `measure_reference(out_dir)`: read `ambience_deep_water.ogg` and `hull_groan_01.ogg`, return the RMS (dBFS) of the mono downmix of the first and the peak (dBFS) of the second. Print both values.
    - Add one function per output, following the recipe table of the design exactly: `make_waves`, `make_rain`, `make_thunder`, `make_horn`, `make_underwater`. `make_rain` fails with exit 2 and a message if the short-term RMS of the chosen tail varies by more than 3 dB. `make_thunder` finds the crack with `find_peak_time`, starts the output 1.0 s before it (left-padding with zeros when the crack is earlier than 1.0 s), keeps 6.0 s and prints the measured crack time. `make_horn` takes the 4.5 s from the first sample above -40 dBFS, resamples 48 kHz to 44.1 kHz first. `make_underwater` low-passes at 400 Hz and applies a peak limit at -1 dBFS only if needed, printing when it did.
    - Write each output as mono, 44100 Hz, `soundfile.write(path, data, 44100, format="OGG", subtype="VORBIS")` to a temporary name, then replace the target. Exit 2 with the missing path when a source file is absent.
    - Print one report line per output: name, duration (s), RMS (dBFS), peak (dBFS), bytes, seam jump, and the two reference values.
    - `--check` re-reads the five written files and exits 1 with one line per failed check when: a file is not mono; a duration is outside its tolerance (waves and underwater 10.0 plus or minus 0.25, rain 3.0 plus or minus 0.25, thunder 6.0 plus or minus 0.1, horn 4.5 plus or minus 0.1); a loop RMS differs from the reference by more than 1.5 dB; a one-shot peak differs from the reference by more than 1.0 dB; a loop seam jump is above 0.02.
    - Keep each function under 40 lines.
    - Lint: `python -m py_compile`. Run: `--selftest` again (exit 0).
    - Commit: `feat(prologue-sound): the five sound recipes, report and check`.
    - _Requirements: 1.2, 1.3, 1.4, 1.5, 1.6, 1.7, 1.8, 1.9, 1.10, 1.11_
  - [x] 2.3 Run the script on the local sources, check the output and commit the five files
    - Run `python tools/audio/process_prologue_audio.py` from the repo root. Expect exit 0 and five new files in `game/lost_souls/audio/`: `prologue_waves.ogg`, `prologue_rain.ogg`, `prologue_thunder.ogg`, `prologue_horn.ogg`, `prologue_underwater.ogg`. Copy the full report text for the docs.
    - Run `python tools/audio/process_prologue_audio.py --check`; expect exit 0. If a loudness or duration check fails, fix the recipe in the script (not the tolerance), re-run, and commit the script change in this same task.
    - Read each file back with `soundfile` and print channels (1), sample rate (44100) and frames; read `prologue_thunder.ogg` and confirm the loudest sample lies within 20 ms of 1.0 s.
    - Run `git status --porcelain`; confirm no file under `audio_src/` is listed. Run `git diff --name-only -- game/lost_souls/audio` and confirm no existing Day 1 `.ogg` changed.
    - Record the report, the file sizes and their sum for the docs task 13.2.
    - Lint: none. Run: the script and `--check`.
    - Commit: `feat(prologue-sound): the five processed prologue sounds`. Stage the five `.ogg` files and the script if changed.
    - _Requirements: 1.2, 1.3, 1.9, 1.10, 1.11, 6.8_

- [x] 3. Import and loop flags (Req 2)
  - [x] 3.1 Import the five files and set the loop flags
    - Run the import recipe twice. Confirm a `.ogg.import` file now exists next to each new `.ogg`, and that `git status` shows no existing `.import` changed.
    - Edit only `prologue_waves.ogg.import`, `prologue_rain.ogg.import` and `prologue_underwater.ogg.import`: in `[params]` set `loop=true`, keeping every other line. `prologue_thunder.ogg.import` and `prologue_horn.ogg.import` keep `loop=false`. UTF-8 without BOM.
    - Run the import recipe again and confirm the three `loop=true` lines survived and the other two still say `loop=false`.
    - Confirm `.gitignore` does not ignore `*.import` (the existing `.import` files are tracked); if it would, stop and report.
    - Lint: none. Run: the import twice, then a third time.
    - Commit: `feat(prologue-sound): import the prologue sounds with loop flags`. Stage the five `.ogg.import` files.
    - _Requirements: 2.1, 2.2_

- [x] 4. Lightning and rain, pure functions (Req 8.4, 9)
  - [x] 4.1 Add `lightning`, `rain_strength` and their constants to `SinkingMath`
    - Edit `game/lost_souls/level/sinking_math.gd`. Add the constants `LIGHTNING_S` (equal to `FAST_ROLL_START_S`), `LIGHTNING_MAIN_S` 0.1, `LIGHTNING_DECAY_S` 0.1, `LIGHTNING_GAP_S` 0.1, `LIGHTNING_SECOND_S` 0.1, `LIGHTNING_SECOND_PEAK` 0.4, `LIGHTNING_TOTAL_S` 0.4 and `RAIN_FADE_IN_S` 0.5, and the two static functions exactly as in the design.
    - Place them next to `deck_light`. `lightning` must not mention `deck`, and `deck_light` must not mention `lightning` (Group B checks the source text). Do not change any existing constant, key or function.
    - Lint: formatter then linter on the file. Run: `test_sinking_math.gd` (the existing suite stays green).
    - Commit: `feat(prologue-sound): SinkingMath.lightning and rain_strength`.
    - _Requirements: 8.4, 9.1, 9.2, 9.3, 9.4, 9.5, 9.6, 9.9_
  - [x] 4.2 Write Group B: `game/tests/test_sinking_lightning.gd`
    - Create the suite extending `GdUnitTestSuite`, constants `FUZZER_SEED := 42` and `FUZZER_ITERATIONS := 500`, mirroring `test_sinking_math.gd`. Ten tests: `test_lightning_is_bounded_and_zero_outside_its_window` (Property 8), `test_at_most_two_flashes_in_any_one_second` (Property 9, window start from a fuzzer in [0, 28], 1/240 s sampling), `test_rain_strength_shape` (Property 10), `test_one_main_peak_at_the_fast_roll`, `test_one_smaller_second_flicker`, `test_total_duration_is_at_most_half_a_second`, `test_exactly_two_rising_edges_in_the_whole_run`, `test_flash_starts_with_the_fast_roll`, `test_lightning_and_deck_light_do_not_read_each_other` (read `res://lost_souls/level/sinking_math.gd`, cut each function body at the next `static func`), `test_lightning_and_rain_are_pure_and_repeatable`.
    - Tag each property `# Feature: prologue-sound, Property N: <text>`. Count a rising edge as a sample at or below 0.05 followed by one above 0.05. Assert relations, never the formula.
    - Lint: formatter then linter. Run: this suite (10 tests, 0 failures, 0 orphans) and `test_sinking_math.gd`.
    - Commit: `test(prologue-sound): lightning and rain properties (Group B)`.
    - _Requirements: 8.4, 9.1, 9.2, 9.3, 9.4, 9.5, 9.6, 9.9, 11.2, 11.3_

- [x] 5. The pure sound timeline (Req 3)
  - [x] 5.1 Create `game/lost_souls/audio/prologue_sound.gd`
    - Create the script exactly as the design interface: `class_name PrologueSound`, `extends RefCounted`, the six cue names, `LOOP_CUES`, `ONE_SHOT_CUES`, every constant, and the five static functions `levels`, `one_shot_start`, `one_shot_due`, `end_time`, `to_db`.
    - `levels(t)` clamps `t` to 0.0 .. `PrologueInfo.TOTAL_S`, then follows the level table of the design. Use `clampf` for the fades. `one_shot_due(cue, p, t)` is `p < start and start <= t`. `to_db(level)` is `maxf(linear_to_db(clampf(level, 0.0, 1.0)), SILENT_DB)` with `SILENT_DB` when the level is 0.0 or below.
    - Every cue time and level number is written here and nowhere else. No `Tween`, no scene, no autoload.
    - Run the import recipe twice for the `.uid`.
    - Lint: formatter then linter. Run: `test_sinking_math.gd` and `test_prologue_info.gd`.
    - Commit: `feat(prologue-sound): PrologueSound timeline`. Stage the script and its `.uid`.
    - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 3.8, 3.9, 3.10, 3.11, 3.12_
  - [x] 5.2 Write Group A: `game/tests/test_prologue_sound.gd`
    - Create the suite with `FUZZER_SEED := 42` and `FUZZER_ITERATIONS := 500`. Thirteen tests as in the design table: Properties 1 to 7 (one test each, tagged `# Feature: prologue-sound, Property N: <text>`) and `test_horn_starts_at_0_3_and_ends_before_the_fast_roll`, `test_thunder_starts_so_the_crack_lands_on_the_flash`, `test_groan_start_equals_groan_s`, `test_drone_is_lower_under_the_text`, `test_timeline_constants_follow_the_prologue_timeline`, `test_unknown_cue_has_no_start_and_is_never_due`.
    - Property 5: build a strictly increasing sequence from fuzzer deltas starting at -1.0 and ending past `PrologueInfo.SINKING_S`; count the due pairs per cue; expect 1.
    - Assert relations and the constants' relations to `SinkingMath` and `PrologueInfo`, never recomputed formulas.
    - Lint: formatter then linter. Run: this suite (13 tests).
    - Commit: `test(prologue-sound): the sound timeline (Group A)`.
    - _Requirements: 3.1 to 3.12, 4.3, 11.2, 11.3_

- [x] 6. Checkpoint - pure suites green
  - Run the whole suite. Expect B + 23 tests, 0 failures, 0 orphans. Delete the log and `game/reports/`.
  - Run `git diff origin/main --name-only -- game/addons game/lost_souls/audio/audio_manager.gd game/lost_souls/audio/audio_logic.gd game/default_bus_layout.tres`; it must be empty.
  - Ensure all tests pass, ask the user if questions arise.

- [ ] 7. The PrologueAudio node (Req 2.3 to 2.5, 4, 5, 7)
  - [-] 7.1 Create `game/lost_souls/audio/prologue_audio.gd`
    - Create the script as in the design: `class_name PrologueAudio`, `extends Node`, `CUE_TABLE`, and `begin`, `update`, `stop_all`, `is_active`, `play_count`, `is_playing`, `playing_count`, `player_of`, `set_cue_path`.
    - `begin()` is idempotent while active. It creates the six `AudioStreamPlayer` children once (names `Waves`, `Rain`, `Horn`, `Thunder`, `Groan`, `Drone`), loads each stream only after `ResourceLoader.exists(path)` (the groan through `AudioManager.resolve_stream(&"hull_groan")`), sets the bus, sets `volume_db` to `PrologueSound.SILENT_DB`, sets `loop` on the stream when it has the property (backup to the import flag), starts the three loops, clears the counts and sets `_previous_t = -1.0`. A missing file leaves the stream null, plays nothing and warns once.
    - `update(t)` returns at once when not active. It plays each due one-shot once (counting it), sets every volume to `base_db + PrologueSound.to_db(level)` (`base_db` is `AudioManager.GROAN_VOLUME_DB` for the groan only), stops each player whose `PrologueSound.end_time` is at or before `t`, then stores `t`.
    - `stop_all()` stops every valid player, clears the active flag and keeps the counts; calling it twice leaves the same state.
    - No `Tween`, `Timer` or `create_timer`; no `AudioServer` write of any kind.
    - Run the import recipe twice for the `.uid`.
    - Lint: formatter then linter. Run: `test_audio_smoke.gd` and `test_audio_hull_groan.gd` (unchanged and green).
    - Commit: `feat(prologue-sound): PrologueAudio node`. Stage the script and its `.uid`.
    - _Requirements: 2.3, 2.4, 2.5, 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 4.8, 4.9, 4.10, 5.3, 5.5, 7.1_
  - [~] 7.2 Write Group D: `game/tests/test_prologue_audio.gd`
    - Create the suite extending `GdUnitTestSuite`; `before_test` and `after_test` call `AudioManager.reset()`. Instantiate `PrologueAudio.new()` with `auto_free` and `add_child` it. Twelve tests as in the design table. Step the clock by 0.05 s where the table says so.
    - `test_buses_and_effects_are_unchanged` records `AudioServer.bus_count`, each bus volume, mute state and effect count before `begin()` and compares after `update(30.0)` and `stop_all()`; it also checks every player's bus is `Ambience` or `SFX`.
    - `test_sources_use_no_tween_timer_or_bus_write` reads `prologue_audio.gd` and `prologue_sound.gd` with `FileAccess` read-only and asserts none of the forbidden calls appears (the forbidden words are written in the test file, which is outside `game/lost_souls`).
    - `test_missing_file_is_silent_and_warns_once` uses `set_cue_path` with `res://lost_souls/audio/__missing__.ogg` and checks no player plays for the cue.
    - Lint: formatter then linter. Run: this suite (12 tests, 0 failures, 0 orphans).
    - Commit: `test(prologue-sound): PrologueAudio (Group D)`.
    - _Requirements: 2.3, 2.4, 2.5, 4.1 to 4.9, 5.3, 5.5, 7.1, 11.2_

- [ ] 8. Rain and the sky flash in the shot (Req 8, 9)
  - [-] 8.1 Create `game/lost_souls/level/rain_layer.gd`
    - Create `class_name RainLayer`, `extends CanvasLayer`, with the inline `RAIN_SHADER_CODE` string from the design (canvas_item, uniforms `strength`, `elapsed`, `grid`, `slant`, `rain_color`; no `TIME`), a `ColorRect` named `Rain` with `PRESET_FULL_RECT` anchors and `mouse_filter` ignore, built in `_ready()`. Add `set_strength(strength)` (sets the uniform and `visible = strength > 0.0`), `set_elapsed(t)` and `strength()`. `layer` is 1.
    - The rect draws flat colour with one alpha and hard edges, so the PS1 post pass dithers it. Initial state: strength 0.0, hidden.
    - Run the import recipe twice for the `.uid`.
    - Lint: formatter then linter. Run: `test_sinking_shot.gd` (green: the layer is not yet added to the shot).
    - Commit: `feat(prologue-sound): RainLayer`. Stage the script and its `.uid`.
    - _Requirements: 8.1, 8.3, 8.6_
  - [~] 8.2 Wire rain, the sky flash and the `Environment` copy into `SinkingShot`
    - Edit `game/lost_souls/level/sinking_shot.gd`. Add `const SKY_FLASH_COLOR: Color = Color(0.28, 0.34, 0.46)`, the fields `_rain: RainLayer`, `_environment: Environment` and `_sky_base: Color`, and in `_ready()` call `_copy_environment()` (duplicate the `WorldEnvironment`'s resource, assign the copy, keep `_sky_base` from its background colour) and `_build_rain()` (add one `RainLayer` child) before `set_time(0.0)`.
    - Add `_apply_weather(t)` called from `set_time(t)`: `_rain.set_elapsed(t)`, `_rain.set_strength(SinkingMath.rain_strength(t))`, and `_environment.background_color = _sky_base.lerp(SKY_FLASH_COLOR, SinkingMath.lightning(t))`. Add accessors `rain_layer()`, `sky_color()` and `window_color(deck: int)`.
    - Do not touch the deck-light code, `triangle_counts()`, `triangle_total()` or any mesh builder. Keep every function under 40 lines (put the new calls in the helper, not in `set_time`).
    - Lint: formatter then linter. Run: `test_sinking_shot.gd` and `test_sinking_camera_timing.gd` (green; triangle total still 800 or less; if either suite counts the shot's children, fix the test to ignore the `RainLayer` and record it in the design table).
    - Commit: `feat(prologue-sound): rain and sky flash in the sinking shot`.
    - _Requirements: 8.1, 8.2, 8.5, 8.6, 8.7, 9.7, 9.9, 9.10_
  - [~] 8.3 Write Group C: `game/tests/test_sinking_shot_weather.gd`
    - Create the suite; instantiate `res://lost_souls/level/sinking_shot.tscn` inside a `SubViewport` with `auto_free`, as `test_sinking_shot.gd` does. Eight tests as in the design table.
    - `test_rain_layer_is_a_canvas_layer_with_a_shader_rect` reads `RainLayer.RAIN_SHADER_CODE` and asserts it has `uniform float strength` and `uniform float elapsed` and no `TIME`.
    - `test_window_colours_ignore_the_flash` compares `window_color(d)` at 5.05 with the colour the deck formula gives (`WINDOW_OUT_COLOR.lerp(WINDOW_LIT_COLOR, SinkingMath.deck_light(d, 5.05))`).
    - `test_environment_is_a_copy_per_shot` flashes one shot, frees it, makes a second and asserts its `sky_color()` equals the unflashed colour.
    - Lint: formatter then linter. Run: this suite (8 tests, 0 failures, 0 orphans) and `test_sinking_shot.gd`.
    - Commit: `test(prologue-sound): rain and sky flash in the shot (Group C)`.
    - _Requirements: 8.1, 8.2, 8.5, 8.6, 8.7, 9.7, 9.9, 9.10, 11.6_

- [ ] 9. Wire the prologue and the Day 1 scene (Req 5, 6, 7, 9)
  - [~] 9.1 Edit `prologue.gd` and update the groan test
    - Edit `game/lost_souls/ui/prologue.gd` as the design lists: create the `PrologueAudio` child in `_ready()`; add `audio()`; `open()` calls `_audio.stop_all()`; `begin()` calls `_audio.begin()` before entering SINKING and before `began.emit()`; `advance()` calls `_audio.update(_elapsed)` where `_play_groan_once()` was; `_finish()` calls `_audio.stop_all()` right after `_open = false`; `_apply_fog()` uses `FOG_COLOR.lerp(FLASH_FOG_COLOR, SinkingMath.lightning(_elapsed))` with the new `FLASH_FOG_COLOR` const (0.16, 0.20, 0.28). Remove `_groan_played`, `_play_groan_once()` and the `AudioManager.play_hull_groan()` call. Update the file's top comment (the audio no longer starts from `began`).
    - Edit `game/tests/test_prologue_flow_view.gd`: `test_hull_groan_requested_once_during_the_roll` reads `_prologue_of(scene).audio().play_count(&"groan")` instead of `AudioManager.play_count(GROAN_SLOT)`; the three expected counts (0, 1, 1) stay. Remove the `GROAN_SLOT` const from `prologue_flow_base.gd` only if no test uses it any more (`Select-String`).
    - Lint: formatter then linter on every edited file. Run: `test_prologue_flow.gd`, `test_prologue_flow_view.gd`, `test_prologue_gating.gd`, `test_prologue_gating_view.gd`, `test_prologue_properties.gd`, `test_prologue_info.gd` (all green at this point because the Day 1 start is not changed yet).
    - Commit: `feat(prologue-sound): the prologue owns its sounds and the flash fog`.
    - _Requirements: 4.1, 4.2, 5.1, 5.2, 5.4, 7.1, 7.2, 9.8, 9.11_
  - [~] 9.2 Edit `day1_scene.gd` and update the two title-click tests
    - Edit `game/lost_souls/level/day1_scene.gd`: delete `_prologue.began.connect(_ensure_audio_started)` in `_bind_prologue()`; in `_show_corridor()` add `_ensure_audio_started()` after `settings.apply_to(_viewport)`; delete the `_ensure_audio_started()` line (and its comment) in `_on_prologue_finished()`; update the comments of `_ensure_audio_started()` and `_bind_audio()` to say the audio starts at the corridor reveal. Change nothing else, and keep the gdlint member order.
    - Edit `game/tests/test_prologue_gating_view.gd`: rename `test_title_click_starts_audio` to `test_title_click_starts_the_prologue_sounds_not_day1_audio`; it asserts `AudioManager.is_running()` is false and `_prologue_of(scene).audio().is_playing(&"waves")` is true. Update the `# Audio unlock` heading comment. `test_esc_skip_at_the_title_starts_audio` stays as it is.
    - Edit `game/tests/test_prologue_flow.gd`: in `test_title_click_begins_and_does_not_skip` change line 61 `assert_bool(AudioManager.is_running()).is_true()` to `.is_false()`, and add a short comment why. Do not loosen any other assertion.
    - Lint: formatter then linter on every edited file. Run: the same six prologue suites, plus `test_day1_smoke.gd`, `test_audio_smoke.gd`, `test_stalker_smoke.gd` and `test_stalker_door_smoke.gd`.
    - Commit: `feat(prologue-sound): Day 1 audio starts at the corridor reveal`.
    - _Requirements: 6.1, 6.2, 6.3, 6.4, 6.5, 6.6, 6.7, 11.4_
  - [~] 9.3 Run the whole suite and fix every other test that assumed the old start order
    - Run the whole suite and read the log in full. Expect B + 43 tests. For each failure not already in the "Existing tests that change" table of the design: read the test, confirm the cause is the new start order (Day 1 audio now starts at the corridor reveal, the groan now comes from `PrologueAudio`), fix the test by moving the assertion to the reveal or by reading the new source, never by loosening it, and add a row to the table in `design.md` with the file, test and reason.
    - If a failure has any other cause, stop and report it instead of changing the test.
    - Run `git diff origin/main --name-only -- game/lost_souls game/tests`; confirm only the files named in the design appear.
    - Lint: formatter then linter on every edited test file. Run: the whole suite until green.
    - Commit: `test(prologue-sound): update tests that assumed the title-click audio start` (only if a file changed; otherwise commit nothing).
    - _Requirements: 6.8, 11.4, 11.8_
  - [~] 9.4 Write Group E: `game/tests/test_prologue_sound_flow.gd`
    - Create the suite extending `res://tests/prologue_flow_base.gd`. Thirteen tests as in the design table, using `_spawn_manual`, `_begin`, `_begin_and_run_to`, `_advance`, `_send`, `_cancel_event` and `_click` from the base.
    - `test_day1_audio_stays_idle_through_title_shot_and_text` advances in `STEP_S` steps from the click to 27.75 s and asserts `AudioManager.is_running()` is false at every step.
    - `test_prologue_stops_its_sounds_before_it_emits_finished` builds a standalone `Prologue` from `res://lost_souls/ui/prologue.tscn` (`auto_free`), calls `bind(PS1Settings.new())`, `open()`, `begin()`, `advance(6.0)`, connects a handler to `finished` that records `audio().playing_count()`, then calls `skip()`; the record is 0. Add the scene to the tree first so `_ready` runs.
    - `test_seen_prologue_session_starts_day1_in_bind_audio` spawns a scene after setting the seen flag and asserts the manager is running and `PrologueAudio.is_active()` is false.
    - `test_began_is_not_connected_to_ensure_audio_started` reads `began.get_connections()` and asserts none has a callable method named `_ensure_audio_started`.
    - Lint: formatter then linter. Run: this suite (13 tests, 0 failures, 0 orphans) and the six prologue suites.
    - Commit: `test(prologue-sound): the sound flow in the prologue (Group E)`.
    - _Requirements: 5.1, 5.2, 5.4, 6.1 to 6.7, 7.1, 7.2, 8.5, 11.4_

- [~] 10. Checkpoint - wiring green
  - Run the whole suite. Expect B + 56 tests, 0 failures, 0 orphans. Delete the log and `game/reports/`.
  - Run the `Select-String` scan of `game/lost_souls` for the twelve forbidden names (`test_prologue_forbidden_names.gd` also runs in the suite); expect none.
  - Run `git diff origin/main --name-only -- game/addons game/lost_souls/audio/audio_manager.gd game/lost_souls/audio/audio_logic.gd game/default_bus_layout.tres`; expect empty.
  - Ensure all tests pass, ask the user if questions arise.

- [ ] 11. Credits and the file tests (Req 10, 2.1, 2.2, 11)
  - [~] 11.1 Update `CREDITS.md` and the README
    - Edit `game/lost_souls/audio/CREDITS.md`. Replace the sentence "All sources are CC0 (public domain), so attribution is not required, but it is given here for disclosure." with: every source is CC0 except the thunder source, which is CC-BY 3.0 and needs the attribution below; the other credits are given for disclosure. Add four table rows under the existing columns (File, Author, Source URL, Licence, Modifications):
      - `prologue_waves.ogg`: RandomMind; https://opengameart.org/content/sea-and-river-wave-sounds (VistulaShort.mp3); CC0; a 12 s steady window, mono, 1.0 s equal-power crossfade into a 10.0 s seamless loop, normalised to the RMS of the Day 1 bed.
      - `prologue_rain.ogg, prologue_thunder.ogg`: InspectorJ; https://opengameart.org/content/thunder-very-close-rain-01 (thunder_very_close_rain_01.wav); CC-BY 3.0; Modifications cell starts with exactly `"Thunder, Very Close, Rain, 01" by InspectorJ (www.jshaven.com), CC-BY 3.0, https://creativecommons.org/licenses/by/3.0/, edited (trimmed, looped, mono)` followed by a full stop and the details: rain is the rain-only tail looped 3.0 s with a 0.5 s crossfade; thunder is 6.0 s with the crack 1.0 s in and a 1.0 s fade-out.
      - `prologue_underwater.ogg`: bretbernhoft; https://opengameart.org/content/droning-sound-effects (drone53.wav); CC0; mono, 400 Hz low-pass baked in, 10.0 s seamless loop.
      - `prologue_horn.ogg`: Kinoton; https://freesound.org/people/Kinoton/sounds/352374/ ("Cruise Ship Horn, 3x", Freesound HQ preview 352374_kinoton_cruise_ship_horn_3x_hq.mp3); CC0; first blast only, 4.5 s, 0.5 s fade-out, mono, resampled to 44.1 kHz.
    - Change the last line to say processing was done with Python (numpy, scipy, soundfile) by `tools/audio/process_prologue_audio.py`, and that the source files are not in the repository.
    - Edit the README credits line (about line 69): name RandomMind, InspectorJ (with the exact text from the row above, as a CC-BY 3.0 notice), bretbernhoft and Kinoton next to the existing authors, and say the audio is CC0 except the thunder file.
    - The project has no in-game credits list; add none. Match the CRLF endings of both files and check `git diff` shows only the intended lines.
    - Lint: none (markdown). Run: `test_credits_coverage.gd` (the five new names must now be found).
    - Commit: `docs(prologue-sound): credits for the five prologue sounds`.
    - _Requirements: 10.1, 10.2, 10.3, 10.4, 10.5, 10.6_
  - [~] 11.2 Write Group F and the three credits tests
    - Create `game/tests/test_prologue_files.gd` with the nine tests of the design table. Put the Vorbis header parser in the suite as `static func vorbis_channels(bytes: PackedByteArray) -> int`: find the bytes `0x01 "vorbis"`, then the channel count is the byte 11 after the marker start (version 4 bytes, then channels); return 0 when the marker is missing. Read each file with `FileAccess.open("res://...", FileAccess.READ)` (read-only), and each `.import` with `ConfigFile`.
    - Edit `game/tests/test_credits_coverage.gd`: add `test_prologue_files_are_listed_and_credited`, `test_thunder_row_has_the_exact_attribution_text` (the exact string is a constant in the test) and `test_readme_credits_the_prologue_authors`. Leave the existing tests unchanged.
    - Lint: formatter then linter on both files. Run: `test_prologue_files.gd` (9), `test_credits_coverage.gd` (existing plus 3), 0 failures, 0 orphans.
    - Commit: `test(prologue-sound): the sound files and credits (Group F)`.
    - _Requirements: 1.3, 2.1, 2.2, 10.1, 10.2, 10.5, 10.7, 11.2_

- [~] 12. Checkpoint - whole suite and scope
  - Run the whole suite. Expect B + 68 tests, 0 failures, 0 orphans. Record the total. Delete the log and `game/reports/`.
  - Run `git diff origin/main --name-only` and confirm every path is in this list: `.gitignore`, `tools/audio/*`, `game/lost_souls/audio/` (`prologue_*` files and their `.import` and `.uid`, `CREDITS.md`), `game/lost_souls/level/` (`sinking_math.gd`, `sinking_shot.gd`, `rain_layer.gd`, `day1_scene.gd` and `.uid` files), `game/lost_souls/ui/prologue.gd`, `game/tests/`, `README.md`, `.kiro/specs/prologue-sound/`. Anything else: stop and report.
  - Run `git diff origin/main --stat -- game/addons game/lost_souls/audio/audio_manager.gd game/lost_souls/audio/audio_logic.gd game/default_bus_layout.tres .kiro/steering`; expect empty.
  - Ensure all tests pass, ask the user if questions arise.

- [ ] 13. Export, size budget, docs, publish and push (Req 12, 13)
  - [~] 13.1 Export, scan the pack and check the budgets
    - Run `tools/export_web.ps1` with `GODOT_PATH` set to the console Godot 4.7.2 (see `docs/web-build.md`). Expect exit 0, no forbidden fragment in the pack scan and every size budget holding (total 50 MB, `index.pck` 8 MB, zip 15 MB provisional).
    - Search `build/web/index.pck` for the five names `prologue_waves`, `prologue_rain`, `prologue_thunder`, `prologue_horn` and `prologue_underwater` and for `prologue_audio`, `prologue_sound` and `rain_layer`. If any is absent, stop and report.
    - Record the sizes of `index.pck`, `build/web/` and the zip, and the growth against the previous publication (pck 603,956 B, total 40,453,333 B, zip 10,628,921 B) in bytes and percent. Record the sizes of the five `.ogg` files and their sum.
    - Run `git status --porcelain`; the export must leave no tracked change (`build/` is ignored). Add no file to the export presets.
    - Lint: none. Run: the export script. Commit: none unless an `.import` or `.uid` changed (then `chore(prologue-sound): refresh import state`).
    - _Requirements: 12.1, 12.2, 12.3_
  - [~] 13.2 Update the docs
    - `docs/progress.md`: add a session entry "Spec: prologue-sound (BUILT; real-browser check NOT VERIFIED)" with: the goal; the decisions (processing script committed, sources ignored; `PrologueAudio` and `PrologueSound`; the groan moved; Day 1 audio starts at the corridor reveal; rain as a 2D layer in the shot; the flash on sky and fog only; `Environment` copied per shot; thunder positioned by the script); the loudness method and the full report from task 2.3 (Day 1 reference RMS and peak, each file's duration, RMS, peak, seam jump, bytes); the changed tests (list the three, and any added by task 9.3); the new tests (68 in seven suites plus the Python `--selftest`); the whole-suite total from task 12; the pack scan result; the sizes and growth from task 13.1.
    - In the same entry list under "Not verified" (do not treat as passed): sample-playback looping in the browser, the audio unlock now that `AudioManager.start()` runs later (Chrome: the corridor bed is audible after the prologue; after an Esc skip), file size in a real download, photosensitivity (no formal analysis; the existing deck flicker at 16 steps per second is pre-existing and flagged for the user), the rain shader cost and the frame rate, the loudness balance by ear, and the 3.0 s rain loop repetition. Firefox deferred by the user.
    - `docs/web-build.md`: add a republish row "Republished `gh-pages` (republish after the prologue sound (spec prologue-sound))" with the sizes and growth from task 13.1 and the line "Prologue sound, rain and lightning, and the later Day 1 audio start are NOT VERIFIED in Chrome or Firefox (Firefox deferred by the user)". Add browser checklist row G after row F: prologue sound and rain/lightning in Chrome: rain visible until the dive, one lightning flash with a thunder crack at 5 s, horn at the start, waves and rain loops without a gap, drone under the text, silence of the prologue sounds after a skip, and the corridor bed audible when the corridor appears; Chrome NOT VERIFIED, Firefox NOT VERIFIED (deferred by the user). State no browser result.
    - `docs/kiro-usage.md`: add one bullet: Kiro built the prologue-sound spec (the processing script, `PrologueSound`, `PrologueAudio`, `RainLayer`, the lightning envelope, the wiring and the tests); the four source sounds were chosen by the user and credited in `CREDITS.md` (one CC-BY 3.0 source: InspectorJ); Claude wrote no code for this spec unless a `ccr-` branch is recorded.
    - Match the CRLF endings of the three files and check `git diff` shows only the intended lines. Do not edit `README.md` here (done in 11.1).
    - Lint: none (markdown). Run: none.
    - Commit: `docs(prologue-sound): progress, web-build row G and sizes, kiro-usage`.
    - _Requirements: 12.2, 13.1, 13.2, 13.3, 13.4, 13.5_
  - [~] 13.3 Publish from a clean tree (the Orchestrator) and push the feature branch
    - Run `git add -- game/addons game/lost_souls game/tests .kiro tools` and commit anything staged (`chore(prologue-sound): refresh import state`). Run `git status --porcelain`; it must be empty or stop. Run `tools/publish_web.ps1 -DryRun`.
    - The Orchestrator runs `tools/publish_web.ps1` from that clean tree and confirms one new `gh-pages` commit labelled `Publish web build from <short hash>` with no `-dirty` suffix. Do not run the script yourself, do not edit `gh-pages` by hand and do not push `gh-pages` (the Orchestrator decides).
    - Run `git fetch origin`. Check `git merge-base --is-ancestor origin/main feature/prologue-sound`; if it fails, stop and report both tips (do not merge or reset). If `origin/feature/prologue-sound` exists, check `git merge-base --is-ancestor origin/feature/prologue-sound feature/prologue-sound`; if it fails, stop and report. Run `git push origin refs/heads/feature/prologue-sound:refs/heads/feature/prologue-sound` and confirm `git rev-parse --abbrev-ref feature/prologue-sound@{upstream}` prints `origin/feature/prologue-sound`. Push no other branch. Never run `git push` without a refspec, never push `main`, use no `--force`, no `--force-with-lease` and no `+` refspec. Open no pull request.
    - Add the push result (both tips before and after) and the final commit hash to the new `docs/progress.md` entry, commit it (`docs(prologue-sound): push result`) and push `feature/prologue-sound` again with the same explicit refspec.
    - Report to the user: the final commit hash, the whole-suite test count, the sizes and growth, and every NOT VERIFIED item.
    - The publish and the pushes are left to the Orchestrator if the sandbox blocks them.
    - Lint: none. Run: the dry run.
    - _Requirements: 12.4, 12.5, 12.6, 12.7, 13.1_

## Notes

- **No optional tasks.** Every test sub-task is required and none is marked with `*`. The Python `--selftest` and `--check` are required steps of tasks 2.1 to 2.3.
- **One task per wave.** The graph serialises every task because most of them run Godot (import, tests, export) or commit to the same branch, and Godot must never run concurrently.
- **Same-file sequences.** `process_prologue_audio.py` is written by 2.1 and 2.2 (and 2.3 if a recipe needs a fix). `docs/progress.md` is written by 13.2 and again by 13.3. `design.md` gains rows only if 8.2 or 9.3 find an extra test to change.
- **Tests that change (three):** `test_title_click_starts_audio` (renamed), `test_title_click_begins_and_does_not_skip` (one assertion flips), `test_hull_groan_requested_once_during_the_roll` (reads `PrologueAudio`). `test_esc_skip_at_the_title_starts_audio`, `test_esc_at_the_title_skips_to_the_card`, `test_seam_off_gives_the_old_start`, `test_audio_idle_before_the_title_click` and `test_audio_hull_groan.gd` stay as they are.
- **Day 1 audio and the browser unlock.** `AudioManager.start()` now runs at the corridor reveal, not inside the click. The prologue players start inside the title click, so the page is unlocked. Row G of `docs/web-build.md` carries the check; it is NOT VERIFIED until the user reports.
- **Pre-existing risk, not changed:** the deck-light flicker (16 steps per second from 5.0 s to 5.5 s on window quads). It is flagged in the docs for the user.
- **Loudness is checked by the Python report**, recorded in `docs/progress.md`, and by ear. The Level constants in `prologue_sound.gd` are starting values; the user tunes them, and the tests assert only order and bounds.
- **Fiction check.** The twelve forbidden names appear nowhere in `game/lost_souls`, the docs touched here or the credits rows.
- **CC-BY.** The thunder source needs attribution. It is in `CREDITS.md` and `README.md`. No in-game or web-page credit exists; the user may add one.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1"] },
    { "id": 1, "tasks": ["1.2"] },
    { "id": 2, "tasks": ["2.1"] },
    { "id": 3, "tasks": ["2.2"] },
    { "id": 4, "tasks": ["2.3"] },
    { "id": 5, "tasks": ["3.1"] },
    { "id": 6, "tasks": ["4.1"] },
    { "id": 7, "tasks": ["4.2"] },
    { "id": 8, "tasks": ["5.1"] },
    { "id": 9, "tasks": ["5.2"] },
    { "id": 10, "tasks": ["7.1"] },
    { "id": 11, "tasks": ["7.2"] },
    { "id": 12, "tasks": ["8.1"] },
    { "id": 13, "tasks": ["8.2"] },
    { "id": 14, "tasks": ["8.3"] },
    { "id": 15, "tasks": ["9.1"] },
    { "id": 16, "tasks": ["9.2"] },
    { "id": 17, "tasks": ["9.3"] },
    { "id": 18, "tasks": ["9.4"] },
    { "id": 19, "tasks": ["11.1"] },
    { "id": 20, "tasks": ["11.2"] },
    { "id": 21, "tasks": ["13.1"] },
    { "id": 22, "tasks": ["13.2"] },
    { "id": 23, "tasks": ["13.3"] }
  ]
}
```
