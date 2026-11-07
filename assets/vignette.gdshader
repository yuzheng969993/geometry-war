shader_type canvas_item;

uniform float strength : hint_range(0.0, 1.0) = 0.55;
uniform float inner : hint_range(0.0, 1.0) = 0.42;
uniform float outer : hint_range(0.0, 1.0) = 0.88;

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float d = length(uv) * 1.4142;
	float a = smoothstep(inner, outer, d) * strength;
	COLOR = vec4(0.0, 0.01, 0.03, a);
}
