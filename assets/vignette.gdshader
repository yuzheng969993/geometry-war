shader_type canvas_item;

// Quiet Neon vignette — VISUAL V4 polish pass.
// Near-black navy core with a very subtle blue-cyan edge tint (not pure black),
// plus fine grain to break 8-bit banding in the wide gradient.
// Uniform names/ranges stay compatible; defaults are tuned for the new look.

uniform float strength : hint_range(0.0, 1.0) = 0.65;
uniform float inner : hint_range(0.0, 1.0) = 0.35;
uniform float outer : hint_range(0.0, 1.0) = 0.95;
uniform float grain : hint_range(0.0, 0.02) = 0.010;

// Core is almost black navy; the outer edge drifts toward a dim blue-cyan
// so the frame reads as cool glass rather than a black hole.
const vec3 CORE_COLOR = vec3(0.003, 0.007, 0.017);
const vec3 EDGE_COLOR = vec3(0.005, 0.017, 0.034);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float d = length(uv) * 1.4142;
	float mask = smoothstep(inner, outer, d);
	float a = mask * strength;

	// Edge tint: darkest navy in the middle, faint blue-cyan at the rim.
	vec3 tint = mix(CORE_COLOR, EDGE_COLOR, smoothstep(inner * 0.4, 1.0, d));

	// Fine grain (1.0% + 1/255 dither, <= 1.5% total), masked to the gradient.
	// The center stays completely clean so HUD and entities are not speckled.
	float n = hash12(FRAGCOORD.xy) - 0.5;
	a += n * (grain + (1.0 / 255.0)) * mask;

	COLOR = vec4(tint, clamp(a, 0.0, 1.0));
}
