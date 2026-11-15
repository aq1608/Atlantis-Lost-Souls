# Implementation Plan: flashlight

## Overview

This plan gives the first-person `Player` a handheld flashlight: a `SpotLight3D` beam that follows
the camera's look, a battery that drains only while the light is on, and an atmospheric flicker that
worsens as the battery dies. It is a **game-side spec** that **consumes the `ps1_resurrect` addon and
the `first-person-controller` Player unchanged** — nothing under `game/addons/ps1_resurrect/` is
edited, subclassed, or imported for internals, and `player.gd` is never modified (nodes are added to
`player.tscn` only). All new code lives under `game/lost_souls/player/`; tests live under
`game/tests/`.

The order follows the design and mirrors the prior specs' rhythm so a beginner can confirm progress
one small step at a time:

1. First build `FlashlightMath` — the pure `drain` and `flicker` functions (no scene, no light, no
   Input) so the battery and flicker logic can be proven headless. This is the single source of
   truth the Task 2 tests prove.
2. Then stand up the gdUnit4 suite and prove the math with the six design properties (fixed seed 42,
   500 iterations for the fuzzed ones), then checkpoint that the suite is green headless and the
   existing 45-test suite still passes.
3. Then add the `flashlight_toggle` Input Map action to `project.godot` (the same safe
   headless-script approach the `move_*` and `ps1_toggle_*` actions used).
4. Then build the `Flashlight` node script (toggle gating, battery drain via `FlashlightMath`,
   auto-off at empty, tick-based flicker applied to the `SpotLight3D`).
5. Then add the `SpotLight3D` and the `Flashlight` node to `player.tscn` under `PitchPivot` (script
   untouched).
6. Then eye-check the beam in the FP scene in a dark environment (direction, PS1 rendering, flicker,
   auto-off are human/visual checks).
7. Finish with a required headless smoke check and the required docs disclosure.

The scene nodes (Task 6.1) attach the completed `flashlight.gd`, so they come after the whole
Task 5 script exists; the smoke check (Task 8.1) instances `player.tscn`, so it comes after Task 6.1.

Each task is small enough to run and eyeball on its own. This spec has **no optional tasks** — the
headless smoke check (Task 8.1) is the only automated coverage of the node toggle/auto-off/signal
behavior, and the `docs/kiro-usage.md` disclosure (Task 9.1) was required in every prior spec, so
both are required alongside the core implementation.

Project code rules that apply to every GDScript task below:
- Static typing on all variables, parameters, return values, exports, and the signal arg.
- Keep every function under 40 lines.
- Use `@onready` for node references; never fetch nodes in `_process`.
- Read input only through the Input Map (the `flashlight_toggle` action), never a hardcoded `KEY_F`;
  use `delta` for all drain and flicker timing so behavior is frame-rate independent.
- `class_name` goes at the top: `FlashlightMath` (referenced by the test suite) and `Flashlight`
  (referenced by the scene) both get one.
- Prefix private members with an underscore (`_on`, `_battery`, `_phase`, `_light`, `_try_toggle`,
  `_apply_to_light`, `_battery_fraction`).

Known project gotchas carried from the prior specs (brief reminders, not restating steering):
- A shell here-string strips leading tabs when writing GDScript. Write every new/edited `.gd` with
  **real tab** indentation through a tab-safe writer, and verify real tabs with `gdlint` after
  writing.
- Write every `.gd`, `.tscn`, `.godot`, and `.json` file as **UTF-8 without a BOM**. The `.godot`
  ini uses spaces (no tabs); preserve its bytes and Unix newlines.
- Run gdUnit4 headless via `addons/gdUnit4/runtest.cmd --ignoreHeadlessMode -a res://tests` with
  `GODOT_BIN` set to the Godot 4.7.2 executable; gdUnit4 refuses a plain `--headless`. Redirect
  Godot console output to a log file in `cmd` (PowerShell truncates it) and clean up the log and any
  generated `reports/` directory afterward.
