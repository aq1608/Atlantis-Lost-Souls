# Implementation Plan: first-person-controller

## Overview

This plan gives *Atlantis: Lost Souls* a body: a first-person walker in a plain gray box room, seen
through the finished `PS1Viewport`. It is the **first game-side spec** — specs 1
(`ps1-renderer-core`) and 2 (`ps1-post-process`) are complete, and this spec **consumes the
`ps1_resurrect` addon unchanged**. Nothing under `game/addons/ps1_resurrect/` is edited, subclassed,
or imported for private internals, and no `lost_souls` symbol is referenced from inside the addon.
All new code lives under `game/lost_souls/player/` and `game/lost_souls/level/`; tests live under
`game/tests/`.

The order follows the design and the prior specs' rhythm so a beginner can confirm progress one
small step at a time:

1. First build `PlayerMath` — the pure `direction`/`clamp_pitch`/`footstep_accumulate` functions (no
   scene, no physics) so the movement/look/footstep logic can be proven headless.
2. Then stand up the gdUnit4 suite and prove the math with property + example/edge tests (Properties
   1–7), then checkpoint.
3. Then add the `move_*` + `sprint` Input Map actions to `project.godot` (the same safe
   headless-script approach the `ps1_toggle_*` actions used).
4. Then build the `Player` scene + script (CharacterBody3D rig, gravity, camera-relative movement,
   sprint, mouse-look via `apply_look`, footsteps).
5. Then build the gray box room (subdivided boxes + collision + `ps1_surface` material + light).
6. Then build `fp_scene`: instance `PS1Viewport`, mount player + room under `content_root()`, apply
   `PS1Settings`, own mouse capture, forward mouse-look via `_input`, reuse the 1–6 quirk toggles.
7. Then eye-check the whole thing in the editor (feel/physics/mouse are human checks).
8. Finish with optional headless smoke checks and light documentation.

Each task is small enough to run and eyeball on its own. Tasks marked with `*` are optional
tests/polish and may be skipped for a faster MVP; core implementation tasks are never marked
optional.

Project code rules that apply to every GDScript task below:
- Static typing on all variables, parameters, and return values.
- Keep every function under 40 lines.
- Use `@onready` for node references; never fetch nodes in `_process`.
- Read input only through the Input Map (never hardcode physical keys / `KEY_*` scancodes); use
  `delta` for all movement and timers so behavior is frame-rate independent.
- `class_name` (when present) and `extends` go at the top of the file; add `class_name` only when
  another script references the type. `PlayerMath` is referenced by `player.gd`, and `Player` is
  referenced by `fp_scene.gd`, so both get a `class_name`; `fp_scene.gd` is scene-local, so it does
  not.
- Prefix private members with an underscore (`_pitch_deg`, `_step_accum`, `_viewport`, `_player`).
- Reach the player through the viewport's **public** `content_root()` API, never the private
  internal node name `SubViewportA` (addressing it directly would couple the game to addon
  internals, which Req 8.5 forbids).
- Mouse-look is handled in `_input` (NOT `_unhandled_input`): the `PS1Viewport`'s full-window
  `Control` nodes consume mouse events before `_unhandled_input` fires (measured 0/20 motions).
- Write every new/edited file UTF-8 **without** a BOM, with **tab** indentation. A known project
  bug: writing GDScript through a shell here-string strips tabs — use a tab-safe writer and verify
  real tabs with `gdlint` after writing.

**Implementation language: GDScript** (the design specifies concrete GDScript — `class_name
PlayerMath extends RefCounted`, `class_name Player extends CharacterBody3D`, `fp_scene` extends
`Control` — not pseudocode).

Build/run notes carried from the prior specs:
- Godot 4.7.2 at `C:/Users/lophiiformes/AppData/Local/Programs/Godot/Godot_v4.7.2-stable_win64.exe`;
  project root is `game/`; Compatibility renderer (required for web export + the vertex lighting the
  `ps1_surface` shader uses).
- gdUnit4 v6.2.3 is already installed and enabled, so there is nothing to install. Run tests
  headless via `addons/gdUnit4/runtest.cmd --ignoreHeadlessMode` (gdUnit4 refuses a plain
  `--headless`); redirect Godot console output to a log file in `cmd` (PowerShell truncates it), and
  clean up the log and any generated `reports/` directory afterwards.
