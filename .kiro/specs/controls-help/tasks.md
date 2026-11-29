# Implementation Plan: controls-help

## Overview

This plan adds the Day 1 controls card and the Tab panel's Controls line. A new `ControlsInfo` script holds
the one table of controls. A new `Day1ControlsCard` overlay shows it at the first start and closes on the
first left click, which also captures the mouse. `day1_scene.gd` pauses the Player and Stalker while the card
is open, no longer captures the mouse in `_ready()`, starts the 5 s hint after the card closes, and shows the
card only once per session. `Day1QuirkPanel` gets one `ControlsLine` label. Then the web build is
re-exported, republished and pushed, and three docs are updated.

**Implementation language: GDScript** (the design gives concrete GDScript, as in every prior spec).
PowerShell 5.1-compatible for the existing `tools/` scripts.

**Branch:** `feature/controls-help`, created from `main` (tip `0263c25`). Kiro works on `feature/*`
branches (`AGENTS.md`). Commit small focused changes. Merge only through a pull request; the Agent opens
none. Never push `main`.

**Every test task is required. No task carries a `*` marker.**

**Not touched by any task:** `game/addons/ps1_resurrect/`, `player.gd`, `flashlight.gd`, `stalker.gd`,
`stalker_logic.gd`, `day1_hud.gd`, `day1_hud.tscn`, `project.godot`, the `[autoload]` list.

Design points every task must honor:
- **One source.** All key text, descriptions, title, footer and the Tab line come from `ControlsInfo`.
  No string is copied into the card, the panel or a test (tests compare against `ControlsInfo`).
- **The click is the capture.** `_ready()` makes no Capture_Request. The Card_Click handler closes the card,
  calls `_capture_mouse()` and marks the event handled, with no `await` and no deferred call.
- **Seen flag.** `static var _controls_seen` on `Day1Scene`; `static func reset_controls_seen()`; no autoload
  and no `GameState` field.
- **Esc, Tab and 1-6 are ignored while the card is open.** Only a left button press closes it.
- **Existing tests keep working** through the `show_controls_card = false` seam (task 3.2).

Project code rules that apply to every GDScript task below:
- Static typing on all variables, parameters and return values; explicitly type locals.
- Keep every function under 40 lines. Use `@onready` for node references; never call `get_node` in
  `_process`. Use `delta` for timers.
- Read input only through the Input Map or typed event classes; no hardcoded key.
- Prefix private members with an underscore. `ControlsInfo` and `Day1ControlsCard` get `class_name`;
  `day1_scene.gd` keeps its no-`class_name` convention.
- No `FileAccess` writes, no `user://` (not even in a comment: `test_web_safety_scan.gd` scans for it), no
  network call, no analytics, no `Tween`.
- gdlint order in `day1_scene.gd`: consts, then static vars, then public vars, then private vars.

Repo gotchas carried from the prior specs:
- Write every `.gd` with **real tab** indentation, **UTF-8 without a BOM**, using the file-writing tool.
  **Never** use a PowerShell here-string. Write `.tscn` UTF-8 without a BOM with LF newlines.
- **Lint recipe** (from the repo root, for each edited `.gd`; gdlint limits: at most 20 public methods and
  1000 lines per file):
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
- Reset `GameState` and `AudioManager` in `before_test` and `after_test` (the base class does); release every
  action a test pressed.
- Do not touch any existing `.ogg`.
- **Baseline.** `docs/progress.md` records 372 tests, 0 failures after the web-audio-bus-layout work.
  Confirm the current total before starting. Expected after this plan: 407 (372 + 9 + 7 + 16 + 1 + 2).

## Tasks

