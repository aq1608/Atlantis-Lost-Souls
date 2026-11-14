# Design Document: ps1-post-process

## Overview

This design adds the full-screen **post-process pass** to the PS1 Resurrect addon. The first spec
(`ps1-renderer-core`, complete) recreated the PS1 quirks that act on individual 3D surfaces. This
spec recreates the three quirks the real hardware applied to the *whole framebuffer*:

1. **Low resolution.** The 3D scene renders into a tiny off-screen buffer (default 320×240), then
   gets scaled up to fill the window with no smoothing, so you see big chunky pixels.
2. **Color banding (15-bit color).** Each color channel is snapped to the nearest of 32 evenly
   spaced brightness levels (the PS1 stored 5 bits per channel). This gives gradients the stepped,
   posterized look.
3. **Dithering.** Before the color is reduced, each pixel is nudged up or down by a small, repeating
   4×4 Bayer pattern, which trades flat bands for a fine grain the eye blends together.

Everything new is *added* beside the existing addon; no existing file is modified except
`ps1_math.gd` and `ps1_settings.gd`, which are *extended* in their existing pure-static /
setter-clamped styles, and `project.godot`, which *gains* new `[shader_globals]` entries.

### What's added vs. what already exists

| File | Status | Role in this spec |
|---|---|---|
| `game/addons/ps1_resurrect/ps1_math.gd` (`PS1Math`) | **extended** | Add static `quantize`, `bayer_threshold`, `dither`. Keep `snap_ndc`/`fog_factor` untouched. |
| `game/addons/ps1_resurrect/ps1_settings.gd` (`PS1Settings`) | **extended** | Add post fields + extend `apply()` to push the new uniforms. Keep existing 7 fields. |
| `game/addons/ps1_resurrect/shaders/ps1_post.gdshader` | **new** | Full-screen post shader: dither-then-quantize at internal resolution. |
| `game/addons/ps1_resurrect/nodes/ps1_viewport.tscn` + `ps1_viewport.gd` (`PS1Viewport`) | **new** | Owns the internal SubViewport, runs the post pass at internal res, nearest-upscales + letterboxes to the window. |
| `game/addons/ps1_resurrect/demo/ps1_post_demo.tscn` + script | **new** | Demo scene; reuses the existing cube content through a `PS1Viewport`. |
| `game/tests/test_ps1_post_math.gd` | **new** | gdUnit4 property suite for `quantize`, `bayer_threshold`, and shader parity. |
| `game/project.godot` `[shader_globals]` | **extended** | Add `ps1_post_enabled`, `ps1_quant_enabled`, `ps1_quant_levels`, `ps1_dither_enabled`, `ps1_dither_strength`. |
| `ps1_surface*.gdshader(inc)`, `plugin.cfg/gd`, `demo/test_cube.*`, renderer-core tests | **untouched** | Stay exactly as they are. |

### Done when

320×240 internal output with 32-level color quantization and 4×4 Bayer dithering is visibly working,
nearest-upscaled to the window with aspect-preserved letterboxing, every post quirk toggleable live
within one frame, and the new `PS1Math` functions pass gdUnit4 property tests (500+ iterations,
fixed seed) against a float32 reference.

### Known limits / out of scope (restated briefly)

- Per-surface quirks (vertex jitter, affine UV, nearest textures, fog, Gouraud) — done in
  `ps1-renderer-core`, not re-implemented here.
- No z-buffer / polygon-sort emulation — a documented PS1 limit from the prior spec.
- Web export *packaging* belongs to the later `web-export` spec; here we only keep the pass
  *compatible* with a single-threaded web target.
- No temporal effects (motion blur, frame blending, interlacing).
- "15-bit color" is defined solely as **32 evenly spaced levels per channel**. No bit-level 5-5-5
  packing is performed; that is the testable definition this spec commits to.

### Beginner notes (read these first)

- **What a SubViewport is, in plain language.** A `SubViewport` is an off-screen "mini screen"
  inside your game. You point a camera at your 3D scene and tell it to draw into this small
  rectangle (320×240) instead of straight to the window. Afterwards you take that small picture and
  blow it up to fill the real window. Rendering small is what makes the picture chunky *and* fast.
- **Why dither *before* quantize.** Quantize throws away color detail by snapping to 32 levels. If
  you dither *after*, you are just adding noise on top of already-flattened bands — pointless.
  Dithering *before* nudges each pixel across a level boundary in a patterned way, so where a smooth
  gradient would snap to one flat band, neighboring pixels instead land on two adjacent levels in a
  fine checker. The eye averages them and sees a smoother gradient with grain instead of hard
  stripes. Order matters: Req 4.7 makes "dither strictly before quantize" a hard rule.
- **Why dither must be computed at the internal resolution.** The Bayer pattern is indexed by the
  pixel's *x,y* position (`Bayer[y mod 4][x mod 4]`). If the pattern were indexed in window pixels,
  then every time the window resized, or at any non-integer upscale, the 4×4 cells would land on
  different internal pixels and the grain would crawl and shimmer. Indexing in **internal (320×240)
  pixel space** keeps the pattern locked to the low-res image, so it stays a stable, authentic PS1
  grain. This is why the post shader must run *at internal resolution, before the upscale* (Req
  4.4), not during the upscale.
- **`ps1_snap_resolution` and `internal_resolution` are intentionally independent.** Renderer-core's
  `ps1_snap_resolution` is the vertex-jitter grid (how coarsely vertices snap in NDC space); this
  spec's `internal_resolution` is the post render size (how big the off-screen buffer is). They
  merely *share a `320×240` default*; the design does **not** auto-couple them, and changing one
  never changes the other (the user chose this deliberately). In practice a user may set them to the
  same value for maximum fidelity, but nothing in the code enforces or links them.

## Architecture

The pipeline is a one-way flow. The 3D scene draws into a 320×240 SubViewport; the post shader runs
on that small image at internal resolution (dither indexed in 320×240 pixel space, then quantize);
the already-posted small image is then nearest-upscaled and letterboxed to fill the window.
`PS1Settings` writes the post uniforms (and the internal resolution into `PS1Viewport`); `PS1Math`
is a pure mirror of the shader math used only by tests.

