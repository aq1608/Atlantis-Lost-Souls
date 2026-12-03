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

**Task 14 (change request): deck shot, lightning strike and upright sinking.** The opening shot becomes a 20 s sequence: a 6 s first-person deck shot (a new scene, `DeckShot`, with its own pure `DeckMath` and a 362 triangle table), a hard cut, a lightning strike on the funnel at 7.5 s and an upright sinking from 8.0 s to 16.0 s with no roll. The sound timeline, a +3.0 dB thunder gain, a 3 dB duck and text line 2 change with it. Tasks 1 to 13 are history and are not edited. Task 14 has 22 sub-tasks, each with its own commit and no `*` marker, ending in the whole suite, a contact-sheet render, the export and pack scan, the publish, the docs and the pushes. See `design.md`, section "Change request (task 14)".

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

- [x] 7. The PrologueAudio node (Req 2.3 to 2.5, 4, 5, 7)
  - [x] 7.1 Create `game/lost_souls/audio/prologue_audio.gd`
    - Create the script as in the design: `class_name PrologueAudio`, `extends Node`, `CUE_TABLE`, and `begin`, `update`, `stop_all`, `is_active`, `play_count`, `is_playing`, `playing_count`, `player_of`, `set_cue_path`.
    - `begin()` is idempotent while active. It creates the six `AudioStreamPlayer` children once (names `Waves`, `Rain`, `Horn`, `Thunder`, `Groan`, `Drone`), loads each stream only after `ResourceLoader.exists(path)` (the groan through `AudioManager.resolve_stream(&"hull_groan")`), sets the bus, sets `volume_db` to `PrologueSound.SILENT_DB`, sets `loop` on the stream when it has the property (backup to the import flag), starts the three loops, clears the counts and sets `_previous_t = -1.0`. A missing file leaves the stream null, plays nothing and warns once.
    - `update(t)` returns at once when not active. It plays each due one-shot once (counting it), sets every volume to `base_db + PrologueSound.to_db(level)` (`base_db` is `AudioManager.GROAN_VOLUME_DB` for the groan only), stops each player whose `PrologueSound.end_time` is at or before `t`, then stores `t`.
    - `stop_all()` stops every valid player, clears the active flag and keeps the counts; calling it twice leaves the same state.
    - No `Tween`, `Timer` or `create_timer`; no `AudioServer` write of any kind.
    - Run the import recipe twice for the `.uid`.
    - Lint: formatter then linter. Run: `test_audio_smoke.gd` and `test_audio_hull_groan.gd` (unchanged and green).
    - Commit: `feat(prologue-sound): PrologueAudio node`. Stage the script and its `.uid`.
    - _Requirements: 2.3, 2.4, 2.5, 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 4.8, 4.9, 4.10, 5.3, 5.5, 7.1_
  - [x] 7.2 Write Group D: `game/tests/test_prologue_audio.gd`
    - Create the suite extending `GdUnitTestSuite`; `before_test` and `after_test` call `AudioManager.reset()`. Instantiate `PrologueAudio.new()` with `auto_free` and `add_child` it. Twelve tests as in the design table. Step the clock by 0.05 s where the table says so.
    - `test_buses_and_effects_are_unchanged` records `AudioServer.bus_count`, each bus volume, mute state and effect count before `begin()` and compares after `update(30.0)` and `stop_all()`; it also checks every player's bus is `Ambience` or `SFX`.
    - `test_sources_use_no_tween_timer_or_bus_write` reads `prologue_audio.gd` and `prologue_sound.gd` with `FileAccess` read-only and asserts none of the forbidden calls appears (the forbidden words are written in the test file, which is outside `game/lost_souls`).
    - `test_missing_file_is_silent_and_warns_once` uses `set_cue_path` with `res://lost_souls/audio/__missing__.ogg` and checks no player plays for the cue.
    - Lint: formatter then linter. Run: this suite (12 tests, 0 failures, 0 orphans).
    - Commit: `test(prologue-sound): PrologueAudio (Group D)`.
    - _Requirements: 2.3, 2.4, 2.5, 4.1 to 4.9, 5.3, 5.5, 7.1, 11.2_