- [x] 1. Add `ControlsInfo`, the single source of the controls (Req 1)
  - [x] 1.1 Create `controls_info.gd`
    - Confirm `git branch --show-current` prints `feature/controls-help` and `git status --porcelain` is
      empty. Run the whole suite once and record the baseline total (expect 372).
    - Create `game/lost_souls/ui/controls_info.gd` exactly as in the design: `class_name ControlsInfo`,
      `extends RefCounted`, `TITLE` ("CONTROLS"), `FOOTER` ("Click to start"), `SUMMARY_PREFIX`
      ("Controls: "), the eight-row `ROWS` constant in the required order, `static func summary_line()`
      and `static func panel_line()`. Do not register it as an autoload.
    - Run the Import recipe twice and commit the `.uid`.
    - Lint: formatter then linter on `game/lost_souls/ui/controls_info.gd`.
    - Run: the Import recipe (the Run recipe comes with 1.2).
    - Commit: `feat(controls-help): add ControlsInfo table`.
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.7_
  - [x] 1.2 Write `test_controls_info.gd`
    - Create `game/tests/test_controls_info.gd` (`extends GdUnitTestSuite`, tag
      `# Feature: controls-help`) with the nine Group A tests: `test_table_has_the_eight_rows_in_order`,
      `test_only_the_mouse_row_has_no_actions`, `test_summary_line_text`,
      `test_summary_line_is_exactly_the_flagged_rows` (Property 3),
      `test_panel_line_has_the_prefix`, `test_every_action_exists_in_the_input_map`,
      `test_key_text_matches_the_input_map_bindings` (Property 2), `test_every_listed_action_is_read_by_game_code`
      (Property 4) and `test_controls_info_is_not_an_autoload`.
    - Property 2 detail: for each row with actions, take each action's `InputMap.action_get_events` key
      events, name the key with `OS.get_keycode_string` (use `physical_keycode`, or `keycode` when the
      physical one is 0, as for the built-in `ui_cancel`), map "Escape" to "Esc", join with a space, or
      write "first-last" when the six names are consecutive digits; compare with the row's `keys`. If a
      row fails because the real binding differs, fix the table, not the test, and report it.
    - Property 4 detail: read `.gd` files under `res://lost_souls/` with `FileAccess.open(..., READ)` and
      check the action name appears. Add no write access.
    - Tag each property test with `# Feature: controls-help, Property N: <title>` and
      `# Validates: Requirements ...`. Tables loop over every row; no fuzzer is needed.
    - Lint: formatter then linter on `game/tests/test_controls_info.gd`.
    - Run: `-a res://tests/test_controls_info.gd`; expect 9 tests, 0 failures, 0 orphans.
    - Commit: `test(controls-help): ControlsInfo table, summary and Input Map checks`.
    - _Requirements: 1.1, 1.2, 1.3, 1.5, 1.6, 1.7, 7.5, 8.1_

