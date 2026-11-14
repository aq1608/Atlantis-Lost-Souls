# Design Document: ps1-renderer-core

## Overview

This design completes the `ps1-renderer-core` feature of the PS1 Resurrect addon. The four core
PS1 GPU quirks (vertex jitter, texture warping, blocky/nearest textures, depth fog) plus Gouraud
lighting already exist and compile in shader form. What this spec adds is the *plumbing and proof*
around that shader so a beginner can actually see it work and a test suite can prove the math is
correct:

1. **`PS1Settings`** — a Godot `Resource` that holds every quirk toggle and tuning value as a
   typed, range-clamped property, and pushes those values to the global shader uniforms at runtime
   so changes are visible within one frame.
2. **Test cube scene** — a ready-made scene with one lit, textured cube that shows all four quirks
   at once and lets you toggle each one live.
3. **gdUnit4 property-based tests** — a fuzz-tested suite over `PS1Math.snap_ndc` and
   `PS1Math.fog_factor` (500+ iterations, fixed seed) that proves the pure GDScript math obeys the
   properties the shader relies on.

### What already exists (and must not be replaced)

| File | Role | Requirement coverage |
|---|---|---|
| `game/project.godot` `[shader_globals]` | Declares the 7 global uniforms and their defaults | Req 6.1 |
| `game/addons/ps1_resurrect/shaders/ps1_surface.gdshaderinc` | Shared vertex/fragment surface logic (all four quirks) | Req 1, 2, 3, 4 |
| `game/addons/ps1_resurrect/shaders/ps1_surface.gdshader` | Gouraud (vertex-lit) entry point | Req 5.1 |
| `game/addons/ps1_resurrect/shaders/ps1_surface_pixel_lit.gdshader` | Pixel-lit entry point, same include | Req 5.2 |
| `game/addons/ps1_resurrect/ps1_math.gd` | `PS1Math` pure math mirror (`snap_ndc`, `fog_factor`) | Req 1.4–1.7, 4.3–4.7, 8 |

This design treats those files as fixed. The shader is the **source of truth** for the math; the
GDScript mirror and these tests exist to validate it. When a shader formula changes, the GDScript
mirror and tests must change in the same commit (a rule carried by the `ps1-fidelity.md` steering).

### What this spec builds

| New file | Role | Requirement coverage |
|---|---|---|
| `game/addons/ps1_resurrect/ps1_settings.gd` | `PS1Settings` resource: typed settings + clamping + `apply()` | Req 6.2, 6.3, 6.4, 6.5 |
| `game/addons/ps1_resurrect/demo/test_cube.tscn` + `test_cube.gd` | Test cube scene with live toggles | Req 7.1–7.5 |
| `game/tests/test_ps1_math.gd` | gdUnit4 property-based test suite for `PS1Math` | Req 1.4–1.7, 4.3–4.7, 8 |
| `game/addons/ps1_resurrect/demo/cube_albedo.png` (≤256×256) | Cube texture for the demo | Req 7.1 |

### Known limits (documented, not fixed here)

- **No z-buffer / polygon-sorting emulation.** Real PS1 games had sorting artifacts because the
  console had no depth buffer. We intentionally keep Godot's normal depth testing. This is a
  documented known limit, not a bug (per `product.md` out-of-scope and `ps1-fidelity.md`).
- **Color banding, dithering, 320×240 output** belong to the later `ps1-post-process` spec.

### Beginner notes (plain language, read these first)

- **Global uniforms are shared by every material at once.** A "global uniform" is a shader value
  that lives at the engine level, not on one material. Every PS1 material reads the same
  `ps1_fog_near`, etc. So when `PS1Settings.apply()` writes a new value, *every* PS1 surface in the
  scene updates together on the next frame. That is exactly what makes live toggling work (Req 6.3).
