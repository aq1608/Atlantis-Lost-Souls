# Requirements Document

## Introduction

The `ps1-post-process` feature is the second spec of the PS1 Resurrect addon for the Kiroween 2026 project *Atlantis: Lost Souls*. Where the completed `ps1-renderer-core` spec recreated PS1 quirks on individual 3D surfaces (vertex jitter, texture warping, blocky textures, depth fog, Gouraud lighting), this spec adds the **full-screen post-process pass** that recreates three quirks the real hardware applied to the whole framebuffer:

- **Low resolution.** The PS1 commonly output 320x240. The 3D scene is rendered into a small off-screen buffer at that size, then scaled up to fill the window with no smoothing, so you see big chunky pixels. *Why it matters:* resolution is the single most recognizable part of the PS1 look, and rendering small also keeps the game fast.
- **Color banding (15-bit color).** The PS1 stored only 5 bits per color channel, so each channel had 32 possible brightness levels instead of 256. We reproduce this by snapping each channel to the nearest of 32 evenly spaced levels in the post pass. *Why it matters:* it gives smooth gradients that characteristic stepped, posterized look.
- **Dithering.** To hide the banding, the PS1 nudged each pixel up or down by a tiny, repeating pattern (an ordered dither) *before* reducing the color depth. We use the classic 4x4 Bayer pattern. *Why it matters:* dithering trades flat bands for a fine checker-like texture the eye blends together, which is why PS1 gradients look grainy rather than striped.

**Builds on (MUST NOT replace):** the existing `ps1_resurrect` addon. The per-surface shaders (`ps1_surface.gdshaderinc`, `ps1_surface.gdshader`, `ps1_surface_pixel_lit.gdshader`), `ps1_math.gd` (`PS1Math` with `snap_ndc` and `fog_factor`), `ps1_settings.gd` (`PS1Settings`), `plugin.cfg`/`plugin.gd`, the demo/test cube scene, and `README.md` all stay. This spec **adds** a new post shader (`shaders/ps1_post.gdshader`), a new `PS1Viewport` node/scene under `nodes/`, new `PS1Math` functions (`quantize`, `bayer_threshold`/`dither`), and new `PS1Settings` fields. The project keeps using the gl_compatibility (Compatibility) renderer and its existing `[shader_globals]`.

**Done when:** 320x240 internal output with 15-bit color quantization and 4x4 Bayer dithering is visibly working, upscaled to the window with nearest filtering, every post quirk toggleable live, and the new `PS1Math` functions pass gdUnit4 property tests.

**Out of scope (handled elsewhere or documented as a known limit):**
- The per-surface quirks from `ps1-renderer-core` (already complete). This spec does not re-implement them.
- Missing z-buffer / polygon sorting — a known PS1 limit documented in `ps1-renderer-core`, not addressed here.
- Actual web export packaging and hosting — belongs to the later `web-export` spec. This spec only requires that the post pass *stay compatible* with that target.
- Temporal effects (motion blur, frame blending, interlacing).
- Separate 5-bit-per-channel bit-packing. "15-bit color" is defined for this spec solely as **32 evenly spaced levels per channel**; that is the testable definition and no bit-level packing is required.

## Glossary

- **Post_Pipeline**: The full-screen post-process subsystem added by this spec: a `PS1Viewport` wrapping a `SubViewport`, the `Post_Shader`, the extended `PS1Math` and `PS1Settings`, and the global uniforms that drive them. Also referred to as `PS1_PostProcess`.
- **PS1Viewport**: The new Godot node and scene in `game/addons/ps1_resurrect/nodes/` that owns an internal `SubViewport`, renders the 3D scene into it at the Internal_Resolution, and presents the result scaled to the window using Nearest_Upscale.
- **SubViewport**: The off-screen Godot render target sized at the Internal_Resolution into which the 3D scene is drawn before post-processing and upscaling.
- **Post_Shader**: The new full-screen fragment shader `game/addons/ps1_resurrect/shaders/ps1_post.gdshader` that reads the SubViewport image and applies Dither then Quantize.
- **PS1Math**: The existing pure, static GDScript class in `ps1_math.gd`, extended by this spec with `quantize` and Bayer dither functions that mirror the Post_Shader math so it can be tested without the GPU.
- **PS1Settings**: The existing `Resource` holding quirk toggles and tuning values, extended by this spec with the post-process fields and writing them to the global shader uniforms at runtime.
- **Internal_Resolution**: The pixel size (a `vec2i`, default `320` by `240`) of the SubViewport, i.e. the resolution the 3D scene is actually rendered at before upscaling.
- **Quantization_Levels**: The number of evenly spaced brightness steps each color channel is reduced to (default `32`, the PS1 15-bit value), exposed as `ps1_quant_levels`.
- **Quantize**: The operation that maps a continuous channel value in `[0.0, 1.0]` to the nearest of Quantization_Levels evenly spaced levels, recreating color banding.
- **Bayer_Matrix**: The classic 4x4 ordered-dither matrix holding the integers `0..15` in the standard 4x4 Bayer arrangement, used to derive per-pixel dither thresholds.
- **Dither**: The operation that offsets a channel value by a small amount derived from the Bayer_Matrix threshold at the pixel's position, applied before Quantize to hide banding.
- **Nearest_Upscale**: Scaling the Internal_Resolution image up to the window size using nearest-neighbor sampling (no bilinear smoothing), producing hard, blocky pixels.
- **Dither_Strength**: A tuning value (default equal to one quantization step) controlling how far Dither may offset a channel before Quantize.
- **Window_Size**: The size in pixels of the on-screen rendering area the upscaled image is presented into.

