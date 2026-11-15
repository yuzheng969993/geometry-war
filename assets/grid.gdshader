shader_type canvas_item;

// Quiet Neon arena floor — VISUAL V4 polish pass.
// One full-screen pass: navy gradient, 40px fine grid + 160px coarse grid,
// a large off-center cool light pool, a slow diagonal luminance sweep,
// luminance-only ripples, a 1px inner frame and four thin corner brackets.
// No HDR, no saturated cyan grid; the background stays the darkest layer.
// Uniform names are unchanged, so scripts/arena.gd keeps driving them.
// Only uniforms are updated per frame; no per-frame geometry is rebuilt.

uniform float time = 0.0;
uniform float heat = 0.0;
uniform vec2 arena_size = vec2(1280.0, 720.0);
uniform float step_px = 40.0;
// Each ripple: xy = position, z = normalized age 0..1 (<0 = empty slot), w = strength
uniform vec4 ripples[10];

const vec2 CENTER = vec2(640.0, 360.0);

// —— Surface colors ——
// —— V7 Cyberpunk：钢蓝工程网格 → 品红/青双色全息网格 ——
// 底色仍是最暗层（不抢主体），网格线转为冷青全息格，
// 粗网格掺入品红，让它读作"投影出来的战斗场地"而不是"CAD 图纸"。
const vec3 BG_CENTER = vec3(0.040, 0.055, 0.115);    // 中心深蓝（略偏紫）
const vec3 BG_EDGE = vec3(0.016, 0.020, 0.045);      // 角落更暗、偏紫
const vec3 GRID_DIM = vec3(0.105, 0.300, 0.420);     // 细线：冷青全息
const vec3 GRID_MAJOR = vec3(0.190, 0.480, 0.620);   // 每 4 条：更亮的青
const vec3 GRID_COARSE = vec3(0.420, 0.130, 0.380);  // 粗网格：品红（赛博朋克标志）
const vec3 LIGHT_COOL = vec3(0.030, 0.048, 0.095);   // 场地光池（偏紫蓝）
const vec3 RUST = vec3(0.520, 0.120, 0.300);         // 升温：品红而非锈橙
const vec3 BORDER_COL = vec3(0.230, 0.620, 0.760);   // 边框：青
const vec3 BORDER_RUST = vec3(0.620, 0.170, 0.420);
const vec3 BRACKET_COL = vec3(0.330, 0.820, 0.940);  // 四角括号：亮青

// —— Layout / levels ——
const float GRID_ALPHA = 0.30;          // V7：全息网格要比 V3 更可见
const float GRID_MAJOR_ALPHA = 0.40;    // V7：主刻度线提亮
const float COARSE_STEP = 160.0;        // second layer = 4x fine spacing
const float COARSE_ALPHA = 0.16;        // V7：品红粗网格参与结构感
const float BORDER_ALPHA = 0.44;
const float BORDER_INSET = 4.0;
const float BRACKET_ALPHA = 0.62;
const float BRACKET_INSET = 10.0;
const float BRACKET_ARM = 76.0;         // within 60..90
const float SWEEP_PERIOD = 10.0;        // seconds per diagonal pass
const float SWEEP_LIFT = 0.050;         // V7：扫描带更明显（全息投影感）
const float RIPPLE_LIFT = 0.035;        // V7：涟漪更亮
const float RIPPLE_RADIUS = 230.0;

// Very low amplitude noise used to break up 8-bit banding in the dark gradients.
float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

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
		// Water-like concentric wave: only the wavefront moves the surface.
		float radius = r.z * RIPPLE_RADIUS;
		float k = (dist - radius) / 30.0;
		float band = exp(-k * k);
		float decay = 1.0 - r.z;
		float wave = sin((dist - radius) / 26.0 * 6.2831853);
		vec2 n = d / dist;
		w += n * wave * band * r.w * decay * 4.5;
		// Slight inward sink at the impact point keeps the hit weight.
		float sink = exp(-(dist * dist) / (2.0 * 60.0 * 60.0)) * decay * r.w;
		w -= n * sink * 3.0;
	}
	return w;
}

// Luminance-only ripple wavefront: a soft light ring, never a hue shift.
float ripple_glow(vec2 p) {
	float sum = 0.0;
	for (int i = 0; i < 10; i++) {
		vec4 r = ripples[i];
		if (r.z < 0.0 || r.z >= 1.0) {
			continue;
		}
		float radius = r.z * RIPPLE_RADIUS;
		float dist = length(p - r.xy);
		float k = (dist - radius) / 34.0;
		sum += exp(-k * k) * (1.0 - r.z) * r.w;
	}
	return clamp(sum, 0.0, 1.0);
}

// 1px anti-aliased axis-aligned grid mask.
// coord = world coordinate, cell = spacing in px, half_width = half line width.
float grid_mask(float coord, float cell, float half_width) {
	float g = coord / cell;
	float dist = abs(g - round(g)) * cell;
	float fw = max(fwidth(coord) * 0.7, 0.001);
	return 1.0 - smoothstep(half_width - fw, half_width + fw, dist);
}