- [x] 2. Build the `Day1ControlsCard` scene (Req 2)
  - [x] 2.1 Create `day1_controls_card.gd` and `.tscn`
    - Create `game/lost_souls/ui/day1_controls_card.gd` exactly as in the design (`class_name
      Day1ControlsCard`, `extends CanvasLayer`, signals `card_opened` and `card_closed`,
      `COLOR_DESCRIPTION` (0.6 grey), `_ready()` setting the title and footer from `ControlsInfo` and
      calling `_build_rows()`, `open()` and `close()` that return when already in that state,
      `is_open()`).
    - Create `game/lost_souls/ui/day1_controls_card.tscn` with the container tree from the design:
      `CanvasLayer` (layer 20, `visible = false`, script) > `Center` (`CenterContainer`, full-rect anchors,
      `mouse_filter` ignore) > `Panel` (`PanelContainer`, dark `StyleBoxFlat` bg (0, 0, 0, 0.75),
      `mouse_filter` ignore) > `Margin` (`MarginContainer`, 12 px all sides) > `Content`
      (`VBoxContainer`) > `Title` (`Label`, centred), `ControlsGrid` (`GridContainer`, `columns = 2`,
      `theme_override_constants/h_separation = 24`), `Footer` (`Label`, centred). No hand-placed offsets
      inside `Panel`, no `Tween`, no custom font. Leave the label texts empty in the scene (the script
      sets them).
    - Run the Import recipe twice and commit the `.uid` files.
    - Lint: formatter then linter on `game/lost_souls/ui/day1_controls_card.gd`.
    - Run: the Import recipe; then the whole suite must still pass (no scene uses the card yet).
    - Commit: `feat(controls-help): add Day1ControlsCard scene`.
    - _Requirements: 2.2, 2.3, 2.4, 2.5, 2.7_
  - [x] 2.2 Write `test_controls_card_layout.gd`
    - Create `game/tests/test_controls_card_layout.gd` (`extends GdUnitTestSuite`) modelled on
      `test_quirk_panel_layout.gd`: `before_test` builds a 1152x648 `SubViewport`, adds the card, calls
      `open()`, awaits two process frames; `after_test` frees the viewport.
    - Add the seven Group B tests: `test_card_texts_come_from_controls_info`,
      `test_description_cells_are_grey_0_6_and_key_cells_are_default`,
      `test_card_layout_inside_panel_at_1152x648`, `test_card_layout_inside_panel_at_1024x600` (resize the
      `SubViewport`, await two frames, run the same helper), `test_card_is_centred_at_both_sizes`,
      `test_card_has_no_empty_band` (footer bottom plus 12 px within about 2 px of the panel bottom) and
      `test_card_is_on_layer_20_and_hidden_until_opened`.
    - The helper asserts: the `Panel` rect encloses the `Title`, `ControlsGrid` and `Footer` rects; the grid
      top is at or below the title bottom; the footer top is at or below the grid bottom; the `Panel` rect is
      inside the viewport rect; 16 grid cells; no cell text is empty.
    - Lint: formatter then linter on `game/tests/test_controls_card_layout.gd`.
    - Run: `-a res://tests/test_controls_card_layout.gd`; expect 7 tests, 0 failures, 0 orphans.
    - Commit: `test(controls-help): card layout at 1152x648 and 1024x600`.
    - _Requirements: 1.4, 2.2, 2.3, 2.4, 2.5, 2.6_

