shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled;
uniform vec4 guide_color : source_color;
uniform bool trail = false;
uniform float length_m = 1.0;
uniform float strength = 1.0;

void fragment(){
	float t=clamp(UV.x/max(length_m,0.0001),0.,1.);
	float edge=abs(UV.y*2.-1.);
	float aa=clamp(fwidth(UV.y)*2.4,.045,.6);
	float lane=1.-smoothstep(1.-aa,1.,edge);
	float rim=1.-smoothstep(.032,.075+aa,abs(edge-.84));
	// 越接近前方圆圈越淡，带子在圆圈外缘前自然消失，不穿进圆圈。
	float fade_len=clamp(length_m*.36,.07,.30);
	float end_fade=1.-smoothstep(max(length_m-fade_len,0.),length_m,UV.x);
	end_fade=pow(max(end_fade,0.),1.25);
	float fade=mix(1.,.68,t)*end_fade;
	ALBEDO=vec3(.96,.985,.945);
	ALPHA=clamp((lane*(.032+.022*(1.-edge))+rim*.24)*fade*strength,0.,1.);
}