```mermaid
flowchart TD
    scene3d["Game 3D scene<br/>(camera, meshes, PS1 surface materials)"]

    subgraph vp["PS1Viewport (nodes/ps1_viewport.tscn)"]
        subA["SubViewport A<br/>size = Internal_Resolution (320x240)<br/>renders the 3D scene<br/>(content_root)"]
        subB["SubViewport B<br/>size = Internal_Resolution (320x240)<br/>holds PostRect (ColorRect, ps1_post.gdshader)<br/>samples A's ViewportTexture (filter_nearest)<br/>@ INTERNAL res: FRAGCOORD.xy -> Bayer[y%4][x%4] -> clamp -> quantize"]
        present["Present node<br/>nearest-filtered TextureRect of B's texture<br/>aspect-preserved fit-to-window + letterbox bars"]
        subA -->|A.get_texture() as source_tex| subB
        subB -->|posted 320x240 image (B.get_texture())| present
    end

    scene3d -->|parented under SubViewport A| subA
    present -->|nearest upscale (fit-to-window)| window["Window (Window_Size)"]

    subgraph cfg["Settings & globals"]
        settings["PS1Settings (Resource)<br/>typed + clamped post fields"]
        globals["project.godot [shader_globals]<br/>ps1_post_enabled, ps1_quant_enabled,<br/>ps1_quant_levels, ps1_dither_enabled,<br/>ps1_dither_strength"]
    end

    settings -->|apply(): global_shader_parameter_set| globals
    settings -->|internal_resolution property| vp
    globals -->|global uniform reads| subB

    subgraph tests["game/tests (headless, no GPU)"]
        math["PS1Math.quantize / bayer_threshold / dither<br/>pure static mirror"]
        pbt["gdUnit4 property tests<br/>500+ iters, fixed seed, float32 ref"]
        pbt --> math
    end

    subB -. "source of truth; mirrored by (update together)" .-> math
```

### Data flow, and exactly where each thing happens

1. **Render at internal res.** The game's 3D content is parented under **SubViewport A** (the
   `content_root()`), whose size is the `Internal_Resolution` (default 320×240). The scene's camera
   draws into that small buffer only (Req 1.1).
2. **Post pass at internal res (separate SubViewport B).** **SubViewport B**, also sized to the
   `Internal_Resolution`, contains `PostRect` — a `ColorRect` the exact size of the internal
   resolution carrying the `ps1_post.gdshader` material. `PostRect` samples **A's** texture (A's
   `get_texture()`, bound to the shader's `source_tex` sampler with `filter_nearest`). Because B is
   itself 320×240, the fragment shader runs once per *internal* pixel; the shader reads its integer
   pixel coordinate directly from `FRAGCOORD.xy`, so `Bayer[y%4][x%4]` indexes true internal pixel
   coordinates — the stable pattern Req 4.4 demands. The shader does dither → clamp → quantize here
   (Req 3, 4). This is the single most important architectural point: **the post shader executes at
   internal resolution, before any upscale.** `PostRect` must sample a *different* SubViewport than
   the one it lives in — it samples A while living in B (the reason two SubViewports are needed; see
   the decision below).
3. **Nearest upscale + letterbox.** B's posted 320×240 image is then scaled up to the window by a
   nearest-filtered `TextureRect` (hard pixels, no blur — Req 2.1), preserving the 4:3 aspect ratio
   with a continuous fit-to-window scale and filling the leftover window area with a constant
   letterbox color (Req 2.2, 2.3). When the window is an exact integer multiple of 320×240 in both
   axes, that fit scale is exactly that integer and each internal pixel becomes a clean block of
   identical window pixels (Req 2.4) — a consequence of nearest filtering at integer scale, not a
   separate snap step.
4. **Bypass (definitive contract, Req 1.5).** The bypass is controlled solely by the
   `PS1Viewport.post_enabled` node property (chosen in GDScript because the global `ps1_post_enabled`
   uniform getter is editor-only), not the editor-only global getter. The exact mechanism:
   - **When `post_enabled` is FALSE:** resize **SubViewport A** to the `Window_Size` (so the 3D scene
     renders at full window resolution), point the `Present` TextureRect at **A's** texture with a
     full-window rect (no letterbox, no downscale), and **stop updating SubViewport B** by setting
     B's `render_target_update_mode = DISABLED` so the idle post pass costs nothing. No downscale,
     dither, or quantize is applied (Req 1.5, 1.2).
   - **When `post_enabled` is TRUE:** restore **SubViewport A** to the `internal_resolution`, resume
     B updating (B is **always** updated while posting, `render_target_update_mode = ALWAYS`), run the
     post pass, and point `Present` at **B's** texture with the aspect-preserved, letterboxed rect.

`PS1Settings.apply()` pushes the five post uniforms to the rendering server (live update within one
frame, Req 6.3); `Internal_Resolution` and `post_enabled` are applied to `PS1Viewport` (its own node
properties, not shader globals — see the decision below) via `apply_to(viewport)`, which sizes both
SubViewports. `PS1Math` never runs in the pipeline; it is the pure, headless-testable twin of the
shader math.

### Key design decision: how `PS1Viewport` presents the SubViewport

Req 4.4 forces the post shader to run at internal resolution (so Bayer indexing is stable), while
Req 2 forces a nearest, aspect-preserved, letterboxed upscale to the window. Three candidate
structures were considered:

- **(a) `SubViewportContainer` with the post `ShaderMaterial` on the container, `stretch = true`.**
  The container auto-sizes the child SubViewport and can carry a screen-reading shader. *Problem:* a
  `SubViewportContainer` runs its material during the **upscale/present** step, so the fragment
  shader executes at the *container's* (window) resolution, not at 320×240. `FRAGCOORD.xy` would
  then give window pixel coordinates, so `Bayer[y%4][x%4]` would index in window space and the grain
  would crawl and shimmer on resize or non-integer scale — a direct violation of Req 4.4.
  Letterboxing also fights the container's stretch sizing. Rejected for the dither pass.
- **(b) Two SubViewports: A renders the 3D scene at internal res; B runs the post pass at internal
  res on a 320×240 `ColorRect` that samples A's texture; then a separate nearest-filtered
  presentation node scales B's posted image to the window with manual aspect/letterbox sizing.** The
  post shader runs per internal pixel (stable Bayer via `FRAGCOORD.xy`), and the upscale is a plain
  nearest blit afterwards. Clean separation of "apply the look" (internal res) from "blow it up"
  (window res). **Chosen.**
- **(c) Godot's built-in content-scale / 3D scaling (`content_scale_mode = viewport`, or 3D render
  scale).** This gives a low internal render and a nearest upscale cheaply, but it offers **no hook
  to run our dither-then-quantize fragment pass at the internal resolution** — the scaling is engine
  internal. We would still need a shader pass, and the only place to hang it (a screen-read pass)
  lands at window resolution again, re-introducing the Req 4.4 problem. Rejected as the primary
  mechanism, though its nearest-upscale/letterbox behavior informs how (b) presents.