- After adding scenes, a `--headless --import` pass may be needed before loading; do not hand-write
  `.import` stubs (confirmed to break) — let Godot generate them.
- `gdformat`/`gdlint` available (line length 100).

## Tasks

- [ ] 1. Create the PlayerMath pure module (Req 9)
  - [ ] 1.1 Implement `PlayerMath.direction`, `clamp_pitch`, and `footstep_accumulate`
    - Create `game/lost_souls/player/player_math.gd` with `class_name PlayerMath` and
      `extends RefCounted` (referenced by `player.gd`, so it gets a `class_name`). All functions are
      `static`, statically typed, read only their declared parameters, and are each under 40 lines
      (Req 9.1, 9.8, 9.9).
    - `static func direction(input: Vector2, yaw: float) -> Vector3`: if `input.x == 0.0 and
      input.y == 0.0` return `Vector3.ZERO` exactly (Req 9.4); else `forward = Vector3(-sin(yaw), 0,
      -cos(yaw))`, `right = Vector3(cos(yaw), 0, -sin(yaw))`, `v = right * input.x + forward *
      input.y`, return `v.normalized()`. `input.x` is strafe (right+), `input.y` is forward (fwd+);
      the `y` component of the basis vectors is `0`, so the result is horizontal (Req 9.2, 9.3).
    - `static func clamp_pitch(deg: float, limit: float = 85.0) -> float`: return
      `clampf(deg, -limit, limit)` — the function takes the `limit` as a parameter (default `85.0`),
      never a hardcoded bound (Req 9.5, 3.2, 3.3).
    - `static func footstep_accumulate(accum: float, delta: float, interval: float) -> Dictionary`:
      if `interval <= 0.0` return `{"steps_crossed": 0, "remainder": accum}` (guard, no
      divide-by-zero — Req 9.7); else `new_total = accum + delta`, `steps = int(floor(new_total /
      interval))`, `remainder = new_total - float(steps) * interval`, return
      `{"steps_crossed": steps, "remainder": remainder}` (Req 9.6).
    - This module mirrors the `ps1_math.gd` pattern; it is the pure source of truth the Task 2 tests
      prove. Verify real tab indentation with `gdlint` after writing.
    - _Requirements: 9.1, 9.2, 9.3, 9.4, 9.5, 9.6, 9.7, 9.8, 9.9_