## Requirements

### Requirement 1: Low-resolution SubViewport rendering

**User Story:** As a beginner developer, I want the 3D scene rendered into a small 320x240 buffer, so that my game has the chunky low-resolution look of a PS1 and runs fast.

#### Acceptance Criteria

1. THE PS1Viewport SHALL render the 3D scene into a SubViewport whose size equals the Internal_Resolution, defaulting to `320` pixels wide and `240` pixels tall.
2. WHERE `ps1_post_enabled` is true, THE Post_Pipeline SHALL present the window image from the SubViewport contents rather than from a direct full-window render of the 3D scene.
3. WHEN the Internal_Resolution is changed at runtime to a size whose width and height are each in the range `[1, 4096]` pixels, THE PS1Viewport SHALL resize the SubViewport to the new Internal_Resolution within 1 rendered frame so the change is visible without restarting the game.
4. IF an Internal_Resolution component is set outside the range `[1, 4096]` pixels, THEN THE Post_Pipeline SHALL clamp that component to its nearest allowed bound before applying the Internal_Resolution to the SubViewport.
5. WHERE `ps1_post_enabled` is false, THE Post_Pipeline SHALL present the 3D scene at the Window_Size with no Internal_Resolution downscaling, Dither, or Quantize applied.

### Requirement 2: Nearest-filter upscale to the window

**User Story:** As a developer using the addon, I want the small render scaled up with hard pixels instead of blur, so that the low-resolution image looks crisp and authentically blocky.

#### Acceptance Criteria

1. WHEN the SubViewport image is presented to the window, THE Post_Pipeline SHALL scale it from the Internal_Resolution to the presentation size using Nearest_Upscale with no bilinear or trilinear filtering applied.
2. THE Post_Pipeline SHALL preserve the Internal_Resolution aspect ratio when presenting to a Window_Size of a different aspect ratio, such that the upscaled image is not horizontally or vertically stretched away from the Internal_Resolution aspect ratio.
3. WHERE the Window_Size aspect ratio differs from the Internal_Resolution aspect ratio, THE Post_Pipeline SHALL fill any area of the window not covered by the aspect-preserved image with a constant letterbox color.
4. WHEN the Window_Size is an exact integer multiple of the Internal_Resolution in both dimensions, THE Post_Pipeline SHALL present each Internal_Resolution pixel as a block of identical window pixels of that integer size with no partial or blended pixels.

### Requirement 3: 15-bit color quantization

**User Story:** As a developer using the addon, I want each color channel reduced to 32 levels, so that smooth gradients get the stepped, banded look of PS1 15-bit color.

#### Acceptance Criteria

