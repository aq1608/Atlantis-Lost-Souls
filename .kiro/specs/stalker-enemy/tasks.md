# Implementation Plan: stalker-enemy

## Overview

This plan adds the one creature of Day 1 of *Atlantis: Lost Souls*: the stalker. After the player reads
the note, a tall dark shape appears behind them at the edge of the fog and walks toward them with audible
footsteps. The soul-light sends it away after 0.75 s of continuous light, and it comes back behind the
player 3.0 s later. The player runs east, turns around at the exit door and closes it. Closing the door is
the escape and starts the existing ending 2.0 s later. If the stalker gets within 1.2 m first, the screen
and the sound fade out over 1.0 s and Day 1 restarts.

This spec **consumes the earlier specs through their public API**: the `ps1_resurrect` addon (the
`ps1_surface` shader), the `Player`, the `Flashlight` (read through the `Flashlight_Light` node), the
`AudioManager` autoload (`set_stalker_speed`, `begin_ending_fade`, `play_count`) and the `GameState`
autoload (`clue_found`). Nothing under `game/addons/ps1_resurrect/` is touched, and `player.gd` and
`flashlight.gd` are never modified. No third autoload is added.

**Files this plan creates:** `game/lost_souls/enemy/stalker_logic.gd`, `stalker.gd`, `stalker.tscn`,
`game/lost_souls/level/exit_door.gd`, `game/tests/test_stalker_logic.gd`, `game/tests/test_stalker_smoke.gd`
(plus the `.uid` files Godot generates).

**Files this plan edits:** `game/lost_souls/level/day1_level.tscn` (five spawn markers, the `ExitDoor`
node with its `Slab`, `CloseEmitter`, `BangEmitter`), `game/lost_souls/level/day1_scene.gd` (the hooks),
`game/lost_souls/ui/day1_hud.gd` and `day1_hud.tscn` (the catch overlay and two text parameters),
`game/lost_souls/audio/audio_manager.gd` (**the ONE allowed edit**: two cue slots `door_close` and
`door_bang` plus `play_door_close` and `play_door_bang`, nothing else), `game/lost_souls/level/game_state_logic.gd`
(`can_end` doc comment only, no behaviour change), the existing tests that triggered the ending through
the `ExitZone` (listed in task 10), `game/tests/test_audio_smoke.gd`, and `docs/kiro-usage.md`.

**The door sounds already exist.** `door_close_01.ogg`, `door_bang_01.ogg`, their `.ogg.import` files and
the two `CREDITS.md` rows are **already committed** (commit 24d0a60), and the `kiro-usage.md` line about
the door sounds is already written. **No task creates a sound file, an `.import` file or a `CREDITS.md`
row.** Tasks only verify and use them. The docs task adds only the bullet for this spec itself.

The order follows the design so a beginner can confirm progress one small step at a time:

1. Build the **pure logic** first: `StalkerLogic` with its 18 constants and every function, in three
   sequential edits to one file, with no scene and no autoload.