// Four thin L-shaped brackets, mirrored into the nearest corner.
float bracket_mask(vec2 p, float inset, float arm, float fw) {
	vec2 q = min(p, arena_size - p);
	float along_x = smoothstep(inset - fw, inset + fw, q.x)
			* (1.0 - smoothstep(inset + arm - fw, inset + arm + fw, q.x));
	float along_y = smoothstep(inset - fw, inset + fw, q.y)
			* (1.0 - smoothstep(inset + arm - fw, inset + arm + fw, q.y));
	float horizontal_arm = along_x
			* (1.0 - smoothstep(0.5 - fw, 0.5 + fw, abs(q.y - inset)));
	float vertical_arm = along_y
			* (1.0 - smoothstep(0.5 - fw, 0.5 + fw, abs(q.x - inset)));
	return max(horizontal_arm, vertical_arm);
}

void fragment() {
	vec2 p = UV * arena_size;
	vec2 w = warp(p);

	// 1) Opaque backing: center #0B1120, corners #05080F.
	vec2 cuv = (UV - vec2(0.5)) * arena_size;
	float max_d = max(length(arena_size * 0.5), 1.0);
	float rr = clamp(length(cuv) / max_d, 0.0, 1.0);
	float grad = smoothstep(0.0, 1.0, pow(rr, 1.35));
	vec3 col = mix(BG_CENTER, BG_EDGE, grad);

	// 2) Arena light: a large, very dim cool pool slightly above center.
	//    Gives the frame a light source without lifting the whole field.
	vec2 lp = (p - vec2(CENTER.x, CENTER.y - 64.0)) / vec2(610.0, 390.0);
	float pool = exp(-dot(lp, lp) * 1.45);
	col += LIGHT_COOL * pool;

	// 3) Fine 40px grid: every 4th line is one step brighter.
	float fine_x = grid_mask(w.x, step_px, 0.5);
	float fine_y = grid_mask(w.y, step_px, 0.5);
	float major_x = mod(round(w.x / step_px), 4.0) < 0.5 ? 1.0 : 0.0;
	float major_y = mod(round(w.y / step_px), 4.0) < 0.5 ? 1.0 : 0.0;
	vec3 fine_cx = mix(GRID_DIM, GRID_MAJOR, major_x);
	vec3 fine_cy = mix(GRID_DIM, GRID_MAJOR, major_y);
	float fine_ax = mix(GRID_ALPHA, GRID_MAJOR_ALPHA, major_x);
	float fine_ay = mix(GRID_ALPHA, GRID_MAJOR_ALPHA, major_y);
	fine_cx = mix(fine_cx, RUST, heat * 0.45);
	fine_cy = mix(fine_cy, RUST, heat * 0.45);
	col = mix(col, fine_cx, fine_ax * fine_x);
	col = mix(col, fine_cy, fine_ay * fine_y);

	// 4) Coarse 160px grid: a second, much larger layer for depth.
	//    Same center alignment, very low alpha, slightly cooler than the fine grid.
	vec3 coarse_col = mix(GRID_COARSE, RUST, heat * 0.30);
	float coarse_x = grid_mask(w.x, COARSE_STEP, 0.5);
	float coarse_y = grid_mask(w.y, COARSE_STEP, 0.5);
	col = mix(col, coarse_col, COARSE_ALPHA * coarse_x);
	col = mix(col, coarse_col, COARSE_ALPHA * coarse_y);

	// 5) Ripple wavefronts: luminance-only lift over the water.
	col += vec3(RIPPLE_LIFT) * ripple_glow(p);

	// 6) Slow diagonal sweep. Adds equal RGB, i.e. luminance only, <= 0.028.
	float phase = mod(time, SWEEP_PERIOD) / SWEEP_PERIOD;
	float band_pos = mix(-0.25, 1.25, phase);
	float diag = (p.x * 0.60 + p.y * 0.80)
			/ (arena_size.x * 0.60 + arena_size.y * 0.80);
	float sk = (diag - band_pos) / 0.10;
	col += vec3(SWEEP_LIFT * exp(-sk * sk));

	// 7) 1px inner frame, straight and independent of ripple warp.
	vec2 edge = min(p, arena_size - p);
	float e = min(edge.x, edge.y);
	float bfw = max(fwidth(e) * 0.7, 0.001);
	float border = 1.0 - smoothstep(0.5 - bfw, 0.5 + bfw, abs(e - BORDER_INSET));
	vec3 bc = mix(BORDER_COL, BORDER_RUST, heat * 0.50);
	col = mix(col, bc, border * BORDER_ALPHA);

	// 8) Four 1px corner brackets — static camera-frame composition.
	float qfw = max(max(fwidth(p.x), fwidth(p.y)) * 0.7, 0.001);
	float bracket = bracket_mask(p, BRACKET_INSET, BRACKET_ARM, qfw);
	col = mix(col, BRACKET_COL, bracket * BRACKET_ALPHA);

	// 9) 1/255 dither to break banding in the wide dark gradients.
	col += (hash12(FRAGCOORD.xy) - 0.5) * (1.0 / 255.0);

	COLOR = vec4(col, 1.0);
}
