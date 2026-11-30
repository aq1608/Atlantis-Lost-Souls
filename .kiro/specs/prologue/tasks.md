# Implementation Plan: prologue

## Overview

This plan adds the Day 1 prologue: a title screen, an 8 second 3D shot of the ship rolling over and sinking
into a drowned city, a 12 second text screen, then the existing controls card. A new `PrologueInfo` holds the
timeline and strings. A new `SinkingMath` holds the pure motion, and a new `SinkingShot` draws it from
primitive meshes (at most 480 triangles) in a second `PS1Viewport` with its own 3D world. A new `Prologue`
overlay runs the stage machine from `delta`. `day1_scene.gd` opens the prologue on the first run, pauses the
Player and Stalker, hides the corridor viewport, starts the audio on the title click, and hands over to the
controls card. `AudioManager` gets one method, `play_hull_groan()`. Then the web build is re-exported,
republished and pushed, and the docs are updated. `docs/prologue-references.md` records the real-world
inspirations; the game itself names none of them.

**Implementation language: GDScript** (the design gives concrete GDScript, as in every prior spec).
PowerShell 5.1-compatible for the existing `tools/` scripts.

**Branch:** `feature/prologue` (already created and checked out). Kiro works on `feature/*` branches
(`AGENTS.md`). Pull before starting (`git fetch origin`; the branch has no upstream yet) and commit small
focused changes. Merge only through a pull request; the Agent opens none (the user does). Never push `main`.
Deadline: merged by the evening of 1 December; if it is not merged, v1.0.0 ships without the prologue (a
schedule note, no code consequence).

**Every test task is required. No task carries a `*` marker, including the optional task 8.**

**Not touched by any task:** `game/addons/ps1_resurrect/`, `player.gd`, `flashlight.gd`, `stalker.gd`,
`stalker_logic.gd`, `day1_controls_card.gd` and `.tscn`, `controls_info.gd`, `day1_quirk_panel.gd` and `.tscn`,
`project.godot`, the `[autoload]` list, every `.ogg`, and `.kiro/steering/product.md`.

Design points every task must honor:
- **Fiction only.** No real ship name, place, date, death toll or victim in any `game/lost_souls` file. The
  twelve names live only in `docs/prologue-references.md` and in the test file. `Atlantis` and `caldera` are
  allowed.
- **One timeline.** Every timing and prologue string comes from `PrologueInfo`; the motion comes from
  `SinkingMath`. No copy in a scene, a script or a test (tests compare to the constants, and the five text
  lines and four other strings to a copy written in the test).
- **Time is accumulated `delta`.** `Prologue.advance(delta)` is the only clock. No `Tween`, no
  `AnimationPlayer`, no timer node.
- **The title click begins; later clicks skip; Esc skips from every stage.** The prologue never captures the
  mouse; the controls card click does.
- **Audio starts on the first gesture,** inside the input event, with no `await` and no deferred call.
- **Own world.** The Prologue_Viewport's `content_root()` has `own_world_3d = true`.
- **Existing tests keep working** through the `show_prologue` seam (task 5.2).

Project code rules that apply to every GDScript task below:
- Static typing on all variables, parameters and return values; explicitly type locals.
- Keep every function under 40 lines. Use `@onready` for node references; never call `get_node` in
  `_process`. Use `delta` for timers.
- Read input only through the Input Map or typed event classes; no hardcoded key.
- Prefix private members with an underscore. `PrologueInfo`, `SinkingMath`, `SinkingShot` and `Prologue` get
  `class_name`; `day1_scene.gd` keeps its no-`class_name` convention.
- No `FileAccess` writes, no `user://` (not even in a comment: `test_web_safety_scan.gd` scans for it), no
  network call, no analytics, no `Tween`, no `AnimationPlayer`.
- gdlint order in `day1_scene.gd`: consts, then static vars, then public vars, then private vars.

Repo gotchas carried from the prior specs:
- Write every `.gd` with **real tab** indentation, **UTF-8 without a BOM**, using the file-writing tool.
  **Never** use a PowerShell here-string. Write `.tscn` UTF-8 without a BOM with LF newlines.
- **Lint recipe** (from the repo root, for each edited `.gd`; gdlint limits: at most 20 public methods per
  class and 1000 lines per file, at most 20 public test methods per test file):
  `C:/Users/lophiiformes/AppData/Local/Programs/Python/Python312/python.exe -m gdtoolkit.formatter <file>`
  then
  `C:/Users/lophiiformes/AppData/Local/Programs/Python/Python312/python.exe -m gdtoolkit.linter <file>`.
  Fix every error.
- **Run recipe.** Set `GODOT_BIN` to
  `C:/Users/lophiiformes/AppData/Local/Programs/Godot/Godot_v4.7.2-stable_win64.exe` and run
  `addons/gdUnit4/runtest.cmd --ignoreHeadlessMode -a res://tests/<file>.gd` from `game/` for one suite, or
  `-a res://tests` for the whole suite. Redirect the output to a log **in `cmd`** (PowerShell truncates Godot
  output) and **read the log with the file reader**. Then delete the log and `game/reports/` with a
  **separate** `Remove-Item -Recurse -Force` command.
- **Import recipe.** After adding or changing a script or scene, run
  `& $env:GODOT_BIN --headless --path game --import` **twice** so `.uid` files are generated. Commit the
  `.uid` files. Do not hand-write them. Never run Godot concurrently (no editor and no second headless
  instance while a task runs), which is why the dependency graph has one Godot task per wave.
- **Never call `get_tree().reload_current_scene()` in a test.** Simulate a restart as in design.md.
- Reset `GameState` and `AudioManager` in `before_test` and `after_test` (the base class does). Prologue and
  card tests also call `reset_prologue_seen` and `reset_controls_seen` through the `GDScript` resource, and
  release every action a test pressed.
- Do not touch any existing `.ogg`.
- **Baseline.** `docs/progress.md` records 409 tests, 0 failures after controls-help. Confirm the current
  total in task 1.1. Running totals: 1.3 gives 419, 1.4 gives 428, 2.2 gives 440, 2.4 gives 451, 3.2 gives 455,
  4.2 gives 462, 5.3 gives 479, 5.4 gives 498, 6.1 gives 500. Task 8.2 adds 5 (505).

## Tasks

- [x] 1. Reference doc, `PrologueInfo`, text constants and the name matcher (Req 1, 6, 12, 13)
  - [x] 1.1 Check the branch, record the baseline and create `docs/prologue-references.md`
    - Confirm `git branch --show-current` prints `feature/prologue` and `git status --porcelain` is empty.
      Run `git fetch origin`. Run the whole suite once and record the baseline total (expect 409).
    - Create `docs/prologue-references.md` with the exact content given in the design under
      "`docs/prologue-references.md` (content for task 1.1, verbatim)". The first line is the heading
      `# Inspiration only. Nothing here is named, shown or quoted in the game.` The seven references, their
      roles and their links are copied as written, and the Britannic link uses `en.wikipedia.org` with the
      note about the corrected host.
    - Check with `Select-String`: the first line equals the heading exactly; the file contains all seven
      reference names; it contains `https://en.wikipedia.org/wiki/RMS_Britannic` and does not contain
      `en.wikipedia.com` outside the note sentence.
    - Run: the Run recipe, whole suite (baseline only). Lint: none (markdown).
    - Commit: `docs(prologue): inspiration references`.
    - _Requirements: 13.1, 13.2, 13.3, 13.4_
  - [x] 1.2 Create `prologue_info.gd`
    - Create `game/lost_souls/ui/prologue_info.gd` exactly as in the design: `class_name PrologueInfo`,
      `extends RefCounted`, the `Stage` enum, the strings (`TITLE_TEXT`, `PROMPT_TEXT`, `DAY_TEXT`,
      `DAY_LINE_TEXT`, `TEXT_LINES`), the timing constants (including `TEXT_S` as the expression
      `4.0 * LINE_INTERVAL_S + LAST_LINE_HOLD_S + DAY_FADE_S`, `DAY_START_S`, `TOTAL_S`), and the pure
      functions `stage_at`, `text_time`, `line_alpha`, `lines_alpha`, `day_alpha`, `black_alpha`. Type the
      `TEXT_LINES` constant as `Array[String]`. Line 4 has no full stop; line 5 ends with three ASCII dots.
      Do not register it as an autoload.
    - Run the Import recipe twice and commit the `.uid`.
    - Lint: formatter then linter on `game/lost_souls/ui/prologue_info.gd`.
    - Run: the Import recipe (the Run recipe comes with 1.3).
    - Commit: `feat(prologue): PrologueInfo timeline and strings`.
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 6.1, 6.3, 6.5, 6.6_
  - [x] 1.3 Write `test_prologue_info.gd`
    - Create `game/tests/test_prologue_info.gd` (`extends GdUnitTestSuite`, tag `# Feature: prologue`) with the
      ten Group A tests: `test_stage_enum_order`, `test_timing_constants_and_text_total`,
      `test_stage_at_boundaries_and_negative_time`, `test_text_lines_match_the_exact_strings`,
      `test_line_four_has_no_full_stop_and_line_five_has_three_ascii_dots`,
      `test_title_prompt_and_day_strings`, `test_line_alpha_fades_in_one_at_a_time` (Property 9),
      `test_fade_alphas_stay_in_range_and_black_never_returns` (Property 10),
      `test_last_line_holds_three_seconds_before_the_day_one_fade` and
      `test_prologue_info_is_not_an_autoload` (the autoload list is exactly `GameState` and `AudioManager`).
    - The exact-string test compares to a copy of the five lines written in the test file (character for
      character, with the missing full stop on line 4 and three ASCII dots on line 5), and also compares the
      title, prompt and "DAY 1" strings to written copies.
    - Properties use `seed(42)` and fuzzers, 500 iterations, tagged
      `# Feature: prologue, Property N: <title>` and `# Validates: Requirements ...`.
    - Lint: formatter then linter on `game/tests/test_prologue_info.gd`.
    - Run: `-a res://tests/test_prologue_info.gd`; expect 10 tests, 0 failures, 0 orphans.
    - Commit: `test(prologue): PrologueInfo strings, timings and alphas`.
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5, 2.2, 6.1, 6.3, 6.4, 6.5, 6.6_
  - [x] 1.4 Write `test_prologue_forbidden_names.gd`
    - Create `game/tests/test_prologue_forbidden_names.gd` with the list `FORBIDDEN_NAMES` (Sea Diamond,
      Concordia, Antikythera, Samina, Britannic, Mercedes, Sapona, Santorini, Giglio, Kea, Paros, Bimini) and
      the matcher `_find_forbidden(text) -> PackedStringArray`: case-insensitive substring match for every
      name except Kea, and a whole-word match for Kea (`\bkea\b`, case-insensitive, with `RegEx`).
    - Add the nine Group B tests: `test_matcher_hits_every_injected_name` (Property 11),
      `test_matcher_ignores_case`, `test_kea_matches_whole_word_only` ("Kea" and "KEA." hit; "keaton",
      "break", "Keane", "sneakers" do not), `test_clean_text_never_matches` (Property 11),
      `test_atlantis_and_caldera_are_allowed`, `test_list_has_the_twelve_names`,
      `test_no_prologue_string_has_a_forbidden_name`, `test_no_forbidden_name_in_game_lost_souls` and
      `test_scan_reads_only_game_lost_souls_scripts_scenes_and_resources`.
    - In this task `test_no_prologue_string_has_a_forbidden_name` checks every `PrologueInfo` string constant
      and every `TEXT_LINES` entry. Task 4.2 extends it to the node names and label texts of `Prologue` and
      `SinkingShot` (they do not exist yet).
    - The scan reads `res://lost_souls/` recursively with `FileAccess` (read only), the extensions `gd`,
      `tscn` and `tres`, and never `docs/`, `tests/` or `.kiro/`. Do not write a forbidden name into any file
      under `game/lost_souls/`; the names appear only in this test file.
    - Run `Select-String` over `game/lost_souls` for the twelve names (Kea as a whole word) before the test
      and confirm no hit.
    - Lint: formatter then linter on `game/tests/test_prologue_forbidden_names.gd`.
    - Run: `-a res://tests/test_prologue_forbidden_names.gd`; expect 9 tests, 0 failures, 0 orphans.
    - Commit: `test(prologue): forbidden real-world names stay out of the game`.
    - _Requirements: 12.1, 12.2, 12.3, 12.4, 12.5, 12.6_