2. Prove it with `test_stalker_logic.gd` (property tests at seed 42 with 500+ iterations, the 96-case
   `can_close_door` table, the 25-pair 
ext_state` table, the beam-check example, behind-only
   relocation, first-spawn fallback, `chase_target` clamp), then checkpoint with the baseline of 116
   tests still passing.
3. Build the **door script** and the **level nodes** (spawn markers, `ExitDoor`), the **Stalker node**
   (`stalker.gd` in two steps, then `stalker.tscn`), the **one `audio_manager.gd` addition**, and the
   **HUD** changes. These touch different files, so independent steps share a wave.
4. Import twice so the new `class_name` scripts are known to the editor and the `.uid` files exist.
5. Make the `day1_scene.gd` hooks in **five sequential edits to one file**: instantiate and bind, chase
   start, catch handler, door interaction, door timeline.
6. Update the existing tests that triggered the ending through `ExitZone` (so they use the door), and only
   then remove the `ExitZone` ending trigger, so the suite never goes red.
7. Write `test_stalker_smoke.gd` in seven sequential appends, then checkpoint.
8. A manual eye-and-ear checkpoint for the user (a human task, not executed by an agent), then the docs
   bullet, then a final checkpoint with a commit plan.

**This spec has no optional tasks** (no sub-task is marked `*`). The smoke test is the only automated
check of the scene wiring, and the docs disclosure was required in every prior spec. The manual
eye-and-ear checkpoint is a human task, not an optional one, and is not in the dependency graph.

**Implementation language: GDScript** (the design gives concrete GDScript, so no language question is
needed).

Design points every task must honor:
- **One transition function.** The `Stalker` assigns `_state` only inside `_apply_event`, from
  `StalkerLogic.next_state`.
- **Audio only on state changes.** `AudioManager.set_stalker_speed` runs when the state enters or leaves
  `CHASING`, never per frame (a per-frame call with 0 would cancel the one-time Atrium demo).
- **Catch first, door second.** `_try_close_door` calls `Stalker.check_catch()` before it evaluates the
  door, so a catch in the same frame wins.
- **Delta-driven everything.** The lit timer, the reappear countdown, `_first_close_elapsed` and the
  door clock advance only by `delta`. No `SceneTreeTimer`, no real-time clock. The only tweens are the
  slab tween, the catch-overlay tween and the restart tween, and none of them drives a sound.
- **Door cap.** `AudioManager._positional_playing()` counts only the drip emitters and the footstep
  emitter (at most 4 + 1 = 5, below `MAX_POSITIONAL_PLAYERS` of 6), **not** `CloseEmitter` or
  `BangEmitter`. The cap check in `_play_3d` still runs for the door sounds but can never refuse them.
  **Do not change `_positional_playing()` and do not add door emitters to it.** The last footstep's echo
  may still be playing under the close sound, and that is fine.
- **Door clearance.** `can_close_door` needs the player x strictly greater than `door_x + 0.5`, so the
  door closes at x 82.6 but not at exactly 82.5.
- **Behind-only relocation, scripted first spawn.** The first appearance is `Spawn_B1` (29, 0, 0).
  Relocation never picks a marker at or ahead of the player x.

Project code rules that apply to every GDScript task below:
- Static typing on all variables, parameters, and return values; explicitly type locals (Variant
  inference is a parse error under warnings-as-errors).
- Keep every function under 40 lines (line length 100 for the linter).
- Use `@onready` for node references; never call `get_node` in `_process`. Use `delta` for all timers.
- Read input only through the Input Map. This spec adds no input action (the door uses `interact`).
- Prefix private members with an underscore. Use `class_name` where other scripts use the script
  (`StalkerLogic`, `Stalker`, `ExitDoor`).
- No `FileAccess`, no `user://`, no network call, no analytics.

Known project gotchas (each one caused a real failure earlier; apply them to every write):
- **File format.** Write every `.gd` with **real tab** indentation, **UTF-8 without a BOM** and **LF**
  newlines, using the file-writing or editing tool. **Never** use a PowerShell here-string (it strips
  tabs and can add CR bytes). **Check for CR bytes after each edit and strip them.**
- **`.tscn` edits** are UTF-8 no BOM, LF, and precise. A PowerShell script edit of a `.tscn` was blocked
  once; the editor's text-replace tool works. When you add a sub-resource or an ext_resource, raise
  `load_steps` in the header by the number you added.
- **Lint** every edited `.gd` from the repo root:
  `C:/Users/lophiiformes/AppData/Local/Programs/Python/Python312/python.exe -m gdtoolkit.linter <file>`.
- **Typed locals.** `var x: float = ...`, never `var x = ...` or `:=` from a Variant.
- **Autoload names.** A script registered as an autoload must not have a `class_name` equal to its
  autoload name. No new autoload here; the list stays exactly `GameState` and `AudioManager`.
- **Freed instances.** A FREED instance cannot be passed to a parameter typed `Node` or `Object`. Any
  parameter that may receive a cached or freed node (the `Stalker`, `CloseEmitter`, `BangEmitter`
  after a restart) is `Variant` and guarded with `is_instance_valid`.
- **Running gdUnit4 headless.** Set `GODOT_BIN` to
  `C:/Users/lophiiformes/AppData/Local/Programs/Godot/Godot_v4.7.2-stable_win64.exe` and run
  `addons/gdUnit4/runtest.cmd --ignoreHeadlessMode -a res://tests` from `game/`. Redirect the output to a
  log **in `cmd`** (PowerShell truncates Godot output) and **read the log with the file reader**. Then
  delete the log files and `game/reports/` with a **separate** `Remove-Item -Recurse -Force` command (a
  combined read-and-delete was blocked before).
- **Import twice.** Run `--headless --import` **twice** after adding scripts or scenes so the `.uid`
  files exist, and commit the `.uid` files. Do not hand-write `.uid` files.
- **Never call `get_tree().reload_current_scene()` in a test.** Under gdUnit4 it reloads the runner.
  Simulate a restart by freeing the Day 1 scene, waiting a frame, and instantiating a new one. Production
  code calls it only when `auto_restart` is true; tests set `auto_restart = false` and watch the
  `restart_requested` signal.
- **Autoload state survives between tests.** Reset `GameState` and `AudioManager` in both `before_test`
  and `after_test`.
- **`Flashlight._process` rewrites `Flashlight_Light.visible` every frame.** A test must turn the light
  on through the Flashlight node (the real `flashlight_toggle` action), never by writing `visible`.
- **Two clocks.** Call `AudioManager.set_process(false)` and then `AudioManager.advance(delta)` beside
  every `Stalker.tick(delta)` or `advance_door_sequence(delta)` step, and `set_process(false)` on the
  scene and the stalker, so only explicit steps advance time.
- **Interact in tests.** Use `Input.action_press("interact")` and `Input.action_release("interact")`
  for the real action, and release it in `after_test`.
- **Never edit** `player.gd`, `flashlight.gd`, anything under `game/addons/ps1_resurrect/`, or any
  existing `.ogg`. `audio_manager.gd` gets only the door addition. `game_state_logic.gd` gets at most a
  doc-comment edit.
- **Baseline.** The suite is **116 tests, 0 failures, 0 orphans** before this spec. Every task keeps it
  green. Report the new total at each checkpoint.

## Tasks

- [x] 1. Create the pure StalkerLogic module (Req 1 to 4, 6 to 9, 15.8), three sequential edits to ONE file
  - [x] 1.1 Declarations, constants, `is_lit`, `advance_lit_timer`, `should_relocate`, `step_toward`, `is_caught`
    - Create `game/lost_souls/enemy/stalker_logic.gd` (the `enemy/` folder already exists, create it only
      if missing) with `class_name StalkerLogic`, `extends RefCounted`, the two enums `State` (DORMANT,
      CHASING, RELOCATING, CAUGHT, ENDED) and `Event` (CHASE_TRIGGERED, LIT_LIMIT_REACHED,
      REAPPEAR_ELAPSED, CAUGHT_PLAYER, ENDING_STARTED), and the **18 named constants** with the design's
      values and doc comments: `LIT_LIMIT_S` 0.75, `CHASE_SPEED` 4.0, `CATCH_RADIUS_M` 1.2,
      `REAPPEAR_DELAY_S` 3.0, `SPAWN_MIN_DISTANCE_M` 15.0, `BEAM_RANGE_M` 12.0, `BEAM_HALF_ANGLE_DEG`
      30.0, `CATCH_FADE_S` 1.0, `LIT_POINT_HEIGHT_M` 1.2, `CHASE_START_DELAY_S` 2.0, `CREW_ROOM_MIN_X`
      47.0, `CREW_ROOM_MAX_X` 57.0, `CORRIDOR_B_MIN_X` 27.0, `CORRIDOR_B_MAX_X` 47.0, `CORRIDOR_C_MIN_X`
      57.0, `CORRIDOR_C_MAX_X` 82.0, `DOORWAY_Z_LIMIT_M` 0.9, `DOOR_CLEARANCE_M` 0.5.
    - Implement, all `static`, fully typed, reading only their parameters, each under 40 lines:
      `is_lit` (light off is false, otherwise `InteractMath.is_targetable`), `advance_lit_timer`
      (unlit is 0.0, lit is `maxf(timer, 0) + maxf(delta, 0)`), `should_relocate` (timer at most 0 is
      false, otherwise `timer >= limit`), `step_toward` (horizontal step, keeps `pos.y`, never overshoots,
      returns `pos` for `speed <= 0`, `delta <= 0` or an already-reached target), `is_caught` (negative
      radius is false, otherwise horizontal distance at most the radius).
    - Do not add any function that refers to one defined in 1.2 or 1.3. Lint after writing.
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 1.13, 1.14, 1.16, 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 7.2, 7.3, 7.4, 7.5, 9.1, 9.2_
    - _Design: StalkerLogic pure module, is_lit, advance_lit_timer and should_relocate, step_toward, is_caught_
  - [x] 1.2 Add `choose_relocation`, `_is_eligible`, `_farthest_west`, `choose_first_spawn`, `_flat_distance`, `chase_target`
    - Edit the same file (after 1.1). `choose_relocation(candidates: Array[Vector3], cam_pos, cam_forward,
      min_distance, beam_range, beam_half_angle_deg, roll) -> int`: empty gives -1; eligible means
      candidate x strictly less than `cam_pos.x`, horizontal distance at least `min_distance`, and outside
      the beam (`is_lit` with the light taken as on); eligible candidates keep array order; a NaN roll is
      0, otherwise the roll is clamped to [0, 1]; the pick is `mini(int(floorf(r * count)), count - 1)`;
      with no eligible candidate return `_farthest_west` (smallest x, lowest index on equal x).
    - `choose_first_spawn(markers, preferred_index, player_pos, min_distance) -> int`: empty gives -1; the
      preferred marker when in range and at least `min_distance` away; otherwise the nearest marker west
      of the player and at least `min_distance` away (greatest x, lowest index on a tie); otherwise the
      marker with the greatest horizontal distance (lowest index on a tie).
    - `chase_target(stalker_pos, player_pos) -> Vector3`: when the stalker x is in Corridor B (27 to 47)
      or Corridor C (57 to 82), both ends included, clamp the target z to +/- `DOORWAY_Z_LIMIT_M`;
      otherwise return `player_pos` unchanged. Never change the player's x and y.
    - Lint after writing.
    - _Requirements: 1.7, 1.8, 1.9, 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.14, 4.15, 4.16, 4.17, 4.18, 7.7, 7.8, 7.9_
    - _Design: choose_relocation, choose_first_spawn, chase_target, Spawn markers and why a straight line is safe_
  - [x] 1.3 Add `has_left_crew_room`, `should_start_chase`, `can_close_door`, 
ext_state`
    - Edit the same file (after 1.2). `has_left_crew_room(clue_found, player_x)`: false without the clue,
      otherwise `player_x < 47` or `player_x > 57` (47 and 57 are inside). `should_start_chase(
      first_close_elapsed, left_crew_room, already_started)`: already started is false; left the room is
      true; a negative or NaN elapsed is false; otherwise `elapsed >= CHASE_START_DELAY_S`.
    - `can_close_door(clue_found, player_x, door_x, stalker_caught, targetable, door_closed, ended)`: true
      only when the clue is found, the door is aimed at, the stalker has not caught, the door is not
      closed, the ending has not fired, and `player_x > door_x + DOOR_CLEARANCE_M` (strictly greater).
    - 
ext_state(state, event) -> int`: the 25-pair table from the design. `CAUGHT` and `ENDED` are
      absorbing (including `CAUGHT` with `ENDING_STARTED`); `ENDING_STARTED` sends every other state to
      `ENDED`; DORMANT + CHASE_TRIGGERED is CHASING; CHASING + LIT_LIMIT_REACHED is RELOCATING; CHASING +
      CAUGHT_PLAYER is CAUGHT; RELOCATING + REAPPEAR_ELAPSED is CHASING; an out-of-range state returns
      itself; every other pair returns the input state.
    - Lint the whole file, confirm every function is under 40 lines, and check there are no CR bytes.
    - _Requirements: 1.10, 1.11, 1.12, 6.4, 6.5, 6.6, 6.7, 8.1, 8.2, 8.3, 8.4, 8.5, 8.6, 8.7, 15.8_
    - _Design: Chase start and door rules, next_state, Transition table_

- [x] 2. Write the StalkerLogic gdUnit4 suite (Req 14.1 to 14.8, 14.18, 14.21 to 14.23), three sequential edits to ONE file
  - [x] 2.1 Lit, timer, step and catch: properties 1 to 11 and their edge-case tables
    - Create `game/tests/test_stalker_logic.gd` extending `GdUnitTestSuite`, with `FUZZER_SEED := 42` and
      `FUZZER_ITERATIONS := 500` at the top, mirroring `test_audio_logic.gd`. One test per property, each
      tagged `# Feature: stalker-enemy, Property N: <text>`. Assert relations, never repeat the
      implementation formula.
    - Properties 1 (light off never lit), 2 (lit matches range-and-cone, with the enemy position built
      from a chosen distance and angle), 3 (scale-invariant forward), 4 (timer never negative), 5
      (relocation exactly at the limit), 6 (**continuous light relocates within the limit plus one frame,
      deltas at most 0.25 s, therefore inside 1.0 s**), 7 (no light, no relocation), 8 (one unlit frame
      resets the timer), 9 (`step_toward` never overshoots or increases the distance), 10 (step no-op
      below the threshold), 11 (catch monotonic in distance, negative radius never catches).
    - Edge-case example tests: `test_is_lit_edge_cases` (enemy at the camera, zero forward, exact range
      and angle boundary) and `test_is_caught_edge_cases` (negative radius, exactly on the radius, zero
      distance), and `test_named_constants` (the 18 values).
    - _Requirements: 14.1, 14.2, 14.3, 14.4, 14.7, 14.8, 1.16_
    - _Design: Correctness Properties 1 to 11, test_stalker_logic.gd table_
  - [x] 2.2 Relocation and first spawn: properties 12 to 14, 16, 17 and the examples
    - Append to the same file. Properties 12 (**relocation chooses only eligible candidates behind the
      player**: asserts only the behind and 15 m halves, never the beam rejecting), 13 (deterministic,
      empty gives -1, no eligible candidate gives the lowest x), 14 (ordered and monotonic in roll), 16
      (`chase_target` keeps x and y, clamps z in the corridor ranges, unchanged outside), 17 (first spawn:
      preferred, nearest west, farthest, empty).
    - **Note B example test** `test_choose_relocation_beam_rejects_when_min_distance_is_small`: an example
      only, never a property. Call with `min_distance = 5.0` (below `BEAM_RANGE_M`), one candidate 6 m
      behind the player **inside** the cone (rejected) and one at the same distance **outside** the cone
      (accepted).
    - Example tests `test_choose_relocation_behind_min_and_fallback_examples` (x equal to the player x
      skipped, 14.9 m skipped, 15.0 m accepted, no eligible gives the lowest x) and
      `test_choose_first_spawn_examples` with the five shipped marker x values (29, 36, 62, 70, 78):
      player x 57 gives `Spawn_B1`; player x 40 gives the farthest marker; player x 70 with preferred
      index -1 gives the nearest west marker.
    - _Requirements: 14.5, 14.18, 14.21, 14.22, 4.1, 4.2, 4.3, 4.4, 4.14, 4.15, 4.16, 4.17, 4.18, 7.7, 7.8, 7.9_
    - _Design: Properties 12, 13, 14, 16, 17, Note B, test_stalker_logic.gd table_
  - [x] 2.3 Chase start, door rule and state table: properties 15, 18, 19 and the truth tables
    - Append to the same file. Properties 15 (transition table total, `CAUGHT` and `ENDED` absorbing), 18
      (chase start is a latch with a 2.0 s delay), 19 (**a door close needs every precondition**, fuzzing
      the booleans and two x values).
    - **`test_next_state_truth_table`**: exhaustive, all **25** `(state, event)` pairs with a literal
      expected table.
    - **`test_can_close_door_truth_table`**: exhaustive over the **five booleans (32) times three player
      x values (96 cases)**: 82.4, 82.5 and 82.6 for the door at 82.0, with exactly **one** combination
      returning true (all booleans allowing, x = 82.6; equal to 82.5 is not allowed).
    - `test_has_left_crew_room_boundaries` (46.99 and 57.01 outside with the clue, 47 and 57 inside, any x
      without the clue false) and `test_should_start_chase_boundaries` (1.99 false, 2.0 true, -1 false, NaN
      false, leaving the room true at 0.0, already started false).
    - Lint the whole test file.
    - _Requirements: 14.6, 14.23, 14.8, 6.4, 6.5, 6.6, 6.7, 8.1, 8.2, 8.3, 8.4, 8.5, 8.6, 8.7, 15.8_
    - _Design: Properties 15, 18, 19, test_stalker_logic.gd table_

- [x] 3. Checkpoint: StalkerLogic suite green
  - Run `--headless --import` once so the editor knows `StalkerLogic`, then run the whole suite headless
    (`GODOT_BIN` set, output redirected to a log in `cmd` and read with the file reader). Ensure
    `test_stalker_logic.gd` passes and the **baseline 116 tests still pass with 0 orphans**. Report the new
    total. Delete the logs and `game/reports/` with a separate `Remove-Item -Recurse -Force`. Ensure all
    tests pass, ask the user if questions arise.

- [x] 4. ExitDoor script and the level nodes (Req 4.7, 4.11, 4.12, 15.1 to 15.5, 15.18, 13.10)
  - [x] 4.1 Create `exit_door.gd`
    - Create `game/lost_souls/level/exit_door.gd` with `class_name ExitDoor`, `extends Node3D`, the
      `closed` signal, constants `OPEN_LIFT_M` 3.1, `CLOSED_Y` 1.5, `CLOSE_SECONDS` 0.4, fields `_closed`
      and `_tween`, `@onready var _slab: MeshInstance3D = $Slab`.
    - `_ready()` puts the slab at `CLOSED_Y + OPEN_LIFT_M` (the door starts open). `close()` is one-way and
      idempotent: set `_closed` first, tween the slab to `CLOSED_Y` over `CLOSE_SECONDS` (quad ease-in),
      then emit `closed`. `is_closed()` and `interact_point()` (the slab centre, 1.5 m above the origin).
    - The script adds no `CollisionObject3D` and no `Area3D`. Lint after writing.
    - _Requirements: 15.1, 15.2, 15.3, 15.4, 15.5, 7.13_
    - _Design: Exit door_
  - [x] 4.2 Add the five spawn markers to `day1_level.tscn`
    - Edit `game/lost_souls/level/day1_level.tscn` with precise text edits (UTF-8 no BOM, LF). Add five
      `Marker3D` nodes under the root, each at y = 0 and z = 0: `Spawn_B1` (29), `Spawn_B2` (36),
      `Spawn_C1` (62), `Spawn_C2` (70), `Spawn_C3` (78). All five are in group `stalker_spawn`. **Only
      `Spawn_B1` is also in `stalker_first_spawn`.** (The level has no spawn markers yet, so there is no
      group to move.) Leave `StalkerPlaceholder` and its `StalkerStepEmitter` unchanged.
    - No other node, geometry, material or light changes.
    - _Requirements: 4.7, 4.11, 4.12, 13.10, 11.2_
    - _Design: Spawn markers and why a straight line is safe, Level changes_
  - [x] 4.3 Add the `ExitDoor` node with `Slab`, `CloseEmitter`, `BangEmitter` to `day1_level.tscn`
    - Edit the same file (after 4.1 and 4.2). Add an ext_resource for `res://lost_souls/level/exit_door.gd`
      and a sub-resource `BoxMesh_exit_door` (`size = Vector3(0.1, 3.0, 2.2)`, `material =
      SubResource("ShaderMaterial_wall")`), and raise `load_steps` by 2.
    - Add `ExitDoor` (`Node3D`, group `exit_door`, script `exit_door.gd`) at (82, 0, 0) with children:
      `Slab` (`MeshInstance3D`, local (0, 1.5, 0), the new mesh), `CloseEmitter` and `BangEmitter`
      (`AudioStreamPlayer3D`, bus `SFX`, `unit_size` 6.0, `max_distance` 40.0, **no stream, no script, no
      group**). `CloseEmitter` at local (0, 1.5, 0) with `volume_db` 0; `BangEmitter` at local (-0.5, 1.5, 0)
      with `volume_db` +6.0.
    - **No collision node** on the door. The `ExitZone` node and its shape stay as they are.
    - _Requirements: 15.1, 15.2, 15.18, 13.10_
    - _Design: Exit door, Level changes_

- [x] 5. The Stalker node and scene (Req 5, 6.10, 6.13, 7, 8, 10, 11, 12)
  - [x] 5.1 `stalker.gd`: declarations, signals, public interface, state machine, audio hook
    - Create `game/lost_souls/enemy/stalker.gd` with `class_name Stalker`, `extends Node3D`, signals
      `caught` and `relocated(spawn_position: Vector3)`, constants `GROUP_SPAWN`, `GROUP_FIRST_SPAWN`,
      `PARK_POSITION`, and the private fields from the design (`_state`, `_chase_started`,
      `_warned_no_spawns`, `_lit_timer`, `_reappear_left`, `_beam_range`, `_beam_half_angle_deg`,
      `_spawns`, `_first_index`, `_rng`, and the four cached references `_player`, `_camera`,
      `_flash_light`, `_placeholder`).
    - `_ready()` randomizes `_rng`, sets `visible = false` and parks at `PARK_POSITION`. `_process(delta)`
      calls `tick(delta)`. Add `bind()`, `start_chase()` (latched; reads the markers once; one warning and
      stays DORMANT with no markers; uses `choose_first_spawn`), `end_chase()`, `check_catch()` (state
      guard), `tick(delta)` (`match` on state), the getters (`get_state`, `is_chase_started`,
      `get_lit_timer`), `seed_rng`, `_read_spawn_markers`, `_warn_no_spawns`, `_appear_at`,
      `_follow_placeholder`, `_face`, **`_alive(node: Variant)`**, `_refs_alive`, `_apply_event` (the ONLY
      place `_state` is assigned, sets `visible`, zeroes `_lit_timer`, sets `_reappear_left` on
      RELOCATING, emits `caught` after the audio call) and `_update_audio` (`set_stalker_speed` only when
      entering or leaving CHASING).
    - Add `_tick_chasing` and `_tick_relocating` as **minimal stubs** (task 5.2 completes them) so the
      file parses and lints. The stalker connects to no `GameState` signal.
    - _Requirements: 5.1, 5.2, 5.3, 5.4, 6.10, 6.13, 6.15, 8.8, 8.9, 8.10, 8.11, 10.1, 10.4, 10.5, 10.7, 11.3, 11.4, 13.4, 13.5, 13.6_
    - _Design: Stalker node, State application_
  - [x] 5.2 `stalker.gd`: chasing, relocating, lit test, relocation pick
    - Edit the same file (after 5.1). Complete `_tick_chasing(delta)` in the design order: refs alive,
      lit test, `advance_lit_timer`, `should_relocate` (relocate wins over the catch), `chase_target`,
      `step_toward` at `CHASE_SPEED`, `_face`, `_follow_placeholder`, `check_catch()`.
    - Complete `_tick_relocating(delta)`: count `_reappear_left` down with `maxf(delta, 0.0)`, then pick a
      spawn with `_pick_index` (-1 means hold and retry next frame, no error), `_appear_at` the spot
      **before** the state change, apply `REAPPEAR_ELAPSED`, emit `relocated`.
    - Add `_is_lit_now` (never lit when the light or the camera is not alive; lit point is the origin
      raised by `LIT_POINT_HEIGHT_M`), `_pick_index` (markers raised by `LIT_POINT_HEIGHT_M`,
      `SPAWN_MIN_DISTANCE_M`, `_rng.randf()`), `_camera_forward`.
    - No `get_node` call anywhere, no thread, no physics body. Lint, check functions under 40 lines.
    - _Requirements: 2.7, 2.8, 3.7, 3.8, 3.9, 3.10, 3.11, 3.12, 4.9, 7.1, 7.11, 7.12, 7.13, 11.2, 11.6, 10.6_
    - _Design: Chasing and relocating, Helpers, Per-frame flow_
  - [x] 5.3 Create `stalker.tscn`
    - Create `game/lost_souls/enemy/stalker.tscn` (UTF-8 no BOM, LF). Root `Stalker` (`Node3D`, script
      `stalker.gd`, `visible = false`, position (0, -100, 0)) with a child `Body` (`Node3D`) holding six
      `MeshInstance3D` nodes from the design table: `Torso`, `Head`, `LegL`, `LegR`, `ArmL`, `ArmR` (boxes
      and one sphere, subdivided, total height 2.45 m, `cast_shadow = 0`).
    - One shared `ShaderMaterial` sub-resource on `res://addons/ps1_resurrect/shaders/ps1_surface.gdshader`
      with the texture `res://lost_souls/level/gray_box_albedo.png`, `albedo_color = Color(0.1, 0.11,
      0.14, 1)`, `uv_scale` (1, 1), `uv_offset` (0, 0), `use_vertex_color` false, `alpha_cutout` false.
      No new texture, no `.glb`, no Blender file.
    - **No `Light3D`, no `CollisionObject3D`, no `Area3D`.** At most 12 meshes (this scene has 6).
    - _Requirements: 12.1, 12.2, 12.3, 12.4, 12.5, 12.6, 5.1, 5.5, 7.13_
    - _Design: Stalker scene_

- [x] 6. The ONE `audio_manager.gd` addition (Req 11.1, 11.11, 13.8, 15.17)
  - [x] 6.1 Add the `door_close` and `door_bang` cue slots and the two methods
    - Edit `game/lost_souls/audio/audio_manager.gd` **only to add**: two new entries at the end of `CUES`
      (`&"door_close"` with path `res://lost_souls/audio/door_close_01.ogg`, `&"door_bang"` with path
      `res://lost_souls/audio/door_bang_01.ogg`, both bus `BUS_SFX`, same `{path, bus}` shape) and two
      public methods `play_door_close(emitter: Variant) -> void` and `play_door_bang(emitter: Variant) ->
      void`, each calling `_play_3d` with its slot. **The parameter is `Variant`**, because a freed
      instance cannot be passed to a typed `Node` or `Object` parameter.
    - **Change nothing else.** Every constant (`STEP_STRIDE_M`, `STEP_MIN_S`, `STEP_MAX_S`, `DEMO_SPEED`,
      `MAX_POSITIONAL_PLAYERS`), `_play_3d`, **`_positional_playing()`** (add no door emitter to it),
      `begin_ending_fade`, `reset()` and the four existing cues stay byte for byte. Check with
      `git diff` that only additions exist. Lint.
    - Verify the two `.ogg.import` files exist next to the sounds and contain `loop=false` (read-only
      check; the files are already committed).
    - _Requirements: 15.17, 11.1, 11.11, 13.8, 13.12, 13.13_
    - _Design: AudioManager door addition_
  - [x] 6.2 Add the AudioManager addition tests to `test_audio_smoke.gd`
    - Append to the existing `game/tests/test_audio_smoke.gd` (add cases only; the `_trigger_ending`
      change comes later in task 10.2). Both new slots exist in `CUES` with bus `SFX` and the two paths;
      `play_door_close` and `play_door_bang` on a live `AudioStreamPlayer3D` raise `play_count` of their
      slot by 1; a freed emitter and a null emitter passed to either method raise no error and play
      nothing; `AudioManager._resolve_path(&"door_close", "res://lost_souls/audio/missing.ogg")` returns
      null and `has_warned(&"door_close")` is true after exactly one warning.
    - **Cap test (Req 14.30).** Assert that the door sounds STILL PLAY with all 4 drip emitters and the
      footstep emitter playing: spawn the Day 1 scene, make the 4 drip emitters and the stalker footstep
      emitter play (5 counted), confirm all 5 `is_playing()`, then call `play_door_close` and
      `play_door_bang` on a live emitter and assert `play_count(&"door_close")` and
      `play_count(&"door_bang")` **each rise by 1**. Do not touch `_positional_playing()`.
    - The existing `REAL_SLOTS` tests keep covering only the four original slots and need no change. Lint,
      then run `test_audio_smoke.gd` headless and read the log.
    - _Requirements: 14.28, 14.30, 15.17, 15.21_
    - _Design: AudioManager door addition (cap budget), test_door_cues_in_audio_manager_

- [x] 7. HUD: catch overlay and text parameters (Req 9.5, 13.10, 15.7, 15.15)
  - [x] 7.1 Add the `CatchScreen` node to `day1_hud.tscn`
    - Edit `game/lost_souls/ui/day1_hud.tscn` with a precise text edit. Append `CatchScreen` (`ColorRect`)
      **after** `EndingScreen` so it draws on top: `visible = false`, `modulate = Color(1, 1, 1, 0)`,
      full-rect anchors, `mouse_filter = 2`, `color = Color(0, 0, 0, 1)`. No other node changes.
    - _Requirements: 9.5, 13.10_
    - _Design: Day 1 HUD changes_
  - [x] 7.2 Edit `day1_hud.gd`: catch methods and text parameters
    - Edit `game/lost_souls/ui/day1_hud.gd` (after 7.1). Add constants `PROMPT_READ_TEXT` ("[E] Read note"),
      `PROMPT_DOOR_TEXT` ("[E] Close door"), `DOOR_NUDGE_TEXT` ("Close the door."), fields
      `_catch_started` and `_catch_tween`, `@onready var _catch_screen: ColorRect = $CatchScreen`.
    - `show_prompt(on: bool, text: String = PROMPT_READ_TEXT)` (every existing call keeps its behaviour),
      `show_exit_nudge(text: String = EXIT_NUDGE_TEXT)` (the rest of the body unchanged),
      `show_catch(duration: float)` (**idempotent**, ignored once the ending screen started, hides the
      prompt, clue and nudge, fades `modulate:a` to 1.0 over `maxf(duration, 0.0)` with `create_tween()`),
      `is_catch_started()`. `_ready` also sets the overlay transparent and hidden.
    - The HUD does not depend on `StalkerLogic` (the duration is a parameter). Lint.
    - _Requirements: 9.5, 13.10, 15.7, 15.15_
    - _Design: Day 1 HUD changes_

- [x] 8. Register the new classes
  - [x] 8.1 Import twice and confirm the new scripts compile
    - Run `--headless --import` **twice** (output read with the file reader) so `stalker_logic.gd`,
      `stalker.gd`, `exit_door.gd` and the new test file get `.uid` files and `Stalker`, `StalkerLogic` and
      `ExitDoor` are in the global class cache. Confirm no parse error and no "hides an autoload
      singleton" error.
    - Confirm the `.uid` files exist and are untracked-but-new (to be committed in task 17), the
      `[autoload]` list in `project.godot` still has exactly `GameState` and `AudioManager`, and
      `git status` shows no change to `player.gd`, `flashlight.gd` or `game/addons/ps1_resurrect/`.
    - Lint every new `.gd` file.
    - _Requirements: 10.3, 13.8, 13.6_
    - _Design: Steering compliance notes_

- [x] 9. Day1Scene hooks (Req 6, 9, 10, 13, 15), five sequential edits to ONE file
  - [x] 9.1 Instantiate and bind the stalker and the door
    - Edit `game/lost_souls/level/day1_scene.gd` only. Add `const STALKER_SCENE: PackedScene =
      preload("res://lost_souls/enemy/stalker.tscn")`, `signal restart_requested`, `var auto_restart: bool
      = true`, and the fields `_stalker: Stalker`, `_door: ExitDoor`, `_caught`, `_chase_started`,
      `_first_close_elapsed = -1.0`, `_door_closed`, `_door_clock = -1.0`, `_door_close_played`,
      `_door_bang_played`, and the **untyped `Variant`** fields `_close_emitter` and `_bang_emitter`.
      Declare all of them here; if the linter or engine warns about a not-yet-used private field, tell the
      user instead of dropping the field.
    - In `_resolve_nodes` add `_bind_stalker(root, level, player)` and the door lookup (`get_first_node_in_group("exit_door") as ExitDoor`,
      then `get_node_or_null("CloseEmitter")` and `("BangEmitter")` cached once). Add `_bind_stalker` as in
      the design (instantiate under `content_root()`, `bind(player, _camera, light, placeholder)` with the
      light read through `get_node_or_null("PitchPivot/Flashlight_Light")`, connect `caught` to
      `_on_stalker_caught`). The stalker exists **before** `_bind_audio` runs. Add a minimal
      `_on_stalker_caught` stub and `is_caught()` (task 9.3 completes them).
    - Leave `_handle_interact_press`, `_run_ending`, `_capture_mouse` and `_bind_audio` unaltered. Lint.
    - _Requirements: 13.1, 13.2, 13.3, 10.5_
    - _Design: Day 1 scene hooks, Stalker binding_
  - [x] 9.2 The chase-start trigger
    - Edit the same file (after 9.1). Add 
otify_note_closed()` (sets `_first_close_elapsed` to 0.0 only
      while it is still below 0) and `advance_chase_start(delta)` (returns once started, ended, caught or
      door-closed; counts `_first_close_elapsed` with `maxf(delta, 0.0)`; asks `StalkerLogic.has_left_crew_room`
      and `should_start_chase`; latches `_chase_started` and calls `_stalker.start_chase()` exactly once).
    - In `_process` rename the unused `_delta` to `delta` and call `advance_chase_start(delta)` before
      `_update_interact()`; the early return for `_ended` stays. In `_update_interact`, after the existing
      `_handle_interact_press(targetable, open)` call, add the note-closed hook: if the note was open and is
      not open now, call 
otify_note_closed()`. Opening the note starts nothing, and the chase is not
      started from any `GameState` signal.
    - _Requirements: 6.1, 6.2, 6.3, 6.8, 6.9, 6.11, 6.12, 6.14, 6.16, 10.6_
    - _Design: Chase start, Day 1 scene hooks_
  - [x] 9.3 The catch handler and restart seam
    - Edit the same file (after 9.2). Complete `_on_stalker_caught()` (returns on `_ended`, `_caught` or
      `_door_closed`; latches `_caught`; hides the prompt and the clue; `_hud.show_catch(
      StalkerLogic.CATCH_FADE_S)`; `AudioManager.begin_ending_fade(StalkerLogic.CATCH_FADE_S)`; sets the
      Player `process_mode` to `Node.PROCESS_MODE_DISABLED`; releases the mouse; `_schedule_restart()`).
    - Add `_schedule_restart()` (a tween **owned by this node**, so a freed scene never restarts),
      `_request_restart()` (emits `restart_requested`, and calls `get_tree().reload_current_scene()` only
      when `auto_restart` is true and the node is in the tree). Make the existing guards in `_input` and
      `_update_interact` also stop on `_caught` and `_door_closed` (one condition each).
    - **No test may call `reload_current_scene()`.** Lint.
    - _Requirements: 9.3, 9.4, 9.5, 9.6, 9.7, 9.8, 9.9, 9.11, 9.12, 9.13_
    - _Design: Catch sequence, Stalker binding, catch, restart, and ending hooks, guard edits_
  - [x] 9.4 The door interaction
    - Edit the same file (after 9.3). Add `_is_door_targetable()` (`InteractMath.is_targetable` against
      `_door.interact_point()` with `DOOR_RANGE_M` 4.0 and 35.0 degrees; the clue keeps its 2.0 m `max_range`), `_door_allows_close(
      targetable)` (calls `StalkerLogic.can_close_door` with `GameState.clue_found`, the Player x, the door
      x, `_stalker_caught()`, `targetable`, `_door.is_closed()`, `_ended`), `_stalker_caught()`,
      `_update_prompt(...)` (the door prompt "[E] Close door" wins while the door can close, otherwise the
      existing clue prompt rule), `_end_stalker()` (skips a freed stalker).
    - Add `_try_close_door(targetable) -> bool`: **`Stalker.check_catch()` first, then the door rule**;
      latch `_door_closed` first, set `_door_clock = 0.0`, `_door.close()`, `_end_stalker()`, hide the
      prompt and the clue, set the Player `process_mode` to disabled. Add the public seam
      `close_exit_door() -> bool` (`_try_close_door(true)`). In `_update_interact` the door press comes
      before the clue press and takes precedence over closing an open note.
    - Guard every use of `_door` and `_stalker` with `is_instance_valid`. Lint.
    - _Requirements: 15.6, 15.7, 15.8, 15.9, 15.10, 15.11, 15.12, 15.13, 9.10, 10.1_
    - _Design: Exit door sequence, The door close, Catch and door guards_
  - [x] 9.5 The delta-driven door timeline
    - Edit the same file (after 9.4). Add constants `DOOR_CLOSE_S: float = ExitDoor.CLOSE_SECONDS`,
      `DOOR_BANG_DELAY_S: float = 1.2`, `DOOR_ENDING_DELAY_S: float = 2.0`, and the public
      `advance_door_sequence(delta)`: returns before the press or after the Ending; adds `maxf(delta, 0.0)`
      to `_door_clock`; at `DOOR_CLOSE_S` calls `AudioManager.play_door_close(_close_emitter)` once; at
      `DOOR_CLOSE_S + DOOR_BANG_DELAY_S` calls `AudioManager.play_door_bang(_bang_emitter)` once; at
      `DOOR_ENDING_DELAY_S` calls the **unchanged** `_run_ending()`. Call it from `_process(delta)` before
      `advance_chase_start`.
    - No `SceneTreeTimer`, no real-time clock, no `get_node`. The sounds are driven by this clock, never
      by the `closed` signal. Do not edit `_run_ending`. Lint.
    - _Requirements: 15.11, 15.12, 15.19, 15.20, 15.21, 10.6, 13.3_
    - _Design: Day 1 scene hooks (advance_door_sequence), Door timeline_

- [x] 10. Update the existing tests that triggered the ending through `ExitZone` (Req 16)
  - [x] 10.1 Update `test_day1_smoke.gd`
    - Edit `game/tests/test_day1_smoke.gd`. **Update, do not delete**, these two tests:
      `test_exit_without_clue_does_not_end` (move the Player to (86, 0.9, 0) with the clue unfound, call
      `close_exit_door()`, assert it returns false, `is_ended()` is false, the door is open, the Player is
      not disabled) and `test_exit_with_clue_ends_once` (mark the clue, move the Player to (86, 0.9, 0),
      `scene.set_process(false)`, call `close_exit_door()` (true), `advance_door_sequence(DOOR_ENDING_DELAY_S
      + 0.05)`, assert the same ending outcomes as before (ended, Player disabled, mouse visible), then a
      second `close_exit_door()` returns false and the state stays ended).
    - In this file's scene-spawn helper (the one that instantiates `day1_scene.tscn`), set
      `scene.auto_restart = false` right after instantiating (before `add_child`), so a catch in any
      long-running existing test can never call `reload_current_scene()` under gdUnit4 (it would reload the
      runner).
    - `test_interact_action_marks_clue` and every other test stay unchanged. Keep `AudioManager.reset()`
      in `after_test`. Run the file headless.
    - _Requirements: 16.1, 16.5_
    - _Design: Existing tests that change_
  - [x] 10.2 Update the `_trigger_ending` helper in `test_audio_smoke.gd`
    - Edit `game/tests/test_audio_smoke.gd` (after 6.2). Change the helper `_trigger_ending(scene)` to mark
      the clue, `scene.set_process(false)`, `AudioManager.set_process(false)`, move the Player to (86, 0.9,
      0), call `scene.call("close_exit_door")`, then `scene.call("advance_door_sequence",
      DOOR_ENDING_DELAY_S + 0.05)`, so `begin_ending_fade` has started.
    - In this file's scene-spawn helper (`_spawn_day1()`), set `scene.auto_restart = false` right after
      instantiating (before `add_child`), so a catch in any long-running existing test can never call
      `reload_current_scene()` under gdUnit4 (it would reload the runner). Production still restarts,
      because `auto_restart` defaults to true.
    - Its three dependants (`test_scene_ending_fades_buses_over_hud_constant`,
      `test_scene_ending_then_simulated_restart`, `test_scene_restart_mid_fade_is_not_silent`) **keep their
      assertions**. Do not touch the Atrium demo and emitter-count tests or `REAL_SLOTS`.
    - Found by the 9.5 suite run: `test_scene_positional_player_cap_and_groups` (line about 443) counts EVERY
      `AudioStreamPlayer3D` node in the Day-1 scene and asserts at most 6, which now fails (7) because the two door
      emitters (`CloseEmitter` and `BangEmitter`) are 3D players too. The cap in `AudioManager` counts only the 4 drips and
      the footstep emitter (`_positional_playing()`), so update that test to count only the nodes in the groups
      `drip_emitter` and `stalker_step_emitter` (expect 4 and 1, 5 in total, below the cap) and to assert separately
      that the scene has exactly 2 door emitters under `ExitDoor`; keep the playing-count-over-time assertion (at most
      `MAX_POSITIONAL_PLAYERS`). Do not change `AudioManager`.
    - Run `grep` over `game/tests/` for `exit_zone` and `body_entered` to confirm no other test still ends
      the game through the zone. Run `test_audio_smoke.gd` headless.
    - _Requirements: 16.2, 16.5, 11.7_
    - _Design: Existing tests that change_

- [x] 11. Remove the ExitZone ending trigger (Req 15.14, 15.15, 15.16)
  - [x] 11.1 `_on_exit_zone_body_entered` only nudges; `can_end` doc comment
    - Edit `game/lost_souls/level/day1_scene.gd`. `_on_exit_zone_body_entered(body)` returns when `_ended`,
      `_caught`, `_door_closed` or `body != _player`; otherwise it calls
      `_hud.show_exit_nudge(Day1Hud.DOOR_NUDGE_TEXT)` when `GameStateLogic.can_end(GameState.clue_found,
      true)` is true and `_hud.show_exit_nudge()` otherwise. It no longer calls `_run_ending`.
    - Edit **only the doc comment** of `GameStateLogic.can_end` in `game/lost_souls/level/game_state_logic.gd`
      to say it now selects the exit nudge text (true selects "Close the door."). The behaviour and
      `test_can_end_truth_table` stay unchanged.
    - Run the whole suite headless; it must be green with the updated tests from task 10.
    - _Requirements: 15.14, 15.15, 15.16, 13.11_
    - _Design: The ExitZone handler only shows a nudge_

- [x] 12. Stalker smoke tests (Req 14.9 to 14.30), seven sequential appends to ONE file
  - [x] 12.1 Scaffolding, dormant state, layout and fog checks
    - Create `game/tests/test_stalker_smoke.gd` extending `GdUnitTestSuite`. `before_test` and `after_test`
      call `GameState.reset()` and `AudioManager.reset()` and release the `interact` action. Helpers: spawn
      the Day 1 scene, `set_process(false)` on the scene, the stalker and `AudioManager`, `seed_rng(42)`,
      a step helper that pairs `Stalker.tick(delta)` with `AudioManager.advance(delta)`, a helper that turns
      the light on through the Flashlight node (the real `flashlight_toggle` action), a helper that
      simulates a restart by freeing the scene and instantiating a new one (never `reload_current_scene()`).
    - Tests: `test_dormant_before_clue` (exists, DORMANT, `visible` false, no mesh drawn, speed 0, at most
      12 meshes, no `CollisionObject3D` or `Light3D`), `test_spawn_markers_layout` (5 markers, y and z 0,
      2 in Corridor B and 3 in Corridor C, `stalker_first_spawn` holds only `Spawn_B1` at x 29),
      `test_relocation_sweep_on_route` (every whole x from 44 to 90 has an eligible marker, every whole x
      below 44 returns the `Spawn_B1` index), `test_fog_far_within_spawn_distance`.
    - _Requirements: 14.9, 14.13, 14.19, 14.20, 5.1, 5.7, 4.7, 4.11, 4.12, 4.19, 4.20, 12.6_
    - _Design: test_stalker_smoke.gd table_
  - [x] 12.2 Chase start tests
    - Append to the same file. `test_note_open_starts_no_chase`, `test_first_close_starts_chase_after_delay`
      (1.9 s still DORMANT, 2.0 s CHASING, `visible` true, speed 4.0, position (29, 0, 0)),
      `test_leaving_crew_room_starts_chase_early` (x 58 and x 46; walking through 47 to 57 without the clue
      starts nothing), `test_chase_start_latch` (reopen and close, second `start_chase()`),
      `test_chase_never_starts_without_clue`, `test_first_spawn_fallback_in_scene` (player at x 40 starts at
      the farthest marker, at x 57 at `Spawn_B1`). Drive time with `scene.advance_chase_start(delta)` and
      `scene.notify_note_closed()`.
    - _Requirements: 14.10, 6.1, 6.2, 6.3, 6.5, 6.9, 6.10, 6.11, 4.13, 4.15, 5.4_
    - _Design: Chase start, test_stalker_smoke.gd table_
  - [x] 12.3 Lit relocation, speed and footsteps tests
    - Append to the same file. `test_lit_relocates_and_hides` (light turned on **through the Flashlight
      node**, stalker placed in the beam, 0.1 s ticks; hidden within `LIT_LIMIT_S` plus one frame; speed 0
      while hidden; after `REAPPEAR_DELAY_S` it reappears at a marker at least 15 m away with x below the
      player x), `test_speed_only_while_chasing` (speed 4.0 only in CHASING and 0 in DORMANT, RELOCATING,
      CAUGHT, ENDED), and **`test_footsteps_before_catch`** (`AudioManager.set_process(false)` plus
      `AudioManager.advance(delta)` beside every tick: no step before 0.40 s, the first step by 0.40 s plus
      one frame, `play_count(&"stalker_step")` at least 1 **before** the stalker is ticked into catch range).
    - _Requirements: 14.11, 14.17, 3.7, 3.8, 3.9, 11.6, 11.9_
    - _Design: Test note 1 (lit path), Test note 2 (footsteps before a catch)_
  - [x] 12.4 Catch tests
    - Append to the same file. `test_catch_fades_and_restarts_once` (`auto_restart = false`; the chase
      started, the stalker ticked onto the player; `caught` once, Player disabled, mouse visible,
      `AudioManager.is_ending()` true, `Day1Hud.is_catch_started()` true, `restart_requested` emitted
      exactly once after the 1.0 s fade, a repeated catch check emits nothing), `test_catch_ignored_after_ending`,
      `test_door_ignored_after_catch` (`close_exit_door()` false, `is_ended()` false, door open),
      `test_free_scene_during_catch_fade` (no restart request after freeing).
    - _Requirements: 14.12, 14.14, 9.3, 9.4, 9.8, 9.9, 9.10, 9.12, 9.13_
    - _Design: Catch sequence, test_stalker_smoke.gd table_
  - [x] 12.5 Door rule tests
    - Append to the same file. `test_door_close_rules` (Player at x 86 with the clue: true, door closed,
      stalker ENDED, Player disabled, `is_ended()` false until `advance_door_sequence(DOOR_ENDING_DELAY_S)`;
      a second close false; no clue, x 80, or after the ending: false and the door stays open),
      `test_door_clearance_in_scene` (x 82.1 refuses, exactly 82.5 refuses, 82.6 closes, the prompt reads
      "[E] Close door" at 82.6 and is hidden after the press), `test_door_press_despawns_stalker`,
      **`test_door_and_catch_same_frame_resolves_to_catch`** (stalker 0.5 m away; `close_exit_door()`
      false, `is_caught()` true, the door open), and `test_door_interact_press_closes_it` (the real
      `interact` action, Player at (84, 0.9, 0) aimed at the slab, prompt "[E] Close door", the timeline
      starts, the Ending after `DOOR_ENDING_DELAY_S`; aiming away does not close it).
    - _Requirements: 14.24, 14.29, 15.6, 15.7, 15.8, 15.9, 15.10, 15.11, 15.12, 15.13, 16.4_
    - _Design: Exit door sequence, test_stalker_smoke.gd table_
  - [x] 12.6 Door timeline tests
    - Append to the same file. **`test_door_timeline_order_and_timing`** (scene and `AudioManager` on
      explicit steps; 0.05 s steps; record `play_count(&"door_close")`, `play_count(&"door_bang")` and
      `is_ended()` after each step: close 0 and bang 0 until the clock passes 0.4 s, close 1 after; bang 0
      until it passes 1.6 s, bang 1 after with close still 1; `is_ended()` false at 1.95 s and true at
      2.05 s; counts stay 1; **never an equality on a float sum**), `test_no_catch_during_door_wait`
      (stalker teleported onto the Player: no `caught`, `is_caught()` false, `is_catch_started()` false,
      Enter does not restart), `test_free_scene_during_door_wait` (no error, `restart_requested` never
      emitted, `play_count(&"door_bang")` still 0), `test_door_missing_files_still_ends_on_time` (free
      `CloseEmitter` and `BangEmitter`: no error, both counts 0, `is_ended()` true at 2.05 s).
    - _Requirements: 14.25, 14.26, 14.27, 14.28, 15.19, 15.20, 15.21_
    - _Design: Door timeline, test_stalker_smoke.gd table_
  - [x] 12.7 ExitZone, restart and regression tests
    - **First split the suite (found by 12.6).** `test_stalker_smoke.gd` reached 1080 lines and fails gdlint's
      `max-file-lines: 1000`. Before adding anything, move the shared helpers, constants and `before_test`/`after_test` into
      a new base script `game/tests/stalker_smoke_base.gd` (`extends GdUnitTestSuite`, no `test_` prefix so gdUnit4 does not
      run it as a suite), make `test_stalker_smoke.gd` extend it, and move the door tests (12.5 and 12.6: the door rules
      and the door timeline) into a second suite `game/tests/test_stalker_door_smoke.gd` that also extends the base. Keep
      every test name, assertion and smoke-case tag unchanged; each file stays under 1000 lines and lints clean.
    - Append to the same file. `test_exit_zone_only_nudges` (emitting `body_entered` on `exit_zone` with the
      Player: "I should find out what happened first." without the clue, "Close the door." with it,
      `is_ended()` false in both; Req 16.3), `test_simulated_restart_is_clean` (free the first scene,
      instantiate a second: stalker DORMANT, `chase_started` false, lit timer 0, speed 0, door open,
      chase-start counter unset, door latch clear, no error), and a regression check that
      `test_audio_smoke.gd` still has exactly one `stalker_step_emitter` and the Atrium demo test passes
      (a dormant stalker leaves the placeholder at (38, 0, 1)).
    - Lint the whole file.
    - _Requirements: 16.3, 14.12, 14.13, 14.14, 10.2, 11.7, 11.10_
    - _Design: test_exit_zone_only_nudges, test_simulated_restart_is_clean_

- [x] 13. Checkpoint: full suite green
  - Run `--headless --import` twice, then the whole suite headless (log read with the file reader).
    Ensure the baseline 116 tests, `test_stalker_logic.gd`, `test_stalker_smoke.gd`, the updated
    `test_day1_smoke.gd` and `test_audio_smoke.gd` all pass with **0 failures and 0 orphans**. Report the new
    total. Delete the logs and `game/reports/` with a separate `Remove-Item -Recurse -Force`. Ensure all
    tests pass, ask the user if questions arise.

- [-] 14. Checkpoint: EYE-AND-EAR check (manual, user, human task) (Req 14.15)
  - **Not executed by an agent.** The user plays `day1_scene.tscn` in the editor and confirms there are
    no errors in the output panel. Check by eye and ear:
  - **The look:** the stalker's silhouette in the fog (dim at 12 to 15 m, PS1 vertex snap and affine warp
    visible, it reads as a tall wrong shape and not a toy).
  - **The chase pacing at 4.0 m/s:** walking loses ground, sprinting holds the gap; it is seen coming out
    of the fog as the player reaches the door; the 0.40 s footstep cadence is already approved.
  - **The door reach:** the prompt shows from x 86 or less (DOOR_RANGE_M 4.0 m; the clue keeps
    2.0 m), and x 82.5 or less refuses. Decide whether the window (just above 82.5 to about 86) is
    fair.
  - **Door levels:** the close sound at 0 dB and the bang at +6 dB against the footsteps at +12 dB, and
    whether the bang's echo tail fades out with the screen.
  - **Corridor wall clipping:** the stalker's straight line from `Spawn_B1` into the Crew Room and along
    the corridors does not visibly cut a wall (the doorway clamp is 0.9 m).
  - **Relocation feel:** lit stalker vanishes within about 0.75 s and returns behind the player after
    3 s, never ahead.
  - **The catch fade:** 1.0 s to black with the sound, then a clean restart with the stalker dormant and
    the door open.
  - **The door reads as a door (Req 17, after task 16):** with the door open, the slab hangs about 0.5 m
    below the ceiling at the end of Corridor_C, with the dark rust frame (jambs and lintel) around the
    2.0 m opening, and it does not look like a bare gap.
  - **The hazard band (Req 17.4, 17.5):** the yellow and black stripes are visible along the bottom edge
    of the open slab from the corridor, are not covered by the lintel, and stay visible when the slab
    lands (at the floor).
  - **The red light (Req 17.11):** the dim red `DoorLamp` tints the door end of the corridor and is
    visible from about 10 m away; beyond about 15 m the fog hides it (this is the expected limit, not a
    bug). If it is too faint, tune `light_energy` (0.8 to 1.2) or tell the agent.
  - **Web build:** still unverified by this spec.
  - **Web export (later, user task, Req 17.14):** when the web export exists, open the web build and
    confirm the red `DoorLamp` renders (a plain `OmniLight3D` without shadows) and that the hazard stripes
    keep their sharp nearest-neighbour look. Mark it NOT VERIFIED until then.
  - Ensure all checks pass, ask the user if questions arise.

