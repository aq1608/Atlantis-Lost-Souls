# Implementation Plan: sunken-ship-day-1

## Overview

This plan assembles the first real, explorable level of *Atlantis: Lost Souls*: a 5-to-10-minute
Day 1 set inside a sunken cruise ship. It is the **first content spec** — the earlier specs built the
systems (`ps1-renderer-core`, `ps1-post-process`, `first-person-controller`, `flashlight`), and this
spec **consumes them unchanged** to make an actual place to walk through. Nothing under
`game/addons/ps1_resurrect/` is edited, subclassed, or imported for private internals, and no
`lost_souls` symbol is referenced from inside the addon. The `PS1Viewport`, `PS1Settings`, the
`ps1_surface` material, the first-person `Player` (`player.tscn`/`player.gd`), and the `Flashlight`
(`flashlight.gd`) are all consumed **as-is**: `player.gd` and `flashlight.gd` are never modified —
the Day 1 battery length is a **scene-instance export override** baked into `day1_scene.tscn`, and
the ending stops the player from the top-level controller (via `process_mode` and by not forwarding
look), never by editing the player. All new code and scenes live under `game/lost_souls/` and the
tests under `game/tests/`.

The order follows the design and the prior specs' rhythm so a beginner can confirm progress one small
step at a time:

1. First build the **pure logic** with no scene and no physics: `InteractMath.is_targetable` (the
   look-at targeting rule) and `GameStateLogic` (`can_end`, `mark_clue_found`, `default_state`), so
   the targeting and the ending gate can be proven headless.
2. Then stand up the gdUnit4 suites and prove that logic — `can_end` with an exhaustive 4-case truth
   table, `is_targetable` with four behavioural properties (seed 42, 500+ iters) plus the degenerate
   edge cases, and `mark_clue_found` purity — then checkpoint (and confirm the existing suite stays
   green).
3. Then add the thin `GameState` autoload (registered in `project.godot`) and the `interact` Input
   Map action (key E) — both small, both independent of the level geometry.
4. Then build the ship-interior level geometry: the segmented, subdivided, material-carrying meshes
   with collision and route lighting, the clue object, the exit zone, and the inert stalker
   placeholder.
5. Then wire the interact + clue HUD (polling `interact`, calling `InteractMath.is_targetable`,
   revealing the clue, recording it in `GameState`) and the clue-gated "6 days remain" ending (exit
   zone + `GameStateLogic.can_end` + the once-only `_ended` latch that stops input and releases the
   mouse).
6. Then assemble the top-level `day1_scene.tscn` that instances `PS1Viewport`, mounts the `Player`
   (with the `battery_full_seconds = 360` scene override) and the interior under `content_root()`,
   calls `GameState.reset()`, applies `PS1Settings`, owns mouse capture, and forwards mouse-look from
   `_input`.
7. Then eye-check the whole thing in the editor (feel, lighting tension, legibility, and the ending
   are human checks).
8. Finish with the **required** headless smoke test and the **required** docs disclosure, then a
   final checkpoint.

**This spec has no optional tasks** (no sub-task is marked `*`): mirroring the prior specs, the
headless smoke test (Req 9) is the only automated verification of the scene wiring and the ending
gate, and the `docs/kiro-usage.md` disclosure was required in every prior spec — so both are required
alongside the core implementation.

**Implementation language: GDScript** (the design specifies concrete GDScript — `class_name
InteractMath extends RefCounted`, `class_name GameStateLogic extends RefCounted`, `class_name
GameState extends Node`, and a scene-local `day1_scene.gd extends Control` — not pseudocode, so no
language question is needed).

Project code rules that apply to every GDScript task below:
- Static typing on all variables, parameters, and return values.
- Keep every function under 40 lines.
- Use `@onready` for node references; never fetch nodes in `_process`.
- Read input only through the Input Map (never hardcode physical keys / `KEY_*` scancodes); use
  `delta` for all movement and timers.
- Use signals between nodes where practical (`GameState.clue_found_changed` decouples the HUD).
- `class_name` and `extends` go at the top; add `class_name` only when another script references the
  type — `InteractMath`, `GameStateLogic`, and `GameState` get one (tests/scene reference them);
  `day1_scene.gd` is scene-local like `fp_scene`, so it does **not**.
- Prefix private members with an underscore (`_player`, `_clue_open`, `_ended`, `_clue_pos`).
- Reach the player/interior through the viewport's **public** `content_root()` API, never the private
  internal node name `SubViewportA` (Req 3.1, 11.2).
- Mouse-look and any raw input near the camera are handled in `_input` (NOT `_unhandled_input`): the
  `PS1Viewport`'s full-window `Control` nodes consume mouse events before `_unhandled_input` fires.
  Named actions (`interact`) are read by polling `Input.is_action_just_pressed` (Req 11.4).

Repo gotchas carried from the prior specs (apply to every write):
- Write every `.gd` with **real tab** indentation, **UTF-8 without a BOM**. A known project bug:
  writing GDScript through a shell here-string strips tabs — use a tab-safe writer and verify real
  tabs with `gdlint` after writing.
- Write every `.tscn`, `project.godot`, and `.json` **UTF-8 without a BOM**; append to
  `project.godot` BOM-free, preserving the rest of the file byte-for-byte (Unix newlines, spaces not
  tabs), exactly as the `flashlight_toggle`/`move_*` actions were appended.
- Run gdUnit4 headless via `addons/gdUnit4/runtest.cmd --ignoreHeadlessMode -a res://tests` (gdUnit4
  refuses a plain `--headless`) with `GODOT_BIN` set; redirect Godot console output to a log file in
  `cmd` (PowerShell truncates it), and clean up the log and any generated `reports/` directory
  afterward.
- After adding scenes/scripts, run a `--headless --import` pass before loading and let Godot generate
  the `.uid`/`.import` files — do not hand-write them. **Commit the generated `.uid` files** (as was
  done for the flashlight nodes).

## Tasks

- [x] 1. Create the pure InteractMath look-at module (Req 7)
  - [x] 1.1 Implement `InteractMath.is_targetable`
    - Create `game/lost_souls/interact_math.gd` with `class_name InteractMath` and
      `extends RefCounted` (referenced by `day1_scene.gd` and the test suite, so it gets a
      `class_name`). The single function is `static`, statically typed, reads only its declared
      parameters, performs no raycast and no occlusion check, and is under 40 lines (Req 7.1, 7.4,
      7.7).
    - `static func is_targetable(cam_pos: Vector3, cam_forward: Vector3, clue_pos: Vector3,
      max_range: float, max_angle_deg: float) -> bool`: compute `to_clue = clue_pos - cam_pos`; if
      `to_clue.length() > max_range` return `false` (range test first, in metres — Req 7.4); else
      `fwd = cam_forward.normalized()` (normalize internally so the caller need not pre-normalize —
      Req 7.5), `angle_deg = rad_to_deg(fwd.angle_to(to_clue))`, return `angle_deg <= max_angle_deg`.
    - Contract per design: `max_range` is in **metres**, `max_angle_deg` in **degrees**; the angle is
      compared in degrees. Degenerate cases are defined via `Vector3.angle_to` returning `0` for a
      zero argument — `clue_pos == cam_pos` (zero direction) and a zero `cam_forward` both take the
      angle-0 path, so the result reduces to the range test, which passes at distance 0 → `true`
      (Req 7.5). Verify real tabs with `gdlint` after writing.
    - _Requirements: 7.1, 7.4, 7.5, 7.6, 7.7, 7.8_

