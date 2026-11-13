# Implementation Plan: ps1-renderer-core

## Overview

This plan completes the plumbing and proof around the already-working PS1 surface shader. The
shader, the `[shader_globals]` uniforms, and `PS1Math` already exist and compile on a test cube in
Godot 4.7.2, so we never recreate them — every task builds on those files.

The order follows the project brief so a beginner can confirm progress one small step at a time:

1. First make the shader *visible* with a ready-made test cube scene (confirm it still renders).
2. Then stand up the gdUnit4 test harness and prove the pure math with property-based tests.
3. Then close the one known design gap (`snap_ndc` non-positive-resolution guard) with a test.
4. Then add the `PS1Settings` resource so every quirk is live-tunable, and wire it into the cube.
5. Finish by wiring live toggles, a headless smoke check, and light documentation.

Each task is small enough to run and eyeball on its own. Tasks marked with `*` are optional
tests/polish and may be skipped for a faster MVP, but the plan is designed so the full suite passes
and the cube visibly shows all four quirks with working live toggles.

Project code rules that apply to every GDScript task below:
- Static typing on all variables, parameters, and return values.
- Keep every function under 40 lines.
- Use `@onready` for node references; never fetch nodes in `_process`.
- Read input only through the Input Map (never hardcode physical keys).
- `class_name` (when present) and `extends` go at the top of the file.
- The shader is the source of truth; if a shader formula changes, the `PS1Math` mirror and its
  tests change in the same commit (the shader/GDScript parity rule).

**Implementation language: GDScript** (matches the existing addon; the design uses GDScript, not
pseudocode).

## Tasks

- [ ] 1. Create the addon plugin manifest and the test cube demo scene (Req 7)
  - [ ] 1.0 Create the `ps1_resurrect` addon plugin manifest (`plugin.cfg`)
    - Create `game/addons/ps1_resurrect/plugin.cfg` declaring the addon as a Godot editor plugin.
      `structure.md` lists this file as part of the addon layout, but it does not exist yet, so add
      it now. Use the same key layout the installed gdUnit4 `plugin.cfg` uses:
      `name="PS1 Resurrect"`, a short `description` (the drop-in PS1 GPU recreation addon from
      `product.md`), an `author`, a pinned `version="0.1.0"`, and `script="plugin.gd"`.
    - If a `script` entry is declared, add a minimal `game/addons/ps1_resurrect/plugin.gd` stub that
      `@tool`-annotates and `extends EditorPlugin` with empty `_enter_tree()`/`_exit_tree()` bodies,
      so the manifest loads without error. Keep it statically typed and well under 40 lines.
    - This supports the later `web-export-and-addon-release` spec, which zips the whole
      `ps1_resurrect` folder as a releasable drop-in addon — the manifest is what makes the folder a
      recognizable, versioned plugin.
    - _Requirements: supports addon packaging / structure.md addon layout, product.md (drop-in addon); no requirement number maps directly_

  - [ ] 1.1 Add a small (≤256×256) albedo texture for the demo
    - Create `game/addons/ps1_resurrect/demo/cube_albedo.png` at 256×256 or smaller, with a
      high-contrast pattern (e.g. a checker or grid) so nearest filtering and UV warping are easy
      to see.
    - Set its import settings to nearest filter and no mipmaps so the blocky look survives import.
    - _Requirements: 7.1, 3.1_

  - [ ] 1.2 Build the test cube scene with a subdivided, textured, lit cube
    - Create `game/addons/ps1_resurrect/demo/test_cube.tscn` with one `MeshInstance3D` using a
      `BoxMesh` whose faces are subdivided (several subdivisions per axis) so vertex jitter and
      Gouraud lighting are clearly visible.
    - Assign a `ShaderMaterial` that uses `ps1_surface.gdshader` (the Gouraud entry point) with the
      `cube_albedo` texture from Task 1.1 as `albedo_texture`.
    - Add a `Camera3D` and one light (`DirectionalLight3D` or `OmniLight3D`), positioned so the cube
      sits at a distance/angle where vertex jitter (edge wobble), texture warping (UV swim),
      nearest filtering (blocky texels), and depth fog (far faces fading to the fog color) are all
      visible together in one still frame.
    - _Requirements: 7.1, 7.2, 1.1, 2.1, 3.1, 4.1, 5.1_

  - [ ] 1.3 Add `test_cube.gd` that builds the cube material in code and keeps geometry present
    - Create `game/addons/ps1_resurrect/demo/test_cube.gd` and `extends Node3D`. Per the tech.md
      rule "start each script with `class_name` only if other scripts reference it", omit
      `class_name` here: `test_cube.gd` is scene-local (only `test_cube.tscn` uses it and nothing
      references it by type), so it intentionally has no `class_name`. This is a naming convention,
      not a behavior change.
    - Use `@onready` references to the `MeshInstance3D`, `Camera3D`, and light.
    - In `_ready()`, build/assign the `ShaderMaterial` so the cube renders; instance the cube
      geometry unconditionally so that even if the material fails to compile the box stays visible
      and the failure is diagnosable.
    - _Requirements: 7.1, 7.5_

  - [ ] 1.4 Run the scene in the Compatibility renderer and confirm zero shader compile errors
    - Open `test_cube.tscn` in the editor (Compatibility renderer, already the project default) and
      run it; confirm the cube renders with no shader compilation errors in the Output panel and
      that all four quirks are visible at once.
    - This is a manual visual confirmation step done through code artifacts already created; no new
      files beyond the scene/script/texture above.
    - _Requirements: 7.2, 7.3, 7.5_

