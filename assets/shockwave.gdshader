shader_type canvas_item;

// 屏幕空间冲击波：折射 + RGB 色散 + 发光波峰。
//
// VISUAL V4 "Refined Neon"（保持 V3 的克制，只把波峰做"脆"）：
//   - thickness 0.030 → 0.026，且 band 的上升沿从 0.30×thickness 才开始，
//     波峰边缘更锐利；
//   - crest 是一条更窄的高亮脊线（0.16×thickness），亮度略高于 V3，
//     但加色总量仍封顶 0.62，只出现在细环上，不会整屏发白；
//   - 色散维持 V3 水平；tint 默认冷青，BOSS 变体可由调用方设成暗红。

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec2 center = vec2(0.5, 0.5);
uniform float radius = 0.0;
uniform float thickness = 0.026;
uniform float strength = 0.0;
uniform float glow = 1.0;
uniform float aspect = 1.7777778;
uniform vec3 tint = vec3(0.34, 0.78, 0.98);

void fragment() {
	float s = clamp(strength, 0.0, 0.07);
	vec2 d = (SCREEN_UV - center) * vec2(aspect, 1.0);
	float dist = length(d);
	float edge = abs(dist - radius);

	// 折射波段：上升沿更陡，波峰更窄。
	float band = 1.0 - smoothstep(thickness * 0.30, thickness, edge);
	// 高亮脊线：只占波峰内侧的一小条，负责"脆"的亮度。
	float crest = 1.0 - smoothstep(0.0, thickness * 0.16, edge);

	vec2 dir = normalize(d + vec2(0.000001, 0.0));

	vec2 off = dir * band * s * 0.8 * vec2(1.0 / aspect, 1.0);
	float ca = band * s * 0.36;
	vec2 ca_off = dir * ca * vec2(1.0 / aspect, 1.0);

	vec3 col;
	col.r = texture(screen_tex, SCREEN_UV + off + ca_off).r;
	col.g = texture(screen_tex, SCREEN_UV + off).g;
	col.b = texture(screen_tex, SCREEN_UV + off - ca_off).b;

	float g = sqrt(clamp(s * 22.0, 0.0, 1.0));
	g *= smoothstep(0.03, 0.18, radius);
	vec3 add = tint * (band * 0.38 + crest * 0.30) * g * glow;
	add += vec3(0.82, 0.93, 1.0) * crest * g * 0.08 * glow;
	col += min(add, vec3(0.62));

	COLOR = vec4(col, 1.0);
}
