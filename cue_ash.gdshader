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

varying vec3 shaft;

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
	for (int i = 0; i < 3; i++) {
		sum += amp * noise21(p);
		p *= 2.03;
		amp *= 0.5;
	}
	return sum;
}

void vertex() {
	shaft = VERTEX;
}

void fragment() {
	// u 绕杆一周，v 沿杆长（米）
	float u = atan(shaft.z, shaft.x) * 0.15915494 + 0.5;
	float v = shaft.y * 5.0;
	// 长纤维的轻微扭曲，让纹路不是笔直的
	float wob = noise21(vec2(u * 1.4 + 1.7, v * 0.35)) - 0.5;
	float s = u * fiber_frequency + wob * 1.5 + v * 0.18;
	float d = abs(fract(s) - 0.5);
	float thin = 1.0 - smoothstep(0.0, 0.062, d);
	float wide = 1.0 - smoothstep(0.0, 0.185, d);
	// 第二层更细的纤维，打破单一节奏
	float s2 = u * fiber_frequency * 2.7 + wob * 1.1 + v * 0.12;
	float fine = 1.0 - smoothstep(0.0, 0.10, abs(fract(s2) - 0.5));
	// 沿杆长时有时无的浓淡，避免纹路太均匀
	float band = fbm(vec2(u * 1.7 + 5.3, v * 0.20));
	float streak = clamp(thin * (0.44 + 0.30 * band) + wide * 0.20 + fine * 0.14, 0.0, 1.0);
	float grain = noise21(vec2(u * 30.0, v * 5.0));
	vec3 base = mix(wood_dark, wood_light, fbm(vec2(u * 1.6, v * 0.22)));
	base *= 0.97 + grain * 0.05;
	ALBEDO = mix(base, streak_tint, clamp(streak * streak_strength, 0.0, 1.0));
	ROUGHNESS = mix(roughness_high, roughness_low, streak);
	SPECULAR = sheen;
	METALLIC = 0.0;
}