- [x] 2. Build the sinking shot (Req 3, 4, 11)
  - [x] 2.1 Create `sinking_math.gd`
    - Create `game/lost_souls/level/sinking_math.gd` as in the design: `class_name SinkingMath`, the timing
      and layout constants (`HEEL_START_S`, `ROLL_END_S`, `SETTLE_S`, `HOLD_START_S`, `GROAN_S`,
      `UNDERWATER_S`, `FOG_THIN_START_S`, `FOG_THIN_END_S`, `SURFACE_Y`, `SEABED_Y`, `SHIP_EXTENT_M`,
      `SHIP_REST_Y`, `CITY_CENTRE`, `CITY_RADIUS_M`, `CAMERA_MAX_SPEED`, `MAX_TRIANGLES = 480`),
      `CAMERA_KEYS`, `FOG_KEYS`, and the pure functions `clamp_time`, `smoother`, `roll`, `ship_y`, `pose`,
      `camera_pose`, `fog_near`, `fog_far`, `bubble_height`, `bubble_scale`. `camera_pose` and the fog
      functions look up the segment in the key table, ease it with `smoother`, and hold the last key.
      `clamp_time` clamps to `0 .. PrologueInfo.SINKING_S`. No `Tween`.
    - Run the Import recipe twice and commit the `.uid`.
    - Lint: formatter then linter on `game/lost_souls/level/sinking_math.gd`.
    - Run: the Import recipe (the Run recipe comes with 2.2).
    - Commit: `feat(prologue): SinkingMath pure motion`.
    - _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 4.8, 4.9, 4.10_
  - [x] 2.2 Write `test_sinking_math.gd`
    - Create `game/tests/test_sinking_math.gd` (`extends GdUnitTestSuite`) with the twelve Group C tests:
      `test_roll_never_decreases_and_is_clamped` (Property 3),
      `test_roll_is_zero_before_heel_and_pi_after_roll_end`,
      `test_ship_never_rises_and_rests_below_the_surface` (Property 4),
      `test_pose_holds_for_the_last_second` (Property 5), `test_duration_is_between_7_5_and_8_5_seconds`,
      `test_camera_moves_without_jumps` (Property 6), `test_camera_starts_above_and_ends_below_the_water`,
      `test_fog_thins_and_near_stays_below_far` (Property 7),
      `test_bubbles_rise_and_hide_before_underwater` (Property 8), `test_groan_time_is_inside_the_roll`,
      `test_ship_rests_among_the_city` and `test_pose_is_pure`.
    - Assert relations, not tuned literals. Properties use `seed(42)`, `Fuzzers.rangef`, 500 iterations, and the
      tag format of task 1.3. If a relation fails because a value in `sinking_math.gd` is wrong, fix the
      value, not the test, and report it.
    - Lint: formatter then linter on `game/tests/test_sinking_math.gd`.
    - Run: `-a res://tests/test_sinking_math.gd`; expect 12 tests, 0 failures, 0 orphans.
    - Commit: `test(prologue): sinking pose, camera, fog and bubble properties`.
    - _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 4.8, 4.9, 4.10, 5.4_
  - [x] 2.3 Create `sinking_shot.gd` and `.tscn`
    - Create `game/lost_souls/level/sinking_shot.tscn` with the tree from the design (`SinkingShot` root,
      `Camera3D`, `Moon` `DirectionalLight3D`, `WorldEnvironment`, `Ship`, `Cliffs`, `Ground`, `City`,
      `Bubbles`) and `game/lost_souls/level/sinking_shot.gd` (`class_name SinkingShot`, `extends Node3D`).
    - Build the geometry in `_build_ship()`, `_build_cliffs()`, `_build_ground()`, `_build_city()` and
      `_build_bubbles()`, each under 40 lines, from `BoxMesh`, `PrismMesh`, `CylinderMesh` (set `rings = 1`
      and 6 radial segments), `QuadMesh` and `PlaneMesh` only, with the counts of the triangle table: ship
      (hull box, bow prism, three deck boxes, one funnel cylinder, a 12-instance `MultiMesh` of window quads),
      five cliff boxes, a sea plane and a seabed plane, a city of five column cylinders and eight stone boxes
      (four stacked as two flights of steps), and a 12-instance `MultiMesh` of bubble quads. Use
      `_material(color)` with the addon's `ps1_surface.gdshader` (`albedo_color` only, no texture). Load no
      imported model, texture or audio. Place the ship's rest position within `CITY_RADIUS_M` of
      `CITY_CENTRE`.
    - Add `set_time(t)`, `triangle_counts()`, `triangle_total()`, `static func mesh_triangles(mesh)` and
      `static func count_triangles(root)` as in the design. Use `PrimitiveMesh.get_mesh_arrays()` for
      primitives and `surface_get_arrays()` for an `ArrayMesh`; count `ARRAY_INDEX` size / 3 when present,
      else `ARRAY_VERTEX` size / 3; a `MultiMeshInstance3D` adds triangles of its mesh times `instance_count`.
    - Measure the real total in a scratch run. It measured 480 (ship 116, cliffs 60, ground 4, city 276, bubbles 24). If the cylinder count or any group differs
      from the table, correct the table in `design.md` and the group budgets in task 2.4 (the cap stays 480).
      If the total is above 480, cut cliff boxes first (down to four); never touch the city.
    - Run the Import recipe twice and commit the `.uid` files.
    - Lint: formatter then linter on `game/lost_souls/level/sinking_shot.gd`.
    - Run: the Import recipe (the Run recipe comes with 2.4).
    - Commit: `feat(prologue): SinkingShot scene`.
    - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 3.8, 3.9, 3.10, 3.11, 4.11, 11.5_
  - [x] 2.4 Write `test_sinking_shot.gd`
    - Create `game/tests/test_sinking_shot.gd` (`extends GdUnitTestSuite`) with the eleven Group D tests:
      `test_total_triangles_within_the_cap`, `test_group_triangles_within_the_table`,
      `test_counter_counts_each_primitive_exactly`, `test_counter_is_additive_over_multimesh_instances`
      (Property 12), `test_only_primitive_meshes_and_no_imported_assets`,
      `test_every_material_uses_the_ps1_surface_shader`, `test_set_time_applies_the_pose`,
      `test_shot_has_its_own_camera_light_and_environment`, `test_drowned_city_is_complete`,
      `test_cliff_ring_has_five_blocks` (also asserts the ship parts, the 12 window instances and the 12 bubble
      instances) and `test_no_animation_nodes_and_no_tween_in_the_script`.
    - The shot is instanced under the suite with `auto_free` and `add_child` (no viewport needed for counts).
      The cap is `SinkingMath.MAX_TRIANGLES` (480); the group budgets are the table values (ship 116, cliffs
      60, ground 4, city 276, bubbles 24). The script check reads `sinking_shot.gd` with `FileAccess` (read
      only) and searches for `create_tween`, `Tween` and `AnimationPlayer`.
    - Lint: formatter then linter on `game/tests/test_sinking_shot.gd`.
    - Run: `-a res://tests/test_sinking_shot.gd`; expect 11 tests, 0 failures, 0 orphans.
    - Commit: `test(prologue): sinking shot triangle guard and content`.
    - _Requirements: 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 3.8, 3.9, 3.10, 3.11, 4.11_

- [x] 3. Add `AudioManager.play_hull_groan()` (Req 5)
  - [x] 3.1 Edit `audio_manager.gd`
    - Add the public method `play_hull_groan() -> bool` exactly as in the design, placed after
      `play_door_bang`. Change nothing else in the file: no new cue slot, no change to `CUES`, `start()`,
      `reset()` or the timers.
    - Check the file stays under the gdlint limits (at most 20 public methods, under 1000 lines).
    - Run the Import recipe twice.
    - Lint: formatter then linter on `game/lost_souls/audio/audio_manager.gd`.
    - Run: `-a res://tests/test_audio_smoke.gd`; every existing test still passes (the file is unchanged in
      meaning).
    - Commit together with 3.2.
    - _Requirements: 5.1, 5.2, 5.6, 16.4_
  - [x] 3.2 Write `test_audio_hull_groan.gd`
    - Create `game/tests/test_audio_hull_groan.gd` (`extends GdUnitTestSuite`; `before_test` and `after_test`
      call `AudioManager.reset()`) with the four Group I tests:
      `test_idle_manager_plays_nothing_and_returns_false`, `test_running_manager_plays_and_counts_once`,
      `test_ending_manager_plays_nothing` and `test_reset_clears_the_count`.
    - Observe the cue through `AudioManager.play_count(&"hull_groan")`, as `test_audio_smoke.gd` does. A running
      manager needs `AudioManager.start()` (the groan player is created there). Call `AudioManager.stop()` at
      the end of each test that started it.
    - Lint: formatter then linter on `game/tests/test_audio_hull_groan.gd`.
    - Run: `-a res://tests/test_audio_hull_groan.gd`; expect 4 tests, 0 failures, 0 orphans.
    - Commit: `feat(prologue): AudioManager.play_hull_groan and tests` (3.1 and 3.2).
    - _Requirements: 5.1, 5.2_

- [x] 4. Build the `Prologue` overlay (Req 2, 6, 8, 11, 14)
  - [x] 4.1 Create `prologue.gd` and `.tscn`
    - Create `game/lost_souls/ui/prologue.tscn` with the container tree from the design (`Prologue`
      `CanvasLayer` layer 30, `visible = false`; `Root` full-rect `Control`; `Background` black `ColorRect`;
      `TitleScreen` > `TitleBox` > `TitleLabel` (size 32) and `PromptLabel` (size 16, grey 0.6); `TextScreen`
      > `LinesBox` (`custom_minimum_size` x 640, separation 12), initially visible false; `DayScreen` >
      `DayLabel` (size 48), visible false). Every node has `mouse_filter` IGNORE, centred label alignment,
      the project's default font and no hand-placed offsets inside the screens. Leave the label texts empty.
    - Create `game/lost_souls/ui/prologue.gd` (`class_name Prologue`, `extends CanvasLayer`) as in the design:
      the five signals, `bind(settings)` (keeps a `duplicate()`), `open()`, `begin()`, `skip()`,
      `advance(delta)`, `stage()`, `elapsed()`, `is_open()`, `_enter()`, `_finish()`, `_update_visuals()`,
      `_apply_fog()` and `_play_groan_once()`. `_ready()` sets the title, prompt and "DAY 1" texts from
      `PrologueInfo` and builds the five `Line0` to `Line4` labels from `TEXT_LINES` (font size 20, centred,
      `AUTOWRAP_WORD_SMART`).
    - `begin()` instances the addon's `ps1_viewport.tscn` under `Root` (above `Background`, below the screens),
      sets `own_world_3d = true` on its `content_root()` `SubViewport`, applies the settings duplicate to it,
      mounts the `SinkingShot`, hides the Title_Screen and enters SINKING. `_enter(TEXT)` frees the viewport
      and the shot and shows the Text_Screen. `_finish()` is idempotent and emits `stage_changed(DONE)` then
      `finished(skipped)` once. `advance()` makes no progress in TITLE, uses `maxf(delta, 0.0)`, requests the
      groan before the stage loop, enters each stage in order, and emits `reveal_started` once at
      `PrologueInfo.DAY_START_S` of text time.
    - Run the Import recipe twice and commit the `.uid` files.
    - Lint: formatter then linter on `game/lost_souls/ui/prologue.gd`.
    - Run: the Import recipe; then the whole suite must still pass (no scene uses the prologue yet: 455).
    - Commit: `feat(prologue): Prologue overlay and stage machine`.
    - _Requirements: 2.2, 2.3, 2.7, 4.11, 5.3, 6.2, 6.3, 6.4, 6.5, 6.6, 6.7, 6.8, 8.4, 8.5, 8.8, 11.1, 11.2,
      11.3, 11.4, 14.4, 14.5_
  - [x] 4.2 Write `test_prologue_layout.gd` and extend the name test
    - Create `game/tests/test_prologue_layout.gd` (`extends GdUnitTestSuite`) modelled on
      `test_controls_card_layout.gd`: `before_test` builds a 1152x648 `SubViewport`, adds the `Prologue`, calls
      `bind(PS1Settings.new())` and `open()`, awaits two process frames; `after_test` frees the viewport.
    - Add the seven Group E tests: `test_title_texts_come_from_prologue_info`, `test_title_fits_at_1152x648`,
      `test_title_fits_at_1024x600` (resize, await two frames, same helper),
      `test_text_lines_fit_at_1152x648`, `test_text_lines_fit_at_1024x600`,
      `test_day_label_is_centred_at_both_sizes` and `test_prologue_is_on_layer_30_above_card_and_hud`.
      For the text and DAY screens call `begin()` and `advance(...)` to the needed time (design Group E).
    - The title helper asserts: both rects inside the window, centred within 2 px, prompt below the title. The
      text helper asserts: five rects with at least 24 px to each window edge, top to bottom without overlap,
      centred within 2 px, none empty. The layer test asserts layer 30 is above the layer of the instanced
      `Day1Hud` and `Day1ControlsCard` scenes.
    - Edit `game/tests/test_prologue_forbidden_names.gd` (task 1.4): extend
      `test_no_prologue_string_has_a_forbidden_name` to also instance `Prologue` and `SinkingShot` and check
      every node name and every `Label` text.
    - Lint: formatter then linter on both test files.
    - Run: `-a res://tests/test_prologue_layout.gd`, then `-a res://tests/test_prologue_forbidden_names.gd`;
      expect 7 and 9 tests, 0 failures, 0 orphans.
    - Commit: `test(prologue): title and text layout at 1152x648 and 1024x600`.
    - _Requirements: 2.2, 12.1, 14.1, 14.2, 14.3, 14.4_