- After adding scene nodes, a `--headless --import` pass may be needed before loading; let Godot
  generate the `.import` — do not hand-write it.

**Implementation language: GDScript** (the design specifies concrete GDScript — `class_name
FlashlightMath extends RefCounted`, `class_name Flashlight extends Node` — not pseudocode).

## Tasks

- [x] 1. Create the FlashlightMath pure module (Req 6)
  - [x] 1.1 Implement `FlashlightMath.drain` and `FlashlightMath.flicker`
    - Create `game/lost_souls/player/flashlight_math.gd` with `class_name FlashlightMath` and
      `extends RefCounted` (referenced by the test suite, so it gets a `class_name`). Both functions
      are `static`, fully statically typed, read only their declared parameters (no scene, physics,
      Input, clock, or external state), and are each under 40 lines (Req 6.1, 6.8, 6.9).
    - `static func drain(battery: float, drain_rate: float, delta: float, is_on: bool, battery_max:
      float) -> float`: if `not is_on` return `clampf(battery, 0.0, battery_max)` (unchanged,
      defensively clamped — Req 2.2, 6.2); else `next = battery - drain_rate * delta` and return
      `clampf(next, 0.0, battery_max)` (drain scaled by delta, clamped to `[0, max]` — Req 2.1, 2.3,
      3.1, 3.2, 6.2). The clamp lower bound guarantees `>= 0.0` for all non-negative inputs (Req 3.1,
      3.2, 6.3); the ON path never exceeds `battery` for non-negative inputs (Req 2.1, 3.5, 6.4).
    - `static func flicker(phase: float, battery_fraction: float, seed_value: int) -> float` with the
      consts `TICK_RATE := 12.0`, `DIP_CHANCE_MIN := 0.05`, `DIP_CHANCE_MAX := 0.6`, `DIP_DEPTH_MIN
      := 0.1`, `DIP_DEPTH_MAX := 0.6`: clamp `frac = clampf(battery_fraction, 0.0, 1.0)`; `severity =
      1.0 - frac`; `tick = floor(phase * TICK_RATE)` (quantize to integer ticks — steady within a
      tick, frame-rate independent — Req 5.5); per-tick noise `raw = sin(tick * 37.0 +
      float(seed_value) * 12.9898) * 43758.5453`, `noise = raw - floor(raw)` (fract, `[0,1)`);
      `dip_chance = DIP_CHANCE_MIN + (DIP_CHANCE_MAX - DIP_CHANCE_MIN) * (severity * severity)`
      (quadratic chance ramp — Req 5.3); if `noise >= dip_chance` return `1.0` (steady); else
      `dip_depth = DIP_DEPTH_MIN + (DIP_DEPTH_MAX - DIP_DEPTH_MIN) * severity` (linear depth) and
      return `clampf(1.0 - dip_depth, 0.0, 1.0)`. Every path returns a value in `[0.0, 1.0]` (Req
      5.1, 6.5); identical inputs give identical outputs (no RNG/clock — Req 6.6).
    - This module mirrors the `PlayerMath` / `ps1_math.gd` pattern; it is the pure source of truth the
      Task 2 tests prove. Verify real tab indentation with `gdlint` after writing.
    - _Requirements: 6.1, 6.2, 6.3, 6.4, 6.5, 6.6, 6.7, 6.8, 6.9_

