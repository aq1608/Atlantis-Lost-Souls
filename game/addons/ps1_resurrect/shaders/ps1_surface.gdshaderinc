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