- [x] 5. Wire `day1_scene.gd` and update the spawn helpers (Req 2, 7 to 11, 15)
  - [x] 5.1 Edit `day1_scene.gd`
    - Add `PROLOGUE_SCENE`, `static var _prologue_seen`, `static func reset_prologue_seen()`,
      `var show_prologue: bool = true`, `_prologue`, `_audio_started`, `_corridor_hidden`,
      `_corridor_mode_before`, `_prologue_played` and `_card_guard_s`, in gdlint order.
    - `_resolve_nodes()`: call `_bind_prologue()` after `_bind_controls_card()`. Add `_bind_prologue()`,
      `_prologue_open()`, `_on_prologue_opened()`, `_hide_corridor()`, `_show_corridor()`,
      `_on_prologue_finished()`, `_ensure_audio_started()`, `_open_card_or_hint()` and
      `_handle_prologue_input()` exactly as in the design.
    - `_begin_session()`: open the prologue when `show_prologue and not _prologue_seen`, else
      `_open_card_or_hint()` (the old card or hint logic moves there). `_bind_audio()`: call
      `_ensure_audio_started()` only when the prologue is not open; keep the Atrium trigger lines.
    - `_input`: add the prologue branch right after the ended, caught and door guard, before the card branch.
      `_handle_card_input`: first line eats the click while `_card_guard_s > 0.0` (handled, no close, no
      capture). `_process`: after `advance_hint(delta)`, count down `_card_guard_s`, then advance and return
      while the prologue is open, then the existing `_overlay_open()` return. `_overlay_open`,
      `_toggle_quirk_panel` and `_capture_mouse`: also check `_prologue_open()`.
    - Do not edit any other function. Keep every function under 40 lines and the file under 1000 lines.
    - Run the Import recipe twice. Do not run the suites yet (the helpers change in 5.2).
    - Lint: formatter then linter on `game/lost_souls/level/day1_scene.gd`.
    - Commit together with 5.2 (the suite is red between them).
    - _Requirements: 2.1, 2.4, 2.5, 2.6, 7.1, 7.2, 7.3, 7.5, 7.6, 7.7, 8.1, 8.2, 8.3, 8.6, 8.7, 9.1, 9.2, 9.3,
      9.4, 9.5, 9.6, 10.1, 10.2, 10.3, 10.4, 10.5, 10.6, 10.7, 10.8, 10.9, 10.10, 11.6, 15.1, 15.2_
  - [x] 5.2 Update the existing spawn helpers
    - `game/tests/stalker_smoke_base.gd`: `_spawn_day1(with_card: bool = false, with_prologue: bool = false)`
      sets `scene.set("show_prologue", with_prologue)` next to `show_controls_card` and before `add_child`;
      `_spawn_manual(with_card: bool = false, with_prologue: bool = false)` and
      `_restart_scene(old_scene, with_card: bool = false, with_prologue: bool = false)` pass both on.
      Existing callers keep the defaults.
    - `game/tests/test_day1_smoke.gd` (`_spawn_scene`) and `game/tests/test_audio_smoke.gd` (`_spawn_day1`):
      add `scene.set("show_prologue", false)` next to `auto_restart`.
    - Edit no test body. In particular `test_controls_card_scene.gd`, `test_controls_card_properties.gd`,
      `test_quirk_panel_scene.gd`, `test_stalker_smoke.gd` and `test_main_scene.gd` stay as they are.
    - Run: the whole suite; expect 462 tests (409 + 10 + 9 + 12 + 11 + 4 + 7), 0 failures, 0 orphans. If any
      existing test fails, find out whether it spawns the scene without these helpers and fix the spawn,
      never the assertion.
    - Lint: formatter then linter on the three test files.
    - Commit: `feat(prologue): open the prologue once per session; audio starts on the title click` (5.1 and
      5.2).
    - _Requirements: 15.2, 15.3, 15.4, 15.5, 15.6_
  - [x] 5.3 Write `test_prologue_flow.gd`
    - Create `game/tests/test_prologue_flow.gd` (`extends "res://tests/stalker_smoke_base.gd"`). In `before_test`
      and `after_test` call `super` and then `reset_prologue_seen` and `reset_controls_seen` through the
      `GDScript` resource (`(load("res://lost_souls/level/day1_scene.gd") as GDScript).call(...)`); release
      `ps1_toggle_panel` and the six `ps1_toggle_*` actions in `after_test`. Spawn with
      `_spawn_manual(false, true)` or `_spawn_manual(true, true)`. Helpers: a left-click event, a right-click
      event, an `ui_cancel` action event, `_advance(scene, seconds, step)` that calls the prologue's
      `advance`, and `_prologue_of(scene)`.
    - Add the seventeen Group F tests with the names in the design: `test_prologue_opens_at_the_title`,
      `test_stage_order_is_title_sinking_text_card`, `test_title_click_begins_and_does_not_skip`,
      `test_esc_at_the_title_skips_to_the_card`, `test_click_during_the_sinking_shot_skips`,
      `test_click_during_the_text_skips`, `test_click_during_the_day_one_fade_skips`,
      `test_esc_skips_from_sinking_and_text`, `test_natural_end_opens_the_card`,
      `test_second_skip_is_harmless`, `test_click_inside_the_card_guard_does_not_close_the_card`,
      `test_click_after_the_card_guard_closes_card_and_captures`, `test_prologue_plays_once_per_session`,
      `test_no_prologue_after_a_catch_restart`, `test_seam_off_gives_the_old_start`,
      `test_hint_waits_for_the_card` and `test_reset_prologue_seen_shows_it_again`.
    - Details: the order test records `stage_changed` and checks `[SINKING, TEXT, DONE]` then the card open.
      The restart test finishes the prologue (skip), closes the card with a click, calls `_request_restart()`,
      frees the scene (`queue_free` and a frame, as `_restart_scene` does), spawns a new one with
      `_spawn_manual(true, true)`, and asserts the prologue is not open, the card is closed, the hint is
      visible and `is_mouse_capture_requested()` is false. The guard tests drive `_process(0.1)` through
      `scene.call("_process", 0.1)` four times to pass 0.4 s. Read the capture only through
      `is_mouse_capture_requested()`, never `Input.mouse_mode`.
    - Lint: formatter then linter on `game/tests/test_prologue_flow.gd`.
    - Run: `-a res://tests/test_prologue_flow.gd`; expect 17 tests, 0 failures, 0 orphans. Then
      `-a res://tests/test_controls_card_scene.gd` to confirm the card tests still pass.
    - Commit: `test(prologue): stage order, skips, once per session, restart`.
    - _Requirements: 2.1, 2.4, 6.7, 7.1, 7.2, 7.3, 7.4, 7.5, 7.6, 8.1, 8.2, 8.3, 8.5, 9.1, 9.2, 9.3, 9.4,
      15.2_
  - [x] 5.4 Write `test_prologue_gating.gd`
    - Create `game/tests/test_prologue_gating.gd` (`extends "res://tests/stalker_smoke_base.gd"`) with the same
      `before_test` and `after_test` as 5.3.
    - Add the nineteen Group G tests with the names in the design:
      `test_player_and_stalker_disabled_while_the_prologue_runs`, `test_modes_restored_after_a_skip`,
      `test_chase_door_and_interact_frozen`, `test_tab_ignored`, `test_keys_1_to_6_ignored`,
      `test_esc_only_skips`, `test_other_events_ignored`, `test_no_capture_request_during_the_prologue`,
      `test_focus_in_does_not_capture`, `test_corridor_hidden_and_not_updating_then_restored`,
      `test_corridor_shows_during_the_day_one_fade`, `test_audio_idle_before_the_title_click`,
      `test_title_click_starts_audio`, `test_esc_skip_at_the_title_starts_audio`,
      `test_hull_groan_requested_once_during_the_roll`, `test_prologue_viewport_has_its_own_world`,
      `test_underwater_fog_applied_then_restored`, `test_prologue_nodes_freed_after_finish` and
      `test_quirk_state_unchanged_by_the_prologue`.
    - Details: the groan test keeps `AudioManager.set_process(false)` (the spawn helper does), clicks the
      title, advances to 1.4 s and asserts `play_count(&"hull_groan")` is 0, advances to 1.6 s and asserts 1,
      advances to 8 s and asserts still 1. The audio tests use `AudioManager.is_running()`. The fog test reads
      `RenderingServer.global_shader_parameter_get(&"ps1_fog_color")`. The own-world test reads the
      `own_world_3d` of the Prologue_Viewport's `content_root()`. The corridor test reads `visible` and
      `render_target_update_mode` of the corridor `PS1Viewport` and its `content_root()`.
    - Lint: formatter then linter on `game/tests/test_prologue_gating.gd`.
    - Run: `-a res://tests/test_prologue_gating.gd`; expect 19 tests, 0 failures, 0 orphans.
    - Commit: `test(prologue): gating, audio unlock, corridor viewport and shader globals`.
    - _Requirements: 2.5, 2.6, 5.1, 5.3, 5.5, 8.7, 10.1, 10.2, 10.3, 10.4, 10.5, 10.6, 10.7, 10.8, 10.9,
      11.1, 11.2, 11.3, 11.4, 11.5, 11.6_

- [x] 6. Write the prologue property tests (Req 1, 2, 8, 10)
  - [x] 6.1 Write `test_prologue_properties.gd`
    - Create `game/tests/test_prologue_properties.gd` (`extends "res://tests/stalker_smoke_base.gd"`) with
      `FUZZER_SEED = 42`, `FUZZER_ITERATIONS = 500` and the two Group H tests.
    - `test_prologue_open_finish_restores_process_mode_exactly` (Property 1): `seed(FUZZER_SEED)`, one scene
      with the card off and the prologue on, the 500-iteration loop in the test body, five prior modes
      (`PROCESS_MODE_INHERIT`, `_PAUSABLE`, `_ALWAYS`, `_WHEN_PAUSED`, `_DISABLED`) for the Player and the
      Stalker, `_prologue.open()` then asserts both DISABLED, `_prologue.skip()` then asserts both equal the
      prior values, and a guard that the DISABLED prior value was drawn at least once per node.
    - `test_stage_sequence_and_single_finish_for_any_deltas_and_skip` (Property 2): a bare `Prologue` instance
      (`auto_free`, `add_child`, `bind(PS1Settings.new())`); each iteration draws up to 40 deltas from 0.0 to
      3.0 and a skip index (or none), calls `open()` and `begin()`, records `stage_changed` and `finished`,
      and asserts a strictly increasing stage sequence ending at DONE, exactly one `finished`, no change from
      later `advance`/`skip` calls, and `elapsed() == 0.0` before `begin()`. Free the instance each iteration.
    - Tag: `# Feature: prologue, Property N: <title>` and `# Validates: Requirements ...`.
    - Lint: formatter then linter on `game/tests/test_prologue_properties.gd`.
    - Run: `-a res://tests/test_prologue_properties.gd`; expect 2 tests, 0 failures, 0 orphans.
    - Commit: `test(prologue): process_mode restore and stage-sequence properties`.
    - _Requirements: 1.4, 2.3, 8.4, 8.5, 8.8, 10.1, 10.2_

- [x] 7. Checkpoint - Ensure all tests pass
  - Run the whole suite; expect 500 tests, 0 failures, 0 orphans. Run `git diff origin/main --stat` and confirm
    no file under `game/addons/ps1_resurrect/`, no `player.gd`, `flashlight.gd`, `stalker.gd`,
    `stalker_logic.gd`, `day1_controls_card.*`, `controls_info.gd`, `day1_quirk_panel.*`, no `project.godot`
    and no `.kiro/steering/product.md` change; confirm the `[autoload]` list is still `GameState` and
    `AudioManager`, and that `audio_manager.gd` differs only by `play_hull_groan()`. Run the `Select-String`
    scan of `game/lost_souls` for the twelve names again. Delete the log and `game/reports/`. Ask the user if
    questions arise.

- [x] 8. OPTIONAL, last code task: the "DAY 1 - 7 DAYS REMAIN" HUD line (Req 19)
  - Not on the critical path. It is queued after every other code task and before the web build, so the export
    includes it if it is built. No other task depends on it. If time is short, the user removes this task and
    the plan still holds (the totals then stay at 500). It is still a normal task: no `*` marker, and its tests
    are required if the task is built.
  - [x] 8.1 Edit `day1_hud.gd`, `day1_hud.tscn` and `day1_scene.gd`
    - Read `day1_hud.tscn` first and place a `Label` named `DayLine` where and how `HintLine` is placed (same
      container and style), hidden at start. In `day1_hud.gd` add `show_day_line()` and
      `is_day_line_visible()`, and extend `advance_hint(delta)`: while the line is active add `delta`; at
      `PrologueInfo.DAY_LINE_DURATION_S` hide the line and call `show_hint()`. The text comes from
      `PrologueInfo.DAY_LINE_TEXT`. No `Tween`. Keep every existing method and behaviour.
    - In `day1_scene.gd` add `_start_hud_line()`: `show_day_line()` when `_prologue_played`, else
      `show_hint()`. Call it in `_on_controls_card_closed()` and in the no-card branch of
      `_open_card_or_hint()` instead of `show_hint()`.
    - Run the Import recipe twice.
    - Lint: formatter then linter on `game/lost_souls/ui/day1_hud.gd` and `game/lost_souls/level/day1_scene.gd`.
    - Run: the whole suite; expect 500 tests still passing (existing hint tests are unchanged because the
      seam turns the prologue off).
    - Commit: `feat(prologue): optional Day 1 HUD line`.
    - _Requirements: 19.1, 19.2, 19.3, 19.5_
  - [x] 8.2 Write `test_day_line.gd`
    - Create `game/tests/test_day_line.gd` (`extends "res://tests/stalker_smoke_base.gd"`) with the five Group J
      tests: `test_day_line_text_comes_from_prologue_info`,
      `test_day_line_shows_after_the_card_when_the_prologue_played`,
      `test_day_line_runs_four_seconds_then_the_hint_starts`, `test_no_day_line_without_the_prologue` and
      `test_day_line_fits_at_both_sizes` (the `Day1Hud` in a `SubViewport` at 1152x648 and 1024x600, centred
      within 2 px and inside the window).
    - Lint: formatter then linter on `game/tests/test_day_line.gd`.
    - Run: `-a res://tests/test_day_line.gd`; expect 5 tests, 0 failures, 0 orphans.
    - Commit: `test(prologue): Day 1 HUD line`.
    - _Requirements: 19.1, 19.2, 19.3, 19.4_

- [x] 9. Re-export and republish the web build (Req 17)
  - [x] 9.1 Re-export and scan the pack
    - Run `tools/export_web.ps1` with `GODOT_PATH` set to the console Godot 4.7.2 (see `docs/web-build.md`);
      expect exit 0, no forbidden fragment in the pack scan, every size budget holding (total 50 MB,
      `index.pck` 8 MB, zip 15 MB, provisional) and the same file names in `build/web/`. Record the sizes of
      `index.pck`, `build/web/` and the zip.
    - Search `build/web/index.pck` for the ASCII text `prologue_info`, `sinking_shot` and `prologue.tscn`
      (for example with `Select-String -Path ... -Pattern prologue_info -SimpleMatch -Encoding ascii`). If any
      is absent, stop and report; do not publish.
    - Run: `tools/export_web.ps1`.
    - _Requirements: 17.1, 17.2_
  - [x] 9.2 Commit, clear the import noise and republish `gh-pages`
    - Run `git add -- game/addons game/lost_souls game/tests .kiro` to clear the `.import` stat noise, then
      commit anything staged (`chore(prologue): refresh import state` if needed). Run `git status --porcelain`;
      it must be empty. If it is not, stop and report.
    - Run `tools/publish_web.ps1 -DryRun`, then `tools/publish_web.ps1` from that clean tree. Confirm one new
      commit on top of the `gh-pages` tip with the message `Publish web build from <short hash>` and no
      `-dirty` suffix. Run the script yourself only if the sandbox allows it. If the sandbox blocks it, stop
      here, report that, and leave this step and task 11.1 to the orchestrator.
    - Run: `tools/publish_web.ps1`.
    - _Requirements: 17.3, 17.7_

- [x] 10. Update the docs (Req 18)
  - Line endings: `docs/web-build.md` and `docs/progress.md` use CRLF; `docs/kiro-usage.md` is mixed. Match
    the surrounding lines in each file and check `git diff` shows only the intended lines.
  - [x] 10.1 Update `docs/web-build.md`
    - Add a status row: "Prologue (title, sinking shot, text) before the controls card, audio starts on the
      title click. NOT VERIFIED in a browser." and a row for the republished `gh-pages` source hash with the
      new `index.pck`, `build/web/` and zip sizes from task 9.1.
    - Browser checklist: add row E "The prologue plays: title, sinking shot, text, then the controls card; a
      click or Esc skips; audio starts after the title click; the frame rate during the sinking shot is
      acceptable", Chrome and Firefox cells NOT VERIFIED. Note under the checklist: Firefox is deferred by the
      user and not tested yet.
    - Mention in the frame-rate section that the sinking shot is the heaviest 3D moment of the intro and its
      frame rate is NOT VERIFIED.
    - Mark no Firefox cell as checked anywhere. State nowhere that the prologue, the audio unlock or the frame
      rate is verified in a browser.
    - _Requirements: 18.1, 18.2_
  - [x] 10.2 Update `docs/progress.md`
    - Append a session entry: what was built (title, 8 s sinking shot in a second `PS1Viewport` with its own
      world, 12 s text, the hand-off to the card with a 0.4 s card guard, skip rules, once per session by a
      static var, `play_hull_groan()`), the triangle total and cap (480 of 480, and why 480), the decisions
      (overlay not replace, audio on the first gesture, quirk keys ignored during the prologue, Day_Line
      precedes the hint if built), the fiction rule and the `docs/prologue-references.md` file, the files
      changed, the new test total (500, or 505 with task 8), the pack scan result, the sizes, the published
      source hash and the push result (filled in task 11.1). Next: the user checks the prologue, the audio
      unlock and the frame rate in real Chrome; Firefox deferred. Not verified: any browser result, 60 fps.
      Deadline note: merged by the evening of 1 December, otherwise v1.0.0 ships without it.
    - _Requirements: 18.3_
  - [x] 10.3 Update `docs/kiro-usage.md`
    - Add a bullet: "Claude researched the references; the user proposed the prologue design; Kiro built it
      (prologue spec: `PrologueInfo`, `SinkingMath`, `SinkingShot`, `Prologue`, the Day1Scene wiring,
      `AudioManager.play_hull_groan()` and the tests, including properties with seed 42 and 500 iterations)."
      No Claude code is in this spec. The addon is untouched. `.kiro/steering/product.md` is not changed.
    - Commit the three docs as one commit: `docs(prologue): web-build, progress, kiro-usage`.
    - _Requirements: 18.4, 18.5_