- [x] 2. Create the pure GameStateLogic progress + ending-gate module (Req 7)
  - [x] 2.1 Implement `GameStateLogic.can_end`, `mark_clue_found`, and `default_state`
    - Create `game/lost_souls/game_state_logic.gd` with `class_name GameStateLogic` and
      `extends RefCounted` (referenced by `GameState` and the test suite). All functions are
      `static`, statically typed, read only their parameters, depend on no scene/Input/autoload/clock
      state, and are each well under 40 lines (Req 7.1, 7.7).
    - `static func can_end(clue_found: bool, in_exit_zone: bool) -> bool`: return
      `clue_found and in_exit_zone` — `true` only for `(true, true)`, `false` for every other
      combination (Req 6.4, 7.2).
    - `static func mark_clue_found(state: Dictionary) -> Dictionary`: `next = state.duplicate(true)`
      (deep copy, so the caller's input dict is never mutated), set `next["clue_found"] = true`,
      return `next` — a pure value-in / value-out transition (Req 5.2, 7.3).
    - `static func default_state() -> Dictionary`: return `{"clue_found": false, "current_day": 1}` —
      the Day-1 defaults used by `GameState.reset()` and by tests as a known starting point (Req 5.4).
    - Mirrors the `player_math.gd` / `flashlight_math.gd` pattern. Verify real tabs with `gdlint`.
    - _Requirements: 5.2, 6.4, 7.1, 7.2, 7.3, 7.7, 7.8_

- [x] 3. Write the pure-logic gdUnit4 suites (Req 8)
  - [x] 3.1 Write `test_interact_math.gd` — four behavioural properties + edge cases
    - Create `game/tests/test_interact_math.gd` extending `GdUnitTestSuite` with
      `const FUZZER_SEED := 42` and `const FUZZER_ITERATIONS := 500`, mirroring `test_player_math.gd`
      (`FloatFuzzer.new(0.0, 1.0)` with `lerpf` into ranges; property methods name their fuzzer params
      exactly `fuzzer`/`fuzzer_iterations`/`fuzzer_seed` and assert those values to keep them
      referenced). Use the Day 1 constants `max_range = 2.0`, `max_angle_deg = 35.0`. Each test asserts
      **behaviour, not the formula**, and is tagged `# Feature: sunken-ship-day-1, Property N: <text>`.
    - Property 3 (ahead + in range → true): fuzz `cam_pos`, a random unit direction, and a distance
      `< 2.0`; place the clue along that direction; set `cam_forward` to that direction; assert `true`.
    - Property 4 (behind → false): place the clue along a direction, set `cam_forward` to a direction
      `> 35°` away (e.g. opposite); assert `false`.
    - Property 5 (beyond range → false): fuzz a distance `> 2.0` and any direction/forward; assert
      `false` regardless of angle.
    - Property 6 (rotation invariance, metamorphic): fuzz a base setup and a random `Basis` rotation
      applied to both `cam_forward` and the relative clue offset about `cam_pos`; assert
      `is_targetable(rotated) == is_targetable(base)`.
    - Property 7 edge cases (example tests): `clue_pos == cam_pos` → `true`; a non-normalized (and a
      zero) `cam_forward` yields the same result as its normalized form.
    - All suites live under `game/tests/` and define no symbol inside the addon (Req 8.6). This suite
      is authored before `is_targetable` drives any scene (Req 8.1).
    - _Requirements: 8.1, 8.3, 8.4, 8.6_

  - [x] 3.2 Write `test_game_state_logic.gd` — truth table, purity, determinism
    - Create `game/tests/test_game_state_logic.gd` extending `GdUnitTestSuite`.
    - `can_end` exhaustive four-case truth table (example test, Property 1): assert
      `(false,false)→false`, `(false,true)→false`, `(true,false)→false`, `(true,true)→true`. Tag
      `# Feature: sunken-ship-day-1, Property 1`.
    - `mark_clue_found` purity (Property 2): build a state via `default_state()`, call the transition,
      assert the result's `clue_found` is `true` and the **input dict is unchanged** after the call.
      Tag `# Feature: sunken-ship-day-1, Property 2`.
    - Determinism (Property 8): call `can_end`, `mark_clue_found`, and `InteractMath.is_targetable`
      twice with identical inputs and assert identical results.
    - Suite under `game/tests/`, no addon symbol (Req 8.6); authored before the logic drives a scene
      (Req 8.1).
    - _Requirements: 8.1, 8.2, 8.5, 8.6_

- [x] 4. Checkpoint — pure-logic suites green headless
  - Run `game/tests/test_interact_math.gd` and `game/tests/test_game_state_logic.gd` headless via
    `addons/gdUnit4/runtest.cmd --ignoreHeadlessMode -a res://tests` (with `GODOT_BIN` set) and ensure
    all properties pass with the fixed seed `42`, and that the existing 55-test suite still passes
    green. Clean up the log and any generated `reports/` directory. Ask the user if questions arise.

- [x] 5. Add the GameState autoload (Req 5)
  - [x] 5.1 Create `game_state.gd` — thin singleton delegating to GameStateLogic
    - Create `game/lost_souls/game_state.gd` with `extends Node` and no `class_name` (it would clash with the autoload name). Fields:
      `var clue_found: bool = false`, `var current_day: int = 1`; signal
      `clue_found_changed(found: bool)` (lets the HUD/level react without polling). Each method under
      40 lines, typed; no `get_node`.
    - `func _ready()` calls `reset()` so the autoload starts at Day-1 defaults even before a level
      calls it.
    - `func reset()` reads `GameStateLogic.default_state()`, assigns `clue_found`/`current_day` from
      it, and emits `clue_found_changed` — restoring Day-1 defaults (Req 5.4).
    - `func mark_clue_found()` calls `GameStateLogic.mark_clue_found(_state())`, stores the returned
      `clue_found`, and emits the signal — delegating rather than flipping the boolean inline (Req
      5.2, 5.3). Add a private `func _state() -> Dictionary` returning
      `{"clue_found": clue_found, "current_day": current_day}`.
    - Defines no symbol inside the addon (Req 5.7). Verify real tabs with `gdlint`; run a
      `--headless --import` pass so Godot generates the `.uid` (commit it).
    - _Requirements: 5.1, 5.2, 5.3, 5.4, 5.7_

  - [x] 5.2 Register `GameState` as the only autoload in `project.godot`
    - Append an `[autoload]` section to `game/project.godot` registering `GameState="*res://lost_souls/game_state.gd"`
      (the `*` marks it enabled) via a BOM-free append that preserves the rest of the file
      byte-for-byte (Unix newlines, spaces not tabs). `project.godot` currently has **no** `[autoload]`
      section, so this creates it.
    - After the write, VERIFY `GameState` is the **only** autoload added (no `AudioManager` or any
      other — Req 5.6), and that the existing `[input]` actions
      (`move_*`/`sprint`/`ps1_toggle_*`/`flashlight_toggle`), `[rendering]`, and all twelve
      `[shader_globals]` entries are still present and unchanged (a `project.godot` rewrite can
      silently drop sections).
    - _Requirements: 5.1, 5.6_

- [x] 6. Add the `interact` Input Map action (Req 4.1)
  - [x] 6.1 Append `interact` (physical key E) to `project.godot`
    - Add the `interact` action to `[input]` in `game/project.godot` using the same safe BOM-free
      append the `flashlight_toggle` action used — insert the block into the existing `[input]`
      section and preserve the rest of the file byte-for-byte. Bind it to physical key **E**:
      `physical_keycode 69`, `"device": 16`, `"deadzone": 0.5`, matching the exact `InputEventKey`
      object format of the existing actions.
    - After the write, VERIFY `interact` survives the save **and** that the existing five
      `move_*`/`sprint` actions, the six `ps1_toggle_*` actions, the `flashlight_toggle` action, and
      all twelve `[shader_globals]` entries are still present and unchanged. Input is read only
      through this action — never a hardcoded key.
    - _Requirements: 4.1_

- [x] 7. Build the ship-interior level (Req 1, 2, 10)
  - [x] 7.1 Block out the segmented geometry and collision
    - Create `game/lost_souls/level/ship_interior.tscn` with a `Node3D` root holding the six main-route
      segments from the design in order — `Seg_Corridor_A` (spawn, ~15 m), `Room_Atrium` (~12×10 m),
      `Seg_Corridor_B` (~20 m), `Room_Crew` (~10×8 m), `Seg_Corridor_C` (~25 m), `ExitZone` chamber
      (~8 m) — plus a `SpawnPoint` (`Marker3D`) in `Seg_Corridor_A` oriented to face along the route,
      forming a single unambiguous ~90 m main route (within 60-120 m, Req 1.2, 1.7). Corridors ~2.4 m
      wide × ~3 m tall. Give each floor/wall/ceiling a `StaticBody3D`/`CollisionShape3D` (`BoxShape3D`)
      matching its visible surface so the Player collides and cannot pass through walls or fall through
      the floor (Req 1.6); plain CSG, if used at all, is only block-out / rough collision shell, never
      a visible warp surface (Req 1.5). Add 2-3 optional dead-end side rooms (`SideRoom_Cabin`,
      `SideRoom_Galley`, `SideRoom_Hold`) off the route so none is required to reach the exit (Req
      1.8). All geometry is authored in-engine — no imported `.glb` (Req 1.1). Run `--headless
      --import`; let Godot generate the `.import`/`.uid` (commit the `.uid`).
    - _Requirements: 1.1, 1.2, 1.5, 1.6, 1.7, 1.8, 1.9_

  - [x] 7.2 Build the subdivided surfaces carrying the ps1_surface material
    - Build every visible floor, wall, and ceiling as a **Subdivided_Surface** — a `MeshInstance3D`
      with a `BoxMesh`/`PlaneMesh` whose `subdivide_width`/`subdivide_depth`/`subdivide_height` are
      set so each face is many quads (more than one quad per face), as `gray_box_room.tscn` did — so
      per-vertex Gouraud lighting, vertex jitter, and affine UV warp read across the whole surface,
      not just its corners (Req 1.4). Give each surface a `ShaderMaterial` on
      `res://addons/ps1_resurrect/shaders/ps1_surface.gdshader` (set `albedo_color`, `uv_scale`,
      `use_vertex_color`, etc. in the scene — write no new shader) so the per-surface PS1 quirks appear
      (Req 1.3). The segmented per-section meshes keep each mesh within the Compatibility/WebGL
      ≤8-lights-per-mesh budget (design Constraint 3).
    - _Requirements: 1.3, 1.4_

  - [x] 7.3 Add Route_Lighting — dim ambient plus per-segment lights
    - Add a `WorldEnvironment` with a dim ambient (~0.3 energy) as the Route_Lighting base, plus 1-2
      `OmniLight3D`s placed in each route segment, so the main route from `SpawnPoint` to `ExitZone` is
      visibly traversable while the Flashlight is off or its battery is dead (Req 2.1, 2.4), yet stays
      dim enough that the flashlight beam reads against it (Req 2.2, verified by eye-check). Keep each
      segment lit by only its nearby omnis so no mesh sees more than ~8 lights (design Constraint 3);
      the global ambient does not count against the per-mesh budget.
    - _Requirements: 2.1, 2.2, 2.4_

  - [x] 7.4 Add the clue object, exit zone, and inert stalker placeholder
    - Add a single `ClueObject` (a pinned crew distress note, `StaticBody3D`/`Node3D` marker) on the
      main-route wall of `Room_Crew`, within 2.0 m of the path so it is reachable by the `is_targetable`
      range (Req 1.7, 4.4). Add an `ExitZone` (`Area3D` + `CollisionShape3D`) at the far wall of the
      exit chamber whose entry is the ending trigger condition (Req 6.1). Add a `StalkerPlaceholder`
      (`Marker3D`) in a dark alcove of `Seg_Corridor_B`, clearly labelled and **inert** — no enemy
      movement, perception, chase, or light-reaction behaviour, and no AI code anywhere (Req 10.1,
      10.2). Run `--headless --import`; commit the generated `.uid`.
    - _Requirements: 4.4, 6.1, 10.1, 10.2_

- [x] 8. Build the HUD and wire interact, clue, and the ending (Req 4, 6)
  - [x] 8.1 Create the HUD CanvasLayer scene above the viewport
    - Create a HUD `CanvasLayer` (e.g. `game/lost_souls/ui/day1_hud.tscn`) drawn **above** the
      `PS1Viewport` at native window resolution (so text stays crisp rather than downscaled to 320×240
      — design "HUD layer vs in-pipeline text"). It holds: `InteractPrompt` (`Label`, hidden by
      default), `ClueDisplay` (`Panel` + `Label`, hidden), `ExitNudge` (`Label`, hidden), and
      `EndingScreen` (`ColorRect` + `Label` + a restart hint, hidden). The `ClueDisplay` label carries
      the final crew distress Clue_Text from the design (ship sank fast and in stages, water entered
      where it should not have, a crew warning it was no accident) — Req 4.6, 4.9, 6.9. Run
      `--headless --import`; commit the generated `.uid`.
    - _Requirements: 4.6, 4.9, 6.9_

  - [x] 8.2 Implement interact targeting + clue reveal in `day1_scene.gd`
    - In `game/lost_souls/level/day1_scene.gd` (created here; scene-local `extends Control`, no
      `class_name`), each frame while not `_ended`: recompute Targetable by calling
      `InteractMath.is_targetable(cam_global_pos, -cam_global_basis.z, _clue_pos, 2.0, 35.0)` using the
      Player camera's global position and forward and the cached clue world position `_clue_pos`
      (Req 4.4, 7.6); show `InteractPrompt` while Targetable and the clue is unread, hide it otherwise
      and once the clue has been read (Req 4.2, 4.3, 4.8). Poll
      `Input.is_action_just_pressed("interact")` (Req 4.1, 11.4): Targetable + press + closed → reveal
      `ClueDisplay` and call `GameState.mark_clue_found()` (Req 4.5); open + press → close
      `ClueDisplay` (Req 4.7); closed + Targetable again + press → reopen (design Constraint 4a). The
      clue is **non-blocking** — the player keeps moving/looking while it is shown (Constraint 4b) —
      and the interaction only reveals text, adding no inventory item and removing no object (Req 4.10).
    - _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 4.7, 4.8, 4.10, 11.4_

  - [x] 8.3 Implement the clue-gated ending and the exit nudge in `day1_scene.gd`
    - In `day1_scene.gd`, connect `ExitZone.body_entered` to `_on_exit_body_entered`; when the
      entering body is the Player, call `_try_end(GameState.clue_found)`. `_try_end(clue_found)` calls
      `GameStateLogic.can_end(clue_found, true)`: if `true` and not `_ended`, run the ending; else show
      `ExitNudge` (Req 6.1-6.4). `_run_ending()` is **idempotent** on the `_ended` latch (returns early
      if already `true`), sets `_ended = true`, shows `EndingScreen` with the "6 days remain" hook,
      sets `_player.process_mode = Node.PROCESS_MODE_DISABLED` (stops movement/look/flashlight without
      editing their scripts), and releases the cursor via `Input.mouse_mode = Input.MOUSE_MODE_VISIBLE`
      — so the ending fires exactly once and input stays stopped until reload (Req 6.5, 6.6, 6.7). A
      restart affordance, if offered, calls `get_tree().reload_current_scene()` as the only input the
      end screen accepts (Req 6.8). `player.gd`/`flashlight.gd` are not edited.
    - _Requirements: 6.1, 6.2, 6.3, 6.4, 6.5, 6.6, 6.7, 6.8_

- [x] 9. Assemble the top-level Day-1 scene (Req 3, 5.5, 11)
  - [x] 9.1 Create `day1_scene.tscn` instancing PS1Viewport, Player, interior, and HUD
    - Create `game/lost_souls/level/day1_scene.tscn` with a root `Control` (script `day1_scene.gd`)
      that instances `res://addons/ps1_resurrect/nodes/ps1_viewport.tscn` as a child named
      `PS1Viewport`, and the `day1_hud.tscn` HUD `CanvasLayer` as a sibling child drawn above it.
      Instance `player.tscn` with **editable children** and set the `Flashlight` node's exported
      `battery_full_seconds = 360.0` as a **scene-instance export override present at load** (design
      Constraint 1) — so `flashlight.gd._ready` copies it; never assigned at runtime (Req 2.3). Run
      `--headless --import`; commit the generated `.uid`.
    - _Requirements: 2.3, 3.1, 11.1_

  - [x] 9.2 Mount content under `content_root()`, reset state, apply settings, own capture
    - In `day1_scene.gd._ready()`: call `GameState.reset()` (Req 5.5); if `settings == null` set
      `settings = PS1Settings.new()` (so the scene never errors on a missing resource); mount the
      `ship_interior.tscn` and the `player.tscn` instance under `_viewport.content_root()` (the public
      API — never `$PS1Viewport/SubViewportA`, Req 3.1, 11.2); place the Player at the `SpawnPoint`
      transform, oriented along the route (Req 3.2); cache `_clue_pos` from the `ClueObject` world
      position and keep the `_player` ref; connect the `ExitZone` signal (Task 8.3); call
      `settings.apply_to(_viewport)` (reusing the 1-6 quirk toggles in `_input` if `fp_scene` did); then
      capture the mouse. The Player's `footstep` signal is left unconnected for the later audio spec
      (Req 3.5). Consume `PS1Viewport`/`PS1Settings`/`Player`/`Flashlight` unchanged (Req 3.3, 11.2).
    - _Requirements: 3.1, 3.2, 3.3, 3.5, 5.5, 11.2_

  - [x] 9.3 Forward mouse-look and handle capture from the top-level `_input`
    - In `day1_scene.gd`, implement `_input(event)` (NOT `_unhandled_input` — the PS1Viewport's
      full-window Controls consume mouse events first): while captured and not `_ended`, forward
      `InputEventMouseMotion` to `_player.apply_look(event.relative)` (Req 11.4); handle
      click-to-capture and `ui_cancel` (Esc) release exactly like `fp_scene`, but **block
      click-to-capture while `_ended`** so clicking the end screen cannot re-capture the mouse (Req
      6.6, 6.7). This is the single input-disable path (design Constraint 2). Day 1 runs within the
      single-threaded web export without server-threading headers (Req 11.5).
    - _Requirements: 11.4, 11.5_

- [x] 10. Checkpoint — EYE-CHECK the Day-1 scene (manual, user) (Req 1-6, 10)
  - Run `day1_scene.tscn` in the editor (Compatibility renderer) and confirm by hand (headless cannot
    judge feel, lighting, or legibility): walk the ~90 m route from spawn to exit through the
    `PS1Viewport`; the flashlight works and lasts ~360 s; the route is traversable with the flashlight
    **OFF** (placed Route_Lighting) yet the beam still reads against the dim ambient (the
    dim-but-traversable tension, Req 2.1, 2.2, 2.4); subdivided surfaces show jitter/warp/Gouraud
    across faces, not just corners (Req 1.4), with no light pop/dropout along the route (≤8-light
    check, Constraint 3); the clue prompt appears when looking at the note within ~2 m / 35°, E reveals
    legible Clue_Text, E reopens it, and the player can still move while it is open; reaching the exit
    **without** the clue shows the Exit_Nudge (Req 6.3); after finding the clue, entering the exit zone
    fades to "6 days remain" **exactly once**, input stops and the mouse releases (Req 6.1, 6.5, 6.6,
    6.7); the inert stalker placeholder is present and does nothing (Req 10). Note the 5-10 minute
    length is a playtest goal, not a hard gate. Ask the user if questions arise.
  - _Requirements: 1, 2, 3, 4, 5, 6, 10_

- [x] 11. Headless smoke test of the level and ending-gate wiring (Req 9)
  - [x] 11.1 Write `test_day1_smoke.gd` — load zero errors, ending gate both ways
    - Create `game/tests/test_day1_smoke.gd` extending `GdUnitTestSuite`, mirroring
      `test_fp_scene.gd`. Call `GameState.reset()` in setup **before each case** so autoload state
      carried over between headless cases does not leak (Req 9.2). Load `day1_scene.tscn`,
      `ship_interior.tscn`, and the `GameState` autoload script headless and assert non-null roots and
      expected types with zero script/load errors (Req 9.1). With `GameState.clue_found = false`,
      simulate the Player entering `ExitZone` (emit `body_entered` with the player body / move the
      body) and assert `_ended` stays `false` and Day 1 remains in progress (nudge path — Req 9.4).
      Then set `GameState.clue_found = true`, simulate entry again, and assert the scene reaches the
      ending-triggered state (`_ended == true`, `EndingScreen` visible) and that a second entry does
      **not** re-fire it (idempotent — Req 9.3). Drive via the real API/Input where practical. Suite
      under `game/tests/`, no addon symbol (Req 9.5). This smoke test is REQUIRED — it is the only
      automated verification of the scene wiring and ending gate. Clean up the log and any `reports/`
      dir afterward.
    - _Requirements: 9.1, 9.2, 9.3, 9.4, 9.5_

- [x] 12. Document this spec's additions (Req traceability)
  - [x] 12.1 Disclose the additions in `docs/kiro-usage.md`
    - Append a short `docs/kiro-usage.md` bullet in the established style disclosing this spec's
      additions: the Day 1 ship-interior level (`ship_interior.tscn`), the top-level `day1_scene`
      (`day1_scene.tscn`/`day1_scene.gd`) and HUD, the thin `GameState` autoload, the interact/clue
      handling and the clue-gated "6 days remain" ending, and the pure `GameStateLogic`/`InteractMath`
      modules with their gdUnit4 suites (seed 42, 500+ iterations). Note it consumes the
      `ps1_resurrect` addon, the `Player`, and the `Flashlight` unchanged (no addon edits, no game
      symbols in the addon, `player.gd`/`flashlight.gd` untouched; the `360 s` battery is a scene
      override). Do **not** touch `docs/progress.md` (session close is handled separately) or the addon
      README. This disclosure is REQUIRED — every prior spec required it.
    - _Requirements: documents the sunken-ship-day-1 spec; supports Req 1-11 traceability_

- [x] 13. Final checkpoint — pure-logic + smoke suites green and Day 1 playable through the PS1 pipeline
  - Ensure the pure-logic property/example suites (`test_interact_math.gd` Properties 3-8,
    `test_game_state_logic.gd` Properties 1, 2, 8) and the headless smoke test (`test_day1_smoke.gd`)
    all pass headless at seed 42, the existing suites stay green, and the eye-check in Task 10 is
    confirmed: the player walks the sunken-ship interior with the existing controller and flashlight
    through the `PS1Viewport`, finds the one clue, and the clue-gated "6 days remain" ending fires
    exactly once on reaching the exit with the clue found, stopping input and releasing the mouse. Ask
    the user if questions arise.

- [x] 14. Change request: the clue note reads as a real piece of paper (Req 12)
  - Work on branch `feature/clue-note`, in small commits (one per sub-task, Req 12.51). The addon is
    never edited (Req 12.7). All new code lives under `game/lost_souls/`, tests under `game/tests/`.
    GDScript rules from the Notes apply (static typing, functions under 40 lines, real tabs, UTF-8
    without BOM, `class_name` on `NotePaper`, `ClueLayout`, `ClueNote`). Property tests use
    `FUZZER_SEED := 42` and `FUZZER_ITERATIONS := 500` and a tag
    `# Feature: sunken-ship-day-1, Property N: <text>`, continuing the numbering at Property 9.
  - Suites that must stay green at every sub-task and at the end: `test_day1_smoke.gd`,
    `test_stalker_smoke.gd`, `test_stalker_door_smoke.gd`, `test_controls_card_scene.gd`,
    `test_day_line.gd`, `test_ship_dressing_collision_smoke.gd`, `test_interact_math.gd`,
    `test_game_state_logic.gd`, and every other suite already in `game/tests/` (716 tests at the start).

  - [x] 14.1 Baseline: fetch, check the branch, run the whole suite
    - Run `git fetch`, confirm the current branch is `feature/clue-note` (never `main`), and pull. Run
      the whole gdUnit4 suite headless (`addons/gdUnit4/runtest.cmd --ignoreHeadlessMode -a
      res://tests` with `GODOT_BIN` set) and record the total (716 expected, 0 failures). If the count
      or the failure state differs, stop and ask the user. Clean up the log and any `reports/` dir.
    - _Requirements: 12.49, 12.51_

  - [x] 14.2 Download the font, add the credit, import twice
    - Download ONLY `Caveat[wght].ttf` and `OFL.txt` from `ofl/caveat` of `google/fonts`, using raw
      URLs at one pinned `google/fonts` commit (resolve the commit hash first and record it), into
      `game/lost_souls/fonts/`. Download nothing else (Req 12.37). Use `-LiteralPath` for the
      bracketed name. Check `Caveat[wght].ttf` is at most 409,600 bytes (400 KiB); if larger, stop and ask.
    - Create `game/lost_souls/fonts/CREDITS.md`: Caveat by Pablo Impallari, SIL OFL 1.1, source
      `https://github.com/google/fonts/tree/main/ofl/caveat`, and the pinned commit hash.
    - Add one row to the root `README.md` section "Credits and third-party disclosure": Caveat by
      Pablo Impallari, SIL OFL 1.1, path `game/lost_souls/fonts/CREDITS.md`.
    - Set the import options from the design (grayscale antialiasing, no mipmaps, no MSDF,
      `hinting = None`, `allow_system_fallback = true`, `compress = true`), then run
      `--headless --import` twice so the `.import` sidecar is stable. Commit the generated `.import`
      and `.uid` files.
    - _Requirements: 12.36, 12.37, 12.38, 12.39_

  - [x] 14.3 Write `test_clue_font_files.gd`
    - Create `game/tests/test_clue_font_files.gd`: both font files exist, `Caveat[wght].ttf` is at
      most 409,600 bytes (400 KiB), `OFL.txt` is not empty, `CREDITS.md` names Caveat, Pablo Impallari, SIL OFL
      1.1, the source URL and a 40-character hex commit hash, the README has the one credits row, and
      `fonts/` holds no file besides the font, `OFL.txt`, `CREDITS.md` and generated sidecars.
    - _Requirements: 12.36, 12.37, 12.38, 12.39_

  - [x] 14.4 Implement the pure `NotePaper` module
    - Create `game/lost_souls/ui/note_paper.gd` with `class_name NotePaper`, `extends RefCounted` and
      the constants and static functions of the design (`build`, `build_base`, `is_torn`,
      `tear_corner`, `tear_size`, `stain_strength`, `scribble_rows`, `scribble_dashes`, `base_colour`,
      `ink_over`, `in_paper_range`). The parameter is named `paper_seed`. Use the integer hash for
      per-pixel noise and one local `RandomNumberGenerator` seeded with `paper_seed` for the dashes: no
      scene, autoload, file, network, global RNG or clock access (Req 12.40). Output is RGBA8, no
      mipmaps, alpha only 0 or 255. Layers in order: base, water stain, 6 to 8 scribble rows, torn
      corner. Corner pixel is always torn.
    - _Requirements: 12.13, 12.40, 12.41, 12.42, 12.43_

  - [x] 14.5 Write `test_note_paper.gd`, Properties 9 to 14
    - Create `game/tests/test_note_paper.gd` with generators from the design (width and height
      `rangei(16, 128)`, `paper_seed` `rangei(0, 2147483647)`, 64 to 128 by 80 to 128 for Property 13),
      500 iterations, fixed seed 42. One test per property:
    - **Property 9: Image size and format** (exact size, `FORMAT_RGBA8`, no mipmaps).
    - **Property 10: Same seed and size give identical bytes** (and a different seed changes a 64 x 80
      image).
    - **Property 11: Opaque pixels are fully opaque and inside the paper colour range** (8-bit
      compare with `PAPER_MIN` and `PAPER_MAX`).
    - **Property 12: Alpha-0 pixels are exactly the torn corner** (alpha 0 if and only if `is_torn`).
    - **Property 13: The torn corner is never empty** (also the corner pixel is torn for every size).
    - **Property 14: Scribble rows are 6 to 8 and darker than the paper under them** (compare `build`
      with `build_base` per pixel).
    - Add 64 x 80 examples for seed 1983: pixel `(0, 79)` torn, centre pixel opaque, 7 scribble rows,
      torn share between 1% and 4%.
    - **Validates: Requirements 12.13, 12.40, 12.41, 12.42, 12.44, 12.45, 12.46, 12.47, 12.48**
    - _Requirements: 12.13, 12.41, 12.42, 12.44, 12.45, 12.46, 12.47, 12.48_

  - [x] 14.6 Implement the pure `ClueLayout` module
    - Create `game/lost_souls/ui/clue_layout.gd` with `class_name ClueLayout`, `extends RefCounted`,
      the constants of the design and static `page_rect`, `font_size`, `line_separation`,
      `letter_margins` and `escape_bbcode` (replace each `[` with `[lb]`). `font_size` is
      `max(12, round(22 * window_h / 648))`. No scene or autoload access.
    - _Requirements: 12.19, 12.21, 12.23, 12.1_

  - [x] 14.7 Write `test_clue_layout.gd`, Properties 15 to 17
    - Create `game/tests/test_clue_layout.gd`, 500 iterations, fixed seed 42.
    - **Property 15: Page geometry scales with window height** (width and height within 1%, centred
      within 1 px, inside the window; window height `rangei(360, 2160)`, aspect `FloatFuzzer(1.0, 3.0)`).
    - **Property 16: Font size is proportional to window height and never below 22 at 648** (window
      height `rangei(648, 4320)`, within 0.5 px, never decreasing).
    - **Property 17: Escaped text renders as itself** (a `RichTextLabel` with `bbcode_enabled` and the
      escaped text has `get_parsed_text()` equal to the original; free the label after each case).
    - Add examples at 1152 x 648 (page 298.1 x 505.4, font 22) and 1920 x 1080 (page 496.8 x 842.4,
      font 37).
    - **Validates: Requirements 12.19, 12.23, 12.24**
    - _Requirements: 12.19, 12.21, 12.23, 12.24_

  - [x] 14.8 Font-fit gate on the real Caveat, and tuning
    - Create `game/tests/test_clue_page.gd` with the fit gate first. The HUD does not exist yet, so the
      gate builds a real `RichTextLabel` itself: `bbcode_enabled`, the real Caveat `FontFile` as normal
      font and the bold `FontVariation` (`wght` 700), `ClueLayout.font_size`, `line_separation`,
      `letter_margins`, and a test-local copy of the letter text from Req 12.26. For each window size
      1152 x 648, 1280 x 720, 1920 x 1080 and 2560 x 1440, size the label to the page area from
      `ClueLayout.page_rect` and assert `get_content_height() <= size.y`. Task 14.12 swaps the local
      copy for `Day1Hud.CLUE_BBCODE`.
    - If the gate fails, tune with the design's levers in this order and re-run after each: (1)
      `PAD_RATIO` 0.06 to 0.05, (2) `LINE_SEP_RATIO` 0.14 to 0.18, then update the `ClueLayout`
      constants and the `test_clue_layout.gd` examples to match. The 22 px floor is never lowered.
      The third lever (shorter blank lines through `[font_size]`) changes the literal blank lines of
      Requirement 12.26: STOP and ask the user before using it, and likewise before any other change
      that touches Requirement 12.26. Record the final constants and the measured heights.
    - _Requirements: 12.22, 12.23, 12.26_

  - [x] 14.9 Build the 3D note, and update the collision smoke row in the same commit
    - Create `game/lost_souls/level/clue_note.gd` (`class_name ClueNote`, `extends
      MeshInstance3D`, `@onready _back`, `make_texture`, `_apply_texture`) and attach it to
      `ClueObject`.
    - In `game/lost_souls/level/day1_level.tscn`: delete `BoxMesh_clue`. Give `ClueObject` a
      `PlaneMesh` (`FACE_Z`, 0.3 x 0.4, subdivisions 2 x 3, `center_offset (0, 0, -0.022)`), keep its
      origin (52.0, 1.3, -3.96) and group `clue`, and tilt it -6.0 degrees about Z (transform
      `0.994522, 0.104528, 0, -0.104528, 0.994522, 0, 0, 0, 1, 52, 1.3, -3.96`). Add child
      `SheetBack` (position (0.03, -0.02, -0.028), +4 degrees relative, same size) and child `Pin`
      (6-sided `CylinderMesh`, radius 0.008, height 0.012, axis along Z, position (0, 0.17, -0.016),
      `albedo_color` (0.12, 0.12, 0.14)). Sheets use the `ps1_surface` shader with `alpha_cutout =
      true`, `albedo_color` white and no texture in the file; the pin uses `alpha_cutout = false`.
    - Measure the triangle count of `ClueObject` and all child meshes from the mesh arrays (expected
      72, which must be at most 84) and write both numbers (84 before, measured after) in the commit
      message for the progress notes. If the measurement is not 72, report it.
    - In `game/tests/test_ship_dressing_collision_smoke.gd`, replace the `GAMEPLAY_ROWS` row
      `"ClueObject|52,1.3,-3.96|ms=0.4,0.5,0.04;g=clue"` with
      `"ClueObject|0.994522,0.104528,0,-0.104528,0.994522,0,0,0,1,52,1.3,-3.96|g=clue"`, one row for
      one row, and touch no other row. Run `--headless --import`, then this suite and
      `test_day1_smoke.gd`, and confirm both are green.
    - _Requirements: 12.3, 12.8, 12.9, 12.10, 12.11, 12.12, 12.13, 12.14, 12.15, 12.16, 12.17, 12.18_

  - [x] 14.10 Write `test_clue_note_scene.gd`
    - Create `game/tests/test_clue_note_scene.gd` on the loaded level: the level file text has no
      `BoxMesh_clue`; `ClueObject` at (52, 1.3, -3.96) in group `clue`; `PlaneMesh` 0.3 x 0.4 within
      0.02; shader path ends in `ps1_surface.gdshader`, `alpha_cutout` true, texture a 64 x 80
      `ImageTexture` whose image has no mipmaps; `rotation_degrees.z` is -6.0 within 0.01 and its
      absolute value is in 5 to 8; the back-face z minus the wall front z (-4.0, read from
      `Wall_z00Mesh`) is between 0 and 0.02 and the front normal points to +Z; the pin is a child at
      the top centre with every dimension at most 0.03 and every colour channel at most 0.2;
      `SheetBack` is 0.01 to 0.05 m away in plane with the same size, shader and texture rules; summed
      triangles of `ClueObject` and descendants is at most 84 (and equals 72).
    - _Requirements: 12.3, 12.8, 12.9, 12.10, 12.11, 12.12, 12.13, 12.14, 12.15, 12.16, 12.17_

  - [x] 14.11 Build the HUD page, dim and letter (static)
    - In `game/lost_souls/ui/day1_hud.tscn` and `day1_hud.gd`: change `ClueDisplay` from `Panel` to a
      full-rect `Control` (`mouse_filter` IGNORE, hidden) with children, in this order, `ClueDim`
      (`ColorRect`, `Color(0, 0, 0, 0.45)`, full rect, IGNORE) and `CluePage` (`TextureRect`, nearest
      filter, `EXPAND_IGNORE_SIZE`, `STRETCH_SCALE`, rotation -1.5 degrees, IGNORE, texture
      `NotePaper.build(48, 80, NotePaper.CLUE_SEED)` made in `_ready`) holding `ClueLetter`
      (`RichTextLabel`, `bbcode_enabled`, `INK_COLOUR` `Color(0.16, 0.11, 0.08)` as default colour,
      Caveat as normal font, `FontVariation` at `wght` 700 as bold font, linear filter). Remove the old
      `ClueLabel`. No Label, Button or hint node inside `ClueDisplay`.
    - Add `CLUE_BBCODE` exactly as in the design (alpha `66` colour tags on "in stages," and "under
      us" only, `[b]` on "This was no accident.", `[right]` on the signature). Keep `CLUE_TEXT`
      unchanged. Add `layout_for(window: Vector2)` (page size and position, `pivot_offset`, margins,
      font sizes, line separation), connect `get_viewport().size_changed` to it, and call it from
      `show_clue`. Keep `show_clue(text: String = CLUE_TEXT)`, `hide_clue()` and `is_clue_open()`
      with their signatures; `show_clue` uses `CLUE_BBCODE` when `text == CLUE_TEXT`, else
      `ClueLayout.escape_bbcode(text)`. In `show_ending` and `show_catch` call a new `_close_clue_now()`
      (flag false, hide display, dim and page) instead of setting visibility directly. Put all new
      clue code ABOVE `func show_day_line` (`test_day_line_code_uses_no_tween` fails if `Tween`
      appears below it). `day1_scene.gd` is not edited.
    - Run `test_day1_smoke.gd`, `test_stalker_smoke.gd`, `test_stalker_door_smoke.gd`,
      `test_controls_card_scene.gd` and `test_day_line.gd`; all must be green.
    - _Requirements: 12.1, 12.2, 12.5, 12.6, 12.19, 12.20, 12.21, 12.22, 12.24, 12.25, 12.26, 12.28, 12.29, 12.30, 12.31_

  - [x] 14.12 Add HUD page tests to `test_clue_page.gd`
    - Replace the fit gate's local letter copy with `Day1Hud.CLUE_BBCODE` and keep the four sizes. Add:
      node tree (dim, page, letter; no Label or Button inside `ClueDisplay`; the dim's child index is
      below the page's); dim colour `Color(0, 0, 0, 0.45)`, IGNORE, covers the window, hidden when
      closed and visible when open; page size and centre at 1152 x 648 and 1920 x 1080 within 1%;
      rotation -1.5 within 0.1 degrees; page `texture_filter` nearest; letter `bbcode_enabled`,
      default colour equals `INK_COLOUR`, font path ends in `Caveat[wght].ttf`; `CLUE_TEXT` unchanged;
      default `show_clue()` shows the letter and `show_clue("x [b]y")` shows the literal text.
    - **Word comparison (Req 12.27):** strip every BBCode tag from `CLUE_BBCODE`, lowercase, remove
      non-alphanumerics, split into words, and require both texts to have 53 words with `l[0..3] ==
      t[-4..-1]`, `l[4..-2] == t[0..-6]` and `l[-1] == t[-5]`.
    - **Line order (Req 12.26):** the eleven lines in order, bold and right tags where specified.
    - **Fade rules (Req 12.28, 12.29):** only "in stages," and "under us" sit inside colour tags; the
      tag colour equals `Color(INK_COLOUR, 0.40).to_html(true)` (`291c1466`), alpha between 35% and
      45%; "water", "bulkheads" and "no accident" are outside any colour tag.
    - **Validates: Requirements 12.20 to 12.31 (examples; no property, see design)**
    - _Requirements: 12.1, 12.2, 12.6, 12.19, 12.20, 12.21, 12.22, 12.24, 12.25, 12.26, 12.27, 12.28, 12.29, 12.30, 12.31_

  - [x] 14.13 Implement the open and close tweens
    - In `day1_hud.gd`, above `func show_day_line`: add `CLUE_SLIDE_PX = 24.0`, `CLUE_FADE_IN_S = 0.25`,
      `CLUE_FADE_OUT_S = 0.15`, the `_clue_open` flag, `_clue_tween`, `_page_rest`, `clue_tween()`
      accessor, `_kill_clue_tween`, `_finish_clue_hide` and `_close_clue_now`. `show_clue` sets the
      flag true first, kills the old tween, places the page 24 px low at alpha 0, then runs a parallel
      linear tween (page alpha, page y, dim alpha) over 0.25 s with `create_tween()`. `hide_clue`
      returns at once if not open, sets the flag false first, then fades page and dim to 0 over 0.15 s
      and hides `ClueDisplay` at the end only if still closed. Engine delta only: no `create_timer`,
      no `Time` call. `day1_scene.gd` is not edited, so `GameState.mark_clue_found()` and the chase
      start keep their order and timing.
    - Run `test_day_line.gd` and confirm it is green.
    - _Requirements: 12.5, 12.32, 12.33, 12.34, 12.35_

  - [x] 14.14 Add tween timing tests with `custom_step`
    - In `test_clue_page.gd`: wait one frame after spawning, call `show_clue()`, `pause()` the tween,
      `custom_step(0.125)`; assert page alpha 0.5, y offset 12 of 24 px, and `is_clue_open()` already
      true. At a total of 0.23 s alpha is below 1; at 0.27 s alpha is 1 at the rest position. For
      `hide_clue()`: flag false at once, alpha 0.5 at 0.075 s, alpha 0 and `ClueDisplay` and `ClueDim`
      hidden at 0.16 s. Rapid `show, hide, show` leaves one valid tween and a true flag;
      `show_ending` after `show_clue` leaves the display hidden. No test sleeps.
    - _Requirements: 12.32, 12.33, 12.34, 12.35_

  - [x] 14.15 Run the whole suite
    - Run the whole gdUnit4 suite headless. It must report 0 failures, with every suite listed at the
      top of this task green. Record the new total (716 before). Clean up the log and any `reports/`
      dir. Fix, never skip, a failing test; if a fix would change Requirement 12.26, stop and ask.
    - _Requirements: 12.49_

  - [x] 14.16 Windowed render check (screenshots kept outside the repo)
    - Run the game windowed (not headless), save screenshots to a folder outside the repository, and
      look at them: the 3D note in the Crew Room (stain, scribble rows, torn corner, pin, back
      sheet, no gap, no z-fighting) and the open HUD page at 1152 x 648 and 1920 x 1080 (centred,
      Caveat handwriting, whole letter inside the page, faded phrases, bold line, right-aligned
      signature, no clipping). Report what was seen. Do not add the screenshots to the repo. If
      flicker shows, use the design's risk fallbacks (gap 0.02, back sheet z -0.030) and re-run the
      tests. If the letter clips, go back to task 14.8.
    - _Requirements: 12.10, 12.11, 12.19, 12.23, 12.43_

  - [x] 14.17 Local web export with the pack scan and budgets
    - Run `tools/export_web.ps1` (local export only). Confirm the pack scan is clean (no test or addon
      demo paths, the font present), `index.pck` is at most 8 MB, the total is at most 50 MB, and
      record the sizes next to the previous ones (pck 1,005,160 bytes, total 38.96 MB). Use
      `-LiteralPath` for any script that touches the bracketed font name.
    - Do NOT publish to `gh-pages` and do not run `tools/publish_web.ps1`: the user asked only to
      build the export. Opening it in Chrome is a CHECK FOR THE USER, because the agent cannot run
      Chrome. Record it as one: open the local export in Chrome and confirm the note on the wall and
      the HUD page are readable, show no font fallback boxes (check the em dash), the bold line looks
      bold, and the frame rate is acceptable.
    - _Requirements: 12.36, 12.50_

  - [x] 14.18 Update the docs
    - Add an entry to `docs/progress.md` for this session: the test total after the change (716
      before), the triangle count of the old `BoxMesh_clue` (84) and of the new `ClueObject` with its
      child meshes (72, as measured), the font-fit gate result and final layout constants, the pinned
      `google/fonts` commit, the export sizes, and the Chrome check as a check for the user, not yet
      done.
    - Add to `docs/kiro-usage.md` the hooks that ran and the spec work for this change (requirements,
      design and task list), the new modules and suites, and any Claude contribution, per `AGENTS.md`.
    - _Requirements: 12.18, 12.49, 12.50, 12.52_

  - [x] 14.19 Push `feature/clue-note` only
    - Confirm `git status` is clean and every sub-task is its own small commit, then `git push` the
      branch `feature/clue-note`. No pull request, no merge, no push to `main` or `gh-pages`, no force
      push.
    - _Requirements: 12.51_

- [x] 15. Change request: render-review fixes for the clue note (Req 12.34, 12.53-12.55)

  - Work on branch `feature/clue-note`, one small commit per sub-task (Req 12.51). The addon is never
    edited. Do not commit as part of the spec edit itself.

  - [x] 15.1 Hide the hint on `show_clue`, plus the test
    - In `game/lost_souls/ui/day1_hud.gd`, make `show_clue()` call `hide_hint()`. Do not restore the
      hint in `hide_clue()`.
    - In `test_clue_page.gd`, call `show_hint()`, then `show_clue()`, and assert `_hint_line` is not
      visible, and still not visible after `hide_clue()`.
    - _Requirements: 12.53_

  - [x] 15.2 Lamp energy, paper tone and pin, then re-render
    - Set `Omni_ClueLamp` `light_energy` 1.2 to 0.6 in the level scene (colour and range kept).
    - Windowed render check at 1.4 m and at 2.8 m, screenshots outside the repo. Darken the
      `NotePaper` base `(236, 222, 182)` to about `(214, 196, 150)` only if the sheet still reads near
      white (mean blue > 0.85 x mean red), keeping it inside `PAPER_MIN` and `PAPER_MAX`.
    - Make the pin head a distinct darker head or one size step larger, triangles unchanged or within
      72 (and 84). Re-render the 3D note and the HUD page and report what was seen.
    - _Requirements: 12.17, 12.54, 12.55_

  - [x] 15.3 Update the tests that cite 12.34 and the lamp energy
    - Update the tests in `test_clue_page.gd` that cite 12.34 to the reworded criterion (HUD flag
      only; the `GameState` flag is set by `day1_scene.gd`). Update the lamp energy in
      `test_ship_dressing_smoke.gd` and `test_ship_dressing_collision_smoke.gd` to 0.6, and any
      `NotePaper` test that pins the base colour if 15.2 changed it.
    - _Requirements: 12.34, 12.54_

  - [x] 15.4 Run the whole suite
    - Run the whole gdUnit4 suite headless with 0 failures. Record the new total. Clean up the log and
      any `reports/` dir. Fix, never skip, a failing test.
    - _Requirements: 12.49_

  - [x] 15.5 Local web export with the pack scan and budgets (not published)
    - Run `tools/export_web.ps1` (local export only). Confirm the pack scan is clean, `index.pck` is at
      most 8 MB and the total is at most 50 MB, and record the sizes. Do not publish and do not run
      `tools/publish_web.ps1`.
    - _Requirements: 12.36, 12.50_

  - [x] 15.6 Update `docs/progress.md`
    - Add an entry for this session: the render-review fixes, the final lamp energy, whether the paper
      base changed, the pin change and triangle count, the test total, the export sizes, and the Chrome
      check as a check for the user.
    - _Requirements: 12.49, 12.50, 12.52_

  - [x] 15.7 Push `feature/clue-note` only
    - Confirm `git status` is clean, then `git push` the branch `feature/clue-note`. No pull request,
      no merge, no push to `main` or `gh-pages`, no force push.
    - _Requirements: 12.51_

## Notes

- This spec has **no optional tasks** (no sub-task is marked `*`): the headless smoke test (11.1) is
  the only automated verification of the scene wiring and the ending gate (Req 9), and the
  `docs/kiro-usage.md` disclosure (12.1) was required in every prior spec — so both are required
  alongside the core implementation tasks.
- Each task references specific requirement sub-clauses (and property numbers where relevant) for
  traceability back to `requirements.md` and `design.md`.
- The order matches the brief: prove the pure logic headless first (`InteractMath`, `GameStateLogic`),
  then their tests + checkpoint, then the thin autoload and the `interact` action, then the level
  geometry, then the interact/clue HUD and the clue-gated ending, then the top-level scene assembling
  everything under `content_root()`, then the manual eye-check, then the required smoke test and docs.
  Each task builds on the previous ones and ends with everything wired together.
- Property tests use gdUnit4 fuzzers with `FUZZER_SEED := 42` and `FUZZER_ITERATIONS := 500`; each
  property is its own test tagged `# Feature: sunken-ship-day-1, Property N: <text>`. The
  `is_targetable` suite fuzzes the four behavioural properties (ahead-in-range, behind, beyond-range,
  rotation invariance) and adds the degenerate same-point and non-normalized-forward cases as
  example/edge tests; the `can_end` truth table and `mark_clue_found` purity are example tests.
- Only `GameStateLogic` and `InteractMath` are property/truth-table tested — they are the pure
  functions whose outputs vary with their inputs. The level geometry, lighting, the HUD panels, and
  the ending side effects are scene/GPU/human-perception behaviours with no meaningful "for all inputs
  X" statement, so they are verified by the required headless smoke test (Task 11) and the manual
  eye-check (Task 10).
- This spec consumes the `ps1_resurrect` addon, the first-person `Player`, and the `Flashlight`
  unchanged: no file under `game/addons/ps1_resurrect/` is edited, subclassed, or imported for
  internals; `player.gd` and `flashlight.gd` are not modified (the `360 s` battery is a scene-instance
  export override; the ending stops the player via `process_mode` and by not forwarding look, from the
  top-level controller). All new code and scenes live under `game/lost_souls/` and the tests under
  `game/tests/`.
- GDScript rules apply throughout: static typing, functions under 40 lines, `@onready` for node refs,
  input via the Input Map (`interact`, never `KEY_E`), `delta` for time-based updates (in the consumed
  Player/Flashlight), signals for decoupling (`GameState.clue_found_changed`), only the `GameState`
  autoload (no `AudioManager`), `class_name` on `InteractMath`/`GameStateLogic`/`GameState` but not
  scene-local `day1_scene.gd`, underscore-prefixed privates, and all `.gd` files written UTF-8 without
  a BOM with **tab** indentation (verify real tabs with `gdlint`); `.tscn`/`project.godot`/`.json`
  written UTF-8 without a BOM; generated `.uid` files committed.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1", "2.1", "6.1", "7.1"] },
    { "id": 1, "tasks": ["3.1", "3.2", "5.1", "7.2", "7.4"] },
    { "id": 2, "tasks": ["5.2", "7.3", "8.1"] },
    { "id": 3, "tasks": ["8.2"] },
    { "id": 4, "tasks": ["8.3"] },
    { "id": 5, "tasks": ["9.1"] },
    { "id": 6, "tasks": ["9.2"] },
    { "id": 7, "tasks": ["9.3"] },
    { "id": 8, "tasks": ["11.1"] },
    { "id": 9, "tasks": ["12.1"] },
    { "id": 10, "tasks": ["14.1"] },
    { "id": 11, "tasks": ["14.2"] },
    { "id": 12, "tasks": ["14.3", "14.4"] },
    { "id": 13, "tasks": ["14.5", "14.6"] },
    { "id": 14, "tasks": ["14.7"] },
    { "id": 15, "tasks": ["14.8"] },
    { "id": 16, "tasks": ["14.9"] },
    { "id": 17, "tasks": ["14.10", "14.11"] },
    { "id": 18, "tasks": ["14.12"] },
    { "id": 19, "tasks": ["14.13"] },
    { "id": 20, "tasks": ["14.14"] },
    { "id": 21, "tasks": ["14.15"] },
    { "id": 22, "tasks": ["14.16"] },
    { "id": 23, "tasks": ["14.17"] },
    { "id": 24, "tasks": ["14.18"] },
    { "id": 25, "tasks": ["14.19"] },
    { "id": 26, "tasks": ["15.1", "15.2"] },
    { "id": 27, "tasks": ["15.3"] },
    { "id": 28, "tasks": ["15.4"] },
    { "id": 29, "tasks": ["15.5"] },
    { "id": 30, "tasks": ["15.6"] },
    { "id": 31, "tasks": ["15.7"] }
  ]
}
```
