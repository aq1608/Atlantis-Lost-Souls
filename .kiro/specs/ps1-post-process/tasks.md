# Implementation Plan: ps1-post-process

## Overview

This plan adds the full-screen post-process pass to the already-complete `ps1_resurrect` addon.
`ps1-renderer-core` recreated the per-surface PS1 quirks; this spec adds the three quirks the
hardware applied to the whole framebuffer: low-resolution rendering (320×240 off-screen buffer),
15-bit color banding (snap each channel to 32 evenly spaced levels), and 4×4 Bayer dithering applied
*before* the color reduction. Every task builds *beside* the existing addon — the renderer-core
shaders, `plugin.cfg`/`plugin.gd`, and the existing `PS1Math`/`PS1Settings` members stay untouched;
`ps1_math.gd` and `ps1_settings.gd` are *extended*, and `project.godot` *gains* new entries.

The order follows the project brief so a beginner can confirm progress one small step at a time:

1. First extend `PS1Math` with the pure `quantize`/`bayer_threshold`/`dither` functions (no GPU).
2. Add the `ps1_post.gdshader` post shader and its five `[shader_globals]` uniforms together (the
   shader will not compile without the globals — the same lesson renderer-core taught).
3. Prove the math headless with gdUnit4 property tests (Properties 1–9), then checkpoint.
4. Build `PS1Viewport` (two SubViewports + PostRect + nearest upscale + letterbox + bypass) — the
   visible pipeline.
5. Build the demo scene reusing the cube content through `PS1Viewport`, then eye-check the look and
   image orientation, then checkpoint.
6. Extend `PS1Settings` with the post fields and `apply()`/`apply_to`; add edge-case tests.
7. Wire `PS1Settings` into the demo for live toggles on Input Map keys 4/5/6, eye-check, checkpoint.
8. Headless smoke checks; light documentation.

Each task is small enough to run and eyeball on its own. Tasks marked with `*` are optional
tests/polish and may be skipped for a faster MVP, but the plan is designed so the full suite passes
and the post pipeline visibly shows all three quirks with working live toggles.

Project code rules that apply to every GDScript task below:
- Static typing on all variables, parameters, and return values.
- Keep every function under 40 lines.
- Use `@onready` for node references; never fetch nodes in `_process`.
- Read input only through the Input Map (never hardcode physical keys / `KEY_*` scancodes).
- `class_name` (when present) and `extends` go at the top of the file; add `class_name` only when
  another script references the type (`PS1Viewport` is referenced by `PS1Settings.apply_to`, so it
  gets one; the demo script is scene-local, so it does not).
- The shader is the source of truth; if a shader formula changes, the `PS1Math` mirror and its tests
  change in the same commit (the shader/GDScript parity rule). The level index is computed as
  `floor(x + 0.5)` in the shader, in `PS1Math.quantize`, and in the float32 reference — never a
  language `round()`, whose halfway behavior is implementation-defined.
- Write every new/edited file UTF-8 **without** a BOM.

**Implementation language: GDScript + Godot shading language** (matches the existing addon; the
design specifies concrete GDScript and a `canvas_item` shader, not pseudocode).

Build/run notes carried from renderer-core:
- Godot 4.7.2 at `C:/Users/lophiiformes/AppData/Local/Programs/Godot/Godot_v4.7.2-stable_win64.exe`;
  project root is `game/`.
- Run tests headless via `addons/gdUnit4/runtest.cmd --ignoreHeadlessMode` (gdUnit4 refuses a plain
  `--headless`); redirect Godot console output to a log file in `cmd` (PowerShell truncates it), and
  clean up the log and any generated `reports/` directory afterwards.
- After editing scenes/textures, a `--headless --import` pass may be needed before loading; do not
  hand-write `.import` stubs (confirmed to break in renderer-core) — let Godot generate them.
- `gdformat`/`gdlint` available (line length 100).

## Tasks

