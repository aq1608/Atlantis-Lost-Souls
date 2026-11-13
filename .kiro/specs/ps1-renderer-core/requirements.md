# Requirements Document

## Introduction

The `ps1-renderer-core` feature is the foundation of the PS1 Resurrect addon. It recreates the four core visual quirks of the original PlayStation 1 GPU on 3D surfaces rendered through Godot 4's Compatibility renderer: vertex jitter, texture warping, blocky (unfiltered) textures, and depth fog. It also keeps the existing per-vertex (Gouraud) lighting default.

The goal of this spec is a working, visible proof: a test cube scene that shows all four core quirks on screen, with each quirk toggleable live while the game runs. The shader math that produces these quirks is mirrored by pure GDScript functions in `PS1Math` so the math can be tested with gdUnit4 property-based tests without running the GPU.

This spec builds on existing files and MUST NOT replace them:
- `game/project.godot` — defines the global shader uniforms under `[shader_globals]`.
- `game/addons/ps1_resurrect/shaders/ps1_surface.gdshaderinc` — shared surface vertex/fragment logic.
- `game/addons/ps1_resurrect/shaders/ps1_surface.gdshader` — Gouraud (vertex-lit) default material.
- `game/addons/ps1_resurrect/shaders/ps1_surface_pixel_lit.gdshader` — per-vertex lighting disabled variant.
- `game/addons/ps1_resurrect/ps1_math.gd` — `PS1Math`, the pure GDScript mirror of the shader math (`snap_ndc`, `fog_factor`).

Out of scope for this spec (handled later or documented as a known limit):
- Missing z-buffer / polygon sorting — documented as a known PS1 limit, not recreated.
- Color banding, dithering, and low-resolution (320x240) output — belong to the later `ps1-post-process` spec.

## Glossary

- **PS1_Renderer**: The collection of shaders, global uniforms, settings resource, and math functions in the `ps1_resurrect` addon that recreate PS1 GPU behavior on 3D surfaces.
- **PS1Math**: The pure, static GDScript class in `ps1_math.gd` that mirrors the shader math so it can be tested without the GPU.
- **PS1Settings**: A Godot `Resource` that holds every quirk toggle and tuning value and writes them to the global shader uniforms at runtime.
- **Surface_Shader**: The shared surface logic in `ps1_surface.gdshaderinc`, used by both the Gouraud and pixel-lit shader entry points.
- **Test_Cube_Scene**: A Godot scene containing a single lit, textured cube that uses the PS1 surface material and demonstrates all four core quirks.
- **Vertex_Jitter**: The quirk where clip-space vertex positions are snapped to a pixel grid, recreating the PS1 GTE's fixed-point math with no subpixel precision.
- **Texture_Warping**: The quirk where texture coordinates are mapped affinely (UV multiplied by clip-space w in the vertex stage, divided in the fragment stage) instead of with perspective correction.
- **Nearest_Filtering**: Texture sampling with no bilinear filtering and no mipmaps, recreating the PS1's blocky textures.
- **Depth_Fog**: Linear fading of surface color toward a far fog color based on view depth, recreating PS1 depth cueing.
- **Gouraud_Lighting**: Lighting computed per vertex and interpolated across the surface, using Godot's `vertex_lighting` render mode.
- **Snap_Resolution**: The pixel-grid resolution (a `vec2`) that vertex positions are snapped to, exposed as `ps1_snap_resolution`.
- **Fog_Factor**: A value in the range `[0, 1]` where `0` means no fog (at or before the near distance) and `1` means fully faded to the fog color (at or beyond the far distance).
- **NDC**: Normalized device coordinates — clip-space coordinates divided by the clip-space `w` component.

## Requirements

### Requirement 1: Vertex jitter (pixel-grid snapping)

**User Story:** As a developer using the addon, I want 3D model vertices to jitter like they did on the PS1, so that my game has the authentic wobbly PS1 look.

#### Acceptance Criteria

1. WHERE `ps1_snap_enabled` is true AND a vertex clip-space `w` component is greater than `0.0`, THE PS1_Renderer SHALL snap that vertex clip-space position, before rasterization, to the nearest point on the NDC pixel grid whose cell width equals `2.0 / ps1_snap_resolution.x` and cell height equals `2.0 / ps1_snap_resolution.y`.
2. WHERE `ps1_snap_enabled` is false, THE PS1_Renderer SHALL pass each vertex clip-space position through unchanged, producing a result bit-identical to the input clip-space position.
3. IF a vertex clip-space `w` component is less than or equal to `0.0`, THEN THE PS1_Renderer SHALL pass that vertex clip-space position through unchanged, producing a result bit-identical to the input clip-space position.
4. WHEN `snap_ndc` receives an NDC position and a Snap_Resolution whose components are both greater than `0.0`, THE PS1Math `snap_ndc` function SHALL return a position identical, within an absolute tolerance of `1.0e-6` per component, to a reference snap formula evaluated in single-precision (32-bit float) to mirror the Surface_Shader, where parity is verified by computing that single-precision reference for the same NDC input and Snap_Resolution rather than by comparing the double-precision GDScript output directly against the single-precision shader output.
5. WHEN `snap_ndc` receives an NDC position and a Snap_Resolution whose components are both greater than `0.0`, THE PS1Math `snap_ndc` function SHALL return a position lying on the NDC pixel grid, such that each returned component multiplied by its corresponding half-resolution component equals an integer within an absolute tolerance of `1.0e-3`, a tolerance that holds whether the function is evaluated in single or double precision.
6. WHEN `snap_ndc` is applied to a position already lying on the NDC pixel grid for a given Snap_Resolution, THE PS1Math `snap_ndc` function SHALL return a position identical, within an absolute tolerance of `1.0e-6` per component, to that input position, so that a second application of `snap_ndc` yields the same result as the first.
7. IF `snap_ndc` receives a Snap_Resolution with either component less than or equal to `0.0`, THEN THE PS1Math `snap_ndc` function SHALL pass the NDC position through unchanged, producing a result bit-identical to the input NDC position.