**Decision: approach (b), with two SubViewports.** `PS1Viewport` owns **SubViewport A** sized to
`Internal_Resolution`; the 3D scene is parented under A, and A is what `content_root()` returns. It
also owns **SubViewport B**, the same size, containing `PostRect` — a `ColorRect` sized exactly to
`Internal_Resolution` carrying the `ps1_post.gdshader` material. `PostRect`'s material samples A's
texture (A's `get_texture()` exposed as a `ViewportTexture`, bound to the `source_tex` `sampler2D`
with `filter_nearest`) and applies dither-then-quantize per internal pixel, reading its pixel
coordinate from `FRAGCOORD.xy`. B's result is presented to the window by a nearest-filtered
`TextureRect` whose rect is computed to preserve the 320×240 aspect ratio, centered, with a solid
letterbox color behind it.

**Critical rule — a ColorRect must sample a *different* viewport than the one it lives in.** A
`ColorRect` cannot sample the `ViewportTexture` of the `SubViewport` it is itself a child of (that
would be a read-from-self cycle). `PostRect` lives in **B** but samples **A**, which is exactly why
two SubViewports are required rather than one. A single SubViewport holding both the 3D scene and
the post `ColorRect` cannot work here.

*Why this works in gl_compatibility:* it uses only a `SubViewport`, a `CanvasItem` `ColorRect`, a
fragment shader that samples one `sampler2D`, and nearest texture filtering — all Compatibility-safe
2D features with no Forward+/Mobile-only dependency (Req 8.1, 8.4). It needs no multithreading or
cross-origin isolation, so it stays web-export compatible (Req 8.2).

*Godot-version caveat (4.7.2):* while posting (`post_enabled` true) both SubViewports update every
frame (`render_target_update_mode = ALWAYS`) so live camera motion shows; on bypass (`post_enabled`
false) **SubViewport B** is set to `render_target_update_mode = DISABLED` so its idle post pass costs
nothing, while **A** continues updating (resized to the window). **SubViewport A keeps 3D** (it
renders the scene), whereas **SubViewport B sets `disable_3d = true` and has no camera** — B only
holds the 2D `PostRect` ColorRect and must never try to render a 3D world. A's texture filter, the
`source_tex` sampler's `filter_nearest`, and the present `TextureRect`'s `texture_filter` must all be
**nearest** so no bilinear smoothing sneaks in before or during the upscale (Req 2.1). `PostRect`
matches B's (= internal) size so the post pass runs exactly one fragment per internal pixel and
`FRAGCOORD.xy` gives true internal pixel coordinates.

## Components and Interfaces

### Component 1: `PS1Viewport` (new) — Req 1, 2, 7

A node + scene under `nodes/`, `class_name PS1Viewport`, that wraps the whole present pipeline. A
game scene adopts it by instancing `ps1_viewport.tscn` and parenting its 3D content under the node's
exposed content mount (the SubViewport), so the content renders into the small buffer instead of
straight to the window.

Node layout inside `ps1_viewport.tscn` (two SubViewports):

```
PS1Viewport (Control, script ps1_viewport.gd, class_name PS1Viewport)
├─ SubViewportA (size = Internal_Resolution, update = ALWAYS, filter = NEAREST)  # content_root(), Req 1.1
│  │                                                     # keeps 3D (disable_3d = false): it renders the scene
│  └─ <game 3D content mounts here>                      # camera + meshes parented in (Req 1.2)
├─ SubViewportB (size = Internal_Resolution, filter = NEAREST, disable_3d = true, no camera)  # Req 4.4
│  │                                                     # update = ALWAYS while posting; DISABLED on bypass
│  │                                                     # disable_3d = true: B only holds the 2D PostRect, never renders a 3D world
│  └─ PostRect (ColorRect, size = Internal_Resolution, material = ps1_post.gdshader)
│                                                        # source_tex set in _ready() := SubViewportA.get_texture() (filter_nearest), NOT in the .tscn
└─ Letterbox (ColorRect, full-rect, letterbox color)     # fills bars behind the image (Req 2.3)
   └─ Present (TextureRect, texture_filter = NEAREST)     # draws SubViewportB.get_texture(), aspect-preserved (Req 2.1, 2.2)
```

> Committed wiring (not a loose contract): the 3D scene renders into **SubViewport A** (3D enabled);
> **PostRect** lives in **SubViewport B** (`disable_3d = true`, no camera) and samples **A's**
> `ViewportTexture` via the `source_tex` sampler, which is bound in `_ready()` (not serialized in the
> `.tscn`). PostRect MUST sample a *different* viewport than the one it lives in — a `ColorRect`
> cannot sample the `ViewportTexture` of the SubViewport it is inside, which is why there are two
> SubViewports. The post shader executes once per internal pixel (`FRAGCOORD.xy` = internal coords),
> and B's posted texture is nearest-upscaled to the window by the `Present` TextureRect afterwards.

Public API:

| Member | Signature | Behavior |
|---|---|---|
| `internal_resolution` | `@export var internal_resolution: Vector2i` (setter clamps) | Size of **both** SubViewports; each component clamped to `[1, 4096]`; applied to the SubViewports within one frame (Req 1.3, 1.4). Default `(320, 240)`. |
| `post_enabled` | `@export var post_enabled: bool = true` | Chooses present-vs-bypass at runtime; this node property is the sole control (not the global `ps1_post_enabled` uniform, whose getter is editor-only — see renderer-core). **When TRUE:** A stays at `internal_resolution`, B keeps updating (`ALWAYS`), the post pass runs, and `Present` draws B's texture letterboxed. **When FALSE (bypass):** A is resized to `Window_Size`, `Present` draws A's texture full-window (no letterbox/downscale), and B stops updating (`render_target_update_mode = DISABLED`) so the idle post pass is free (Req 1.5). |
| `letterbox_color` | `@export var letterbox_color: Color` | Constant fill behind the aspect-preserved image (Req 2.3). |
| `content_root` | `func content_root() -> Node` | Returns **SubViewport A**, the node under which a game parents its 3D content. |
| `_process` / resize handler | `func _notification(what)` / `_process(delta)` | Recomputes the `Present` rect to preserve aspect and center it on window resize (Req 2.2–2.4). |

Design points:

- **Resolution is a viewport property, not a global uniform.** Both SubViewport sizes are set
  directly via `sub_viewport.size = internal_resolution` (`Vector2i`), because a SubViewport size is
  not a shader value. `PS1Viewport` is the consumer. `PS1Settings` carries the authoritative
  `internal_resolution` value and, on `apply_to()`, writes it into the active `PS1Viewport` (see
  Component 4) rather than calling `global_shader_parameter_set` for it.