- [ ] 1. Extend PS1Math with the pure post-process functions (Req 3, 4, 5)
  - [ ] 1.1 Add `quantize`, `bayer_threshold`, and `dither` to `PS1Math`
    - In `game/addons/ps1_resurrect/ps1_math.gd`, add the `const BAYER` 4×4 matrix exactly as the
      design specifies (`[[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]]`, `BAYER[row][col]`).
    - Add `static func quantize(c: float, n: int) -> float` returning
      `clampf(floor(c * float(maxi(n, 2) - 1) + 0.5) / float(maxi(n, 2) - 1), 0.0, 1.0)` — the
      `maxi(n, 2)` guard prevents divide-by-zero; use `floor(x + 0.5)`, never `roundf`.
    - Add `static func bayer_threshold(col: int, row: int) -> float` returning
      `(float(BAYER[row & 3][col & 3]) + 0.5) / 16.0` (`& 3` == mod 4 for non-negative indices).
    - Add `static func dither(c: float, col: int, row: int, strength: float) -> float` returning
      `clampf(c + (bayer_threshold(col, row) - 0.5) * strength, 0.0, 1.0)`.
    - Keep `snap_ndc`/`fog_factor` exactly as they are; keep each new function statically typed and
      under 40 lines. These are the pure mirror of the post shader math (added together with it in
      Task 2 so they stay in parity).
    - _Requirements: 3.3, 3.4, 3.8, 3.9, 4.1, 4.2, 4.5, 4.6, 5.1, 5.2, 5.5_

- [ ] 2. Add the post shader and its global uniforms together (Req 3, 4, 8)
  - [ ] 2.1 Add the five `[shader_globals]` post uniforms to `project.godot`
    - In `game/project.godot` `[shader_globals]`, beside the existing seven renderer-core uniforms,
      add `ps1_post_enabled` (bool `true`), `ps1_quant_enabled` (bool `true`), `ps1_quant_levels`
      (float `32.0`), `ps1_dither_enabled` (bool `true`), and `ps1_dither_strength`
      (float `≈0.032258`, i.e. `1/31`).
    - Do **not** add `internal_resolution` here — it is a SubViewport property on `PS1Viewport`, not
      a shader global. Add these globals first so the shader in Task 2.2 compiles (renderer-core
      proved a global-reading shader fails to compile without its globals declared).
    - _Requirements: 6.1, 1.2, 3.1, 4.4, 4.5_

  - [ ] 2.2 Write the `ps1_post.gdshader` full-screen post shader
    - Create `game/addons/ps1_resurrect/shaders/ps1_post.gdshader` as `shader_type canvas_item`.
    - Declare `uniform sampler2D source_tex : filter_nearest;` plus `global uniform bool
      ps1_quant_enabled;`, `global uniform float ps1_quant_levels;`, `global uniform bool
      ps1_dither_enabled;`, `global uniform float ps1_dither_strength;`. Do **not** serialize
      `source_tex` here — it is bound in code in Task 4.3.
    - In `fragment()`: `vec3 c = texture(source_tex, UV).rgb;`. If `ps1_dither_enabled`, take
      `ivec2 px = ivec2(FRAGCOORD.xy)` (internal-res pixel coords because the pass runs at internal
      resolution), compute the Bayer threshold `(BAYER[px.y & 3][px.x & 3] + 0.5) / 16.0`, add
      `(threshold - 0.5) * ps1_dither_strength`, then `clamp(c, 0.0, 1.0)` — offset and clamp
      strictly *before* quantize. If `ps1_quant_enabled`, let `steps = max(ps1_quant_levels, 2.0) -
      1.0` and set `c = floor(c * steps + 0.5) / steps` (use `floor(x + 0.5)`, not GLSL `round()`).
      Write `COLOR = vec4(c, 1.0)`.
    - The shader math MUST match `PS1Math` exactly (parity rule); they are added together.
    - _Requirements: 3.1, 3.2, 3.4, 3.9, 4.1, 4.2, 4.4, 4.5, 4.6, 4.7, 4.8, 8.1, 8.4_