- [ ] 2. Checkpoint — cube renders and shows all four quirks
  - Ensure the test cube scene runs with zero shader compile errors and jitter, warping, nearest
    filtering, and fog are all visible. Ask the user if questions arise before continuing.

- [ ] 3. Stand up the gdUnit4 test harness (Req 8.1)
  - [ ] 3.1 Create the tests folder and a PS1Math test-suite skeleton with fixed-seed fuzzing config
    - gdUnit4 v6.2.3 is already installed at `game/addons/gdUnit4` and enabled in `project.godot`
      (`[editor_plugins]`), so there is nothing to install — just build the suite on top of it.
    - Create `game/tests/` and `game/tests/test_ps1_math.gd` extending gdUnit4's
      `GdUnitTestSuite`.
    - Configure a shared fixed fuzzer seed constant and at least 500 fuzzer iterations per property
      test (e.g. `fuzzer_seed` and `fuzzer_iterations = 500`) so runs are reproducible and
      replayable.
    - Add in-test reference formulas for parity (shader source of truth):
      snap reference `floor(ndc * (resolution * 0.5) + 0.5) / (resolution * 0.5)` per component, and
      fog reference `clamp((depth - near) / max(far - near, 0.0001), 0.0, 1.0)`.
    - The snap reference formula MUST be evaluated in single precision (float32) to match the
      shader's precision — the shader runs in 32-bit float while GDScript float is 64-bit double, so
      the reference must mirror float32 to stay comparable. The fog reference stays as is.
    - _Requirements: 8.1, 8.3_

- [ ] 4. Write the PS1Math property-based tests (one property = one test)
  - [ ] 4.1 Property test — snap parity with the shader
    - Tag: `# Feature: ps1-renderer-core, Property 1: Snap parity with the shader`
    - Fuzz `ndc` components in ~`[-2, 2]` and `resolution` components in `[1, 4096]`. Compute the
      snap reference formula in single precision (float32) to mirror the shader — coerce each
      intermediate value and the result through a 32-bit float before comparing — then assert
      `PS1Math.snap_ndc` is within `1.0e-6` per component of that float32 reference.
    - Note: do NOT compare the double-precision GDScript output directly against a float32 shader
      output. Near grid-cell boundaries the two precisions round to different cells and can disagree
      by a whole grid cell, which made the old `1.0e-6` double-vs-float parity tolerance impossible.
    - _Requirements: 1.4, 8.1 (Property 1)_

  - [ ] 4.2 Property test — snap result lies on the pixel grid
    - Tag: `# Feature: ps1-renderer-core, Property 2: Snap result lies on the pixel grid`
    - Assert each returned component times its half-resolution component equals an integer within
      `1.0e-3` (the on-grid reconstruction error in float32 is ~`2.4e-4`, so `1.0e-3` holds in
      either precision).
    - _Requirements: 1.5, 8.4 (Property 2)_

  - [ ] 4.3 Property test — snap is idempotent
    - Tag: `# Feature: ps1-renderer-core, Property 3: Snap is idempotent`
    - Assert snapping the result a second time matches the first result within `1.0e-4` per
      component.
    - _Requirements: 1.6, 8.4 (Property 3)_

  - [ ] 4.4 Property test — fog factor stays in range (incl. degenerate far ≤ near)
    - Tag: `# Feature: ps1-renderer-core, Property 4: Fog factor stays in range`
    - Fuzz `depth`, `near`, `far` across wide ranges including `far <= near`; assert the result is
      within `[0.0, 1.0]` and no division error occurs.
    - _Requirements: 4.3, 4.7, 8.5 (Property 4)_

  - [ ] 4.5 Property test — fog factor is monotonic in depth
    - Tag: `# Feature: ps1-renderer-core, Property 5: Fog factor is monotonic in depth`
    - For two ordered depths `d1 <= d2` at the same near/far, assert
      `fog_factor(d1) <= fog_factor(d2)`.
    - _Requirements: 4.4 (Property 5)_

  - [ ] 4.6 Property test — fog factor endpoints
    - Tag: `# Feature: ps1-renderer-core, Property 6: Fog factor endpoints`
    - For `near < far`, assert `0.0` at/before `near` and `1.0` at/beyond `far`.
    - _Requirements: 4.5 (Property 6)_

  - [ ] 4.7 Property test — fog parity with the shader
    - Tag: `# Feature: ps1-renderer-core, Property 7: Fog parity with the shader`
    - Assert `PS1Math.fog_factor` is within `0.001` of the fog reference formula for the same
      inputs.
    - _Requirements: 4.6, 8.1 (Property 7)_

  - [ ] 4.8 Property test — PS1Math functions are pure and deterministic
    - Tag: `# Feature: ps1-renderer-core, Property 8: PS1Math functions are pure and deterministic`
    - Call each function twice with identical arguments and assert bit-identical results, depending
      on no node, GPU, uniform, or external mutable state.
    - _Requirements: 8.3 (Property 8)_