- [x] 2. Stand up the FlashlightMath gdUnit4 suite and write its tests (Req 7)
  - [x] 2.1 Create the `test_flashlight_math.gd` skeleton with fixed-seed fuzzing config
    - gdUnit4 v6.2.3 is already installed and enabled, so there is nothing to install.
    - Create `game/tests/test_flashlight_math.gd` extending `GdUnitTestSuite`, mirroring
      `test_player_math.gd`, with `const FUZZER_SEED := 42` and `const FUZZER_ITERATIONS := 500` (Req
      7.1, 7.2). Use `FloatFuzzer.new(0.0, 1.0)` plus `lerpf` to map samples into each parameter's
      range, exactly as the player suite does.
    - Property-test methods MUST name their fuzzer params exactly `fuzzer` / `fuzzer_iterations` /
      `fuzzer_seed`, and assert those values inside each test to keep them referenced. Add any shared
      helpers (e.g. a fixed `flicker_seed` and a helper that builds a fixed tick/phase sample set via
      `tick / FlashlightMath.TICK_RATE` for the deterministic Properties 4 and 5). Verify real tabs
      with `gdlint` after writing.
    - _Requirements: 7.1, 7.2, 7.6_

  - [x] 2.2 Property test — battery never drops below zero
    - Tag: `# Feature: flashlight, Property 1: Battery never drops below zero`
    - Fuzz `battery` in `[0, battery_max]`, `drain_rate` and `delta` in `[0, large]`, and both
      `is_on` values; assert `FlashlightMath.drain(...) >= 0.0`. Fuzzed, seed 42, 500 iterations.
    - _Requirements: 7.3, 3.1, 3.2, 6.3 (Property 1)_

  - [x] 2.3 Property test — battery never increases while on
    - Tag: `# Feature: flashlight, Property 2: Battery never increases while on`
    - Fuzz `battery` in `[0, battery_max]`, non-negative `drain_rate` and `delta`, with `is_on =
      true`; assert `FlashlightMath.drain(...) <= battery`. Fuzzed, seed 42, 500 iterations.
    - _Requirements: 7.4, 2.1, 3.5, 6.4 (Property 2)_

  - [x] 2.4 Property test — flicker is always a valid brightness multiplier in `[0, 1]`
    - Tag: `# Feature: flashlight, Property 3: Flicker is always a valid brightness multiplier`
    - Fuzz `phase` (e.g. in `[0, large]`), `battery_fraction` in `[0, 1]`, and a `seed_value`; assert
      `FlashlightMath.flicker(...)` is in the closed range `[0.0, 1.0]`. Fuzzed, seed 42, 500
      iterations.
    - _Requirements: 7.5, 5.1, 6.5 (Property 3)_

  - [x] 2.5 Property test — flicker dips are deeper at low battery
    - Tag: `# Feature: flashlight, Property 4: Flicker dips are deeper at low battery`
    - Deterministic example test (no fuzzing): over a shared fixed tick range (e.g. ticks `0..999`
      mapped to phases via `tick / FlashlightMath.TICK_RATE`) and a single fixed `flicker_seed`,
      collect flicker values at a low and a high `battery_fraction`; assert
      `min(low_values) <= min(high_values)` — dips reach lower brightness as the battery dies. Keep
      the fixed-seed discipline by passing the same `flicker_seed` to every call.
    - _Requirements: 5.3, 6.7 (Property 4)_

  - [x] 2.6 Property test — flicker dips are more frequent at low battery
    - Tag: `# Feature: flashlight, Property 5: Flicker dips are more frequent at low battery`
    - Deterministic example test (no fuzzing): over the same shared fixed tick range and fixed
      `flicker_seed`, count ticks whose flicker value is strictly below `1.0` at a low vs a high
      `battery_fraction`; assert `dip_count(low) >= dip_count(high)` (`>=`, ties allowed at the
      boundary). The fixed-tick iteration also demonstrates frame-rate independence (Req 5.5).
    - _Requirements: 5.3, 5.5, 6.7 (Property 5)_

  - [x] 2.7 Property test — flashlight math is pure and deterministic
    - Tag: `# Feature: flashlight, Property 6: Flashlight math is pure and deterministic`
    - Fuzz inputs for both functions; call `FlashlightMath.drain` and `FlashlightMath.flicker` twice
      with identical arguments and assert exact equality each time, depending on no node, physics,
      Input, clock, or external mutable state. Fuzzed, seed 42, 500 iterations.
    - _Requirements: 6.1, 6.6 (Property 6)_

