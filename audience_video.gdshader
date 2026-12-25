shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

// 正规比赛转播实拍观众的动态视频纹理（由 SubViewport + VideoStreamPlayer 实时提供）
uniform sampler2D aud_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D roof_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 uv_rect = vec2(0.0, 1.0);
uniform bool mirror_x = false;
uniform float excite = 0.0;
uniform float dim = 0.66;

void fragment() {
	float u = clamp(UV.x, 0.0, 1.0);
	float v = clamp(UV.y, 0.0, 1.0);
	// 1) 下半面看台：观众视频；按看台梯形宽度做横向补偿，避免上层人脸被拉宽
	float t = mirror_x ? 1.0 - u : u;
	float su = mix(uv_rect.x, uv_rect.y, t);
	float grow = mix(1.38, 1.0, smoothstep(0.30, 0.98, v));
	su = 0.5 + (su - 0.5) * grow;
	su = 1.0 - abs(mod(su, 2.0) - 1.0);
	float vc = mix(0.015, 0.70, clamp((v - 0.28) / 0.69, 0.0, 1.0));
	vec3 crowd = texture(aud_tex, vec2(su, vc)).rgb;
	// 暗场电视转播色调：压暗、偏冷蓝、略降饱和，贴近场馆环境光
	float lum = dot(crowd, vec3(0.299, 0.587, 0.114));
	crowd = mix(vec3(lum), crowd, 0.62);
	crowd = pow(max(crowd, vec3(0.0)), vec3(1.12));
	crowd *= vec3(0.46, 0.70, 1.20) * dim;
	crowd *= 1.0 + 0.045 * sin(TIME * 0.37 + u * 3.0);
	crowd *= 1.0 + 0.20 * clamp(excite, 0.0, 1.4);

	// 2) 上半面：克鲁斯堡场馆顶部暗部与蓝色射灯（真实现场照片）
	float ur = mirror_x ? 1.0 - u : u;
	ur = 0.5 + (ur - 0.5) * 0.82;
	float vr = clamp(v / 0.36, 0.0, 1.0) * 0.38;
	vec3 roof = texture(roof_tex, vec2(clamp(ur, 0.0, 1.0), vr)).rgb;
	roof *= vec3(0.84, 0.90, 1.02) * 0.42;

	float band = smoothstep(0.255, 0.395, v);
	vec3 c = mix(roof, crowd, band);

	// 3) 看台边缘与底部暗角，让视频自然融进挡板和顶棚
	float side_fade = smoothstep(0.0, 0.06, u) * smoothstep(1.0, 0.94, u);
	float bottom_fade = smoothstep(1.0, 0.90, v);
	c *= mix(0.45, 1.0, side_fade) * mix(0.50, 1.0, bottom_fade);
	c += vec3(0.008, 0.014, 0.032) * (0.4 + 0.6 * (1.0 - v));
	ALBEDO = c;
}