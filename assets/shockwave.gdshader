shader_type canvas_item;

// 屏幕空间冲击波：折射 + RGB 色散 + 发光波峰。
// 暗色背景上单靠折射几乎看不见，所以额外叠一条 HDR 光带。

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec2 center = vec2(0.5, 0.5);
uniform float radius = 0.0;
uniform float thickness = 0.050;
uniform float strength = 0.0;
uniform float glow = 1.0;
uniform float aspect = 1.7777778;

void fragment() {
	vec2 d = (SCREEN_UV - center) * vec2(aspect, 1.0);
	float dist = length(d);
	float band = 1.0 - smoothstep(0.0, thickness, abs(dist - radius));
	float core = 1.0 - smoothstep(0.0, thickness * 0.35, abs(dist - radius));
	vec2 dir = normalize(d + vec2(0.000001, 0.0));

	vec2 off = dir * band * strength * vec2(1.0 / aspect, 1.0);
	float ca = band * strength * 0.75;
	vec2 ca_off = dir * ca * vec2(1.0 / aspect, 1.0);

	vec3 col;
	col.r = texture(screen_tex, SCREEN_UV + off + ca_off).r;
	col.g = texture(screen_tex, SCREEN_UV + off).g;
	col.b = texture(screen_tex, SCREEN_UV + off - ca_off).b;

	float g = sqrt(clamp(strength * 22.0, 0.0, 1.4));
	g *= smoothstep(0.03, 0.18, radius);
	col += vec3(0.30, 0.95, 1.30) * band * g * glow * 0.75;
	col += vec3(1.00, 1.00, 1.00) * core * g * 0.15 * glow;

	COLOR = vec4(col, 1.0);
}
