shader_type canvas_item;

// Edge-only damage flash: keeps the centre readable while the frame pulses red.
// Drawn on its own CanvasLayer above the arena, below the HUD.
// The red band is confined to the outer ~20% of the screen; no full-screen
// tint and no horizontal tearing, which read as a broken display rather than
// a hit.

uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint = vec3(0.82, 0.16, 0.22);

void fragment() {
	vec2 q = abs(UV - vec2(0.5)) * 2.0;   // 0 at centre, 1 at any edge
	float edge = smoothstep(0.70, 1.02, max(q.x, q.y));
	float corner = smoothstep(0.78, 1.02, length(q) * 0.85);
	float a = clamp(strength, 0.0, 1.0) * (edge * 0.42 + corner * 0.18);
	// Subtle scanline texture inside the red band only.
	a *= 0.92 + 0.08 * sin(UV.y * 900.0);
	COLOR = vec4(tint, clamp(a, 0.0, 0.55));
}