- **Nearest everywhere on the present path.** A's filter, the `source_tex` sampler's
  `filter_nearest`, and the `Present` TextureRect `texture_filter` are all NEAREST so the upscale is
  hard-edged (Req 2.1).
- **`source_tex` is assigned in code, not serialized in the scene.** `PostRect`'s material gets its
  `source_tex` sampler bound at runtime in `PS1Viewport._ready()` via
  `post_rect.material.set_shader_parameter("source_tex", sub_viewport_a.get_texture())` — it is
  **not** saved into `ps1_viewport.tscn`. A `ViewportTexture` reference baked into a scene file is
  fragile (it is relative-path-dependent and can break or create load-order issues when the scene is
  instanced); assigning **A**'s `get_texture()` at runtime in `_ready()` is robust and avoids those
  problems.
- **SubViewport A keeps 3D; SubViewport B disables it.** **A** renders the 3D scene, so it keeps 3D
  enabled (`disable_3d = false`) and holds the game camera + meshes. **B** sets `disable_3d = true`
  and needs **no camera** — it only holds the 2D `PostRect` ColorRect running the post shader, and
  must not attempt to render a 3D world.
- **Aspect + letterbox math** (keeps `_process`/resize handler < 40 lines): the presentation scale
  is a continuous fit-to-window, aspect-preserving scale
  `scale = min(window_size.x / internal_resolution.x, window_size.y / internal_resolution.y)` (which
  may be fractional), size the `Present` rect to `internal_resolution * scale`, center it, and let
  the `Letterbox` ColorRect show through the uncovered margins (Req 2.2, 2.3). When `window_size` is
  an exact integer multiple of `internal_resolution` in both axes, that same `min(...)` scale is
  exactly that integer, so each internal pixel becomes a clean identical block (Req 2.4) — a natural
  consequence of nearest filtering at integer scale, not a separate integer-snap step.
- **Bypass (definitive contract, Req 1.5).** Controlled solely by the node's own `post_enabled`
  property, decided in GDScript — `PS1Viewport` does **not** read the global `ps1_post_enabled`
  uniform at runtime, because that getter is editor-only (a limit learned in renderer-core). When
  `post_enabled` is **false**, `PS1Viewport` resizes **SubViewport A** to the `Window_Size` (the 3D
  scene renders at full window res), points `Present` at **A's** texture with a full-window rect (no
  letterbox, no downscale), and sets **SubViewport B**'s `render_target_update_mode = DISABLED` so
  the idle post pass costs nothing — no downscale, dither, or quantize (Req 1.5). When `post_enabled`
  is **true**, it restores A to `internal_resolution`, resumes B (`render_target_update_mode =
  ALWAYS`, always updated while posting), runs the post pass, and points `Present` at **B's** texture
  with the aspect-preserved letterboxed rect.

Usage note (how a game scene adopts it): instance `ps1_viewport.tscn`, then add the game camera and
meshes under `PS1Viewport.content_root()` (which returns **SubViewport A**). Create a `PS1Settings`,
set its post fields, and call `apply_to(viewport)` once in `_ready()` and again whenever a toggle
changes (so both the uniforms and the viewport's `internal_resolution`/`post_enabled` update
together).

**Demo scene toggles.** The demo (`demo/ps1_post_demo`) reuses the existing cube content through a
`PS1Viewport` and binds three live toggle keys: **4** → `ps1_toggle_post`, **5** →
`ps1_toggle_quant`, **6** → `ps1_toggle_dither`. These deliberately avoid renderer-core's `1`/`2`/`3`
toggles so both demos can coexist without input collisions. The three `[input]` actions
(`ps1_toggle_post`, `ps1_toggle_quant`, `ps1_toggle_dither`) will be added to the Input Map in
`project.godot` the same way renderer-core's toggle actions were. Each key flips the matching
`PS1Settings` field and calls `apply_to(viewport)`, so the visual change lands within one frame
(Req 7.3).

### Component 2: `ps1_post.gdshader` (new) — Req 3, 4, 8

A `shader_type canvas_item` fragment shader (2D, Compatibility-safe) applied to `PostRect`, the
internal-res `ColorRect` living in SubViewport B. It samples SubViewport A's image, dithers, clamps,
then quantizes.

Uniforms:

| Uniform | Shader type | Source | Role |
|---|---|---|---|
| `source_tex` | `sampler2D : filter_nearest` | SubViewport A's `ViewportTexture` (`A.get_texture()`) | The internal 320×240 image to post-process. |
| `ps1_quant_enabled` | `global uniform bool` | `[shader_globals]` | Enable quantize (Req 3.1/3.2). |
| `ps1_quant_levels` | `global uniform float` | `[shader_globals]` | Number of levels, passed as float (see note). |
| `ps1_dither_enabled` | `global uniform bool` | `[shader_globals]` | Enable dither (Req 4). |
| `ps1_dither_strength` | `global uniform float` | `[shader_globals]` | Max offset applied before quantize (Req 4.5). |

`source_tex` is **not** serialized in `ps1_viewport.tscn`. It is bound at runtime in
`PS1Viewport._ready()` via
`post_rect.material.set_shader_parameter("source_tex", sub_viewport_a.get_texture())`. A
`ViewportTexture` baked into a scene file is fragile (relative-path-dependent, prone to load-order
breakage when instanced), so the sampler is assigned from **SubViewport A**'s `get_texture()` in code
instead. The four `ps1_*` uniforms above are global and come from `[shader_globals]`; only
`source_tex` is set per-instance in `_ready()`.

How it gets internal-resolution pixel coordinates for Bayer indexing: the shader reads
`ivec2 px = ivec2(FRAGCOORD.xy)` — the fragment's integer pixel coordinate in the render target.
Because the post pass renders into SubViewport B at the internal resolution (one fragment per
internal pixel), those render-target coordinates *are* the internal-resolution pixel coordinates. No
internal-size uniform and no `TEXTURE_PIXEL_SIZE` math are needed: `FRAGCOORD.xy` is the whole
mechanism, and the key invariant holds — `px.x`/`px.y` are internal coords, so `Bayer[y%4][x%4]`
stays locked to the low-res image.

`ps1_quant_levels` is declared **float** in the shader (GLSL ES in Compatibility has no uniform int
hint parity across drivers, and the quantize math uses `n - 1.0` as a float divisor). `PS1Settings`
stores it as an `int` for a clean inspector and casts to float in `apply()`.

Fragment pseudocode (statically typed intent; the guard mirrors `PS1Math`):