- [ ] 3. Stand up the post-math gdUnit4 suite (Req 5)
  - [ ] 3.1 Create `test_ps1_post_math.gd` skeleton with fixed-seed config and float32 reference
    - gdUnit4 v6.2.3 is already installed and enabled, so there is nothing to install.
    - Create `game/tests/test_ps1_post_math.gd` extending `GdUnitTestSuite` with
      `const FUZZER_SEED := 42` and `const FUZZER_ITERATIONS := 500`.
    - Add the `_to_f32` float32 helper (a `PackedFloat32Array` round-trip) exactly as the
      renderer-core suite used it, and a float32 reference that mirrors `ps1_post.gdshader`: computes
      the quantize level index with `floor(x + 0.5)` and coerces every intermediate through float32
      (never comparing double output directly against float32 output).
    - Property-test methods MUST name their fuzzer params exactly `fuzzer` / `fuzzer_iterations` /
      `fuzzer_seed`, and assert those values inside each test to keep them referenced.
    - _Requirements: 5.3, 5.4_

- [ ] 4. Write the PS1Math property-based tests (one property = one test) (Req 3, 4, 5)
  - [ ]* 4.1 Property test — quantize maps to the nearest level
    - Tag: `# Feature: ps1-post-process, Property 1: Quantize maps to the nearest level`
    - Fuzz `c` in `[0, 1]`, `n` in `[2, 256]`; assert `PS1Math.quantize(c, n)` equals
      `floor(c * (n - 1) + 0.5) / (n - 1)` within `1.0e-6`.
    - _Requirements: 3.1, 3.3, 3.5 (Property 1)_

  - [ ]* 4.2 Property test — quantize round-half-up at midpoints (exhaustive)
    - Tag: `# Feature: ps1-post-process, Property 2: Quantize round-half-up at midpoints`
    - For each `n` in `{2, 3, 5, 9, 17, 33, 65, 129}` (so `n - 1` is a power of two) and each level
      index `i` in `0 .. n - 2`, set the exact half `c = (i + 0.5) / (n - 1)` and assert
      `PS1Math.quantize(c, n)` returns the upper level `(i + 1) / (n - 1)` within `1.0e-6`. Enumerate
      all 255 `(n, i)` cases **exhaustively** (not fuzzed); never feed arbitrary midpoint-ish values.
    - _Requirements: 3.4 (Property 2)_

  - [ ]* 4.3 Property test — quantize output is a valid level in range
    - Tag: `# Feature: ps1-post-process, Property 3: Quantize output is a valid level in range`
    - Fuzz `c` in `[0, 1]`, `n` in `[2, 256]`; assert the result is in `[0, 1]`, equals one of the
      levels `i / (n - 1)`, and differs from `c` by at most half a step (`0.5 / (n - 1)`), all within
      `1.0e-6`.
    - _Requirements: 3.5, 3.6, 3.8 (Property 3)_

  - [ ]* 4.4 Property test — quantize is idempotent
    - Tag: `# Feature: ps1-post-process, Property 4: Quantize is idempotent`
    - Fuzz `c` in `[0, 1]`, `n` in `[2, 256]`; assert
      `PS1Math.quantize(PS1Math.quantize(c, n), n)` equals `PS1Math.quantize(c, n)` within `1.0e-6`.
    - _Requirements: 3.7 (Property 4)_

  - [ ]* 4.5 Property test — quantize guards level counts below two
    - Tag: `# Feature: ps1-post-process, Property 5: Quantize guards level counts below two`
    - Fuzz `c` in `[0, 1]`, `n` in `[-8, 1]`; assert `PS1Math.quantize(c, n)` treats `n` as `2`,
      returning exactly `0.0` or `1.0` with no division error.
    - _Requirements: 3.9 (Property 5)_

  - [ ]* 4.6 Property test — dither offsets before quantize and stays in range
    - Tag: `# Feature: ps1-post-process, Property 6: Dither offsets before quantize and stays in
      range`
    - Fuzz `c` in `[0, 1]`, `col`/`row` over a wide int range, `strength` in `[0, 1]`; assert
      `PS1Math.dither(c, col, row, strength)` equals
      `clamp(c + (bayer_threshold(col, row) - 0.5) * strength, 0.0, 1.0)` and lies in `[0, 1]`.
    - _Requirements: 4.5, 4.6, 4.7 (Property 6)_

  - [ ]* 4.7 Property test — Bayer thresholds are correct, distinct, and bounded
    - Tag: `# Feature: ps1-post-process, Property 7: Bayer thresholds are correct, distinct, and
      bounded`
    - Fuzz `col`/`row` over a wide int range (exercises the `mod 4` wrap) and assert
      `PS1Math.bayer_threshold(col, row)` equals `(BAYER[row % 4][col % 4] + 0.5) / 16.0` within
      `1.0e-6`; add a fixed 16-cell scan asserting the thresholds are pairwise distinct
      (difference `> 1.0e-6`) and each strictly within `(0, 1)`.
    - _Requirements: 4.1, 4.2, 4.3, 5.2 (Property 7)_

  - [ ]* 4.8 Property test — quantize/dither parity with the shader (float32 reference)
    - Tag: `# Feature: ps1-post-process, Property 8: Quantize/dither parity with the shader`
    - Fuzz `c` in `[0, 1]`, `n` in `[2, 256]`, `col`/`row`, `strength` in `[0, 1]`; assert `PS1Math`
      quantize/dither matches the float32 reference within `0.0001`, EXCEPT for the quantize part
      skip (or accept a ≤ one-step `1/(n-1)` difference for) inputs within `1.0e-5` of a half-step
      level boundary. The dither part keeps the strict `0.0001` tolerance everywhere.
    - _Requirements: 3.1, 3.4, 4.5, 5.3, 5.4 (Property 8)_

  - [ ]* 4.9 Property test — post math functions are pure and deterministic
    - Tag: `# Feature: ps1-post-process, Property 9: Post math functions are pure and deterministic`
    - Call `quantize`, `bayer_threshold`, and `dither` twice with identical arguments and assert
      bit-identical results, depending on no node, GPU, uniform, or external mutable state.
    - _Requirements: 5.1 (Property 9)_

