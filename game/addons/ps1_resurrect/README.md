# PS1 Resurrect

PS1 Resurrect is a drop-in Godot 4 addon that recreates eight PlayStation 1 GPU quirks: vertex jitter, affine texture warping, Gouraud lighting, blocky textures, colour banding, dithering, low resolution and depth cueing. Every quirk can be switched on or off and tuned live from one `PS1Settings` resource. It has no dependency on any game code.

## Install

1. Copy the folder `addons/ps1_resurrect/` into the `addons/` folder of your Godot project.
2. Use the **Compatibility** renderer (`Project Settings > Rendering > Renderer`). The shaders are written for it and it is the renderer used for web export.
3. Enable the plugin (next section). This registers the 12 shader globals the shaders read.

## Enabling the plugin

Open `Project > Project Settings > Plugins` and tick **Enable** for *PS1 Resurrect*.

Enabling the plugin runs `PS1Globals.register_missing()`. It adds every missing `ps1_*` global to `Project Settings > Shader Globals` (stored in `project.godot` under `[shader_globals]`) and saves the settings. A global that already exists keeps its value.

Disabling the plugin does **not** remove the globals, because your materials may still read them. Delete them by hand under `Shader Globals` if you want them gone.

### Manual fallback

If you prefer not to use the plugin, paste this block into `project.godot`, then reopen the project:

```ini
[shader_globals]

ps1_snap_enabled={
"type": "bool",
"value": true
}
ps1_snap_resolution={
"type": "vec2",
"value": Vector2(320, 240)
}
ps1_affine_enabled={
"type": "bool",
"value": true
}
ps1_fog_enabled={
"type": "bool",
"value": true
}
ps1_fog_color={
"type": "color",
"value": Color(0.03, 0.035, 0.04, 1)
}
ps1_fog_near={
"type": "float",
"value": 2.0
}
ps1_fog_far={
"type": "float",
"value": 15.0
}
ps1_post_enabled={
"type": "bool",
"value": true
}
ps1_quant_enabled={
"type": "bool",
"value": true
}
ps1_quant_levels={
"type": "float",
"value": 32.0
}
ps1_dither_enabled={
"type": "bool",
"value": true
}
ps1_dither_strength={
"type": "float",
"value": 0.032258064516129
}
```

## Quick start

1. Add `res://addons/ps1_resurrect/nodes/ps1_viewport.tscn` to your scene.
2. Parent your 3D content (camera and meshes) under `PS1Viewport.content_root()`, which is the internal `SubViewport` the scene renders into.
3. Give your meshes a `ShaderMaterial` that uses `shaders/ps1_surface.gdshader`.
4. Create a `PS1Settings` and call `apply_to(viewport)`:

```gdscript
@onready var _viewport: PS1Viewport = $PS1Viewport
var _settings: PS1Settings = PS1Settings.new()

func _ready() -> void:
	_settings.apply_to(_viewport)

func _on_fog_toggled(on: bool) -> void:
	_settings.fog_enabled = on
	_settings.apply_to(_viewport)  # live: takes effect on the next frame
```

## The PS1Settings resource

`PS1Settings` (`ps1_settings.gd`) is a `Resource`, so you can create one in the FileSystem dock, edit every quirk in the inspector, and save it as a `.tres`. All numeric fields clamp the moment they are written. Defaults match the values in the globals block above.

Calling `apply()` pushes the values to the global shader uniforms. Every material that uses a PS1 shader changes on the next rendered frame, with no scene reload.

## The quirks

| Quirk | `PS1Settings` field | Range | Hardware cause |
|---|---|---|---|
| Vertex jitter | `snap_enabled`, `snap_resolution` | 1 to 4096 per axis | The GTE used fixed-point math with no subpixel precision, so vertices snapped to a pixel grid. |
| Texture warping | `affine_enabled` | on or off | No perspective correction. Textures were mapped affinely. |
| Gouraud lighting | (shader choice: `ps1_surface.gdshader`) | n/a | Lighting was calculated per vertex, not per pixel. |
| Blocky textures | (material sampler: `filter_nearest`) | n/a | No texture filtering and no mipmaps. |
| Colour banding | `quant_enabled`, `quant_levels` | 2 to 256 | 15-bit colour: 5 bits, so 32 levels, per channel. |
| Dithering | `dither_enabled`, `dither_strength` | 0 to 1 | An ordered 4x4 dither hid the banding. It is applied before quantising. |
| Low resolution | `internal_resolution`, `post_enabled` | 1 to 4096 per axis | Common PS1 output was 320x240. |
| Depth cueing | `fog_enabled`, `fog_color`, `fog_near`, `fog_far` | near and far 0 to 100000 | The GTE faded colours toward a far colour by depth. |

Notes on the post pass:

- The dither is computed at the internal resolution, so the pattern stays still when the camera moves.
- `dither_strength` is independent of `quant_levels`. The default `1/31` is only a starting value.
- A flat colour that sits between two quantisation levels shows a static dither dot pattern. This is authentic. Set the colour exactly on a `1/31` multiple to quiet it.
- Non-integer window scales give slightly uneven block sizes. Uniform blocks appear only at exact integer multiples of the internal resolution (for example 960x720).

## The PS1Viewport node

`PS1Viewport` (`nodes/ps1_viewport.tscn`, `class_name PS1Viewport`) is a full-screen `Control` that runs the low-resolution render and the post pass. It uses two `SubViewport`s. The first renders your 3D scene at the internal resolution. The second runs `ps1_post.gdshader` (dither, then quantise). A nearest-filtered `TextureRect` upscales the result, keeps the aspect ratio and letterboxes it.

