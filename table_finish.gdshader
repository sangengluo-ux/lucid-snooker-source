shader_type spatial;
render_mode cull_disabled;
uniform int kind;
uniform sampler2D inscription : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float rail_top;
uniform sampler2D emblem : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D hide_grain : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D felt_color : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D felt_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D felt_roughness : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D felt_ao : filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 pos;
varying vec3 face;
void vertex(){face=NORMAL;pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;}
float hash21(vec2 p) {
	vec3 p3=fract(p.xyx*vec3(.1031,.1030,.0973));
	p3+=dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
float noise2(vec2 p) {
	vec2 b=floor(p), f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash21(b),hash21(b+vec2(1,0)),f.x),mix(hash21(b+vec2(0,1)),hash21(b+vec2(1,1)),f.x),f.y)-.5;
}
float detail(vec2 p){
	return noise2(p)*(1.-smoothstep(.36,1.25,max(length(dFdx(p)),length(dFdy(p)))));
}
void fragment(){
	vec2 q=pos.xz;
	vec2 uv=q;
	vec2 dist=vec2(1.7845,.889)-abs(q);
	float edge=min(dist.x,dist.y);
	float d=min(length(dist+.03394),length(vec2(q.x,dist.y+.046)));
	float rough=.9;
	float spec=.18;
	vec3 c=vec3(.1);
	if(kind==1 || kind==5){
		float nap=detail(uv*vec2(880.,1340.))*.138+detail(uv*vec2(1750.,600.))*.085;
		nap+=detail(uv*vec2(112.,181.))*.052+noise2(uv*vec2(14.,28.))*.025;
		if(kind==5){
			vec3 weights=pow(abs(face),vec3(3.0));
			weights/=max(dot(weights,vec3(1.)),.001);
			nap=nap*weights.y+.158*(weights.x*detail(pos.zy*1150.)+weights.z*detail(pos.xy*1150.));
		}
		// 台呢：更深的森林绿底 + 可读的短绒方向纹理 + 贴图法线，
		// 在不改动任何灯光能量的前提下接近 PCOL 的台呢质感。
		float nap_visible=detail(uv*vec2(360.,560.))*.085+detail(uv*vec2(760.,240.))*.05+noise2(uv*vec2(150.,180.))*.05+noise2(uv*vec2(310.,270.))*.04+noise2(uv*vec2(520.,60.))*.022+noise2(uv*vec2(38.,64.))*.016;
		nap+=nap_visible;
		// 转播灯光下的台呢：偏祖母绿的深色底，近灯区更亮、远库边自然压暗，避免整块荧光绿。
		c=vec3(.085,.168,.115)*(1.+nap*1.34);
		vec2 felt_uv=q*2.7;
		if(kind==1){
			float light_pool=exp(-dot(q*vec2(.42,.72),q*vec2(.42,.72))*0.72);
			c*=.935+.105*light_pool;
			c*=.965+.035*smoothstep(-.004,.048,edge);
			c*=1.+.024*detail(q*vec2(6.,68.));
			c*=.955+.045*smoothstep(.043,.092,d);
			vec3 felt_tex=texture(felt_color,felt_uv).rgb;
			float felt_luma=dot(felt_tex,vec3(.299,.587,.114));
			c*=mix(vec3(1.),felt_tex/max(felt_luma,.001),.18);
			c*=.99+.46*smoothstep(.08,.36,felt_luma);
			float felt_ao_value=texture(felt_ao,felt_uv).r;
			c*=mix(1.,felt_ao_value,.12);
			EMISSION=c*(.138+.102*light_pool)*vec3(.96,1.,.96);
		}else{
			// Positive X and negative X have opposite reading directions from the two end rails.
			vec2 mark=vec2(-sign(pos.x)*pos.z/.112,(abs(pos.x)-1.812)/(.112*422./1320.))+.5;
			vec2 st=(vec2(116.,425.)+mark*vec2(1320.,422.))/vec2(1536.,1278.);
			vec3 ink=texture(emblem,st).rgb;
			if(pos.y>rail_top*.84 && abs(pos.z)<.063 && abs(pos.x)>1.794){
				float coverage=smoothstep(.035,.49,ink.r-ink.b);
				float stitch=detail(vec2(pos.z+pos.x*.36,pos.x)*vec2(3050.,195.));
				vec3 thread=mix(vec3(.68,.018,.033),vec3(.80,.565,.187),smoothstep(.10,.49,ink.g));
				c=mix(c,thread*(.93+.07*ink.r)*(1.+nap+.13*stitch),coverage);
			}
			// 库边内侧只补少量绿色反弹光，保留受光渐变；贴台面处留一条窄接触暗带，避免大块死黑。
			float contact_band=smoothstep(0.0, rail_top*0.14, pos.y);
			c*=mix(0.42, 1.0, contact_band);
			c*=.92+.08*smoothstep(0.0, rail_top, pos.y);
			EMISSION=c*(0.12+0.10*smoothstep(0.0, rail_top, pos.y))*vec3(.96,1.,.96);
		}
		float grazing=pow(1.-clamp(abs(dot(VIEW,NORMAL)),0.,1.),3.);
		c+=vec3(.005,.012,.009)*grazing;
		rough=.94;spec=.062;
		if(kind==1){
			float felt_rough_tex=texture(felt_roughness,felt_uv).r;
			rough=mix(.82,.97,felt_rough_tex);
			NORMAL_MAP=texture(felt_normal,felt_uv).rgb;
			NORMAL_MAP_DEPTH=.64;
		}
	}else if(kind==2){
		vec3 fn=normalize(face);
		float vert=1.0-smoothstep(.42,.72,abs(fn.y));
		float across=min(dist.x,dist.y);
		float along=(dist.y<dist.x)?pos.x:pos.z;
		if(vert>.5){
			across=pos.y;
			along=(abs(fn.x)>abs(fn.z))?pos.z:pos.x;
		}
		// 贴边顺纹：纹理沿库边/裙板长度延伸，只做极小的起伏
		float wave=noise2(vec2(along*1.6,across*7.))*.0038+noise2(vec2(along*7.5,across*3.))*.0013;
		float y=across+wave;
		float band=detail(vec2(along*2.4,y*210.));
		float stripe=detail(vec2(along*5.8,y*650.));
		float pores=detail(vec2(along*24.,y*1780.));
		float grain=band*.27+stripe*.22+pores*.12;
		c=vec3(.22,.125,.082)*(1.+grain*1.42)+vec3(.034,.010,.005)*band;
		float burl=noise2(vec2(along*2.6,y*58.));
		float veins=detail(vec2(along*3.6,y*330.+burl*3.));
		c+=vec3(.072,.033,.015)*(burl+.45*veins);
		rough=.25+.06*grain;spec=.24;
		vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,normalize(NORMAL));
		float fres=pow(1.-clamp(abs(dot(normalize(NORMAL),VIEW)),0.,1.),4.);
		vec2 lamp=abs(pos.xz+ray.xz*((1.34-pos.y)/max(.001,ray.y)));
		float pane=(1.-smoothstep(1.32,1.62,lamp.x))*(1.-smoothstep(.26,.43,lamp.y))*step(.01,ray.y);
		pane*=.55+.45*smoothstep(.008,.055,min(abs(lamp.x-.49),lamp.y));
		float strip=exp(-abs(ray.y-.22)*20.)*(.57+.43*cos(along*3.3));
		float sheen=exp(-abs(ray.y-.58)*5.);
		// 红木以深暖红棕为主，只保留克制的暖色漆面高光，避免白光/环境蓝光把木色冲淡发灰。
		EMISSION=(vec3(.95,.86,.72)*(.048*pane+.026*strip+.007*sheen)+vec3(.028,.013,.008)*fres)*(.90+.2*grain);
		// 背光面与台座侧壁用木色本身做少量回光，保持红木色而不是一片死黑。
		EMISSION+=c*(.025+.26*vert+.06*fres)*(.82+.36*grain);
		float aa=max(.0001,fwidth(pos.y)*.55);
		float rib=abs(pos.y+.012);
		float trim=(1.-smoothstep(.001,.003+aa,rib))*smoothstep(.55,.86,vert)*min(1.,.002/aa);
		float rail=abs(edge+.108);
		float wire=(1.-smoothstep(.0005,.0016+fwidth(edge)*.6,rail))*min(1.,.0014/max(.0001,fwidth(edge)))*smoothstep(.75,.97,fn.y);
		float inner_edge=abs(edge);
		float inlay=(1.-smoothstep(.00032,.00095+fwidth(edge)*.5,inner_edge))*min(1.,.001/max(.0001,fwidth(edge)))*smoothstep(.72,.96,fn.y);
		float gilt=max(trim,wire);
		c=mix(c,vec3(.69,.473,.232),gilt);
		c=mix(c,vec3(.72,.69,.62),inlay);
		EMISSION+=vec3(.33,.233,.11)*gilt+vec3(.10,.10,.09)*inlay+vec3(.045,.022,.012)*exp(-abs(ray.y+.06)*24.)*vert;
		if(pos.y<-.095){c*=.82;EMISSION*=.78;}
		if(pos.y<-.036){
			c*=.90+.10*(1.-smoothstep(-.071,-.046,pos.y));
		}
		// 库边内侧（袋口里侧）压成暗皮革，避免袋口露出亮木
		if(abs(fn.y)<.35 && dot(fn.xz,q)<0.0){
			c=vec3(.034,.030,.032);
			rough=.78;spec=.08;EMISSION=vec3(0.);
		}
	
		vec2 lettering=vec2(sign(pos.z)*pos.x-.89225,-pos.y-.049)/vec2(.48,.054)+.5;
		if(abs(pos.z)>.94 && sign(pos.z)*fn.z>.5 && max(abs(lettering.x-.5),abs(lettering.y-.5))<.5){
			float fill=texture(inscription,lettering).r;
			float relief=texture(inscription,lettering+vec2(.0015,.018)).r-texture(inscription,lettering-vec2(.0015,.018)).r;
			// 铭文做成哑光铜金色并压在泛光阈值以下：原来的近白高光叠加在近处会被 ACES/glow 放大成发白闪烁的亮斑，遮住出杆视线。
			c=mix(c,vec3(.72,.55,.27),fill)+vec3(.060,.045,.020)*relief;
			EMISSION=mix(EMISSION,vec3(.17,.120,.050),fill);
			rough=mix(rough,.58,fill);
			spec=mix(spec,.14,fill);
		}
	}else if(kind==4){
		// Triplanar grain follows the rolled crown and the vertical skirt without stretching.
		vec3 w=pow(abs(face),vec3(5.));
		w/=max(.001,dot(w,vec3(1.)));
		vec3 p=pos*4.2;
		vec3 hide=texture(hide_grain,p.zy).rgb*w.x+texture(hide_grain,p.xz).rgb*w.y+texture(hide_grain,p.xy).rgb*w.z;
		float grain=dot(hide,vec3(.33,.51,.16))-(OUTPUT_IS_SRGB?.497:.224);
		// 袋口皮革：卡其色，纵向受光由上到下柔和衰减，皮纹起伏带出明暗层次
		float shade=.86+.14*smoothstep(-.012,rail_top,pos.y);
		c=vec3(.886,.842,.754)*shade*(1.+.43*grain);
		bool mid=abs(q.x)<.2;
		vec2 ext=mid?vec2(0.,sign(q.y)):sign(q)*.70710678;
		vec2 center=mid?vec2(0.,sign(q.y)*.935):sign(q)*vec2(1.81844,.92294);
		vec2 badge=vec2(dot(q-center,vec2(ext.y,-ext.x)), -pos.y-.022)/vec2(.041,.0131)+.5;
		vec2 coord=(vec2(116.,425.)+badge*vec2(1320.,422.))/vec2(1536.,1278.);
		vec3 stamp=texture(emblem,coord).rgb;
		float arch=atan(q.y-center.y,q.x-center.x);
		float sew=abs(pos.y-.014);
		float aa=max(.00014,fwidth(pos.y)*.55);
		float stitches=smoothstep(-.38,.06,cos(arch*74.));
		float line=1.-smoothstep(.00068-aa,.00068+aa,sew);
		float skirt=smoothstep(.32,.72,dot(face.xz,ext))*(1.-smoothstep(.25,.64,abs(face.y)));
		c*=1.-line*skirt*(.10+.30*stitches)*(1.-smoothstep(.001,.004,aa));
		float ink=smoothstep(.04,.39,stamp.r-stamp.b);
		if(dot(face.xz,ext)>.49 && max(abs(badge.x-.5),abs(badge.y-.5))<.5){
			float bevel=clamp(dFdy(ink)*.7+dFdx(ink)*.3,-.5,.5);
			c=mix(c,vec3(.32,.153,.075)*(1.+grain*.45),ink)*(1.-bevel);
		}
		float middle_fill=0.0;
		if(mid){
			// 中袋正对中央射灯：统一成底袋的暖皮革色，压掉上沿冷白高光，并给外侧布袋少量补光。
			c*=vec3(.94,.88,.78);
			float crown=smoothstep(.48,.86,abs(face.y));
			c*=mix(vec3(1.0),vec3(.62,.53,.58),crown);
			middle_fill=skirt*.06;
		}
		EMISSION=c*((1.-smoothstep(.004,rail_top,pos.y))*.16+middle_fill);
		rough=clamp(.58-grain*.30,.42,.82);spec=.18;
		if(mid){
			rough=max(rough,.82);
			spec=.06;
		}
	}else if(kind==3){
		// Approximate the broad arena softboxes on polished brass, also below the apron.
		vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,normalize(NORMAL));
		float broad=pow(max(0.,1.-abs(ray.y-.39)),6.);
		float strip=pow(max(0.,1.-abs(ray.y-.63)),36.);
		float rim=pow(1.-abs(dot(normalize(NORMAL),VIEW)),3.);
		vec3 gold=vec3(.73,.51,.25);
		c=gold;
		rough=.33;
		spec=.46;
		METALLIC=.58;
		float window=pow(abs(dot(ray.xz,vec2(.8944,.4472))),6.);
		float edge_light=pow(abs(dot(ray.xz,vec2(-.600,.800))),26.);
		float backing=.072;
		float pool=kind==3?smoothstep(-.821,-.793,pos.y)*(1.-.53*smoothstep(-.34,-.15,pos.y)):1.;
		float sheen=.083*smoothstep(-.05,.012,pos.y);
		EMISSION=pool*(gold*(backing+.25*broad+.12*rim+.2*window+sheen)+vec3(.72,.65,.44)*(.56*strip+.32*edge_light)+vec3(.07,.088,.12)*exp(-abs(ray.y+.23)*9.));
	}else if(kind==7){
		c=vec3(.84,.855,.764);
	}else if(kind==10 || kind==11){
		c=kind==10?vec3(.21,.203,.207):vec3(.53,.63,.75);
		rough=.29;METALLIC=.48;spec=.52;
		EMISSION=c*(.43+.3*abs(normalize(face).y));
	}else{
		c=vec3(.62,.61,.57)*(.42+.58*smoothstep(.005,.14,-pos.y));
		EMISSION=c*.46;
		rough=.59;
	}
	ALBEDO=OUTPUT_IS_SRGB?c:pow(c,vec3(2.2));
	ROUGHNESS=rough;SPECULAR=spec;
}
