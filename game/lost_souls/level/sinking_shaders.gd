## Shader source for the sinking shot, kept apart so sinking_shot.gd stays under the line limit.
class_name SinkingShaders
extends RefCounted

## The sea: the addon's snap and fog lines, a vertex wave from `elapsed` (no TIME, so the shot is
## deterministic), a Moon strip, double-sided. wave_amp mirrors SinkingMath.wave_height.
const SEA: String = """
shader_type spatial;
render_mode cull_disabled, vertex_lighting, specular_disabled, fog_disabled;
global uniform bool ps1_snap_enabled;
global uniform vec2 ps1_snap_resolution;
global uniform bool ps1_fog_enabled;
global uniform vec4 ps1_fog_color : source_color;
global uniform float ps1_fog_near;
global uniform float ps1_fog_far;
uniform float elapsed = 0.0;
uniform float wave_amp = 0.4;
uniform float crest : hint_range(0.0, 1.0) = 0.0;
uniform float cap_threshold = 1.0;
uniform vec4 foam_color : source_color = vec4(0.80, 0.84, 0.88, 1.0);
uniform float fog_mix = 1.0;
uniform vec4 albedo_color : source_color = vec4(0.22, 0.30, 0.40, 1.0);
uniform vec4 moon_color : source_color = vec4(0.80, 0.88, 0.95, 1.0);
uniform vec2 moon_dir = vec2(-0.7, -0.7);
uniform float back_face_dim : hint_range(0.0, 1.0) = 0.25;
varying float fog_amount;
varying vec2 world_xz;

float shape(float v) {
	return (v + crest * (2.0 * v * v - 1.0)) / (1.0 + crest);
}

void vertex() {
	VERTEX.y += wave_amp * (shape(sin(VERTEX.x * 0.21 + elapsed * 0.9))
		+ shape(sin(VERTEX.z * 0.17 + elapsed * 0.7))) * 0.5;
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * view_pos;
	if (ps1_snap_enabled && clip.w > 0.0) {
		vec2 half_res = ps1_snap_resolution * 0.5;
		clip.xy = floor(clip.xy / clip.w * half_res + 0.5) / half_res * clip.w;
	}
	POSITION = clip;
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float range = max(ps1_fog_far - ps1_fog_near, 0.0001);
	float fog = clamp((-view_pos.z - ps1_fog_near) / range, 0.0, 1.0);
	fog_amount = (ps1_fog_enabled ? fog : 0.0) * fog_mix;
}

void fragment() {
	vec2 dir = world_xz / max(length(world_xz), 1.0);
	vec2 moon = normalize(moon_dir);
	vec2 perp = vec2(-moon.y, moon.x);
	float moon_band = (1.0 - smoothstep(0.0, 0.3, abs(dot(dir, perp)))) * step(0.0, dot(dir, moon));
	float band = FRONT_FACING ? moon_band : 0.0;
	vec3 base = FRONT_FACING ? albedo_color.rgb : albedo_color.rgb * back_face_dim;
	float n = 0.5 * (shape(sin(world_xz.x * 0.21 + elapsed * 0.9))
		+ shape(sin(world_xz.y * 0.17 + elapsed * 0.7)));
	float speck = sin(world_xz.x * 2.9 + elapsed * 1.1) * sin(world_xz.y * 3.3 - elapsed * 0.8);
	float cap = FRONT_FACING ? step(cap_threshold, n) * step(0.3, speck) : 0.0;
	ALBEDO = mix(base, moon_color.rgb, band);
	ALBEDO = mix(ALBEDO, foam_color.rgb, cap) * (1.0 - fog_amount);
	EMISSION = ps1_fog_color.rgb * fog_amount + moon_color.rgb * band * 0.35 * (1.0 - fog_amount);
	ROUGHNESS = 1.0;
}
"""

