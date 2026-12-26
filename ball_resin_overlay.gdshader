shader_type spatial;
// 障碍球遮挡球杆用的叠加层：保持与普通球一致的树脂材质，
// 但关闭深度测试并走透明队列，由 render_priority 保证画在球杆之后，
// 这样低机位下画面里看到的是障碍球自然挡住球杆，而不是球杆穿过球体。
render_mode depth_test_disabled, diffuse_burley, specular_schlick_ggx;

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

	float soft = 0.0;
	float pane = 0.0;
	float upward = smoothstep(0.015, 0.16, r_world.y);
	if (upward > 0.0) {
		float t = (ceiling_y - world_pos.y) / max(r_world.y, 0.065);
		vec2 hit = world_pos.xz + r_world.xz * t;
		vec2 d_wide = abs(hit) - vec2(1.46, 0.30);
		float sd_wide = length(max(d_wide, vec2(0.0))) + min(max(d_wide.x, d_wide.y), 0.0);
		soft = (1.0 - smoothstep(-0.34, 0.42, sd_wide)) * upward;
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
	vec3 arena_fill = vec3(0.10, 0.16, 0.27) * rim * 0.22;
	EMISSION = softbox_tint * (soft * 0.30 + pane * 0.92) * softbox_gain * (1.0 + 0.18 * fresnel) + arena_fill + base_color * albedo_gain * fill_glow;
	ALPHA = 1.0;
}