```glsl
void fragment() {
    vec3 c = texture(source_tex, UV).rgb;         // sample internal image (A's texture, nearest)

    if (ps1_dither_enabled) {
        ivec2 px = ivec2(FRAGCOORD.xy);                     // internal pixel coords (post pass runs at internal res)
        float threshold = bayer_threshold(px.x, px.y);      // (BAYER[y%4][x%4] + 0.5) / 16.0
        c += (threshold - 0.5) * ps1_dither_strength;       // offset BEFORE quantize (Req 4.5, 4.7)
        c = clamp(c, 0.0, 1.0);                              // clamp before quantize (Req 4.6)
    }

    if (ps1_quant_enabled) {
        float n = max(ps1_quant_levels, 2.0);               // n < 2 guard (Req 3.9)
        float steps = n - 1.0;
        c = floor(c * steps + 0.5) / steps;                 // round-half-up via floor(x + 0.5) (Req 3.1, 3.4)
    }

    COLOR = vec4(c, 1.0);
}
```

Where `bayer_threshold(x, y)` reads the constant 4×4 Bayer matrix at `[y & 3][x & 3]` and returns
`(v + 0.5) / 16.0`. The level index uses `floor(x + 0.5)`, **not** GLSL `round()`: `round()` does
not guarantee round-half-up (GLSL may round half to even), so using `floor(c * steps + 0.5)` here —
and the identical expression in `PS1Math.quantize` and the float32 reference — guarantees the same
deterministic round-half-up across shader and GDScript (Req 3.4).

### Component 3: `PS1Math` additions (new functions in existing file) — Req 3, 4, 5

Three new pure static functions beside the existing `snap_ndc`/`fog_factor`, each statically typed
and under 40 lines (Req 5.5), reading only their parameters (Req 5.1):

| Function | Signature | Behavior |
|---|---|---|
| `quantize` | `static func quantize(c: float, n: int) -> float` | `floor(c * (m - 1) + 0.5) / (m - 1)` where `m = max(n, 2)`; round-half-up at midpoints; result in `[0,1]` (Req 3.3–3.9). |
| `bayer_threshold` | `static func bayer_threshold(col: int, row: int) -> float` | `(BAYER[row & 3][col & 3] + 0.5) / 16.0` (Req 4.1, 4.2, 5.2). |
| `dither` | `static func dither(c: float, col: int, row: int, strength: float) -> float` | `clampf(c + (bayer_threshold(col, row) - 0.5) * strength, 0.0, 1.0)` (Req 4.5, 4.6). |

Pseudocode:

```gdscript
## 4x4 Bayer ordered-dither matrix (Req 4.1). BAYER[row][col].
const BAYER: Array = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]

## 15-bit color banding. Snaps a channel in [0,1] to the nearest of n evenly spaced levels.
static func quantize(c: float, n: int) -> float:
    var m := maxi(n, 2)                      # n < 2 guard: never divide by zero (Req 3.9)
    var steps := float(m - 1)
    return clampf(floor(c * steps + 0.5) / steps, 0.0, 1.0)   # round-half-up via floor(x + 0.5); result in [0,1]

## Ordered-dither threshold for a pixel, in internal-resolution coords (Req 4.2).
static func bayer_threshold(col: int, row: int) -> float:
    var v: int = BAYER[row & 3][col & 3]     # & 3 == mod 4 for non-negative indices
    return (float(v) + 0.5) / 16.0

## Dither offset applied BEFORE quantize, clamped to [0,1] (Req 4.5, 4.6).
static func dither(c: float, col: int, row: int, strength: float) -> float:
    return clampf(c + (bayer_threshold(col, row) - 0.5) * strength, 0.0, 1.0)
```

`quantize` uses `floor(c * steps + 0.5)` rather than GDScript `roundf`: `roundf` rounds half *away
from zero*, and GLSL `round()` may round half *to even*, so neither matches reliably across
languages. Computing the level index as `floor(x + 0.5)` in `PS1Math`, in the shader, and in the
float32 parity reference guarantees identical deterministic round-half-up (Req 3.4).

### Component 4: `PS1Settings` additions (extend existing file) — Req 6

Five new `@export` post fields added beside the existing seven, each with setter-based clamping in
the file's established style, plus an extended `apply()`.

| New member | Signature | Behavior |
|---|---|---|
| `post_enabled` | `@export var post_enabled: bool = true` | Mirrors `ps1_post_enabled`. |
| `internal_resolution` | `@export var internal_resolution: Vector2i = Vector2i(320, 240)` (setter clamps) | Each component clamped `[1, 4096]`; consumed by `PS1Viewport` (Req 6.2, 6.4, 1.4). |
| `quant_enabled` | `@export var quant_enabled: bool = true` | Mirrors `ps1_quant_enabled`. |
| `quant_levels` | `@export var quant_levels: int = 32` (setter clamps) | Clamped `[2, 256]`; cast to float in `apply()` (Req 6.2, 6.4, 3). |
| `dither_enabled` | `@export var dither_enabled: bool = true` | Mirrors `ps1_dither_enabled`. |
| `dither_strength` | `@export var dither_strength: float = 1.0 / 31.0` (setter clamps) | Clamped `[0.0, 1.0]`. Its default `1/31` is just an initial value chosen to equal one 32-level step; it is **independent** of `quant_levels` and does NOT track it — changing `quant_levels` leaves `dither_strength` unchanged (Req 6.2, 6.4, 4.5). |

`apply()` extension (keeps the function under 40 lines by pushing only the five shader uniforms;
`internal_resolution` is handed to the viewport, not a global):

```gdscript
func apply() -> void:
    # ... existing seven renderer-core uniforms stay exactly as-is ...
    RenderingServer.global_shader_parameter_set("ps1_post_enabled", post_enabled)
    RenderingServer.global_shader_parameter_set("ps1_quant_enabled", quant_enabled)
    RenderingServer.global_shader_parameter_set("ps1_quant_levels", float(quant_levels))  # int -> float
    RenderingServer.global_shader_parameter_set("ps1_dither_enabled", dither_enabled)
    RenderingServer.global_shader_parameter_set("ps1_dither_strength", dither_strength)

## internal_resolution and post_enabled are PS1Viewport node properties, not shader globals. The
## PS1Viewport reads post_enabled to choose present-vs-bypass (it CANNOT read the global
## ps1_post_enabled uniform at runtime — that getter is editor-only, per renderer-core). So apply_to
## MUST assign BOTH before calling apply(), so the viewport resizes and switches mode within a frame.
func apply_to(viewport: PS1Viewport) -> void:
    viewport.internal_resolution = internal_resolution
    viewport.post_enabled = post_enabled
    apply()
```