- [ ] 2. Stand up the PlayerMath gdUnit4 suite and write its tests (Req 9)
  - [ ] 2.1 Create the `test_player_math.gd` skeleton with fixed-seed fuzzing config
    - gdUnit4 v6.2.3 is already installed and enabled, so there is nothing to install.
    - Create `game/tests/test_player_math.gd` extending `GdUnitTestSuite` with
      `const FUZZER_SEED := 42` and `const FUZZER_ITERATIONS := 500`.
    - Property-test methods MUST name their fuzzer params exactly `fuzzer` / `fuzzer_iterations` /
      `fuzzer_seed`, and assert those values inside each test to keep them referenced. Add any shared
      helpers (e.g. a reference that rebuilds `forward`/`right` from a yaw for the direction tests).
    - _Requirements: 9.1_

  - [ ] 2.2 Property test — direction maps input onto the camera basis with zero Y
    - Tag: `# Feature: first-person-controller, Property 1: Direction maps input onto the camera
      basis with zero Y`
    - Fuzz `input` components in ~`[-1, 1]` and `yaw` in ~`[-PI, PI]`; for non-zero input assert
      `PlayerMath.direction(input, yaw)` equals `normalize(input.x * right + input.y * forward)` with
      `forward = (-sin yaw, 0, -cos yaw)`, `right = (cos yaw, 0, -sin yaw)`, and assert the result's
      `y` component is `0.0` within `1.0e-5`.
    - _Requirements: 9.2 (Property 1)_

  - [ ] 2.3 Property test — non-zero input yields a unit-length direction (no faster diagonal)
    - Tag: `# Feature: first-person-controller, Property 2: Non-zero input yields a unit-length
      direction`
    - Fuzz non-zero `input` and any `yaw`; assert `PlayerMath.direction(input, yaw).length()` is
      `1.0` within `1.0e-5` (a diagonal is no faster than a single axis). Add the worked anchors:
      `yaw=0,(0,1)→(0,0,-1)`; `yaw=0,(1,0)→(1,0,0)`; `yaw=PI/2,(0,1)→(-1,0,0)`, each within `1.0e-5`
      per component.
    - _Requirements: 9.3, 1.4 (Property 2)_

  - [ ] 2.4 Property test — zero input yields exactly the zero vector
    - Tag: `# Feature: first-person-controller, Property 3: Zero input yields exactly the zero
      vector`
    - Fuzz `yaw`; assert `PlayerMath.direction(Vector2.ZERO, yaw)` is exactly `(0, 0, 0)` (exact
      equality, not a tolerance).
    - _Requirements: 9.4, 1.5 (Property 3)_

  - [ ] 2.5 Example/edge test — clamp_pitch bounds at the default and a non-default limit
    - Tag: `# Feature: first-person-controller, Property 4: Pitch clamp keeps pitch within
      [-limit, +limit]`
    - Non-fuzzed cases at the default limit (85): `+90 → +85`, `-90 → -85`, `+85 → +85`, `-85 → -85`,
      `10 → 10` (in-range unchanged within `1.0e-5`); plus a non-default limit case, e.g.
      `clamp_pitch(70, 60) → 60`, proving the limit is a parameter.
    - _Requirements: 9.5, 3.2, 3.3 (Property 4)_

  - [ ] 2.6 Property test — footstep accumulation conserves time and counts every interval
    - Tag: `# Feature: first-person-controller, Property 5: Footstep accumulation conserves time and
      counts every interval`
    - Fuzz `accum ≥ 0`, `delta ≥ 0`, `interval > 0` (include deltas that span multiple intervals);
      assert `steps_crossed == floor((accum+delta)/interval)`, `remainder ∈ [0, interval)`, and
      `accum + delta == steps_crossed * interval + remainder` within `1.0e-5`.
    - _Requirements: 9.6, 6.1, 6.6 (Property 5)_

  - [ ] 2.7 Example/edge test — non-positive interval is a safe no-op
    - Tag: `# Feature: first-person-controller, Property 6: Non-positive interval is a safe no-op`
    - Non-fuzzed cases `interval = 0` and `interval = -1` (with a few `accum`/`delta` values); assert
      `steps_crossed == 0` and `remainder == accum` within `1.0e-5`, with no divide-by-zero.
    - _Requirements: 9.7 (Property 6)_

  - [ ] 2.8 Property test — PlayerMath is pure and deterministic
    - Tag: `# Feature: first-person-controller, Property 7: PlayerMath is pure and deterministic`
    - Call `direction`, `clamp_pitch`, and `footstep_accumulate` twice with identical arguments and
      assert identical results, depending on no node, physics, Input, or external mutable state.
    - _Requirements: 9.1 (Property 7)_

- [ ] 3. Checkpoint — all PlayerMath tests pass headless
  - Run `game/tests/test_player_math.gd` headless via `runtest.cmd --ignoreHeadlessMode` and ensure
    Properties 1–7 pass with the fixed seed `42`. Clean up the log and any `reports/` dir. Ask the
    user if questions arise.

- [ ] 4. Add the movement + sprint Input Map actions (Req 1.1, 2.3)
  - [ ] 4.1 Add `move_forward`/`move_back`/`move_left`/`move_right`/`sprint` to `project.godot`
    - Add the five actions to `[input]` in `game/project.godot` using the same safe approach the
      `ps1_toggle_*` actions used — drive `ProjectSettings` through a headless Godot script (physical
      keycodes, `deadzone` 0.5) rather than hand-editing, then save. Bindings: `move_forward`=W,
      `move_back`=S, `move_left`=A, `move_right`=D, `sprint`=Shift. `ui_cancel` is a built-in action,
      so add **no** new entry for Esc.
    - After the rewrite, VERIFY all five new actions survive the save **and** that the existing six
      `ps1_toggle_*` actions and all twelve `[shader_globals]` entries are still present and
      unchanged (a project.godot rewrite can silently drop sections). Input is read only through
      these actions — never a hardcoded key.
    - _Requirements: 1.1, 2.3_