- [x] 3. Checkpoint — all FlashlightMath tests pass headless
  - Run `game/tests/test_flashlight_math.gd` headless via `addons/gdUnit4/runtest.cmd
    --ignoreHeadlessMode -a res://tests` (with `GODOT_BIN` set) and ensure Properties 1-6 pass with
    the fixed seed `42`, and that the existing 45-test suite still passes green. Clean up the log and
    any generated `reports/` directory. Ask the user if questions arise.

- [x] 4. Add the flashlight_toggle Input Map action (Req 1.1)
  - [x] 4.1 Append `flashlight_toggle` (physical key F) to `project.godot`
    - Add the `flashlight_toggle` action to `[input]` in `game/project.godot` using the same safe
      approach the `move_*` and `ps1_toggle_*` actions used — a BOM-free headless-script append that
      inserts the block into the existing `[input]` section and preserves the rest of the file
      byte-for-byte (Unix newlines, spaces not tabs). Bind it to physical key **F**:
      `physical_keycode 70`, `"device": 16`, `"deadzone": 0.5`, matching the exact `InputEventKey`
      object format of the existing actions. Input is read only through this action — never a
      hardcoded key.
    - After the write, VERIFY `flashlight_toggle` survives the save **and** that the existing five
      `move_*`/`sprint` actions, the six `ps1_toggle_*` actions, and all twelve `[shader_globals]`
      entries are still present and unchanged (a project.godot rewrite can silently drop sections).
    - _Requirements: 1.1_

- [x] 5. Build the Flashlight node script (Req 1, 2, 3, 5)
  - [x] 5.1 Create `flashlight.gd` with exports, state, the light ref, and the toggled signal
    - Create `game/lost_souls/player/flashlight.gd` with `class_name Flashlight` and `extends Node`
      (referenced by the scene, so it gets a `class_name`). Exports (inspector-tunable, typed):
      `battery_full_seconds := 120.0`, `base_energy := 5.0`, `spot_range := 12.0`, `spot_angle :=
      30.0`, `flicker_seed := 1`. Private state: `_on := false`, `_battery: float`, `_phase := 0.0`;
      `const DRAIN_RATE := 1.0`. Node ref via `@onready var _light: SpotLight3D =
      $"../Flashlight_Light"` (sibling under the pivot — never `get_node` in `_process`). Declare
      `signal toggled(is_on: bool)` (carries the new Light_State, no audio dependency — Req 1.4).
    - Note: the full `5.x` script is a prerequisite for Task 6.1 (which attaches `flashlight.gd` to
      `player.tscn`); and Task 5.4 in particular depends on `FlashlightMath` (Task 1.1) and the
      `flashlight_toggle` action (Task 4.1).
    - _Requirements: 1.4, 1.5, 2.4_

  - [x] 5.2 Implement `_ready` — init OFF at full battery and set the beam geometry once
    - In `flashlight.gd`, add `func _ready() -> void`: set `_battery = battery_full_seconds`; after
      `@onready` resolves `_light`, assign `_light.spot_range = spot_range` and `_light.spot_angle =
      spot_angle` once so the `Flashlight` node is the single source of truth for beam geometry; then
      force the light OFF (`_light.visible = false`) so the scene always starts dark at full battery
      (Req 1.5). Keep the method well under 40 lines.
    - _Requirements: 1.5_

  - [x] 5.3 Implement `_try_toggle` and `_battery_fraction`
    - In `flashlight.gd`, add `func _try_toggle() -> void`: compute the next state — turn ON only if
      currently OFF **and** `_battery > 0.0`; turn OFF always; emit `toggled` only when the state
      actually changes (Req 1.2, 1.3, 3.4). Add `func _battery_fraction() -> float`: return `0.0`
      when `battery_full_seconds <= 0.0` (division-by-zero guard treats a zero/negative full-charge
      as empty), otherwise `clampf(_battery / battery_full_seconds, 0.0, 1.0)` (Req 5.3). Each method
      under 40 lines, fully typed.
    - _Requirements: 1.2, 1.3, 3.4_

  - [x] 5.4 Implement `_process` and `_apply_to_light` — poll toggle, drain, auto-off, flicker
    - In `flashlight.gd`, add `func _process(delta: float) -> void` (under 40 lines). The flow is:
      1. **Poll the toggle first** — if `Input.is_action_just_pressed("flashlight_toggle")` call
         `_try_toggle()` (Input Map only — Req 1.1).
      2. Declare `var flicker_value: float = 1.0` (the OFF/steady default).
      3. **`if _on:`** (drain + flicker math is gated here, nothing else) — drain via `_battery =
         FlashlightMath.drain(_battery, DRAIN_RATE, delta, true, battery_full_seconds)` (Req 2.1,
         2.3, 2.4); if `_battery <= 0.0` auto-off by setting `_on = false` and emitting
         `toggled(false)` (Req 3.3); advance `_phase += delta` (Req 5.5); compute `flicker_value =
         FlashlightMath.flicker(_phase, _battery_fraction(), flicker_seed)`.
      4. **`else:`** leave `flicker_value` at `1.0` (no drain, no phase advance — Req 2.2) — i.e.
         skip the flicker math entirely while OFF.
      5. **Outside the `if/else`, ALWAYS call `_apply_to_light(flicker_value)`** — this is the key
         ordering: the apply runs every frame regardless of `_on`, so the frame in which the user
         toggles OFF (and the frame in which auto-off at empty flips `_on` to `false`) still pushes
         the new state to the `SpotLight3D`.
    - Add `func _apply_to_light(flicker_value: float) -> void` (under 40 lines): it ALWAYS sets
      `_light.visible = _on` so the light is shown/hidden to match state every frame; only `if _on:`
      does it set `_light.light_energy = base_energy * flicker_value` (Req 5.1, 5.4). When `_on` is
      false the light is simply hidden and no energy update is needed (Req 5.2). The flicker
      multiplies `light_energy` only, never `_battery` (Req 5.4).
    - **Bug this prevents:** if `_apply_to_light(...)` were called only inside the `if _on:` branch,
      the light would never be told to hide — turning the flashlight OFF (and the auto-off at empty)
      would leave `_light.visible` stuck `true`. Calling `_apply_to_light` unconditionally every
      frame guarantees the OFF and empty-battery transitions actually darken the `SpotLight3D`.
    - Dependencies: this task consumes `FlashlightMath` (Task 1.1) and the `flashlight_toggle` Input
      Map action (Task 4.1), so 5.4 cannot run before both of those are complete.
    - _Requirements: 1.1, 2.1, 2.2, 2.3, 3.3, 5.1, 5.2, 5.4, 5.5_