- **Clip space vs NDC — the one subtlety to understand.** The shader snaps vertices in *clip space*
  (it divides `clip.xy` by `clip.w`, snaps, then multiplies back by `clip.w`). `PS1Math.snap_ndc`
  works in *NDC* — Normalized Device Coordinates — which is just `clip.xy / clip.w`. They describe
  the same grid; the shader only wraps the NDC snap in a divide-then-multiply because the GPU needs
  a clip-space position back. The tests feed NDC directly into `snap_ndc`, matching the point in the
  shader *after* the `/ clip.w`. See "Parity nuance" in Testing Strategy for why this is safe.
- **`vertex_lighting` needs Godot 4.4+.** This project is on 4.7.2, so it works. For vertex
  (Gouraud) lighting to look good, large flat surfaces should be subdivided into many triangles,
  because lighting is only computed at the corners and smeared between them. A cube has enough
  corners to show the effect, so it is fine for the test scene.

## Architecture

The feature is a one-directional data flow: a settings resource writes global uniforms, the shader
include reads them, and two shader entry points render materials. The `PS1Math` class is a separate
pure mirror used only by tests.

```mermaid
flowchart TD
    subgraph editor["Authoring / runtime"]
        settings["PS1Settings resource<br/>(typed + clamped)"]
    end

    settings -->|apply() calls<br/>RenderingServer.global_shader_parameter_set| globals

    subgraph engine["Engine-level global uniforms (project.godot [shader_globals])"]
        globals["ps1_snap_enabled, ps1_snap_resolution,<br/>ps1_affine_enabled, ps1_fog_enabled,<br/>ps1_fog_color, ps1_fog_near, ps1_fog_far"]
    end

    globals -->|global uniform reads| inc

    subgraph shaders["ps1_resurrect/shaders"]
        inc["ps1_surface.gdshaderinc<br/>vertex() + fragment()<br/>jitter | affine UV | nearest | fog"]
        gouraud["ps1_surface.gdshader<br/>render_mode vertex_lighting"]
        pixel["ps1_surface_pixel_lit.gdshader<br/>(no vertex_lighting)"]
        inc --> gouraud
        inc --> pixel
    end

    gouraud -->|ShaderMaterial| mat["Cube material(s)"]
    pixel -->|ShaderMaterial| mat
    mat --> scene["Test cube scene"]
    settings -.->|live toggle UI| scene

    subgraph tests["game/tests (headless, no GPU)"]
        math["PS1Math.snap_ndc / fog_factor<br/>pure static mirror of shader math"]
        pbt["gdUnit4 property tests<br/>500+ iters, fixed seed"]
        pbt --> math
    end

    inc -. "source of truth;<br/>mirrored by (update together)" .-> math
```

Key architectural decisions:

- **Settings → global uniforms → shader** is deliberately one-way. `PS1Settings` never reads back
  from the GPU; it is the single writer. This keeps the live-update story simple and avoids
  feedback loops (Req 6.3).
- **The shader math lives once** in the `.gdshaderinc` and is `#include`d by both entry points, so
  Gouraud and pixel-lit paths are guaranteed to agree on every non-lighting attribute (Req 5.3).
- **`PS1Math` is a parallel, independent mirror** — it does not run the shader and the shader does
  not call it. They are kept identical by discipline and proven equal by the parity tests (Req 8).
- **The addon has no game dependency.** `PS1Settings` and `PS1Math` reference only engine APIs
  (`RenderingServer`, `Resource`, math), satisfying the addon-isolation rule (Req 6.5, tech.md).

### Live-update mechanism (Req 6.3)

Godot exposes global shader parameters through `RenderingServer.global_shader_parameter_set(name, value)`.
Calling it updates the value the rendering server hands to *all* shaders that declare that
`global uniform`, and the change is picked up on the next frame the server draws. Because all PS1
materials read the same global uniforms, one `set` call changes the whole scene within one rendered
frame — no per-material loop, no material re-assignment, no scene reload. `PS1Settings.apply()` is
simply seven such `set` calls (one per uniform). This is why the design stores settings as globals
rather than per-material uniforms.

## Components and Interfaces

### Component 1: `PS1Settings` (new) — Req 6