Design points:
- **Why `quant_levels` is int in the resource but float on the wire.** An int gives a clean
  inspector and makes the `[2, 256]` range obvious; the shader divisor is `n - 1.0` (float), and
  Compatibility uniform-int handling is less portable, so `apply()` casts once.
- **Why `internal_resolution` is not a global uniform.** A SubViewport's size is a node property,
  not something a fragment shader reads; routing it through `PS1Viewport` keeps the one-frame resize
  contract (Req 1.3) and avoids a meaningless global.
- **`dither_strength` is independent of `quant_levels`.** The `1/31` default merely happens to equal
  one step at 32 levels; it is not a binding. The setter never recomputes `dither_strength` from
  `quant_levels`, so a user who changes `quant_levels` keeps whatever `dither_strength` they set.
- **Addon isolation (Req 6.5).** The new fields reference only `RenderingServer`, built-in types,
  and `PS1Viewport` (also in the addon), so `PS1Settings` still loads with no game symbol.

### New global shader uniforms (added to `project.godot [shader_globals]`)

| Uniform | Shader type | `[shader_globals]` value | Written by | Requirement |
|---|---|---|---|---|
| `ps1_post_enabled` | `bool` | `true` | `PS1Settings.apply()` | 1.2, 6.1 |
| `ps1_quant_enabled` | `bool` | `true` | `PS1Settings.apply()` | 3.1, 6.1 |
| `ps1_quant_levels` | `float` | `32.0` | `PS1Settings.apply()` (cast from int) | 3.1, 6.1 |
| `ps1_dither_enabled` | `bool` | `true` | `PS1Settings.apply()` | 4.4, 6.1 |
| `ps1_dither_strength` | `float` | `0.032258...` (`1/31`) | `PS1Settings.apply()` | 4.5, 6.1 |

(`Internal_Resolution` is intentionally **not** in this table — it is a SubViewport property on
`PS1Viewport`, per the decision above.)

## Data Models

### `PS1Settings` post fields

| Field | Type | Default | Range | Maps to |
|---|---|---|---|---|
| `post_enabled` | `bool` | `true` | `true`/`false` | global `ps1_post_enabled` |
| `internal_resolution` | `Vector2i` | `(320, 240)` | each component `[1, 4096]` | `PS1Viewport.internal_resolution` (SubViewport size) |
| `quant_enabled` | `bool` | `true` | `true`/`false` | global `ps1_quant_enabled` |
| `quant_levels` | `int` | `32` | `[2, 256]` | global `ps1_quant_levels` (as float) |
| `dither_enabled` | `bool` | `true` | `true`/`false` | global `ps1_dither_enabled` |
| `dither_strength` | `float` | `1/31 ≈ 0.03226` (independent of `quant_levels`) | `[0.0, 1.0]` | global `ps1_dither_strength` |

### Bayer matrix constant (exact values, Req 4.1)

The 4×4 Bayer ordered-dither matrix, `BAYER[row][col]`, rows top→bottom, each holding `0..15`
exactly once:

```
row 0: [ 0,  8,  2, 10]
row 1: [12,  4, 14,  6]
row 2: [ 3, 11,  1,  9]
row 3: [15,  7, 13,  5]
```

Thresholds `(v + 0.5) / 16.0` for `v = 0..15` form the 16 distinct values
`{0.03125, 0.09375, 0.15625, …, 0.96875}`, all strictly inside `(0, 1)` (Req 4.2, 4.3).

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a
system — essentially, a formal statement about what the system should do. Properties serve as the
bridge between human-readable specifications and machine-verifiable correctness guarantees.*

These are the property-based-testing targets drawn from Requirements 3, 4, and 5, stated over
`PS1Math` (the pure mirror of the post shader math). Property reflection was applied to remove
overlap: the range criterion 3.8 and the 32-level membership criterion 3.5 both fall out of the
step-mapping in P1/P3, so they are folded in rather than given separate properties; the dither
"before quantize / clamp before quantize" criteria 4.5–4.7 collapse into one ordering+clamp property
(P6). Parity (P8) is anchored against a **float32 reference** exactly as the renderer-core snap
parity test was, because the shader runs in 32-bit float while GDScript `float` is 64-bit double.

### Property 1: Quantize maps to the nearest level

*For any* channel value `c` in `[0.0, 1.0]` and *any* level count `n >= 2`,
`PS1Math.quantize(c, n)` SHALL equal `floor(c * (n - 1) + 0.5) / (n - 1)` within `1.0e-6`, i.e. the
nearest of the `n` evenly spaced levels `i / (n - 1)`.

**Validates: Requirements 3.1, 3.3, 3.5**

### Property 2: Quantize round-half-up at midpoints

*For any* `n` such that `n - 1` is a power of two (i.e. `n` in `{2, 3, 5, 9, 17, 33, 65, 129}`) and
*any* level index `i` in `0 .. n - 2`, the test MUST construct its input so that the product
`c * (n - 1)` is **exactly** `i + 0.5` — i.e. choose integer `i` and such an `n`, then set
`c = (i + 0.5) / (n - 1)`. Because `quantize` computes `floor(c * (n - 1) + 0.5)`, an exact half
`i + 0.5` becomes `floor(i + 1.0) = i + 1`, so `PS1Math.quantize(c, n)` SHALL return the **upper**
level `(i + 1) / (n - 1)` within `1.0e-6` (round half up), deterministically in both double and
float32.

Note: restricting `n` so that `n - 1` is a power of two is what makes the construction exact, and
that exactness — not merely the use of `floor(x + 0.5)` — is the point. The division
`(i + 0.5) / (n - 1)` is only exactly representable in binary floating point when `n - 1` is a power
of two: then the numerator is a half-integer and the denominator is a power of two, so `c` is exact
and `c * (n - 1)` reconstructs exactly `i + 0.5`. For arbitrary `n`, that division is inexact — about
1,076 of the 32,640 naively computed midpoints across `n` in `[2, 256]` land just *below* the true
half, so `floor(x + 0.5)` rounds *down* and the test spuriously fails. Pinning `n - 1` to a power of
two makes the exact-half contract hold identically in double and in float32, so every one of the 255
`(n, i)` cases passes deterministically. The test MUST build the half this way and MUST NOT feed
arbitrary "midpoint-ish" values.

**Validates: Requirements 3.4**

### Property 3: Quantize output is a valid level in range

*For any* `c` in `[0.0, 1.0]` and *any* `n >= 2`, `PS1Math.quantize(c, n)` SHALL return a value in
`[0.0, 1.0]` that is exactly one of the levels `i / (n - 1)` for integer `i` in `0 .. n - 1`, and
whose absolute difference from `c` is at most half a step (`0.5 / (n - 1)`), all within `1.0e-6`.

