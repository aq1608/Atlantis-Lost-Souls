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
    { "id": 9, "tasks": ["12.1"] }
  ]
}
```