A `Resource` subclass with `class_name PS1Settings`. Holds one typed, `@export`ed property per
global uniform, clamps on write, and pushes to the rendering server via `apply()`.

Public API:

| Member | Signature | Behavior |
|---|---|---|
| `snap_enabled` | `@export var snap_enabled: bool` | Mirrors `ps1_snap_enabled`. |
| `snap_resolution` | `@export var snap_resolution: Vector2` (setter clamps) | Mirrors `ps1_snap_resolution`; each component clamped to `[1, 4096]`. |
| `affine_enabled` | `@export var affine_enabled: bool` | Mirrors `ps1_affine_enabled`. |
| `fog_enabled` | `@export var fog_enabled: bool` | Mirrors `ps1_fog_enabled`. |
| `fog_color` | `@export var fog_color: Color` (setter clamps) | Mirrors `ps1_fog_color`; each channel clamped to `[0.0, 1.0]`. |
| `fog_near` | `@export var fog_near: float` (setter clamps) | Mirrors `ps1_fog_near`; clamped to `[0.0, 100000.0]`. |
| `fog_far` | `@export var fog_far: float` (setter clamps) | Mirrors `ps1_fog_far`; clamped to `[0.0, 100000.0]`. |
| `apply()` | `func apply() -> void` | Writes all seven clamped values to the matching global shader uniforms. |

Design points:

- **Clamping lives in property setters**, so an out-of-range value is corrected the moment it is
  assigned — from the inspector, from code, or from the demo UI (Req 6.4). Each setter is a tiny
  function (well under 40 lines) that stores the clamped value.
- **`apply()` is the only place that touches the GPU.** It calls
  `RenderingServer.global_shader_parameter_set("ps1_snap_enabled", snap_enabled)` and so on for each
  uniform. `Color` maps to the `vec4 ... : source_color` uniform directly.
- **No game symbols.** The script references only `RenderingServer` and built-in types, so it loads
  in isolation (Req 6.5). A gdUnit4 test loads it standalone to confirm.

Pseudocode (static typing, each function < 40 lines):

```gdscript
class_name PS1Settings
extends Resource
## All PS1 quirk toggles and tuning values. apply() pushes them to the global shader uniforms.

@export var snap_enabled: bool = true:
    set(value):
        snap_enabled = value

@export var snap_resolution: Vector2 = Vector2(320, 240):
    set(value):
        snap_resolution = Vector2(clampf(value.x, 1.0, 4096.0), clampf(value.y, 1.0, 4096.0))

@export var affine_enabled: bool = true
@export var fog_enabled: bool = true

@export var fog_color: Color = Color(0.03, 0.035, 0.04, 1.0):
    set(value):
        fog_color = Color(clampf(value.r, 0.0, 1.0), clampf(value.g, 0.0, 1.0),
            clampf(value.b, 0.0, 1.0), clampf(value.a, 0.0, 1.0))

@export var fog_near: float = 2.0:
    set(value):
        fog_near = clampf(value, 0.0, 100000.0)

@export var fog_far: float = 15.0:
    set(value):
        fog_far = clampf(value, 0.0, 100000.0)

func apply() -> void:
    var rs := RenderingServer
    rs.global_shader_parameter_set("ps1_snap_enabled", snap_enabled)
    rs.global_shader_parameter_set("ps1_snap_resolution", snap_resolution)
    rs.global_shader_parameter_set("ps1_affine_enabled", affine_enabled)
    rs.global_shader_parameter_set("ps1_fog_enabled", fog_enabled)
    rs.global_shader_parameter_set("ps1_fog_color", fog_color)
    rs.global_shader_parameter_set("ps1_fog_near", fog_near)
    rs.global_shader_parameter_set("ps1_fog_far", fog_far)
```

### Component 2: `PS1Math` (existing) — Req 1, 4, 8

Unchanged pure static class. Documented here so the test suite and parity relationship are explicit.