## The exterior sea (task 16.8): the Sea_Grid vertices are mapped to the nodes of SinkingMath, the
## height is the Swell plus the Breakers plus the Final_Surge, and the tint is chosen per vertex
## from the height (dark troughs, lighter crests). Every @NAME@ is filled by exterior_sea_code().
## Pure function of the uniforms: no TIME.
const EXTERIOR_SEA_TEMPLATE: String = """
shader_type spatial;
render_mode cull_disabled, vertex_lighting, specular_disabled, fog_disabled;
global uniform bool ps1_snap_enabled;
global uniform vec2 ps1_snap_resolution;
global uniform bool ps1_fog_enabled;
global uniform vec4 ps1_fog_color : source_color;
global uniform float ps1_fog_near;
global uniform float ps1_fog_far;
uniform float elapsed = 0.0;
uniform float wave_amp = 0.8;
uniform float crest : hint_range(0.0, 1.0) = 0.0;
uniform float cap_threshold = 1.0;
uniform float surge = 0.0;
uniform vec3 breaker_a = vec3(0.0);
uniform vec3 breaker_h = vec3(0.0);
uniform vec4 trough_color : source_color = vec4(0.10, 0.14, 0.20, 1.0);
uniform vec4 crest_color : source_color = vec4(0.34, 0.44, 0.56, 1.0);
uniform vec4 foam_color : source_color = vec4(0.80, 0.84, 0.88, 1.0);
uniform vec4 moon_color : source_color = vec4(0.80, 0.88, 0.95, 1.0);
uniform vec2 moon_dir = vec2(-0.7, -0.7);
uniform float back_face_dim : hint_range(0.0, 1.0) = 0.25;
uniform float fog_mix = 1.0;
const float A_NODES[@A_COUNT@] = float[](@A_NODES@);
const float C_NODES[@C_COUNT@] = float[](@C_NODES@);
const vec2 VIEW_AXIS = vec2(@VIEW_X@, @VIEW_Y@);
const vec2 CROSS_AXIS = vec2(@CROSS_X@, @CROSS_Y@);
varying float tint;
varying float fog_amount;
varying vec2 world_xz;

float shape(float v) {
	return (v + crest * (2.0 * v * v - 1.0)) / (1.0 + crest);
}

float swell_norm(vec2 ac) {
	float r = length(ac);
	float env = mix(@ENV_MIN@, 1.0, 1.0 - smoothstep(@ENV_R0@, @ENV_R1@, r));
	float near_wave = shape(sin(@SWELL_K@ * ac.x - @SWELL_W@ * elapsed));
	float far_wave = shape(sin(@HORIZON_K@ * ac.y));
	float far_weight = smoothstep(@HORIZON_R0@, @HORIZON_R1@, r) * @HORIZON_WEIGHT@;
	return env * @NEAR_WEIGHT@ * near_wave + far_weight * far_wave;
}

float cell_hash(vec3 cell, float flicker_step) {
	vec3 shifted = cell + vec3(flicker_step * 17.0, 0.0, 0.0);
	return fract(sin(dot(shifted, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

float hump(float u) {
	float w = 1.0 - u * u;
	return abs(u) >= 1.0 ? 0.0 : w * w;
}

float sea_height(vec2 ac) {
	float across = 1.0 - smoothstep(@BREAK_W0@, @BREAK_W1@, abs(ac.y));
	float total = wave_amp * swell_norm(ac);
	for (int k = 0; k < 3; k++) {
		total += breaker_h[k] * hump((ac.x - breaker_a[k]) / @BREAK_HALF_LENGTH@) * across;
	}
	return total + surge * (1.0 - smoothstep(@SURGE_R0@, @SURGE_R1@, length(ac)));
}

void vertex() {
	int i = int(round((VERTEX.x + 0.5) * @A_CELLS@.0));
	int j = int(round((VERTEX.z + 0.5) * @C_CELLS@.0));
	vec2 ac = vec2(A_NODES[i], C_NODES[j]);
	float h = sea_height(ac);
	vec2 xz = VIEW_AXIS * ac.x + CROSS_AXIS * ac.y;
	VERTEX = vec3(xz.x, h, xz.y);
	tint = clamp((h / max(wave_amp, 0.01) + 1.0) * 0.5, 0.0, 1.0);
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * view_pos;
	if (ps1_snap_enabled && clip.w > 0.0) {
		vec2 half_res = ps1_snap_resolution * 0.5;
		clip.xy = floor(clip.xy / clip.w * half_res + 0.5) / half_res * clip.w;
	}
	POSITION = clip;
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float range = max(ps1_fog_far - ps1_fog_near, 0.0001);
	float fog = clamp((-view_pos.z - ps1_fog_near) / range, 0.0, 1.0);
	fog_amount = (ps1_fog_enabled ? fog : 0.0) * fog_mix;
}

void fragment() {
	vec2 dir = world_xz / max(length(world_xz), 1.0);
	vec2 moon = normalize(moon_dir);
	vec2 perp = vec2(-moon.y, moon.x);
	float moon_band = (1.0 - smoothstep(0.0, 0.3, abs(dot(dir, perp)))) * step(0.0, dot(dir, moon));
	float band = FRONT_FACING ? moon_band : 0.0;
	vec3 sea_rgb = mix(trough_color.rgb, crest_color.rgb, tint);
	vec3 base = FRONT_FACING ? sea_rgb : sea_rgb * back_face_dim;
	float n = swell_norm(vec2(dot(world_xz, VIEW_AXIS), dot(world_xz, CROSS_AXIS)));
	vec3 cap_cell = vec3(floor(world_xz.x / @CAP_CELL@), 0.0, floor(world_xz.y / @CAP_CELL@));
	float speck = cell_hash(cap_cell, floor(elapsed * @CAP_FLICKER_HZ@));
	float cap = FRONT_FACING ? step(cap_threshold, n) * step(speck, @CAP_COVERAGE@ - 0.000001) : 0.0;
	ALBEDO = mix(base, moon_color.rgb, band);
	ALBEDO = mix(ALBEDO, foam_color.rgb, cap) * (1.0 - fog_amount);
	EMISSION = ps1_fog_color.rgb * fog_amount + moon_color.rgb * band * 0.35 * (1.0 - fog_amount);
	ROUGHNESS = 1.0;
}
"""

