# Implementation Plan: quirk-toggle-menu

## Overview

This plan adds the Day 1 overlay panel: Tab opens/closes a `CanvasLayer` listing the six existing
`PS1Settings` quirks (with live ON/OFF state and a one-line hardware-cause note) and a Master volume
slider, pauses the Player and the Stalker while open, shows a 5-second "Tab: PS1 settings" hint on scene
start, and fixes the known issue that `AudioManager.reset()` reverts the Master bus by having
`day1_scene.gd` re-apply a remembered volume right after every `reset()` call it makes.

**Implementation language: GDScript** (the design gives concrete GDScript, matching every prior spec).

Order, following the design:
1. Add the `quirk_changed` signal to `ps1_settings.gd` (the only addon edit) and its tests first, since
   the panel depends on it.
2. Build `Day1QuirkPanel` (script + scene) as a standalone, scene-testable unit.
3. Add the `ps1_toggle_panel` Input Map action.
4. Wire `day1_scene.gd`: panel instancing, toggle/pause/volume-survival logic, in small sequential steps
   that all touch the same file.
5. Add the Hint_Line to `day1_hud.gd`/`.tscn`.
6. Write the smoke tests and the five property tests.
7. Update `docs/kiro-usage.md` and `docs/progress.md`, then a final checkpoint.

Design points every task must honor:
- **Signals, not polling.** `quirk_changed`, `panel_opened`, `panel_closed`, `volume_changed` are the
  only paths that move state between `PS1Settings`, `Day1QuirkPanel`, and `Day1Scene`.
- **`process_mode`, not `get_tree().paused`.** Only the Player's and the Stalker's `process_mode` are
  touched; `Day1QuirkPanel` and `AudioManager` keep running while the panel is open.
- **Saved_Volume lives on `Day1Scene`** as a plain `float` (`-1.0` sentinel for "never set"); no new
  autoload.
- **The addon gets exactly one change**: the `quirk_changed` signal and the setters that emit it on the
  six existing boolean `@export` fields in `ps1_settings.gd`. Nothing else in `game/addons/` changes.
- **`Variant` for cached scene nodes that can be freed** (`_stalker`, mirroring the existing pattern in
  `day1_scene.gd`), guarded with `is_instance_valid`.

Project code rules that apply to every GDScript task below:
- Static typing on all variables, parameters, and return values; explicitly type locals.
- Keep every function under 40 lines.
- Use `@onready` for node references; never call `get_node` in `_process`. Use `delta` for the Hint_Line
  timer.
- Read input only through the Input Map (`ps1_toggle_panel`, added by task 3); no hardcoded key.
- Prefix private members with an underscore. `Day1QuirkPanel` gets `class_name`; `day1_scene.gd` keeps
  its existing no-`class_name` convention (scene-local controller).
- No `FileAccess`, no `user://`, no network call, no analytics (Saved_Volume is memory-only).

Repo gotchas carried from the prior specs (apply to every write):
- Write every `.gd` with **real tab** indentation, **UTF-8 without a BOM**, using the file-writing tool.
  **Never** use a PowerShell here-string (it strips tabs). Lint after writing:
  `C:/Users/lophiiformes/AppData/Local/Programs/Python/Python312/python.exe -m gdtoolkit.linter <file>`
  run from the repo root, and check gdlint's limits (at most 20 public methods and 1000 lines per file;
  split `Day1QuirkPanel` into a second file only if it would exceed either limit, which is not expected
  here).
- Write `.tscn` and `.godot` files **UTF-8 without a BOM** with **LF** newlines. Edit `project.godot`
  with a precise, BOM-free edit that preserves the rest of the file (append the new `[input]` action
  after `ps1_toggle_dither` and before `move_forward`, matching the existing block order).
- Run gdUnit4 headless via `addons/gdUnit4/runtest.cmd --ignoreHeadlessMode -a res://tests` with
  `GODOT_BIN` set, from `game/`. Redirect output to a log in `cmd` (PowerShell truncates Godot output),
  read the log with the file reader, then delete the log and `game/reports/` with a separate command.
- Run `--headless --import` **twice** after adding scripts or scenes so `.uid` files are generated, and
  commit them. Do not hand-write `.uid` files.
