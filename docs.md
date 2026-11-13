Here's the surface shader. It's split into one shared include file plus two small shaders. Godot can't switch per-vertex lighting on and off from a setting, so the addon swaps between the two shaders to toggle it. Every other quirk uses **global shader uniforms**. One setting change updates every PS1 material in the scene live.

### `game/addons/ps1_resurrect/shaders/ps1_surface.gdshaderinc`
```glsl
// PS1 Resurrect: shared surface logic. Each quirk names the PS1 hardware limit it recreates.

// Global toggles. Defined in project.godot under [shader_globals].
global uniform bool ps1_snap_enabled;
global uniform vec2 ps1_snap_resolution;
global uniform bool ps1_affine_enabled;
global uniform bool ps1_fog_enabled;
global uniform vec4 ps1_fog_color : source_color;
global uniform float ps1_fog_near;
global uniform float ps1_fog_far;

// Per-material settings.
// Blocky textures: the PS1 had no texture filtering or mipmaps.
uniform sampler2D albedo_texture : source_color, filter_nearest, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);
uniform bool use_vertex_color = false;
// Color-key transparency for fences, grates and foliage.
uniform bool alpha_cutout = false;

varying vec3 affine_uv;
varying float fog_amount;

void vertex() {
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * view_pos;

	// Vertex jitter: the GTE used fixed-point math with no subpixel precision.
	if (ps1_snap_enabled && clip.w > 0.0) {
		vec2 half_res = ps1_snap_resolution * 0.5;
		clip.xy = floor(clip.xy / clip.w * half_res + 0.5) / half_res * clip.w;
	}
	POSITION = clip;

	// Texture warping: no perspective correction. Store UV * w and divide per pixel.
	affine_uv = vec3((UV * uv_scale + uv_offset) * clip.w, clip.w);

	// Depth cueing: the GTE faded colors toward a far color per vertex.
	float range = max(ps1_fog_far - ps1_fog_near, 0.0001);
	fog_amount = ps1_fog_enabled ? clamp((-view_pos.z - ps1_fog_near) / range, 0.0, 1.0) : 0.0;
}

void fragment() {
	vec2 uv = ps1_affine_enabled ? affine_uv.xy / affine_uv.z : UV * uv_scale + uv_offset;
	vec4 col = texture(albedo_texture, uv) * albedo_color;
	if (use_vertex_color) {
		col *= COLOR;
	}
	if (alpha_cutout && col.a < 0.5) {
		discard;
	}
	// Fog replaces lit color so distant surfaces fade to the fog color, not to black.
	ALBEDO = col.rgb * (1.0 - fog_amount);
	EMISSION = ps1_fog_color.rgb * fog_amount;
	ROUGHNESS = 1.0;
}
```

### `game/addons/ps1_resurrect/shaders/ps1_surface.gdshader` (default)
```glsl
shader_type spatial;
// Gouraud lighting: the PS1 calculated lighting per vertex.
render_mode vertex_lighting, cull_back, diffuse_lambert, specular_disabled, fog_disabled;
#include "res://addons/ps1_resurrect/shaders/ps1_surface.gdshaderinc"
```

### `game/addons/ps1_resurrect/shaders/ps1_surface_pixel_lit.gdshader` (Gouraud lighting off)
```glsl
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled, fog_disabled;
#include "res://addons/ps1_resurrect/shaders/ps1_surface.gdshaderinc"
```

### Add to `game/project.godot`
The shaders won't compile until these globals exist.
```ini
[shader_globals]

ps1_snap_enabled={"type": "bool", "value": true}
ps1_snap_resolution={"type": "vec2", "value": Vector2(320, 240)}
ps1_affine_enabled={"type": "bool", "value": true}
ps1_fog_enabled={"type": "bool", "value": true}
ps1_fog_color={"type": "color", "value": Color(0.03, 0.035, 0.04, 1)}
ps1_fog_near={"type": "float", "value": 2.0}
ps1_fog_far={"type": "float", "value": 15.0}
```

### `game/addons/ps1_resurrect/ps1_math.gd` (mirror for tests)
Your steering requires this. It has the same formulas as the shader, so gdUnit4 can test them.
```gdscript
class_name PS1Math
extends RefCounted
## Pure GDScript copies of the shader math. Keep in sync with ps1_surface.gdshaderinc.


## Vertex jitter. Snaps a normalized device position to the pixel grid.
static func snap_ndc(ndc: Vector2, resolution: Vector2) -> Vector2:
	var half_res := resolution * 0.5
	return (ndc * half_res + Vector2(0.5, 0.5)).floor() / half_res


## Depth cueing. Returns 0 at the near distance and 1 at the far distance.
static func fog_factor(depth: float, near: float, far: float) -> float:
	return clampf((depth - near) / maxf(far - near, 0.0001), 0.0, 1.0)
```

### Toggling at runtime
`PS1Settings` or the toggle menu calls this to switch a quirk:
```gdscript
RenderingServer.global_shader_parameter_set("ps1_snap_enabled", false)
```

### Notes
- **Requires Godot 4.4 or newer.** `vertex_lighting` only works from 4.4.
- **Subdivide large flat surfaces** such as floors and walls. With per-vertex lighting a flashlight can't light the middle of a big quad that has only 4 vertices. My earlier web demo used a 1 metre grid.
- **Lower the snap resolution for more wobble.** Setting `ps1_snap_resolution` to 160x120 exaggerates the jitter without changing the actual render resolution.
- **One-sided surfaces only.** Everything uses `cull_back`. If you need double-sided meshes like hanging cloth, add a third tiny shader with `cull_disabled`.
- **Not tested yet.** There's no Godot editor in this session, so I couldn't compile it. Have Kiro run it on a test cube as the first task of `ps1-renderer-core`. Also write the snap property tests against `PS1Math`. Paste any shader errors here and I'll fix them.
- **Disclosure.** Log this shader in `docs/kiro-usage.md`, as your `AGENTS.md` requires.