- [x] 6. Add the flashlight nodes to player.tscn (Req 4, 8.2)
  - [x] 6.1 Add the SpotLight3D and the Flashlight node under PitchPivot
    - Edit `game/lost_souls/player/player.tscn` (from the `first-person-controller` spec) to **add
      nodes only** — do NOT modify `player.gd` or alter the existing rig transforms. Add a
      `SpotLight3D` named `Flashlight_Light` as a child of `PitchPivot` (sibling of the `Camera3D`),
      positioned near eye height and oriented so its beam points down local `-Z` (where the camera
      looks), so it inherits body yaw and pivot pitch and renders inside `PS1Viewport` via
      `content_root()` (Req 4.1, 4.2, 4.3). It may keep engine-default `spot_range`/`spot_angle`
      since `Flashlight._ready` overrides them on load (single source of truth). Add a `Node` named
      `Flashlight` (script `flashlight.gd`) as a child of `PitchPivot` so its `$"../Flashlight_Light"`
      ref resolves (Req 8.2). Run a `--headless --import` pass before loading; let Godot generate the
      `.import`.
    - **Dependency:** this task attaches the completed `flashlight.gd` (all of Task 5, through 5.4)
      to the `Flashlight` node, so it must run AFTER the Flashlight script is fully implemented —
      otherwise the attached script fails to load (its `class_name`, exports, and
      `$"../Flashlight_Light"` ref must already exist). 6.1 therefore cannot run early.
    - _Requirements: 4.1, 4.2, 8.2_

