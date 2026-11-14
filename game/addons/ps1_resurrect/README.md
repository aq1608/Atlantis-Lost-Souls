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