- [x] 3. Wire `day1_scene.gd` and update the spawn helpers (Req 2 to 7)
  - [x] 3.1 Edit `day1_scene.gd`
    - Add `CONTROLS_CARD_SCENE`, `static var _controls_seen`, `static func reset_controls_seen()`,
      `var show_controls_card: bool = true`, `_controls_card` and `_capture_requested`, in gdlint order.
    - `_ready()`: remove `_hud_node.show_hint()` and `_capture_mouse()`; call `_begin_session()` after
      `_resolve_nodes()` and before `_bind_audio()`.
    - Add `_bind_controls_card()` (called at the end of `_resolve_nodes()`, after `_bind_quirk_panel()`),
      `_begin_session()`, `_card_open()`, `_overlay_open()`, `_pause_actors()`, `_restore_actors()`,
      `_on_controls_card_opened()`, `_on_controls_card_closed()`, `_handle_card_input()` and
      `is_mouse_capture_requested()`, as in the design.
    - Rewrite `_on_quirk_panel_opened()` and `_on_quirk_panel_closed()` to use `_pause_actors()` and
      `_restore_actors()` (same behaviour; keep the field names `_player_mode_before_panel` and
      `_stalker_mode_before_panel`).
    - `_input`: add the card branch right after the ended, caught and door guard. `_process`: replace the
      quirk-panel early return with `if _overlay_open(): return`, after `advance_hint(delta)`.
      `_toggle_quirk_panel`: return when `_card_open()`. `_capture_mouse`: return when `_ended or
      _card_open()`, else set `_capture_requested = true`. `_release_mouse`: set it to false.
    - Do not edit any other function. Keep every function under 40 lines.
    - Run the Import recipe twice. Do not run the suites yet (the helpers change in 3.2).
    - Lint: formatter then linter on `game/lost_souls/level/day1_scene.gd`.
    - Commit together with 3.2 (the suite is red between them).
    - _Requirements: 2.1, 2.8, 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 5.1,
      5.2, 5.3, 6.1, 6.2, 6.3, 7.1, 7.2, 7.3, 7.4, 7.5_
  - [x] 3.2 Update the existing spawn helpers
    - `game/tests/stalker_smoke_base.gd`: `_spawn_day1(with_card: bool = false)` sets
      `scene.set("show_controls_card", with_card)` next to `auto_restart` and before `add_child`;
      `_spawn_manual(with_card: bool = false)` and `_restart_scene(old_scene, with_card: bool = false)`
      pass it on. Existing callers keep the default.
    - `game/tests/test_day1_smoke.gd` (`_spawn_scene`) and `game/tests/test_audio_smoke.gd`
      (`_spawn_day1`): add `scene.set("show_controls_card", false)` next to `auto_restart`.
    - Edit no test body. In particular `test_quirk_panel_scene.gd` (the six hint tests),
      `test_stalker_smoke.gd` and `test_main_scene.gd` stay as they are.
    - Run: the whole suite; expect 372 + 9 + 7 = 388 tests, 0 failures, 0 orphans. If any existing test
      fails, find out whether it spawns the scene without these helpers and fix the spawn, never the
      assertion.
    - Lint: formatter then linter on the three test files.
    - Commit: `feat(controls-help): show the controls card once; no capture in _ready` (3.1 and 3.2).
    - _Requirements: 6.3, 9.2_
  - [x] 3.3 Write `test_controls_card_scene.gd`
    - Create `game/tests/test_controls_card_scene.gd` (`extends "res://tests/stalker_smoke_base.gd"`). In
      `before_test` and `after_test` call `super` and then
      `(load("res://lost_souls/level/day1_scene.gd") as GDScript).call("reset_controls_seen")`; release
      `ps1_toggle_panel` and the six `ps1_toggle_*` actions in `after_test`. Spawn with
      `_spawn_manual(true)`. Helpers: a left-click event, a Tab event, an action event, the card of a scene.
    - Add the 16 Group C tests with the names in the design.
    - Details: `test_other_events_do_not_close_the_card` sends mouse motion, a right button press, a wheel
      press and the `ui_cancel` action; the card stays open and `is_mouse_capture_requested()` stays false.
      `test_hint_does_not_run_while_card_open` drives the scene's `_process` in 0.25 s steps for 10 s and
      asserts the `HintLine` is hidden. `test_hint_starts_after_close_and_runs_the_full_duration` clicks,
      then asserts visible after 19 steps (4.75 s) and hidden after the 20th. `test_no_card_after_a_catch_restart`
      clicks, calls `_request_restart()`, frees the scene (`queue_free` and a frame, as `_restart_scene`
      does), spawns a new one with `_spawn_manual(true)`, and asserts the card is closed, the hint is
      visible and `is_mouse_capture_requested()` is false. `test_focus_in_does_not_capture_while_card_open`
      calls `_notification(NOTIFICATION_APPLICATION_FOCUS_IN)` through `call`.
    - Never read `Input.mouse_mode` to assert a capture (headless always reads VISIBLE); use
      `is_mouse_capture_requested()`.
    - Lint: formatter then linter on `game/tests/test_controls_card_scene.gd`.
    - Run: `-a res://tests/test_controls_card_scene.gd`; expect 16 tests, 0 failures, 0 orphans. Then
      `-a res://tests/test_quirk_panel_scene.gd` to confirm the hint tests still pass.
    - Commit: `test(controls-help): card scene tests`.
    - _Requirements: 2.1, 2.8, 3.1, 3.2, 3.3, 3.4, 3.6, 3.7, 4.1, 4.2, 4.3, 4.4, 4.5, 4.7, 5.1, 6.1, 6.2,
      6.3, 7.1, 7.2, 7.3_
  - [x] 3.4 Write the process-mode property test
    - Create `game/tests/test_controls_card_properties.gd` (`extends "res://tests/stalker_smoke_base.gd"`)
      with `FUZZER_SEED = 42`, `FUZZER_ITERATIONS = 500` and the test
      `test_card_open_close_restores_process_mode_exactly` as in Group D: `seed(FUZZER_SEED)`,
      `FloatFuzzer.new(0.0, 1.0)`, the loop in the test body, five prior modes
      (`PROCESS_MODE_INHERIT`, `_PAUSABLE`, `_ALWAYS`, `_WHEN_PAUSED`, `_DISABLED`) for the Player and the
      Stalker, `_controls_card.open()` then a left-click event to `_input`, and a guard that the DISABLED
      prior value was drawn at least once per node.
    - Tag: `# Feature: controls-help, Property 1: Opening then closing the card restores process_mode
      exactly` and `# Validates: Requirements 3.1, 3.2, 3.3, 3.4, 3.5`.
    - Lint: formatter then linter on `game/tests/test_controls_card_properties.gd`.
    - Run: `-a res://tests/test_controls_card_properties.gd`; expect 1 test, 0 failures, 0 orphans.
    - Commit: `test(controls-help): property test for process_mode restore`.
    - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.5_