- [ ] 5. Build the Player scene and script (Req 1, 2, 3, 5, 6)
  - [ ] 5.1 Create `player.tscn` with the CharacterBody3D rig
    - Create `game/lost_souls/player/player.tscn`: root `Player` (`CharacterBody3D`, script
      `player.gd`) → `CollisionShape3D` (a `CapsuleShape3D`) and `PitchPivot` (`Node3D`) →
      `Camera3D` (named `Player_Camera`, `current = true`). There is **no** `YawPivot` — yaw lives on
      the body, pitch on `PitchPivot` (Req 3.4, no roll).
    - Sizes: the `CapsuleShape3D` is about `0.4` m radius × `1.8` m tall. Place `PitchPivot` and its
      `Camera3D` at about `1.6` m eye height (local position `y ≈ 1.6` relative to the player origin),
      so the camera sits at eye level.
    - Run a `--headless --import` pass before loading; let Godot generate the `.import` — do not
      hand-write it.
    - _Requirements: 8.2, 3.4, 5.4_

  - [ ] 5.2 Create `player.gd` with exports, state, and the footstep signal
    - Create `game/lost_souls/player/player.gd` with `class_name Player` and
      `extends CharacterBody3D` (referenced by `fp_scene.gd`, so it gets a `class_name`). Add
      `@onready var _pitch_pivot: Node3D = $PitchPivot`.
    - Exports: `move_speed := 2.5`, `sprint_speed := 4.0`, `pitch_limit := 85.0`,
      `footstep_interval := 0.5`, `mouse_sensitivity` (radians/pixel, e.g. `0.003`). Private state:
      `_pitch_deg := 0.0`, `_step_accum := 0.0`. Read gravity once from
      `ProjectSettings.get_setting("physics/3d/default_gravity")` (never hardcoded).
    - Declare `signal footstep` (no args, no `AudioManager`/audio-node reference — Req 6.5). No
      autoload is created or referenced by this spec.
    - _Requirements: 1.2, 2.1, 3.2, 6.1, 6.5_

  - [ ] 5.3 Implement `_physics_process` — gravity, camera-relative movement, sprint, collision
    - In `player.gd`, implement `_physics_process(delta)` (kept under 40 lines): if
      `not is_on_floor()` subtract `_gravity * delta` from `velocity.y` (Req 5.1); elif
      `velocity.y < 0.0` set `velocity.y = 0.0` (rest on landing — Req 5.5). Poll
      `Input.get_vector("move_left","move_right","move_back","move_forward")` for the input vector
      (polling is immune to the SubViewport input-routing problem — Req 1.1). Compute
      `dir = PlayerMath.direction(input, rotation.y)` (camera-relative, normalized — Req 1.3, 1.4),
      pick `speed = sprint_speed if Input.is_action_pressed("sprint") else move_speed` (Req 2.1–2.4),
      set `velocity.x = dir.x * speed` and `velocity.z = dir.z * speed` (Req 1.2, 1.5), call
      `move_and_slide()` (Req 5.2, 5.3, 5.4), then call `_accumulate_footsteps(delta)`.
    - Scale by `delta` so distance per real second is frame-rate independent (Req 1.6).
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 2.1, 2.2, 2.3, 2.4, 5.1, 5.2, 5.3, 5.4, 5.5_

  - [ ] 5.4 Implement `apply_look` — yaw on the body, clamped pitch on the pivot, no roll
    - In `player.gd`, add `func apply_look(relative: Vector2) -> void`: `rotation.y -= relative.x *
      mouse_sensitivity` (yaw on the body — Req 3.1); `_pitch_deg = PlayerMath.clamp_pitch(_pitch_deg
      - relative.y * rad_to_deg(mouse_sensitivity), pitch_limit)` (Req 3.2, 3.3 — pass `pitch_limit`
      as the clamp limit); `_pitch_pivot.rotation.x = deg_to_rad(_pitch_deg)` (pitch on the child
      pivot — Req 3.4). Only `rotation.y` on one node and `rotation.x` on another are ever touched,
      never `rotation.z`, so there is no roll. `fp_scene` calls this only while captured, so no
      capture check is needed here (Req 3.5).
    - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.5_

  - [ ] 5.5 Implement `_accumulate_footsteps` — emit while grounded + moving, reset on stop
    - In `player.gd`, add `func _accumulate_footsteps(delta: float) -> void`: `moving =
      is_on_floor() and Vector2(velocity.x, velocity.z).length() > 0.1`. If not moving, set
      `_step_accum = 0.0` and return (idle Req 6.2, airborne Req 6.3, and the reset-on-stop that
      makes the first resumed step a full interval away — Req 6.4). Else call
      `PlayerMath.footstep_accumulate(_step_accum, delta, footstep_interval)`, set `_step_accum =
      result.remainder`, and `for i in result.steps_crossed: footstep.emit()` (Req 6.1, 6.6). Uses
      `delta` for frame-rate independence (Req 6.6).
    - _Requirements: 6.1, 6.2, 6.3, 6.4, 6.6_

