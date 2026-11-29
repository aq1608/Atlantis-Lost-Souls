# Implementation Plan: quirk-toggle-menu

## Overview

This plan adds the Day 1 overlay panel: Tab opens/closes a `CanvasLayer` listing the six existing
`PS1Settings` quirks (live ON/OFF state and a one-line hardware-cause note) and a Master volume slider,
pauses the Player and the Stalker while open, shows a 5-second "Tab: PS1 settings" hint on scene start,
and fixes the known issue that `AudioManager.reset()` reverts the Master bus by having `day1_scene.gd`
re-apply a remembered volume right after every `reset()` call it makes.

**Implementation language: GDScript** (the design gives concrete GDScript, matching every prior spec).

**Already done:** the merge of `origin/main` (with the ship-dressing work, PR #8) into
`feature/quirk-toggle-menu` is complete at commit `dbad3fc`. Do not merge again.

**Branch status:** `feature/quirk-toggle-menu` is 24 commits ahead of `origin/main` and was pushed to
`origin/feature/quirk-toggle-menu` at `f903170`. Later commits (tasks 8 and 9) are pushed by the user's
instruction after this fix.

**Layout fix:** a user-found bug at 1152x648 (the first 300x220 panel was too small for 500 px rows, and
the bottom-anchored `VolumeRow` overlapped the Dithering row) is fixed by task 8 with a container-only
layout, about 680 x 270. The HUD `CanvasLayer` lays out in the 1152x648 window, outside `PS1Viewport`.

**The addon is untouched.** No task edits any file under `game/addons/ps1_resurrect/`.

Order, following the design:
0. Housekeeping: two doc fixes in one commit.
1. Build `Day1QuirkPanel` (script + scene) as a standalone, testable unit.
2. Add the `ps1_toggle_panel` Input Map action.
3. Wire `day1_scene.gd`: `set_quirk`, input order, pause, process gating, volume survival.
4. Checkpoint.
5. Add the Hint_Line to `day1_hud.gd`/`.tscn`.
6. Scene tests and property tests.
7. Docs and final checkpoint.
8. Fix the panel layout (container-only, with a layout smoke test).
9. Docs fixes (mark the older `volume reset` known issues as fixed).

Design points every task must honor:
- **One quirk path.** `Day1Scene.set_quirk(key)` flips the boolean, calls `settings.apply_to(_viewport)`
  and `_quirk_panel.refresh()`. Keys 1-6 (`_flip_quirk`) and `quirk_row_pressed` both call it.
- **`_input` order.** `_ended`/`_caught`/`_door_closed` first, then the Tab check, then (panel open) keys
  1-6 only, then the existing branches. Tab ends with `get_viewport().set_input_as_handled()`.
- **`_process` gate.** While the panel is open, skip `advance_chase_start` and `_update_interact`.
- **Focus.** `focus_mode = FOCUS_NONE` on the row buttons and the volume slider.
- **`process_mode`, not `get_tree().paused`.** Only the Player's and the Stalker's `process_mode` change.
- **Saved_Volume lives on `Day1Scene`** (`-1.0` sentinel for "never set"); no new autoload.
- Web checks of Tab and pointer lock belong to spec 9, not this plan.

Project code rules that apply to every GDScript task below:
- Static typing on all variables, parameters, and return values; explicitly type locals.
- Keep every function under 40 lines.
- Use `@onready` for node references; never call `get_node` in `_process`. Use `delta` for the Hint_Line
  timer.
- Read input only through the Input Map; no hardcoded key.
- Prefix private members with an underscore. `Day1QuirkPanel` gets `class_name`; `day1_scene.gd` keeps
  its existing no-`class_name` convention.
- No `FileAccess`, no `user://`, no network call, no analytics, no `Tween`.

Repo gotchas carried from the prior specs:
- Write every `.gd` with **real tab** indentation, **UTF-8 without a BOM**, using the file-writing tool.
  **Never** use a PowerShell here-string. Lint after writing:
  `C:/Users/lophiiformes/AppData/Local/Programs/Python/Python312/python.exe -m gdtoolkit.linter <file>`
  from the repo root (gdlint limits: at most 20 public methods and 1000 lines per file).
- Write `.tscn` and `.godot` files UTF-8 without a BOM with LF newlines. Edit `project.godot` with a
  precise, BOM-free edit (add the new `[input]` action after `ps1_toggle_dither` and before
  `move_forward`).
- Run gdUnit4 headless via `addons/gdUnit4/runtest.cmd --ignoreHeadlessMode -a res://tests` with
  `GODOT_BIN` set, from `game/`. Redirect output to a log in `cmd`, read it with the file reader, then
  delete the log and `game/reports/` with a separate command.
- Run `--headless --import` twice after adding scripts or scenes so `.uid` files are generated, and
  commit them. Do not hand-write `.uid` files.
- **Never call `get_tree().reload_current_scene()` in a test.** Simulate a restart by calling
  `_bind_audio()` again on the same instance, or by freeing the scene and instantiating a fresh one.
- Reset `GameState` and `AudioManager` in `before_test` and `after_test`; release `ps1_toggle_panel` and
  every other pressed action in `after_test`.
- Do not touch `player.gd`, `flashlight.gd`, `stalker.gd`, `stalker_logic.gd`, any existing `.ogg`, or
  anything under `game/addons/ps1_resurrect/`.
- Scene tests that need a Day 1 instance reuse `game/tests/stalker_smoke_base.gd` helpers (extend it);
  do not duplicate its spawn logic.
- **Baseline.** `docs/progress.md` records 276 tests, 0 failures after ship-dressing. Confirm the current
  total before starting and report the new total at each checkpoint.

## Tasks

- [x] 0. Housekeeping (docs)
  - Both sub-tasks go in ONE commit. Use LF line endings only (check `git diff` shows only the intended
    lines, with no whole-file line-ending change). No test run is needed beyond `git status`.
  - [x] 0.1 Fix the ship-dressing date in `docs/progress.md`
    - Change the ship-dressing session heading `## Session 2026-12-01` to `## Session 2026-11-29`, and
      change any other mention of `2026-12-01` in the file to `2026-11-29`.
    - _Requirements: (housekeeping, no requirement reference)_
  - [x] 0.2 Record the ship-dressing merge in `docs/kiro-usage.md`
    - Add a short note that the ship-dressing branch was pushed and merged as PR #8, matching the
      style of the existing entries.
    - _Requirements: (housekeeping, no requirement reference)_

- [x] 1. Build the `Day1QuirkPanel` scene and script (Req 1, 3, 4, 6)
  - [x] 1.1 Create `day1_quirk_panel.gd`
    - Create `game/lost_souls/ui/day1_quirk_panel.gd` with `class_name Day1QuirkPanel extends
      CanvasLayer`, the `QUIRK_ROWS` constant (six entries, labels and cause text worded from
      `.kiro/steering/ps1-fidelity.md`), the signals `panel_opened`, `panel_closed`,
      `quirk_row_pressed(key: StringName)` and `volume_changed(value: float)`, and `bind(settings)`,
      `open(saved_volume)` (refresh, `set_value_no_signal`, show, emit), `close()`, `is_open()`,
      `refresh()`, `_build_rows()`, `_on_row_pressed(key)` (emit only; never writes `PS1Settings`) and
      `_on_volume_slider_value_changed(value)` (calls `AudioManager.set_master_volume`, emits), exactly
      as designed. Set `focus_mode = Control.FOCUS_NONE` on every row `Button` and on the slider.
    - _Requirements: 1.2, 1.3, 1.8, 3.1, 3.2, 3.3, 3.7, 3.8, 4.1, 4.2, 4.3, 7.1, 7.4_
  - [x] 1.2 Create `day1_quirk_panel.tscn`
    - Create `game/lost_souls/ui/day1_quirk_panel.tscn`: a `CanvasLayer` root (script attached,
      `visible = false`) with a `Panel` (dark `StyleBoxFlat`, matching `day1_hud.tscn`'s `ClueDisplay`)
      centered (first layout; replaced by the container layout in task 8, Req 6.4). Inside: a
      `VBoxContainer` named `Rows`, and a `VolumeRow` `HBoxContainer` with a `Label` ("Master volume")
      and an `HSlider` named `VolumeSlider` (`min_value` 0.0, `max_value` 1.0, `step` 0.01, focus mode
      none) whose `value_changed` calls `_on_volume_slider_value_changed`. Use the project's default
      font (no custom font resource). No `Tween` node or animation track. Run `--headless --import`
      twice; commit the `.uid` files.
    - _Requirements: 1.2, 1.8, 6.1, 6.2, 6.3, 6.4, 7.1_
  - [x]* 1.3 Write the panel's standalone smoke and property tests
    - Create `game/tests/test_quirk_panel_smoke.gd` (`extends GdUnitTestSuite`): instantiate the panel
      scene with a fresh `PS1Settings`, call `bind`, and assert: it starts hidden; `open()` shows
      exactly six rows with the designed labels and cause text and the slider at the passed volume;
      `close()` hides it; `refresh()` writes ON/OFF to match each boolean;
      `test_row_buttons_and_slider_have_focus_none` asserts `FOCUS_NONE` on all six buttons and the
      slider (Req 1.8); opening does not emit `volume_changed`.
    - **Property 3: A row press reports its own key and changes no setting** (seed 42, 500+ iterations):
      fuzz an index in `[0, 5]` and six starting booleans; press that row's button; assert exactly one
      `quirk_row_pressed` with that key and all six booleans unchanged.
      Tag: `# Feature: quirk-toggle-menu, Property 3: A row press reports its own key and changes no setting`
    - **Validates: Requirements 3.3**
    - _Requirements: 1.2, 1.3, 1.8, 3.1, 3.2, 3.3, 3.7_

- [x] 2. Add the `ps1_toggle_panel` Input Map action (Req 1.1)
  - [x] 2.1 Register the action in `project.godot`
    - Add the `ps1_toggle_panel` action block (Tab, `physical_keycode` 4194306) to the `[input]` section
      of `game/project.godot`, directly after `ps1_toggle_dither` and before `move_forward`, with a
      precise text edit that leaves the rest of the file untouched. Run `--headless --import` once to
      confirm it parses.
    - _Requirements: 1.1_

- [x] 3. Wire `day1_scene.gd`: set_quirk, input order, pause, process gate, volume survival (Req 1-4)
  - [x] 3.1 Instance the panel and add `set_quirk`
    - Add `QUIRK_PANEL_SCENE`, `QUIRK_KEYS`, the `_quirk_panel`, `_saved_volume` (`-1.0`),
      `_player_mode_before_panel` and `_stalker_mode_before_panel` fields, and `_bind_quirk_panel()`
      (instantiate, `add_child`, `bind(settings)`, connect `quirk_row_pressed` to `set_quirk`, and
      connect `volume_changed`, `panel_opened`, `panel_closed`). Call it from `_resolve_nodes()` after
      the existing bind calls.
    - Add `set_quirk(key: StringName)`: ignore keys outside `QUIRK_KEYS`; flip the boolean; call
      `settings.apply_to(_viewport)`; call `_quirk_panel.refresh()`.
    - Rewrite `_flip_quirk(event)` to map the six `ps1_toggle_*` actions to keys and call `set_quirk`; it
      must no longer assign booleans or call `apply_to` itself.
    - _Requirements: 3.4, 3.5, 3.6, 3.8, 7.4_
  - [x] 3.2 Add the toggle, pause and `_input` order
    - Add `_toggle_quirk_panel()`, `_on_quirk_panel_opened()` (save and disable `process_mode` on the
      Player and, if `is_instance_valid(_stalker)`, the Stalker; mouse mode visible;
      `_hud_node.hide_hint()`), `_on_quirk_panel_closed()` (restore both values; leave the mouse
      released) and `_on_volume_changed(value)`.
    - Rewrite `_input`: (1) return if `_ended or _caught or _door_closed`, before any Tab check; (2) on
      `ps1_toggle_panel`, call `_toggle_quirk_panel()`, then `get_viewport().set_input_as_handled()`, and
      return; (3) while the panel is open, call `_flip_quirk(event)` and return, so keys 1-6 stay live
      and mouse-look and click-to-capture are skipped; (4) otherwise run the existing branches
      unchanged.
    - _Requirements: 1.2, 1.3, 1.4, 1.5, 1.6, 1.7, 2.1, 2.2, 2.3, 2.4, 2.5, 2.8, 3.5, 4.3, 5.4_
  - [x] 3.3 Gate `_process` and re-apply the Saved_Volume after reset
    - In `_process`, after the existing `_ended` branch, return early while `_quirk_panel.is_open()` so
      `advance_chase_start` and `_update_interact` do not run (Chase_Countdown frozen, Req 2.7).
    - Add `_reapply_saved_volume()` (no-op when `_saved_volume < 0.0`) and call it from `_bind_audio()`
      immediately after `AudioManager.reset()` and before `AudioManager.start()`.
    - _Requirements: 2.7, 4.4, 4.5_

- [x] 4. Checkpoint - Ensure all tests pass
  - Run the full headless suite; ensure it is green with the new total and 0 orphans before adding the
    Hint_Line. Ask the user if questions arise.

- [x] 5. Add the Hint_Line to the HUD (Req 5)
  - [x] 5.1 Add `show_hint`/`hide_hint`/`advance_hint` to `day1_hud.gd`
    - Add `HINT_TEXT`, `HINT_DURATION_S` (5.0), the `_hint_line` `@onready` `Label`, `_hint_elapsed`,
      `_hint_active`, and the three functions exactly as designed.
    - _Requirements: 5.1, 5.2, 5.3_
  - [x] 5.2 Add the `HintLine` node to `day1_hud.tscn`
    - Add a `Label` named `HintLine` (`visible = false`) anchored inside the HUD's window layout (1152x648), not
      overlapping `InteractPrompt` or `ExitNudge`. No `Tween`. Run `--headless --import` twice.
    - _Requirements: 5.1, 6.1, 6.2, 6.3, 6.4_
  - [x] 5.3 Call the Hint_Line from `day1_scene.gd`
    - Call `_hud_node.show_hint()` once from `_ready()` after `_resolve_nodes()`, and call
      `_hud_node.advance_hint(delta)` in `_process` after the `_ended` branch and before the
      panel-open early return.
    - _Requirements: 5.1, 5.3_
  - [x]* 5.4 Write the Hint_Line tests
    - Create `game/tests/test_quirk_panel_scene.gd` (extends `stalker_smoke_base.gd`). Assert: the hint
      is visible right after scene ready; it hides once `advance_hint` has accumulated
      `HINT_DURATION_S` of `delta`; opening the panel hides it immediately.
    - _Requirements: 5.1, 5.3, 5.4_

- [x] 6. Scene tests and property tests (Req 1-4)
  - [x]* 6.1 Write the named scene tests
    - In `test_quirk_panel_scene.gd` add:
      - `test_panel_starts_hidden_and_opens_with_six_rows` and `test_second_toggle_closes_panel`
        (Req 1.2, 1.3, 3.1, 4.2).
      - `test_quirk_keys_stay_live_while_panel_open`: with the panel open, send `ps1_toggle_snap` to
        `_input`; assert `snap_enabled` flipped and the row shows the new state (Req 3.5).
      - `test_mouse_look_and_capture_ignored_while_panel_open` (Req 2.8).
      - `test_panel_cannot_open_when_ended`, `test_panel_cannot_open_when_caught`,
        `test_panel_cannot_open_when_door_closed`, and a case where `_caught` is set with the panel
        already open and the toggle press leaves it open, proving the guard runs before the Tab check
        (Req 1.6).
      - `test_chase_countdown_frozen_while_panel_open`: close the note, advance 0.5 s, open the panel,
        advance 5 s, assert the chase has not started; close the panel and assert the chase starts only
        after the remaining 1.5 s (Req 2.7).
      - `test_toggle_marks_input_handled`: assert `get_viewport().is_input_handled()` after the toggle
        event (Req 1.7).
      - `test_panel_keeps_processing_while_player_disabled` (Req 2.6).
      - `test_row_click_signal_routes_through_set_quirk`: emit `quirk_row_pressed(&"fog_enabled")` and
        assert the boolean flipped and the row text updated (Req 3.6).
    - _Requirements: 1.2, 1.3, 1.6, 1.7, 2.6, 2.7, 2.8, 3.1, 3.5, 3.6, 4.2_
  - [x]* 6.2 Write Properties 1 and 2 (set_quirk)
    - Create `game/tests/test_quirk_scene_properties.gd` (extends `stalker_smoke_base.gd`), seed 42, 500+
      iterations each:
      - **Property 1: set_quirk flips exactly the targeted quirk**: fuzz an index in `[0, 5]` and six
        starting booleans; after `set_quirk` only that key inverted; a second call restores all six.
        Tag: `# Feature: quirk-toggle-menu, Property 1: set_quirk flips exactly the targeted quirk`
      - **Property 2: The panel display matches PS1Settings after any set_quirk sequence**: fuzz a list
        of indices and starting booleans; after every call each row's ON/OFF text equals its boolean,
        and again after closing and reopening the panel.
        Tag: `# Feature: quirk-toggle-menu, Property 2: The panel display matches PS1Settings after any set_quirk sequence`
    - **Validates: Requirements 3.4, 3.5, 3.6, 3.7**
    - _Requirements: 3.4, 3.5, 3.6, 3.7_
  - [x]* 6.3 Write Property 4 (process_mode round trip)
    - Create `game/tests/test_quirk_panel_properties.gd` (extends `stalker_smoke_base.gd`). Fuzz the Player's
      and the Stalker's starting `process_mode` from the five values `{PROCESS_MODE_INHERIT, PROCESS_MODE_PAUSABLE,
      PROCESS_MODE_ALWAYS, PROCESS_MODE_WHEN_PAUSED, PROCESS_MODE_DISABLED}` (500+ iterations, seed 42); open the panel and assert both are
      `PROCESS_MODE_DISABLED`; close it and assert both are back to the fuzzed values.
      Tag: `# Feature: quirk-toggle-menu, Property 4: Opening then closing the panel restores process_mode exactly`
    - **Validates: Requirements 2.1, 2.2, 2.3, 2.4, 2.5**
    - _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5_
  - [x]* 6.4 Write Property 5 (Saved_Volume mirrors the slider)
    - In `test_quirk_panel_properties.gd`, fuzz a float in `[0.0, 1.0]` (500+ iterations, seed 42) plus
      explicit 0.0 and 1.0 cases; drive the slider and assert `_saved_volume` equals the value and the
      `Master` bus db matches `linear_to_db` of it (`is_equal_approx`, as in `test_audio_smoke.gd`).
      Tag: `# Feature: quirk-toggle-menu, Property 5: The Saved_Volume mirrors the slider's last value`
    - **Validates: Requirements 4.3**
    - _Requirements: 4.3_
  - [x]* 6.5 Write Property 6 (Saved_Volume survives a same-instance reset)
    - In `test_quirk_panel_properties.gd`, fuzz a float in `[0.0, 1.0]` (500+ iterations, seed 42); set it as
      `_saved_volume`, call `_bind_audio()` again on the same instance, and assert the `Master` bus db
      equals the value's `linear_to_db`, not `AudioManager.DEFAULT_BUS_DB`.
      Tag: `# Feature: quirk-toggle-menu, Property 6: A Saved_Volume survives the owning scene's reset-then-reapply call`
    - **Validates: Requirements 4.4**
    - _Requirements: 4.4_
  - [x]* 6.6 Write the Req 4.5 edge-case test
    - In `test_quirk_panel_properties.gd`, assert that on a fresh scene where `_saved_volume` is `-1.0`,
      calling `_bind_audio()` leaves the `Master` bus at `AudioManager.DEFAULT_BUS_DB`, and that merely
      opening the panel does not set `_saved_volume`.
    - _Requirements: 4.2, 4.5_

- [x] 7. Final checkpoint - Ensure all tests pass and update docs
  - [x] 7.1 Update `docs/kiro-usage.md` and `docs/progress.md`
    - Add a bullet to `docs/kiro-usage.md` for this spec's property-based coverage (Properties 1-6) if
      that file tracks specs individually, matching the existing entries.
    - Append a `docs/progress.md` session entry: what was built, the new test total, that the
      `AudioManager.reset()` Master-volume known issue is closed for resets on the same scene instance
      (a `reload_current_scene()` restart starts at the default volume), and that the web check of Tab
      and pointer lock is left to spec 9.
    - _Requirements: (documentation, no requirement reference)_
  - Run the full headless suite once more; confirm the new total, 0 failures, 0 orphans. Confirm
    `git diff origin/main -- game/addons/ps1_resurrect/` is empty, `player.gd`, `flashlight.gd`,
    `stalker.gd` and `stalker_logic.gd` are untouched, and the `[autoload]` list is still exactly
    `GameState` and `AudioManager`. Delete the logs and `game/reports/`. Ask the user if questions arise.

- [x] 8. Fix the panel layout (Req 6)
  - Repo constraints for all of task 8: LF line endings only, UTF-8 without a BOM, and never run Godot
    concurrently (no editor or second headless instance open while a task runs).
  - [x] 8.1 Rewrite the panel scene and update the script
    - Rewrite `game/lost_souls/ui/day1_quirk_panel.tscn` with the container layout from the design:
      `Panel` (about 680 x 270, centred, same dark `StyleBoxFlat`) > `Margin` (`MarginContainer`, 12 px
      on all sides) > `Content` (`VBoxContainer`) > `Title` (`Label`, "PS1 SETTINGS  -  Tab to close"),
      `QuirkGrid` (`GridContainer`, `columns = 3`) and `VolumeRow` (`HBoxContainer` with the
      "Master volume" `Label` and the `VolumeSlider` `HSlider`, 0.0 to 1.0, step 0.01, `FOCUS_NONE`,
      expand-fill). No hand-placed offsets inside the `Panel`. The file is small, so either use the
      editor's replace tool for targeted text edits or do one careful full rewrite; keep the script
      reference and the `value_changed` connection to `_on_volume_slider_value_changed`.
    - Update `day1_quirk_panel.gd`: `@onready` paths become `$Panel/Margin/Content/QuirkGrid` and
      `$Panel/Margin/Content/VolumeRow/VolumeSlider`; `_build_rows()` adds the name `Button`
      (`FOCUS_NONE`), the ON/OFF `Label` (`custom_minimum_size.x` about 44) and the cause `Label`
      (about 0.6 grey, font size 14) directly to the grid; `refresh()` writes the text and a
      `font_color` override (light for ON, dim red for OFF). Keep every function under 40 lines, with
      static typing and no `Tween`.
    - The existing 8 smoke tests in `test_quirk_panel_smoke.gd` and all scene tests in
      `test_quirk_panel_scene.gd` must still pass unchanged. Run `--headless --import` twice and commit
      any changed `.uid` files.
    - _Requirements: 3.2, 6.1, 6.2, 6.3, 6.4, 6.6, 6.7_
  - [x] 8.2 Write the layout smoke test
    - Add `test_panel_layout_stays_inside_panel_at_window_size` to `game/tests/test_quirk_panel_smoke.gd`,
      or put it in a new `game/tests/test_quirk_panel_layout.gd` (`extends GdUnitTestSuite`). Approach:
      create a `SubViewport` of size 1152x648 (or a `Window` of that size), add it to the test tree,
      instantiate the panel scene under it, `bind` a fresh `PS1Settings`, call `open(0.5)`, and await two
      process frames so the containers lay out. Headless gdUnit has no renderer, but `Control` layout
      still runs for a control inside a viewport of a known size.
    - Assert: `QuirkGrid`'s and `VolumeRow`'s `get_global_rect()` are each inside the `Panel`'s
      `get_global_rect()` (`Rect2.encloses`), and `VolumeRow`'s top (`position.y`) is at or below
      `QuirkGrid`'s bottom (`end.y`). Free the viewport in `after_test`.
    - _Requirements: 6.4, 6.5_
  - [x] 8.3 Run the whole suite and commit
    - Run the full headless suite; confirm 0 failures, 0 orphans, and report the new total (the previous
      total plus the new layout test). Delete the logs and `game/reports/`. Commit the scene, script,
      test and any `.uid` files in one focused commit. Do not push; the user pushes.
    - _Requirements: 6.4, 6.5_

- [x] 9. Docs fixes
  - [x] 9.1 Mark the older `volume reset` known issues as fixed in `docs/progress.md`
    - In the spec 7 (ship-dressing or the quirk-toggle-menu section that repeats it) and in the
      audio-atmosphere section, find the two older known-issue lines about the Master volume being reset
      by `AudioManager.reset()`. Do not delete them. Append one short note to each, such as "Fixed in
      spec 8 (`quirk-toggle-menu`): Day1Scene re-applies the Saved_Volume after every `reset()`." Use LF
      line endings, and check `git diff` shows only those two lines changed.
    - _Requirements: (documentation, no requirement reference)_
  - The `tasks.md` fixes for this spec (the `test_quirk_panel_properties.gd` name and `process_mode`
    values) were made when the spec was updated; there is nothing to do for them here.

- [x] 10. Follow-ups after review
  - Repo constraints for all of task 10: LF line endings in game files, UTF-8 without a BOM, and never run
    Godot concurrently. `docs/progress.md` keeps its CRLF line endings.
  - [x] 10.1 Extend Property 4 to five prior modes
    - In `game/tests/test_quirk_panel_properties.gd`, edit `_random_mode` so it draws from FIVE modes:
      `PROCESS_MODE_INHERIT`, `PROCESS_MODE_PAUSABLE`, `PROCESS_MODE_ALWAYS`, `PROCESS_MODE_WHEN_PAUSED`
      and `PROCESS_MODE_DISABLED`. Update `test_open_close_restores_process_mode_exactly` so a node that
      was `PROCESS_MODE_DISABLED` before open is `PROCESS_MODE_DISABLED` after close (Req 2.5). The
      save and restore code in `day1_scene.gd` already handles this; no game code changes.
    - Run `test_quirk_panel_properties.gd` alone and confirm it passes.
    - **Property 4: Opening then closing the panel restores process_mode exactly**
    - **Validates: Requirements 2.1, 2.2, 2.3, 2.4, 2.5**
    - _Requirements: 2.5_
  - [x] 10.2 Update the spec 8 entry in `docs/progress.md`
    - In the second `## Session 2026-11-29` section (`### Spec 8: quirk-toggle-menu`), add lines for the
      panel layout fix: the 680x340 container layout (now trimmed, see 10.3), the user-found bug at
      1152x648 (the Panel was 300x220 with a 500 px Rows minimum), and the new
      `test_quirk_panel_layout.gd`. Change the test count to 314 (276 baseline + 38).
    - Keep CRLF line endings. The diff must show only added or changed lines.
    - _Requirements: (documentation, no requirement reference)_
  - [x] 10.3 Panel polish
    - (a) Trim the `Panel` height in `game/lost_souls/ui/day1_quirk_panel.tscn` so no empty band remains
      under the volume slider (about 680x270). Measure the content height (12 px margin, title, grid,
      volume row, 12 px margin) and set the `Panel` size and its centring offsets to match. In
      `game/tests/test_quirk_panel_layout.gd` change the expected size from 680x340 to the new size and
      update the centring assertions. Keep the existing assertions and add one: the `VolumeRow` bottom
      plus the 12 px margin is within about 6 px of the `Panel` bottom (Req 6.8).
    - (b) In `QUIRK_ROWS` in `game/lost_souls/ui/day1_quirk_panel.gd`, change the `post_enabled` cause to
      "Low-res output; master switch for banding and dither". It stays one short line that fits the grid
      column. Leave the other five causes unchanged. Update any test in `test_quirk_panel_smoke.gd` or
      `test_quirk_panel_scene.gd` that hard-codes the old text.
    - _Requirements: 3.2, 6.4, 6.5, 6.8_
  - [x] 10.4 Run the whole suite and report
    - Run the full headless suite; expect 314 tests (the layout assertion in 10.3 adds no new test),
      0 failures, 0 orphans. Report the total. Delete the logs and `game/reports/`.
    - _Requirements: 2.5, 6.8_

## Notes

- Tasks marked with `*` are optional and can be skipped for a faster pass; the core panel, wiring and
  volume fix (tasks 1.1, 1.2, 2.1, 3.1-3.3, 5.1-5.3) do not depend on any `*` task.
- Each task references specific requirements for traceability.
- **Same-file sequences.** `day1_scene.gd` is written by 3.1, 3.2, 3.3, 5.3 in separate waves.
  `test_quirk_panel_scene.gd` is written by 5.4 then 6.1. `test_quirk_panel_properties.gd` is written by 6.3,
  6.4, 6.5, 6.6 in separate waves. `day1_hud.gd` (5.1) and `day1_hud.tscn` (5.2) are separate files.
- **Property tests sit close to their implementation.** Property 3 follows the panel (1.3); Properties
  1-2 and 4-6 follow the `day1_scene.gd` wiring.
- **Layout fix and docs.** Task 8 runs after task 7 (waves 13 to 15, one task per wave, since 8.1
  rewrites the panel files that 8.2 tests and 8.3 commits). Task 9.1 edits `docs/progress.md` again, so
  it is the last wave. Tasks 8 and 9 have no `*` markers; the layout test is required.
- **Follow-ups.** Task 10 runs after task 9, with no `*` markers. 10.1 and 10.3 touch different files
  and share a wave; 10.2 documents the final size, so it follows 10.3; 10.4 is the last wave.
- **Housekeeping.** Task 0 touches only `docs/progress.md` and `docs/kiro-usage.md`; task 7.1 appends to
  the same files later, so it sits in the last wave.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["0.1", "0.2", "1.1", "2.1"] },
    { "id": 1, "tasks": ["1.2"] },
    { "id": 2, "tasks": ["1.3", "3.1"] },
    { "id": 3, "tasks": ["3.2"] },
    { "id": 4, "tasks": ["3.3"] },
    { "id": 5, "tasks": ["5.1"] },
    { "id": 6, "tasks": ["5.2"] },
    { "id": 7, "tasks": ["5.3"] },
    { "id": 8, "tasks": ["5.4", "6.2", "6.3"] },
    { "id": 9, "tasks": ["6.1", "6.4"] },
    { "id": 10, "tasks": ["6.5"] },
    { "id": 11, "tasks": ["6.6"] },
    { "id": 12, "tasks": ["7.1"] },
    { "id": 13, "tasks": ["8.1"] },
    { "id": 14, "tasks": ["8.2"] },
    { "id": 15, "tasks": ["8.3"] },
    { "id": 16, "tasks": ["9.1"] },
    { "id": 17, "tasks": ["10.1", "10.3"] },
    { "id": 18, "tasks": ["10.2"] },
    { "id": 19, "tasks": ["10.4"] }
  ]
}
```
