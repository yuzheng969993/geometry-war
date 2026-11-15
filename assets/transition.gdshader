shader_type canvas_item;

// Full-screen code transition: scan wipe / iris / glitch curtain.
// progress 0 = clear, 1 = fully covered.

uniform float progress = 0.0;
uniform float mode = 0.0;      // 0 scan, 1 iris, 2 glitch
uniform vec3 tint = vec3(0.020, 0.031, 0.055);
uniform vec3 accent = vec3(0.38, 0.95, 1.05);
uniform float aspect = 1.7777778;
uniform float softness = 0.055;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = UV;
	float p = clamp(progress, 0.0, 1.0);
	float mask = 0.0;
	float edge = 0.0;

	if (mode < 0.5) {
		// scan: a soft horizontal curtain comes down from the top
		float front = 1.0 - p * 1.08;
		mask = smoothstep(front - softness, front + 0.012, uv.y);
		edge = exp(-pow((uv.y - front) / 0.018, 2.0));
	} else if (mode < 1.5) {
		// iris: close from the edges toward the center
		vec2 d = (uv - vec2(0.5)) * vec2(aspect, 1.0);
		float dist = length(d);
		float r = p * 0.95;
		mask = smoothstep(r - 0.02, r + 0.02, dist);
		edge = exp(-pow((dist - r) / 0.012, 2.0));
	} else {
		// glitch curtain: horizontal bands with noise, still deterministic
		float band = floor(uv.y * 48.0);
		float n = hash12(vec2(band, floor(p * 12.0)));
		float front = 1.0 - p * 1.08 + (n - 0.5) * 0.08;
		mask = smoothstep(front - softness, front + 0.012, uv.y);
		edge = exp(-pow((uv.y - front) / 0.02, 2.0)) * (0.4 + 0.6 * n);
	}

	// Very subtle scanlines inside the curtain + a thin cyan leading edge.
	float scan = 0.94 + 0.06 * sin(uv.y * 1100.0);
	vec3 col = tint * scan + accent * edge * (0.20 + 0.35 * p);
	float a = mask * (0.92 + 0.08 * edge);
	COLOR = vec4(col, clamp(a, 0.0, 1.0));
}
