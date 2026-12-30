shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// 转播级树脂台球：球面光照完全由解析式模型给出，不参与场景灯光求交，
// 因此不会有阴影自遮挡条纹、极坐标台阶或低精度量化带。
// 三盏顶灯 + 顶部三格灯板 + 台呢绿色反弹 + 场馆冷蓝边缘光，逐项可控。

uniform vec3 base_color : source_color = vec3(0.58, 0.10, 0.13);
uniform float albedo_gain : hint_range(0.2, 2.0) = 1.0;

uniform vec3 key_color : source_color = vec3(1.0, 0.95, 0.86);
uniform float key_gain : hint_range(0.0, 3.0) = 1.32;
uniform vec3 sky_color : source_color = vec3(0.34, 0.39, 0.50);
uniform float sky_gain : hint_range(0.0, 1.5) = 0.50;

uniform vec3 felt_tint : source_color = vec3(0.14, 0.60, 0.16);
uniform float bounce_gain : hint_range(0.0, 1.5) = 0.88;

uniform vec3 rim_color : source_color = vec3(0.42, 0.55, 0.86);
uniform float rim_gain : hint_range(0.0, 1.0) = 0.10;

uniform vec3 lamp_a = vec3(-1.25, 2.55, -1.10);
uniform vec3 lamp_b = vec3(1.25, 2.55, -1.10);
uniform vec3 lamp_c = vec3(0.0, 2.55, 1.10);

uniform float ceiling_y = 1.31;
uniform vec3 softbox_tint : source_color = vec3(1.0, 0.97, 0.90);
uniform float softbox_gain : hint_range(0.0, 20.0) = 2.8;
uniform float pane_gain : hint_range(0.0, 40.0) = 0.6;
uniform float spark_power : hint_range(20.0, 800.0) = 900.0;
uniform float spark_gain : hint_range(0.0, 8.0) = 3.4;

uniform float contact_ao : hint_range(0.0, 1.0) = 0.30;
uniform float fill_glow : hint_range(0.0, 0.2) = 0.002;
uniform float resin_roughness : hint_range(0.05, 1.0) = 0.18;
uniform float coat_amount : hint_range(0.0, 1.0) = 0.8;
uniform float coat_roughness : hint_range(0.01, 1.0) = 0.08;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float lamp_weight(vec3 p, vec3 n, vec3 lamp) {
	vec3 d = lamp - p;
	float dist = length(d);
	vec3 l = d / max(dist, 0.0001);
	float lam = max(dot(n, l), 0.0);
	// 顶灯是带灯罩的 1.65 能量聚光，按距离衰减 + 平滑平方化，避免锐利边界。
	float att = 1.0 / (1.0 + 0.30 * dist * dist);
	float shaped = pow(lam, 1.35);
	return shaped * att;
}

void fragment() {
	vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 v = normalize(INV_VIEW_MATRIX[3].xyz - world_pos);
	vec3 r = reflect(-v, n);
	float facing = clamp(dot(n, v), 0.0, 1.0);

	// 三盏顶灯的漫反射
	float key = lamp_weight(world_pos, n, lamp_a)
		+ lamp_weight(world_pos, n, lamp_b)
		+ lamp_weight(world_pos, n, lamp_c);

	// 场馆环境（上方偏冷的天光）
	float sky = 0.42 + 0.58 * n.y;
	// 台呢反弹：朝下的半球被绿色台呢打亮，是真实转播里球底偏绿的关键
	float down = clamp(-n.y, 0.0, 1.0);
	float bounce = pow(down, 1.35);
	// 贴桌面的接触遮蔽，压在最低处
	float ao = mix(1.0 - contact_ao, 1.0, smoothstep(-1.0, -0.30, n.y));

	vec3 diffuse = key_color * key * key_gain
		+ sky_color * sky * sky_gain
		+ mix(felt_tint, key_color, 0.38) * bounce * bounce_gain;
	diffuse *= ao;

	// 顶部三格灯板在球壳上的镜面反射：解析求交，边缘干净，不会随网格细分出现台阶
	float soft = 0.0;
	float pane = 0.0;
	if (r.y > 0.02) {
		float t = (ceiling_y - world_pos.y) / max(r.y, 0.05);
		vec2 hit = world_pos.xz + r.xz * t;
		vec2 d_wide = abs(hit) - vec2(1.52, 0.34);
		float sd_wide = length(max(d_wide, vec2(0.0))) + min(max(d_wide.x, d_wide.y), 0.0);
		soft = pow(max(dot(r, normalize(vec3(0.02, 1.0, 0.10))), 0.0), 46.0);
		// 一整排灯板：一条连续亮带，中间保留两道细小灯框缝隙
		vec2 d = vec2(abs(hit.x) - 0.84, abs(hit.y) - 0.108);
		float sd = length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0);
		float band = 1.0 - smoothstep(-0.004, 0.010, sd);
		float dseam = abs(abs(hit.x) - 0.52);
		float seam = 1.0 - smoothstep(0.012, 0.045, dseam);
		pane = band * (1.0 - 0.55 * seam);
	}
	// 介质菲涅尔（F0=0.04，掠射端急升）：球心只留一层淡反光，轮廓才压不住地亮，
	// 这是真实转播近景里“玻璃壳”读感的来源，也让宽灯箱不再是一片平贴白斑。
	float f0 = 0.04 + 0.96 * pow(1.0 - facing, 5.0);
	vec3 spec = softbox_tint * f0 * (soft * softbox_gain + pane * pane_gain);

	// 单灯的小锐点高光：真实树脂球近景最扎眼的就是这几颗小亮核
	float spark = 0.0;
	spark += pow(max(dot(r, normalize(lamp_a - world_pos)), 0.0), spark_power);
	spark += pow(max(dot(r, normalize(lamp_b - world_pos)), 0.0), spark_power);
	spark += pow(max(dot(r, normalize(lamp_c - world_pos)), 0.0), spark_power);
	spec += softbox_tint * spark * spark_gain;

	// 菲涅尔边缘：两侧轮廓被环境打亮，树脂球的通透感来源
	float fres = pow(1.0 - facing, 6.0);
	spec += rim_color * fres * rim_gain;

	vec3 body = base_color * albedo_gain * diffuse;
	// 全部光照走 EMISSION：引擎灯光只作用在 ALBEDO 上，这里置零，
	// 彻底切断会带出条纹/台阶的实时阴影与镜面链路。
	ALBEDO = vec3(0.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = body + spec + base_color * albedo_gain * fill_glow;
}