**Validates: Requirements 3.5, 3.6, 3.8**

### Property 4: Quantize is idempotent

*For any* `c` in `[0.0, 1.0]` and *any* `n >= 2`,
`PS1Math.quantize(PS1Math.quantize(c, n), n)` SHALL equal `PS1Math.quantize(c, n)` within `1.0e-6`
(quantizing an already-quantized value changes nothing).

**Validates: Requirements 3.7**

### Property 5: Quantize guards level counts below two

*For any* `c` in `[0.0, 1.0]` and *any* `n < 2` (including `n <= 0`), `PS1Math.quantize(c, n)` SHALL
treat `n` as `2`, returning exactly `0.0` or `1.0` with no division error.

**Validates: Requirements 3.9**

### Property 6: Dither offsets before quantize and stays in range

*For any* `c` in `[0.0, 1.0]`, *any* integer pixel coordinates `col`, `row`, and *any* strength in
`[0.0, 1.0]`, `PS1Math.dither(c, col, row, strength)` SHALL equal
`clamp(c + (bayer_threshold(col, row) - 0.5) * strength, 0.0, 1.0)`, producing a value in
`[0.0, 1.0]` that is the dithered-and-clamped input (never the raw input once passed to quantize).

**Validates: Requirements 4.5, 4.6, 4.7**

### Property 7: Bayer thresholds are correct, distinct, and bounded

*For any* integer pixel coordinates `col`, `row`, `PS1Math.bayer_threshold(col, row)` SHALL equal
`(BAYER[row mod 4][col mod 4] + 0.5) / 16.0` within `1.0e-6`; and across the 16 matrix cells the
thresholds SHALL be 16 distinct values (pairwise difference `> 1.0e-6`), each strictly within
`(0.0, 1.0)`.

**Validates: Requirements 4.1, 4.2, 4.3, 5.2**

### Property 8: Quantize/dither parity with the shader (float32 reference)

*For any* `c` in `[0.0, 1.0]`, `n` in `[2, 256]`, pixel coords, and strength in `[0.0, 1.0]`, the
`PS1Math` quantize/dither output SHALL match a **single-precision (float32) reference** that mirrors
the `ps1_post.gdshader` math. The reference MUST coerce every intermediate through a 32-bit float
(via a `PackedFloat32Array` round-trip, as the renderer-core snap parity test does) and MUST compute
the level index with `floor(x + 0.5)` — never comparing double-precision output directly against
single-precision output.

`PS1Math.quantize` runs in **double** precision while the reference runs in **float32**, so near a
half-step level boundary the two precisions can select *adjacent* levels and legitimately differ by
a full quantization step (≈ `1/31` at 32 levels), far above `1.0e-4`. The property MUST therefore
carve out that boundary: for the **quantize** part, inputs within `1.0e-5` of a half-step level
boundary are either excluded from the strict `1.0e-4` comparison, OR a difference of at most one
quantization step (`1 / (n - 1)`) is accepted there. The **dither** part of parity keeps the strict
`1.0e-4` tolerance everywhere, because the dither offset has no boundary snap.

**Validates: Requirements 3.1, 3.4, 4.5, 5.3, 5.4**

### Property 9: Post math functions are pure and deterministic

*For any* inputs, evaluating `PS1Math.quantize`, `bayer_threshold`, or `dither` repeatedly with the
same arguments SHALL return bit-identical results, depending on no scene node, GPU resource, global
uniform, or external mutable state.

**Validates: Requirements 5.1**

## Error Handling

| Condition | Where | Handling | Requirement |
|---|---|---|---|
| `quant_levels < 2` (incl. `0`, negative) | `PS1Math.quantize`, shader | `m = max(n, 2)` floors the divisor so `m - 1 >= 1`; result is `0.0` or `1.0`, no divide-by-zero. | 3.9 |
| `internal_resolution` component outside `[1, 4096]` | `PS1Settings` setter + `PS1Viewport` setter | Each component clamped to the nearest bound before the SubViewport is resized. | 1.4, 6.4 |
| Dither pushes a channel outside `[0, 1]` | `PS1Math.dither`, shader | `clamp(..., 0.0, 1.0)` applied after the offset and **before** quantize, so quantize never sees an out-of-range value. | 4.6, 4.7 |
| `dither_strength`/`quant_levels` set out of range | `PS1Settings` setters | Clamped to nearest bound before `apply()` writes the uniform. | 6.4 |
| Post shader fails to compile | demo scene / `PS1Viewport` | The compile error is reported (engine log / `push_error`) and the scene content (SubViewport + 3D meshes) is left present and rendering so the failure is diagnosable; the pipeline does not free or hide content. | 7.5 |
| Window aspect ≠ internal aspect (not 4:3) | `PS1Viewport` present handler | Image is scaled to preserve the internal aspect, centered, and the uncovered margins show the constant letterbox color. | 2.2, 2.3 |
| Renderer feature availability | shaders / viewport settings | Only `canvas_item` shader features, a `sampler2D`, nearest filtering, and a `SubViewport` are used — all Compatibility-safe; no Forward+/Mobile-only code path. No multithreading or cross-origin isolation required. | 8.1, 8.2, 8.4 |

## Testing Strategy

### Dual approach

- **Property-based tests** (primary) cover P1–P9 over many generated inputs — the heart of Req 5.
- **Example / edge-case tests** cover specific non-universal behaviors: `quantize` with `n < 2`
  (Req 3.9), Bayer matrix uniqueness/range as a fixed 16-cell check (Req 4.1–4.3), `quantize`
  idempotence at known levels, and `PS1Settings` post-field clamping at exact bounds (Req 6.4) and
  standalone load (Req 6.5).
- **Integration / smoke checks** cover GPU/engine behavior that pure math cannot: the post shader
  compiles with zero errors when the demo loads (Req 7.4, 8.1), the SubViewport is 320×240 and
  resizes within a frame (Req 1.1, 1.3), and `PS1Settings.apply()` runs without error.

### Tooling and configuration

