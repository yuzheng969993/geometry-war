shader_type canvas_item;

// 漂移网格 + 扫描光带 + 冲击涟漪，全部在 GPU 上计算。
// 逐帧只更新 uniform，不再每帧重建几何体。

uniform float time = 0.0;
uniform float heat = 0.0;
uniform vec2 arena_size = vec2(1280.0, 720.0);
uniform float step_px = 40.0;
// 每条涟漪：xy = 位置，z = 归一化年龄 0~1（<0 表示空槽），w = 强度
uniform vec4 ripples[10];

const vec2 CENTER = vec2(640.0, 360.0);

vec2 warp(vec2 p) {
	vec2 w = p;
	for (int i = 0; i < 10; i++) {
		vec4 r = ripples[i];
		if (r.z < 0.0 || r.z >= 1.0) {
			continue;
		}
		vec2 d = p - r.xy;
		float dist = length(d);
		if (dist < 0.5) {
			continue;
		}
		// 水面式同心波：只有波前附近一圈被推挤，不再整屏拉弯网格
		float radius = r.z * 265.0;
		float band = exp(-pow((dist - radius) / 26.0, 2.0));
		float decay = 1.0 - r.z;
		float wave = sin((dist - radius) / 24.0 * 6.2831853);
		vec2 n = d / dist;
		w += n * wave * band * r.w * decay * 7.5;
		// 命中点轻微内凹，让"砸下去"的感觉还在
		float sink = exp(-(dist * dist) / (2.0 * 58.0 * 58.0)) * decay * r.w;
		w -= n * sink * 5.5;
	}
	return w;
}

// 单轴线遮罩：coord 为世界坐标，center 为该轴的画面中心
vec4 axis_color(float coord, float center, float scan, float pulse) {
	float g = coord / step_px;
	float cell = round(g);
	float dist = abs(g - cell) * step_px;
	float half_width = 0.6;
	float fw = max(fwidth(coord) * 0.7, 0.001);
	float mask = 1.0 - smoothstep(half_width - fw, half_width + fw, dist);
	if (mask <= 0.001) {
		return vec4(0.0);
	}
	float bright = mod(cell, 4.0) < 0.5 ? 1.0 : 0.0;
	vec3 c = mix(vec3(0.07, 0.22, 0.40), vec3(0.10, 0.42, 0.72), bright);
	float a = mix(0.52, 0.66, bright);
	float d = abs(coord - center);
	float boost = exp(-pow((d - scan) / 110.0, 2.0));
	c += vec3(0.10, 0.55, 0.90) * boost;
	a += 0.15 * boost;
	c = mix(c, vec3(0.55, 0.14, 0.08), heat * 0.75);
	a += 0.05 * pulse;
	return vec4(c, a * mask);
}

void fragment() {
	vec2 p = UV * arena_size;
	vec2 w = warp(p);

	float drift = mod(time * 20.0, step_px);
	float scan = mod(time * 210.0, 1050.0);
	float pulse = 0.5 + 0.5 * sin(time * 0.9);

	vec2 g = w - vec2(drift);
	vec4 cx = axis_color(g.x + drift, CENTER.x, scan, pulse);
	vec4 cy = axis_color(g.y + drift, CENTER.y, scan, pulse);
	vec4 line = cx + cy * (1.0 - cx.a);

	// 边框：距边缘 2px 处画 2.5px 宽的描边
	vec2 edge = min(w, arena_size - w);
	float e = min(edge.x, edge.y);
	float bw = max(fwidth(e) * 0.7, 0.001);
	float bmask = 1.0 - smoothstep(1.25 - bw, 1.25 + bw, abs(e - 2.0));
	vec4 border = vec4(mix(vec3(0.25, 1.30, 2.00), vec3(2.20, 0.45, 0.25), heat),
			mix(0.50 + 0.25 * pulse, 0.60, heat));
	vec4 col = line + border * bmask * (1.0 - line.a);
	if (col.a < 0.002) {
		discard;
	}
	COLOR = col;
}