- [ ] 6. Build the gray box room (Req 7)
  - [ ] 6.1 Create `gray_box_room.tscn` with subdivided surfaces, collision, material, and a light
    - Create `game/lost_souls/level/gray_box_room.tscn`: a `StaticBody3D` holding six surfaces —
      floor, four walls, ceiling — each a `MeshInstance3D` with a `BoxMesh` (set
      `subdivide_width/height/depth > 0` so each large face is many quads, not one) and a matching
      `CollisionShape3D` (`BoxShape3D`) so the player collides with them (Req 7.1, 7.2, 7.4).
    - Interior size is about `10 × 3 × 10` m (width × height × depth). This sits inside the PS1
      depth-fog range of `2–15` m, so the fog is visible on the far wall.
    - Geometry placement: the floor slab sits below `y = 0` so the floor's TOP surface is the
      walkable plane at `y = 0`. Each `BoxShape3D` collision shape MATCHES its `BoxMesh` exactly —
      same extents (`BoxShape3D.size == BoxMesh.size`) and same transform/position — so visuals and
      collision agree with no invisible gaps or overlaps.
    - Give each surface a `ShaderMaterial` on
      `res://addons/ps1_resurrect/shaders/ps1_surface.gdshader` (set `albedo_color`, `uv_scale`,
      `use_vertex_color`, etc. in the scene — write no new shader), so the per-surface PS1 quirks
      show across the subdivided surfaces (Req 7.3). Add a `DirectionalLight3D` or `OmniLight3D` so
      Gouraud vertex lighting has something to compute.
    - The level lives entirely under `game/lost_souls/level/` and defines nothing inside the addon
      (Req 7.5). Run a `--headless --import` pass before loading; let Godot generate the `.import`.
    - _Requirements: 7.1, 7.2, 7.3, 7.4, 7.5_