- [ ] 5. Checkpoint — all PS1Math property tests pass
  - Run `game/tests/test_ps1_math.gd` headless and ensure Properties 1–8 pass with the fixed seed.
    Ask the user if questions arise.

- [ ] 6. Close the snap_ndc non-positive-resolution design gap (Req 1.7)
  - [ ] 6.1 Add a pass-through guard to `PS1Math.snap_ndc`
    - In `game/addons/ps1_resurrect/ps1_math.gd`, add a guard at the top of `snap_ndc`: if
      `resolution.x <= 0.0 or resolution.y <= 0.0`, return `ndc` unchanged (no division).
    - Keep the function statically typed and under 40 lines; preserve the existing on-grid behavior
      for positive resolutions.
    - Keep the shader/GDScript parity rule in mind: this guard mirrors the shader's "no divide by a
      non-positive value" contract; note it in a short comment.
    - _Requirements: 1.7_

  - [ ]* 6.2 Edge-case test — snap_ndc passes through for non-positive resolution
    - In `test_ps1_math.gd`, add a non-fuzzed example test feeding resolutions with a zero and a
      negative component and assert the returned NDC is bit-identical to the input.
    - _Requirements: 1.7_

- [ ] 7. Implement the PS1Settings resource (Req 6)
  - [ ] 7.1 Create `PS1Settings` with typed, clamped properties and `apply()`
    - Create `game/addons/ps1_resurrect/ps1_settings.gd` with `class_name PS1Settings` and
      `extends Resource`.
    - Add one `@export` property per global uniform mirroring the `[shader_globals]` defaults:
      `snap_enabled: bool`, `snap_resolution: Vector2` (each component clamped `[1, 4096]`),
      `affine_enabled: bool`, `fog_enabled: bool`, `fog_color: Color` (each channel clamped
      `[0, 1]`), `fog_near: float` and `fog_far: float` (each clamped `[0, 100000]`).
    - Put clamping in each numeric property's setter so out-of-range assignments are corrected on
      write; keep every setter well under 40 lines.
    - Add `func apply() -> void` that pushes all seven clamped values to the matching global
      uniforms via `RenderingServer.global_shader_parameter_set(...)`; this is the only place that
      touches the GPU.
    - Reference only engine APIs (`RenderingServer`, `Resource`, built-in types) — no game symbols.
    - _Requirements: 6.1, 6.2, 6.4, 6.5_

  - [ ]* 7.2 Edge-case test — PS1Settings clamps to nearest bound
    - Add a gdUnit4 example test (e.g. `game/tests/test_ps1_settings.gd`) that sets
      `snap_resolution`, `fog_color`, `fog_near`, and `fog_far` below min and above max and asserts
      each lands on the nearest allowed bound.
    - _Requirements: 6.4_

  - [ ]* 7.3 Standalone-load test — PS1Settings loads with no game dependency
    - Add a test that loads/instantiates `PS1Settings` in isolation (no game autoloads or scene) and
      asserts it constructs and exposes its defaults, proving addon isolation.
    - _Requirements: 6.5_

