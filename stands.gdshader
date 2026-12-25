shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D seats : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D corner : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tunnel : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int section;
// 0..1.5：观众掌声/喝彩时的兴奋度，由现场音效驱动。
uniform float excite = 0.0;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 grade_crowd(vec3 c) {
	// 把观众席照片调成现场暖肤色与暗红座椅，同时压暗到与蓝色馆灯一致的低调曝光。
	c = pow(max(c, vec3(0.0)), vec3(0.90));
	c = mix(vec3(dot(c, vec3(.299, .587, .114))), c, .72);
	c *= vec3(1.14, 1.03, 0.92) * 0.98;
	return c;
}

void fragment() {
	float u = UV.x;
	float h = clamp(UV.y, 0., 1.);
	float v = 1. - h / (1.14 - .14 * h);
	// 原贴图上半部分接近全黑屋顶；把看台可见高度映射到贴图里的真实观众区，
	// 让低机位转播镜头背后的上层看台也有人群层次，而不是一片黑。
	float crowd_v = mix(.33, 1.0, v);
	float tm = TIME;
	float ex = clamp(excite, 0.0, 1.6);
	float crowd_mask = smoothstep(0.02, 0.30, v);

	// 低频轻晃：只做很慢、很柔的整片起伏，不做高频扭曲（高频位移会让贴图糊成横条）。
	float sw = (0.00040 + 0.00062 * ex) * crowd_mask;
	vec2 warp = vec2(sin(u * 15.0 + tm * 0.50 + crowd_v * 8.0), sin(u * 10.0 - crowd_v * 12.0 + tm * 0.42)) * sw;
	warp.y += sin(crowd_v * 17.0 + u * 3.0 + tm * 0.85) * sw * 0.45;
	// 掌声起伏：兴奋时一排排观众像在鼓掌、点头。
	float clap_wave = 0.5 + 0.5 * sin(crowd_v * 24.0 - tm * 7.6 + u * 4.4 + sin(u * 13.0 + tm * 0.4) * 0.8);

	// Single unwrapped seating strip across 2..6. Mirror at texture
	// borders only, never cross-fade faces from unrelated photographs.
	float t = 0.;
	if (section == 2) { t = u; }
	if (section == 3) { t = 1. + .25 * u; }
	if (section == 4) { t = 1.25 + .5 * u; }
	if (section == 5) { t = 1.75 + .25 * u; }
	if (section == 6) { t = 2. + u; }
	if (section == 0) { t = .25 + .5 * u; }
	float ux = 1. - abs(mod(t, 2.) - 1.);
	vec2 cuv = vec2(clamp(ux + warp.x, 0.0, 1.0), clamp(crowd_v + warp.y, 0.0, 1.0));
	vec3 source = texture(seats, cuv).rgb;
	vec3 color = grade_crowd(source);
	float depth_gain = mix(.82, 1.08, smoothstep(0.0, .62, h));
	color *= depth_gain;

	// 每个座位小格：独立的呼吸明暗、轻微冷暖变化和掌声律动，像每个人在动。
	vec2 cell = vec2(u * 104.0, crowd_v * 34.0);
	vec2 id = floor(cell);
	vec2 cf = fract(cell);
	float rnd = hash21(id);
	float rnd2 = hash21(id + 19.7);
	float rnd3 = hash21(id + 7.3);
	float beat = sin(tm * (0.55 + 1.05 * rnd) + rnd2 * 6.283);
	float beat2 = sin(tm * (1.7 + 2.6 * rnd2) + rnd * 6.283);
	color *= 1.0 + beat * (0.045 + 0.095 * ex) * crowd_mask;
	color *= 1.0 + beat2 * clap_wave * ex * 0.11 * crowd_mask;
	color *= mix(vec3(1.0), vec3(1.060, 1.015, 0.950), (0.5 + 0.5 * beat) * (0.24 + 0.16 * ex) * crowd_mask);

	// 观众席里的手机/相机闪光：只在有人的位置闪，冷白短促并带一点光晕，像真实大赛现场。
	float flash_rate = tm * (0.17 + 0.23 * rnd2) * (1.0 + 0.35 * ex);
	float phase = fract(flash_rate + rnd3 * 7.13);
	float edge_phase = min(phase, 1.0 - phase);
	float flash = exp(-edge_phase * edge_phase * 8500.0);
	vec2 dot_center = vec2(0.24 + 0.52 * hash21(id + 3.1), 0.24 + 0.52 * hash21(id + 9.2));
	float dot_d = length((cf - dot_center) * vec2(1.0, 1.75));
	float dot_core = 1.0 - smoothstep(0.020, 0.075, dot_d);
	float dot_halo = (1.0 - smoothstep(0.02, 0.34, dot_d)) * 0.32;
	float dot_mask = max(dot_core, dot_halo);
	float person = smoothstep(0.040, 0.20, dot(grade_crowd(source), vec3(.299, .587, .114)));
	float eligible = step(0.80, rnd) * person * crowd_mask;
	color += vec3(0.95, 0.97, 1.0) * flash * dot_mask * eligible * (1.45 + 1.05 * ex);

	// 零星的反光点（手机屏、眼镜片、首饰），平时偶尔一亮，喝彩时此起彼伏。
	float tw = pow(max(0.0, sin(tm * (2.3 + 3.4 * rnd2) + rnd * 31.0)), 18.0);
	color += vec3(1.0, 0.94, 0.82) * tw * dot_mask * eligible * (0.12 + 0.50 * ex);

	// 掌声/喝彩波：亮部随人群波峰扫过，只用较柔和的乘性提亮，避免把暗处观众席冲成一条条亮带。
	float clap = smoothstep(0.45, 0.98, clap_wave) * (0.55 + 0.45 * rnd) * crowd_mask;
	color *= 1.0 + clap * ex * 0.22;
	color += color * vec3(0.10, 0.075, 0.045) * clap * ex;

	// 场馆顶部扫过的柔和光束，以及极缓慢的灯色呼吸，让看台有现场空气感。
	float sweep = exp(-pow((fract(u * 0.42 + crowd_v * 0.20 - tm * 0.032 + float(section) * 0.17) - 0.5) / 0.22, 2.0));
	color *= 1.0 + sweep * (0.085 + 0.075 * ex) * crowd_mask;
	color += color * vec3(0.06, 0.09, 0.16) * sweep * crowd_mask;
	float wash = 0.5 + 0.5 * sin(tm * 0.16 + u * 2.6 + crowd_v * 2.0);
	color *= 1.0 - 0.022 + 0.050 * wash;
	color += vec3(.006, .010, .020) * smoothstep(.58, 1.0, h);

	// 轻微现场颗粒（只在观众区，静止结构不闪）。
	color *= 1.0 + (hash21(vec2(floor(u * 880.0), floor(crowd_v * 520.0))) - 0.5) * 0.030 * crowd_mask;

	if (section == 1 || section == 7) {
		float ty = 1. - h / (.52 + .48 * h);
		float x = .5 + (u - .5) * mix(.94, 1.16, h);
		float side = section == 1 ? u : 1. - u;
		float a = side < .5 ? .75 + side * .32 : (1. - side) * .32;
		float seat_x = section == 1 ? a : 1. - a;
		vec3 edge = grade_crowd(texture(seats, vec2(clamp(seat_x + warp.x * 0.6, 0.0, 1.0), clamp(crowd_v + warp.y * 0.6, 0.0, 1.0))).rgb) * depth_gain;
		edge *= 1.0 - 0.022 + 0.050 * wash;
		edge *= 1.0 + sweep * (0.085 + 0.075 * ex);
		edge += edge * vec3(0.06, 0.09, 0.16) * sweep;
		edge *= 1.0 + clap * ex * 0.22;
		edge += edge * vec3(0.10, 0.075, 0.045) * clap * ex;
		edge += vec3(0.95, 0.97, 1.0) * flash * dot_mask * eligible * (1.45 + 1.05 * ex) * 0.55;
		edge += vec3(1.0, 0.94, 0.82) * tw * dot_mask * eligible * (0.10 + 0.35 * ex);
		vec3 entry = texture(tunnel, vec2(x, ty)).rgb;
		float border = smoothstep(.0, .075, min(u, 1. - u));
		color = mix(edge, entry, border);
	}
	ALBEDO = color;
}