- [x] 4. Checkpoint - Ensure all tests pass
  - Run the whole suite; expect 388 + 16 + 1 = 405 tests, 0 failures, 0 orphans. Delete the log and
    `game/reports/`. Ask the user if questions arise.

- [x] 5. Add the Controls line to the Tab panel (Req 8)
  - [x] 5.1 Edit `day1_quirk_panel.tscn` and `.gd`
    - In `game/lost_souls/ui/day1_quirk_panel.tscn` add a `Label` named `ControlsLine` as the last child of
      `Panel/Margin/Content` (after `VolumeRow`), with `theme_override_colors/font_color = Color(0.6, 0.6, 0.6,
      1)` and `theme_override_font_sizes/font_size = 14`. Set the `Panel` height to a provisional 308:
      `offset_top = -154.0` and `offset_bottom = 154.0` (symmetric, so it stays centred).
    - In `day1_quirk_panel.gd` add `@onready var _controls_line: Label =
      $Panel/Margin/Content/ControlsLine` and set `_controls_line.text = ControlsInfo.panel_line()` in
      `bind()`. Change nothing else.
    - Run the Import recipe twice. Do not commit yet (5.2 sets the final size).
    - Lint: formatter then linter on `game/lost_souls/ui/day1_quirk_panel.gd`.
    - _Requirements: 8.1, 8.2, 8.5, 8.6_
  - [x] 5.2 Update `test_quirk_panel_layout.gd` and set the final size
    - Run `-a res://tests/test_quirk_panel_layout.gd`. Read the measured `Panel` height from the result
      (the content height is the margins plus the title, grid, volume row and `ControlsLine` plus the three
      `VBoxContainer` separations). Set `offset_top` and `offset_bottom` in the `.tscn` to the measured
      height divided by two, as symmetric integers (round the height up to an even number), so no empty
      band remains.
    - Change `test_panel_is_about_680x284_and_centred` to `test_panel_size_and_centring` and set
      `EXPECTED_PANEL_SIZE` to the measured size. Change `test_no_empty_band_under_volume_row` to
      `test_no_empty_band_under_controls_line` (the `ControlsLine` bottom plus 12 px within about 6 px of
      the `Panel` bottom). In `test_panel_layout_stays_inside_panel_at_window_size` also assert the
      `ControlsLine` rect is inside the `Panel` and its top is at or below the `VolumeRow` bottom.
    - Add `test_controls_line_text_and_style` (text equals `ControlsInfo.panel_line()`, font colour grey 0.6,
      font size 14) and `test_panel_fits_at_1024x600` (resize the `SubViewport` to 1024x600, await two
      frames, re-assert enclosure, order and centring). The file then has 7 tests.
    - Lint: formatter then linter on `game/tests/test_quirk_panel_layout.gd`.
    - Run: `-a res://tests/test_quirk_panel_layout.gd`, then `test_quirk_panel_smoke.gd`,
      `test_quirk_panel_scene.gd` and `test_quirk_panel_properties.gd`; all pass, 0 orphans.
    - Commit: `feat(controls-help): Controls line in the Tab panel`.
    - _Requirements: 8.1, 8.2, 8.3, 8.4, 8.5, 8.6_

