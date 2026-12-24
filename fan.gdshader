shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled;
uniform vec2 center_xz;
uniform vec2 heading;
uniform float spread;
uniform float reach;
uniform float fade_length;
varying vec2 bed;

void vertex(){
	bed=VERTEX.xz;
}

void fragment(){
	vec2 rel=bed-center_xz;
	float forward=dot(rel,heading);
	float across=dot(rel,vec2(-heading.y,heading.x));
	float width=forward*spread;
	float d=abs(across)-width;
	// 柔化过的扇形边界：只有一层很淡的羽化，不再描出硬边。
	float aa=max(0.00022,1.35*(fwidth(across)+fwidth(width)));
	float side=1.-smoothstep(-aa,aa,d);
	float radius=length(rel);
	float front=1.-smoothstep(reach*0.38,reach,max(radius,0.0001));
	float start=smoothstep(0.0,0.012,forward);
	ALBEDO=vec3(.96,.985,.945);
	ALPHA=0.11*side*front*start;
}