| Function | Signature | Behavior |
|---|---|---|
| `snap_ndc` | `static func snap_ndc(ndc: Vector2, resolution: Vector2) -> Vector2` | Snaps an NDC point to the pixel grid for `resolution`. |
| `fog_factor` | `static func fog_factor(depth: float, near: float, far: float) -> float` | Linear fog in `[0,1]` from `near` to `far`, denominator floored at `0.0001`. |

Both are pure: they read only their parameters and touch no node, GPU, uniform, or global state
(Req 8.3). That purity is what lets gdUnit4 run them headless and deterministically.

**Parity relationship with the shader** (the source of truth):

- `snap_ndc(ndc, res)` corresponds to the shader line
  `clip.xy = floor(clip.xy / clip.w * half_res + 0.5) / half_res * clip.w`, evaluated at the point
  where `ndc == clip.xy / clip.w`. The `* clip.w` / `/ clip.w` wrapping cancels out in NDC, so
  `snap_ndc` is exactly the inner `floor(ndc * half_res + 0.5) / half_res`.
- `fog_factor(depth, near, far)` corresponds to
  `clamp((-view_pos.z - ps1_fog_near) / max(ps1_fog_far - ps1_fog_near, 0.0001), 0.0, 1.0)`, where
  `depth == -view_pos.z` (positive view depth). `maxf(far - near, 0.0001)` mirrors the shader's
  `max(..., 0.0001)`.

### Component 3: Shader entry points and the shared include (existing) — Req 1–5

No code changes; summarized for completeness and for the uniforms table below.

- `ps1_surface.gdshaderinc` declares the global uniforms, the per-material uniforms, and the
  `vertex()`/`fragment()` logic. Guards: snap only when `ps1_snap_enabled && clip.w > 0.0`
  (Req 1.1–1.3); affine UV uses the stored `w`, and when `w <= 0` the affine path is avoided by the
  snap/transform contract (Req 2.4); nearest filtering and repeat via the sampler hint (Req 3.1);
  `alpha_cutout` discards `col.a < 0.5` (Req 3.3); fog via the clamped range (Req 4.1–4.2).
- `ps1_surface.gdshader` adds `render_mode vertex_lighting` (Req 5.1).
- `ps1_surface_pixel_lit.gdshader` is identical minus `vertex_lighting` (Req 5.2).

### Component 4: Test cube scene (new) — Req 7

`test_cube.tscn` with a small script `test_cube.gd`. Layout:

- One `MeshInstance3D` with a `BoxMesh` (subdivided faces so vertex lighting and jitter are clearly
  visible), assigned a `ShaderMaterial` using `ps1_surface.gdshader` and a ≤256×256 albedo texture
  (Req 7.1).
- A `Camera3D` and an `OmniLight3D`/`DirectionalLight3D` positioned so the cube is at a distance and
  angle where vertex jitter (wobble on edges), texture warping (UV swim across faces), nearest
  filtering (blocky texels), and depth fog (far faces fading to fog color) are all visible in one
  still frame (Req 7.2).
- `test_cube.gd` holds a `PS1Settings` instance, calls `apply()` on `_ready`, and exposes live
  toggles (keyboard actions through the Input Map, never hardcoded keys) that flip a setting and
  call `apply()` again so the change shows within one frame (Req 7.4, 6.3).
- The cube mesh is created/instanced unconditionally so that even if the material fails to compile,
  the geometry stays in the scene for diagnosis (Req 7.5).

Interface:

| Member | Signature | Behavior |
|---|---|---|
| `_settings` | `var _settings: PS1Settings` | The live settings instance driving the scene. |
| `_ready()` | `func _ready() -> void` | Builds the cube material, calls `_settings.apply()`. |
| `_unhandled_input(event)` | `func _unhandled_input(event: InputEvent) -> void` | Maps toggle actions to flipping a setting + `apply()`. |

### Component 5: gdUnit4 property test suite (new) — Req 1.4–1.7, 4, 8