- [ ] 5. Checkpoint — all post-math property tests pass headless
  - Run `game/tests/test_ps1_post_math.gd` headless via `runtest.cmd --ignoreHeadlessMode` and
    ensure Properties 1–9 pass with the fixed seed. Clean up the log and any `reports/` dir. Ask the
    user if questions arise.

- [ ] 6. Build the PS1Viewport present pipeline (Req 1, 2, 7)
  - [ ] 6.1 Create `ps1_viewport.tscn` with the two-SubViewport + present layout
    - Create `game/addons/ps1_resurrect/nodes/ps1_viewport.tscn` with root `PS1Viewport` (Control,
      script `ps1_viewport.gd`). Add `SubViewportA` (size 320×240, `render_target_update_mode =
      ALWAYS`, keeps 3D; this is `content_root()`), `SubViewportB` (size 320×240, `disable_3d = true`,
      no camera) containing `PostRect` (ColorRect sized to the internal resolution with a
      `ShaderMaterial` using `ps1_post.gdshader`), and a full-rect `Letterbox` ColorRect containing
      a nearest-filtered `Present` TextureRect.
    - Set the texture filter to NEAREST on A, on the `source_tex` sampler (in the shader), and on the
      `Present` TextureRect so no bilinear smoothing sneaks in. Do NOT bake `source_tex` into the
      `.tscn` (a serialized `ViewportTexture` is fragile) — it is bound in code in Task 6.3.
    - After adding the scene, run a `--headless --import` pass before loading; let Godot generate the
      `.import` — do not hand-write it.
    - _Requirements: 1.1, 2.1, 7.1_

  - [ ] 6.2 Create `ps1_viewport.gd` with typed, clamped properties and `content_root()`
    - Create `game/addons/ps1_resurrect/nodes/ps1_viewport.gd` with `class_name PS1Viewport`
      extending `Control` (it is referenced by `PS1Settings.apply_to`, so it gets a `class_name`).
    - Use `@onready` references to `SubViewportA`, `SubViewportB`, `PostRect`, `Letterbox`, `Present`.
    - Add `@export var internal_resolution: Vector2i = Vector2i(320, 240)` whose setter clamps each
      component to `[1, 4096]` and resizes both SubViewports within a frame; `@export var post_enabled:
      bool = true`; `@export var letterbox_color: Color` applied to the `Letterbox` ColorRect.
    - Add `func content_root() -> Node` returning `SubViewportA`.
    - _Requirements: 1.3, 1.4, 2.3_

  - [ ] 6.3 Bind `source_tex` in `_ready()` and wire the post pass
    - In `PS1Viewport._ready()`, bind the sampler in code:
      `post_rect.material.set_shader_parameter("source_tex", sub_viewport_a.get_texture())` — never
      from the `.tscn`. Size `PostRect` to the internal resolution so the post pass runs exactly one
      fragment per internal pixel (`FRAGCOORD.xy` = internal coords).
    - _Requirements: 4.4, 7.1_

  - [ ] 6.4 Implement the nearest-upscale + aspect/letterbox present handler
    - In `ps1_viewport.gd`, add a resize-aware handler (`_process` or `_notification`) that computes
      `scale = min(window.x / internal_resolution.x, window.y / internal_resolution.y)`, sizes the
      `Present` rect to `internal_resolution * scale`, centers it, points `Present` at
      `SubViewportB.get_texture()`, and lets the `Letterbox` ColorRect fill the uncovered margins.
      Keep the handler under 40 lines; do not fetch nodes inside it (use the `@onready` refs).
    - _Requirements: 2.1, 2.2, 2.3, 2.4_

  - [ ] 6.5 Implement the bypass (`post_enabled`) contract
    - In `ps1_viewport.gd`, drive present-vs-bypass from the node's own `post_enabled` property
      (never read the editor-only global `ps1_post_enabled` getter at runtime). When FALSE: resize
      `SubViewportA` to the window size, point `Present` at A's texture full-window (no letterbox,
      no downscale), and set `SubViewportB.render_target_update_mode = DISABLED`. When TRUE: restore
      A to `internal_resolution`, set B to `ALWAYS`, run the post pass, and present B letterboxed.
    - _Requirements: 1.2, 1.5_

