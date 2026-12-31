shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// 看台观众：9 排真实克鲁斯堡现场观众照片分排贴到阶梯看台。
// 用连续平滑的位移场驱动每一位/每一片观众：呼吸、看球点头、轻微左右转头、整体缓慢摇摆；
// 进球兴奋时起立鼓掌、上身明显起伏。连续场不会切碎照片，也没有方格拼接痕迹。
uniform sampler2D aud_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int row_count = 9;
uniform float dim = 0.96;
uniform float excite = 0.0;
uniform float mirror_x = 0.0;
uniform float seed = 0.0;
uniform float look = 0.0;

varying float v_row;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	v_row = UV2.x;
}

void fragment() {
	vec2 uv = UV;
	if (mirror_x > 0.5) {
		uv.x = 1.0 - uv.x;
	}
	float row = clamp(floor(v_row * float(row_count)), 0.0, float(row_count - 1));
	float t = TIME + seed * 7.3;
	float level = smoothstep(0.05, 0.9, excite);
	// 头部/上身在每一排里占上半部分，动作幅度比腿部和座椅更大。
	float head = smoothstep(0.16, 0.78, uv.y);
	float body = 0.40 + 0.60 * head;

	// 不同波长的连续运动场：短波是个体转头/晃肩，长波是整片观众的缓慢摇摆。
	float micro = 0.0042 * sin(uv.x * 47.0 + t * 0.85 + row * 1.9)
			+ 0.0028 * sin(uv.x * 103.0 - t * 1.18 + row * 3.1 + seed)
			+ 0.0019 * sin(uv.x * 173.0 + t * 1.72 + row * 0.7);
	float group = 0.0036 * sin(uv.x * 26.0 + t * 0.31 + row * 2.3 + seed);
	// 目光始终追着球桌：左右摆幅较小，并带一点朝球桌方向的整体偏转。
	float dx = (micro + group) * body * (1.0 + 0.55 * level);
	dx += level * 0.0065 * sin(uv.x * 57.0 + t * 6.4 + row * 1.3);
	dx += 0.0018 * look;

	float breath = 0.0054 * sin(uv.x * 61.0 + t * 1.28 + row * 1.45)
			+ 0.0024 * sin(uv.x * 139.0 - t * 0.84 + row * 0.9 + seed);
	float nod = 0.0048 * sin(t * 0.52 + uv.x * 18.0 + row * 0.8);
	float bob = (breath + nod) * body;
	// 兴奋时鼓掌、起立，上身明显上下起伏。
	bob += level * 0.0185 * (0.58 + 0.42 * sin(uv.x * 71.0 + t * 7.8 + row * 1.8));

	float su = clamp(uv.x + dx, 0.0012, 0.9988);
	float ny = clamp(uv.y + bob, 0.025, 0.975);
	float sv = (row + (1.0 - ny)) / float(row_count);
	vec3 c = texture(aud_tex, vec2(su, sv)).rgb;

	// 轻微局部亮度呼吸与冷暖差异，避免一排像一张完全静止的整图。
	float region = hash21(vec2(floor(uv.x * 29.0 + row * 3.0), row));
	c *= 0.88 + 0.20 * region;
	c *= 0.97 + 0.035 * sin(t * (0.33 + 0.27 * region) + region * 19.0);
	c = mix(c, c * vec3(0.93, 0.97, 1.08), 0.26);

	// 靠上（后排高处）略受场馆顶灯，下沿自然压暗融入台阶与座椅。
	c *= 0.82 + 0.18 * smoothstep(0.08, 0.92, uv.y);
	c *= mix(0.46, 1.0, smoothstep(0.0, 0.13, uv.y));

	// 纵深：后排只吃场馆环境光，越往里越暗、越冷，前排保留顶灯暖调。
	// 真实克鲁斯堡宽景里观众席是「前面几张脸清楚、后面沉进黑里」，不是整片一样亮。
	float depth = float(row) / max(float(row_count - 1), 1.0);
	float falloff = mix(1.0, 0.46, smoothstep(0.0, 1.0, depth));
	c *= falloff;
	c = mix(c, c * vec3(0.90, 0.95, 1.10), smoothstep(0.15, 1.0, depth) * 0.55);

	// 兴奋时零星手机/相机闪光：小光点而不是整块方格，保持稀疏。
	float fl_t = floor(t * 2.4 + seed * 3.0);
	float fl_roll = hash21(vec2(fl_t, row * 31.0 + 2.0));
	if (fl_roll > 0.955) {
		vec2 fpos = vec2(hash21(vec2(fl_t + 1.0, row * 5.0)), 0.42 + 0.34 * hash21(vec2(fl_t + 4.0, row * 9.0)));
		float fd = length(vec2((uv.x - fpos.x) / 0.010, (uv.y - fpos.y) / 0.050));
		float fl = max(0.0, 1.0 - fd);
		c += vec3(1.0, 0.93, 0.80) * fl * fl * (0.35 + 0.65 * level);
	}

	// 左右边缘做一点暗角，贴合看台边界与栏杆。
	float ex = min(uv.x, 1.0 - uv.x);
	c *= mix(0.55, 1.0, smoothstep(0.0, 0.035, ex));

	ALBEDO = c * dim;
}