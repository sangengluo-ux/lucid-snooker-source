shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 albedo : source_color = vec3(1.0);
uniform float roughness = 0.5;
uniform float metallic = 0.0;
uniform float specular = 0.5;
uniform float clip_enabled = 0.0;
uniform vec2 clip_origin = vec2(0.0);
uniform vec2 clip_dir = vec2(0.0, 1.0);
uniform float clip_max = 1000.0;

varying vec2 clip_pos;

void vertex() {
	clip_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	if (clip_enabled > 0.5 && dot(clip_pos - clip_origin, clip_dir) > clip_max) {
		discard;
	}
	ALBEDO = albedo;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	SPECULAR = specular;
}