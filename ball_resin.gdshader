shader_type spatial;
// 光滑凸面球体不接收阴影贴图：避免近景出现球面横向阴影摩尔纹；台球仍由材质高光与 N·L 明暗表现圆润表面，接触阴影由现有阴影贴片负责。
render_mode diffuse_burley, specular_schlick_ggx, shadows_disabled;

// 树脂台球材质：在保留现有灯光能量的前提下，用材质本身的高清漆层、
// 反射探针和顶部条灯的长条高光，贴近 PCOL 参考的球面质感。
uniform vec3 base_color : source_color = vec3(0.55, 0.08, 0.12);
uniform float resin_roughness : hint_range(0.02, 0.4) = 0.085;
uniform float coat_amount : hint_range(0.0, 1.0) = 0.90;
uniform float coat_roughness : hint_range(0.01, 0.3) = 0.04;
uniform float softbox_gain : hint_range(0.0, 4.0) = 1.18;
uniform float albedo_gain : hint_range(0.5, 2.0) = 0.98;
uniform float fill_glow : hint_range(0.0, 0.2) = 0.006;
uniform vec3 softbox_tint : source_color = vec3(1.0, 0.96, 0.88);
uniform float ceiling_y = 1.31;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n_world = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 v_world = normalize(INV_VIEW_MATRIX[3].xyz - world_pos);
	vec3 r_world = reflect(-v_world, n_world);

	ALBEDO = base_color * albedo_gain;
	ROUGHNESS = resin_roughness;
	SPECULAR = 0.5;
	METALLIC = 0.0;
	CLEARCOAT = coat_amount;
	CLEARCOAT_ROUGHNESS = coat_roughness;

	// 三组顶部灯板在球面清漆层上的反射：一块柔和的大灯箱反光 + 三格清晰的灯板高光，
// 球面曲率会把它们自然弯成电视近景里常见的柔和条状高光，而不是单一白色短条。
	float soft = 0.0;
	float pane = 0.0;
	float upward = smoothstep(0.015, 0.16, r_world.y);
	if (upward > 0.0) {
		float t = (ceiling_y - world_pos.y) / max(r_world.y, 0.065);
		vec2 hit = world_pos.xz + r_world.xz * t;
		// 外层大灯箱柔光
		vec2 d_wide = abs(hit) - vec2(1.46, 0.30);
		float sd_wide = length(max(d_wide, vec2(0.0))) + min(max(d_wide.x, d_wide.y), 0.0);
		soft = (1.0 - smoothstep(-0.34, 0.42, sd_wide)) * upward;
		// 三块并列灯板，保留细窄的灯框分隔
		float gx = abs(hit.x);
		if (gx < 1.46) {
			float local_x = gx < 0.49 ? gx : gx - 0.98;
			vec2 d = vec2(abs(local_x) - 0.39, abs(hit.y) - 0.205);
			float sd = length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0);
			pane = (1.0 - smoothstep(-0.022, 0.048, sd)) * upward;
		}
	}
	float fresnel = pow(1.0 - clamp(dot(n_world, v_world), 0.0, 1.0), 3.0);
	float rim = pow(1.0 - clamp(dot(n_world, v_world), 0.0, 1.0), 4.0);
	// 场馆 LED 的冷蓝边缘反光，让暗部球面不再是一块纯色塑料。
	vec3 arena_fill = vec3(0.10, 0.16, 0.27) * rim * 0.22;
	EMISSION = softbox_tint * (soft * 0.30 + pane * 0.92) * softbox_gain * (1.0 + 0.18 * fresnel) + arena_fill + base_color * albedo_gain * fill_glow;
}