- [x] 6. Checkpoint - Ensure all tests pass
  - Run the whole suite; expect 407 tests, 0 failures, 0 orphans. Run `git diff origin/main --stat` and
    confirm no file under `game/addons/ps1_resurrect/`, no `player.gd`, `flashlight.gd`, `stalker.gd`,
    `stalker_logic.gd`, `day1_hud.gd`, `day1_hud.tscn` and no `project.godot` change; confirm the
    `[autoload]` list is still `GameState` and `AudioManager`. Delete the log and `game/reports/`. Ask the
    user if questions arise.

- [ ] 7. Re-export and republish the web build (Req 10)
  - [x] 7.1 Re-export and scan the pack
    - Run `tools/export_web.ps1` with `GODOT_PATH` set to the console Godot 4.7.2 (see `docs/web-build.md`);
      expect exit 0, no forbidden fragment in the pack scan, every size budget holding and the same file
      names in `build/web/`. Record the `index.pck` size.
    - Search `build/web/index.pck` for the ASCII text `controls_info` and `day1_controls_card` (for example
      with `Select-String -Path ... -Pattern controls_info -SimpleMatch -Encoding ascii`). If absent, stop
      and report; do not publish.
    - Run: `tools/export_web.ps1`.
    - _Requirements: 10.1_
  - [-] 7.2 Commit, clear the import noise and republish `gh-pages`
    - Run `git add -- game/addons game/lost_souls game/tests .kiro` to clear the `.import` stat noise, then
      commit anything staged (`chore(controls-help): refresh import state` if needed). Run
      `git status --porcelain`; it must be empty. If it is not, stop and report.
    - Run `tools/publish_web.ps1 -DryRun`, then `tools/publish_web.ps1` from that clean tree. Confirm one
      new commit on top of the `gh-pages` tip with the message `Publish web build from <short hash>` and no
      `-dirty` suffix. Run the script yourself only if the sandbox allows it. If the sandbox blocks it, stop
      here, report that, and leave this step and task 9.1 to the orchestrator.
    - Run: `tools/publish_web.ps1`.
    - _Requirements: 10.2, 10.6_

- [ ] 8. Update the docs (Req 11)
  - Line endings: `docs/web-build.md` and `docs/progress.md` use CRLF; `docs/kiro-usage.md` is mixed. Match
    the surrounding lines in each file and check `git diff` shows only the intended lines.
  - [~] 8.1 Update `docs/web-build.md`
    - Add a status row: "Controls card at start, no mouse capture in `_ready()`: the startup pointer-lock
      error should now be gone. NOT VERIFIED until checked in real Chrome."
    - Browser checklist: add row C "Controls card shows at start; the first click closes it and captures
      the mouse; no pointer-lock error in the console before that click" and row D "Tab panel shows the
      Controls line and it fits at about 1024 x 600", Chrome and Firefox cells NOT VERIFIED (Firefox is
      deferred by the user). Reword the note under the checklist and check B: the startup capture attempt
      was removed, so the error should be gone; still NOT VERIFIED.
    - Canvas facts: replace "about 680 x 284 px" and the 700 x 300 minimum with the new measured size from
      task 5.2 (and a canvas about 20 px larger each way).
    - State nowhere that the card, the capture or the console is verified in a browser.
    - _Requirements: 11.1, 11.2, 11.3_
  - [~] 8.2 Update `docs/progress.md`
    - Append a session entry: what was built (card, `ControlsInfo`, Controls line, no capture in `_ready()`,
      once per session through a static var, hint after close), the verified controls table (all eight
      match), the files changed, the new test total (407, 0 failures), the headless `Input.mouse_mode`
      finding, the pack scan result, the published source hash, the open question (restart needs one
      click), and the push result (filled in task 9.1). Next: the user checks the card, the first-click
      capture and the console in real Chrome; Firefox deferred. Not verified: any browser result, 60 fps.
    - _Requirements: 11.4_
  - [~] 8.3 Update `docs/kiro-usage.md`
    - Add a bullet: Kiro (controls-help spec) built the controls card, `ControlsInfo`, the Tab panel line
      and the tests, including one property test (process_mode restore, seed 42, 500 iterations) and a test
      that checks the control table against the Input Map. No Claude code in this spec. The addon is
      untouched.
    - Commit the three docs as one commit: `docs(controls-help): web-build, progress, kiro-usage`.
    - _Requirements: 11.5_