- [ ] 7. Build the post-process demo scene (Req 7, 8)
  - [ ] 7.1 Create `ps1_post_demo.tscn` reusing the cube content through PS1Viewport
    - Create `game/addons/ps1_resurrect/demo/ps1_post_demo.tscn` that instances `ps1_viewport.tscn`
      and parents the existing demo cube content (a camera + the subdivided textured/lit cube, as in
      `test_cube.tscn`) under `PS1Viewport.content_root()`, with post, quantize, and dither all
      active by default. Position the content so low-res blocky pixels, 32-step banding, and the
      dither grain are all observable in one frame.
    - Run a `--headless --import` pass before loading; let Godot generate the `.import`.
    - _Requirements: 7.1, 7.2, 8.1_

  - [ ] 7.2 Create `ps1_post_demo.gd` that mounts content and keeps it present on compile failure
    - Create `game/addons/ps1_resurrect/demo/ps1_post_demo.gd` (scene-local, so NO `class_name`),
      `extends Node`. Use `@onready` references to the `PS1Viewport` and the cube content. Mount the
      content unconditionally so that, if the post shader fails to compile, the error is reported and
      the 3D content stays present and diagnosable (do not free or hide it).
    - _Requirements: 7.1, 7.5, 8.1_

- [ ] 8. Checkpoint — eye-check the post look and image orientation (Req 2, 7)
  - Run `ps1_post_demo.tscn` in the editor (Compatibility renderer) and confirm, by eye: zero shader
    compile errors; low-res blocky pixels, color banding, and dither grain all visible together; the
    presented image is aspect-preserved with letterbox bars and is **not** upside down or mirrored
    (cross-viewport `ViewportTexture` sampling can introduce a Y-flip — if so, flip V in the post
    shader UV or set `flip_v`, and re-verify by eye). Ask the user if questions arise.
  - _Requirements: 2.1, 2.2, 2.3, 7.2, 7.4, 7.5_

