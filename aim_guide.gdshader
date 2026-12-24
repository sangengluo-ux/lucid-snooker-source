shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform vec4 guide_color : source_color;
uniform bool trail = false;
uniform bool fan = false;
uniform bool gold = false;
uniform float length_m = 1.0;
uniform float strength = 1.0;
uniform float width_m = .004;
varying vec2 bed;
void vertex(){
 if(!fan){
  vec4 origin=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
  vec4 across=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(NORMAL,0.);
  vec4 along=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(-NORMAL.z,0.,NORMAL.x,0.);
  vec2 a=(across.xy*origin.w-origin.xy*across.w)*VIEWPORT_SIZE;
  vec2 b=(along.xy*origin.w-origin.xy*along.w)*VIEWPORT_SIZE;
  float density=abs(a.x*b.y-a.y*b.x)/max(length(b)*origin.w*origin.w*2.,.00001);
  float target=gold ? (strength<.8?1.45:3.05) : 3.6;
  float extra=clamp(target/max(density,1.)-width_m,0.,.010);
  VERTEX+=NORMAL*(UV.y*2.-1.)*extra;
 }
 bed=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
void fragment(){
 if(abs(bed.x)>1.7845 || abs(bed.y)>.889) discard;
 float t = clamp(UV.x/max(length_m,0.0001),0.,1.);
 float edge = abs(2.*UV.y-1.);
 float aa = clamp(fwidth(UV.y)*2.,.07,.85);
 float coverage = 1.-smoothstep(1.-aa,1.,edge);
 float fade = (gold || trail) ? mix(1.,.36,t) : mix(.48,1.,t);
 ALBEDO = mix(guide_color.rgb,vec3(1.),.19*(1.-edge));
 ALPHA = fan ? mix(.43,.20,UV.x) : strength*coverage*fade;
 if(!fan && !gold){
  // A soft darker rim remains legible on brightly lit baize.
  float rim=smoothstep(.54-aa*.22,.94,edge);
  vec3 edge_color=trail ? vec3(.025,.18,.37) : vec3(.12,.26,.29);
  ALBEDO=mix(ALBEDO,edge_color,rim*.78);
  ALPHA=coverage*(trail ? mix(1.,.64,t) : mix(.83,1.,t));
 }
}