1. WHERE `ps1_quant_enabled` is true, THE Post_Shader SHALL Quantize each of the red, green, and blue channels of every output pixel to one of exactly Quantization_Levels evenly spaced values in `[0.0, 1.0]`, where level `i` for `i` in `0 .. Quantization_Levels - 1` equals `i / (Quantization_Levels - 1)`.
2. WHERE `ps1_quant_enabled` is false, THE Post_Shader SHALL pass each color channel through unchanged, producing a result equal to the input channel within an absolute tolerance of `1.0e-6`.
3. WHEN `quantize` receives a channel value `c` in `[0.0, 1.0]` and a Quantization_Levels count of `n` greater than or equal to `2`, THE PS1Math `quantize` function SHALL return the value `floor(c * (n - 1) + 0.5) / (n - 1)`, within an absolute tolerance of `1.0e-6`.
4. WHEN `quantize` maps a channel value, THE PS1Math `quantize` function and the Post_Shader SHALL compute the level index as `floor(c * (n - 1) + 0.5)` (add one half, then take the floor), so that a product `c * (n - 1)` exactly halfway between two integers deterministically rounds up to the larger integer, and the shader and GDScript use the identical rounding mechanism rather than a language `round()` builtin whose halfway behavior is implementation-defined.
5. WHEN `quantize` receives a channel value `c` in `[0.0, 1.0]` and a Quantization_Levels count of `32`, THE PS1Math `quantize` function SHALL return a value that is exactly one of the 32 levels `i / 31` for integer `i` in `0 .. 31`, within an absolute tolerance of `1.0e-6`.
6. WHEN `quantize` receives any channel value `c` in `[0.0, 1.0]` and a Quantization_Levels count of `n` greater than or equal to `2`, THE PS1Math `quantize` function SHALL return a value whose absolute difference from `c` is at most half of one step, where one step equals `1 / (n - 1)`, within an absolute tolerance of `1.0e-6`.
7. WHEN `quantize` is applied to a value and the result is passed to `quantize` again with the same Quantization_Levels, THE PS1Math `quantize` function SHALL return a value equal to the first result within an absolute tolerance of `1.0e-6`, so that `quantize` is idempotent.
8. WHEN `quantize` receives a channel value and Quantization_Levels count, THE PS1Math `quantize` function SHALL return a value within the range `[0.0, 1.0]` inclusive.
9. IF `quantize` receives a Quantization_Levels count less than `2`, THEN THE PS1Math `quantize` function SHALL treat the count as `2` so that the result is one of `0.0` or `1.0` and no division by zero occurs.

### Requirement 4: 4x4 Bayer dithering before quantization

**User Story:** As a developer using the addon, I want an ordered dither applied before the color is reduced, so that gradients get the fine grainy PS1 texture instead of hard bands.

#### Acceptance Criteria

1. THE Post_Pipeline SHALL define the Bayer_Matrix as a 4x4 matrix with rows (top to bottom) `[0, 8, 2, 10]`, `[12, 4, 14, 6]`, `[3, 11, 1, 9]`, `[15, 7, 13, 5]`, indexed as `Bayer_Matrix[row][column]` where `row` and `column` each range from `0` to `3`, containing each integer `0` through `15` exactly once.
2. WHEN a Bayer threshold is derived from a Bayer_Matrix cell holding integer value `v`, THE Post_Pipeline SHALL compute that threshold as `(v + 0.5) / 16.0`, such that the 16 thresholds equal the set `{0.03125, 0.09375, ..., 0.96875}` (i.e. `(v + 0.5) / 16.0` for `v = 0` to `15`) and all lie strictly within the open range `(0.0, 1.0)`.
3. THE Post_Pipeline SHALL produce 16 Bayer thresholds that are all distinct, such that no two of the 16 thresholds are equal within an absolute tolerance of `1.0e-6`.
4. WHERE `ps1_dither_enabled` is true, THE Post_Shader SHALL select the Bayer threshold for a pixel using `Bayer_Matrix[pixel_y mod 4][pixel_x mod 4]`, where `pixel_x` and `pixel_y` are the pixel's integer coordinates in INTERNAL_RESOLUTION pixel space (not window/screen coordinates), such that the dither pattern is stable at the internal PS1 resolution.
5. WHERE `ps1_dither_enabled` is true, THE Post_Shader SHALL apply Dither to each channel before Quantize by offsetting the channel value by `(threshold - 0.5) * Dither_Strength`, where `threshold` is the Bayer threshold selected per criterion 4.
6. WHERE `ps1_dither_enabled` is true, THE Post_Shader SHALL clamp each dithered channel to the range `[0.0, 1.0]` after applying the Dither offset and before Quantize, such that no channel value outside `[0.0, 1.0]` is passed to Quantize.
7. WHERE `ps1_dither_enabled` is true, THE Post_Shader SHALL apply Dither strictly before Quantize, such that the value reduced by Quantize is the dithered-and-clamped channel value and never the raw input channel value.
8. WHERE `ps1_dither_enabled` is false, THE Post_Shader SHALL pass each channel to Quantize unchanged, with no Dither offset applied and with the channel value equal to the raw input channel value within an absolute tolerance of `1.0e-6`.

### Requirement 5: PS1Math parity for quantize and dither

**User Story:** As a developer who relies on tests, I want the post-process math available as pure GDScript that matches the shader, so that property tests prove the shader behaves correctly without running the GPU.

#### Acceptance Criteria

