shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D seats : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D corner : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tunnel : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int section;
vec3 grade_crowd(vec3 c){
 // 把观众席从高饱和霓虹蓝拉回偏中性的现场肤色与深蓝暗部，保留报纸印刷般的颗粒层次。
 c=pow(max(c,vec3(0.0)),vec3(0.84));
 c=mix(vec3(dot(c,vec3(.299,.587,.114))),c,.66);
 c*=vec3(1.12,1.02,.98)*1.04;
 return c;
}
void fragment(){
 float u=UV.x;
 float h=clamp(UV.y,0.,1.);
 float v=1.-h/(1.14-.14*h);
 // 原贴图上半部分接近全黑屋顶；把看台可见高度映射到贴图里的真实观众区，
 // 让低机位转播镜头背后的上层看台也有人群层次，而不是一片黑。
 float crowd_v=mix(.33,1.0,v);
 // Single unwrapped seating strip across 2..6. Mirror at texture
 // borders only, never cross-fade faces from unrelated photographs.
 float t=0.;
 if(section==2){t=u;}
 if(section==3){t=1.+.25*u;}
 if(section==4){t=1.25+.5*u;}
 if(section==5){t=1.75+.25*u;}
 if(section==6){t=2.+u;}
 if(section==0){t=.25+.5*u;}
 float ux=1.-abs(mod(t,2.)-1.);
 vec3 color=grade_crowd(texture(seats,vec2(ux,crowd_v)).rgb);
 float depth_gain=mix(.82,1.08,smoothstep(0.0,.62,h));
 color*=depth_gain;
 color+=vec3(.006,.010,.022)*smoothstep(.58,1.0,h);
 if(section==1 || section==7){
  float ty=1.-h/(.52+.48*h);
  float x=.5+(u-.5)*mix(.94,1.16,h);
  float side=section==1 ? u : 1.-u;
  float a=side<.5 ? .75+side*.32 : (1.-side)*.32;
  float seat_x=section==1 ? a : 1.-a;
  vec3 edge=grade_crowd(texture(seats,vec2(seat_x,crowd_v)).rgb)*depth_gain;
  vec3 entry=texture(tunnel,vec2(x,ty)).rgb;
  float border=smoothstep(.0,.075,min(u,1.-u));
  color=mix(edge,entry,border);
 }
 ALBEDO=color;
}