- [ ] 7. Build the top-level FP scene (Req 3, 4, 8)
  - [ ] 7.1 Create `fp_scene.tscn` instancing PS1Viewport and create `fp_scene.gd`
    - Create `game/lost_souls/level/fp_scene.tscn` with a root `Control` (script `fp_scene.gd`) that
      instances `res://addons/ps1_resurrect/nodes/ps1_viewport.tscn` as a child named `PS1Viewport`.
    - Create `game/lost_souls/level/fp_scene.gd` `extends Control` (scene-local, so **no**
      `class_name`), with `@export var settings: PS1Settings` and
      `@onready var _viewport: PS1Viewport = $PS1Viewport`. Run a `--headless --import` pass before
      loading; let Godot generate the `.import`.
    - _Requirements: 8.1_

  - [ ] 7.2 Mount player + room under `content_root()` and apply PS1Settings in `_ready`
    - In `fp_scene.gd._ready()`: if `settings == null` set `settings = PS1Settings.new()` (default,
      so the scene never errors on a missing resource); instance/add `player.tscn` and
      `gray_box_room.tscn` under `_viewport.content_root()` (the public API — never a hardcoded
      `$PS1Viewport/SubViewportA` path, Req 8.1, 8.5); keep the player ref (e.g.
      `_player = _viewport.content_root().get_node("Player")`, or the node returned from
      `content_root().add_child(...)`). Spawn the player at approximately `(0, 1, 0)` — standing
      inside the room, above the floor plane at `y = 0`, so the capsule never starts clipping the
      floor or any geometry. The `Player_Camera` is `current = true` so it is the camera
      SubViewport A renders (Req 8.2). Call `settings.apply_to(_viewport)` (Req 8.3), then capture
      the mouse.
    - _Requirements: 8.1, 8.2, 8.3, 8.5_

  - [ ] 7.3 Own mouse capture — focus in/out, click-to-capture, Esc release
    - In `fp_scene.gd`, add `_capture_mouse(on: bool)` that sets `Input.mouse_mode` to
      `MOUSE_MODE_CAPTURED` or `MOUSE_MODE_VISIBLE`. In `_notification(what)`: on
      `NOTIFICATION_APPLICATION_FOCUS_IN` capture (native captures now; web engages the lock on the
      first click — Req 4.1, 4.3); on `NOTIFICATION_APPLICATION_FOCUS_OUT` release (Req 4.2). In
      `_input` (see 7.4), a `InputEventMouseButton` pressed while not captured captures
      (click-to-capture, required for web pointer lock), and `ui_cancel` (Esc) while captured
      releases (desktop release path; browsers also force-exit lock on Esc — Req 4.1, 4.3). When the
      lock is not held the cursor stays visible and look no-ops (Req 4.4).
    - _Requirements: 4.1, 4.2, 4.3, 4.4_

  - [ ] 7.4 Forward mouse-look and reuse the 1–6 quirk toggles in `_input`
    - In `fp_scene.gd`, implement `_input(event)` (NOT `_unhandled_input` — the PS1Viewport's
      full-window `Control` nodes consume mouse events before `_unhandled_input` fires): if `event is
      InputEventMouseMotion and Input.mouse_mode == MOUSE_MODE_CAPTURED`, call
      `_player.apply_look(event.relative)` (Req 3.1, 3.5, 4.4); else handle click-to-capture and
      `ui_cancel` from Task 7.3; else on each existing `ps1_toggle_snap/affine/fog/post/quant/dither`
      action (keys 1–6) flip the matching `PS1Settings` boolean and call
      `settings.apply_to(_viewport)` so the live PS1 look re-applies within a frame without a reload
      (Req 8.4). These are the addon's own demo actions, reused — no new rendering logic is added.
    - _Requirements: 3.1, 3.5, 4.4, 8.4_

- [ ] 8. Checkpoint — EYE-CHECK the walkable FP scene (manual, user) (Req 1–8)
  - Run `fp_scene.tscn` in the editor (Compatibility renderer) and confirm by hand (headless cannot
    judge feel, physics, or mouse): WASD moves camera-relative at a walking pace (~2.5 m/s) and
    releasing all keys stops the player; Shift sprints visibly faster (~4 m/s) and sprinting with no
    direction does not move; the mouse turns/tilts the view smoothly with pitch stopping at ±85° and
    no roll; click-to-capture hides the cursor, Esc releases it, and losing window focus releases it;
    the player rests on the floor and is stopped by the walls (no falling/clipping through); a
    `footstep` fires at a steady ~0.5 s cadence only while moving on the ground (connect it to a
    temporary print/beep), silent when idle or airborne; and the whole view is through the
    `PS1Viewport` at 320×240 letterboxed, with the PS1 quirks toggling live on keys 1–6. Ask the user
    if questions arise.
  - _Requirements: 1, 2, 3, 4, 5, 6, 7, 8_

- [ ] 9. Headless smoke checks (Req 7.5, 8.1)
  - [ ]* 9.1 Scene-load smoke check — fp_scene, player, and room load headless with zero errors
    - Add a gdUnit4 integration test (e.g. `game/tests/test_fp_scene_smoke.gd`) that loads
      `fp_scene.tscn`, `player.tscn`, and `gray_box_room.tscn` headless and asserts each instantiates
      with no script parse or shader compilation errors reported; assert `player_math.gd` and
      `player.gd` parse.
    - _Requirements: 8.1, 7.5_

  - [ ]* 9.2 Scene-structure check — player mounts under content_root() with a current camera
    - In the same test, instantiate `fp_scene.tscn` headless and assert the `Player` is reachable via
      `PS1Viewport.content_root().get_node("Player")` (not via a `SubViewportA` path) and that its
      `Player_Camera` has `current == true`, proving the mount and the render camera without a hard
      dependency on addon internals.
    - _Requirements: 8.1, 8.2_