- [x] 15. Document this spec's additions
  - [x] 15.1 Append the stalker-enemy bullet to `docs/kiro-usage.md`
    - Append **one bullet** in the established style: Kiro (stalker-enemy spec, via spec-task-execution)
      added the one Day 1 creature: a **primitive humanoid** built from six boxes and a sphere with the
      existing `ps1_surface` material (no Blender, no `.glb`); the **door-closing escape** (the player runs
      to the exit door, turns, and closes it, then a 2.0 s timeline of close sound, bang from the other
      side and the ending); the **pure `StalkerLogic`** with its gdUnit4 property tests (seed 42, 500+
      iterations, including the steering rule "the enemy always relocates within 1 second of continuous
      light") and exhaustive truth tables for 
ext_state` and `can_close_door`; the **one `audio_manager.gd`
      addition** (two door cue slots and two methods); the HUD catch overlay; and that the addon,
      `player.gd` and `flashlight.gd` were **consumed unchanged**.
    - Do **not** repeat the door-sound disclosure line (already written) and do **not** touch
      `docs/progress.md` (session close handles it). Check for CR bytes after the edit.
    - _Requirements: 13.8, 13.12_
    - _Design: Steering compliance notes_

- [ ] 16. Door visuals (Req 17)
  - **Context.** Playtest feedback: "the exit door doesn't read as a door". This task changes only the
    look: the open slab hangs 0.5 m below the ceiling, with a hazard band, a rust frame and a dim red lamp.
    The door logic (rules, timeline, 4.0 m range, x > 82.5 clearance, 0.4 s close, sounds, no collision)
    stays unchanged. Numbers: open slab local y 4.0 (bottom edge 2.5), band 0.32 x 0.2 x 2.22 at slab
    local (0, -1.4, 0), jambs 0.5 x 2.75 x 0.3 at local (-0.45, 1.375, +/-1.15), lintel 0.5 x 0.25 x 2.6 at
    local (-0.45, 2.875, 0), lamp at local (-0.6, 2.6, 0). Gotchas that apply to every leaf: real tabs,
    UTF-8 without BOM, LF (check for CR bytes after each edit), the editor's text-replace tool for the
    `.tscn` (a PowerShell edit was blocked once), raise `load_steps` by the number of resources added,
    `--headless --import` twice, commit the `.uid` and `.import` files, lint every edited `.gd`, and delete
    the logs and `game/reports/` with a separate `Remove-Item -Recurse -Force` command.
  - [ ] 16.1 Generate the hazard-stripe PNG
    - Write a throw-away Python script (standard library only: `zlib` and `struct`, no PIL; the script is
      **not committed**, delete it afterwards) that writes `game/lost_souls/textures/hazard_stripe.png`:
      64 x 16 pixels, 8-bit RGB, no anti-aliasing, no gradient. Pixel (x, y) is yellow (230, 191, 26) when
      `(x + y) % 16 < 8` and near black (13, 13, 13) otherwise.
    - Run `--headless --import` twice so Godot writes `hazard_stripe.png.import`. Do not hand-write the
      `.import` file. Commit only the PNG and its `.import`.
    - _Requirements: 17.4_
    - _Design: Door visuals (Texture)_
  - [ ] 16.2 `exit_door.gd` and `day1_level.tscn`
    - `exit_door.gd`: change `OPEN_LIFT_M` from 3.1 to 2.5 and nothing else. Lint.
    - `day1_level.tscn` (**one writer**, editor text-replace): add one `ext_resource` for
      `res://lost_souls/textures/hazard_stripe.png` and five sub-resources: `ShaderMaterial_hazard`
      (`ps1_surface` shader, `albedo_color` white, the new texture, `uv_scale` (2.75, 1)),
      `ShaderMaterial_rust` (`ps1_surface` shader, `albedo_color` (0.28, 0.14, 0.09), the existing
      `gray_box_albedo.png`), `BoxMesh_hazard` (0.32, 0.2, 2.22), `BoxMesh_jamb` (0.5, 2.75, 0.3),
      `BoxMesh_lintel` (0.5, 0.25, 2.6). Raise `load_steps` by 6.
    - Set the `Slab` local y to 4.0. Add `HazardBand` (child of `ExitDoor/Slab`, local (0, -1.4, 0)),
      `Frame` (`Node3D`, child of `ExitDoor`) with `JambL` (-0.45, 1.375, -1.15), `JambR` (-0.45, 1.375,
      1.15), `Lintel` (-0.45, 2.875, 0), and `DoorLamp` (`OmniLight3D`, child of `ExitDoor`, local (-0.6,
      2.6, 0), `light_color` (1.0, 0.1, 0.05), `light_energy` 1.0, `omni_range` 5.0, `omni_attenuation` 1.5,
      `shadow_enabled` false).
    - **No** `CollisionObject3D` and **no** `CollisionShape3D` anywhere under `ExitDoor`. The other lights,
      the `ExitZone`, and the two emitters stay as they are. Run `--headless --import` twice.
    - _Requirements: 17.1, 17.3, 17.4, 17.5, 17.6, 17.7, 17.8, 17.9, 17.10, 17.12_
    - _Design: Door visuals, Level changes_
  - [ ] 16.3 Update the door tests and add the door-visual tests
    - `game/tests/stalker_smoke_base.gd`: change `SLAB_OPEN_Y` from 4.6 to 4.0 and add the constants
      `SLAB_BOTTOM_OPEN_Y` (2.5), `BAND_HEIGHT_M` (0.2), `OPENING_WIDTH_M` (2.0), `LIGHT_BUDGET_MAX` (6) and
      `LIGHT_BUDGET_RADIUS_M` (10.0). `test_door_starts_open` in `test_stalker_door_smoke.gd` is the only
      existing use of `SLAB_OPEN_Y` and follows the new value (add the bottom-edge assertion 2.5).
    - Append to `test_stalker_door_smoke.gd` (376 lines now, stay under the 1000 line lint limit; if it
      would exceed it, put the new tests in a new `test_stalker_door_visual_smoke.gd` that extends the
      same base): `test_door_open_pose_and_clearance`, `test_hazard_band_follows_slab`,
      `test_door_frame_is_visual_only`, `test_door_lamp_properties`, `test_light_budget_near_door` (for
      every `MeshInstance3D` whose world AABB overlaps x 72 to 92, count the `OmniLight3D` whose
      `omni_range` reaches the closest point of the AABB, at most 6), `test_open_slab_stays_in_gap`. Where a
      test waits for the slab tween, wait frames, never a float equality on time.
    - Keep every existing test name and assertion unchanged except the one `SLAB_OPEN_Y` value. Lint both
      files and check for CR bytes.
    - Run the two door suites (`test_stalker_door_smoke.gd`, and the visual file if created) and then the
      whole suite headless (log read with the file reader). Report the new total, 0 failures, 0 orphans.
      Delete the logs and `game/reports/` with a separate command.
    - _Requirements: 17.1 to 17.3, 17.5 to 17.10, 17.12, 17.13_
    - _Design: Door visuals (Test changes), test_stalker_smoke.gd table_

- [~] 17. Final checkpoint: everything wired and committed
  - Ensure the full suite is green with the new total and 0 orphans. Ensure every new `.gd` has its `.uid`
    file and they are tracked (`stalker_logic.gd.uid`, `stalker.gd.uid`, `exit_door.gd.uid`,
    `test_stalker_logic.gd.uid`, `test_stalker_smoke.gd.uid`). Ensure `git diff` of
    `game/addons/ps1_resurrect/`, `player.gd` and `flashlight.gd` is **empty**, the diff of
    `audio_manager.gd` is **additions only** (the existing cues untouched), the `[autoload]` list is still
    exactly `GameState` and `AudioManager`, and no `FileAccess`, `user://`, network call, thread,
    `CollisionObject3D` on the stalker or door, or `Light3D` on the stalker exists. Delete the logs and
    `game/reports/`.
  - **Git commit plan** on a `feature/stalker-enemy` branch, small focused commits, `.uid` files included,
    never force-pushed, merged through a pull request: (1) `StalkerLogic` and its tests; (2) `ExitDoor`
    script and level nodes; (3) `Stalker` node and scene; (4) the `audio_manager.gd` door addition and its
    tests; (5) HUD catch overlay and text parameters; (6) `day1_scene.gd` hooks, the updated existing
    tests and the ExitZone change; (7) `test_stalker_smoke.gd`; (8) the `kiro-usage.md` bullet; (9) the door visuals (`hazard_stripe.png` and its `.import`, the `exit_door.gd` constant, the `day1_level.tscn` nodes, and the door test changes). Ensure all
    tests pass, ask the user if questions arise.

## Notes

- This spec has **no optional tasks** (no sub-task is marked `*`). The manual task 14 is a human task.
- **The door sounds are already committed** (commit 24d0a60). No task creates them, their `.import`
  files or their `CREDITS.md` rows. Task 6.1 only checks that `loop=false` is in the imports.
- **Why `audio_manager.gd` gets exactly one edit.** Only two cue slots and two methods are added, with
  an untyped `Variant` emitter parameter. `_positional_playing()` is left alone: it counts the drips
  and the footstep emitter only (at most 5 of the cap of 6), so the cap check can never refuse a door
  sound, and the test in 6.2 proves it.
- **Same-file sequences.** `stalker_logic.gd` (1.1 to 1.3), `test_stalker_logic.gd` (2.1 to 2.3),
  `day1_level.tscn` (4.2 then 4.3), `stalker.gd` (5.1 then 5.2), `test_audio_smoke.gd` (6.2 then 10.2),
  `day1_scene.gd` (9.1 to 9.5, then 11.1), `day1_hud.tscn` then `day1_hud.gd` (7.1 then 7.2), and
  `test_stalker_smoke.gd` (12.1 to 12.7) are all sequential, so no two tasks that write the same file
  share a wave.
- **Why the tests change before the ExitZone trigger is removed.** Tasks 10.1 and 10.2 drive the ending
  through `close_exit_door()`, which already works after 9.4 and 9.5. Task 11.1 then removes the zone
  trigger, so the suite is green after every task.
- **Existing tests that change** (Req 16): `test_exit_without_clue_does_not_end` and
  `test_exit_with_clue_ends_once` in `test_day1_smoke.gd`, and the helper `_trigger_ending` in
  `test_audio_smoke.gd` with its three dependants (`test_scene_ending_fades_buses_over_hud_constant`,
  `test_scene_ending_then_simulated_restart`, `test_scene_restart_mid_fade_is_not_silent`). All are
  updated, none deleted. `test_interact_action_marks_clue`, `test_can_end_truth_table`, the `REAL_SLOTS`
  tests and the Atrium and emitter-count tests are unchanged.
- **Door visuals (task 16, Req 17)** were added after the playtest. They create
  `game/lost_souls/textures/hazard_stripe.png` (plus its `.import`), change `OPEN_LIFT_M` in `exit_door.gd`
  from 3.1 to 2.5 (task 4.1 wrote 3.1, and task 16.2 supersedes it), add nodes to `day1_level.tscn`, and
  update `stalker_smoke_base.gd` and `test_stalker_door_smoke.gd`. `day1_level.tscn` has one writer in
  task 16 (16.2), and 16.1, 16.2 and 16.3 are sequential. The web build check of the lamp is NOT VERIFIED
  and stays a manual task for the user's later web export (task 14).
- Each task references specific requirements for traceability. Checkpoints and the manual task are not in
  the dependency graph below, which lists leaf tasks only.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1"] },
    { "id": 1, "tasks": ["1.2"] },
    { "id": 2, "tasks": ["1.3"] },
    { "id": 3, "tasks": ["2.1"] },
    { "id": 4, "tasks": ["2.2"] },
    { "id": 5, "tasks": ["2.3"] },
    { "id": 6, "tasks": ["4.1", "4.2", "5.1"] },
    { "id": 7, "tasks": ["4.3", "5.2", "5.3", "6.1", "7.1"] },
    { "id": 8, "tasks": ["6.2", "7.2"] },
    { "id": 9, "tasks": ["8.1"] },
    { "id": 10, "tasks": ["9.1"] },
    { "id": 11, "tasks": ["9.2"] },
    { "id": 12, "tasks": ["9.3"] },
    { "id": 13, "tasks": ["9.4"] },
    { "id": 14, "tasks": ["9.5"] },
    { "id": 15, "tasks": ["10.1", "10.2"] },
    { "id": 16, "tasks": ["11.1"] },
    { "id": 17, "tasks": ["12.1"] },
    { "id": 18, "tasks": ["12.2"] },
    { "id": 19, "tasks": ["12.3"] },
    { "id": 20, "tasks": ["12.4"] },
    { "id": 21, "tasks": ["12.5"] },
    { "id": 22, "tasks": ["12.6"] },
    { "id": 23, "tasks": ["12.7"] },
    { "id": 24, "tasks": ["15.1"] },
    { "id": 25, "tasks": ["16.1"] },
    { "id": 26, "tasks": ["16.2"] },
    { "id": 27, "tasks": ["16.3"] }
  ]
}
```