### Requirement 2: Texture warping (affine mapping)

**User Story:** As a developer using the addon, I want textures to warp across polygons like on the PS1, so that surfaces swim and distort the way players remember.

#### Acceptance Criteria

1. WHERE `ps1_affine_enabled` is true, THE PS1_Renderer SHALL compute fragment texture coordinates using affine mapping by multiplying the texture coordinates by the clip-space `w` in the vertex stage, passing both the product and `w` to the fragment stage, and dividing the product by the stored `w` in the fragment stage.
2. WHERE `ps1_affine_enabled` is false, THE PS1_Renderer SHALL compute fragment texture coordinates using perspective-correct interpolation with no affine division.
3. THE Surface_Shader SHALL apply `uv_scale` as a multiplier and `uv_offset` as an additive offset to the texture coordinates, producing identical pre-interpolation coordinates in both the affine and perspective-correct paths.
4. IF a vertex clip-space `w` component is less than or equal to `0.0`, THEN THE PS1_Renderer SHALL compute that fragment's texture coordinates without affine division so that no division by a non-positive `w` occurs.

### Requirement 3: Blocky textures (nearest filtering, no mipmaps)

**User Story:** As a developer using the addon, I want textures to look sharp and blocky instead of smooth, so that my game matches the low-resolution PS1 texture style.

#### Acceptance Criteria

1. WHEN sampling the albedo texture, THE PS1_Renderer SHALL use Nearest_Filtering with no interpolation between adjacent texels and with mipmaps disabled so that no mip level is selected regardless of surface distance or orientation.
2. WHEN an albedo texture larger than 256 by 256 pixels is supplied, THE PS1_Renderer SHALL down-size it so that the albedo texture sampled at render time is at most 256 pixels wide and at most 256 pixels tall.
3. WHERE `alpha_cutout` is true for a material, THE PS1_Renderer SHALL discard any fragment whose sampled alpha value is strictly less than 0.5 so that the fragment is not rendered, and SHALL render fragments whose sampled alpha value is greater than or equal to 0.5.
4. IF an albedo texture larger than 256 by 256 pixels cannot be down-sized, THEN THE PS1_Renderer SHALL reject the texture, SHALL not apply it to the material, and SHALL produce an error indication identifying the rejected texture.

### Requirement 4: Depth fog (depth cueing)

**User Story:** As a developer using the addon, I want distant surfaces to fade into a fog color, so that the limited draw distance of the PS1 becomes part of the game's atmosphere.

#### Acceptance Criteria

1. WHERE `ps1_fog_enabled` is true, THE PS1_Renderer SHALL blend each surface color toward `ps1_fog_color` by the Fog_Factor computed from view-space depth, `ps1_fog_near`, and `ps1_fog_far`, where a Fog_Factor of `0.0` leaves the surface color unmodified and a Fog_Factor of `1.0` produces the full `ps1_fog_color`.
2. WHERE `ps1_fog_enabled` is false, THE PS1_Renderer SHALL render each surface color unmodified with no fog color contribution, equivalent to a Fog_Factor of `0.0`.
3. WHEN `fog_factor` receives a depth, a near distance, and a far distance, THE PS1Math `fog_factor` function SHALL return a value within the range `[0.0, 1.0]`.
4. WHEN `fog_factor` receives two depths at the same near and far distances where the first depth is less than or equal to the second depth, THE PS1Math `fog_factor` function SHALL return a value for the first depth that is less than or equal to the value returned for the second depth.
5. WHEN `fog_factor` receives a depth at or before the near distance, THE PS1Math `fog_factor` function SHALL return `0.0`, and WHEN `fog_factor` receives a depth at or beyond the far distance, THE PS1Math `fog_factor` function SHALL return `1.0`.
6. WHEN `fog_factor` receives a depth, near, and far input, THE PS1Math `fog_factor` function SHALL return a value within an absolute tolerance of `0.001` of the Surface_Shader fog computation for the same inputs.
7. IF `ps1_fog_far` is less than or equal to `ps1_fog_near`, THEN THE PS1Math `fog_factor` function SHALL compute the Fog_Factor using a denominator floored at `0.0001` and SHALL return a value within the range `[0.0, 1.0]` without raising a division error.

