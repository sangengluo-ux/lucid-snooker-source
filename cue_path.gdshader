shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform vec4 guide_color : source_color;
uniform bool trail;
uniform float length_m = 1.0;

vec2 perpendicular(vec4 p, vec4 d, vec2 viewport) {
	vec2 t = (d.xy * p.w - p.xy * d.w) * viewport;
	return vec2(-t.y,t.x) / max(length(t), 0.00001);
}

void vertex() {
	mat4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX;
	vec4 center = clip * vec4(VERTEX, 1.);
	vec2 a = perpendicular(center, clip * vec4(NORMAL,0.), VIEWPORT_SIZE);
	vec2 b = perpendicular(center, clip * vec4(UV2.x,0.,UV2.y,0.), VIEWPORT_SIZE);
	vec2 join = a + b;
	join = dot(join,join) < .0001 ? a : normalize(join);
	float half_width = (trail ? 4.65 : 2.78) * max(.90, sqrt(VIEWPORT_SIZE.y / 800.));
	vec2 offset = join * (UV.y * 2. - 1.) * half_width / max(dot(a,join),.72);
	center.xy += offset * (2. / VIEWPORT_SIZE) * center.w;
	POSITION = center;
}

void fragment() {
	float t = clamp(UV.x / max(.0001,length_m),0.,1.);
	float edge = abs(UV.y * 2. - 1.);
	float aa = clamp(fwidth(UV.y)*2.,.08,.75);
	float rim = smoothstep(.38, .94, edge);
	vec3 silk = mix(guide_color.rgb, vec3(1.), (trail ? .16 : .43) * (1. - edge));
	ALBEDO = mix(silk,guide_color.rgb * vec3(.105,.25,.32),rim * .87);
	ALPHA = (1. - smoothstep(1. - aa,1.,edge)) * (trail ? mix(.99,.80,t) : .96);

	if(trail){
		ALBEDO=vec3(1.);
		ALPHA=(.54*(1.-smoothstep(.08,.47,edge))+.24*(1.-smoothstep(.16,1.,edge)))*mix(1.,.68,t);
	}
}