- [ ] 10. Light documentation of the first game-side spec (Req traceability)
  - [ ]* 10.1 Disclose this spec's additions in `docs/kiro-usage.md`
    - Add a short `docs/kiro-usage.md` bullet disclosing this spec's additions: the first game-side
      spec — a first-person controller (`player.tscn`/`player.gd`) and a gray box room
      (`gray_box_room.tscn`) rendered through the reused `PS1Viewport`, plus the `PlayerMath` pure
      module and its gdUnit4 property suite. Do **not** touch the addon README (this is game-side, not
      the addon).
    - _Requirements: documents the first game-side spec; supports Req 7–9 traceability_

- [ ] 11. Final checkpoint — PlayerMath suite green and the FP scene walkable through the PS1 pipeline
  - Ensure the PlayerMath property/example tests (Properties 1–7) pass headless, and the eye-check in
    Task 8 is confirmed: the player walks the gray box room with camera-relative WASD, sprints with
    Shift, mouse-looks with pitch clamped to ±85° and no roll, collides with walls and stands on the
    floor, fires footsteps at a steady cadence only while grounded and moving, all seen through the
    `PS1Viewport` at 320×240 with quirks live-toggleable on keys 1–6. Ask the user if questions arise.

## Notes

- Tasks marked with `*` are optional (tests/polish) and can be skipped for a faster MVP; core
  implementation tasks are never marked optional.
- Each task references specific requirement sub-clauses (and property numbers where relevant) for
  traceability back to `requirements.md` and `design.md`.
- The order matches the brief: prove the math headless first, then build the body/room/scene, then
  eye-check the feel. Each task builds on the previous ones and ends with everything wired together
  under `content_root()`.
- Property tests use gdUnit4 fuzzers with `FUZZER_SEED := 42` and `FUZZER_ITERATIONS := 500`; each
  property is its own test tagged `# Feature: first-person-controller, Property N: <text>`. Clamp and
  non-positive-interval cases are example/edge tests (fixed cases), not fuzzed.
- Only `PlayerMath` is property-tested — it is the single set of pure functions. `CharacterBody3D`
  physics, `move_and_slide` collision, mouse-look rotation, mouse capture, and the PS1 rendering are
  scene/GPU/human-perception behaviors with no meaningful "for all inputs X" statement, so they are
  verified by the smoke checks (Task 9) and the manual eye-check (Task 8).
- This spec consumes the `ps1_resurrect` addon unchanged: no file under `game/addons/ps1_resurrect/`
  is edited, subclassed, or imported for private internals, and the player is always reached through
  the public `content_root()` API, never the private `SubViewportA` node name.
- GDScript rules apply throughout: static typing, functions under 40 lines, `@onready` for node refs,
  input via the Input Map, `delta` for movement/timers, `class_name` only where referenced
  (`PlayerMath` and `Player` yes, `fp_scene` no), underscore-prefixed private members, and all files
  written UTF-8 without a BOM with **tab** indentation (verify real tabs with `gdlint`).
- Mouse-look lives in `_input`, not `_unhandled_input`, because the PS1Viewport's full-window
  Controls consume mouse events first; `clamp_pitch` takes its limit as a parameter; and
  `_accumulate_footsteps` resets `_step_accum` on stop so the first resumed footstep is a full
  interval away.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1", "4.1", "6.1"] },
    { "id": 1, "tasks": ["2.1", "5.1"] },
    { "id": 2, "tasks": ["2.2", "5.2"] },
    { "id": 3, "tasks": ["2.3", "5.3"] },
    { "id": 4, "tasks": ["2.4", "5.4"] },
    { "id": 5, "tasks": ["2.5", "5.5"] },
    { "id": 6, "tasks": ["2.6", "7.1"] },
    { "id": 7, "tasks": ["2.7", "7.2"] },
    { "id": 8, "tasks": ["2.8", "7.3"] },
    { "id": 9, "tasks": ["7.4"] },
    { "id": 10, "tasks": ["9.1"] },
    { "id": 11, "tasks": ["9.2"] },
    { "id": 12, "tasks": ["10.1"] }
  ]
}
```