1. THE PS1Math `quantize` and Bayer dither functions SHALL be pure static functions that read only their declared parameters and depend on no scene node, GPU resource, global uniform, or external mutable state, so that they return identical outputs for identical inputs under gdUnit4 in headless mode.
2. WHEN the `bayer_threshold` function receives a pixel column index and row index, THE PS1Math `bayer_threshold` function SHALL return the threshold `(v + 0.5) / 16.0` for the Bayer_Matrix cell at `column modulo 4` and `row modulo 4`, matching the Post_Shader threshold for the same pixel position within an absolute tolerance of `1.0e-6`.
3. WHEN the PS1Math `quantize` and dither functions are evaluated over at least 500 gdUnit4 fuzzer iterations with a fixed seed against a single-precision (32-bit float) reference that mirrors the Post_Shader, THE PS1Math SHALL produce, for every iteration, a result within an absolute tolerance of `0.0001` of the reference, EXCEPT where the quantize input lies within `1.0e-5` of a half-step level boundary, where the two precisions may select adjacent levels; such near-boundary inputs SHALL either be excluded from the comparison or accepted when the two results differ by at most one quantization step. The parity harness SHALL compute the reference by coercing every intermediate through a 32-bit float (a `PackedFloat32Array` round-trip), never by comparing double-precision output directly against single-precision output.
4. IF any parity iteration diverges beyond the allowance defined in criterion 5.3 (the `0.0001` tolerance, or the one-quantization-step allowance for inputs within `1.0e-5` of a half-step level boundary), THEN THE Post_Pipeline SHALL cause the parity test suite to fail with a report indicating which function and input diverged.
5. THE PS1Math `quantize` and Bayer dither functions SHALL each be implemented in fewer than 40 lines of statically typed GDScript.

### Requirement 6: Live-tunable post-process settings

**User Story:** As a beginner developer, I want to turn each post effect on or off and tune it while the game runs, so that I can see exactly what each effect does without restarting.

#### Acceptance Criteria

1. THE Post_Pipeline SHALL expose each post-process toggle and tuning value as a global shader uniform or PS1Viewport property: `ps1_post_enabled`, the Internal_Resolution, `ps1_quant_enabled`, `ps1_quant_levels`, `ps1_dither_enabled`, and `ps1_dither_strength`.
2. THE PS1Settings resource SHALL hold a typed value for each item in criterion 6.1: booleans for the three enable toggles; an Internal_Resolution with each component in the range `[1, 4096]` pixels; a `ps1_quant_levels` integer in the range `[2, 256]` defaulting to `32`; and a `ps1_dither_strength` float in the range `[0.0, 1.0]`.
3. WHEN a PS1Settings post-process value is changed at runtime, THE Post_Pipeline SHALL update the matching global shader uniform or PS1Viewport property within 1 rendered frame so the visible result changes without restarting the game.
4. IF a PS1Settings post-process value is set outside its allowed range, THEN THE Post_Pipeline SHALL clamp the value to its nearest allowed bound before writing the matching global shader uniform or PS1Viewport property.
5. THE PS1Settings post-process fields SHALL load and instantiate in isolation with no symbol defined outside the `ps1_resurrect` addon.

### Requirement 7: Post-process demonstration scene

**User Story:** As a beginner developer, I want a ready-made scene showing the post effects with live toggles, so that I can confirm the pipeline works and learn by example.

#### Acceptance Criteria

1. THE Post_Pipeline SHALL provide a demonstration scene that renders a 3D scene through a PS1Viewport and presents it with the low-resolution render, Quantize, and Dither all active by default.
2. THE demonstration scene SHALL position its content so that, in a single rendered frame, the low-resolution blocky pixels, the color banding from Quantize, and the Dither pattern are all simultaneously observable.
3. WHEN a post-process toggle (`ps1_post_enabled`, `ps1_quant_enabled`, or `ps1_dither_enabled`) is changed while the demonstration scene is running, THE demonstration scene SHALL apply the corresponding visual change within 1 rendered frame without requiring a scene reload.
4. WHEN the demonstration scene is loaded and run in the Compatibility renderer, THE Post_Shader SHALL compile and render with zero shader compilation errors reported.
5. IF the Post_Shader fails to compile when the demonstration scene is loaded, THEN THE Post_Pipeline SHALL report the compilation error and leave the scene content present so the failure is diagnosable.

### Requirement 8: Compatibility renderer and web-export compatibility

**User Story:** As a developer targeting the browser, I want the post pass to work on the Compatibility renderer and in a single-threaded web build, so that the game runs at 60fps in a browser without special server setup.

#### Acceptance Criteria

1. THE Post_Shader and PS1Viewport SHALL render correctly under the gl_compatibility (Compatibility) renderer, producing the low-resolution, Quantized, and Dithered image with zero shader compilation errors.
2. THE Post_Pipeline SHALL operate without requiring multi-threading, cross-origin isolation headers, or any feature unavailable in a single-threaded web export target.
3. WHILE the demonstration scene runs the full Post_Pipeline at a `320` by `240` Internal_Resolution on a mid-range laptop browser, THE Post_Pipeline SHALL sustain a rendering rate of at least 60 frames per second.
4. THE Post_Pipeline SHALL use only shader features and SubViewport settings supported by the Compatibility renderer, such that no code path depends on a Forward+ or Mobile renderer-only feature.
