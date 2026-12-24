shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D seats : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D corner : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tunnel : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int section;
void fragment(){
 float u=UV.x;
 float h=clamp(UV.y,0.,1.);
 float v=1.-h/(1.14-.14*h);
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
 vec3 color=texture(seats,vec2(ux,v)).rgb;
 if(section==1 || section==7){
  float ty=1.-h/(.52+.48*h);
  float x=.5+(u-.5)*mix(.94,1.16,h);
  float side=section==1 ? u : 1.-u;
  float a=side<.5 ? .75+side*.32 : (1.-side)*.32;
  float seat_x=section==1 ? a : 1.-a;
  vec3 edge=texture(seats,vec2(seat_x,v)).rgb;
  vec3 entry=texture(tunnel,vec2(x,ty)).rgb;
  float border=smoothstep(.0,.075,min(u,1.-u));
  color=mix(edge,entry,border);
 }
 ALBEDO=color;
}
