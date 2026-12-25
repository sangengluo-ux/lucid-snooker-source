shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 leather_color : source_color = vec3(0.095, 0.088, 0.082);
uniform vec3 leather_high : source_color = vec3(0.19, 0.17, 0.15);
uniform vec3 stitch_color : source_color = vec3(0.50, 0.42, 0.31);
uniform float grain_scale = 1.0;
uniform float length_m = 0.30;
uniform float clip_enabled = 0.0;
uniform vec2 clip_origin = vec2(0.0);
uniform vec2 clip_dir = vec2(0.0, 1.0);
uniform float clip_max = 1000.0;

varying vec3 local_pos;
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

void vertex() {
	local_pos = VERTEX;
	clip_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	if (clip_enabled > 0.5 && dot(clip_pos - clip_origin, clip_dir) > clip_max) {
		discard;
	}
	float u = atan(local_pos.z, local_pos.x) * 0.15915494 + 0.5;
	float along = local_pos.y; // 米，沿杆长
	// 细密粒面 + 不规则摺纹，模拟职业杆常见的手缠黑色皮革握把。
	vec2 p = vec2(u * 42.0, along * 260.0) * grain_scale;
	float grain = noise21(p) * 0.55 + noise21(p * 2.13 + 4.7) * 0.30 + noise21(p * 4.1 + 9.1) * 0.15;
	float crease = smoothstep(0.42, 0.63, noise21(vec2(u * 7.0 + 2.3, along * 22.0)));
	float ridge = smoothstep(0.60, 0.86, noise21(vec2(u * 16.0, along * 46.0 + 1.4)));
	vec3 col = mix(leather_color, leather_high, clamp(grain * 0.65 + ridge * 0.28, 0.0, 1.0));
	col *= 0.88 + 0.22 * crease;
	// 握把两端各一道细密缝线，靠近边缘处更亮一点。
	float edge = length_m * 0.5 - abs(along);
	float seam_dist = abs(edge - 0.010);
	float stitch = smoothstep(0.0016, 0.0003, seam_dist) * step(0.42, fract(u * 34.0 + step(0.0, along) * 0.5));
	col = mix(col, stitch_color, stitch * 0.72);
	ALBEDO = col;
	ROUGHNESS = mix(0.64, 0.44, grain) - stitch * 0.12;
	SPECULAR = 0.34 + grain * 0.08;
	METALLIC = 0.0;
}