## The Foam_Shader (task 16.9): every white-water mesh. World-space cells of FOAM_CELL_M that are
## either white or discarded (hard edges, no alpha, no gradient), re-drawn FOAM_FLICKER_HZ times a
## second from `elapsed` (no TIME). The hash mirrors SinkingMath.foam_hash. Unshaded, so the fog
## is mixed into ALBEDO (EMISSION is ignored by unshaded materials).
const FOAM: String = (
	"""
shader_type spatial;
render_mode cull_disabled, unshaded, fog_disabled;
global uniform bool ps1_snap_enabled;
global uniform vec2 ps1_snap_resolution;
global uniform bool ps1_fog_enabled;
global uniform vec4 ps1_fog_color : source_color;
global uniform float ps1_fog_near;
global uniform float ps1_fog_far;
uniform float elapsed = 0.0;
uniform float coverage : hint_range(0.0, 1.0) = 0.5;
uniform vec4 foam_color : source_color = vec4(0.80, 0.84, 0.88, 1.0);
varying float fog_amount;
varying vec3 world_pos;

float cell_hash(vec3 cell, float flicker_step) {
	vec3 shifted = cell + vec3(flicker_step * 17.0, 0.0, 0.0);
	return fract(sin(dot(shifted, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void vertex() {
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * view_pos;
	if (ps1_snap_enabled && clip.w > 0.0) {
		vec2 half_res = ps1_snap_resolution * 0.5;
		clip.xy = floor(clip.xy / clip.w * half_res + 0.5) / half_res * clip.w;
	}
	POSITION = clip;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float range = max(ps1_fog_far - ps1_fog_near, 0.0001);
	float fog = clamp((-view_pos.z - ps1_fog_near) / range, 0.0, 1.0);
	fog_amount = ps1_fog_enabled ? fog : 0.0;
}

void fragment() {
	vec3 cell = floor(world_pos / %.6f);
	if (!(cell_hash(cell, floor(elapsed * %.6f)) < coverage)) {
		discard;
	}
	ALBEDO = mix(foam_color.rgb, ps1_fog_color.rgb, fog_amount);
}
"""
	% [SinkingMath.FOAM_CELL_M, SinkingMath.FOAM_FLICKER_HZ]
)