- [ ] 8. Wire PS1Settings into the test cube scene for live toggling (Req 6.3, 7.4)
  - [ ] 8.1 Drive the cube from a live PS1Settings instance
    - In `test_cube.gd`, add `var _settings: PS1Settings` (a fresh instance), and call
      `_settings.apply()` in `_ready()` so the scene starts from the settings defaults.
    - _Requirements: 6.3, 7.4_

  - [ ] 8.2 Add Input Map toggle actions and apply changes within a frame
    - FIRST define the toggle actions in the project's Input Map. `project.godot` currently has no
      `[input]` section, so add one declaring `ps1_toggle_snap`, `ps1_toggle_affine`, and
      `ps1_toggle_fog` (each with a key event binding) under `[input]` in `game/project.godot`
      (or via the editor's Project Settings → Input Map, which writes the same section). The actions
      MUST exist in the Input Map before any script reads them.
    - THEN, in `test_cube.gd`, handle those actions in `_unhandled_input(event)` using
      `event.is_action_pressed("ps1_toggle_snap")` etc.: flip the matching `PS1Settings` boolean,
      then call `_settings.apply()` so the visible result changes within one rendered frame without
      a scene reload.
    - Follow the tech.md rule: input goes through the Input Map — never hardcode physical keys (no
      `KEY_*` / scancode checks) in the script.
    - _Requirements: 6.3, 7.4_

- [ ] 9. Checkpoint — live toggles visibly change the cube
  - Run the scene and confirm each Input Map action flips its quirk and the change appears within a
    frame. Ask the user if questions arise.

- [ ] 10. Headless integration / smoke checks (Req 7.3, 6.3)
  - [ ]* 10.1 Scene-load smoke check — zero shader compile errors headless
    - Add a gdUnit4 integration test (e.g. `game/tests/test_scene_smoke.gd`) that loads
      `test_cube.tscn` headless and asserts the scene instantiates with no shader compilation errors
      reported.
    - _Requirements: 7.3_

  - [ ]* 10.2 Live-toggle smoke check — apply() changes a global uniform
    - In the same integration test, construct a `PS1Settings`, change a value, call `apply()`, and
      read back the global uniform via `RenderingServer.global_shader_parameter_get(...)` to confirm
      it changed.
    - _Requirements: 6.3_

- [ ] 11. Light documentation of known limits and contributions
  - [ ]* 11.1 Note the no-z-buffer / sorting known limit and record contributions
    - Add a short note (in the addon's docs or the existing `docs/` file, per the brief's hooks/
      steering — keep it light) stating that z-buffer/polygon-sorting emulation is an intentional
      known limit, and recording that the PS1 surface shaders were a pre-existing contribution while
      this spec adds `PS1Settings`, the test cube scene, and the gdUnit4 property suite.
    - _Requirements: documents known limit from design "Known limits"; supports Req 7 traceability_

- [ ] 12. Final checkpoint — full suite green and cube demo complete
  - Ensure all property tests (Properties 1–8) and edge-case/integration tests pass headless, and
    the test cube visibly shows all four quirks with working live toggles. Ask the user if questions
    arise.

## Notes

- Tasks marked with `*` are optional (tests/polish) and can be skipped for a faster MVP; core
  implementation tasks are never marked optional.
- Each task references specific requirement sub-clauses (and property numbers where relevant) for
  traceability back to `requirements.md` and `design.md`.
- The order matches the brief: see the cube render first, then prove the math, then add settings and
  live toggles. Each task builds on the previous ones and ends with everything wired together.
- Property tests use gdUnit4 fuzzers with a fixed seed and 500+ iterations; each property is its own
  test tagged `# Feature: ps1-renderer-core, Property N: <text>`.
- The shader is the source of truth; the `snap_ndc` guard in Task 6.1 and the `PS1Math` mirror stay
  aligned with the shader in the same commit as any shader change.
- No task implements the shader itself — `ps1_surface*.gdshader(inc)`, the `[shader_globals]`
  uniforms, and `PS1Math` already exist and must not be replaced.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.0", "1.1", "3.1", "6.1", "7.1"] },
    { "id": 1, "tasks": ["1.2", "4.1", "7.2", "7.3", "11.1"] },
    { "id": 2, "tasks": ["1.3", "4.2", "6.2", "10.2"] },
    { "id": 3, "tasks": ["4.3", "8.1"] },
    { "id": 4, "tasks": ["4.4", "8.2"] },
    { "id": 5, "tasks": ["4.5", "10.1"] },
    { "id": 6, "tasks": ["4.6"] },
    { "id": 7, "tasks": ["4.7"] },
    { "id": 8, "tasks": ["4.8"] },
    { "id": 9, "tasks": ["1.4"] }
  ]
}
```
