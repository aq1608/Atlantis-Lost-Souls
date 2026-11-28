shader_type spatial;
// Ship corridor surface. Same PS1 behaviour as addons/ps1_resurrect/shaders/ps1_surface.gdshaderinc
// (vertex snap, affine texture warp, per-vertex depth-cue fog, nearest filtering, Gouraud lighting),
// but the UVs come from world space instead of the BoxMesh atlas, so that:
//   - textures keep one texel density (uv_scale tiles per metre) on every box, whatever its size;
//   - a wall face is two-tone: lower_tex below band_top (world y), upper_tex above it;
//   - an up-facing face uses deck_tex and a down-facing face uses ceil_tex.
// One material can therefore cover a whole corridor segment (floor, walls and ceiling).
// Written by Claude (see docs/kiro-usage.md). The addon itself is not modified.
render_mode vertex_lighting, cull_back, diffuse_lambert, specular_disabled, fog_disabled;

// Global toggles, defined in project.godot under [shader_globals] (shared with the addon).
global uniform bool ps1_snap_enabled;
global uniform vec2 ps1_snap_resolution;
global uniform bool ps1_affine_enabled;
global uniform bool ps1_fog_enabled;
global uniform vec4 ps1_fog_color : source_color;
global uniform float ps1_fog_near;
global uniform float ps1_fog_far;

uniform sampler2D upper_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D lower_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D deck_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D ceil_tex : source_color, filter_nearest, repeat_enable;
// The same tints as the grey-box ShaderMaterial_wall / ShaderMaterial_floor, so the mood matches.
uniform vec4 wall_tint : source_color = vec4(0.6, 0.6, 0.6, 1.0);
uniform vec4 floor_tint : source_color = vec4(0.5, 0.5, 0.55, 1.0);
// World height (m) where the lower paint band ends.
uniform float band_top = 1.0;
// Texture repeats per metre (64 px textures, so 1.0 means 64 texels per metre).
uniform float uv_scale = 1.0;

varying vec3 affine_uv;
varying vec2 plain_uv;
varying float fog_amount;
varying vec3 world_pos;
varying flat int face; // 0 floor (up), 1 ceiling (down), 2 wall

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 uv;
	if (n.y > 0.5) {
		face = 0;
		uv = world_pos.xz;
	} else if (n.y < -0.5) {
		face = 1;
		uv = world_pos.xz;
	} else {
		face = 2;
		uv = vec2(abs(n.x) > abs(n.z) ? world_pos.z : world_pos.x, -world_pos.y);
	}
	uv *= uv_scale;

	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * view_pos;
	// Vertex jitter: the GTE used fixed-point math with no subpixel precision.
	if (ps1_snap_enabled && clip.w > 0.0) {
		vec2 half_res = ps1_snap_resolution * 0.5;
		clip.xy = floor(clip.xy / clip.w * half_res + 0.5) / half_res * clip.w;
	}
	POSITION = clip;

	// Texture warping: no perspective correction.
	affine_uv = vec3(uv * clip.w, clip.w);
	plain_uv = uv;

	// Depth cueing: fade toward the fog colour per vertex.
	float range = max(ps1_fog_far - ps1_fog_near, 0.0001);
	fog_amount = ps1_fog_enabled ? clamp((-view_pos.z - ps1_fog_near) / range, 0.0, 1.0) : 0.0;
}

void fragment() {
	vec2 uv = ps1_affine_enabled ? affine_uv.xy / affine_uv.z : plain_uv;
	vec3 col;
	if (face == 0) {
		col = texture(deck_tex, uv).rgb * floor_tint.rgb;
	} else if (face == 1) {
		col = texture(ceil_tex, uv).rgb * floor_tint.rgb;
	} else {
		vec3 paint = world_pos.y < band_top ? texture(lower_tex, uv).rgb : texture(upper_tex, uv).rgb;
		col = paint * wall_tint.rgb;
	}
	ALBEDO = col * (1.0 - fog_amount);
	EMISSION = ps1_fog_color.rgb * fog_amount;
	ROUGHNESS = 1.0;
}