- [ ] 9. Extend PS1Settings with the post fields and apply/apply_to (Req 6)
  - [ ] 9.1 Add the five post fields plus `internal_resolution`, extend `apply()`, add `apply_to()`
    - In `game/addons/ps1_resurrect/ps1_settings.gd`, beside the existing seven renderer-core fields
      (left untouched), add `@export var post_enabled: bool = true`, `@export var internal_resolution:
      Vector2i = Vector2i(320, 240)` (setter clamps each component `[1, 4096]`), `@export var
      quant_enabled: bool = true`, `@export var quant_levels: int = 32` (setter clamps `[2, 256]`),
      `@export var dither_enabled: bool = true`, and `@export var dither_strength: float = 1.0 / 31.0`
      (setter clamps `[0.0, 1.0]`). `dither_strength` is independent of `quant_levels` — its setter
      never recomputes it from `quant_levels`.
    - Extend `apply()` to push the five shader globals (`ps1_post_enabled`, `ps1_quant_enabled`,
      `ps1_quant_levels` cast to float, `ps1_dither_enabled`, `ps1_dither_strength`) via
      `RenderingServer.global_shader_parameter_set(...)`; keep the existing seven pushes exactly as
      they are. Do NOT push `internal_resolution` (not a global).
    - Add `func apply_to(viewport: PS1Viewport) -> void` that assigns BOTH
      `viewport.internal_resolution` and `viewport.post_enabled`, then calls `apply()`. Reference only
      `RenderingServer`, built-in types, and `PS1Viewport` (addon-internal) — no game symbols. Keep
      each setter and `apply()` under 40 lines.
    - _Requirements: 6.1, 6.2, 6.3, 6.4, 6.5, 1.4_

  - [ ]* 9.2 Edge-case test — PS1Settings post fields clamp to nearest bound
    - Add a gdUnit4 example test (e.g. `game/tests/test_ps1_post_settings.gd`) that sets
      `internal_resolution`, `quant_levels`, and `dither_strength` below min and above max and asserts
      each lands on the nearest allowed bound; also assert changing `quant_levels` leaves
      `dither_strength` unchanged (independence).
    - _Requirements: 6.4, 6.2_

  - [ ]* 9.3 Standalone-load test — PS1Settings post fields load in isolation
    - Add a test that instantiates `PS1Settings` with no game autoload or scene and asserts the post
      fields construct and expose their defaults, proving addon isolation.
    - _Requirements: 6.5_