- [x] 7. Checkpoint — EYE-CHECK the beam in the FP scene (manual, user) (Req 4, 5, 2, 3.3)
  - Run `fp_scene.tscn` in the editor (Compatibility renderer) and confirm by hand (headless cannot
    judge a live light or visual flicker). **Do this in a DARK environment** so the `base_energy =
    5.0` beam reads: temporarily lower or disable the gray-box room's `DirectionalLight` (an
    inspector tweak or scratch toggle during the check) and do **NOT** commit a change to the room
    scene — darkening the room permanently is the level spec's concern, and this spec consumes the
    room unchanged. **Also temporarily set the `Flashlight` node's exported `battery_full_seconds`
    to about `20` in the inspector** for the duration of the check (an uncommitted inspector tweak,
    exactly like the temporary room-light change) so the low-battery flicker worsening and the
    auto-off-at-empty are observable within ~20 seconds instead of the 2-minute default. This tweak
    must **NOT** be committed — restore `battery_full_seconds` to its default `120.0` before
    finishing, alongside restoring the room `DirectionalLight`. Confirm: the beam tracks yaw **and**
    pitch and renders through the `PS1Viewport`
    (Req 4.1, 4.2, 4.3); pressing F toggles the light on/off; the flicker is visible while ON and
    absent while OFF (Req 5.1, 5.2), calm at high battery and visibly worsening (deeper/more frequent
    dips) toward empty (Req 5.3); the battery drains while ON and the light auto-offs at empty (Req
    2, 3.3). Ask the user if questions arise.
  - _Requirements: 4.1, 4.2, 4.3, 5.1, 5.2, 5.3, 2.1, 3.3_

- [x] 8. Headless smoke check (Req 1, 3)
  - [x] 8.1 Scene-driven smoke test — toggle, auto-off, and empty-battery gating via the Input Map
    - Add a gdUnit4 integration test (e.g. `game/tests/test_flashlight_smoke.gd`) that instances
      `player.tscn` headless and grabs the `Flashlight` node. Assert it starts OFF at full battery
      (Req 1.5). Drive the toggle through the real input path: `Input.action_press(
      "flashlight_toggle")` then `await get_tree().process_frame` (so `_process` observes
      `is_action_just_pressed`) then `Input.action_release("flashlight_toggle")`; assert the
      `SpotLight3D` becomes visible and `toggled(true)` was emitted (Req 1.1, 1.2, 1.4). Force the
      battery to `0.0` while ON and advance a frame; assert the light auto-offs and `toggled(false)`
      is emitted (Req 3.3). Press-then-release the toggle at empty battery; assert the state stays
      OFF (Req 3.4). Clean up the log and any `reports/` dir afterward.
    - This smoke test is REQUIRED (not optional): it is the ONLY automated verification of the node
      toggle/auto-off/signal behavior — Req 1.2, 1.4, 1.5, 3.3, and 3.4 — because the property suite
      covers only the pure `FlashlightMath`, not the scene node.
    - _Requirements: 1.2, 1.4, 1.5, 3.3, 3.4_

- [x] 9. Light documentation of the flashlight spec (Req traceability / 8.x)
  - [x] 9.1 Disclose this spec's additions in `docs/kiro-usage.md`
    - Append a short `docs/kiro-usage.md` bullet in the established style disclosing this spec's
      additions: the `Flashlight` node and its pure `FlashlightMath` module (clamped `drain` +
      tick-based deterministic `flicker`) with a gdUnit4 property suite (fixed seed 42, 500+
      iterations), plus the `flashlight_toggle` action and the `SpotLight3D` added to `player.tscn`.
      Note it consumes the addon and the `first-person-controller` Player unchanged (no addon edits,
      no game symbols in the addon, `player.gd` untouched). Do **not** touch the addon README or
      `docs/progress.md` here.
    - This disclosure is REQUIRED (not optional): every prior spec required recording its additions
      in `docs/kiro-usage.md`.
    - _Requirements: documents the flashlight spec; supports Req 6.9, 7.6, 8.1-8.3 traceability_