`game/tests/test_ps1_math.gd` extends gdUnit4's `GdUnitTestSuite`. It uses gdUnit4 fuzzers with a
fixed seed and at least 500 iterations per property (Req 8.1). Each test is tagged with a comment in
the format `# Feature: ps1-renderer-core, Property N: <text>`. See Testing Strategy for the full
list.

## Data Models

### `PS1Settings` properties

| Property | Type | Default | Allowed range | Mirrors global uniform | Requirement |
|---|---|---|---|---|---|
| `snap_enabled` | `bool` | `true` | `true`/`false` | `ps1_snap_enabled` (bool) | 6.1, 6.2 |
| `snap_resolution` | `Vector2` | `(320, 240)` | each component `[1, 4096]` px | `ps1_snap_resolution` (vec2) | 6.2, 6.4 |
| `affine_enabled` | `bool` | `true` | `true`/`false` | `ps1_affine_enabled` (bool) | 6.1, 6.2 |
| `fog_enabled` | `bool` | `true` | `true`/`false` | `ps1_fog_enabled` (bool) | 6.1, 6.2 |
| `fog_color` | `Color` | `(0.03, 0.035, 0.04, 1)` | each channel `[0.0, 1.0]` | `ps1_fog_color` (vec4 source_color) | 6.2, 6.4 |
| `fog_near` | `float` | `2.0` | `[0.0, 100000.0]` | `ps1_fog_near` (float) | 6.2, 6.4 |
| `fog_far` | `float` | `15.0` | `[0.0, 100000.0]` | `ps1_fog_far` (float) | 6.2, 6.4 |

Defaults intentionally match the `[shader_globals]` values already in `project.godot`, so a fresh
`PS1Settings` plus `apply()` reproduces the project's starting look exactly.

### Global shader uniforms (existing, read-only reference)

| Uniform | Shader type | Written by |
|---|---|---|
| `ps1_snap_enabled` | `bool` | `PS1Settings.apply()` |
| `ps1_snap_resolution` | `vec2` | `PS1Settings.apply()` |
| `ps1_affine_enabled` | `bool` | `PS1Settings.apply()` |
| `ps1_fog_enabled` | `bool` | `PS1Settings.apply()` |
| `ps1_fog_color` | `vec4 : source_color` | `PS1Settings.apply()` |
| `ps1_fog_near` | `float` | `PS1Settings.apply()` |
| `ps1_fog_far` | `float` | `PS1Settings.apply()` |

### Per-material uniforms (existing, scene-authored)

| Uniform | Shader type | Used by |
|---|---|---|
| `albedo_texture` | `sampler2D : source_color, filter_nearest, repeat_enable` | cube material (Req 3.1) |
| `albedo_color` | `vec4 : source_color` | cube material |
| `uv_scale` | `vec2` | cube material (Req 2.3) |
| `uv_offset` | `vec2` | cube material (Req 2.3) |
| `use_vertex_color` | `bool` | optional per material |
| `alpha_cutout` | `bool` | cutout materials (Req 3.3) |

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a
system — essentially, a formal statement about what the system should do. Properties serve as the
bridge between human-readable specifications and machine-verifiable correctness guarantees.*

These properties are the property-based-testing targets drawn from Requirements 1, 4, and 8. They
are stated over `PS1Math`, the pure mirror of the shader math. Because the shader is the source of
truth, the two parity properties (P1, P7) anchor the GDScript to the shader formula, and the
remaining properties pin down the behavior the shader relies on. Property reflection was applied to
remove overlapping criteria (e.g. the grid-membership criteria 1.5 and 8.4 collapse into P2; the
fog-range criteria 4.3, 4.7, 8.5 collapse into P4).

### Property 1: Snap parity with the shader

