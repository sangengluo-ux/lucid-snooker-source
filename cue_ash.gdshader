shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 wood_light : source_color = vec3(0.80, 0.69, 0.53);
uniform vec3 wood_dark : source_color = vec3(0.60, 0.45, 0.30);
uniform vec3 streak_tint : source_color = vec3(0.28, 0.19, 0.11);
uniform float streak_strength = 0.85;
uniform float fiber_frequency = 26.0;
uniform float roughness_low = 0.30;
uniform float roughness_high = 0.48;
uniform float sheen = 0.45;
// 四角插花（hand-spliced）：白蜡杆身后端嵌入黑檀尖。仅主球杆开启，特写短杆保持 0。
uniform float splice_strength = 0.0;
uniform float splice_start = 0.18;
uniform float splice_end = 0.4745;
uniform vec3 splice_color : source_color = vec3(0.052, 0.036, 0.028);
uniform vec3 veneer_color : source_color = vec3(0.88, 0.78, 0.60);
uniform float grain_wobble = 1.0;
uniform float pore_strength = 0.35;
// 球杆后方有障碍球时，只裁掉被障碍球挡住的杆尾部分，避免从低机位看球杆穿过球体。
uniform float clip_enabled = 0.0;
uniform vec2 clip_origin = vec2(0.0);
uniform vec2 clip_dir = vec2(0.0, 1.0);
uniform float clip_max = 1000.0;

varying vec3 shaft;
varying vec2 clip_pos;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise21(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += amp * noise21(p);
		p *= 2.03;
		amp *= 0.5;
	}
	return sum;
}

void vertex() {
	shaft = VERTEX;
	clip_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	if (clip_enabled > 0.5 && dot(clip_pos - clip_origin, clip_dir) > clip_max) {
		discard;
	}
	// u 绕杆一周，shaft.y 沿杆长（米，向杆尾为正）
	float u = atan(shaft.z, shaft.x) * 0.15915494 + 0.5;
	float v = shaft.y * 5.0;
	// 白蜡木直纹：略带弯曲的长纤维 + 宽窄不一的生长带，避免规则琴弦感。
	float wob = (fbm(vec2(u * 1.6 + 1.7, v * 0.23)) - 0.5) * 1.35
		+ (noise21(vec2(u * 4.1 + 3.2, v * 0.52)) - 0.5) * 0.35;
	wob *= grain_wobble;
	float s = u * fiber_frequency + wob * 1.45 + v * 0.12;
	float d = abs(fract(s) - 0.5);
	float thin = 1.0 - smoothstep(0.0, 0.055, d);
	float wide = 1.0 - smoothstep(0.015, 0.185, d);
	float s2 = u * fiber_frequency * 2.37 + wob * 0.9 + v * 0.08;
	float fine = 1.0 - smoothstep(0.0, 0.085, abs(fract(s2) - 0.5));
	float s3 = u * fiber_frequency * 0.53 + wob * 1.8 - v * 0.05;
	float broad = 1.0 - smoothstep(0.03, 0.32, abs(fract(s3) - 0.5));
	float band = fbm(vec2(u * 1.35 + 5.3, v * 0.18));
	float broken = smoothstep(0.24, 0.72, fbm(vec2(u * 2.8 + 2.1, v * 0.36)));
	float streak = clamp(thin * (0.30 + 0.42 * band) * (0.35 + 0.65 * broken)
		+ wide * 0.14 + fine * 0.10 * broken + broad * 0.08 * band, 0.0, 1.0);
	float grain = noise21(vec2(u * 46.0, v * 7.0));
	float pore = smoothstep(0.87, 0.99, noise21(vec2(u * 190.0, v * 26.0)));
	vec3 base = mix(wood_dark, wood_light, clamp(0.34 + 0.52 * fbm(vec2(u * 1.5 + 0.7, v * 0.21)), 0.0, 1.0));
	base *= 0.94 + 0.08 * grain;
	base = mix(base, streak_tint, clamp(streak * streak_strength, 0.0, 0.86));
	base = mix(base, wood_dark * 0.52, pore * pore_strength * 0.42);

	if (splice_strength > 0.001) {
		float t = clamp((shaft.y - splice_start) / max(0.001, splice_end - splice_start), 0.0, 1.0);
		float active = step(0.0001, t) * splice_strength;
		float taper = pow(t, 0.72);
		// 四支黑檀插花沿圆周 90° 均布，向杆头收成尖角；正对顶面也有一支，举杆时能清楚看到插花。
		float d4 = abs(fract(u * 4.0 + 0.5) - 0.5);
		float half_w = 0.105 * taper;
		float pmask = (1.0 - smoothstep(half_w * 0.76, half_w, d4)) * active;
		float border_w = max(half_w * 1.20, 0.0055);
		float bmask = (1.0 - smoothstep(border_w * 0.90, border_w, d4)) * active * (1.0 - pmask);
		base = mix(base, veneer_color, clamp(bmask * 0.94, 0.0, 1.0));
		base = mix(base, splice_color, clamp(pmask, 0.0, 1.0));
		streak *= 1.0 - clamp(bmask + pmask, 0.0, 1.0);
		pore *= 1.0 - clamp(bmask + pmask, 0.0, 1.0);
	}

	ALBEDO = base;
	ROUGHNESS = mix(roughness_high, roughness_low, clamp(streak + 0.14 * band + 0.10 * pore, 0.0, 1.0));
	SPECULAR = sheen;
	METALLIC = 0.0;
}