- [x] 8. Rain and the sky flash in the shot (Req 8, 9)
  - [x] 8.1 Create `game/lost_souls/level/rain_layer.gd`
    - Create `class_name RainLayer`, `extends CanvasLayer`, with the inline `RAIN_SHADER_CODE` string from the design (canvas_item, uniforms `strength`, `elapsed`, `grid`, `slant`, `rain_color`; no `TIME`), a `ColorRect` named `Rain` with `PRESET_FULL_RECT` anchors and `mouse_filter` ignore, built in `_ready()`. Add `set_strength(strength)` (sets the uniform and `visible = strength > 0.0`), `set_elapsed(t)` and `strength()`. `layer` is 1.
    - The rect draws flat colour with one alpha and hard edges, so the PS1 post pass dithers it. Initial state: strength 0.0, hidden.
    - Run the import recipe twice for the `.uid`.
    - Lint: formatter then linter. Run: `test_sinking_shot.gd` (green: the layer is not yet added to the shot).
    - Commit: `feat(prologue-sound): RainLayer`. Stage the script and its `.uid`.
    - _Requirements: 8.1, 8.3, 8.6_
  - [x] 8.2 Wire rain, the sky flash and the `Environment` copy into `SinkingShot`
    - Edit `game/lost_souls/level/sinking_shot.gd`. Add `const SKY_FLASH_COLOR: Color = Color(0.28, 0.34, 0.46)`, the fields `_rain: RainLayer`, `_environment: Environment` and `_sky_base: Color`, and in `_ready()` call `_copy_environment()` (duplicate the `WorldEnvironment`'s resource, assign the copy, keep `_sky_base` from its background colour) and `_build_rain()` (add one `RainLayer` child) before `set_time(0.0)`.
    - Add `_apply_weather(t)` called from `set_time(t)`: `_rain.set_elapsed(t)`, `_rain.set_strength(SinkingMath.rain_strength(t))`, and `_environment.background_color = _sky_base.lerp(SKY_FLASH_COLOR, SinkingMath.lightning(t))`. Add accessors `rain_layer()`, `sky_color()` and `window_color(deck: int)`.
    - Do not touch the deck-light code, `triangle_counts()`, `triangle_total()` or any mesh builder. Keep every function under 40 lines (put the new calls in the helper, not in `set_time`).
    - Lint: formatter then linter. Run: `test_sinking_shot.gd` and `test_sinking_camera_timing.gd` (green; triangle total still 800 or less; if either suite counts the shot's children, fix the test to ignore the `RainLayer` and record it in the design table).
    - Commit: `feat(prologue-sound): rain and sky flash in the sinking shot`.
    - _Requirements: 8.1, 8.2, 8.5, 8.6, 8.7, 9.7, 9.9, 9.10_
  - [x] 8.3 Write Group C: `game/tests/test_sinking_shot_weather.gd`
    - Create the suite; instantiate `res://lost_souls/level/sinking_shot.tscn` inside a `SubViewport` with `auto_free`, as `test_sinking_shot.gd` does. Eight tests as in the design table.
    - `test_rain_layer_is_a_canvas_layer_with_a_shader_rect` reads `RainLayer.RAIN_SHADER_CODE` and asserts it has `uniform float strength` and `uniform float elapsed` and no `TIME`.
    - `test_window_colours_ignore_the_flash` compares `window_color(d)` at 5.05 with the colour the deck formula gives (`WINDOW_OUT_COLOR.lerp(WINDOW_LIT_COLOR, SinkingMath.deck_light(d, 5.05))`).
    - `test_environment_is_a_copy_per_shot` flashes one shot, frees it, makes a second and asserts its `sky_color()` equals the unflashed colour.
    - Lint: formatter then linter. Run: this suite (8 tests, 0 failures, 0 orphans) and `test_sinking_shot.gd`.
    - Commit: `test(prologue-sound): rain and sky flash in the shot (Group C)`.
    - _Requirements: 8.1, 8.2, 8.5, 8.6, 8.7, 9.7, 9.9, 9.10, 11.6_

- [x] 9. Wire the prologue and the Day 1 scene (Req 5, 6, 7, 9)
  - [x] 9.1 Edit `prologue.gd` and update the groan test
    - Edit `game/lost_souls/ui/prologue.gd` as the design lists: create the `PrologueAudio` child in `_ready()`; add `audio()`; `open()` calls `_audio.stop_all()`; `begin()` calls `_audio.begin()` before entering SINKING and before `began.emit()`; `advance()` calls `_audio.update(_elapsed)` where `_play_groan_once()` was; `_finish()` calls `_audio.stop_all()` right after `_open = false`; `_apply_fog()` uses `FOG_COLOR.lerp(FLASH_FOG_COLOR, SinkingMath.lightning(_elapsed))` with the new `FLASH_FOG_COLOR` const (0.16, 0.20, 0.28). Remove `_groan_played`, `_play_groan_once()` and the `AudioManager.play_hull_groan()` call. Update the file's top comment (the audio no longer starts from `began`).
    - Edit `game/tests/test_prologue_flow_view.gd`: `test_hull_groan_requested_once_during_the_roll` reads `_prologue_of(scene).audio().play_count(&"groan")` instead of `AudioManager.play_count(GROAN_SLOT)`; the three expected counts (0, 1, 1) stay. Remove the `GROAN_SLOT` const from `prologue_flow_base.gd` only if no test uses it any more (`Select-String`).
    - Lint: formatter then linter on every edited file. Run: `test_prologue_flow.gd`, `test_prologue_flow_view.gd`, `test_prologue_gating.gd`, `test_prologue_gating_view.gd`, `test_prologue_properties.gd`, `test_prologue_info.gd` (all green at this point because the Day 1 start is not changed yet).
    - Commit: `feat(prologue-sound): the prologue owns its sounds and the flash fog`.
    - _Requirements: 4.1, 4.2, 5.1, 5.2, 5.4, 7.1, 7.2, 9.8, 9.11_
  - [x] 9.2 Edit `day1_scene.gd` and update the two title-click tests
    - Edit `game/lost_souls/level/day1_scene.gd`: delete `_prologue.began.connect(_ensure_audio_started)` in `_bind_prologue()`; in `_show_corridor()` add `_ensure_audio_started()` after `settings.apply_to(_viewport)`; delete the `_ensure_audio_started()` line (and its comment) in `_on_prologue_finished()`; update the comments of `_ensure_audio_started()` and `_bind_audio()` to say the audio starts at the corridor reveal. Change nothing else, and keep the gdlint member order.
    - Edit `game/tests/test_prologue_gating_view.gd`: rename `test_title_click_starts_audio` to `test_title_click_starts_the_prologue_sounds_not_day1_audio`; it asserts `AudioManager.is_running()` is false and `_prologue_of(scene).audio().is_playing(&"waves")` is true. Update the `# Audio unlock` heading comment. `test_esc_skip_at_the_title_starts_audio` stays as it is.
    - Edit `game/tests/test_prologue_flow.gd`: in `test_title_click_begins_and_does_not_skip` change line 61 `assert_bool(AudioManager.is_running()).is_true()` to `.is_false()`, and add a short comment why. Do not loosen any other assertion.
    - Lint: formatter then linter on every edited file. Run: the same six prologue suites, plus `test_day1_smoke.gd`, `test_audio_smoke.gd`, `test_stalker_smoke.gd` and `test_stalker_door_smoke.gd`.
    - Commit: `feat(prologue-sound): Day 1 audio starts at the corridor reveal`.
    - _Requirements: 6.1, 6.2, 6.3, 6.4, 6.5, 6.6, 6.7, 11.4_
  - [x] 9.3 Run the whole suite and fix every other test that assumed the old start order
    - Run the whole suite and read the log in full. Expect B + 43 tests. For each failure not already in the "Existing tests that change" table of the design: read the test, confirm the cause is the new start order (Day 1 audio now starts at the corridor reveal, the groan now comes from `PrologueAudio`), fix the test by moving the assertion to the reveal or by reading the new source, never by loosening it, and add a row to the table in `design.md` with the file, test and reason.
    - If a failure has any other cause, stop and report it instead of changing the test.
    - Run `git diff origin/main --name-only -- game/lost_souls game/tests`; confirm only the files named in the design appear.
    - Lint: formatter then linter on every edited test file. Run: the whole suite until green.
    - Commit: `test(prologue-sound): update tests that assumed the title-click audio start` (only if a file changed; otherwise commit nothing).
    - _Requirements: 6.8, 11.4, 11.8_
  - [x] 9.4 Write Group E: `game/tests/test_prologue_sound_flow.gd`
    - Create the suite extending `res://tests/prologue_flow_base.gd`. Thirteen tests as in the design table, using `_spawn_manual`, `_begin`, `_begin_and_run_to`, `_advance`, `_send`, `_cancel_event` and `_click` from the base.
    - `test_day1_audio_stays_idle_through_title_shot_and_text` advances in `STEP_S` steps from the click to 27.75 s and asserts `AudioManager.is_running()` is false at every step.
    - `test_prologue_stops_its_sounds_before_it_emits_finished` builds a standalone `Prologue` from `res://lost_souls/ui/prologue.tscn` (`auto_free`), calls `bind(PS1Settings.new())`, `open()`, `begin()`, `advance(6.0)`, connects a handler to `finished` that records `audio().playing_count()`, then calls `skip()`; the record is 0. Add the scene to the tree first so `_ready` runs.
    - `test_seen_prologue_session_starts_day1_in_bind_audio` spawns a scene after setting the seen flag and asserts the manager is running and `PrologueAudio.is_active()` is false.
    - `test_began_is_not_connected_to_ensure_audio_started` reads `began.get_connections()` and asserts none has a callable method named `_ensure_audio_started`.
    - Lint: formatter then linter. Run: this suite (13 tests, 0 failures, 0 orphans) and the six prologue suites.
    - Commit: `test(prologue-sound): the sound flow in the prologue (Group E)`.
    - _Requirements: 5.1, 5.2, 5.4, 6.1 to 6.7, 7.1, 7.2, 8.5, 11.4_

- [x] 10. Checkpoint - wiring green
  - Run the whole suite. Expect B + 56 tests, 0 failures, 0 orphans. Delete the log and `game/reports/`.
  - Run the `Select-String` scan of `game/lost_souls` for the twelve forbidden names (`test_prologue_forbidden_names.gd` also runs in the suite); expect none.
  - Run `git diff origin/main --name-only -- game/addons game/lost_souls/audio/audio_manager.gd game/lost_souls/audio/audio_logic.gd game/default_bus_layout.tres`; expect empty.
  - Ensure all tests pass, ask the user if questions arise.

- [x] 11. Credits and the file tests (Req 10, 2.1, 2.2, 11)
  - [x] 11.1 Update `CREDITS.md` and the README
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
  - [x] 11.2 Write Group F and the three credits tests
    - Create `game/tests/test_prologue_files.gd` with the nine tests of the design table. Put the Vorbis header parser in the suite as `static func vorbis_channels(bytes: PackedByteArray) -> int`: find the bytes `0x01 "vorbis"`, then the channel count is the byte 11 after the marker start (version 4 bytes, then channels); return 0 when the marker is missing. Read each file with `FileAccess.open("res://...", FileAccess.READ)` (read-only), and each `.import` with `ConfigFile`.
    - Edit `game/tests/test_credits_coverage.gd`: add `test_prologue_files_are_listed_and_credited`, `test_thunder_row_has_the_exact_attribution_text` (the exact string is a constant in the test) and `test_readme_credits_the_prologue_authors`. Leave the existing tests unchanged.
    - Lint: formatter then linter on both files. Run: `test_prologue_files.gd` (9), `test_credits_coverage.gd` (existing plus 3), 0 failures, 0 orphans.
    - Commit: `test(prologue-sound): the sound files and credits (Group F)`.
    - _Requirements: 1.3, 2.1, 2.2, 10.1, 10.2, 10.5, 10.7, 11.2_

- [x] 12. Checkpoint - whole suite and scope
  - Run the whole suite. Expect B + 68 tests, 0 failures, 0 orphans. Record the total. Delete the log and `game/reports/`.
  - Run `git diff origin/main --name-only` and confirm every path is in this list: `.gitignore`, `tools/audio/*`, `game/lost_souls/audio/` (`prologue_*` files and their `.import` and `.uid`, `CREDITS.md`), `game/lost_souls/level/` (`sinking_math.gd`, `sinking_shot.gd`, `rain_layer.gd`, `day1_scene.gd` and `.uid` files), `game/lost_souls/ui/prologue.gd`, `game/tests/`, `README.md`, `.kiro/specs/prologue-sound/`. Anything else: stop and report.
  - Run `git diff origin/main --stat -- game/addons game/lost_souls/audio/audio_manager.gd game/lost_souls/audio/audio_logic.gd game/default_bus_layout.tres .kiro/steering`; expect empty.
  - Ensure all tests pass, ask the user if questions arise.

- [x] 13. Export, size budget, docs, publish and push (Req 12, 13)
  - [x] 13.1 Export, scan the pack and check the budgets
    - Run `tools/export_web.ps1` with `GODOT_PATH` set to the console Godot 4.7.2 (see `docs/web-build.md`). Expect exit 0, no forbidden fragment in the pack scan and every size budget holding (total 50 MB, `index.pck` 8 MB, zip 15 MB provisional).
    - Search `build/web/index.pck` for the five names `prologue_waves`, `prologue_rain`, `prologue_thunder`, `prologue_horn` and `prologue_underwater` and for `prologue_audio`, `prologue_sound` and `rain_layer`. If any is absent, stop and report.
    - Record the sizes of `index.pck`, `build/web/` and the zip, and the growth against the previous publication (pck 603,956 B, total 40,453,333 B, zip 10,628,921 B) in bytes and percent. Record the sizes of the five `.ogg` files and their sum.
    - Run `git status --porcelain`; the export must leave no tracked change (`build/` is ignored). Add no file to the export presets.
    - Lint: none. Run: the export script. Commit: none unless an `.import` or `.uid` changed (then `chore(prologue-sound): refresh import state`).
    - _Requirements: 12.1, 12.2, 12.3_
  - [x] 13.2 Update the docs
    - `docs/progress.md`: add a session entry "Spec: prologue-sound (BUILT; real-browser check NOT VERIFIED)" with: the goal; the decisions (processing script committed, sources ignored; `PrologueAudio` and `PrologueSound`; the groan moved; Day 1 audio starts at the corridor reveal; rain as a 2D layer in the shot; the flash on sky and fog only; `Environment` copied per shot; thunder positioned by the script); the loudness method and the full report from task 2.3 (Day 1 reference RMS and peak, each file's duration, RMS, peak, seam jump, bytes); the changed tests (list the three, and any added by task 9.3); the new tests (68 in seven suites plus the Python `--selftest`); the whole-suite total from task 12; the pack scan result; the sizes and growth from task 13.1.
    - In the same entry list under "Not verified" (do not treat as passed): sample-playback looping in the browser, the audio unlock now that `AudioManager.start()` runs later (Chrome: the corridor bed is audible after the prologue; after an Esc skip), file size in a real download, photosensitivity (no formal analysis; the existing deck flicker at 16 steps per second is pre-existing and flagged for the user), the rain shader cost and the frame rate, the loudness balance by ear, and the 3.0 s rain loop repetition. Firefox deferred by the user.
    - `docs/web-build.md`: add a republish row "Republished `gh-pages` (republish after the prologue sound (spec prologue-sound))" with the sizes and growth from task 13.1 and the line "Prologue sound, rain and lightning, and the later Day 1 audio start are NOT VERIFIED in Chrome or Firefox (Firefox deferred by the user)". Add browser checklist row G after row F: prologue sound and rain/lightning in Chrome: rain visible until the dive, one lightning flash with a thunder crack at 5 s, horn at the start, waves and rain loops without a gap, drone under the text, silence of the prologue sounds after a skip, and the corridor bed audible when the corridor appears; Chrome NOT VERIFIED, Firefox NOT VERIFIED (deferred by the user). State no browser result.
    - `docs/kiro-usage.md`: add one bullet: Kiro built the prologue-sound spec (the processing script, `PrologueSound`, `PrologueAudio`, `RainLayer`, the lightning envelope, the wiring and the tests); the four source sounds were chosen by the user and credited in `CREDITS.md` (one CC-BY 3.0 source: InspectorJ); Claude wrote no code for this spec unless a `ccr-` branch is recorded.
    - Match the CRLF endings of the three files and check `git diff` shows only the intended lines. Do not edit `README.md` here (done in 11.1).
    - Lint: none (markdown). Run: none.
    - Commit: `docs(prologue-sound): progress, web-build row G and sizes, kiro-usage`.
    - _Requirements: 12.2, 13.1, 13.2, 13.3, 13.4, 13.5_
  - [x] 13.3 Publish from a clean tree (the Orchestrator) and push the feature branch
    - Run `git add -- game/addons game/lost_souls game/tests .kiro tools` and commit anything staged (`chore(prologue-sound): refresh import state`). Run `git status --porcelain`; it must be empty or stop. Run `tools/publish_web.ps1 -DryRun`.
    - The Orchestrator runs `tools/publish_web.ps1` from that clean tree and confirms one new `gh-pages` commit labelled `Publish web build from <short hash>` with no `-dirty` suffix. Do not run the script yourself, do not edit `gh-pages` by hand and do not push `gh-pages` (the Orchestrator decides).
    - Run `git fetch origin`. Check `git merge-base --is-ancestor origin/main feature/prologue-sound`; if it fails, stop and report both tips (do not merge or reset). If `origin/feature/prologue-sound` exists, check `git merge-base --is-ancestor origin/feature/prologue-sound feature/prologue-sound`; if it fails, stop and report. Run `git push origin refs/heads/feature/prologue-sound:refs/heads/feature/prologue-sound` and confirm `git rev-parse --abbrev-ref feature/prologue-sound@{upstream}` prints `origin/feature/prologue-sound`. Push no other branch. Never run `git push` without a refspec, never push `main`, use no `--force`, no `--force-with-lease` and no `+` refspec. Open no pull request.
    - Add the push result (both tips before and after) and the final commit hash to the new `docs/progress.md` entry, commit it (`docs(prologue-sound): push result`) and push `feature/prologue-sound` again with the same explicit refspec.
    - Report to the user: the final commit hash, the whole-suite test count, the sizes and growth, and every NOT VERIFIED item.
    - The publish and the pushes are left to the Orchestrator if the sandbox blocks them.
    - Lint: none. Run: the dry run.
    - _Requirements: 12.4, 12.5, 12.6, 12.7, 13.1_

- [x] 14. Change request: deck shot, lightning strike and upright sinking (Req 15 to 21)
  - Read "Change request (task 14)" in `design.md` first. Every value, constant name and test name below comes from it. All the conventions of the plan header apply (tabs, static typing, functions under 40 lines, lint recipe, run recipe, import recipe, one Godot at a time, stage named paths only, no `git add -A`). **Every sub-task has its own commit and none is marked `*`.**
  - Lint and import for every sub-task that edits a `.gd`: formatter then linter on each edited file; after adding a script or scene, run the import recipe twice and commit the new `.uid` and `.import` files. A parse-only check of an edited script: `& $env:GODOT_BIN --headless --path game --check-only --script res://<path>`.
  - Until 14.17 the whole suite is not expected to pass: after 14.1 and 14.2 the suites of the replaced tests fail to parse or fail on the old numbers. Each sub-task names the suites it must leave green; run only those, and run the whole suite at 14.17.
  - [x] 14.1 Baseline, `PrologueInfo` and the new text line
    - Run `git fetch origin`, `git branch --show-current` (expect `feature/prologue-sound`) and `git status --porcelain` (expect only the untracked `audio_src/`; anything else: stop and report). Run the whole suite once and record the total B14, with 0 failures and 0 orphans. Delete the log and `game/reports/`.
    - Edit `game/lost_souls/ui/prologue_info.gd`: add `enum Shot { DECK, EXTERIOR }`, `const CUT_S: float = 6.0` and `static func shot_at(elapsed: float) -> Shot` as in the design; set `SINKING_S` to 20.0 (so `TOTAL_S` is 37.0 and `TEXT_S` stays 17.0); change `TEXT_LINES` line 2 to exactly `"The night she sank, all crew were trapped within."`; update the file's top comment.
    - Edit `game/tests/test_prologue_info.gd`: `EXPECTED_LINES` line 2 (line 16) to the new text; line 45 to 20.0; line 53 to 37.0; lines 65 and 67 to `stage_at(20.0)` is TEXT and `stage_at(37.0)` is DONE. Add `test_shot_at_is_deck_before_the_cut_and_exterior_from_it` (Property 22, fuzzed from the clock range, with the change-count check over an increasing sequence) and `test_cut_is_before_the_end_of_the_shot`. Keep every other assertion.
    - Quote check: run `git grep -n "she overturned" -- ":!.kiro/specs/prologue/"`; it must print nothing. Run `git grep -n "she overturned"`; the only hits are the two history notes in `.kiro/specs/prologue/requirements.md` and `design.md`. The steering file `product.md`, `kiro-brief.md` and the README keep "overturned" in their story text, which is not the text line, and are not edited.
    - Lint: formatter then linter on both files. Run: `test_prologue_info.gd` only (expect all green, count + 2).
    - Commit: `feat(prologue-sound): 20 second shot clock, shot_at and the new text line`.
    - _Requirements: 15.1, 15.3, 20.1, 20.2_
  - [x] 14.2 `SinkingMath`: the timeline, the upright sinking, no roll
    - Edit `game/lost_souls/level/sinking_math.gd` as in "`SinkingMath` after the change": add the timeline constants (`CUT_S`, `DECK_END_S`, `STRIKE_S`, `SINK_START_S`, `SINK_END_S`, `UNDERWATER_S` 16.5, `SETTLE_S` 19.0), `FLICKER_START_S = STRIKE_S`, `LIGHTS_OUT_S = STRIKE_S + 0.5`, `LIGHTNING_S = STRIKE_S`, `FOAM_START_S`, `FOAM_END_S`, `FOG_REVEAL_START_S`, the motion constants, `SHIP_BURY_M` 0.6, `SHIP_REST_Y` -24.3, `FOLLOW_OFFSET_Y`, `FUNNEL_TOP_LOCAL`, `BOLT_VISIBLE_MIN`, `BOLT_WIDTH_M`, `WAVE_AMPLITUDE_M` 0.8.
    - Remove, by name: the functions `rock`, `list_ease`, `roll`; the constants `LIST_START_S`, `ROCK_END_S`, `FAST_ROLL_START_S`, `ROLL_END_S`, `SURFACE_BREAK_S`, `SUBMERGED_S`, `HOLD_START_S`, `GROAN_S`, `ROLL_TOWARD_SIGN`, `LIST_MAX_RAD`, `ROLL_FINAL_RAD`, `PITCH_REST_RAD`, `ROCK_AMPLITUDE_RAD`, `ROCK_PERIOD_S`, `ROLL_SINK_M`, and the old `SETTLE_S` 11.0. Remove the `"roll"` and `"rock"` keys of `pose`.
    - Write `heave`, `drop`, `ship_y`, `pitch`, `ship_transform` (pitch about Z only), `pose` (`pitch`, `ship_y`, `camera_position`, `camera_target`) and `bolt_points`; keep the `hull_top_y` body. Replace `CAMERA_KEYS` and `FOG_KEYS` with the two tables of the design; in `camera_pose` use the keyed target before `SINK_START_S` and `(0, ship_y(t) + FOLLOW_OFFSET_Y, 0)` from it. Change `foam_scale` to `FOAM_START_S .. FOAM_END_S`. Update the file's top comment and every comment that mentions the roll or the capsize.
    - Because `prologue_sound.gd` reads two removed names, change exactly its two lines: `THUNDER_START_S = SinkingMath.STRIKE_S - THUNDER_CRACK_IN_FILE_S` and `GROAN_START_S = SinkingMath.SINK_START_S` (the rest of the sound change is 14.14).
    - Run `Select-String` for every removed name in `game/lost_souls`; it must print nothing. Parse-check `sinking_math.gd`, `prologue_sound.gd` and `sinking_shot.gd`.
    - Lint: formatter then linter on `sinking_math.gd` and `prologue_sound.gd`. Run: the three parse checks (the tests follow in 14.3 to 14.5).
    - Commit: `feat(prologue-sound): upright sinking, strike timeline and no roll in SinkingMath`.
    - _Requirements: 15.2, 15.6, 15.7, 17.1 to 17.14_
  - [x] 14.3 Replace the capsize tests in `test_sinking_math.gd`
    - Edit `game/tests/test_sinking_math.gd` (20 tests, the gdlint limit; every replacement is one for one). Replace by name: `test_roll_never_decreases_and_is_clamped` with `test_roll_is_zero_at_every_time` (Property 14: for `t` in [0, 20] the basis of `ship_transform(t)` has `y.z` and `z.y` equal to 0 within 1e-6, the up axis is within `PITCH_MAX_RAD` of world up, and `pose(t)` has no `"roll"` and no `"rock"` key); `test_roll_is_zero_before_the_list_and_ends_near_100_degrees` with `test_pitch_is_zero_before_the_sinking_and_ends_at_the_maximum`; `test_list_reaches_about_20_degrees_before_the_fast_roll` with `test_ship_never_lists_beyond_the_pitch_maximum`; `test_rocking_stays_within_2_degrees_and_stops` with `test_heave_is_bounded_and_stops_before_the_sinking`; `test_ship_never_rises_and_is_falling_during_the_fast_roll` with `test_ship_goes_down_and_never_rises_from_8_to_20` (Property 15, including the 3.0 m/s bound over 8 to 16 s and `SHIP_REST_Y` from `SETTLE_S`); `test_duration_is_twelve_seconds` with `test_duration_is_twenty_seconds_and_the_times_are_ordered` (6 < 7.5 < 8 < 16 < 16.5 < 19 < 20); `test_foam_only_during_the_roll` with `test_foam_only_during_the_sinking`; `test_ship_rests_tilted_partly_buried_among_the_city` with `test_ship_rests_upright_on_the_seabed` (lowest bounding-box corner 0.3 to 1.0 m below the seabed, tilt at most 4 degrees).
    - Update by constants only, keeping every assertion: `test_pose_holds_for_the_last_second`, `test_camera_moves_without_jumps`, `test_camera_starts_above_and_ends_below_the_water`, `test_camera_follows_the_ship_and_keeps_it_in_frame`, `test_ship_fills_about_a_third_of_the_frame_at_the_start` (read at `CUT_S`), `test_fog_reveals_the_city_in_the_last_three_seconds`, `test_lights_are_on_before_and_off_after_the_flicker`, `test_lights_go_out_deck_by_deck_within_half_a_second`, `test_bubble_count_is_between_20_and_30_and_sizes_are_small`, `test_bubbles_are_world_space_and_rise` (emit from `UNDERWATER_S`), `test_wave_is_bounded_and_pure` (0.8 m) and `test_pose_is_pure`.
    - Lint: formatter then linter. Run: `test_sinking_math.gd` (20 tests, 0 failures, 0 orphans).
    - Commit: `test(prologue-sound): replace the capsize tests in the SinkingMath suite`.
    - _Requirements: 15.6, 15.7, 17.5 to 17.9, 17.12, 17.13, 21.1, 21.2_
  - [x] 14.4 Replace the capsize tests in `test_sinking_camera_timing.gd`
    - Edit `game/tests/test_sinking_camera_timing.gd` (7 tests). Replace by name: `test_frame_constants_state_bow_and_roll_sign` with `test_frame_constants_state_the_bow_and_no_roll_constant_exists`; `test_camera_is_on_the_roll_toward_side` with `test_camera_stays_on_the_bow_and_beam_side` (Property 17: x and z above 0 for every t); `test_key_times_follow_the_request` with `test_key_times_follow_the_new_timeline` (keys 0, 6, 8, 16, 17, 19, 20; strike 7.5; underwater 16.5 equals the camera crossing the surface within 0.01); `test_hull_is_partly_above_the_water_at_8_seconds` with `test_hull_top_is_above_the_water_until_15_s_and_under_at_16_s` (Property 16); `test_final_drop_takes_at_least_one_and_a_half_seconds` with `test_waterline_creeps_up_the_hull_at_most_3_mps` (over 8 to 16 s). Update `test_camera_is_three_quarter_off_the_bow` (bearing 40 to 50 degrees from 6.0 to 16.0 s) and `test_camera_speed_is_bounded_and_follows_the_ship` (0 to 20 s, target equals `ship_y + FOLLOW_OFFSET_Y` from 8.0 s). Keep every other assertion.
    - Lint: formatter then linter. Run: `test_sinking_camera_timing.gd` (7 tests, 0 failures, 0 orphans) and `test_sinking_math.gd`.
    - Commit: `test(prologue-sound): replace the capsize camera and timing tests`.
    - _Requirements: 17.8, 17.9, 17.10, 17.11, 21.1_
  - [x] 14.5 Lightning at the strike, bolt points and the removed roll names
    - Edit `game/tests/test_sinking_lightning.gd` (11 tests). Replace `test_flash_starts_with_the_fast_roll` with `test_flash_starts_at_the_strike` and `test_one_main_peak_at_the_fast_roll` with `test_one_main_peak_at_the_strike` (both read `SinkingMath.STRIKE_S` and assert the first nonzero sample is within 1/240 s of 7.5). Update `test_rain_is_one_before_the_dive_and_zero_from_it` (16.5 s) and `test_lightning_and_deck_light_do_not_read_each_other` (the two function bodies share no identifier other than `STRIKE_S`; the source text of `lightning` has no `deck` and `FLICKER`, the source of `deck_light` has no `lightning`). Add `test_one_flash_in_the_whole_shot_and_none_elsewhere` (Property 18: rising edges over [0, 20] at most 2, value 0.0 outside [7.5, 7.9)).
    - Create `game/tests/test_sinking_strike.gd` (pure, seed 42, 500 iterations): `test_sinking_math_has_no_roll_constants` (reads `SinkingMath.new().get_script().get_script_constant_map()` and `get_script_method_list()`; none of `roll`, `rock`, `list_ease`, `FAST_ROLL_START_S`, `ROLL_END_S`, `SURFACE_BREAK_S`, `SUBMERGED_S`, `GROAN_S` or any name starting with `ROLL_` or `LIST_` exists), `test_bolt_points_end_on_the_funnel_top_and_start_in_the_sky` (Property 19), `test_heave_is_zero_from_the_sinking_start`, `test_drop_is_continuous_in_position_and_speed_at_the_phase_change`.
    - Lint: formatter then linter on both files. Run: `test_sinking_lightning.gd`, `test_sinking_strike.gd`, `test_sinking_math.gd`, `test_sinking_camera_timing.gd`.
    - Commit: `test(prologue-sound): lightning at the strike and the bolt points`.
    - _Requirements: 15.6, 17.1, 17.3, 17.4, 21.2_
  - [x] 14.6 Create `DeckMath`
    - Create `game/lost_souls/level/deck_math.gd` exactly as in "`DeckMath`": the constants and the static functions `wave_norm`, `wave_amplitude`, `wave_height`, `sway_amplitude`, `camera_pose`, `sheet_extent`, `sheet_coverage`, `sheet_depth`, `sheet_tint`, `spray_envelope`, `spray_scale`, `spray_position`, `fog_near` and `fog_far`. Pure, typed, `t` clamped to `0 .. DURATION_S`, no engine time. Run the import recipe twice for the `.uid`.
    - Lint: formatter then linter. Run: the parse check of `deck_math.gd`.
    - Commit: `feat(prologue-sound): DeckMath for the deck shot`. Stage the script and its `.uid`.
    - _Requirements: 16.4 to 16.9, 16.13_
  - [x] 14.7 Write Group H: `game/tests/test_deck_math.gd`
    - Create the suite (`FUZZER_SEED := 42`, `FUZZER_ITERATIONS := 500`): Property 20 (`test_waves_sway_sheets_and_spray_only_grow`: monotone `wave_amplitude`, `sway_amplitude`, `sheet_coverage`, `sheet_depth`, `sheet_tint`, `spray_envelope` and every `sheet_extent(i, t)` over fuzzed `a <= b`; `sway_amplitude` is an affine function of `wave_amplitude`; `|roll| <= sway_amplitude`; `0 < sheet_coverage < 0.5`), Property 21 (`test_deck_wave_is_bounded_and_pure`), `test_spray_never_exceeds_its_envelope`, `test_constants_state_the_eye_height_and_the_duration` (1.6 m, 6.0 s, amplitudes 0.4 and 2.0 m), `test_fog_thins_over_the_deck_shot` (near and far never increase), `test_functions_are_clamped_outside_the_range`.
    - Tag each property `# Feature: prologue-sound, Property N: <text>`.
    - Lint: formatter then linter. Run: this suite (6 tests, 0 failures, 0 orphans).
    - Commit: `test(prologue-sound): DeckMath properties (Group H)`.
    - _Requirements: 16.4 to 16.9, 16.13, 21.2_
  - [x] 14.8 Create the `DeckShot` scene and script
    - Create `game/lost_souls/level/deck_shot.gd` (`class_name DeckShot`, `extends Node3D`) and `deck_shot.tscn` (root `DeckShot`, `Camera3D` with its own `Environment`, one `DirectionalLight3D` named `Moon`; write the `.tscn` UTF-8 without a BOM). The script builds, in `_ready()`, the deck, rail, wall, props, four Water_Sheets, eight Spray quads, the sea with the horizon (the `SinkingShot.SEA_SHADER_CODE` string, `cull_disabled`, one `ShaderMaterial` per mesh) and a `RainLayer`, from primitive meshes with the `ps1_surface` shader, with the geometry and counts of the deck table. Add `set_time`, `triangle_counts` (groups `deck`, `rail`, `wall`, `props`, `sheets`, `spray`, `sea`), `triangle_total`, `rain_layer`, `camera` (returns the `Camera3D`), `sheet_node` and `spray_node`, and `MAX_TRIANGLES`.
    - `set_time(t)` applies `DeckMath.camera_pose` (look-at plus the roll about the view axis and the pitch about the right axis), the sea `elapsed` and `wave_amp = DeckMath.wave_amplitude(t)`, each sheet's scale, height and tint, each spray quad's position and scale (0.001 at zero), and `SinkingMath.rain_strength(t)` on the rain layer. It builds nothing and creates no `Tween`, no `Timer` and no animation node. No player, no HUD node and no input call.
    - Measure `triangle_total()` with `SinkingShot.count_triangles`. If the torus differs from 48, change the life ring's segments so the total is at most 400, and record the measured table in `design.md`.
    - Run the import recipe twice for the `.uid`.
    - Lint: formatter then linter. Run: the parse check of `deck_shot.gd`; `test_sinking_shot.gd` (unchanged and still using the old table until 14.10: it may fail on the removed names, which is expected).
    - Commit: `feat(prologue-sound): DeckShot scene`. Stage the script, scene and `.uid`.
    - _Requirements: 16.1, 16.2, 16.3, 16.5, 16.10, 16.11, 16.12, 18.2_
  - [x] 14.9 Write Group I: `game/tests/test_deck_shot.gd`
    - Create the suite (scene tests, `DeckShot` instantiated in a `SubViewport` with `auto_free`): the eight tests of the design table `test_deck_shot_is_within_the_cap_and_matches_the_table`, `test_every_mesh_uses_ps1_surface_except_the_sea`, `test_sea_uses_the_sea_shader_and_the_amplitude_rises`, `test_sheets_grow_and_spray_follows_the_envelope`, `test_camera_is_at_eye_height_and_sways`, `test_rain_layer_is_visible_from_the_fade_in_to_the_cut`, `test_no_new_shader_file_and_no_tween` (reads `deck_shot.gd` and lists `res://lost_souls` and `res://addons/ps1_resurrect/shaders` for `.gdshader` files: the set equals the set before the change) and `test_no_player_and_no_hud_nodes`.
    - Lint: formatter then linter. Run: this suite (8 tests, 0 failures, 0 orphans).
    - Commit: `test(prologue-sound): the deck shot scene (Group I)`.
    - _Requirements: 16.1 to 16.3, 16.5, 16.10 to 16.12, 18.2, 18.3, 21.2_
  - [x] 14.10 `SinkingShot`: the bolt, one cliff box less, no roll
    - Edit `game/lost_souls/level/sinking_shot.gd` as in "`SinkingShot` changes": remove the upper box of the last cliff stack and move that stack's three village lights onto the top of its lower box (`VILLAGE_PER_STACK` and the 14 lights stay); add the `Bolt` container with two `QuadMesh` strips and the `"bolt"` group in `triangle_counts()`; in `set_time` place the strips on `SinkingMath.bolt_points()` and set `visible = SinkingMath.lightning(t) >= BOLT_VISIBLE_MIN`; use `SinkingMath.WAVE_AMPLITUDE_M` for the sea; update the group comment (thirteen groups, total 792). Read the pose without a roll (the ship transform comes from `ship_transform`).
    - If the measured total is above 800, cut in this order: foam quads, stars, one lifeboat, and record it in `design.md`. Keep every function under 40 lines (put the bolt code in `_place_bolt(t)`).
    - Lint: formatter then linter. Run: the parse check of `sinking_shot.gd` (the suite changes in 14.11).
    - Commit: `feat(prologue-sound): bolt and one cliff box less in the sinking shot`.
    - _Requirements: 17.2, 17.3, 18.1, 18.4_
  - [x] 14.11 Update the shot tests and add the bolt tests
    - Edit `game/tests/test_sinking_shot.gd` (19 tests; no test is added here, the limit is 20): `GROUP_COUNTS` cliffs 84 and a new `"bolt": 4`, `GROUP_SUM` 792; the two guard sums follow the constant; `test_total_triangles_within_the_cap` and `test_group_triangles_within_the_table` read the new table; replace `test_foam_quads_only_during_the_roll` with `test_foam_quads_only_during_the_sinking` (8.0 to 16.0 s); update `test_cliffs_are_irregular_and_graded` (7 boxes, still dark below and light above in every two-box stack), `test_set_time_applies_the_pose` (the `POSE_TIMES` list over 0 to 20 and no roll), `test_lights_go_out_per_deck` (7.5 to 8.0 s) and `test_bubbles_in_world_space` (from 16.5 s).
    - Edit `game/tests/test_sinking_shot_weather.gd` (8 tests): update the five flash tests to 7.5 s and 16.5 s; add `test_bolt_is_visible_only_during_the_flash` (visible at 7.5 and 7.55, hidden at 7.0, 7.7 and 8.0) and `test_bolt_ends_on_the_funnel_top` (the last strip end equals the strike point within 0.01 m; the strike point projects inside the frame of the camera at 7.5 s). Check `test_sinking_sea_underside.gd` still passes (it uses the camera under the water at the new times; fix a time literal only if it fails).
    - Lint: formatter then linter on every edited test. Run: `test_sinking_shot.gd`, `test_sinking_shot_weather.gd`, `test_sinking_sea_underside.gd`, `test_sinking_camera_timing.gd`, `test_sinking_math.gd`, `test_deck_shot.gd` (all green).
    - Commit: `test(prologue-sound): update the sinking shot tests and add the bolt tests`.
    - _Requirements: 17.2, 17.3, 17.4, 18.1, 18.3, 21.1, 21.2_
  - [x] 14.12 `Prologue`: two shots, the cut and the fog
    - Edit `game/lost_souls/ui/prologue.gd` as in "`Prologue` changes": `signal cut`, `DECK_SCENE` preload, `_build_viewport()` adds both shots to `content_root()` (the exterior first with `visible = false`, the deck after it), `advance()` calls `_deck.set_time(_elapsed)` while `PrologueInfo.shot_at(_elapsed)` is DECK and does the cut once (show the exterior, `camera().make_current()`, free the deck, emit `cut`) before `_exterior.set_time(_elapsed)` every frame afterwards, `_apply_fog()` takes `DeckMath` or `SinkingMath` by shot (the flash fog colour only for the exterior), `_enter(TEXT)` and `skip()` free whichever shots exist. Add accessors `deck_shot()` and `exterior_shot()` (null when freed). Keep the audio calls and `_restore_fog()` as they are and every function under 40 lines.
    - Lint: formatter then linter. Run: the parse check, then `test_prologue_info.gd` and `test_prologue_audio.gd` (the flow suites change in 14.13).
    - Commit: `feat(prologue-sound): deck shot, hard cut and per-shot fog in the Prologue`.
    - _Requirements: 15.3, 15.4, 15.5, 15.8, 16.1, 16.13_
  - [x] 14.13 Prologue flow tests: the shots, the cut and the changed literals
    - Create `game/tests/test_prologue_shots.gd` (extends `res://tests/prologue_flow_base.gd`) with the nine tests of Group J: `test_deck_shot_shows_from_0_to_6_and_the_exterior_from_6`, `test_the_cut_happens_once` (the `cut` signal count is 1 over the whole shot), `test_a_large_step_over_the_cut_cuts_once`, `test_text_starts_at_20_seconds`, `test_rain_is_visible_before_16_5_and_gone_after`, `test_underwater_at_16_5`, `test_skip_during_the_deck_shot_frees_both_shots`, `test_both_shots_are_within_800_triangles` and `test_fog_follows_the_active_shot`.
    - Update the existing tests listed in the design table: `test_prologue_flow_view.gd` (rename `test_hull_groan_requested_once_during_the_roll` to `..._at_the_start_of_the_sinking`, read `SinkingMath.SINK_START_S`, same counts 0, 1, 1), `test_prologue_gating_view.gd` (lines 98 and 99: at 2.0 s the fog is `DeckMath.fog_near(2.0)` and `fog_far(2.0)`; add the same two assertions at 7.0 s with `SinkingMath`), `test_prologue_sound_flow.gd` (`test_groan_is_requested_once_by_the_prologue_audio` at lines 141 and 146 reads `SINK_START_S`; rename `test_thunder_plays_at_4_seconds` to `test_thunder_plays_at_6_5_seconds`; `test_rain_is_visible_in_the_shot_before_the_dive_and_gone_after` reads the exterior shot at `UNDERWATER_S - STEP_S`; `test_day1_audio_stays_idle_through_title_shot_and_text` runs to `REVEAL_S - STEP_S`), and run `test_prologue_flow.gd`, `test_prologue_gating.gd`, `test_day_line.gd`, `test_prologue_layout.gd` and `test_prologue_forbidden_names.gd` (extend its scan to `deck_shot.gd` and `deck_shot.tscn`); fix a literal only when a run shows it is a time of the old shot, and add a row to the table in `design.md` for each.
    - Lint: formatter then linter on every edited test. Run: `test_prologue_shots.gd`, `test_prologue_flow.gd`, `test_prologue_flow_view.gd`, `test_prologue_gating.gd`, `test_prologue_gating_view.gd`, `test_prologue_layout.gd`, `test_prologue_forbidden_names.gd`, `test_day_line.gd`, `test_prologue_sound_flow.gd` (the sound-flow suite may stay red until 14.16 only on the thunder and duck times; list any such failure in the commit message).
    - Commit: `test(prologue-sound): the deck shot, the cut and the 20 second flow tests`.
    - _Requirements: 15.3, 15.4, 15.5, 15.8, 16.1, 16.12, 17.11, 17.14, 21.1, 21.2_
  - [x] 14.14 `PrologueSound`: the new times, levels, duck and bounds
    - Edit `game/lost_souls/audio/prologue_sound.gd` as in "Sound": the new constants (`THUNDER_GAIN_DB`, `THUNDER_MAX` 0.75, `WAVES_DECK_START`, `WAVES_DECK_END`, `WAVES_EXTERIOR`, `RAIN_EXTERIOR`, `CUT_BED_FADE_S`, the duck constants, `DRONE_EASE_START_S`, `DRONE_FADE_OUT_START_S`, `DRONE_END_S`, `FILE_PEAK_DBFS`, `THUNDER_TAIL_PEAK_DBFS`, `FILE_RMS_DBFS`, `THUNDER_TAIL_RMS_DBFS` with a comment naming the measurement of 2026-12-01 and `tools/audio/process_prologue_audio.py --check`); rewrite `levels(t)` by the level table, add `duck_gain(t)`, `peak_bound_dbfs(t, bus_db)` and `rms_estimate_dbfs(t)`. `one_shot_start`, `one_shot_due`, `end_time` and `to_db` keep their bodies. Update the file comments. No `Tween`, no scene, no autoload.
    - Lint: formatter then linter. Run: the parse check; `test_prologue_audio.gd` (the sound suites change in 14.16).
    - Commit: `feat(prologue-sound): sound timeline for the deck shot, the strike and the sinking`.
    - _Requirements: 19.1 to 19.3, 19.5 to 19.12_
  - [x] 14.15 `PrologueAudio`: the thunder gain
    - Edit `game/lost_souls/audio/prologue_audio.gd`: `_base_db(cue)` returns `AudioManager.GROAN_VOLUME_DB` for the groan, `PrologueSound.THUNDER_GAIN_DB` for the thunder and 0.0 otherwise (a `match`, under 40 lines). No other change; no bus or effect call.
    - Lint: formatter then linter. Run: `test_prologue_audio.gd` and `test_audio_hull_groan.gd`.
    - Commit: `feat(prologue-sound): +3 dB thunder gain in PrologueAudio`.
    - _Requirements: 19.4, 19.12_
  - [x] 14.16 Sound tests: cue times, duck, bounds and the thunder gain
    - Edit `game/tests/test_prologue_sound.gd` (13 tests, limit 20; replacements are one for one): rename `test_horn_starts_at_0_3_and_ends_before_the_fast_roll` to `test_horn_ends_before_the_strike` (the horn ends before 7.5 s); rename `test_thunder_starts_so_the_crack_lands_on_the_flash` to `test_thunder_crack_lands_on_the_strike` (`THUNDER_START_S + 1.0` equals `STRIKE_S` equals 7.5); rename `test_groan_start_equals_groan_s` to `test_groan_starts_with_the_sinking` (`GROAN_START_S` equals `SINK_START_S` equals 8.0); update the 29.0 literal at line 222 (`test_unknown_cue_has_no_start_and_is_never_due`) to `TOTAL_S`; replace `test_waves_and_rain_fade_in_without_decreasing` with Property 11 (`test_waves_rise_over_the_deck_shot_and_rain_is_on`, keeping a fade-in assertion inside it); update `test_drone_follows_the_dive_and_leaves_by_day_start` (Property 4) to read `DRONE_EASE_START_S`, and `test_drone_is_lower_under_the_text` and `test_timeline_constants_follow_the_prologue_timeline` to the new constants; add Property 12 (`test_duck_is_a_bounded_multiplier_on_waves_and_rain_only`) and Property 13 (`test_peak_bound_is_below_zero_from_the_thunder_start`). The peak-bound test reads the bus volumes with `AudioServer.get_bus_volume_db(AudioServer.get_bus_index(...))` for `Master`, `Ambience` and `SFX` and passes their sum to `peak_bound_dbfs`; it asserts the bound below 0.0 for `t` from 6.5 to 37 in steps of 0.05 and at most -1.0 at 7.5, and the RMS estimate at most -10.0 at every step. Add `test_duck_window_matches_the_request` (1.0 at 7.3; 0.7079 within 0.001 at 7.5, 8.0 and 8.5; 1.0 at 9.0; ramps of 0.1 s and 0.5 s checked at their midpoints) and `test_exterior_beds_follow_the_cut` (`waves` equals `WAVES_EXTERIOR` and `rain` equals `RAIN_EXTERIOR` from 6.5 to 7.4 s).
    - Edit `game/tests/test_prologue_audio.gd`: update line 110 (`test_groan_plays_once_at_groan_s_while_the_manager_is_idle` reads `GROAN_START_S`), line 130 (`audio.update(28.0)` becomes `PrologueInfo.TOTAL_S - 1.0`), and add `test_thunder_gain_is_applied_in_base_db` (the thunder player's `volume_db` at 7.5 s equals `THUNDER_GAIN_DB + to_db(THUNDER_MAX)` within 0.01, the groan player equals `GROAN_VOLUME_DB`, the waves player has no base gain).
    - Lint: formatter then linter on both files. Run: `test_prologue_sound.gd`, `test_prologue_audio.gd`, `test_prologue_sound_flow.gd` and `test_prologue_files.gd` (all green).
    - Commit: `test(prologue-sound): the new cue times, duck, thunder gain and peak bound`.
    - _Requirements: 19.1 to 19.12, 21.1, 21.2_
  - [x] 14.17 Run the whole suite
    - Run the whole suite with the run recipe. Expect B14 plus the net new tests, 0 failures, 0 orphans; read the log in full. Record the total. If a suite not named in the design table fails, read the test, confirm the cause is the new timeline, fix it by reading the new constants (never by loosening an assertion), add a row to the design table and commit it as `test(prologue-sound): fix <file> for the 20 second shot`; any other cause: stop and report. Delete the log and `game/reports/`.
    - Run `git diff origin/main --name-only -- game/addons game/lost_souls/audio/audio_manager.gd game/lost_souls/audio/audio_logic.gd game/default_bus_layout.tres game/lost_souls/audio/*.ogg`; the output must show only the five `prologue_*` files from task 2 and nothing else under those paths. Run `git status --porcelain`; it must be empty.
    - Lint: none. Run: the whole suite. Commit: none unless a fix was needed.
    - _Requirements: 21.1, 21.2_
  - [x] 14.18 Contact-sheet render (windowed, outside the repo)
    - Write `%TEMP%\prologue_contact\contact.gd` (a new folder; the earlier render folders are left untouched) as in "Windowed contact sheet": a `SceneTree` script with `ps1_viewport.tscn`, `own_world_3d` on its `content_root()`, a `PS1Settings` duplicate with `Prologue.FOG_COLOR`, the fog driven every frame (`DeckMath.fog_near/far` for the deck frames, `SinkingMath.fog_near/far` for the exterior frames, fog colour lerped to the flash colour by `SinkingMath.lightning(t)`), `deck_shot.tscn` for the 5 deck frames (0.0, 1.5, 3.0, 4.5, 5.9) and `sinking_shot.tscn` for the 12 exterior frames (6.0, 7.0, 7.5, 7.55, 8.0, 10.0, 12.0, 14.0, 16.0, 16.5, 18.0, 19.9). For each frame call `set_time(t)`, await three process frames and save `get_root().get_texture().get_image()` as `%TEMP%\prologue_contact\frame_<t>.png`.
    - Compose `%TEMP%\prologue_contact\contact_sheet.png` (5 columns, the time as a label on each frame) with `C:\Users\lophiiformes\AppData\Local\Programs\Python\Python312\python.exe` (Pillow 12.3.0 and numpy 2.1.1 are installed there; check with `python -c "import PIL, numpy"` first; if the import fails, compose the sheet in GDScript with `Image.blit_rect`). Write `report.txt` with the mean luminance of every frame.
    - Run from the repo root with the console Godot, a visible window and the real renderer: `& $env:GODOT_BIN --path game --rendering-driver opengl3 --resolution 640x480 --script "$env:TEMP\prologue_contact\contact.gd"`. Never pass `--headless`; run no other Godot instance at the same time; redirect the output to a log in `cmd` and read it with the file reader.
    - Report the full path of `contact_sheet.png` and the 17 file names. Say nothing about whether the frames look good. If a frame is black or missing, report that and the cause; do not copy any PNG into the repo and do not `git add` anything from `%TEMP%`. Run `git status --porcelain`; it must be empty.
    - Lint: none. Run: the render. Commit: none.
    - _Requirements: 21.3_
  - [x] 14.19 Export, scan the pack and check the budgets
    - Run `tools/export_web.ps1` with `GODOT_PATH` set to the console Godot 4.7.2 (see `docs/web-build.md`). Expect exit 0, no forbidden fragment in the pack scan and every size budget holding (total 50 MB, `index.pck` 8 MB, zip 15 MB provisional).
    - Search `build/web/index.pck` for `deck_shot`, `deck_math` and the five `prologue_*` audio names; if one is absent, stop and report. Record `index.pck`, `build/web/` and the zip sizes and the growth against the last publication (pck 603,956 B, total 40,453,333 B, zip 10,628,921 B) in bytes and percent, or against the task 13.1 figures if they were recorded after it.
    - Run `git status --porcelain`; the export must leave no tracked change. Add no file to the export presets.
    - Lint: none. Run: the export script. Commit: none unless an `.import` or `.uid` changed (then `chore(prologue-sound): refresh import state`).
    - _Requirements: 21.4_
  - [x] 14.20 Publish from a clean tree (the Orchestrator)
    - Run `git add -- game/addons game/lost_souls game/tests .kiro tools` and commit anything staged (`chore(prologue-sound): refresh import state`). Run `git status --porcelain`; it must be empty or stop. Run `tools/publish_web.ps1 -DryRun`.
    - The Orchestrator runs `tools/publish_web.ps1` from that clean tree and confirms one new `gh-pages` commit labelled `Publish web build from <short hash>` with no `-dirty` suffix. The Agent does not run the script and does not edit `gh-pages` by hand. If the sandbox blocks the publish, report that and leave it to the Orchestrator.
    - Lint: none. Run: the dry run. Commit: none.
    - _Requirements: 21.5_
  - [x] 14.21 Docs
    - `docs/web-build.md`: in the prologue section replace the 12 s and capsize lines with the new timeline (deck shot 0 to 6 s, cut, strike 7.5 s, upright sinking 8 to 16 s, underwater 16.5 s, text 20 s, total 37 s), the triangle counts of both shots (deck 362 of 800, exterior 792 of 800) and the sound changes (louder waves over the deck shot, thunder crack at the strike with +3.0 dB, duck, groan at 8.0 s); keep the old rows as history. Add a republish row with the sizes and growth from 14.19. Update row G of the browser checklist with the new shots and sounds: deck shot for 6 s with rain, a hard cut, one bolt and one flash with the thunder crack, the groan as the ship goes down upright, waves and rain loops without a gap, the drone under the text; Chrome NOT VERIFIED, Firefox NOT VERIFIED (deferred by the user); mark neither as checked and state no browser result.
    - `docs/progress.md`: add a session entry "Spec: prologue-sound task 14 (change request built; real-browser check NOT VERIFIED)" with the goal, every decision of the design table, the peak bound and RMS estimate at the crack with the numbers of the design (thunder -2.75, waves -20.01, rain -25.61, sum -1.10 dBFS; RMS -16.7 dBFS), the deck-mix bound (+4.7 dBFS, not asserted) and why, the replaced tests by file and name, the whole-suite total from 14.17, the contact sheet path from 14.18, the pack scan, the sizes and growth, the publish result, and the NOT VERIFIED list (the two shots in one viewport, the hitch at the cut, the sound balance by ear, the photosensitivity of the flash plus the window flicker, the frame rate, Chrome and Firefox).
    - `docs/kiro-usage.md`: add one bullet: Kiro built task 14 of the prologue-sound spec (the 20 second deck shot, strike and upright sinking, `DeckMath`, `DeckShot`, the sound changes and the tests); Claude wrote no code for it unless a `ccr-` branch is recorded.
    - Run `git grep -n "she overturned"`; the only hits are the two history notes in `.kiro/specs/prologue/`. Match the existing line endings of each file and check `git diff` shows only the intended lines. Do not edit `README.md` or the steering files.
    - Lint: none (markdown). Run: the grep. Commit: `docs(prologue-sound): the 20 second opening shot, sound, sizes and row G`.
    - _Requirements: 20.3, 21.6_
  - [x] 14.22 Push `feature/prologue-sound` and fast-forward `gh-pages`
    - Run `git fetch origin`. Check `git merge-base --is-ancestor origin/main feature/prologue-sound`; if it fails, stop and report both tips (do not merge or reset). If `origin/feature/prologue-sound` exists, check `git merge-base --is-ancestor origin/feature/prologue-sound feature/prologue-sound`; if it fails, stop and report. Run `git push origin refs/heads/feature/prologue-sound:refs/heads/feature/prologue-sound` and confirm `git rev-parse --abbrev-ref feature/prologue-sound@{upstream}` prints `origin/feature/prologue-sound`.
    - For `gh-pages`: check `git merge-base --is-ancestor origin/gh-pages gh-pages` (a fast-forward); if it fails, stop and report both tips. Run `git push origin refs/heads/gh-pages:refs/heads/gh-pages`. Never run `git push` without a refspec, never push `main`, use no `--force`, no `--force-with-lease` and no `+` refspec, open no pull request, and push no other branch.
    - Add the push results (both tips before and after for each branch) and the final commit hash to the new `docs/progress.md` entry, commit it (`docs(prologue-sound): push result for task 14`) and push `feature/prologue-sound` again with the same explicit refspec. Report to the user: the final commit hash, the whole-suite test count, the contact sheet path, the sizes and growth, and every NOT VERIFIED item. If the sandbox blocks a push, report that and leave it to the Orchestrator.
    - Lint: none. Run: the git checks. Commit: as stated.
    - _Requirements: 21.5, 21.6_

- [x] 15. Change request 2: louder thunder, rain to the end, rougher sea, fade to black (Req 22 to 28)
  - Chrome check of commit `1a2d75e` led to four changes: thunder clearly louder, rain sound until the rain disappears, rougher waves while she goes down (picture and sound) and a fade to black before the text. Tasks 1 to 14 are history and are not edited. Each sub-task has its own commit, no `*` marker, and names the suites that must stay green. See `design.md`, section "Change request 2 (task 15)", for every number.
  - [x] 15.1 Baseline and the `1a2d75e` thunder measurement
    - Run `git fetch origin`, `git branch --show-current` (expect `feature/prologue-sound`) and `git status --porcelain` (empty, or stop and report). Run the whole suite once with the run recipe and record the total B15 (659 after task 14), 0 failures, 0 orphans. Delete the log and `game/reports/`.
    - Extract the thunder file of `1a2d75e` with `git show 1a2d75e:game/lost_souls/audio/prologue_thunder.ogg` into `%TEMP%\ps_design\old_thunder.ogg` (a temporary file outside the repo) and measure the RMS of the window 1.0 s to 3.5 s with the helpers of the script. Expect -23.63 dBFS (design); record the played value -23.13 dBFS (+3.0 dB gain, level 0.75). If it differs by more than 0.1 dB, stop and report.
    - Lint: none. Run: the whole suite. Commit: none.
    - _Requirements: 22.6_
  - [x] 15.2 Python helpers: `soft_limit`, `low_shelf`, window report, and the self-test
    - Edit `tools/audio/process_prologue_audio.py`. Add `soft_limit(x, k)` (`tanh(k * x / max|x|) / tanh(k)`), `low_shelf(x, sr, fc, gain_db)` (RBJ biquad, one pass through `scipy.signal.lfilter`) and `window_report(x, sr, windows)` (peak and RMS per `(start, end)` window). Add the constants `THUNDER_SOFT_K` 2.0, `THUNDER_CEILING_DB` -10.5, `THUNDER_WINDOW_RMS_MIN_DBFS` -24.13 and `THUNDER_WINDOWS` (0.0 to 0.95, 0.95 to 2.25, 2.25 to 6.0, 1.0 to 3.5).
    - Extend `--selftest`: `soft_limit` keeps the peak at most 1.0, is monotone and, after `gain_to_peak(-10.5)`, has a peak of -10.5 within 0.01 dB; `low_shelf` raises 50 Hz by 6 dB within 1 dB and 4 kHz by at most 0.5 dB. Keep every function under 40 lines and every line under 100 characters.
    - Lint: `python -m py_compile tools/audio/process_prologue_audio.py`. Run: `python tools/audio/process_prologue_audio.py --selftest` (exit 0).
    - Commit: `feat(prologue-sound): soft limiter and low shelf helpers`.
    - _Requirements: 23.1, 23.2, 23.4_
  - [x] 15.3 Recipes, `--check`, and the two files
    - Edit the same file. `make_thunder` drops the exponential decay and follows the recipe of the design (crack 1.0 s into the file, 5 ms fade-in, `soft_limit`, 1.0 s fade-out, `gain_to_peak(THUNDER_CEILING_DB)`, write, decode, trim once so the decoded peak is -10.5 within 0.05 dB). Add `make_surf` (the loudest 12 s window of `VistulaShort.mp3` with a 1 s RMS spread of at most 6 dB, `low_shelf` +6 dB at 250 Hz, `crossfade_loop(x, sr, 10.0, 1.0)`, `gain_to_rms` to the reference, `limit_peak(-1.0)`) and its `SPECS` row (loop, 10.0 s plus or minus 0.25). `--check`: the thunder rule becomes decoded peak within 0.1 dB of -10.5 and RMS 1.0 s to 3.5 s at least -24.13 dBFS; the surf follows the loop rules. The build prints the four thunder windows and the surf peak and RMS.
    - Run `python tools/audio/process_prologue_audio.py` and then `--check` (exit 0). Copy the report. Compare with the design: thunder decoded peak -10.5 plus or minus 0.1, RMS 1.0 s to 3.5 s at least -24.13 (prototype -20.43), surf RMS -20.06 plus or minus 1.5. Compute the played-RMS gain over `1a2d75e` (file window RMS + 6.0 + 0.0 - (-23.13)); it must be at least 5.0 dB, else change `THUNDER_SOFT_K` in this task and re-run. Compute the combined bound at 7.5 s from the measured numbers (design table: rain -14.63, waves -23.01, thunder = measured crack-window peak + 6.0) and confirm at most -1.0 dBFS. Record every measured window value for task 15.11.
    - Run `git diff --name-only -- game/lost_souls/audio` and confirm only `prologue_thunder.ogg` changed and `prologue_surf.ogg` is new; the Day 1 files, `audio_manager.gd` and the other four prologue files are unchanged. Confirm the two files together are at most 200,000 bytes.
    - Lint: `python -m py_compile`. Run: `--selftest`, the build, `--check`.
    - Commit: `feat(prologue-sound): louder thunder and the surf layer`. Stage the script and the two `.ogg` files.
    - _Requirements: 22.3, 22.6, 23.1 to 23.4, 23.7, 23.8_
  - [x] 15.4 Import the surf file, credits, and the file tests
    - Run the import recipe twice. Edit only `prologue_surf.ogg.import`: `loop=true`. Confirm `prologue_thunder.ogg.import` still says `loop=false` and no other `.import` changed. Run the import again.
    - Edit `game/lost_souls/audio/CREDITS.md`: add one row for `prologue_surf.ogg` (RandomMind, `https://opengameart.org/content/sea-and-river-wave-sounds (VistulaShort.mp3)`, CC0, modifications: loudest steady 12 s window, mono, +6 dB low shelf at 250 Hz, 1.0 s equal-power crossfade into a 10.0 s loop, normalised to the RMS of the Day 1 bed). In the thunder row change only the last sentence to "Thunder is 6.0 s with the crack 1.0 s in, a soft limiter and a 1.0 s fade-out"; keep the attribution text of Requirement 10.2 character for character. Match the CRLF endings.
    - Edit `game/tests/test_prologue_files.gd` and `game/tests/test_credits_coverage.gd` as the design table lists (rename `test_the_five_files_...` to `test_the_six_files_...`, add the surf row to `LOOPS` and `LENGTHS`, add the name to `PROLOGUE_FILES`).
    - Lint: formatter then linter on both tests. Run: `test_prologue_files.gd` and `test_credits_coverage.gd`.
    - Commit: `feat(prologue-sound): import and credit the surf layer`. Stage the `.import` files, `CREDITS.md` and the two tests.
    - _Requirements: 23.5, 23.6, 28.1_
  - [x] 15.5 `SinkingMath`: the rougher sea, the foam and `sea_mesh_height`
    - Edit `game/lost_souls/level/sinking_math.gd` as in "`SinkingMath` additions": the constants (`WAVE_AMPLITUDE_END_M`, `CREST_END`, `CAP_THRESHOLD_CALM`, `CAP_THRESHOLD_ROUGH`, `SEA_SIZE_M`, `SEA_CELLS`, `FOAM_LIFT_M`, `FOAM_SIZE_M`, `FOAM_Z_OUT_M`, `FOAM_Z_IN_M`), `FOAM_END_S` set to `UNDERWATER_S`, and the functions `sea_ramp`, `wave_amplitude`, `crest_sharpness`, `cap_threshold`, `crest_shape`, `wave_norm`, `wave_height` (now `wave_amplitude(t) * wave_norm`), `sea_mesh_height`, `foam_scale` and `foam_position`. Every function is pure and under 40 lines. `ship_transform`, `camera_pose` and the fog keys stay as they are.
    - Edit `game/tests/test_sinking_math.gd` (20 tests, the gdlint limit): the two replacements of the design table, one for one.
    - Lint: formatter then linter on both files. Run: `test_sinking_math.gd`, `test_sinking_camera_timing.gd`, `test_sinking_strike.gd`, `test_sinking_lightning.gd` (green; the rain fade changes in 15.6).
    - Commit: `feat(prologue-sound): SinkingMath rougher sea, foam and sea mesh height`.
    - _Requirements: 25.1, 25.2, 25.3, 25.6, 25.7, 25.9_
  - [x] 15.6 `SinkingMath`: the rain fade
    - Edit `sinking_math.gd`: add `RAIN_FADE_OUT_S` 0.3 and change `rain_strength(t)` to the fade of the design (fade-in, 1.0, linear fall ending at `UNDERWATER_S`, 0.0 from `UNDERWATER_S`). Update the comment above it.
    - Edit `game/tests/test_sinking_lightning.gd`: the two rain-strength tests as the design table lists (relations at `UNDERWATER_S - RAIN_FADE_OUT_S`, a value in (0, 1) between, 0.0 from `UNDERWATER_S`).
    - Lint: formatter then linter on both files. Run: `test_sinking_lightning.gd`, `test_sinking_math.gd`, `test_sinking_shot_weather.gd`, `test_prologue_shots.gd` (green).
    - Commit: `feat(prologue-sound): rain strength fades over one shared constant`.
    - _Requirements: 24.1, 24.5_
  - [x] 15.7 Write Group M: `game/tests/test_sea_rough.gd`
    - Create the suite (`FUZZER_SEED := 42`, `FUZZER_ITERATIONS := 500`) with the six tests of the design table: Property 26, Property 27, `test_sea_mesh_height_is_exact_at_the_nodes_and_between`, `test_constants_state_the_calm_and_rough_values` (0.8, 1.6, 0.0, 0.4, 1.0, 0.35, 8.0, 16.0, 16.5), `test_rain_strength_fades_over_the_shared_constant`, `test_foam_position_moves_inboard_while_she_settles`. Tag each property `# Feature: prologue-sound, Property N: <text>`.
    - Lint: formatter then linter. Run: this suite (6 tests, 0 failures, 0 orphans), `test_sinking_math.gd`.
    - Commit: `test(prologue-sound): the rougher sea (Group M)`.
    - _Requirements: 24.1, 25.1 to 25.3, 25.6, 25.7, 28.2_
  - [x] 15.8 `SinkingShot`: the sea shader, the uniforms and the foam
    - Edit `game/lost_souls/level/sinking_shot.gd` as in "`SinkingShot` changes": the shader (`crest`, `cap_threshold`, `shape`, vertex wave, fragment whitecap, no `TIME`), `_apply_sea(t)` called from `set_time` (the three uniforms on the sea material only), `_place_foam` with `FOAM_SIZE_M` and `foam_position`, `SEA_SIZE_M` and the subdivide count read from `SinkingMath`, and the accessors `sea_material()` and `foam_node(i)`. Do not add a mesh; the group table and the 792 total stay.
    - Edit `game/tests/test_sinking_shot.gd` (19 tests, one for one: the foam test) and `game/tests/test_sinking_shot_weather.gd` (add the three Group M2 tests; 13 tests).
    - Lint: formatter then linter on every edited file. Run: `test_sinking_shot.gd`, `test_sinking_shot_weather.gd`, `test_sinking_sea_underside.gd`, `test_sinking_camera_timing.gd`, `test_sea_rough.gd`, `test_deck_shot.gd` (green).
    - Commit: `feat(prologue-sound): rougher sea shader and washing foam in the sinking shot`.
    - _Requirements: 25.4, 25.5, 25.6, 25.7, 25.8, 25.9, 28.2_
  - [x] 15.9 `PrologueInfo`: the fade constants and functions, with their tests
    - Edit `game/lost_souls/ui/prologue_info.gd`: `FADE_START_S`, `FADE_END_S`, `fade_alpha(elapsed)` and `shot_visible_at(elapsed)` as in the design. Update the header comment with the fade.
    - Edit `game/tests/test_prologue_info.gd` (12 tests): add Property 28, `test_fade_constants_state_the_request` and `test_fade_is_pure_and_clamped` (15 tests). Keep every existing assertion.
    - Lint: formatter then linter on both files. Run: `test_prologue_info.gd`, `test_prologue_properties.gd`, `test_prologue_flow.gd`.
    - Commit: `feat(prologue-sound): PrologueInfo fade to black`.
    - _Requirements: 27.1, 27.2_
  - [x] 15.10 `Prologue`: the black overlay, the hidden shot, and the flow tests
    - Edit `game/lost_souls/ui/prologue.gd` as in "`PrologueInfo` and `Prologue` (fade)": `_fade_black` built in `_build_viewport()`, set in `_update_visuals()`, the viewport hidden and the shot and fog calls skipped from `FADE_END_S`, freed in `_free_shot()`, accessors `fade_black()` and `shot_visible()`. No `Tween`, no `Timer`, no animation node. Keep every function under 40 lines.
    - Create `game/tests/test_prologue_fade_flow.gd` (extends `res://tests/prologue_flow_base.gd`) with the four Group O tests.
    - Lint: formatter then linter. Run: `test_prologue_fade_flow.gd`, `test_prologue_shots.gd`, `test_prologue_flow.gd`, `test_prologue_flow_view.gd`, `test_prologue_gating.gd`, `test_prologue_gating_view.gd`, `test_prologue_layout.gd`, `test_prologue_forbidden_names.gd`, `test_day_line.gd`, `test_prologue_sound_flow.gd` (green). Add a row to the design table for any literal that a run shows is a time of the old picture.
    - Commit: `feat(prologue-sound): fade the underwater shot to black before the text`.
    - _Requirements: 27.3 to 27.8, 28.2_
  - [x] 15.11 `PrologueSound`: thunder, duck, rain, waves and surf
    - Edit `game/lost_souls/audio/prologue_sound.gd` as in "`PrologueSound` after the change": the new constants and the measured file values from 15.3 (the design numbers are the prototype), `CUE_SURF` in `LOOP_CUES`, the rules of the level table (rain from `SinkingMath.rain_strength`, waves ramp, surf), the three thunder windows in `peak_bound_dbfs` and `rms_estimate_dbfs`, `RAIN_EXTERIOR` removed. Update the file comments (remove the "was 1.0" and "-3 dB" text). Keep every function under 40 lines.
    - Edit `game/tests/test_prologue_sound.gd` (17 tests, limit 20): the five replacements of the design table, one for one. Edit `game/tests/test_prologue_audio.gd` (`LEVEL_CUES` gains `&"surf"`).
    - Lint: formatter then linter on every edited file. Run: `test_prologue_sound.gd`, `test_prologue_audio.gd`, `test_prologue_files.gd` (green; the `PrologueAudio` table row comes in 15.12, so a cue-table test may need the row first: if `test_prologue_audio.gd` fails only on the missing surf row, say so in the commit message).
    - Commit: `feat(prologue-sound): louder thunder, deeper duck, rain to the end, rougher waves`.
    - _Requirements: 22.1, 22.2, 22.4, 22.5, 24.2 to 24.6, 26.1 to 26.3, 26.6_
  - [x] 15.12 `PrologueAudio`: the surf player
    - Edit `game/lost_souls/audio/prologue_audio.gd`: one `CUE_TABLE` row for `&"surf"` (name `Surf`, `prologue_surf.ogg`, bus `Ambience`, loop true). Nothing else changes; no bus or effect call. Add `test_surf_player_loops_on_the_ambience_bus_and_stops_after_the_dive` to `test_prologue_audio.gd`.
    - Lint: formatter then linter on both files. Run: `test_prologue_audio.gd`, `test_prologue_sound.gd`, `test_prologue_sound_flow.gd`, `test_prologue_files.gd`, `test_audio_hull_groan.gd` (green).
    - Commit: `feat(prologue-sound): PrologueAudio plays the surf layer`.
    - _Requirements: 26.4, 26.5, 22.1_
  - [x] 15.13 Write Group N: `game/tests/test_prologue_sound_storm.gd`
    - Create the suite (`FUZZER_SEED := 42`, `FUZZER_ITERATIONS := 500`) with the nine tests of the design table (Properties 23, 24 and 25 plus the six named tests). The combined-bound test reads the bus volumes of `Master`, `Ambience` and `SFX` with `AudioServer.get_bus_volume_db` and prints the bound at 7.5 s in its failure message; `OLD_PLAYED_RMS_DBFS` is the constant -23.13 with a comment naming commit `1a2d75e`.
    - Lint: formatter then linter. Run: this suite (9 tests, 0 failures, 0 orphans), `test_prologue_sound.gd`.
    - Commit: `test(prologue-sound): thunder, rain and wave levels (Group N)`.
    - _Requirements: 22.1 to 22.6, 24.2 to 24.5, 26.1 to 26.3, 28.2_
  - [x] 15.14 Run the whole suite
    - Run the whole suite with the run recipe. Expect B15 plus 26 new tests, 0 failures, 0 orphans; read the log in full. For a failure not named in the design table: read the test, confirm the cause is a time or level of the old values, fix it by reading the new constants (never by loosening an assertion), add a row to the design table and commit it as `test(prologue-sound): fix <file> for change request 2`; any other cause: stop and report. Delete the log and `game/reports/`.
    - Run `git diff origin/main --name-only -- game/addons game/lost_souls/audio/audio_manager.gd game/lost_souls/audio/audio_logic.gd game/default_bus_layout.tres`; it must be empty. Run `git status --porcelain`; it must be empty.
    - Lint: none. Run: the whole suite. Commit: none unless a fix was needed.
    - _Requirements: 28.1, 28.2_
  - [x] 15.15 Contact-sheet render (windowed, outside the repo)
    - Copy `%TEMP%\prologue_contact\contact.gd` to `%TEMP%\prologue_contact2\contact.gd` and extend it as in "Windowed contact sheet (task 15)": 21 frames, the fade multiplied on 18.0, 18.75 and 19.5 s, a raw render at 19.9 s and a black frame at 20.0 s. Check `python -c "import PIL, numpy"` first.
    - Run from the repo root with the console Godot, a visible window and the real renderer: `& $env:GODOT_BIN --path game --rendering-driver opengl3 --resolution 640x480 --script "$env:TEMP\prologue_contact2\contact.gd"`. Never pass `--headless`; run no other Godot instance; redirect the output to a log in `cmd` and read it with the file reader.
    - Report the full path of `contact_sheet.png`, the 21 file names and the mean luminance of each frame; check numerically that luminance(18.75) is about half of the raw render, and luminance(19.5) and luminance(20.0) are 0. Say nothing about whether the frames look good. No PNG is copied into the repo. Run `git status --porcelain`; it must be empty.
    - Lint: none. Run: the render. Commit: none.
    - _Requirements: 28.3_
  - [x] 15.16 Export, scan the pack and check the budgets
    - Run `tools/export_web.ps1` with `GODOT_PATH` set to the console Godot 4.7.2 (see `docs/web-build.md`). Expect exit 0, no forbidden fragment in the pack scan, and the budgets holding (total 50 MB, `index.pck` 8 MB, zip 15 MB provisional).
    - Search `build/web/index.pck` for `prologue_surf` and `prologue_thunder`; if one is absent, stop and report. Record `index.pck`, `build/web/` and the zip sizes and the growth against the last publication (pck 878,316 B, total 40,727,693 B, zip 10,882,699 B) in bytes and percent.
    - Run `git status --porcelain`; the export must leave no tracked change.
    - Lint: none. Run: the export script. Commit: none unless an `.import` or `.uid` changed (then `chore(prologue-sound): refresh import state`).
    - _Requirements: 23.7, 28.4_
  - [x] 15.17 Publish from a clean tree (the Orchestrator)
    - Run `git add -- game/addons game/lost_souls game/tests .kiro tools` and commit anything staged (`chore(prologue-sound): refresh import state`). Run `git status --porcelain`; it must be empty or stop. Run `tools/publish_web.ps1 -DryRun`.
    - The Orchestrator runs `tools/publish_web.ps1` from that clean tree and confirms one new `gh-pages` commit labelled `Publish web build from <short hash>` with no `-dirty` suffix. The Agent does not run the script and does not edit `gh-pages` by hand. If the sandbox blocks the publish, report that and leave it to the Orchestrator.
    - Lint: none. Run: the dry run. Commit: none.
    - _Requirements: 28.5_
  - [x] 15.18 Docs, including `docs/progress.md`
    - `docs/web-build.md`: add a republish row (sizes and growth from 15.16) and update row G of the browser checklist for the new sounds and pictures (thunder crack loudness, rain until the picture ends, rougher waves and white water over the decks, fade to black before the text, the drone through the fade). Chrome NOT VERIFIED, Firefox NOT VERIFIED (deferred by the user); mark neither as checked.
    - `docs/progress.md`: add a session entry "Spec: prologue-sound task 15 (change request 2 built; real-browser check NOT VERIFIED)" with the goal, the decisions of the design table, the thunder arithmetic with the measured numbers (file peak, played peak, bound at 7.5 s, played RMS gain over `1a2d75e`), the decision that the Peak_Bound is asserted only before 8.0 s with the unasserted maximum, the rain fade decision (deck level until 16.2 s), the replaced tests by file and name, the whole-suite total from 15.14, the contact sheet path and luminances from 15.15, the pack scan, the sizes and growth, the publish result and the NOT VERIFIED list (loudness balance by ear, the `tanh` distortion by ear, the look of the whitecaps and the foam, the camera crossing the rougher sea, the fade in the browser, the frame rate, Chrome and Firefox).
    - `docs/kiro-usage.md`: add one bullet: Kiro built task 15 of the prologue-sound spec (louder thunder and surf file, rain to the end, rougher sea and foam, fade to black, and the tests); Claude wrote no code for it unless a `ccr-` branch is recorded.
    - Match the existing line endings; check `git diff` shows only the intended lines. Do not edit `README.md`, `product.md` or the steering files. Run `git grep -n "@"` over the three docs diffs and confirm no email address was added.
    - Lint: none (markdown). Run: the checks above. Commit: `docs(prologue-sound): change request 2, sizes and row G`.
    - _Requirements: 28.6, 28.7_
  - [x] 15.19 Push `feature/prologue-sound` and fast-forward `gh-pages`
    - Run `git fetch origin`. Check `git merge-base --is-ancestor origin/main feature/prologue-sound`; if it fails, stop and report both tips (no merge, no reset). If `origin/feature/prologue-sound` exists, check `git merge-base --is-ancestor origin/feature/prologue-sound feature/prologue-sound`; if it fails, stop and report. Run `git push origin refs/heads/feature/prologue-sound:refs/heads/feature/prologue-sound`.
    - For `gh-pages`: check `git merge-base --is-ancestor origin/gh-pages gh-pages` (a fast-forward); if it fails, stop and report both tips. Run `git push origin refs/heads/gh-pages:refs/heads/gh-pages`. Never run `git push` without a refspec, never push `main`, use no `--force`, no `--force-with-lease` and no `+` refspec, open no pull request, and push no other branch.
    - Add the push results (tips before and after for each branch) and the final commit hash to the new `docs/progress.md` entry, commit it (`docs(prologue-sound): push result for task 15`) and push `feature/prologue-sound` again with the same explicit refspec. Report to the user: the final commit hash, the whole-suite test count, the Peak_Bound at 7.5 s, the thunder gain over `1a2d75e` in dB, the contact sheet path, the sizes and growth, and every NOT VERIFIED item. If the sandbox blocks a push, report that and leave it to the Orchestrator.
    - Lint: none. Run: the git checks. Commit: as stated.
    - _Requirements: 28.5, 28.6_

- [x] 16. Change request 3: swells that engulf the ship (Req 29 to 36)
  - A Chrome check of commit `e55eefd` found the sea far too calm from 8 s to 16 s. The exterior shot gets big swells on a view-aligned grid, a wavy horizon, a height tint, three Breakers with Wash, Hull_Spray, and a Final_Surge that closes over her before `UNDERWATER_S`. The deck shot and the sound do not change. Tasks 1 to 15 are history and are not edited. Each sub-task has its own commit, no `*` marker, and names the suites that must stay green. See `design.md`, section "Change request 3 (task 16)", for every number, name and replaced test.
  - All the conventions of the plan header apply (tabs, static typing, functions under 40 lines, the lint, run and import recipes, one Godot at a time, stage named paths only). Headless helper scripts end with `quit()`, never use `-d`, live in `%TEMP%` and are deleted after use.
  - [x] 16.1 Baseline, the deck fixture and Group T (before any game change)
    - Run `git fetch origin`, `git branch --show-current` (expect `feature/prologue-sound`), `git status --porcelain` (empty, or stop and report) and `git diff --quiet e55eefd -- game` (no game change since `e55eefd`, or stop and report). Run the whole suite once and record the total B16, 0 failures, 0 orphans. Delete the log and `game/reports/`.
    - Create `game/tests/export_deck_fixture.gd` as in "Deck shot unchanged" (`extends SceneTree`, ends with `quit()`). Run it with `& $env:GODOT_BIN --headless --path game --script res://tests/export_deck_fixture.gd`. It writes `game/tests/fixtures/deck_shot_e55eefd.json` and `game/tests/fixtures/sea_shader_e55eefd.txt`.
    - Create `game/tests/test_deck_unchanged.gd` with the two Group T tests. Run the import recipe twice for the `.uid` files.
    - Lint: formatter then linter on both scripts. Run: `test_deck_unchanged.gd` (2 tests), `test_deck_shot.gd`.
    - Commit: `test(prologue-sound): record the e55eefd deck shot as a fixture (Group T)`. Stage the two scripts, their `.uid` files and the two fixtures.
    - _Requirements: 30.1, 30.2, 30.3, 36.1_
  - [x] 16.2 `SinkingMath`: the swell, the grid, `sea_mesh_height`, the tint and the waviness
    - Edit `game/lost_souls/level/sinking_math.gd` as in "`SinkingMath` additions and changes": the swell, grid, deck-height and tint constants; `CREST_END` 0.6; remove `WAVE_AMPLITUDE_END_M` and `SEA_CELLS`; the functions `swell_ramp`, the new `wave_amplitude`, `crest_sharpness`, `wave_norm` and `wave_height`, `sea_ac`, `sea_xz`, `sea_node_height` (Swell only in this task; Breakers and surge arrive in 16.4), `sea_mesh_height` with the `u + v = 1` split, `sea_tint`, `horizon_waviness` and `main_deck_y`. Keep `sea_ramp`, `cap_threshold`, `cap_speck`, `is_whitecap`, `foam_scale`, `foam_position`, `ship_transform`, `camera_pose` and the fog keys as they are.
    - `sinking_shot.gd` still reads `SinkingMath.SEA_CELLS` until 16.8. In this task, set `SinkingShot.SEA_SUBDIVIDE` to the literal 5 with a comment that 16.8 replaces it, so that the scene still parses.
    - Edit `game/tests/test_sea_rough.gd` one for one as the design table lists: Property 31 replaces Property 26 in place, Property 33 (first half) replaces `test_sea_mesh_height_is_exact_at_the_nodes_and_between` in place, and the constants test reads 3.6, 0.6 and 12.0. 7 tests.
    - Lint: formatter then linter on both files. Run: `test_sea_rough.gd`, `test_sinking_math.gd`, `test_sinking_camera_timing.gd`, `test_sinking_strike.gd`, `test_sinking_lightning.gd`, `test_prologue_sound_storm.gd`, `test_deck_unchanged.gd`. `test_sinking_shot*.gd` are not expected green until 16.9, except that they must still parse.
    - Commit: `feat(prologue-sound): exterior swell on a view-aligned grid in SinkingMath`.
    - _Requirements: 29.1, 29.2, 29.3, 29.4, 29.6, 29.7, 29.12_
  - [x] 16.3 Write Group P: `game/tests/test_sea_swell.gd`
    - Create the suite (`FUZZER_SEED := 42`, `FUZZER_ITERATIONS := 500`) with the six Group P tests (Properties 32 and 34 and the four named tests). Tag each property.
    - `test_plane_mesh_split_matches_the_mirror` builds a `PlaneMesh` (1 by 1, subdivide 13 and 5) without a scene, maps every vertex with `round((x + 0.5) * 14)` and `round((z + 0.5) * 6)`, and compares the interpolation over each real index triangle with `sea_mesh_height` at the centroid within 1e-5.
    - `test_camera_stays_a_metre_above_the_sea` walks the Sample_Clock from `CUT_S` to `SINK_END_S`.
    - Lint: formatter then linter. Run: this suite (0 failures, 0 orphans), `test_sea_rough.gd`.
    - Commit: `test(prologue-sound): swells, waviness, tint and the grid mirror (Group P)`.
    - _Requirements: 29.3, 29.4, 29.5, 29.6, 29.7, 29.11, 36.1, 36.2_
  - [x] 16.4 `SinkingMath`: Breakers, Wash, Hull_Spray, the Final_Surge, foam cells and the hiding helpers
    - Edit `sinking_math.gd`: the Breaker, Wash, spray, surge and foam constants; `breaker_life`, `breaker_centre_a`, `breaker_height`, `breaker_crest_y`, `breaker_quad_transform`, `wash_life`, `wash_quad_transform`, `spray_burst_scale`, `spray_burst_position`, `surge_height`, `foam_hash`, `foam_cell_on`, `sight_clearance`, `lower_half_point`, `hull_top_corners`; `sea_node_height` now adds `breaker_height` and `surge_height`. Keep every function pure and under 40 lines. Stay under the gdlint limits (1000 lines, 20 public methods): if the class would pass 20 public methods, move the Breaker, Wash and spray functions into a new pure class `game/lost_souls/level/sea_storm_math.gd` (`class_name SeaStormMath`, `extends RefCounted`), record the move in the design and run the import recipe twice for its `.uid`.
    - Lint: formatter then linter. Run: `test_sea_swell.gd`, `test_sea_rough.gd`, `test_sinking_math.gd`, `test_sinking_camera_timing.gd`.
    - Commit: `feat(prologue-sound): breakers, wash, hull spray, final surge and the hiding helpers`.
    - _Requirements: 31.1, 31.2, 31.3, 31.5, 31.6, 31.7, 31.9, 32.1, 32.2, 33.4, 33.5_
  - [x] 16.5 Write Group Q: `game/tests/test_sea_breakers.gd`
    - Create the suite (seed 42, 500 iterations) with the seven Group Q tests (Properties 35 to 39, `test_break_hits_start_near_10_s_and_end_before_the_dive`, `test_breakers_reach_across_the_deck`). Tag each property.
    - Lint: formatter then linter. Run: this suite, `test_sea_swell.gd`.
    - Commit: `test(prologue-sound): breakers, wash, foam cells and spray (Group Q)`.
    - _Requirements: 31.1, 31.2, 31.3, 31.5, 31.7, 31.8, 31.9, 32.1, 32.2, 33.4, 36.1, 36.2_
  - [x] 16.6 Write Group R: `game/tests/test_sinking_engulf.gd`, and tune if it fails
    - Create the suite with the four Group R tests. They walk the Sample_Clock and read only `SinkingMath`. The guard test puts a point below a line with a known wall height through a stub, or uses a time where the sea is known flat, and shows both outcomes.
    - If `test_crests_hide_and_show_the_lower_half_from_11_s` or `test_last_crest_closes_over_her_before_the_dive` fails, tune only the knobs the design names (`SWELL_K`, `SWELL_W`, `SWELL_AMPLITUDE_END_M`, `BREAK_HEIGHT_M`, `SURGE_*`) in `sinking_math.gd`, re-run Groups P, Q and R, and put the measured values (hidden fraction, state changes, `t_close`, camera clearance, waviness at 8 and 16 s) in the "Camera, hull and crest geometry" table of the design. Never change a threshold of the test.
    - Lint: formatter then linter. Run: this suite, `test_sea_swell.gd`, `test_sea_breakers.gd`, `test_sea_rough.gd`.
    - Commit: `test(prologue-sound): the crests hide the hull and close over her (Group R)` (with the tuned constants and design rows if any).
    - _Requirements: 33.1, 33.2, 33.3, 33.5, 36.1_
  - [x] 16.7 `SinkingShot`: free the triangles (632)
    - Edit `game/lost_souls/level/sinking_shot.gd`: funnel and column `rings = 0`; camera-side windows only (5 per deck); one cliff box per stack (old full height, `CLIFF_BASE_COLOR`), removing `CLIFF_TOP_COLOR`, `_upper_transform`, `_upper_size` and `CLIFF_COUNT`; `VILLAGE_COUNT` 8 and `VILLAGE_PER_STACK` [2, 2, 2, 2] on the top edge of each box. No other change.
    - Edit `test_sinking_shot.gd` (the table at 632, the city, windows, cliffs, village and funnel rows of the design table) and `test_sinking_shot_weather.gd` (`test_rain_adds_no_triangle` and the exterior total at 632, 13 groups), one for one.
    - Lint: formatter then linter on every edited file. Run: `test_sinking_shot.gd`, `test_sinking_shot_weather.gd`, `test_sinking_sea_underside.gd`, `test_prologue_shots.gd`, `test_deck_unchanged.gd`.
    - Commit: `feat(prologue-sound): free exterior triangles the camera does not see`.
    - _Requirements: 34.1, 34.3, 34.4, 34.5, 34.6_
  - [x] 16.8 `SinkingShot`: the Exterior_Sea_Shader, the Sea_Grid and no horizon quad (726)
    - Edit `sinking_shot.gd` as in "`SinkingShot` changes": `EXTERIOR_SEA_TEMPLATE`, `exterior_sea_code()`, `_build_water()` with the 1 by 1 `PlaneMesh` (subdivide 13 and 5) and the `custom_aabb`, the horizon quad removed, `_apply_sea(t)` with the seven uniforms, `SEA_SUBDIVIDE` removed. `SEA_SHADER_CODE` stays byte for byte (`test_deck_unchanged.gd` proves it).
    - Edit, one for one: `test_sinking_shot.gd` (the table at 726; the material, sea-plane, shader-uniform and environment rows), `test_sinking_shot_weather.gd` (the uniforms test and the totals at 726), `test_sinking_sea_underside.gd` (both rows).
    - Lint: formatter then linter on every edited file. Run: `test_sinking_shot.gd`, `test_sinking_shot_weather.gd`, `test_sinking_sea_underside.gd`, `test_prologue_fade_flow.gd`, `test_prologue_shots.gd`, `test_sea_swell.gd`, `test_deck_unchanged.gd`, `test_deck_shot.gd`.
    - Commit: `feat(prologue-sound): view-aligned exterior sea with its own shader`.
    - _Requirements: 29.5, 29.7, 29.8, 29.9, 29.10, 30.1, 34.6_
  - [x] 16.9 `SinkingShot`: the Foam_Shader, Breakers, Wash and Hull_Spray, and Group S (786)
    - Edit `sinking_shot.gd`: `FOAM_SHADER_CODE` (formatted from `SinkingMath`), one material per foam group with its coverage, the foam `MultiMesh` on the Foam_Shader, `_build_breakers`, `_build_wash`, `_build_hull_spray`, the three `_place_*` functions through one helper called from `set_time`, hidden from `UNDERWATER_S`, and `triangle_counts()` with sixteen groups.
    - Edit, one for one: `test_sinking_shot.gd` (the table at 786, 16 groups; the material test now includes the foam shader) and `test_sinking_shot_weather.gd` (786, 16 groups). Create `game/tests/test_sinking_shot_sea.gd` with the seven Group S tests.
    - Lint: formatter then linter on every edited file. Run: `test_sinking_shot.gd`, `test_sinking_shot_weather.gd`, `test_sinking_shot_sea.gd`, `test_sinking_sea_underside.gd`, `test_prologue_shots.gd`, `test_prologue_sound_flow.gd`, `test_prologue_fade_flow.gd`, `test_deck_unchanged.gd`.
    - Commit: `feat(prologue-sound): breaking waves, wash and hull spray in fine foam`.
    - _Requirements: 31.4, 31.7, 31.8, 32.3, 34.1, 34.2, 34.6, 36.1_
  - [x] 16.10 Run the whole suite and check the scope
    - Run the whole suite. Expect B16 plus 26 new tests, 0 failures, 0 orphans; read the log in full. For a failure not in the design table: read the test; if the cause is an old sea, cliff, window, village or total value, fix it by reading the new constants (never by loosening), add a row to the design table and commit `test(prologue-sound): fix <file> for change request 3`; any other cause: stop and report. Delete the log and `game/reports/`.
    - Run `git diff --quiet e55eefd -- game/lost_souls/level/deck_shot.gd game/lost_souls/level/deck_shot.tscn game/lost_souls/level/deck_math.gd game/lost_souls/level/rain_layer.gd game/lost_souls/audio tools/audio game/tests/fixtures/prologue_mix_levels.json game/addons` (exit 0, or stop and report). Run `git status --porcelain` (empty).
    - Lint: none. Run: the whole suite. Commit: none unless a fix was needed.
    - _Requirements: 30.2, 34.6, 35.1, 35.3, 36.1, 36.7_
  - [x] 16.11 Contact-sheet render (windowed, fog per frame, outside the repo)
    - Copy `%TEMP%\prologue_contact\contact.gd` to `%TEMP%\prologue_contact3\contact.gd` and set the 14 frames of "Windowed contact sheet (task 16)": 6.0, 7.5, 8, 9, 10, 11, 12, 13, 14, 15, 15.5, 16, 16.5, 18.0 s. Keep `_drive(t)`, which sets the PS1 fog for every frame before the capture. Add the `SinkingMath` numbers per frame to `report.txt`. Check `python -c "import PIL, numpy"` first if the sheet script uses them.
    - Run from the repo root with a visible window: `& $env:GODOT_BIN --path game --rendering-driver opengl3 --resolution 640x480 --script "$env:TEMP\prologue_contact3\contact.gd"`. Never `--headless`, never `-d`, no other Godot instance; redirect the output to a log in `cmd` and read it with the file reader.
    - Report the full path of `contact_sheet.png`, the 14 file names, the mean luminance of each frame and the `SinkingMath` numbers. Say nothing about how the frames look. Copy no PNG into the repo. `git status --porcelain` must be empty.
    - Lint: none. Run: the render. Commit: none.
    - _Requirements: 36.3_
  - [x] 16.12 Re-run `tools/audio/mix_prologue.py`
    - Run `C:\Users\lophiiformes\AppData\Local\Programs\Python\Python312\python.exe tools/audio/mix_prologue.py` from the repo root, without `--write`. Expect exit 0 and a worst case of -1.36 dBFS (sample) at or below `MIX_PEAK_DBFS` -1.34 and the -1.0 limit. If the result differs from task 15 by more than 0.01 dB, stop and report (no audio input changed). Run `git status --porcelain` (empty).
    - Lint: none. Run: the script. Commit: none.
    - _Requirements: 35.3, 35.4_
  - [x] 16.13 Export, scan the pack and check the budgets
    - Run `tools/export_web.ps1` with `GODOT_PATH` set to the console Godot 4.7.2. Expect exit 0, no forbidden fragment in the pack scan and the budgets holding (total 50 MB, `index.pck` 8 MB, zip 15 MB provisional). Record `index.pck`, `build/web/` and zip sizes in bytes and the growth against the previous publication (pck 985,800 bytes, total 38.94 MB, zip 10.47 MB) in bytes or MB and percent.
    - Run `git status --porcelain`; the export must leave no tracked change.
    - Lint: none. Run: the export script. Commit: none unless an `.import` or `.uid` changed (then `chore(prologue-sound): refresh import state`).
    - _Requirements: 36.4_
  - [x] 16.14 Publish from a clean tree (the Orchestrator)
    - Run `git status --porcelain`; it must be empty or stop. Run `tools/publish_web.ps1 -DryRun`.
    - The Orchestrator runs `tools/publish_web.ps1` from that clean tree and confirms one new `gh-pages` commit labelled `Publish web build from <short hash>` with no `-dirty` suffix. The Agent does not run the script and does not edit `gh-pages` by hand. If the sandbox blocks the publish, report that and leave it to the Orchestrator.
    - Lint: none. Run: the dry run. Commit: none.
    - _Requirements: 36.5_
  - [x] 16.15 Docs, including `docs/progress.md`
    - `docs/web-build.md`: a republish row (sizes and growth from 16.13), and row G of the browser checklist for the new sea (swells and a wavy horizon from 8 s, the hull hidden and shown by crests from about 11 s, three breaking waves with fine foam at about 10.5, 12.5 and 14.5 s, spray up the hull, the last crest over her before 16.5 s, the deck shot unchanged, the frame rate). Chrome NOT VERIFIED; Firefox NOT VERIFIED (deferred by the user, not tested yet). Mark neither as checked.
    - `docs/progress.md`: a session entry "Spec: prologue-sound task 16 (change request 3 built; real-browser check NOT VERIFIED)" with the goal, the decisions table, the measured groups and the visibility table, the budget table (792 to 786), the hiding numbers from 16.6, the waviness numbers, the crash decision and its measurement, the replaced tests by file and name, the whole-suite total from 16.10, the contact sheet path and numbers from 16.11, the mix result from 16.12, the pack scan, sizes and growth, the publish result, and the NOT VERIFIED list (the look of the swells, breakers and foam, the frame rate, Chrome and Firefox).
    - `docs/kiro-usage.md`: one bullet: Kiro built task 16 of the prologue-sound spec (swells, breakers, wash, spray, the triangle frees, and the tests); Claude wrote no code for it unless a `ccr-` branch is recorded.
    - Match the existing line endings; check that `git diff` shows only the intended lines. Do not edit `README.md`, `product.md` or the steering files. Run `git grep -n "@"` over the three docs diffs and confirm no email address was added.
    - Lint: none (markdown). Run: the checks above. Commit: `docs(prologue-sound): change request 3, sizes and row G`.
    - _Requirements: 36.6, 36.7_
  - [x] 16.16 Push `feature/prologue-sound` and fast-forward `gh-pages`
    - Run `git fetch origin`. Check `git merge-base --is-ancestor origin/main feature/prologue-sound` and, if `origin/feature/prologue-sound` exists, `git merge-base --is-ancestor origin/feature/prologue-sound feature/prologue-sound`; if either fails, stop and report both tips. Run `git push origin refs/heads/feature/prologue-sound:refs/heads/feature/prologue-sound`.
    - For `gh-pages`: check `git merge-base --is-ancestor origin/gh-pages gh-pages`; if it fails, stop and report both tips. Run `git push origin refs/heads/gh-pages:refs/heads/gh-pages`. Never run `git push` without a refspec, never push `main`, no `--force`, no `--force-with-lease`, no `+` refspec, no pull request, no other branch.
    - Add the push results (tips before and after for each branch) and the final commit hash to the task 16 entry of `docs/progress.md`, commit it (`docs(prologue-sound): push result for task 16`) and push `feature/prologue-sound` again with the same refspec. Report to the user: the final commit hash, the whole-suite test count, the triangle total, the hiding numbers, the contact sheet path, the mix peak, the sizes and growth, and every NOT VERIFIED item. If the sandbox blocks a push, report that and leave it to the Orchestrator.
    - Lint: none. Run: the git checks. Commit: as stated.
    - _Requirements: 36.5, 36.6_

- [x] 17. Docs: correct the repository history claim
  - Docs only. No commit history rewrite. The root README must say that the repository was created during the hackathon and that the first commit brought in work begun earlier in the hackathon.
  - [x] 17.1 Correct the README History section and the three repeated claims
    - Replace the body of the History section in the root `README.md` with exactly: "This repository was created on 13 November 2026, during the hackathon. Everything in it was made during the hackathon. The first commit (2c168bb) brought in work begun earlier in the hackathon, before the repository was set up: the Kiro brief, docs.md, the PS1 surface shaders and ps1_math.gd (the shaders and ps1_math.gd were written by Claude, see docs/kiro-usage.md). Everything else was built in this repository afterwards."
    - Reword the three repeated claims to say: "the root README states that the repository was created during the hackathon and that the first commit brought in work begun earlier in the hackathon". The three places are `.kiro/steering/hackathon.md` line 12, `kiro-brief.md` line 251 and `.kiro/specs/web-export-and-addon-release/requirements.md` line 504.
    - Search the repository (for example `git grep -n -i "existed before"` and close variants) for any other wording that means the same claim and reword it the same way. `game/tests/test_deck_shot.gd` line 10 means something else and stays unchanged.
    - Match the existing line endings of each file. Check that `git diff` shows only the intended lines.
    - Lint: none (markdown). Run: the checks above. Commit: one commit, stage named paths only.
    - _Requirements: 14.1_
  - [x] 17.2 Run the whole suite
    - Run the whole suite with the run recipe. Expect the same total and 0 failures, 0 orphans as before this task. Delete the log and `game/reports/`.
    - Lint: none. Run: the whole suite. Commit: none (nothing changes).
    - _Requirements: 11.8_
  - [x] 17.3 Update `docs/progress.md`
    - Add a session entry for task 17: the wording change, the files touched, the search result for other "existed before" wording, and the whole-suite result from 17.2. Match the existing line endings.
    - Lint: none. Run: `git diff` shows only the intended lines. Commit: `docs(prologue-sound): correct the repository history claim`.
    - _Requirements: 11.8_
  - [x] 17.4 Push `feature/prologue-sound` only
    - Run `git fetch origin`. Check `git merge-base --is-ancestor origin/feature/prologue-sound feature/prologue-sound` if the remote branch exists; if it fails, stop and report both tips. Run `git push origin refs/heads/feature/prologue-sound:refs/heads/feature/prologue-sound`.
    - No `gh-pages` publish (docs only). Never push `main`, no `--force`, no `+` refspec, no pull request.
    - Lint: none. Run: the git checks. Commit: none.
    - _Requirements: 14.1_

- [x] 18. Release: v1.0.0 on main
  - [x] 18.1 Run the whole suite on main (f61761d), with game/ identical to a1e8a76
    - Check out `main` at `f61761d` (PR #19 merged). Run `git diff a1e8a76 f61761d --name-only -- game`; it must be empty, otherwise stop and report.
    - Run the whole suite with the run recipe. Record the total, failures and orphans; expect 0 failures and 0 orphans. Delete the log and `game/reports/`.
    - Lint: none. Run: the whole suite. Commit: none.
    - _Requirements: 11.8_
  - [x] 18.2 Tag v1.0.0 on f61761d and push the tag (the Orchestrator)
    - Only the Orchestrator creates and pushes the tag. Run `git fetch --tags origin`; if `v1.0.0` already exists locally or on the remote, stop and report. Never move an existing tag.
    - Run `git tag -a v1.0.0 f61761d -m "v1.0.0"` and `git push origin refs/tags/v1.0.0:refs/tags/v1.0.0`. Never force, no `+` refspec, never push `main`.
    - Lint: none. Run: `git rev-parse v1.0.0^{commit}` must print the full hash of f61761d. Commit: none.
    - _Requirements: 14.1_
  - [x] 18.3 Add the docs/progress.md entry for the merge and the tag, through a PR
    - Create a new branch from `main` (never commit on `main`, never push `main`). Add a session entry to `docs/progress.md` for the merge of PR #19 at f61761d, the 18.1 suite result and the `v1.0.0` tag. Match the existing line endings.
    - Stage `docs/progress.md` only, commit, push the new branch with an explicit refspec, and open a pull request into `main`. Never force.
    - Lint: none. Run: `git diff` shows only the intended lines.
    - _Requirements: 11.8_

- [x] 19. Docs: record the v1.0.0 Chrome result and the dropped Firefox test
  - [x] 19.1 Update docs/web-build.md and docs/progress.md
    - The user checked the v1.0.0 build (gh-pages `da88e97`) in Chrome and reports "looks OK". Record exactly that, with no fps numbers and no per-item results.
    - Firefox is dropped by the user and was not tested. Record it as dropped, never as checked.
    - Older spec task text stays as history; do not edit tasks 1 to 18 or the older docs entries beyond the new lines.
    - Match the existing line endings. Stage `docs/web-build.md` and `docs/progress.md` only.
    - Lint: none. Run: `git diff` shows only the intended lines.
    - _Requirements: 11.8, 14.1_
  - [x] 19.2 Run the whole suite and restore any .import files the run changes
    - Run the whole suite with the run recipe. Expect 0 failures and 0 orphans. Delete the log and `game/reports/`.
    - Run `git status --porcelain`; restore every `.import` file the run changed with `git checkout -- <path>` (named paths only). Only the two docs files may remain modified.
    - Lint: none. Run: the whole suite. Commit: none.
    - _Requirements: 11.8_
  - [x] 19.3 Commit as one docs commit and push feature/release-v1.0.0 only
    - Stage `docs/web-build.md` and `docs/progress.md` by name and make one docs commit.
    - Push only `refs/heads/feature/release-v1.0.0:refs/heads/feature/release-v1.0.0`. Never push `main`, never force, no `+` refspec, no pull request.
    - Lint: none. Run: `git status --porcelain` is clean apart from `audio_src/` ignore rules.
    - _Requirements: 11.8_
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

- **Task 14 notes.** No optional tasks. One task per wave, because most of them run Godot or commit to the same branch. The whole suite is not expected to be green between 14.1 and 14.17 (the replaced tests are rewritten one suite at a time); every sub-task names the suites it must leave green. `test_sinking_math.gd` has exactly 20 tests (the gdlint limit), so its replacements are one for one and the new sinking tests live in `test_sinking_strike.gd`; `test_sinking_shot.gd` has 19 tests, so the bolt tests live in `test_sinking_shot_weather.gd`.
- **Task 14 same-file sequences.** `sinking_math.gd` (14.2), `prologue_sound.gd` (two lines in 14.2, the rest in 14.14), `design.md` (rows added by 14.8, 14.10, 14.13 and 14.17 only if a measurement or an extra test requires it), `docs/progress.md` (14.21 and 14.22).
- **Task 14 pushes.** The earlier rule that the Agent never pushes `gh-pages` (task 13.3) is replaced for this change request: 14.22 fast-forwards `gh-pages` with an explicit refspec after the Orchestrator's publish in 14.20. `main` is never pushed, nothing is forced and no pull request is opened.
- **Task 14 not verified.** Chrome and Firefox checks of the two shots, the cut, the strike, the sound balance, the frame rate and the photosensitivity of the flash plus the window flicker stay NOT VERIFIED; Firefox is deferred by the user and is never marked checked.

- **Task 15 notes.** No optional tasks. One task per wave, because most of them run Godot or commit to the same branch. The whole suite is not expected to be green between 15.3 and 15.14; every sub-task names the suites it must leave green. `test_sinking_math.gd` has 20 tests (the gdlint limit), so its two changes are replacements and the new sea tests live in `test_sea_rough.gd`; `test_prologue_sound.gd` has 17 tests, so the new level tests live in `test_prologue_sound_storm.gd`.
- **Task 15 same-file sequences.** `process_prologue_audio.py` (15.2, 15.3), `sinking_math.gd` (15.5, 15.6), `sinking_shot.gd` (15.8), `prologue_sound.gd` (15.11), `design.md` (rows added by 15.10 and 15.14 only if a run requires it), `docs/progress.md` (15.18, 15.19).
- **Task 15 numbers.** The numbers in the design are a prototype on the float signal. 15.3 measures the real files; 15.11 copies the measured values. The two hard targets, the Peak_Bound at 7.5 s at most -1.0 dBFS and the thunder at least +5.0 dB louder than in `1a2d75e`, are checked in 15.3 before any game code depends on the files.
- **Task 15 pushes.** As in task 14: 15.19 fast-forwards `gh-pages` with an explicit refspec after the Orchestrator's publish in 15.17. `main` is never pushed, nothing is forced and no pull request is opened.
- **Task 15 not verified.** Chrome and Firefox checks of the sounds and pictures stay NOT VERIFIED; Firefox is deferred by the user and is never marked checked.

- **Task 16 notes.** No optional tasks. One task per wave, because most of them run Godot or commit to the same branch. 16.1 records the deck fixture before any game change, so it must run first. The whole suite is not expected green between 16.2 and 16.9; every sub-task names the suites it must leave green. `test_sinking_shot.gd` has 19 tests and `test_sinking_math.gd` 20, so the replacements are one for one and the new tests live in five new suites.
- **Task 16 same-file sequences.** `sinking_math.gd` (16.2, 16.4, and 16.6 only if tuning is needed), `sinking_shot.gd` (16.2 one line, 16.7, 16.8, 16.9), `test_sinking_shot.gd` and `test_sinking_shot_weather.gd` (16.7, 16.8, 16.9, the totals 632, 726, 786), `design.md` (rows by 16.4, 16.6 and 16.10 only if a move, a tuning or a run requires it), `docs/progress.md` (16.15, 16.16).
- **Task 16 sound.** No sound file, level, fixture or audio script changes. 16.12 only re-runs `mix_prologue.py` without `--write`.
- **Task 16 pushes.** As in tasks 14 and 15: 16.16 fast-forwards `gh-pages` with an explicit refspec after the Orchestrator's publish in 16.14. `main` is never pushed, nothing is forced and no pull request is opened.
- **Task 16 not verified.** The look of the new sea and the frame rate in Chrome and Firefox stay NOT VERIFIED; Firefox is deferred by the user, not tested yet, and is never marked checked.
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
    { "id": 23, "tasks": ["13.3"] },
    { "id": 24, "tasks": ["14.1"] },
    { "id": 25, "tasks": ["14.2"] },
    { "id": 26, "tasks": ["14.3"] },
    { "id": 27, "tasks": ["14.4"] },
    { "id": 28, "tasks": ["14.5"] },
    { "id": 29, "tasks": ["14.6"] },
    { "id": 30, "tasks": ["14.7"] },
    { "id": 31, "tasks": ["14.8"] },
    { "id": 32, "tasks": ["14.9"] },
    { "id": 33, "tasks": ["14.10"] },
    { "id": 34, "tasks": ["14.11"] },
    { "id": 35, "tasks": ["14.12"] },
    { "id": 36, "tasks": ["14.13"] },
    { "id": 37, "tasks": ["14.14"] },
    { "id": 38, "tasks": ["14.15"] },
    { "id": 39, "tasks": ["14.16"] },
    { "id": 40, "tasks": ["14.17"] },
    { "id": 41, "tasks": ["14.18"] },
    { "id": 42, "tasks": ["14.19"] },
    { "id": 43, "tasks": ["14.20"] },
    { "id": 44, "tasks": ["14.21"] },
    { "id": 45, "tasks": ["14.22"] },
    { "id": 46, "tasks": ["15.1"] },
    { "id": 47, "tasks": ["15.2"] },
    { "id": 48, "tasks": ["15.3"] },
    { "id": 49, "tasks": ["15.4"] },
    { "id": 50, "tasks": ["15.5"] },
    { "id": 51, "tasks": ["15.6"] },
    { "id": 52, "tasks": ["15.7"] },
    { "id": 53, "tasks": ["15.8"] },
    { "id": 54, "tasks": ["15.9"] },
    { "id": 55, "tasks": ["15.10"] },
    { "id": 56, "tasks": ["15.11"] },
    { "id": 57, "tasks": ["15.12"] },
    { "id": 58, "tasks": ["15.13"] },
    { "id": 59, "tasks": ["15.14"] },
    { "id": 60, "tasks": ["15.15"] },
    { "id": 61, "tasks": ["15.16"] },
    { "id": 62, "tasks": ["15.17"] },
    { "id": 63, "tasks": ["15.18"] },
    { "id": 64, "tasks": ["15.19"] },
    { "id": 65, "tasks": ["16.1"] },
    { "id": 66, "tasks": ["16.2"] },
    { "id": 67, "tasks": ["16.3"] },
    { "id": 68, "tasks": ["16.4"] },
    { "id": 69, "tasks": ["16.5"] },
    { "id": 70, "tasks": ["16.6"] },
    { "id": 71, "tasks": ["16.7"] },
    { "id": 72, "tasks": ["16.8"] },
    { "id": 73, "tasks": ["16.9"] },
    { "id": 74, "tasks": ["16.10"] },
    { "id": 75, "tasks": ["16.11"] },
    { "id": 76, "tasks": ["16.12"] },
    { "id": 77, "tasks": ["16.13"] },
    { "id": 78, "tasks": ["16.14"] },
    { "id": 79, "tasks": ["16.15"] },
    { "id": 80, "tasks": ["16.16"] },
    { "id": 81, "tasks": ["17.1"] },
    { "id": 82, "tasks": ["17.2"] },
    { "id": 83, "tasks": ["17.3"] },
    { "id": 84, "tasks": ["17.4"] },
    { "id": 85, "tasks": ["18.1"] },
    { "id": 86, "tasks": ["18.2"] },
    { "id": 87, "tasks": ["18.3"] },
    { "id": 88, "tasks": ["19.1"] },
    { "id": 89, "tasks": ["19.2"] },
    { "id": 90, "tasks": ["19.3"] }
  ]
}
```