- **Framework:** gdUnit4 (the project's framework; do not hand-roll PBT). New suite
  `game/tests/test_ps1_post_math.gd` extends `GdUnitTestSuite`.
- **Fuzzers:** gdUnit4 `FloatFuzzer` for input generation, following the renderer-core suite's
  pattern (map `FloatFuzzer(0, 1)` samples into the needed ranges).
- **Iterations:** at least **500** per property (`const FUZZER_ITERATIONS := 500`).
- **Seed:** fixed (`const FUZZER_SEED := 42`) so divergences replay deterministically.
- **Fuzzer parameter names** must be exactly `fuzzer` / `fuzzer_iterations` / `fuzzer_seed` (read by
  the gdUnit4 runner off the test signature), asserted inside each test to keep them referenced.
- **float32 reference:** reuse the `_to_f32` helper (a `PackedFloat32Array` round-trip) so the
  parity test (P8) compares `PS1Math` against a float32-coerced mirror of the shader, exactly as the
  renderer-core snap parity test did. The reference computes the quantize level index with
  `floor(x + 0.5)` (matching shader and `PS1Math`), and the P8 comparison carves out the half-step
  boundary (see Property 8) because double-vs-float32 can pick adjacent levels there. This is
  required, not optional.
- **Headless run:** via `game/addons/gdUnit4/runtest.cmd ... --ignoreHeadlessMode` (gdUnit4 needs
  the flag to run headless). `PS1Math` touches no GPU, so the math suite is fully deterministic
  headless.
- **Per-test tag:** each property test carries a comment
  `# Feature: ps1-post-process, Property N: <property text>` linking it to this document.
- **One property, one test:** each of P1–P9 is implemented by a single property-based test.

### Generator ranges

| Property | Generated inputs |
|---|---|
| P1, P3, P4 | `c` in `[0, 1]`; `n` in `[2, 256]` |
| P2 | `n` in `{2, 3, 5, 9, 17, 33, 65, 129}` (so `n - 1` is a power of two); level index `i` in `0 .. n - 2`; feed the **exact** half `c = (i + 0.5)/(n-1)` so `c*(n-1)` is exactly `i + 0.5` — 255 total cases, enumerated **exhaustively** (not fuzzed), each exact in both double and float32 (never arbitrary midpoint-ish values) |
| P5 | `c` in `[0, 1]`; `n` in `[-8, 1]` (sub-2, incl. zero/negative) |
| P6 | `c` in `[0, 1]`; `col`, `row` in a wide int range; `strength` in `[0, 1]` |
| P7 | `col`, `row` in a wide int range (exercises the `mod 4` wrap) + a fixed 16-cell distinctness/range scan |
| P8 | `c` in `[0, 1]`; `n` in `[2, 256]`; `col`, `row`; `strength` in `[0, 1]` — compared to float32 reference within `0.0001`, with the quantize half-step boundary carve-out (exclude inputs within `1.0e-5` of a boundary, or accept ≤ one step `1/(n-1)` there); dither part stays strict `0.0001` |
| P9 | same generators; call twice, assert bit-identical |

### Edge-case / example tests (not property-based)

- `quantize(c, n)` for `n = 0, 1, -5` returns `0.0`/`1.0` only (Req 3.9).
- The 16 Bayer thresholds are pairwise distinct and all in `(0, 1)` (Req 4.2, 4.3) — a fixed scan.
- `PS1Settings` clamps `internal_resolution`, `quant_levels`, `dither_strength` at and beyond both
  bounds (Req 6.4); `PS1Settings` loads standalone with no game symbol (Req 6.5).

### What is inherently manual (be honest about it)

The **visual look** — that the image is genuinely low-res and blocky, that gradients show the 32-step
banding, and that the dither grain reads as fine checker rather than stripes — is a **human
eye-check**, the same way renderer-core task 1.4 was a manual visual confirmation. Headless gdUnit4
can verify that the post shader *compiles*, that the demo *scene loads*, that the SubViewport is the
right size, and that `PS1Settings.apply()` *runs and pushes values* — but it cannot assert the
pixels *look* PS1. The demo scene (Req 7.1, 7.2) exists precisely so a human can confirm all three
quirks in one frame and toggle each live (Req 7.3).

The eye-check MUST also confirm **image orientation**: the presented image must **not** be vertically
flipped (upside down) or mirrored. Sampling a Godot `ViewportTexture` across viewports can introduce
a Y-flip depending on settings, and headless tests cannot judge orientation. If the image is upside
down, the fix is to flip V in the post shader's UV (or set the appropriate `flip_v`), and that fix
must be verified by eye.

Additionally, the **editor-only `global_shader_parameter_get` limitation** found during
`ps1-renderer-core` means live-uniform **read-back is not assertable in a headless run**: a headless
test can call `apply()` and confirm it does not error, but it cannot reliably read the value back
from the rendering server to assert it changed. Live-update correctness (Req 6.3, 1.3) is therefore
confirmed by the manual demo toggles, not by a headless read-back assertion.

### Compatibility / performance checks (Req 8)

- Load the demo under gl_compatibility and confirm zero shader-compile errors (Req 8.1) — this is
  the authoritative Compatibility check, run in both editor and a headless scene-load smoke test.
- The 60fps-in-browser target (Req 8.3) is validated manually in a web build during the later
  `web-export` spec; this spec only ensures no feature outside the single-threaded Compatibility
  subset is used (Req 8.2, 8.4).

## Requirement-to-design traceability

| Requirement | Design coverage |
|---|---|
| 1 Low-res SubViewport | Architecture (render-at-internal-res); `PS1Viewport` (SubViewport size, resize, clamp); presentation decision (b); Error Handling (resolution clamp); bypass path |
| 2 Nearest upscale + letterbox | Presentation decision (b); `PS1Viewport` present handler (nearest, aspect, letterbox, integer blocks); Error Handling (aspect ≠ 4:3) |
| 3 15-bit quantization | `ps1_post.gdshader` quantize branch; `PS1Math.quantize`; Properties 1–5; Error Handling (n<2 guard); Data Models (uniforms) |
| 4 4×4 Bayer dither before quantize | `ps1_post.gdshader` dither branch (internal-res pixel coords); `PS1Math.bayer_threshold`/`dither`; Bayer constant; Properties 6, 7; Error Handling (clamp-before-quantize) |
| 5 PS1Math parity | `PS1Math` additions (pure, <40 lines); Properties 8, 9; Testing Strategy (float32 reference, 500+ iters, fixed seed, tags) |
| 6 Live-tunable settings | `PS1Settings` additions + `apply()`/`apply_to`; Data Models (post fields + uniforms); Error Handling (clamping); live-update note + manual read-back caveat |
| 7 Demonstration scene | Demo scene (`ps1_post_demo`) reusing cube via `PS1Viewport`; Error Handling (compile-failure leaves content); Testing Strategy (manual visual + headless scene-load smoke) |
| 8 Compatibility / web | Presentation decision rationale (Compatibility-safe features); Error Handling (renderer availability); Testing Strategy (compile check, Compatibility subset, 60fps deferred to web-export) |