- [ ] 10. Wire PS1Settings into the demo for live toggles (Req 6.3, 7.3)
  - [ ] 10.1 Add Input Map actions on keys 4/5/6
    - FIRST add `ps1_toggle_post`, `ps1_toggle_quant`, and `ps1_toggle_dither` to `[input]` in
      `game/project.godot`, bound to keys 4, 5, and 6 respectively (deliberately avoiding
      renderer-core's 1/2/3 so both demos coexist without input collisions). The actions MUST exist
      before any script reads them.
    - _Requirements: 6.3, 7.3_

  - [ ] 10.2 Drive the demo from a live PS1Settings and apply toggles within a frame
    - In `ps1_post_demo.gd`, add `var _settings: PS1Settings` (fresh instance) and call
      `_settings.apply_to(viewport)` in `_ready()`. In `_unhandled_input(event)`, on
      `event.is_action_pressed("ps1_toggle_post"/"ps1_toggle_quant"/"ps1_toggle_dither")` flip the
      matching `PS1Settings` boolean and call `_settings.apply_to(viewport)` so the visible change
      lands within one frame without a scene reload. Input only through the Input Map — no `KEY_*`.
    - _Requirements: 6.3, 7.3_

- [ ] 11. Checkpoint — live toggles visibly change the post pipeline
  - Run `ps1_post_demo.tscn` and confirm keys 4/5/6 flip post/quantize/dither and each change appears
    within a frame (bypass removes the low-res/banding/grain; quantize off removes banding; dither
    off reveals hard bands). Ask the user if questions arise.
  - _Requirements: 6.3, 7.3_

- [ ] 12. Headless integration / smoke checks (Req 7.4, 8.1)
  - [ ]* 12.1 Scene-load smoke check — zero shader compile errors headless
    - Add a gdUnit4 integration test (e.g. `game/tests/test_ps1_post_smoke.gd`) that loads
      `ps1_post_demo.tscn` headless and asserts the scene instantiates with no shader compilation
      errors reported.
    - _Requirements: 7.4, 8.1_

  - [ ]* 12.2 apply() smoke check — settings push the post globals without error
    - In the same integration test, construct a `PS1Settings`, change a post value, and call `apply()`
      (and `apply_to` with a `PS1Viewport` instance), asserting no error is raised. Note the
      renderer-core limit: headless `global_shader_parameter_get` read-back is unreliable, so assert
      the call runs rather than reading the value back.
    - _Requirements: 6.3_

- [ ] 13. Light documentation of the post-process additions (Req 7 traceability)
  - [ ]* 13.1 Update the addon README and kiro-usage with the post section
    - Add a post-process section to the `ps1_resurrect` README (320×240 internal resolution, 32-level
      quantization, 4×4 Bayer dither, `PS1Viewport` usage: instance the scene and parent content under
      `content_root()`, call `apply_to(viewport)`), keeping the existing subdivide/large-surface note.
      Add a `docs/kiro-usage.md` bullet disclosing this spec's additions.
    - _Requirements: documents the post-process pipeline; supports Req 7 traceability_

- [ ] 14. Final checkpoint — full suite green and post pipeline visibly working
  - Ensure the post-math property tests (Properties 1–9) and the edge-case/integration tests pass
    headless, and the demo visibly shows the low-res, banding, and dither quirks with working live
    toggles on keys 4/5/6, correctly oriented and letterboxed. Ask the user if questions arise.

## Notes

- Tasks marked with `*` are optional (tests/polish) and can be skipped for a faster MVP; core
  implementation tasks are never marked optional.
- Each task references specific requirement sub-clauses (and property numbers where relevant) for
  traceability back to `requirements.md` and `design.md`.
- The order matches the brief: prove the math headless first, then build the visible pipeline, then
  eye-check it, then add settings and live toggles. Each task builds on the previous ones and ends
  with everything wired together.
- Property tests use gdUnit4 fuzzers with `FUZZER_SEED := 42` and `FUZZER_ITERATIONS := 500`; each
  property is its own test tagged `# Feature: ps1-post-process, Property N: <text>`. Property 2 is
  enumerated exhaustively (255 cases), not fuzzed.
- The shader is the source of truth; `PS1Math.quantize`/`bayer_threshold`/`dither` and the float32
  reference use `floor(x + 0.5)` (never `round`) and stay aligned with `ps1_post.gdshader` in the
  same commit as any shader change.
- Nothing recreates or replaces the renderer-core shaders, `plugin.cfg`/`plugin.gd`, or the existing
  `PS1Math`/`PS1Settings` members; `ps1_math.gd`, `ps1_settings.gd`, and `project.godot` are
  extended only.
- GDScript rules apply throughout: static typing, functions under 40 lines, `@onready` for node
  refs, input via the Input Map, `class_name` only where referenced (`PS1Viewport` yes, demo script
  no), and all files written UTF-8 without a BOM.
- The visual look and image orientation are inherently manual eye-checks (Tasks 8, 11); headless
  tests confirm the shader compiles, the scene loads, and `apply()` runs, but cannot judge pixels or
  a cross-viewport Y-flip.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1", "2.1"] },
    { "id": 1, "tasks": ["2.2", "3.1", "6.1", "10.1", "13.1"] },
    { "id": 2, "tasks": ["4.1", "6.2", "9.1"] },
    { "id": 3, "tasks": ["4.2", "6.3", "9.2"] },
    { "id": 4, "tasks": ["4.3", "6.4", "9.3"] },
    { "id": 5, "tasks": ["4.4", "6.5"] },
    { "id": 6, "tasks": ["4.5", "7.1"] },
    { "id": 7, "tasks": ["4.6", "7.2"] },
    { "id": 8, "tasks": ["4.7", "10.2"] },
    { "id": 9, "tasks": ["4.8", "12.1"] },
    { "id": 10, "tasks": ["4.9", "12.2"] }
  ]
}
```