- [x] 11. Final check and push
  - [x] 11.1 Run the whole suite, then push with explicit refspecs
    - Run the whole suite once more; expect 500 tests (505 if task 8 was built), 0 failures, 0 orphans. Delete
      the log and `game/reports/`. Run `git diff origin/main --stat -- .kiro/steering/product.md`; it must be
      empty.
    - Run `git fetch origin`. For `gh-pages`: if `git merge-base --is-ancestor origin/gh-pages gh-pages`
      succeeds, run `git push origin refs/heads/gh-pages:refs/heads/gh-pages`; if not, stop and report both
      tips.
    - Run `git push origin refs/heads/feature/prologue:refs/heads/feature/prologue`, then
      `git branch --set-upstream-to=origin/feature/prologue feature/prologue`, and confirm
      `git rev-parse --abbrev-ref feature/prologue@{upstream}` prints `origin/feature/prologue`.
    - Never run `git push` without a refspec, never push `main`, use no `--force`, no `--force-with-lease` and
      no `+` refspec. Open no pull request: the user opens it.
    - Add the push result to the `docs/progress.md` entry and commit it; if that commit is made after the push,
      push the feature branch again with the same explicit refspec.
    - If task 9.2 was left to the orchestrator, leave this task to the orchestrator as well.
    - _Requirements: 15.7, 17.4, 17.5, 17.6, 17.7, 18.3_