*For any* NDC position and *any* resolution whose components are both greater than `0.0`,
`PS1Math.snap_ndc(ndc, resolution)` SHALL return a value within an absolute tolerance of `1.0e-6`
per component of the shader's inner snap formula `floor(ndc * (resolution * 0.5) + 0.5) / (resolution * 0.5)`
evaluated at the same `ndc` **in single precision (float32)** to mirror the shader, where
`ndc = clip.xy / clip.w`. The test MUST coerce the reference computation to float32 (compute the
reference and round it through a 32-bit float representation) so the comparison is precision-matched
with the shader. A direct double-vs-float32 comparison is NOT valid: because the shader runs in
32-bit float while GDScript `float` is 64-bit double, the two can round the snap formula to
different grid cells near a cell boundary and diverge by up to a full grid cell (~2.8e-3, worse at
coarse resolutions).

**Validates: Requirements 1.1, 1.4, 8.1**

### Property 2: Snap result lies on the pixel grid

*For any* NDC position and *any* resolution whose components are both greater than `0.0`, each
component of `PS1Math.snap_ndc(ndc, resolution)` multiplied by its corresponding half-resolution
component (`resolution * 0.5`) SHALL equal an integer within an absolute tolerance of `1.0e-3`. The
tolerance is `1.0e-3` (not `1.0e-6`) so the property holds in either precision: reconstructing an
on-grid value (`snapped * half_res` back to an integer) has a worst-case error of ~2.4e-4 in float32
versus ~4.5e-13 in float64, and `1.0e-3` safely covers the float32 case.

**Validates: Requirements 1.5, 8.4**

### Property 3: Snap is idempotent

*For any* NDC position and *any* resolution whose components are both greater than `0.0`, applying
`PS1Math.snap_ndc` a second time to its own result SHALL return a value within an absolute tolerance
of `1.0e-4` per component of the first result (snapping twice equals snapping once). Idempotence
holds because re-snapping an already-on-grid value is stable: the second snap maps the value back to
the same grid cell it already occupies.

**Validates: Requirements 1.6, 8.4**

### Property 4: Fog factor stays in range

*For any* depth, near distance, and far distance — *including* degenerate cases where
`far <= near` — `PS1Math.fog_factor(depth, near, far)` SHALL return a value within the inclusive
range `[0.0, 1.0]` without raising a division error.

**Validates: Requirements 4.3, 4.7, 8.5**

### Property 5: Fog factor is monotonic in depth

*For any* two depths `d1` and `d2` with `d1 <= d2` evaluated at the same near and far distances,
`PS1Math.fog_factor(d1, near, far)` SHALL be less than or equal to
`PS1Math.fog_factor(d2, near, far)`.

**Validates: Requirements 4.4**

### Property 6: Fog factor endpoints

*For any* near and far distances with `near < far`, `PS1Math.fog_factor(depth, near, far)` SHALL
return `0.0` for every depth at or before `near`, and SHALL return `1.0` for every depth at or
beyond `far`.

**Validates: Requirements 4.5**

### Property 7: Fog parity with the shader

*For any* depth, near distance, and far distance, `PS1Math.fog_factor(depth, near, far)` SHALL
return a value within an absolute tolerance of `0.001` of the shader's fog computation
`clamp((depth - near) / max(far - near, 0.0001), 0.0, 1.0)` for the same inputs, where
`depth = -view_pos.z`.

**Validates: Requirements 4.6, 8.1**

### Property 8: PS1Math functions are pure and deterministic

*For any* input, evaluating `PS1Math.snap_ndc` or `PS1Math.fog_factor` repeatedly with the same
arguments SHALL return bit-identical results, depending on no scene node, GPU resource, global
uniform, or external mutable state.

**Validates: Requirements 8.3**

## Error Handling