- **Never call `get_tree().reload_current_scene()` in a test.** Simulate a restart by calling
  `_bind_audio()` again directly on the same `Day1Scene` instance (Property 5), or by freeing the scene
  and instantiating a fresh one (mirroring `stalker_smoke_base.gd`'s `_restart_scene`), never the real
  reload call.
- Reset `GameState` and `AudioManager` in both `before_test` and `after_test` (autoload state survives
  between tests); release `ps1_toggle_panel` and every other pressed action in `after_test`.
- Do not touch `player.gd`, `flashlight.gd`, `stalker.gd`, `stalker_logic.gd`, or any existing `.ogg`.
- Tests that need a Day 1 scene instance may reuse `game/tests/stalker_smoke_base.gd`'s `_spawn_day1`-
  style helpers by calling them directly (the base class is already shared project-wide for this exact
  purpose); do not duplicate that scene-spawning logic in a new base class.
- **Baseline.** Check the current suite total before starting (expect the `stalker-enemy` baseline,
  217+ tests, 0 failures, 0 orphans per `docs/progress.md`) and report the new total at each checkpoint.

## Tasks

- [ ] 1. Add the `quirk_changed` signal to the addon (Req 7.3, 3.4, 3.5)
  - [ ] 1.1 Convert the six boolean fields in `ps1_settings.gd` to setters that emit `quirk_changed`
    - Add `signal quirk_changed(name: StringName, value: bool)` near the top of
      `game/addons/ps1_resurrect/ps1_settings.gd`.
    - Convert `snap_enabled`, `affine_enabled`, `fog_enabled`, `post_enabled`, `quant_enabled`, and
      `dither_enabled` from plain `@export var ...: bool = true` to `@export var ...: bool = true:
      set(value): ... = value; quirk_changed.emit(&"...", value)`, mirroring the existing
      `fog_near`/`fog_far` clamped-setter style already in the file. Do not change `apply()`,
      `apply_to()`, or any numeric field.
    - Lint the file and run `--headless --import` once (addon scripts do not need two passes unless a
      new scene/script path is added, which this task does not).
    - _Requirements: 7.3_
  - [ ]* 1.2 Write a unit test for the signal
    - Add `game/tests/test_ps1_quirk_signal.gd` (`extends GdUnitTestSuite`): construct a `PS1Settings`,
      connect a lambda that records `(name, value)` pairs, flip each of the six booleans in turn, and
      assert each flip emitted exactly once with the matching key and value. Also assert `apply()` and
      `apply_to()` still work unchanged (construct a `PS1Viewport` the way `test_ps1_post_settings.gd`
      already does, or reuse that file's helper if one exists).
    - _Requirements: 7.3_

- [ ] 2. Build the `Day1QuirkPanel` scene and script (Req 1, 3, 6)
  - [ ] 2.1 Create `day1_quirk_panel.gd`
    - Create `game/lost_souls/ui/day1_quirk_panel.gd` with `class_name Day1QuirkPanel extends CanvasLayer`,
      the `QUIRK_ROWS` constant (six entries, labels and cause text worded from
      `.kiro/steering/ps1-fidelity.md`), `panel_opened`, `panel_closed`, and `volume_changed` signals,
      `bind(settings, viewport)`, `open(saved_volume)`, `close()`, `is_open()`, `_build_rows()`,
      `_on_row_pressed(key)`, `_on_quirk_changed(name, value)`, `_refresh_all_rows()`, and
      `_on_volume_slider_value_changed(value)`, exactly as designed. Keep every function under 40 lines.
    - _Requirements: 1.2, 1.3, 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 4.1, 4.2, 4.3, 7.1, 7.4_
  - [ ] 2.2 Create `day1_quirk_panel.tscn`
    - Create `game/lost_souls/ui/day1_quirk_panel.tscn`: a `CanvasLayer` root (script attached) above a
      `Panel` (dark `StyleBoxFlat` background, matching `day1_hud.tscn`'s `ClueDisplay` panel style) that
      anchors centered and sized to stay inside the 320x240 letterboxed safe area at the project's
      default internal resolution (Req 6.4). Inside: a `VBoxContainer` named `Rows` (populated at runtime
      by `_build_rows`), and a `VolumeRow` `HBoxContainer` with a `Label` ("Master volume") and an
      `HSlider` named `VolumeSlider` (`min_value` 0.0, `max_value` 1.0, `step` 0.01), wired in the
      Inspector to call `_on_volume_slider_value_changed` on `value_changed`. Use the project's default
      theme font (no custom bitmap font asset exists yet; see design notes) sized to stay legible at
      320x240, and start the `CanvasLayer` with `visible = false`. No `Tween` node or animation track
      anywhere in the scene (Req 6.3). Run `--headless --import` twice; commit the `.uid` files.
    - _Requirements: 1.2, 6.1, 6.2, 6.3, 6.4, 7.1_
  - [ ]* 2.3 Write the panel's standalone smoke and property tests
    - Create `game/tests/test_quirk_panel_smoke.gd` (`extends GdUnitTestSuite`, not
      `stalker_smoke_base.gd`): instantiate `day1_quirk_panel.tscn` directly with a fresh `PS1Settings`
      and a `PS1Viewport` (reuse the construction pattern from `test_ps1_post_settings.gd` or
      `test_ps1_post_smoke.gd`), call `bind`, and assert: the panel starts hidden; `open()` shows exactly
      six rows with the designed labels and cause text and the slider at the passed volume; `close()`
      hides it; a row click flips only that `PS1Settings` boolean and re-applies (one example case per
      row is enough here, since the full generality is Property 1 below).
    - Add two gdUnit4 fuzzer property tests at seed 42, 500+ iterations, each its own test function:
      - **Property 1: A row click flips exactly the targeted quirk and nothing else** — fuzz an index in
        `[0, 5]` and a starting `bool`; set that one boolean, click the matching row, assert only that
        key changed, then click again and assert it returned to the original value.
        Tag: `# Feature: quirk-toggle-menu, Property 1: A row click flips exactly the targeted quirk and nothing else`
      - **Property 2: Signal-driven refresh matches the underlying boolean** — fuzz an index in `[0, 5]`
        and a `bool`; emit `quirk_changed` directly on the bound `PS1Settings` and assert the panel's
        cached row label text matches ("ON"/"OFF").
        Tag: `# Feature: quirk-toggle-menu, Property 2: Signal-driven refresh matches the underlying boolean`
    - _Requirements: 1.2, 1.3, 3.1, 3.2, 3.3, 3.4, 3.5_

- [ ] 3. Add the `ps1_toggle_panel` Input Map action (Req 1.1)
  - [ ] 3.1 Register the action in `project.godot`
    - Append the `ps1_toggle_panel` action block (Tab, `physical_keycode` 4194306) to the `[input]`
      section of `game/project.godot`, directly after `ps1_toggle_dither` and before `move_forward`,
      using a precise text edit that leaves the rest of the file untouched. Open the project once in the
      editor (or run `--headless --import`) to confirm it parses.
    - _Requirements: 1.1_

- [ ] 4. Wire `day1_scene.gd`: instancing, toggle, pause, and volume survival (Req 1, 2, 4, 5)
  - [ ] 4.1 Instance and bind the panel
    - Add `QUIRK_PANEL_SCENE` preload, the `_quirk_panel`, `_saved_volume` (`-1.0` default),
      `_player_mode_before_panel`, and `_stalker_mode_before_panel` fields, and `_bind_quirk_panel()`
      (instantiate, `add_child`, `bind(settings, _viewport)`, connect `volume_changed`, `panel_opened`,
      `panel_closed`). Call `_bind_quirk_panel()` from `_resolve_nodes()` after `_bind_door()`.
    - _Requirements: 1.2, 4.1, 4.2_
  - [ ] 4.2 Add the toggle, pause, and volume-change handlers
    - Add `_toggle_quirk_panel()` (guarded by `_ended`/`_caught`, Req 1.6), `_on_quirk_panel_opened()`
      (save and disable `process_mode` on the Player and, if `is_instance_valid(_stalker)`, the Stalker;
      set the mouse mode visible; call `_hud_node.hide_hint()`), `_on_quirk_panel_closed()` (restore both
      `process_mode` values; leave the mouse released per the existing click-to-capture contract), and
      `_on_volume_changed(value)` (store into `_saved_volume`).
    - _Requirements: 1.4, 1.5, 2.1, 2.2, 2.3, 2.4, 2.5, 4.3, 5.4_
  - [ ] 4.3 Dispatch the new action in `_input` and re-apply the Saved_Volume after reset
    - Add the `ps1_toggle_panel` branch at the top of `_input`, calling `_toggle_quirk_panel()` and
      returning; guard the existing look/capture/quirk-key branches with `_quirk_panel.is_open()` so a
      click or key-1-6 press is ignored while the panel is open.
    - Add `_reapply_saved_volume()` (no-op when `_saved_volume < 0.0`) and call it from `_bind_audio()`
      immediately after `AudioManager.reset()` and before `AudioManager.start()`.
    - _Requirements: 1.6, 4.4, 4.5_

- [ ] 5. Checkpoint — ensure all tests pass
  - Run the full headless suite; ensure it is green with the new total and 0 orphans before adding the
    Hint_Line. Ask the user if questions arise.

- [ ] 6. Add the Hint_Line to the HUD (Req 5)
  - [ ] 6.1 Add `show_hint`/`hide_hint`/`advance_hint` to `day1_hud.gd`
    - Add `HINT_TEXT`, `HINT_DURATION_S` (5.0) constants, `_hint_line` `@onready` `Label`, `_hint_elapsed`,
      `_hint_active` fields, and the three functions exactly as designed. Keep every function under 40
      lines.
    - _Requirements: 5.1, 5.2, 5.3_
  - [ ] 6.2 Add the `HintLine` node to `day1_hud.tscn`
    - Add a `Label` named `HintLine` (initially `visible = false`) to `day1_hud.tscn`, anchored so it
      reads clearly within the letterboxed safe area and does not overlap the existing `InteractPrompt`
      or `ExitNudge` labels. No `Tween` node. Run `--headless --import` twice.
    - _Requirements: 5.1, 6.1, 6.3, 6.4_
  - [ ] 6.3 Call the Hint_Line from `day1_scene.gd`
    - Call `_hud_node.show_hint()` once from `_ready()` after `_resolve_nodes()`, and add
      `_hud_node.advance_hint(delta)` to `_process`, guarded the same way the existing door-clock advance
      is skipped once `_ended`.
    - _Requirements: 5.1_
  - [ ]* 6.4 Write the Hint_Line unit tests
    - In `game/tests/test_day1_smoke.gd` or `test_quirk_panel_smoke.gd`, assert: the hint is visible right
      after scene ready; it hides once `advance_hint` has accumulated `HINT_DURATION_S` of `delta`; and
      opening the Quirk_Panel (via `_toggle_quirk_panel` or a direct call) hides it immediately even
      before the duration elapses.
    - _Requirements: 5.1, 5.3, 5.4_

- [ ] 7. Write the process_mode and volume-survival property tests (Req 2, 4)
  - [ ]* 7.1 Write Property 3 (process_mode round trip)
    - In `test_quirk_panel_smoke.gd`, spawn a Day 1 scene instance (reuse
      `stalker_smoke_base.gd`'s `_spawn_day1`-style helper), fuzz the Player's and the Stalker's starting
      `process_mode` from `{PROCESS_MODE_INHERIT, PROCESS_MODE_PAUSABLE, PROCESS_MODE_DISABLED}` (500+
      iterations, seed 42), set each node to the fuzzed value, call `_on_quirk_panel_opened()` directly
      (or toggle through the real action) and assert both become `PROCESS_MODE_DISABLED`, then call
      `_on_quirk_panel_closed()` and assert both return to their fuzzed starting values.
      Tag: `# Feature: quirk-toggle-menu, Property 3: Opening then closing the panel restores process_mode exactly`
    - _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5_
  - [ ]* 7.2 Write Property 4 (Saved_Volume mirrors the slider)
    - Fuzz a float in `[0.0, 1.0]` (500+ iterations, seed 42) plus the two boundary values 0.0 and 1.0 as
      explicit example cases; drive the Quirk_Panel's `VolumeSlider` to that value (or call
      `_on_volume_slider_value_changed` directly) and assert the scene's `_saved_volume` equals the
      fuzzed value and the `Master` bus db matches `linear_to_db` of that value (within the project's
      existing `is_equal_approx` tolerance, mirroring `test_audio_smoke.gd`'s volume assertions).
      Tag: `# Feature: quirk-toggle-menu, Property 4: The Saved_Volume mirrors the slider's last value`
    - _Requirements: 4.3_
  - [ ]* 7.3 Write Property 5 (Saved_Volume survives a same-instance reset)
    - Fuzz a float in `[0.0, 1.0]` (500+ iterations, seed 42); set it as `_saved_volume` on a spawned Day
      1 scene instance, call `_bind_audio()` again on that same instance (never
      `reload_current_scene()`), and assert the `Master` bus db equals the fuzzed value's
      `linear_to_db`, not `AudioManager.DEFAULT_BUS_DB`.
      Tag: `# Feature: quirk-toggle-menu, Property 5: A Saved_Volume survives the owning scene's own reset-then-reapply call`
    - _Requirements: 4.4_
  - [ ]* 7.4 Write the Req 4.5 edge-case unit test
    - Assert that on a freshly spawned Day 1 scene instance where `_saved_volume` was never set
      (`-1.0`), calling `_bind_audio()` leaves the `Master` bus at `AudioManager.DEFAULT_BUS_DB`.
    - _Requirements: 4.5_

- [ ] 8. Final checkpoint — ensure all tests pass and update docs
  - [ ] 8.1 Update `docs/kiro-usage.md` and `docs/progress.md`
    - Add a bullet to `docs/kiro-usage.md` for this spec's property-based testing coverage (Properties
      1-5) if that file tracks specs individually, matching the existing entries' style.
    - Append a `docs/progress.md` session entry: what was built, the new test total, and a note that the
      `AudioManager.reset()` Master-volume known issue (logged in the `audio-atmosphere` session) is now
      closed for the same-scene-instance reset path, with the `reload_current_scene()` caveat from the
      design's Error Handling section stated plainly.
    - _Requirements: (documentation, no requirement reference)_
  - Run the full headless suite one more time; confirm the new total, 0 failures, 0 orphans. Ensure
    `git diff` of `game/addons/ps1_resurrect/` contains only the `quirk_changed` signal and its six
    setters, `player.gd`, `flashlight.gd`, `stalker.gd`, and `stalker_logic.gd` are untouched, and the
    `[autoload]` list in `project.godot` is still exactly `GameState` and `AudioManager`. Delete the logs
    and `game/reports/`. Ask the user if questions arise.

## Notes

- Tasks marked with `*` are optional and can be skipped for a faster pass; the core panel, pausing, and
  volume-survival fix (tasks 1.1, 2.1, 2.2, 3.1, 4.1-4.3, 6.1-6.3) do not depend on any `*` task.
- Each task references specific requirements for traceability.
- **Same-file sequences.** `ps1_settings.gd` (1.1 only — the one addon edit), `day1_quirk_panel.gd` (2.1),
  `day1_quirk_panel.tscn` (2.2), `project.godot` (3.1), `day1_scene.gd` (4.1 then 4.2 then 4.3), and
  `day1_hud.gd`/`day1_hud.tscn` (6.1 then 6.2) are each written by exactly one or a strictly ordered
  chain of tasks, so no two tasks that touch the same file share a wave.
- **Property tests sit close to their implementation.** Properties 1-2 (task 2.3) follow immediately
  after the panel exists (task 2.2); Properties 3-5 (task 7) follow the `day1_scene.gd` wiring (task 4)
  and the Hint_Line (task 6) so the scene-level behavior they exercise already exists.
- **Why `Day1QuirkPanel` does not extend `stalker_smoke_base.gd`.** That base class exists for the
  stalker/door test suites and carries spawn-marker and chase helpers unrelated to this panel; the
  panel's own smoke suite instead reuses only the plain scene-spawning helper pattern, keeping this
  spec's tests independent of stalker internals.
- **The `reload_current_scene()` caveat is deliberate**, not a gap: Requirement 4.4 is scoped to resets
  reachable on the same `Day1Scene` instance, and the design's Error Handling section records why a full
  scene reload reasonably restarts every per-run field, `_saved_volume` included.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1"] },
    { "id": 1, "tasks": ["1.2", "2.1", "3.1"] },
    { "id": 2, "tasks": ["2.2"] },
    { "id": 3, "tasks": ["2.3"] },
    { "id": 4, "tasks": ["4.1"] },
    { "id": 5, "tasks": ["4.2"] },
    { "id": 6, "tasks": ["4.3"] },
    { "id": 7, "tasks": ["6.1"] },
    { "id": 8, "tasks": ["6.2"] },
    { "id": 9, "tasks": ["6.3"] },
    { "id": 10, "tasks": ["6.4", "7.1", "7.2", "7.3", "7.4"] },
    { "id": 11, "tasks": ["8.1"] }
  ]
}
```
