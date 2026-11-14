# PS1 Resurrect

PS1 Resurrect is a drop-in Godot 4 addon that recreates PlayStation 1 GPU quirks — vertex jitter, affine texture warping, nearest/blocky textures, depth fog, and Gouraud lighting — each toggleable live via `PS1Settings` or the matching global shader uniforms.

## Known limits

- **No z-buffer / polygon-sorting emulation.** This is an intentional, documented limit, not a bug. The real PS1 had no depth buffer and sorted polygons on the CPU; we keep Godot's normal depth testing instead.
- **Large flat surfaces must be subdivided.** Affine texture warping is computed per vertex, so a big flat quad degenerates into noise unless it is split into many triangles. The demo floor uses roughly 39x39 subdivisions.
- **Moiré on distant textures with fog off.** With fog disabled, far away un-mipmapped textures shimmer with moiré. This is expected PS1 behavior.

## Requirements

- Godot 4.4+ (needed for `vertex_lighting`).
- Tested on Godot 4.7.2, Compatibility renderer.

## Usage

- Assign a `ShaderMaterial` using `shaders/ps1_surface.gdshader` (Gouraud lighting) or `shaders/ps1_surface_pixel_lit.gdshader` to your meshes.
- Drive the quirks from a `PS1Settings` resource and call `apply()` to push the values to the GPU.
- Global defaults live in `project.godot` under `[shader_globals]`.

## Post-process (low-res, color banding, dithering)

The post pass recreates the three quirks the PS1 applied to the whole framebuffer:

- **Low resolution.** The scene renders into a `320x240` internal `SubViewport`, then upscales to the window with nearest filtering — big, chunky pixels.
- **Color banding (15-bit color).** Each channel is quantized to 32 evenly spaced levels (32 levels per channel = PS1 15-bit color).
- **Dithering.** A 4x4 Bayer ordered dither is applied *before* quantize to hide the banding.

### PS1Viewport usage

- Instance `res://addons/ps1_resurrect/nodes/ps1_viewport.tscn`.
- Parent your 3D content (camera + meshes) under `PS1Viewport.content_root()` — the internal `SubViewport` the scene is rendered into.
- Drive the quirks from a `PS1Settings` resource and call `settings.apply_to(viewport)` in `_ready()` and again on every toggle. `apply_to()` pushes the shader globals *and* hands the viewport its `internal_resolution` and `post_enabled`.

### New PS1Settings fields

- `post_enabled` — master toggle for the whole post pass.
- `internal_resolution` — `SubViewport` size, default `320x240`.
- `quant_enabled` / `quant_levels` — color quantization; `quant_levels` defaults to `32`, range `2`–`256`.
- `dither_enabled` / `dither_strength` — Bayer dither; `dither_strength` defaults to `1/31` and is independent of `quant_levels`.

### Notes

- The dither is computed at the internal resolution, so the pattern stays stable (it does not crawl with the camera).
- A flat color sitting between two quant levels shows a uniform, static dither dot pattern. This is authentic PS1 — set the color exactly on a `1/31` multiple to quiet it.
- Non-integer window scales give slightly uneven block sizes. Perfect, uniform blocks appear only at exact integer multiples of the internal resolution (e.g. `960x720`).
