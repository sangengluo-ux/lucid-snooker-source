shader_type spatial;
render_mode unshaded, cull_disabled;
uniform int k;
uniform sampler2D mark : filter_linear_mipmap;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
float sq(float v){return v*v;}
vec3 sky(vec3 d){
 float h=d.y; float a=atan(d.z,d.x);
 vec3 c=vec3(.031,.02,.032)+vec3(.16,.074,.048)*smoothstep(.01,.7,h);
 c+=vec3(1.,.027,.013)*(.8*exp(-sq((h-.05)*80.))+.6*exp(-sq((h-.25)*60.)));
 c+=vec3(.08,.13,.32)*exp(-sq((h+.24)*5.));
 c+=vec3(.6,.39,.21)*pow(max(0.,-h),2.);
 c+=vec3(1.,.91,.76)*pow(abs(cos(6.*a)),48.)*smoothstep(.24,.31,h)*smoothstep(-.83,-.77,-h)*2.;
 c+=vec3(.66,.81,1.)*pow(abs(cos(4.*a+.3)),130.)*smoothstep(-.75,-.12,h)*smoothstep(-.7,-.12,-h)*.95;
 c+=vec3(1.,.95,.78)*smoothstep(.81,.845,h)*3.;
 return c;
}

void fragment(){
 vec3 v=normalize(CAMERA_POSITION_WORLD-p);
 vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
 if(dot(n,v)<0.) n=-n;
 float grain=0.;
 vec3 r=reflect(-v,n);
 float f=pow(1.-clamp(dot(v,n),0.,1.),4.);
 float light=max(dot(n,normalize(vec3(-.32,1.,.21))),0.);
 float spec=max(dot(r,normalize(vec3(.21,1.,.29))),0.);
 vec3 c=vec3(.0);
 if(k==41||k==44)c=vec3(.052,.079,.145)*(.55+light);
 else if(k==42)c=vec3(.91,.72,.43);
 else if(k==50||k==51){
  vec3 env=sky(r);
  vec3 tint=k==50?vec3(1.,.874,.697):vec3(1.,.743,.383);
  c=tint*(env+.08+.11*light+.016*grain)+f*vec3(.5,.37,.17);
  float a=atan(p.z+2.58,p.x);
  if(k==50&&p.y>.134&&p.y<.195)c*=.87+.13*pow(abs(cos(a*20.)),4.);
  if(k==50&&p.y>.34&&p.y<.44)c+=vec3(.44,.01,.02)*pow(abs(cos(1.6*a)),6.);
  c+=vec3(1.,.85,.6)*pow(spec,75.)*2.;
 }else if(k==53)c=vec3(.032,.023,.03)+sky(r)*.14;
 else{
  c=(k==54?vec3(.888,.025,.07):vec3(.044,.182,.56))*(.51+.39*abs(n.z)+.27*light+.06*grain)+f*.2+pow(abs(dot(r,normalize(vec3(.13,.11,1.)))),24.)*.19;

 }
 if(k>=54 && p.y<.46 && abs(p.z+2.58)>.03){
   vec2 q=vec2(fract(UV.y*3.1),p.x*(p.z+2.58)<0. ? UV.x : 1.-UV.x);
   c=mix(c,vec3(.99,.96,.89),texture(mark,vec2(.269+.124*q.x,.358+.29*q.y)).r*.91);
 }
 ALBEDO=c;
}