- [ ] 9. Final check and push
  - [~] 9.1 Run the whole suite, then push with explicit refspecs
    - Run the whole suite once more; expect 407 tests, 0 failures, 0 orphans. Delete the log and
      `game/reports/`.
    - Run `git fetch origin`. For `gh-pages`: if `git merge-base --is-ancestor origin/gh-pages gh-pages`
      succeeds, run `git push origin refs/heads/gh-pages:refs/heads/gh-pages`; if not, stop and report both
      tips.
    - Run `git push origin refs/heads/feature/controls-help:refs/heads/feature/controls-help`, then
      `git branch --set-upstream-to=origin/feature/controls-help feature/controls-help`, and confirm
      `git rev-parse --abbrev-ref feature/controls-help@{upstream}` prints `origin/feature/controls-help`.
    - Never run `git push` without a refspec, never push `main`, use no `--force`, no `--force-with-lease`
      and no `+` refspec. Open no pull request.
    - Add the push result to the `docs/progress.md` entry and commit it; if that commit is made after the
      push, push the feature branch again with the same explicit refspec.
    - If task 7.2 was left to the orchestrator, leave this task to the orchestrator as well.
    - _Requirements: 10.3, 10.4, 10.5, 10.6, 11.4_

## Notes

- **No optional tasks.** Every test sub-task is required and none is marked with `*`.
- **One Godot task per wave.** The graph serialises every task that runs Godot (import, tests, export).
  Only the three docs tasks share a wave, because they edit different files and do not run Godot.
- **3.1 and 3.2 are one commit.** The suite is red between them: 3.1 turns the card on by default and 3.2
  turns it off in the helpers.
- **Same-file sequences.** `day1_scene.gd` is written only by 3.1. `test_quirk_panel_layout.gd` only by 5.2.
  `docs/progress.md` by 8.2 and again by 9.1.
- **Existing tests checked and left alone:** `test_quirk_panel_scene.gd` (six hint tests), `test_stalker_smoke.gd`,
  `test_main_scene.gd`. See design.md Group F.
- **What this plan does not prove:** the card, the first-click capture and the console in a real browser, and
  60 fps. They are the user's checks and stay NOT VERIFIED.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1"] },
    { "id": 1, "tasks": ["1.2"] },
    { "id": 2, "tasks": ["2.1"] },
    { "id": 3, "tasks": ["2.2"] },
    { "id": 4, "tasks": ["3.1"] },
    { "id": 5, "tasks": ["3.2"] },
    { "id": 6, "tasks": ["3.3"] },
    { "id": 7, "tasks": ["3.4"] },
    { "id": 8, "tasks": ["5.1"] },
    { "id": 9, "tasks": ["5.2"] },
    { "id": 10, "tasks": ["7.1"] },
    { "id": 11, "tasks": ["7.2"] },
    { "id": 12, "tasks": ["8.1", "8.2", "8.3"] },
    { "id": 13, "tasks": ["9.1"] }
  ]
}
```