### Requirement 5: Gouraud (per-vertex) lighting

**User Story:** As a developer using the addon, I want lighting computed per vertex by default, so that surfaces have the flat, faceted shading of PS1 games.

#### Acceptance Criteria

1. THE Surface_Shader Gouraud entry point SHALL compute Gouraud_Lighting per vertex by declaring the `vertex_lighting` render mode as the default surface shader.
2. THE PS1_Renderer SHALL provide a pixel-lit Surface_Shader entry point that includes the same shared surface logic as the Gouraud entry point but omits the `vertex_lighting` render mode.
3. THE PS1_Renderer SHALL define the vertex-transform, texture-sampling, affine-UV, alpha-cutout, and fog logic exactly once in a shared include so that the Gouraud and pixel-lit entry points produce identical output for all non-lighting surface attributes given identical inputs.
4. IF the Surface_Shader Gouraud entry point is loaded under a Godot engine version earlier than 4.4, THEN THE PS1_Renderer SHALL report a shader load failure indicating the `vertex_lighting` render mode is unsupported, and SHALL NOT silently fall back to per-pixel lighting.

### Requirement 6: Live-tunable quirk settings

**User Story:** As a beginner developer, I want to turn each quirk on or off and tune it while the game runs, so that I can see exactly what each effect does without restarting.

#### Acceptance Criteria

1. THE PS1_Renderer SHALL expose each quirk toggle and tuning value as a global shader uniform: `ps1_snap_enabled`, `ps1_snap_resolution`, `ps1_affine_enabled`, `ps1_fog_enabled`, `ps1_fog_color`, `ps1_fog_near`, and `ps1_fog_far`.
2. THE PS1Settings resource SHALL hold a typed value for each quirk toggle and tuning value in criterion 6.1: booleans for the enable toggles; a `ps1_snap_resolution` with each component in the range `[1, 4096]` pixels; a `ps1_fog_color` with each channel in the range `[0.0, 1.0]`; and `ps1_fog_near` and `ps1_fog_far` each in the range `[0.0, 100000.0]`.
3. WHEN a PS1Settings value is changed at runtime, THE PS1_Renderer SHALL update the matching global shader uniform within 1 rendered frame so that the visible result changes without restarting the game.
4. IF a PS1Settings value is set outside its allowed range, THEN THE PS1_Renderer SHALL clamp the value to its nearest allowed bound before writing the matching global shader uniform.
5. THE PS1Settings resource SHALL load and instantiate in isolation with no symbol defined outside the `ps1_resurrect` addon.

### Requirement 7: Test cube demonstration scene

**User Story:** As a beginner developer, I want a ready-made scene showing a cube with all four core quirks, so that I can confirm the renderer works and learn by example.

#### Acceptance Criteria

1. THE Test_Cube_Scene SHALL display exactly one textured, lit cube rendered with the PS1 surface material, where the cube texture is at most 256 by 256 pixels.
2. THE Test_Cube_Scene SHALL position the cube and camera so that, in a single rendered frame without moving the camera, Vertex_Jitter, Texture_Warping, Nearest_Filtering, and Depth_Fog are all simultaneously observable.
3. WHEN the Test_Cube_Scene is loaded and run in the Compatibility renderer, THE PS1_Renderer SHALL render the cube with zero shader compilation errors reported.
4. WHEN a quirk toggle is changed while the Test_Cube_Scene is running, THE Test_Cube_Scene SHALL apply the corresponding visual change within 1 rendered frame without requiring a scene reload.
5. IF the PS1 surface material fails to compile when the Test_Cube_Scene is loaded, THEN THE PS1_Renderer SHALL report the compilation error and leave the cube geometry present in the scene so the failure is diagnosable.

### Requirement 8: Shader and math parity

**User Story:** As a developer who relies on tests, I want the shader math and the GDScript math to always agree, so that property tests on the GDScript functions prove the shader behaves correctly.

#### Acceptance Criteria

1. WHEN `snap_ndc` and `fog_factor` in PS1Math are evaluated over at least 500 gdUnit4 fuzzer iterations with a fixed seed, THE PS1Math SHALL produce, for every iteration, a result within an absolute tolerance of `0.0001` of the Surface_Shader output for Vertex_Jitter and Depth_Fog given identical inputs.
2. IF any of the 500-plus fixed-seed parity iterations exceeds the `0.0001` tolerance, THEN THE PS1_Renderer SHALL cause the parity test suite to fail with a report indicating which function and input diverged.
3. THE PS1Math functions SHALL be pure static functions that read only their declared parameters and depend on no scene node, GPU resource, global uniform, or external mutable state, so that they return identical outputs for identical inputs under gdUnit4 in headless mode.
4. WHEN `snap_ndc` is applied to any input position and resolution, THE PS1Math SHALL return a point lying on the pixel grid for that resolution, and applying `snap_ndc` a second time to that result SHALL return a value within `0.0001` of the first result.
5. WHEN `fog_factor` is evaluated for any depth, near distance, and far distance, THE PS1Math SHALL return a value in the range `[0.0, 1.0]` inclusive.
