shader_type canvas_item;
// Full-screen PS1 post-process pass: Dither (4x4 Bayer) BEFORE Quantize (15-bit color banding).
//
// This shader is the source of truth for the post math and is mirrored exactly by the pure
// GDScript in PS1Math.quantize / PS1Math.bayer_threshold / PS1Math.dither (the parity rule).
// The quantize level index is computed as floor(x + 0.5), NOT GLSL round(): round()'s halfway
// (x.5) rounding behavior is implementation-defined, so floor(x + 0.5) is used here, in
// PS1Math, and in the float32 parity reference so all three agree bit-for-bit.
//
// Runs on a ColorRect inside the internal-resolution SubViewport, so FRAGCOORD.xy are internal
// pixel coords and the Bayer pattern stays stable at the PS1 resolution (Req 4.4).
// Compatibility-safe: canvas_item, one nearest-filtered sampler, no Forward+/Mobile-only features.

// Bound in code (PS1Viewport._ready); intentionally NOT serialized into any .tscn.
uniform sampler2D source_tex : filter_nearest;

global uniform bool ps1_quant_enabled;
global uniform float ps1_quant_levels;
global uniform bool ps1_dither_enabled;
global uniform float ps1_dither_strength;

// 4x4 Bayer matrix, row-major, matching PS1Math.BAYER exactly:
// rows [0,8,2,10], [12,4,14,6], [3,11,1,9], [15,7,13,5].
// Indexed BAYER[(py & 3) * 4 + (px & 3)]; FRAGCOORD is non-negative so `& 3` == mod 4.
const int BAYER[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);

void fragment() {
	vec3 c = texture(source_tex, UV).rgb;

	// Dither strictly before Quantize: offset by (threshold - 0.5) * strength, then clamp.
	if (ps1_dither_enabled) {
		ivec2 px = ivec2(FRAGCOORD.xy);
		float threshold = (float(BAYER[(px.y & 3) * 4 + (px.x & 3)]) + 0.5) / 16.0;
		c += (threshold - 0.5) * ps1_dither_strength;
		c = clamp(c, 0.0, 1.0);
	}

	// 15-bit color banding: snap each channel to the nearest of N evenly spaced levels.
	if (ps1_quant_enabled) {
		float steps = max(ps1_quant_levels, 2.0) - 1.0; // guard: never divide by zero
		c = floor(c * steps + 0.5) / steps;             // floor(x + 0.5), never round()
	}

	COLOR = vec4(c, 1.0);
}