| Condition | Where | Handling | Requirement |
|---|---|---|---|
| Vertex `clip.w <= 0.0` (behind camera / at eye plane) | shader `vertex()` | Snap is guarded by `clip.w > 0.0`; the position passes through unchanged, so no divide-by-non-positive-`w` occurs in the jitter path. The affine UV path stores `w` and the perspective-correct branch avoids the division when appropriate. | 1.3, 2.4 |
| `snap_ndc` resolution component `<= 0.0` | `PS1Math.snap_ndc` | **Design gap to close:** the current `snap_ndc` divides by `half_res` and would divide by zero / produce `inf` for a non-positive component. Req 1.7 requires pass-through. The implementation task must add a guard: if `resolution.x <= 0.0 or resolution.y <= 0.0`, return `ndc` unchanged. Property 2's generator restricts to positive resolutions; a dedicated edge-case test feeds non-positive resolutions and asserts pass-through. | 1.7 |
| `far <= near` (degenerate or inverted fog range) | `PS1Math.fog_factor` and shader | Denominator floored at `0.0001` via `maxf`/`max`, then `clamp` keeps the result in `[0,1]`. No division error. Covered by Property 4's generator including degenerate ranges. | 4.7 |
| Albedo texture larger than 256×256 | material authoring / import | The demo ships a ≤256×256 texture. For arbitrary textures, the down-size-or-reject behavior (Req 3.2, 3.4) is an import/authoring concern: configure the texture import to limit size, or reject and surface an error naming the texture. Not part of the pure-math suite; verified by an example/integration check. | 3.2, 3.4 |
| Setting assigned out of range | `PS1Settings` setters | Each numeric setter clamps to the nearest allowed bound before store, so `apply()` never writes an out-of-range value. | 6.4 |
| Shader load on Godot < 4.4 | engine / shader load | `vertex_lighting` is unsupported before 4.4, so the Gouraud shader fails to load with an engine error rather than silently falling back to per-pixel lighting. Project is 4.7.2, so this is a documented guard, not an active path. | 5.4 |
| PS1 surface material fails to compile in the scene | test cube scene | The cube geometry is instanced unconditionally and the compile error is reported, leaving the scene diagnosable. | 7.5 |

## Testing Strategy

### Dual approach

- **Property-based tests** (the primary suite) cover the universal math properties P1–P8 over many
  generated inputs. These are the heart of Requirement 8.
- **Example / edge-case unit tests** cover specific behaviors that are not universal: the
  `snap_ndc` non-positive-resolution guard (Req 1.7), `PS1Settings` clamping at exact bounds
  (Req 6.4), and `PS1Settings` standalone load (Req 6.5).
- **Integration / smoke checks** cover GPU-side and engine behavior that is not pure math: shader
  compiles with zero errors when the test cube scene loads (Req 7.3), live toggle changes the
  result within a frame (Req 6.3, 7.4), and the four quirks are observable in one frame (Req 7.2,
  manual visual confirmation).

### Tooling and configuration (Req 8.1, tech.md, testing.md)

