shader_type canvas_item;

// 受击故障：按水平带随机横移 + RGB 分离 + 扫描线。

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float strength = 0.0;
uniform float time = 0.0;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float band = floor(uv.y * 26.0);
	float n = hash(band + floor(time * 30.0) * 7.13);
	float shift = (n - 0.5) * strength * 0.10;
	vec2 off = vec2(shift, 0.0);

	vec3 col;
	col.r = texture(screen_tex, uv + off + vec2(strength * 0.010, 0.0)).r;
	col.g = texture(screen_tex, uv + off).g;
	col.b = texture(screen_tex, uv + off - vec2(strength * 0.010, 0.0)).b;

	float scan = 0.93 + 0.07 * sin(uv.y * 900.0);
	COLOR = vec4(col * scan, 1.0);
}
