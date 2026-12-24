shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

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

	// 三盏顶部条灯在球面清漆层上的反射（位置与场景灯具一致，不额外增加灯光）。
	float bar = 0.0;
	float upward = smoothstep(0.015, 0.16, r_world.y);
	if (upward > 0.0) {
		float t = (ceiling_y - world_pos.y) / max(r_world.y, 0.06);
		vec2 hit = world_pos.xz + r_world.xz * t;
		// 一整条顶部灯带，避免被分成几个小光斑；球面曲率会把它自然弯成参考图里的长条高光。
		vec2 d = abs(hit) - vec2(1.28, 0.19);
		float sd = length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0);
		bar = (1.0 - smoothstep(-0.032, 0.048, sd)) * upward;
	}
	float fresnel = pow(1.0 - clamp(dot(n_world, v_world), 0.0, 1.0), 3.0);
	EMISSION = softbox_tint * bar * softbox_gain * (1.0 + 0.22 * fresnel) + base_color * albedo_gain * fill_glow;
}