Exported properties:

- `internal_resolution` (`Vector2i`, default `320x240`, each axis clamped to 1 to 4096)
- `post_enabled` (`bool`, default `true`). When `false`, the post pass is bypassed and the scene renders at window size with no letterbox.
- `letterbox_color` (`Color`, default black), the fill behind the image.

## Materials

- `shaders/ps1_surface.gdshader`: vertex (Gouraud) lighting. This is the default PS1 look.
- `shaders/ps1_surface_pixel_lit.gdshader`: the same quirks with per-pixel lighting.
- Both include `shaders/ps1_surface.gdshaderinc`. Per-material uniforms: `albedo_texture` (nearest filter, repeat), `albedo_color`, `uv_scale`, `uv_offset`, `use_vertex_color` and `alpha_cutout` (colour-key transparency for fences and grates).
- `shaders/ps1_post.gdshader` is used by `PS1Viewport`. You normally do not assign it yourself.

Keep textures at 256x256 or smaller for the authentic look.

## API

**`PS1Settings`** (`Resource`)
- Fields: `snap_enabled`, `snap_resolution`, `affine_enabled`, `fog_enabled`, `fog_color`, `fog_near`, `fog_far`, `post_enabled`, `internal_resolution`, `quant_enabled`, `quant_levels`, `dither_enabled`, `dither_strength`.
- `apply() -> void`: pushes all values to the global shader uniforms.
- `apply_to(viewport: PS1Viewport) -> void`: sets `internal_resolution` and `post_enabled` on the viewport, then calls `apply()`.

**`PS1Viewport`** (`Control`)
- `content_root() -> Node`: the `SubViewport` to parent your 3D content under.
- Properties: `internal_resolution`, `post_enabled`, `letterbox_color`.

**`PS1Math`** (`RefCounted`, pure static functions that mirror the shader math, for testing)
- `BAYER`: the 4x4 Bayer matrix.
- `snap_ndc(ndc: Vector2, resolution: Vector2) -> Vector2`
- `fog_factor(depth: float, near: float, far: float) -> float`
- `quantize(c: float, n: int) -> float`
- `bayer_threshold(col: int, row: int) -> float`
- `dither(c: float, col: int, row: int, strength: float) -> float`

**`PS1Globals`** (`RefCounted`, static)
- `DEFS`: the 12 global definitions (name, type, default).
- `missing(existing: PackedStringArray) -> Array`: the definitions whose name is not in `existing`.
- `server_type(type_name: String) -> int`: maps `bool`, `vec2`, `color` or `float` to the `RenderingServer` enum.
- `register_missing() -> int`: adds missing globals to the project settings and the running server, and returns how many it added. Editor and tools only.

## Demo scenes

- `demo/test_cube.tscn`: a lit test cube. Keys 1, 2, 3 toggle vertex jitter, texture warping and depth fog.
- `demo/ps1_post_demo.tscn`: the cube inside a `PS1Viewport`. Keys 1 to 6 toggle jitter, warping, fog, post pass, colour banding and dithering.

The demos read the Input Map actions `ps1_toggle_snap`, `ps1_toggle_affine`, `ps1_toggle_fog`, `ps1_toggle_post`, `ps1_toggle_quant` and `ps1_toggle_dither`. These actions belong to the project, not the addon, so add them under `Project Settings > Input Map` (keys 1 to 6) if your project does not have them.

The web build of the showcase game excludes `demo/`.

## Known limits

- **No z-buffer or polygon-sorting emulation.** This is an intentional, documented limit, not a bug. The real PS1 had no depth buffer and sorted polygons on the CPU. The addon keeps Godot's normal depth testing.
- **Large flat surfaces must be subdivided.** Affine warping is computed per vertex, so a big flat quad degenerates into noise unless it is split into many triangles. The demo floor uses roughly 39x39 subdivisions.
- **Moiré on distant textures with fog off.** Without fog, far away un-mipmapped textures shimmer. This is expected PS1 behaviour.

## Requirements

- Godot 4.4 or newer (the addon ships `.uid` files, which Godot 4.4 introduced; `vertex_lighting` itself exists since 4.0).
- Tested on Godot 4.7.2 with the Compatibility renderer.
- Headless runs use a dummy renderer and cannot compile shaders. Check the look in a windowed run.

## Licence

MIT. Copyright (c) 2026 aq1608. See `LICENSE`. Changes are listed in `CHANGELOG.md`.

## Screenshots (placeholders, not yet captured)

No images are embedded. These are the images still to be captured:

| File | Scene | State |
|---|---|---|
| `docs/img/jitter_on_off.png` | `demo/ps1_post_demo.tscn` | Key 1 on, then off, camera moving |
| `docs/img/affine_on_off.png` | `demo/ps1_post_demo.tscn` | Key 2 on, then off, looking at the floor |
| `docs/img/fog_on_off.png` | `demo/ps1_post_demo.tscn` | Key 3 on, then off |
| `docs/img/post_on_off.png` | `demo/ps1_post_demo.tscn` | Key 4 on, then off |
| `docs/img/quant_banding.png` | `demo/ps1_post_demo.tscn` | Key 5 on, then off, dither off |
| `docs/img/dither_on_off.png` | `demo/ps1_post_demo.tscn` | Key 6 on, then off, quantise on |
| `docs/img/panel.png` | Showcase game, Day 1 | Quirk panel open (Tab) |
| `docs/img/inspector_ps1settings.png` | Godot editor | A `PS1Settings` resource in the inspector |