- [x] 10. Final checkpoint — FlashlightMath suite green and the flashlight usable through the PS1 pipeline
  - Ensure the `FlashlightMath` property tests (Properties 1-6) pass headless with seed 42, and the
    eye-check in Task 7 is confirmed: the player toggles the flashlight with F, the beam follows yaw
    and pitch through the `PS1Viewport`, the battery drains only while ON and clamps at zero with the
    light auto-offing (and staying off) at empty, and the flicker is active while ON and worsens
    toward empty. Ask the user if questions arise.

## Notes

- This spec has **no optional tasks** (no sub-task is marked `*`): the smoke test (8.1) is the only
  automated verification of the node toggle/auto-off/signal behavior (Req 1.2, 1.4, 1.5, 3.3, 3.4),
  and the `docs/kiro-usage.md` disclosure (9.1) was required in every prior spec, so both are
  required along with the core implementation tasks.
- Each task references specific requirement sub-clauses (and property numbers where relevant) for
  traceability back to `requirements.md` and `design.md`.
- The order matches the brief: prove the math headless first, then the action, the node script, the
  scene nodes, the manual eye-check, then the smoke check and docs. Task 6.1 (scene nodes) follows
  the whole Task 5 script because it attaches `flashlight.gd`; Task 8.1 (smoke test) follows Task 6.1
  because it instances `player.tscn`. Each task builds on the previous ones and ends with the
  flashlight wired into the Player and rendering through the PS1 pipeline.
- Property tests use gdUnit4 fuzzers with `FUZZER_SEED := 42` and `FUZZER_ITERATIONS := 500`; each
  property is its own test tagged `# Feature: flashlight, Property N: <text>`. Properties 1, 2, 3,
  and 6 are fuzzed at 500 iterations; Properties 4 (dips deeper) and 5 (dips more frequent) are
  deterministic example tests over a fixed integer tick range, keeping the fixed-seed discipline by
  passing a fixed `flicker_seed` to every call.
- Only `FlashlightMath` is property-tested — it is the single set of pure functions whose output
  varies continuously with its inputs. The `SpotLight3D` energy/visibility, the auto-off transition,
  the signal emission, and the beam direction are scene/GPU/human-perception behaviors with no
  meaningful "for all inputs X" statement, so they are verified by the required headless smoke check
  (Task 8.1) and the manual eye-check (Task 7).
- This spec consumes the `ps1_resurrect` addon and the `first-person-controller` Player unchanged: no
  file under `game/addons/ps1_resurrect/` is edited, subclassed, or imported for internals, and
  `player.gd` is not modified (the `SpotLight3D` and `Flashlight` nodes are added to `player.tscn`
  only). The light renders through the PS1 pipeline for free because the Player is mounted under
  `content_root()` by the unchanged `fp_scene`.
- GDScript rules apply throughout: static typing, functions under 40 lines, `@onready` for node refs,
  input via the Input Map (`flashlight_toggle`, never `KEY_F`), `delta` for drain and flicker timing,
  `class_name` on `FlashlightMath` and `Flashlight`, underscore-prefixed private members, and all
  `.gd` files written UTF-8 without a BOM with **tab** indentation (verify real tabs with `gdlint`).

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1", "4.1"] },
    { "id": 1, "tasks": ["2.1", "5.1"] },
    { "id": 2, "tasks": ["2.2", "5.2"] },
    { "id": 3, "tasks": ["2.3", "5.3"] },
    { "id": 4, "tasks": ["2.4", "5.4"] },
    { "id": 5, "tasks": ["2.5", "6.1"] },
    { "id": 6, "tasks": ["2.6", "8.1"] },
    { "id": 7, "tasks": ["2.7"] },
    { "id": 8, "tasks": ["9.1"] }
  ]
}
```