- **Framework:** gdUnit4 (already the project's test framework; do not hand-roll PBT).
- **Fuzzers:** use gdUnit4's built-in fuzzers for input generation.
- **Iterations:** at least **500** iterations per property test (`fuzzer_iterations = 500` or more).
- **Seed:** a **fixed seed** so runs are reproducible and a divergence is replayable
  (`fuzzer_seed = <constant>`).
- **Headless:** the suite runs under `godot --headless`; `PS1Math` touches no GPU, so this is
  deterministic (Req 8.3).
- **Tagging:** every property test carries a comment
  `# Feature: ps1-renderer-core, Property N: <property text>` linking it back to this document.
- **One property, one test:** each of P1–P8 is implemented by a single property-based test.

### Reference formulas used by the parity tests (P1, P7)

The parity tests compare `PS1Math` against an in-test reference that re-states the shader formula
exactly (the shader being the source of truth):

- Snap reference: `floor(ndc * (resolution * 0.5) + 0.5) / (resolution * 0.5)` per component,
  **computed in single precision (float32) to match the shader**. The test must coerce the
  reference through a 32-bit float representation before comparing; it must NOT compare GDScript's
  64-bit double output directly against a double-precision reference when claiming shader parity.
- Fog reference: `clamp((depth - near) / max(far - near, 0.0001), 0.0, 1.0)`.

**Precision boundary (why the snap reference must be float32):** the shader runs on the GPU in
**32-bit float**, while a GDScript `float` is a **64-bit double**. The snap formula
`floor(ndc * half_res + 0.5) / half_res` rounds a point to the nearest grid cell. Near a cell
boundary, float32 and float64 can round to *different* cells, so comparing the GDScript double
output directly against the float32 shader output can disagree by **up to a whole grid cell**
(~2.8e-3, worse at coarse resolutions). To get a meaningful parity comparison, the Property 1 test
mirrors the shader's precision: it evaluates the reference in float32 and compares within `1.0e-6`.
Property 2's on-grid check uses the looser `1.0e-3` tolerance for the same reason — reconstructing
an on-grid value in float32 carries ~2.4e-4 of error versus ~4.5e-13 in float64.

**Parity nuance (clip space vs NDC):** the shader snaps in clip space (`clip.xy / clip.w`, snap,
`* clip.w`); `snap_ndc` works directly on NDC. Since `ndc = clip.xy / clip.w`, the `/w` and `*w`
cancel and the two are algebraically identical — so the tests feed NDC into `snap_ndc` and compare
against the NDC-space reference (evaluated in float32, per the precision boundary above), which is
the mathematically faithful comparison. There is no editor-in-the-loop GPU readback here, so
**parity is enforced by keeping the GDScript formula structurally identical to the shader, mirroring
the shader's float32 precision in the reference, and testing the GDScript exhaustively**; the shader
is the source of truth and both are updated together in the same commit (steering rule in
`ps1-fidelity.md`).

### Generator ranges

| Property | Generated inputs | Notes |
|---|---|---|
| P1, P2, P3 | `ndc` components in roughly `[-2, 2]`; `resolution` components in `[1, 4096]` | Positive resolution only; spans typical and extreme grids. |
| P4 | `depth`, `near`, `far` across wide float ranges **including** `far <= near` | Degenerate range exercises the `0.0001` floor. |
| P5 | `near`, `far`, and two ordered depths `d1 <= d2` | Metamorphic pair from the same generator. |
| P6 | `near < far`, depths sampled at/below `near` and at/above `far` | Endpoint boundary. |
| P7 | `depth`, `near`, `far` across wide float ranges | Compared to shader fog reference within `0.001`. |
| P8 | same generators as above | Call twice, assert identical. |

### Edge-case / example tests (not property-based)

- `snap_ndc` with a zero or negative resolution component returns the input unchanged (Req 1.7) —
  depends on the guard added per Error Handling.
- `PS1Settings` clamps `snap_resolution`, `fog_color`, `fog_near`, `fog_far` to nearest bound when
  set below min and above max (Req 6.4).
- `PS1Settings` instantiates standalone with no game symbols loaded (Req 6.5).

### Scene / integration checks

- Load `test_cube.tscn` headless and assert zero shader compilation errors (Req 7.3).
- Toggle a setting via `PS1Settings` + `apply()` and confirm the global uniform changed (Req 6.3).
- Manual/visual confirmation that vertex jitter, texture warping, nearest filtering, and depth fog
  are simultaneously visible in a single still frame (Req 7.2).

## Requirement-to-design traceability

| Requirement | Design coverage |
|---|---|
| 1 Vertex jitter | Shader include `vertex()` snap (existing); `PS1Math.snap_ndc`; Properties 1–3; Error Handling (w≤0 guard, resolution guard) |
| 2 Texture warping | Shader include affine UV path (existing); uniforms table; Error Handling (w≤0) |
| 3 Blocky textures | Sampler `filter_nearest` hint + `alpha_cutout` (existing); Error Handling (texture size reject) |
| 4 Depth fog | Shader include fog (existing); `PS1Math.fog_factor`; Properties 4–7 |
| 5 Gouraud lighting | Two shader entry points + shared include (existing); Error Handling (Godot <4.4 guard) |
| 6 Live-tunable settings | `PS1Settings` component + Data Models + live-update mechanism; clamping Error Handling |
| 7 Test cube scene | Test cube scene component; scene/integration checks |
| 8 Shader–math parity | `PS1Math` parity relationship; Properties 1 & 7; Testing Strategy (fixed seed, 500+, headless, tagging) |