- [x] 12. Change request: realistic capsize shot (Req 20)
  - Scope: the sinking shot only. The title, the five text lines, the skip rules, the Day_Line and the
    once-per-session rules do not change. Tasks 1 to 11 stay checked and are not renumbered. The branch is
    `feature/prologue`; never `main`. Primitive meshes and the PS1 look stay; no new model, texture, audio file or
    `.gdshader` file (the sea shader is an inline string in `sinking_shot.gd`, design "The Sea_Material").
  - Allowed files, and no others: `game/lost_souls/ui/prologue_info.gd`, `game/lost_souls/ui/prologue.gd` (the
    `FOG_COLOR` constant only), `game/lost_souls/level/sinking_math.gd`, `sinking_shot.gd` and `sinking_shot.tscn`
    (and their `.uid`), the test files named below, `docs/web-build.md`, `docs/progress.md` and
    `.kiro/specs/prologue/`. After every commit run `git diff --name-only HEAD~1 HEAD`; any other path is a stop.
    `git diff --stat origin/main -- game/addons/ps1_resurrect` must stay empty.
  - The suite is red between 12.1 and 12.5 (the constants and the old tests change at different commits, and
    `sinking_shot.gd` does not compile against the new `SinkingMath` until 12.3). Between those commits run only
    the single suites named in each task. Nothing is pushed until 12.8.
  - [x] 12.1 Rework `SinkingMath` and the `PrologueInfo` timing
    - Run `git status --porcelain` (expect empty) and `git branch --show-current` (expect `feature/prologue`).
      Run the whole suite once and record the baseline total B (expect 505) in the commit body of 12.1.
    - `game/lost_souls/ui/prologue_info.gd`: `SINKING_S = 12.0`. `TEXT_S`, `LAST_LINE_START_S`, `DAY_START_S` stay;
      `TOTAL_S` follows (24.0). Change no string and no other constant.
    - `game/lost_souls/level/sinking_math.gd`: replace the constants with the design table "Timeline constants"
      (`LIST_START_S`, `ROCK_END_S`, `FLICKER_START_S`, `LIGHTS_OUT_S`, `FAST_ROLL_START_S`, `ROLL_END_S`,
      `FOAM_END_S`, `UNDERWATER_S` 7.5, `FOG_REVEAL_START_S`, `SETTLE_S`, `HOLD_START_S`, `GROAN_S = FAST_ROLL_START_S`,
      `SHIP_LENGTH_M`, `SHIP_BEAM_M`, `SHIP_EXTENT_M`, `SHIP_BURY_M`, `SHIP_REST_Y`, `CAMERA_MAX_SPEED = 15.0`,
      `CAMERA_FOV_DEG`, `BUBBLE_COUNT = 24`, `FOAM_COUNT`, `WAVE_AMPLITUDE_M`, `MAX_TRIANGLES = 800`, `DECK_COUNT = 4`).
    - Rewrite `roll`, `ship_y` and `pose`, and add `rock`, `pitch`, `ship_transform`, `deck_light`, `deck_out_time`,
      `lights_on`, the new `CAMERA_KEYS` and `FOG_KEYS` (the last-3-s reveal), `camera_pose`, `fog_near`, `fog_far`,
      `bubble_emit_time`, `bubble_origin`, `bubble_world`, `bubble_size`, `bubble_scale(i, t)`, `foam_scale`,
      `foam_position` and `wave_height`, as in the design. Remove `bubble_height` and the old one-argument
      `bubble_scale`. `pose(t)` returns the keys `roll`, `rock`, `pitch`, `ship_y`, `camera_position`,
      `camera_target`. No `Tween`, no node, no randomness: a fixed formula per bubble index.
    - Keep every function under 40 lines, typed, with a doc comment naming the requirement.
    - `game/lost_souls/ui/prologue.gd`: change `FOG_COLOR` only, to `Color(0.01, 0.03, 0.08)`.
    - Run the Import recipe twice (parse errors in `sinking_shot.gd` are expected until 12.3; report them, do not
      fix them here). Commit the `.uid` files if any.
    - Lint: formatter then linter on `prologue_info.gd`, `prologue.gd` and `sinking_math.gd`.
    - Run: none (the test file is rewritten in 12.2).
    - Commit: `feat(prologue): capsize motion, 12 second shot and lights, camera, fog, bubble math`.
    - _Requirements: 20.1, 20.2, 20.3, 20.4, 20.5, 20.6, 20.7, 20.8, 20.9, 20.10, 20.11, 20.12, 20.13, 20.14,
      20.15, 20.16, 20.17, 20.18, 20.19, 20.21, 20.23, 20.27, 20.28, 20.29, 5.3, 5.4_
  - [x] 12.2 Update `test_sinking_math.gd` and `test_prologue_info.gd`
    - `game/tests/test_sinking_math.gd`: replace the twelve first-build tests by the twenty tests of the design
      ("Tests replaced"), by name: `test_roll_never_decreases_and_is_clamped` (Property 3),
      `test_roll_is_zero_before_the_list_and_ends_near_100_degrees`,
      `test_list_reaches_about_20_degrees_before_the_fast_roll`, `test_rocking_stays_within_2_degrees_and_stops`,
      `test_ship_never_rises_and_is_falling_during_the_fast_roll` (Property 4: `ship_y` never rises, and
      `ship_y(ROLL_END_S)` is strictly below `ship_y(FAST_ROLL_START_S)`), `test_pose_holds_for_the_last_second`
      (Property 5), `test_duration_is_twelve_seconds`, `test_camera_moves_without_jumps` (Property 6, bound
      `CAMERA_MAX_SPEED` 15 m/s), `test_camera_starts_above_and_ends_below_the_water` (3 to 5 m high, 30 to 40 m from
      the ship), `test_camera_follows_the_ship_and_keeps_it_in_frame` (target within 4 m of `(0, ship_y, 0)` from
      `ROLL_END_S`, and the look direction within half the vertical field of view of the ship),
      `test_ship_fills_about_a_third_of_the_frame_at_the_start` (`SHIP_LENGTH_M` over the visible width at the camera
      distance is between 0.25 and 0.45), `test_fog_reveals_the_city_in_the_last_three_seconds` (Property 7),
      `test_lights_are_on_before_and_off_after_the_flicker`, `test_lights_go_out_deck_by_deck_within_half_a_second`
      (Property 13), `test_bubble_count_is_between_20_and_30_and_sizes_are_small`,
      `test_bubbles_are_world_space_and_rise` (Property 8), `test_foam_only_during_the_roll` (Property 14),
      `test_wave_is_bounded_and_pure` (Property 15), `test_groan_starts_the_fast_roll`,
      `test_ship_rests_tilted_partly_buried_among_the_city` (`SEABED_Y < SHIP_REST_Y < SEABED_Y + SHIP_EXTENT_M`,
      pitch between 3 and 15 degrees, roll between 90 and 110 degrees, rest within `CITY_RADIUS_M` of
      `CITY_CENTRE`) and `test_pose_is_pure`. The file has exactly 20 public tests (the gdlint maximum).
    - Assert relations, not tuned literals. Properties use `seed(42)`, fuzzers, 500 iterations and the tag format
      of task 1.3. If a relation fails because a value in `sinking_math.gd` is wrong, fix the value in
      `sinking_math.gd`, not the test, and report it.
    - `game/tests/test_prologue_info.gd`: edit `test_timing_constants_and_text_total` (`SINKING_S` 12.0, `TOTAL_S`
      24.0; `TEXT_S` 12.0, `LAST_LINE_START_S` 8.0 and `DAY_START_S` 11.0 stay) and
      `test_stage_at_boundaries_and_negative_time` (7.999, 8.0, 19.999, 20.0 become 11.999, 12.0, 23.999, 24.0).
      The ten tests keep their names and every other assertion.
    - Lint: formatter then linter on both files.
    - Run: `-a res://tests/test_sinking_math.gd` (expect 20 tests) and `-a res://tests/test_prologue_info.gd`
      (expect 10 tests); 0 failures, 0 orphans. If either runner fails to load because `sinking_shot.gd` does not
      parse, report that and run the two suites again after 12.3.
    - Commit: `test(prologue): capsize motion, lights, camera, fog and bubble relations`.
    - _Requirements: 1.2, 20.1, 20.2, 20.3, 20.4, 20.5, 20.6, 20.7, 20.8, 20.9, 20.10, 20.11, 20.12, 20.13, 20.14,
      20.15, 20.16, 20.17, 20.18, 20.19, 20.21, 20.23, 20.27, 20.28, 20.29_
  - [x] 12.3 Rebuild `SinkingShot`
    - `game/lost_souls/level/sinking_shot.gd` (and `sinking_shot.tscn` only if a pivot node is added): rebuild the
      geometry as in the design ("Ship, cliffs and village"). Each `_build_*` function stays under 40 lines, so split
      by group: `_build_ship()`, `_build_decks_and_windows()`, `_build_lifeboats()`, `_build_funnel_and_mast()`,
      `_build_cliffs()`, `_build_village()`, `_build_ground()`, `_build_water()`, `_build_foam()`, `_build_city()`
      and `_build_bubbles()`.
    - Ship: length 28 m, beam 4 m, dark navy hull box and bow prism, four white deck boxes, one window
      `MultiMeshInstance3D` per deck with its own `ShaderMaterial` (5 quads per side, both sides), five orange
      lifeboat boxes, one funnel cylinder (6 segments, `rings = 1`) and one mast box. Night colours: no channel above
      0.85, no bright red, no bright yellow (design colour list).
    - Cliffs: eight boxes in four stacks of two at different yaws and heights, lower box darker, upper lighter.
      Village: 14 warm quads along the top edge of the upper boxes. No `OmniLight3D` or `SpotLight3D`; the only
      `Light3D` stays the Moon.
    - Water: a 400 m `PlaneMesh` with `subdivide_width = 5` and `subdivide_depth = 5`, an inline `Shader` created from
      `SEA_SHADER_CODE` with `cull_disabled`, an `elapsed` uniform, the vertex wave, the addon's snap and fog lines,
      a lighter blue-grey albedo than the sky colour and a brighter moon band. One thin horizon quad. Five foam
      quads placed by `foam_position` and scaled by `foam_scale`. The seabed plane stays.
    - Bubbles: `SinkingMath.BUBBLE_COUNT` quads, positioned by `bubble_world`, sized by `bubble_size`, scaled by
      `bubble_scale`, in world space (the shot's `Bubbles` node has no camera parent).
    - `set_time(t)`: `_ship.transform = SinkingMath.ship_transform(t)`, camera transform from `camera_pose`, the
      sea `elapsed` uniform, each deck's window colour from `deck_light(d, t)`, the foam and bubble transforms. Set
      the camera `fov` to `SinkingMath.CAMERA_FOV_DEG`. Keep `triangle_counts()`, `triangle_total()`,
      `mesh_triangles()` and `count_triangles()`; `triangle_counts()` returns the eleven groups of the design table
      (ship, decks, lifeboats, funnel_mast, windows, cliffs, ground, water, village, city, bubbles).
    - Measure the real total from the mesh arrays in a scratch run (not committed). The design table says 790. If a
      group differs, correct the table in `design.md` in this commit. If the total is above 800, cut in the
      design order (cliffs, water subdivision, village, bubbles) and correct the table; never touch the ship or the city.
    - Load no model, texture or audio. Use no `Tween`, `AnimationPlayer`, `OmniLight3D` or `SpotLight3D`. Do not
      write a forbidden real name. Do not edit anything under `game/addons/ps1_resurrect/`.
    - Run the Import recipe twice and commit the `.uid` files.
    - Lint: formatter then linter on `game/lost_souls/level/sinking_shot.gd`.
    - Run: `-a res://tests/test_sinking_math.gd`, `-a res://tests/test_prologue_info.gd` and
      `-a res://tests/test_prologue_forbidden_names.gd`; expect 0 failures, 0 orphans.
    - Commit: `feat(prologue): rebuild the sinking shot as a capsize (ship, decks, sea, cliffs, village, foam, bubbles)`.
    - _Requirements: 20.15, 20.20, 20.22, 20.23, 20.24, 20.25, 20.26, 20.27, 20.28, 20.30, 20.31, 20.32, 20.33,
      20.34, 3.2, 3.10, 3.11_
  - [x] 12.4 Rewrite `test_sinking_shot.gd`
    - Replace the eleven first-build tests by the twenty tests of the design ("Tests replaced"), by name:
      `test_total_triangles_within_the_cap` (the cap is `SinkingMath.MAX_TRIANGLES`, and the test also asserts it
      equals 800), `test_group_triangles_within_the_table` (each of the eleven groups at most its table value, the
      city exactly 276), `test_counter_counts_each_primitive_exactly`,
      `test_counter_is_additive_over_multimesh_instances` (Property 12),
      `test_only_primitive_meshes_and_no_imported_assets`,
      `test_every_material_uses_the_ps1_surface_shader_except_the_sea` (every material but the sea uses the addon
      shader; the sea material is the only exception and its shader code contains `ps1_snap_enabled`),
      `test_water_plane_is_double_sided_with_a_wave_shader` (`cull_disabled` in the sea shader code, 6 by 6 cells,
      `elapsed` uniform), `test_sea_shader_uses_the_elapsed_uniform_and_the_snap` (code has `elapsed`, no `TIME`, and
      the snap line), `test_set_time_applies_the_pose` (ship `rotation.x` equals `roll + rock`, `rotation.z` equals
      `-pitch`, `position.y` equals `ship_y`, camera origin equals `camera_position`, at four times),
      `test_shot_has_its_own_camera_light_and_environment` (exactly one `Light3D`, no `OmniLight3D`, no
      `SpotLight3D`), `test_drowned_city_is_complete` (five cylinders, eight boxes),
      `test_ship_has_four_decks_and_windows_on_every_deck` (four deck boxes, four window multimeshes of 10
      instances), `test_ship_is_long_and_narrow_with_funnel_mast_and_lifeboats` (length over beam between 6.5 and
      7.5, five lifeboat instances, one funnel, one mast, every colour channel at most 0.85, no bright red or
      yellow), `test_lights_go_out_per_deck` (a deck's window colour is lit before its out time and dark after, and
      the other decks are unchanged), `test_foam_quads_only_during_the_roll` (five instances, scale 0 outside
      `FAST_ROLL_START_S .. FOAM_END_S`, above 0 in the middle), `test_bubbles_in_world_space` (24 instances, sizes
      0.1 to 0.3, positions equal `bubble_world`, and the move of an emitted bubble between two times is far smaller
      than the camera's move), `test_cliffs_are_irregular_and_graded` (eight boxes, four stacks, at least three
      distinct yaws and three distinct heights, lower box darker than the upper), `test_village_lights_on_the_rim_without_omni_lights`
      (14 quads, between 10 and 20, each at the cliff top height within 1 m), `test_no_animation_nodes_and_no_tween_in_the_script`
      and `test_ps1_surface_shader_global_is_unchanged` (the addon shader keeps `cull_back` and the seven `ps1_*`
      global uniforms, read only). The file has exactly 20 public tests.
    - Counting reads mesh arrays with every `MultiMesh` instance, with the same rule as before.
    - Lint: formatter then linter on `game/tests/test_sinking_shot.gd`.
    - Run: `-a res://tests/test_sinking_shot.gd`; expect 20 tests, 0 failures, 0 orphans.
    - Commit: `test(prologue): capsize shot triangle guard (800), structure, sea and lights`.
    - _Requirements: 3.11, 20.20, 20.22, 20.23, 20.24, 20.25, 20.26, 20.27, 20.28, 20.30, 20.31, 20.32, 20.33,
      20.34_
  - [x] 12.5 Fix the other tests affected by the 12 second timing
    - Run `Select-String` over `game/tests` for `SINKING_S`, `8\.0`, `7\.9`, `19\.`, `20\.0`, `1\.75`, `GROAN_S`,
      `SinkingMath\.` and `TOTAL_S`. Known users: `test_prologue_flow.gd`, `test_prologue_flow_view.gd`
      (`test_hull_groan_requested_once_during_the_roll`), `test_prologue_gating.gd`, `test_prologue_gating_view.gd`
      (it reads `SinkingMath.fog_near(2.0)`), `test_prologue_layout.gd`, `test_prologue_properties.gd`,
      `test_day_line.gd` and `prologue_flow_base.gd`. They read the constants and should pass unchanged. Fix only a
      hard-coded time, by replacing it with the constant, and never loosen an assertion. `test_controls_card_scene.gd`
      (1.75 s of a 2 s countdown) is unrelated and stays.
    - Check that no test places a click or an advance at a fixed time that is now in another stage (for example a
      "click during the sinking shot" at 2.0 s is still SINKING; one at 9.0 s is too, and the text stage now starts
      at 12.0).
    - Lint: formatter then linter on every edited test file.
    - Run: each affected suite once (`test_prologue_flow.gd`, `test_prologue_flow_view.gd`, `test_prologue_gating.gd`,
      `test_prologue_gating_view.gd`, `test_prologue_layout.gd`, `test_prologue_properties.gd`, `test_day_line.gd`);
      0 failures, 0 orphans. If nothing needed editing, record that and make no commit.
    - Commit (only if a file changed): `test(prologue): follow the 12 second sinking shot`.
    - _Requirements: 1.2, 1.4, 5.3, 8.4, 10.1, 15.3, 20.1, 20.14_
  - [x] 12.6 Checkpoint - Ensure all tests pass
    - Run the whole suite; expect B + 17 tests (the baseline B of 12.1, plus 8 in `test_sinking_math.gd` and 9 in
      `test_sinking_shot.gd`), 0 failures, 0 orphans. Delete the log and `game/reports/`.
    - Run `git diff origin/main --stat -- game/addons/ps1_resurrect .kiro/steering/product.md`; it must be empty.
      Run `git diff --name-only origin/feature/prologue` and confirm every path is in the allowed list of task 12.
    - Ask the user if questions arise.
    - _Requirements: 15.3, 20.32, 20.34_
  - [x] 12.7 Windowed smoke render (opengl3, not `--headless`)
    - Write the smoke script to `$env:TEMP\prologue_smoke\smoke.gd` (outside the repo; it is never committed). It
      extends `SceneTree`, loads `res://addons/ps1_resurrect/nodes/ps1_viewport.tscn`, sets `own_world_3d = true` on
      its `content_root()`, mounts `res://lost_souls/level/sinking_shot.tscn`, applies a `PS1Settings` duplicate with
      `Prologue.FOG_COLOR`, and for each `t` in 0, 2, 4, 5, 6, 8, 10 and 12 calls `shot.set_time(t)`, awaits three
      process frames, and saves `get_root().get_texture().get_image()` with `save_png` to
      `$env:TEMP\prologue_smoke\frame_<t>.png`. It computes and prints, and writes to
      `$env:TEMP\prologue_smoke\report.txt`: the mean luminance (0.2126 R + 0.7152 G + 0.0722 B) of each frame; for
      frame 0 the mean luminance of the top half, of the bottom half, and their absolute difference; for frame 4 and
      frame 6 the count of warm window pixels (R above 0.45, R above B by 0.15 or more, G above 0.3) and the mean
      luminance difference between the two frames.
    - Run from the repo root with the console Godot (`GODOT_BIN`), a visible window and the real renderer:
      `& $env:GODOT_BIN --path game --rendering-driver opengl3 --resolution 640x480 --script "$env:TEMP\prologue_smoke\smoke.gd"`
      Never pass `--headless`. Do not run it while any other Godot instance runs. Redirect the output to a log in
      `cmd` and read it with the file reader.
    - Expected relations, reported as measured values and not asserted by a test: frame 0 top and bottom half
      differ by at least 0.03 (sea unlike sky), and frame 4 has more warm window pixels than frame 6 (lights on
      against out). If a relation fails, adjust only colour constants in `sinking_shot.gd` (one fix commit,
      `fix(prologue): sea and sky contrast` or `fix(prologue): window light contrast`, with lint and the 12.4 suite
      rerun), then render again once and report both runs.
    - Do not copy any PNG into the repo and do not `git add` anything from `%TEMP%`. Leave the folder in place and
      report its full path and the eight file names so the orchestrator can show the frames to the user. This is
      a measurement, not an art review: say nothing about whether the frames look good.
    - Run `git status --porcelain`; it must be empty (or only the fix commit's files, committed).
    - _Requirements: 20.15, 20.20, 20.22, 20.26_
  - [x] 12.8 Re-export, republish, update the docs, final suite and push
    - **Export.** Run `tools/export_web.ps1` with `GODOT_PATH` set to the console Godot 4.7.2; expect exit 0, no
      forbidden fragment in the pack scan, every size budget holding (total 50 MB, `index.pck` 8 MB, zip 15 MB) and
      the same file names in `build/web/`. Search `build/web/index.pck` for `sinking_shot` and `sinking_math` as in
      task 9.1; if absent, stop. Record the sizes of `index.pck`, `build/web/` and the zip. Add no file to the export
      presets.
    - **Clean tree, then publish.** Run `git add -- game/addons game/lost_souls game/tests .kiro`, commit anything
      staged (`chore(prologue): refresh import state`), and run `git status --porcelain`; it must be empty or stop.
      Run `tools/publish_web.ps1 -DryRun`. The orchestrator runs `tools/publish_web.ps1` from that clean tree and
      confirms one new `gh-pages` commit labelled `Publish web build from <short hash>` with no `-dirty` suffix. Do
      not run the script yourself and do not edit `gh-pages` by hand. Reset the local `gh-pages` branch only if its
      newest commit is not on `origin/gh-pages` (`git log origin/gh-pages..gh-pages`) and its label is wrong
      (dirty, or a hash that is not the feature tip); otherwise leave it.
    - **Docs.** `docs/web-build.md` (prologue section): the sinking shot is 12 seconds and a capsize (rock, list,
      fast roll, sinking on its side, rest on the seabed), the new `index.pck`, `build/web/` and zip sizes, the new
      published source hash, the browser rows still NOT VERIFIED. State no Firefox result and no browser
      frame-rate result. `docs/progress.md`: a new entry for the change request with the per-group triangle
      table as measured in task 12.3 (ship 20, decks 48, lifeboats 60, funnel and mast 48, windows 80, cliffs 96,
      ground 2, water plane and foam 84, village lights 28, city 276, bubbles 48; total 790 of cap 800, or the
      measured numbers), the cut order, the five problems and their fixes, the new test total, the pack scan result,
      the sizes, the published hash, the smoke-render folder path (frames are not in the repo) and the push result.
      Match the CRLF endings of both files and check `git diff` shows only the intended lines. Commit:
      `docs(prologue): capsize shot (web-build, progress)`.
    - **Final suite.** Run the whole suite once more; expect B + 17 tests, 0 failures, 0 orphans; delete the log and
      `game/reports/`. Run `git diff origin/main --stat -- game/addons/ps1_resurrect .kiro/steering/product.md`; it
      must be empty.
    - **Push (explicit refspecs only).** Run `git fetch origin`. If `git merge-base --is-ancestor origin/gh-pages gh-pages`
      succeeds, run `git push origin refs/heads/gh-pages:refs/heads/gh-pages`; if not, stop and report both tips.
      Run `git push origin refs/heads/feature/prologue:refs/heads/feature/prologue`, and confirm
      `git rev-parse --abbrev-ref feature/prologue@{upstream}` prints `origin/feature/prologue`. Never run
      `git push` without a refspec, never push `main`, use no `--force`, no `--force-with-lease`, no `+` refspec.
      Open no pull request. Add the push result to the `docs/progress.md` entry, commit it, and push the feature
      branch again with the same refspec.
    - The publish and the two pushes are left to the orchestrator if the sandbox blocks them.
    - _Requirements: 17.1, 17.2, 17.3, 17.4, 17.5, 17.6, 17.7, 18.1, 18.2, 18.3, 20.32, 20.34_

- [x] 13. Change request: camera and timing pass (Req 21)
  - Scope: the sinking shot's camera and timing only, no new geometry. The one exception is the optional task 13.9,
    which may only reposition existing cliff boxes or add star quads inside the 800 triangle cap. The title, the five
    text lines, the skip rules and the once-per-session rules do not change. Tasks 1 to 12 stay checked and are not
    renumbered. Every sub-task is a normal task with no `*` marker; 13.9 is optional only in the product sense.
    Branch `feature/prologue`; never `main`.
  - The facts every sub-task uses (design "Camera and timing pass"): the **bow points along +X**; the beam axis is
    +Z; a positive roll tips the ship's up axis toward +Z, so the **roll-toward side is +Z** and the camera sits on
    +Z (and +X), 45 degrees from the bow direction. `CAMERA_MAX_SPEED` stays **15.0 m/s**. Key times: list start
    2.0, rock to 2.0, fast roll start 5.0 (flicker and groan also 5.0, lights out 5.5), roll end 8.0, surface break
    8.0 (hull still partly above the water), fully under by `SUBMERGED_S` 9.8 (never before 9.5, drop at least
    1.5 s), camera crosses the surface 8.5, fog reveal 9.0 to 12.0.
  - Allowed files, and no others: `game/lost_souls/level/sinking_math.gd`, `sinking_shot.gd` (and `.uid` files),
    the test files named below, `docs/web-build.md`, `docs/progress.md` and `.kiro/specs/prologue/`. The merge
    commit of 13.10 brings the files of `origin/main`. After every commit other than the merge, run
    `git diff --name-only HEAD~1 HEAD`; any other path is a stop. `git diff --stat origin/main --
    game/addons/ps1_resurrect .kiro/steering/product.md` must stay empty.
  - The suite is red between 13.1 and 13.2 (the constants change before the tests that read literals). Run only the
    single suites named in each task until 13.7. Nothing is pushed until 13.15.
  - Render files stay outside the repo: no PNG and no script from `%TEMP%` is added to git.
  - [x] 13.1 Change the key times, the ship height and the camera in `SinkingMath`
    - Run `git status --porcelain` (expect empty) and `git branch --show-current` (expect `feature/prologue`). Run
      the whole suite once and record the baseline total B13 (expect 522) in the commit body.
    - `game/lost_souls/level/sinking_math.gd` only. Set `LIST_START_S` 2.0, `ROCK_END_S` 2.0, `FAST_ROLL_START_S`
      5.0, `FLICKER_START_S` = `FAST_ROLL_START_S`, `LIGHTS_OUT_S` = `FLICKER_START_S + 0.5`, `GROAN_S` =
      `FAST_ROLL_START_S`, `ROLL_END_S` 8.0, `UNDERWATER_S` 8.5, `FOAM_END_S` 9.5, `FOG_REVEAL_START_S` =
      `PrologueInfo.SINKING_S - 3.0`, `ROLL_SINK_M` 0.5, and add `SURFACE_BREAK_S` 8.0, `SUBMERGED_S` 9.8,
      `SHIP_HALF_LENGTH_M` 14.0, `SHIP_KEEL_Y_M` -1.3, `BOW_DIRECTION` (`Vector3.RIGHT`), `BEAM_AXIS`
      (`Vector3.BACK`) and `ROLL_TOWARD_SIGN` 1.0. Leave `CAMERA_MAX_SPEED` at 15.0 and `BUBBLE_COUNT` at 24.
    - `rock(t)`: the envelope becomes `1 - smoother(t - 1.0)` so it is 0.0 from 2.0. `ship_y(t)`: 0 before
      `FAST_ROLL_START_S`, smoother to `-ROLL_SINK_M` at `ROLL_END_S`, then `drop(u) = smoother(u) ^ 4` from there to
      `SHIP_REST_Y` at `SETTLE_S`. Add `hull_top_y(t)` (the highest of the eight bounding-box corners under
      `ship_transform(t)`, as in the design). Replace `CAMERA_KEYS` by the design table (positions (25,4,25),
      (25,3.5,24), (24,3,23), (22,-3,21), (18,-16,18); targets (0,2,0), (0,1,0), (0,-0.5,0) for the first three) and
      make the target `Vector3(0, ship_y(t), 0)` exactly from `ROLL_END_S`. Replace `FOG_KEYS` by (0, 30, 160),
      (8.0, 30, 160), (8.5, 3, 32), (9.0, 3, 32), (12.0, 4, 80).
    - Check by a scratch script or the console (not committed) that `hull_top_y(8.0) > 0`, that the first time after
      8.0 with `hull_top_y <= 0` lies between 9.5 and 9.8, and that the camera step never exceeds 15 m/s times the
      step. If not, tune `ROLL_SINK_M` or the exponent and report the final values; do not touch a test.
    - Keep every function under 40 lines, typed, with a doc comment naming the requirement. No `Tween`, no node.
    - Run the Import recipe twice (the old tests are red; that is expected). Commit `.uid` files if any.
    - Lint: formatter then linter on `game/lost_souls/level/sinking_math.gd`.
    - Run: none (the tests change in 13.2).
    - Commit: `feat(prologue): three-quarter camera, earlier list and slower final drop`.
    - _Requirements: 21.1, 21.2, 21.3, 21.4, 21.5, 21.6, 21.7, 21.8, 21.9, 21.10, 21.11, 21.12, 21.13, 21.14,
      21.15_
  - [x] 13.2 Adjust the times in `test_sinking_math.gd`
    - `game/tests/test_sinking_math.gd` only; it stays at exactly 20 public tests. Edit only lines that name a time, a
      sink depth or a camera framing: drop the `<= -SHIP_BEAM_M` assertion from
      `test_ship_never_rises_and_is_falling_during_the_fast_roll` (keep "never rises" and "`ship_y(ROLL_END_S)` below
      `ship_y(FAST_ROLL_START_S)`"); in `test_ship_fills_about_a_third_of_the_frame_at_the_start` use the projected
      width `SHIP_LENGTH_M * sin(bearing) + SHIP_BEAM_M * cos(bearing)` with the bearing taken from
      `camera_pose(0.0)`, band 0.25 to 0.45; keep `test_camera_moves_without_jumps` at the bound
      `CAMERA_MAX_SPEED` (15 m/s) and add the check that the constant equals 15.0; make the rock, list, lights,
      groan, fog and bubble tests read the new constants (`LIST_START_S`, `ROCK_END_S`, `FLICKER_START_S`,
      `LIGHTS_OUT_S`, `GROAN_S`, `FOG_REVEAL_START_S`) and replace any literal time by the constant.
    - Required relations stay: roll non-decreasing and ending 90 to 110 degrees, `ship_y` never rises and falls
      during the roll, lights off from `LIGHTS_OUT_S`, `BUBBLE_COUNT` between 20 and 30, camera step bounded. Never
      loosen an assertion; if a relation fails because a value in `sinking_math.gd` is wrong, fix the value and report.
    - Lint: formatter then linter on `game/tests/test_sinking_math.gd`.
    - Run: `-a res://tests/test_sinking_math.gd`; expect 20 tests, 0 failures, 0 orphans.
    - Commit: `test(prologue): sinking math follows the new key times and camera`.
    - _Requirements: 21.5, 21.8, 21.9, 21.10, 21.13, 21.14, 21.15_
  - [x] 13.3 Write `test_sinking_camera_timing.gd`
    - Create `game/tests/test_sinking_camera_timing.gd` (`extends GdUnitTestSuite`, tag `# Feature: prologue`) with
      the seven tests of the design table: `test_frame_constants_state_bow_and_roll_sign`,
      `test_camera_is_three_quarter_off_the_bow`, `test_camera_is_on_the_roll_toward_side` (Property 16: for every
      `t` the sign of the camera's Z offset equals the sign of the Z component of the rolled up axis at
      `ROLL_END_S` and equals `ROLL_TOWARD_SIGN`; the X offset is positive; the bearing from `BOW_DIRECTION` is
      between 40 and 50 degrees), `test_key_times_follow_the_request`,
      `test_hull_is_partly_above_the_water_at_8_seconds` (Property 17),
      `test_final_drop_takes_at_least_one_and_a_half_seconds` (Property 17, scan in 0.05 s steps) and
      `test_camera_speed_is_bounded_and_follows_the_ship`.
    - Properties 16 and 17 use `seed(42)`, fuzzers over `t`, 500 iterations and the tag format of task 1.3
      (`# Feature: prologue, Property N: <title>` and `# Validates: Requirements ...`). The scans use a step of
      0.05 s. Read every time from `SinkingMath` constants, with no copy of a literal other than the requested
      values 2.0, 8.0, 9.5, 1.5 and 15.0 in `test_key_times_follow_the_request`.
    - Run the Import recipe twice and commit the `.uid`.
    - Lint: formatter then linter on `game/tests/test_sinking_camera_timing.gd`.
    - Run: `-a res://tests/test_sinking_camera_timing.gd`; expect 7 tests, 0 failures, 0 orphans.
    - Commit: `test(prologue): three-quarter camera side relation, partly above water and slow final drop`.
    - _Requirements: 21.1, 21.2, 21.3, 21.4, 21.5, 21.6, 21.7, 21.8, 21.10, 21.11, 21.12, 21.13_
  - [x] 13.4 Drop the moon band on the underside of the sea
    - `game/lost_souls/level/sinking_shot.gd` only. In `SEA_SHADER_CODE` add the uniform `back_face_dim` (default
      0.25) and branch on `FRONT_FACING` in `fragment()`: on the back face the moon band is 0.0 and the albedo is
      multiplied by `back_face_dim`; the front face is unchanged (design "The sea underside"). Add the constant
      `BACK_FACE_DIM: float = 0.25` and set the uniform from it in `_build_water()`. Change no other line, no
      geometry, no colour of any other material. Keep the shader free of `TIME` and keep `cull_disabled`.
    - Run the Import recipe twice. Commit the `.uid` files if any.
    - Lint: formatter then linter on `game/lost_souls/level/sinking_shot.gd`.
    - Run: `-a res://tests/test_sinking_shot.gd`; expect 20 tests, 0 failures, 0 orphans (the triangle table is
      unchanged).
    - Commit: `fix(prologue): no bright moon band on the underside of the sea`.
    - _Requirements: 21.16, 21.20, 21.21_
  - [x] 13.5 Write `test_sinking_sea_underside.gd`
    - Create `game/tests/test_sinking_sea_underside.gd` (`extends GdUnitTestSuite`) with three tests:
      `test_sea_shader_has_the_back_face_branch` (the sea shader code contains `FRONT_FACING`, a branch that gives
      the band zero on the back face, and `back_face_dim`), `test_back_face_dim_is_at_most_035`
      (`SinkingShot.BACK_FACE_DIM <= 0.35`, and the sea material's `back_face_dim` uniform equals it) and
      `test_front_face_still_has_the_moon_band` (the front branch still mixes `moon_color`). Instance the shot with
      `auto_free` and `add_child`; read the shader code from the sea material's `Shader`.
    - Run the Import recipe twice and commit the `.uid`.
    - Lint: formatter then linter on `game/tests/test_sinking_sea_underside.gd`.
    - Run: `-a res://tests/test_sinking_sea_underside.gd`; expect 3 tests, 0 failures, 0 orphans.
    - Commit: `test(prologue): sea underside has the back-face branch and a dimmed albedo`.
    - _Requirements: 21.16_
  - [x] 13.6 Fix the other tests that name a time
    - Run `Select-String` over `game/tests` for `SINKING_S`, `GROAN_S`, `FAST_ROLL_START_S`, `UNDERWATER_S`,
      `ROLL_END_S`, `SinkingMath\.`, and the literals `6\.0`, `7\.5`, `8\.5`, `5\.5`, `3\.0` near a stage or a
      step. Known readers: `test_prologue_flow.gd`, `test_prologue_flow_view.gd`
      (`test_hull_groan_requested_once_during_the_roll` steps `GROAN_S`), `test_prologue_gating.gd`,
      `test_prologue_gating_view.gd` (reads `SinkingMath.fog_near(2.0)`, check that 2.0 is still in the clear-haze
      segment: fog near 30 until 8.0), `test_prologue_layout.gd`, `test_prologue_properties.gd`, `test_day_line.gd`
      and `prologue_flow_base.gd`. Fix only a hard-coded time, by replacing it with the constant; never loosen an
      assertion.
    - Lint: formatter then linter on every edited test file.
    - Run: each affected suite once; 0 failures, 0 orphans. If nothing needed editing, record that and make no
      commit.
    - Commit (only if a file changed): `test(prologue): follow the new sinking key times`.
    - _Requirements: 21.8, 21.14_
  - [x] 13.7 Checkpoint - Ensure all tests pass
    - Run the whole suite; expect B13 + 10 tests (7 in `test_sinking_camera_timing.gd`, 3 in
      `test_sinking_sea_underside.gd`), 0 failures, 0 orphans. Delete the log and `game/reports/`.
    - Run `git diff origin/main --stat -- game/addons/ps1_resurrect .kiro/steering/product.md`; it must be empty.
      Run `git diff --name-only origin/feature/prologue` and confirm every path is in the allowed list of task 13.
    - Ask the user if questions arise.
    - _Requirements: 21.20, 21.21_
  - [x] 13.8 Windowed render check at the key times (opengl3, not `--headless`)
    - Write the script to a **new** folder, `$env:TEMP\prologue_smoke_cam\smoke_cam.gd` (outside the repo; the
      previous `$env:TEMP\prologue_smoke` is left untouched and is only read). It extends `SceneTree`, loads
      `res://addons/ps1_resurrect/nodes/ps1_viewport.tscn`, sets `own_world_3d = true` on its `content_root()`, mounts
      `res://lost_souls/level/sinking_shot.tscn`, applies a `PS1Settings` duplicate with `Prologue.FOG_COLOR` and,
      per frame, `SinkingMath.fog_near(t)` and `fog_far(t)`, and for each `t` in 0, 2, 4, 6, 8, 9, 10 and 12 calls
      `shot.set_time(t)`, awaits three process frames and saves `get_root().get_texture().get_image()` with
      `save_png` to `$env:TEMP\prologue_smoke_cam\frame_<t>.png`.
    - It prints and writes `$env:TEMP\prologue_smoke_cam\report.txt` with: the mean luminance (0.2126 R + 0.7152 G
      + 0.0722 B) of every frame; for frame 0, **the camera side relation**: the camera position, the bearing from
      the bow direction, the sign of the camera's Z offset against `ROLL_TOWARD_SIGN`, and the column of the bow tip
      against the ship's centre column (from `unproject_position` of the bow tip `(14, 0, 0)` and of the origin), then
      a one-sentence description of what the frame shows (bow right and toward the viewer, the ship seen from the
      side it rolls toward); for frame 8, **the hull above the water**: the horizon row (the `unproject_position` row
      of a point 1000 m ahead at the camera's height), `hull_top_y(8.0)` and the count of hull-colour pixels above
      the horizon row (within 0.10 RGB distance of `HULL_COLOR` or the deck colour of `SinkingShot`); for frames 9,
      10 and 12, **the top-third luminance**: the mean luminance of the top third of the image against
      `UNDERWATER_TOP_LUMINANCE_MAX` (0.15), and the top-third luminance of the previous render's
      `$env:TEMP\prologue_smoke\frame_8.png` when that file exists, with the ratio.
    - Run from the repo root with the console Godot (`GODOT_BIN`), a visible window and the real renderer:
      `& $env:GODOT_BIN --path game --rendering-driver opengl3 --resolution 640x480 --script "$env:TEMP\prologue_smoke_cam\smoke_cam.gd"`.
      Never pass `--headless`. Do not run it while any other Godot instance runs. Redirect the output to a log in
      `cmd` and read it with the file reader.
    - Expected relations, reported as measured values and not asserted by a test: the camera Z offset has the sign of
      `ROLL_TOWARD_SIGN` and the bearing is 40 to 50 degrees; the count of hull-colour pixels above the horizon row
      at 8 s is above 0; the top-third luminance of frames 9, 10 and 12 is at most 0.15. If a relation fails, tune
      only `ROLL_SINK_M` or the exponent in `sinking_math.gd`, or `BACK_FACE_DIM` in `sinking_shot.gd`, in one fix
      commit (`fix(prologue): hull above the water at 8 s` or `fix(prologue): darker sea underside`), rerun the
      affected suites (`test_sinking_camera_timing.gd`, `test_sinking_sea_underside.gd`), render again once and
      report both runs.
    - Do not copy any PNG into the repo and do not `git add` anything from `%TEMP%`. Leave the folder in place and
      report its full path and the eight file names. This is a measurement, not an art review: say nothing about
      whether the frames look good.
    - Run `git status --porcelain`; it must be empty (or only the fix commit's files, committed).
    - _Requirements: 21.3, 21.11, 21.16, 21.17_
  - [x] 13.9 OPTIONAL: a few stars and the cliffs at three distances
    - Optional and only if quick; it is a normal task with no `*` marker and nothing after it depends on it. If time
      is short, the user deletes this sub-task and the pass is complete without it. It sits last before the
      merge, docs and publish. `game/lost_souls/level/sinking_shot.gd` and the test files named here only.
    - Cliffs: reposition the eight existing cliff boxes in their four stacks on the side of the ship away from the
      camera (centre direction `(-1, 0, -1)`, each stack within 40 degrees of it) at three distances from the ship
      axis: 55 m, 80 m (two stacks) and 110 m. Add no box, remove no box, keep sizes, yaws, heights and colours. The
      village quads stay on the upper boxes, so they move with the stacks.
    - Stars: add `STAR_COUNT = 5` quads (`QuadMesh` 1.0 m, one `MultiMeshInstance3D` named `Stars`, a night colour
      with every channel at most 0.85, existing `ps1_surface` material) at fixed positions 45 m from the ship axis, within
      30 degrees of the same away direction, each with an elevation angle from the camera at 0.0 s between 8 and 20
      degrees and at least 2 degrees above every cliff top, facing the camera. No randomness.
    - `triangle_counts()` gains the group `stars` (10 triangles); the table in `design.md` gains the row and the
      total becomes 800 of the cap 800. The cap stays `MAX_TRIANGLES = 800` and the guard test stays as it is. If the
      measured total is above 800, build 3 stars (total 796) and correct the table. Edit `test_sinking_shot.gd` only
      to add the `stars` group to `test_group_triangles_within_the_table` (it stays at 20 tests).
    - Create `game/tests/test_sinking_sky_and_cliffs.gd` with four tests: `test_cliffs_at_three_or_more_distances`,
      `test_cliffs_in_view_at_the_start`, `test_stars_above_the_cliffs_and_counted` and
      `test_triangle_table_with_stars`.
    - Render again with the 13.8 script into a **new** folder `$env:TEMP\prologue_smoke_cam_stars` (frames 0, 6 and
      8 only) and report the count of pixels brighter than 0.6 luminance in the top fifth of frame 0 (stars) and the
      distances of the four stacks. Measurement only.
    - Run the Import recipe twice and commit the `.uid` files. Run the whole suite; expect B13 + 14 tests, 0
      failures, 0 orphans.
    - Lint: formatter then linter on `sinking_shot.gd`, `test_sinking_shot.gd` and `test_sinking_sky_and_cliffs.gd`.
    - Run: `-a res://tests/test_sinking_sky_and_cliffs.gd` (expect 4 tests) and `-a res://tests/test_sinking_shot.gd`
      (expect 20 tests).
    - Commit: `feat(prologue): a few stars and cliffs at three distances`.
    - _Requirements: 21.18, 21.19, 21.20_
  - [x] 13.10 Merge `origin/main` into `feature/prologue`
    - Run `git status --porcelain` (expect empty), `git fetch origin`, and `git rev-parse --short origin/main`; it must
      print `ded6978`. If it prints another hash, stop and report it.
    - Run `git merge --no-ff origin/main -m "merge: origin/main (ded6978) into feature/prologue"`. A merge commit
      only: no rebase, no `git reset`, no force push, no cherry-pick.
    - Expected conflicts: `docs/progress.md` and `docs/web-build.md` only. Resolve both by keeping both sides' lines:
      the Chrome results and the rows C and D from `main`, and the prologue rows and sections from this branch. Keep
      the CRLF endings. Remove every conflict marker and check with `Select-String -Pattern '^(<<<<<<<|=======|>>>>>>>)'
      docs/progress.md, docs/web-build.md`; the result must be empty. If any other file conflicts, run
      `git merge --abort` and report the file names.
    - After the merge: run the Import recipe twice and commit any `.uid` files. Run the whole suite and record the
      total (expected B13 + 10, or + 14 with 13.9, plus the tests that `main` added); 0 failures, 0 orphans. Delete
      the log and `game/reports/`. Run `git diff origin/main --stat -- game/addons/ps1_resurrect
      .kiro/steering/product.md`; it must be empty.
    - Lint: none (no GDScript edited by hand).
    - Run: the whole suite, as above.
    - Commit: the merge commit above (and `chore(prologue): import state after merge` only if `.uid` files appear).
    - _Requirements: 15.3, 17.5, 18.3_
  - [x] 13.11 Update the docs
    - `docs/web-build.md`, prologue section: the shot is a three-quarter view off the bow (about 45 degrees from the
      bow direction, 3 to 5 m above the water, on the side the ship rolls toward) and the new timing (rock to 2 s,
      list from 2 s, flicker and groan at 5 s, fast roll 5 to 8 s, hull partly above the water until 8 s, under by
      9.8 s, fog lifting over the last 3 s, no bright wedge under the sea). Browser rows stay NOT VERIFIED. State no
      Firefox result and no browser frame-rate result.
    - `docs/progress.md`: a sub-entry under the capsize entry for task 13 with the changes, the render report
      numbers (camera side relation, hull-colour pixels above the horizon at 8 s, top-third luminance at 9, 10 and
      12 s), the new test total, the render folder path (the frames are not in the repo), and whether 13.9 was built
      (with its triangle table row if so). Add one line: a task agent pushed commit `ff00c4a` to
      `origin/feature/prologue` during task 12 although told not to; it is the orchestrator's own commit, a
      fast-forward, nothing was lost, and no action is needed.
    - Match the CRLF endings of both files and check `git diff` shows only the intended lines. Commit:
      `docs(prologue): three-quarter camera and timing pass (web-build, progress)`.
    - Lint: none (markdown). Run: none.
    - _Requirements: 18.1, 18.2, 18.3, 21.8_
  - [x] 13.12 Run the whole suite
    - Run the whole suite once more; expect the total recorded in 13.10, 0 failures, 0 orphans. Delete the log and
      `game/reports/`. Run `git diff origin/main --stat -- game/addons/ps1_resurrect .kiro/steering/product.md`; it
      must be empty. Run `git status --porcelain`; it must be empty.
    - Lint: none. Commit: none (a measurement; record the total in 13.13's docs line).
    - _Requirements: 15.7, 21.20_
  - [x] 13.13 Re-export, scan the pack and check the budgets
    - Run `tools/export_web.ps1` with `GODOT_PATH` set to the console Godot 4.7.2; expect exit 0, no forbidden
      fragment in the pack scan, every size budget holding (total 50 MB, `index.pck` 8 MB, zip 15 MB) and the same
      file names in `build/web/`. Search `build/web/index.pck` for `sinking_shot` and `sinking_math` as in task 9.1; if
      absent, stop. Record the sizes of `index.pck`, `build/web/` and the zip. Add no file to the export presets.
    - Add the sizes, the pack scan result and the suite total of 13.12 to the task 13 sub-entry of
      `docs/progress.md` (CRLF, only the intended lines). Commit: `docs(prologue): pass sizes and pack scan`.
    - Lint: none. Run: the export script.
    - _Requirements: 17.1, 17.2, 17.3, 18.3_
  - [x] 13.14 Clean tree and publish dry run (the orchestrator publishes)
    - Run `git add -- game/addons game/lost_souls game/tests .kiro`, commit anything staged
      (`chore(prologue): refresh import state`), and run `git status --porcelain`; it must be empty or stop. Run
      `tools/publish_web.ps1 -DryRun`.
    - The orchestrator runs `tools/publish_web.ps1` from that clean tree and confirms one new `gh-pages` commit
      labelled `Publish web build from <short hash>` with no `-dirty` suffix. Do not run the script yourself and do
      not edit `gh-pages` by hand. Reset the local `gh-pages` branch only if its newest commit is not on
      `origin/gh-pages` (`git log origin/gh-pages..gh-pages`) and its label is wrong (dirty, or a hash that is not the
      feature tip); otherwise leave it.
    - Lint: none. Run: the dry run.
    - _Requirements: 17.4, 17.5, 17.6, 17.7_
  - [x] 13.15 Push `feature/prologue` and `gh-pages` with explicit refspecs
    - Run `git fetch origin`. Check `git merge-base --is-ancestor origin/feature/prologue feature/prologue`; if it
      fails, stop and report both tips (do not merge or reset). If `git merge-base --is-ancestor origin/gh-pages
      gh-pages` succeeds, run `git push origin refs/heads/gh-pages:refs/heads/gh-pages`; if not, stop and report both
      tips.
    - Run `git push origin refs/heads/feature/prologue:refs/heads/feature/prologue` and confirm
      `git rev-parse --abbrev-ref feature/prologue@{upstream}` prints `origin/feature/prologue`. Push no other branch.
      Never run `git push` without a refspec, never push `main`, use no `--force`, no `--force-with-lease` and no `+`
      refspec. Open no pull request.
    - Add the push result (both tips before and after) to the task 13 sub-entry of `docs/progress.md`, commit it
      (`docs(prologue): pass push result`) and push `feature/prologue` again with the same explicit refspec.
    - The publish and the pushes are left to the orchestrator if the sandbox blocks them.
    - Lint: none. Run: none.
    - _Requirements: 17.4, 17.5, 17.6, 17.7, 18.3_

- [x] 14. Fixes from the live Chrome check (Req 22)
  - Scope: two fixes found in a live Chrome check. (1) BUG, blocks the merge: after the prologue the corridor view
    stays frozen on a zoomed-in wall until key 4 (post pass off) is pressed. The cause is the shared PostRect
    `ShaderMaterial` in `ps1_viewport.tscn` (a `sub_resource` without `resource_local_to_scene`): the prologue's
    PS1Viewport overwrote the corridor viewport's `source_tex`, then its viewport was freed. (2) The text stage shows
    one line at a time in the `DayLabel` position and style. Tasks 1 to 13 stay checked and are not renumbered. No
    sub-task has a `*` marker. Branch `feature/prologue`; never `main`.
  - Allowed files, and no others: `game/addons/ps1_resurrect/nodes/ps1_viewport.gd`,
    `game/addons/ps1_resurrect/CHANGELOG.md`, `game/lost_souls/ui/prologue_info.gd`, `prologue.gd` and `prologue.tscn`,
    the test files named below (and every test file the grep in 14.5 finds), `docs/web-build.md`, `docs/progress.md`,
    `.kiro/specs/prologue/` and the `.uid` files of new scripts. After every commit run
    `git diff --name-only HEAD~1 HEAD`; any other path is a stop. The addon check of earlier tasks
    (`git diff origin/main -- game/addons` is empty) is replaced by: `git diff origin/main --name-only -- game/addons`
    lists only `game/addons/ps1_resurrect/nodes/ps1_viewport.gd` and `game/addons/ps1_resurrect/CHANGELOG.md`. The
    addon must still depend on no game code (`test_addon_boundary.gd`).
  - Nothing is pushed before 14.8. The `v1.0.0` tag is the user's; do not create or move any tag.
  - [x] 14.1 Fix the shared PostRect material in the addon and add the CHANGELOG line
    - Run `git status --porcelain` (expect empty) and `git branch --show-current` (expect `feature/prologue`). Run
      the whole suite once and record the baseline total B14 in the commit body (expect the total recorded in
      task 13.12). Read `ps1_viewport.gd` and `ps1_viewport.tscn` first.
    - `game/addons/ps1_resurrect/nodes/ps1_viewport.gd`, in `_ready()`: when `_post_rect.material` is a
      `ShaderMaterial`, assign `_post_rect.material = mat.duplicate()` (typed `ShaderMaterial`) and call
      `set_shader_parameter("source_tex", _sub_a.get_texture())` on the copy. Keep the warning branch for a missing
      material. Change nothing else in the file and do not edit `ps1_viewport.tscn` (an editor save could lose a
      scene flag; the code fix is the one that counts). Add no reference to game code.
    - `game/addons/ps1_resurrect/CHANGELOG.md`: add an `Unreleased` heading above the `1.0.0` entry with one fixed
      line: each PS1Viewport now uses its own copy of the post-pass material, so two viewports no longer share one
      `source_tex`. Leave the `1.0.0` entry as it is. Read `test_addon_release_files.gd` first; if it checks the
      CHANGELOG, keep the format it expects.
    - Run `git diff origin/main --name-only -- game/addons`; expect exactly the two files above.
    - Run the Import recipe twice.
    - Lint: formatter then linter on `game/addons/ps1_resurrect/nodes/ps1_viewport.gd`.
    - Run: `-a res://tests/test_addon_boundary.gd` and `-a res://tests/test_addon_release_files.gd`; 0 failures,
      0 orphans.
    - Commit: `fix(addon): each PS1Viewport owns its post-pass material`.
    - _Requirements: 22.1, 22.5, 22.6_
  - [x] 14.2 Write `test_ps1_viewport_material.gd` (addon side)
    - Create `game/tests/test_ps1_viewport_material.gd` (`extends GdUnitTestSuite`, tag `# Feature: prologue`) with
      two tests: `test_two_viewports_have_different_post_materials` and `test_each_viewport_binds_its_own_texture`.
      Instance `res://addons/ps1_resurrect/nodes/ps1_viewport.tscn` twice (`auto_free`, `add_child`), await two
      process frames, then read each instance's PostRect material through `content_root()`'s sibling
      `SubViewportB/PostRect`. Assert the two materials are different objects, and each `source_tex` shader parameter
      equals that instance's own `content_root()` texture (`(content_root() as SubViewport).get_texture()`), and that
      the two textures differ. The test uses no game script.
    - Lint: formatter then linter on `game/tests/test_ps1_viewport_material.gd`.
    - Run the Import recipe twice and commit the `.uid`.
    - Run: `-a res://tests/test_ps1_viewport_material.gd`; expect 2 tests, 0 failures, 0 orphans.
    - Commit: `test(addon): PS1Viewport instances do not share a post-pass material`.
    - _Requirements: 22.1, 22.2_
  - [x] 14.3 Write `test_prologue_post_binding.gd` (real flow) and prove it guards
    - Create `game/tests/test_prologue_post_binding.gd` (`extends "res://tests/stalker_smoke_base.gd"`) with the
      same `before_test` and `after_test` as `test_prologue_flow.gd` (reset prologue and controls seen, release
      every pressed action). Spawn `Day1Scene` with `_spawn_manual(false, true)`, so the real prologue opens. Do not
      use a stand-in scene or a hand-built second viewport.
    - Two tests: `test_corridor_binding_survives_the_natural_finish` (title click, then `Prologue.advance` in steps
      through SINKING, TEXT and DAY 1 until `stage()` is DONE, then await two process frames) and
      `test_corridor_binding_survives_a_skip` (title click, advance into SINKING, then a click skip; then a second
      scene for an Esc skip in the same test). After each finish assert the corridor `PS1Viewport`'s PostRect material
      `source_tex` equals the corridor's own `content_root()` texture, that the material is not the Prologue's
      viewport material (freed by then), and that the texture is a live `ViewportTexture` of an existing viewport.
    - **Guard proof.** Temporarily revert the fix: in `ps1_viewport.gd` replace the duplicate with the shared
      material (bind `source_tex` on `_post_rect.material` directly). Run `-a res://tests/test_prologue_post_binding.gd`
      and `-a res://tests/test_ps1_viewport_material.gd`; confirm they FAIL, and copy the failing assertion lines into
      the commit body. Restore the `duplicate()` line exactly (`git diff --stat -- game/addons` must then be empty
      against `HEAD`), run both suites again and confirm they pass. Never commit the reverted state.
    - Lint: formatter then linter on `game/tests/test_prologue_post_binding.gd`.
    - Run the Import recipe twice and commit the `.uid`.
    - Run: `-a res://tests/test_prologue_post_binding.gd`; expect 2 tests, 0 failures, 0 orphans.
    - Commit: `test(prologue): corridor post binding survives the real prologue flow`.
    - _Requirements: 22.3, 22.4_
  - [x] 14.4 Change the `PrologueInfo` timing and the `Prologue` text stage
    - `game/lost_souls/ui/prologue_info.gd`: add `LINE_SLOT_S = 3.0`, `LAST_LINE_SLOT_S = 4.0`, `LINE_FADE_S = 0.5`;
      set `DAY_START_S = 4.0 * LINE_SLOT_S + LAST_LINE_SLOT_S` (16.0), `TEXT_S = DAY_START_S + DAY_FADE_S` (17.0);
      `TOTAL_S = SINKING_S + TEXT_S` (29.0). Remove `LINE_INTERVAL_S`, `LAST_LINE_HOLD_S`, `LINE_FADE_IN_S`,
      `LINES_FADE_OUT_S` and `LAST_LINE_START_S`. Rewrite `line_alpha(index, text_t)` as in the design (in over
      `LINE_FADE_S`, hold, out over `LINE_FADE_S`, 0.0 after its slot) and `lines_alpha(text_t)` as the maximum over
      the five lines. Change no string, no order, no other constant.
    - `game/lost_souls/ui/prologue.tscn` and `prologue.gd`: replace `LinesBox` and the five `Line0` to `Line4` labels
      with one `LineLabel` in `TextScreen`, in the same container type, position, font, colour and alignment as
      `DayLabel`, with `AUTOWRAP_WORD_SMART` and a width cap of 90 percent of the window. Use the `DayLabel` font size
      if the longest line fits at 1024x600 with 24 px margins; otherwise the largest smaller size that fits, and
      record it in the commit body. `_update_visuals()` sets the text to `TEXT_LINES[i]` for the line whose
      `line_alpha` is above 0.0 and sets the label alpha from `line_alpha(i, t)`. Remove the `_lines_box` reference
      and the code that built five labels. The DAY 1 fade, the black background, the skip rules, `reveal_started` at
      `DAY_START_S` and `_finish()` are unchanged. No `Tween`.
    - Grep `game/lost_souls` for `LINE_INTERVAL_S`, `LAST_LINE_HOLD_S`, `LINE_FADE_IN_S`, `LINES_FADE_OUT_S`,
      `LAST_LINE_START_S` and `_lines_box`; expect no hit. Do not write a forbidden real name.
    - Run the Import recipe twice and commit any `.uid`.
    - Lint: formatter then linter on `prologue_info.gd` and `prologue.gd`.
    - Run: none (the tests change in 14.5; the suite is red between 14.4 and 14.5).
    - Commit: `feat(prologue): one text line at a time, 3 s slots, 29 s total`.
    - _Requirements: 22.7, 22.8, 22.9, 22.10, 22.13, 22.14, 22.15_
  - [x] 14.5 Update the timing, layout, flow, gating and property tests
    - `game/tests/test_prologue_info.gd`: edit `test_timing_constants_and_text_total` (`LINE_SLOT_S` 3.0,
      `LAST_LINE_SLOT_S` 4.0, `LINE_FADE_S` 0.5, `DAY_START_S` 16.0, `TEXT_S` 17.0, `TOTAL_S` 29.0) and
      `test_stage_at_boundaries_and_negative_time` (boundaries 11.999, 12.0, 28.999, 29.0). Rewrite
      `test_line_alpha_fades_in_one_at_a_time` as Property 9, "One line at a time": `seed(42)`, 500 iterations, for
      any text time from 0.0 to `TEXT_S` at most one `line_alpha(0..4, t)` is above 0.0 and each is in 0.0 .. 1.0.
      Rewrite `test_last_line_holds_three_seconds_before_the_day_one_fade` so that each line reaches 1.0 during its
      hold (2.0 s for lines 1 to 4, 3.0 s for line 5, sampled inside the hold) and the line order is unchanged. Edit
      `test_fade_alphas_stay_in_range_and_black_never_returns` to drop any `lines_alpha` monotonic claim. Keep
      `test_text_lines_match_the_exact_strings` unchanged. The file stays at 10 tests.
    - `game/tests/test_prologue_layout.gd`: replace the two text-line tests with one-label versions at 1152x648 and
      1024x600 (same test names): one visible `LineLabel`, centred in the `DayLabel` position and style, the longest
      of the five lines inside the window with at least 24 px to each edge and centred within 2 px, and no other line
      label visible. The file stays at 7 tests. Edit nothing else.
    - Run `Select-String` over `game/tests` for `LINE_INTERVAL_S`, `LAST_LINE_HOLD_S`, `LINE_FADE_IN_S`,
      `LINES_FADE_OUT_S`, `LAST_LINE_START_S`, `_lines_box`, `Line0`, `TEXT_S`, `DAY_START_S`, `TOTAL_S`, `SINKING_S`
      and a hard-coded `12.0`, `8.0`, `19.` and `20.0`. Known users: `prologue_flow_base.gd`, `test_prologue_flow.gd`,
      `test_prologue_flow_view.gd`, `test_prologue_gating.gd`, `test_prologue_gating_view.gd`,
      `test_prologue_properties.gd`, `test_day_line.gd`. Replace a hard-coded time by the constant, and check that
      no click or advance sits at a time that is now in another stage (the text stage runs from 12.0 to 29.0 and the
      DAY 1 fade from 28.0). Never loosen an assertion.
    - Run the test for the click skip during the text and during the DAY 1 fade: both still skip at the new times.
    - Lint: formatter then linter on every edited test file.
    - Run: each affected suite once: `test_prologue_info.gd` (10 tests), `test_prologue_layout.gd` (7),
      `test_prologue_flow.gd` (17), `test_prologue_flow_view.gd`, `test_prologue_gating.gd` (19),
      `test_prologue_gating_view.gd`, `test_prologue_properties.gd` (2), `test_day_line.gd` (5); 0 failures, 0 orphans.
    - Commit: `test(prologue): one-line text timing, layout and flow times`.
    - _Requirements: 22.8, 22.9, 22.10, 22.11, 22.12, 22.13, 22.14, 22.15, 22.16_
  - [x] 14.6 Checkpoint - Ensure all tests pass
    - Run the whole suite; expect B14 + 4 tests (2 in `test_ps1_viewport_material.gd`, 2 in
      `test_prologue_post_binding.gd`), 0 failures, 0 orphans. Delete the log and `game/reports/` with a separate
      command.
    - Run `git diff origin/main --name-only -- game/addons`; it must list only `ps1_viewport.gd` and `CHANGELOG.md`.
      Run `git diff origin/main --stat -- .kiro/steering/product.md`; it must be empty. Run
      `git diff --name-only origin/feature/prologue` and confirm every path is in the allowed list of task 14. Run the
      `Select-String` scan of `game/lost_souls` for the twelve names again.
    - Ask the user if questions arise.
    - _Requirements: 15.3, 22.5_
  - [x] 14.7 Update the docs, re-export, scan the pack and check the budgets
    - Run `tools/export_web.ps1` with `GODOT_PATH` set to the console Godot 4.7.2; expect exit 0, no forbidden
      fragment in the pack scan, every size budget holding (total 50 MB, `index.pck` 8 MB, zip 15 MB) and the same file
      names in `build/web/`. Search `build/web/index.pck` for `ps1_viewport`, `prologue_info` and `sinking_shot` as in
      task 9.1; if absent, stop. Record the sizes of `index.pck`, `build/web/` and the zip. Add no file to the export
      presets.
    - `docs/web-build.md`, prologue section: add the bug and the fix (the shared PostRect material, the symptom of a
      corridor frozen on a zoomed-in wall until key 4, the `duplicate()` in `PS1Viewport._ready()`, the new addon
      CHANGELOG line under `Unreleased`) and the new text stage (one line at a time, 3.0 s per line and 4.0 s for the last,
      then the DAY 1 fade, 29 s in all). Add a browser recheck row for the user: in Chrome, after the prologue the
      corridor is visible and moves, then press 4 twice (post pass off, then on) and the corridor stays correct. Mark it
      NOT VERIFIED until the user reports. Firefox stays deferred. State no Firefox result and no browser frame-rate
      result, and do not call the fix verified in a browser.
    - `docs/progress.md`: a sub-entry under the task 13 entry for task 14 with the cause, the fix, the addon diff
      (two files), the new tests and the guard proof result, the new text timing, the whole-suite total, the pack scan
      result and the sizes; the status is NOT VERIFIED until the user rechecks in Chrome; the push result is added in
      14.8.
    - Match the CRLF endings of both files and check `git diff` shows only the intended lines.
    - Lint: none (markdown). Run: the export script.
    - Commit: `docs(prologue): material fix and one-line text stage (web-build, progress, sizes)`.
    - _Requirements: 17.1, 17.2, 17.3, 18.1, 18.2, 18.3_
  - [x] 14.8 Publish from a clean tree (the orchestrator) and push
    - Run `git add -- game/addons game/lost_souls game/tests .kiro` and commit anything staged
      (`chore(prologue): refresh import state`). Run `git status --porcelain`; it must be empty or stop. Run
      `tools/publish_web.ps1 -DryRun`.
    - The orchestrator runs `tools/publish_web.ps1` from that clean tree and confirms one new `gh-pages` commit
      labelled `Publish web build from <short hash>` with no `-dirty` suffix. Do not run the script yourself and do not
      edit `gh-pages` by hand.
    - Run `git fetch origin`. Check `git merge-base --is-ancestor origin/feature/prologue feature/prologue`; if it
      fails, stop and report both tips (do not merge or reset). If `git merge-base --is-ancestor origin/gh-pages
      gh-pages` succeeds, run `git push origin refs/heads/gh-pages:refs/heads/gh-pages`; if not, stop and report both
      tips. Run `git push origin refs/heads/feature/prologue:refs/heads/feature/prologue` and confirm
      `git rev-parse --abbrev-ref feature/prologue@{upstream}` prints `origin/feature/prologue`. Push no other branch.
      Never run `git push` without a refspec, never push `main`, use no `--force`, no `--force-with-lease` and no `+`
      refspec. Open no pull request.
    - Add the push result (both tips before and after) to the task 14 sub-entry of `docs/progress.md`, commit it
      (`docs(prologue): material fix push result`) and push `feature/prologue` again with the same explicit refspec.
    - The publish and the pushes are left to the orchestrator if the sandbox blocks them.
    - Lint: none. Run: the dry run.
    - _Requirements: 17.4, 17.5, 17.6, 17.7, 18.3_

## Notes

- **No optional tasks.** Every test sub-task is required and none is marked with `*`. Task 8 is optional in the
  product sense (the HUD line), queued last among the code tasks, and still a normal task.
- **One Godot task per wave.** The graph serialises every task that runs Godot (import, tests, export). Only the
  three docs tasks share a wave, because they edit different files and do not run Godot.
- **5.1 and 5.2 are one commit.** The suite is red between them: 5.1 turns the prologue on by default and 5.2
  turns it off in the helpers. Likewise 3.1 and 3.2 are one commit.
- **Same-file sequences.** `day1_scene.gd` is written by 5.1 and again by 8.1 in separate waves.
  `test_prologue_forbidden_names.gd` is written by 1.4 and extended by 4.2. `docs/progress.md` is written by
  10.2 and again by 11.1.
- **Existing tests checked and left alone:** `test_controls_card_scene.gd`, `test_controls_card_properties.gd`,
  `test_quirk_panel_scene.gd`, `test_stalker_smoke.gd`, `test_main_scene.gd`. See design.md Group K.
- **What this plan does not prove:** the look of the shot, the audio unlock, pointer lock, the console and 60 fps
  in a real browser. They are the user's checks and stay NOT VERIFIED.
- **Fiction check.** The twelve names appear only in `docs/prologue-references.md`, `.kiro/specs/prologue/` and
  `game/tests/test_prologue_forbidden_names.gd`.

- **Capsize rework (task 12).** Group 12 replaces the first build's shot motion and geometry. The suite is red
  between 12.1 and 12.3 by design; every task in the group runs only its own suites until 12.6. The sea shader is an
  inline string, so no new file is added. Tasks 1 to 11 stay as they were.

- **Camera and timing pass (task 13).** Camera and timing only, no new geometry. Bow along +X, roll toward +Z, camera
  on +Z at about 45 degrees from the bow; `CAMERA_MAX_SPEED` 15 m/s. Task 13.9 (stars and cliffs at three
  distances) is optional in the product sense only: it is a normal task, last before the merge, docs and publish,
  and the user can delete it. The merge in 13.10 is a merge commit of `origin/main` (`ded6978`): no rebase, no force
  push. The three docs-and-export steps (13.11, 13.13, 13.14) and the pushes (13.15) are left to the orchestrator if
  the sandbox blocks them.

- **Fixes from the live Chrome check (task 14).** 14.1 is an addon change (`ps1_viewport.gd` and `CHANGELOG.md` only, under `Unreleased`): `PS1Viewport._ready()` duplicates the PostRect material so each instance binds its own `source_tex`. The old rule that the addon diff is empty is replaced by "only `ps1_viewport.gd` and `CHANGELOG.md` differ". 14.3 proves its test guards by reverting the `duplicate()` line, seeing it fail and restoring it. The suite is red between 14.4 and 14.5. 14.7 records the fix as NOT VERIFIED until the user rechecks in Chrome (corridor after the prologue, then key 4 twice); Firefox stays deferred. The publish and the pushes in 14.8 are left to the orchestrator if the sandbox blocks them.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1"] },
    { "id": 1, "tasks": ["1.2"] },
    { "id": 2, "tasks": ["1.3"] },
    { "id": 3, "tasks": ["1.4"] },
    { "id": 4, "tasks": ["2.1"] },
    { "id": 5, "tasks": ["2.2"] },
    { "id": 6, "tasks": ["2.3"] },
    { "id": 7, "tasks": ["2.4"] },
    { "id": 8, "tasks": ["3.1"] },
    { "id": 9, "tasks": ["3.2"] },
    { "id": 10, "tasks": ["4.1"] },
    { "id": 11, "tasks": ["4.2"] },
    { "id": 12, "tasks": ["5.1"] },
    { "id": 13, "tasks": ["5.2"] },
    { "id": 14, "tasks": ["5.3"] },
    { "id": 15, "tasks": ["5.4"] },
    { "id": 16, "tasks": ["6.1"] },
    { "id": 17, "tasks": ["8.1"] },
    { "id": 18, "tasks": ["8.2"] },
    { "id": 19, "tasks": ["9.1"] },
    { "id": 20, "tasks": ["9.2"] },
    { "id": 21, "tasks": ["10.1", "10.2", "10.3"] },
    { "id": 22, "tasks": ["11.1"] },
    { "id": 23, "tasks": ["12.1"] },
    { "id": 24, "tasks": ["12.2"] },
    { "id": 25, "tasks": ["12.3"] },
    { "id": 26, "tasks": ["12.4"] },
    { "id": 27, "tasks": ["12.5"] },
    { "id": 28, "tasks": ["12.6"] },
    { "id": 29, "tasks": ["12.7"] },
    { "id": 30, "tasks": ["12.8"] },
    { "id": 31, "tasks": ["13.1"] },
    { "id": 32, "tasks": ["13.2"] },
    { "id": 33, "tasks": ["13.3"] },
    { "id": 34, "tasks": ["13.4"] },
    { "id": 35, "tasks": ["13.5"] },
    { "id": 36, "tasks": ["13.6"] },
    { "id": 37, "tasks": ["13.7"] },
    { "id": 38, "tasks": ["13.8"] },
    { "id": 39, "tasks": ["13.9"] },
    { "id": 40, "tasks": ["13.10"] },
    { "id": 41, "tasks": ["13.11"] },
    { "id": 42, "tasks": ["13.12"] },
    { "id": 43, "tasks": ["13.13"] },
    { "id": 44, "tasks": ["13.14"] },
    { "id": 45, "tasks": ["13.15"] },
    { "id": 46, "tasks": ["14.1"] },
    { "id": 47, "tasks": ["14.2"] },
    { "id": 48, "tasks": ["14.3"] },
    { "id": 49, "tasks": ["14.4"] },
    { "id": 50, "tasks": ["14.5"] },
    { "id": 51, "tasks": ["14.6"] },
    { "id": 52, "tasks": ["14.7"] },
    { "id": 53, "tasks": ["14.8"] }
  ]
}
```
