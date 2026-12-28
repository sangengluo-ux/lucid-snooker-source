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
		// 细密短绒：主体改为高频微绒粒，压掉大块斑驳噪点；长条方向纤维带出顺毛感。
		float nap=detail(uv*vec2(1500.,2200.))*.070+detail(uv*vec2(2800.,960.))*.040;
		if(kind==5){
			vec3 weights=pow(abs(face),vec3(3.0));
			weights/=max(dot(weights,vec3(1.)),.001);
			float side_nap=detail(pos.zy*480.)*.060+detail(pos.xy*480.)*.060+detail(pos.zy*1450.)*.110+detail(pos.xy*1450.)*.110+detail(pos.zy*2900.)*.050+detail(pos.xy*2900.)*.050+detail(pos.zy*5200.)*.030+detail(pos.xy*5200.)*.030;
			float top_nap=detail(uv*vec2(480.,760.))*.055+detail(uv*vec2(1150.,1800.))*.080+detail(uv*vec2(640.,2300.))*.050+detail(uv*vec2(2400.,3600.))*.028;
			nap=weights.y*top_nap+(1.-weights.y)*side_nap*.72;
			nap+=detail(vec2(pos.x*95.+pos.z*30.,pos.y*1400.))*.030;
		}else{
			nap+=detail(vec2(uv.x*190.,uv.y*1650.))*.042+detail(vec2(uv.x*70.,uv.y*720.))*.032;
			nap+=detail(vec2(uv.x*36.,uv.y*320.))*.020;
			nap+=detail(vec2(uv.x*240.,uv.y*760.))*.045+detail(vec2(uv.x*620.,uv.y*1500.))*.045;
			nap+=detail(uv*vec2(3200.,4600.))*.028;
		}
		// 转播灯光下的台呢：偏祖母绿的深色底，近灯区更亮、远库边自然压暗，避免整块荧光绿。
		c=vec3(.085,.168,.115)*(1.+nap*1.26);
		// 绒面方向光泽：沿台长纤维方向的视角掠射泛光，近景不再是均匀麻布感。
		vec3 nrm=normalize(NORMAL);
		vec3 vdir3=normalize(VIEW);
		float vel=pow(1.-clamp(abs(dot(nrm,vdir3)),0.,1.),2.25);
		vec2 vflat=normalize(vdir3.xz+vec2(.0001));
		float napf=dot(vflat,normalize(vec2(1.0,.16)));
		float sheen=vel*(.58+.42*napf);
		c*=1.+sheen*(kind==1?.30:.34);
		vec2 felt_uv=q*2.7;
		if(kind==1){
			float light_pool=exp(-dot(q*vec2(.42,.72),q*vec2(.42,.72))*0.72);
			c*=.935+.105*light_pool;
			c*=.965+.035*smoothstep(-.004,.048,edge);
			c*=1.+.022*detail(q*vec2(6.,68.));
			c*=.955+.045*smoothstep(.043,.092,d);
			vec3 felt_tex=texture(felt_color,felt_uv).rgb;
			float felt_luma=dot(felt_tex,vec3(.299,.587,.114));
			c*=mix(vec3(1.),felt_tex/max(felt_luma,.001),.20);
			c*=.99+.40*smoothstep(.08,.36,felt_luma);
			float felt_ao_value=texture(felt_ao,felt_uv).r;
			c*=mix(1.,felt_ao_value,.10);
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
			// 库边：贴台面处留接触暗带
			float contact_band=smoothstep(0.0, rail_top*0.16, pos.y);
			c*=mix(0.40, 1.0, contact_band);
			// 库鼻圆角高光：立面靠顶一圈 + 顶面靠库鼻一条柔和亮带，模拟包布圆边受光
			float top_face=smoothstep(.55,.90,face.y);
			float wall_face=1.-smoothstep(.35,.75,abs(face.y));
			bool end_rail=abs(q.x)>1.80;
			float across=end_rail?abs(q.x):abs(q.y);
			float half_len=end_rail?1.7845:.889;
			float from_nose=across-half_len;
			float bevel=1.-smoothstep(0.0,.018,abs(from_nose));
			c*=1.+wall_face*bevel*.20*smoothstep(.40,.98,pos.y/rail_top);
			c*=1.+top_face*bevel*.22;
			// 库边与木框衔接处压一条柔和过渡暗带，弱化生硬台阶
			float from_back=.0545-from_nose;
			float seam=top_face*(1.-smoothstep(0.0,.014,from_back));
			c*=1.-seam*.45;
			// 库背上缘给一点柔和倒角亮线，衔接木框更自然
			float lip=(1.-smoothstep(.006,.016,abs(from_back-.006)))*(1.-top_face*.6);
			c*=1.+lip*.06;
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
		}else{
			rough=.93;spec=.055;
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
		// 贴边顺纹：纹理沿库边/裙板长度延伸，加入缓慢的纹路游走与大尺度山水纹，避免平面条纹感
		float drift=noise2(vec2(along*1.15,across*8.))*.55+noise2(vec2(along*3.2,across*16.))*.25;
		float wave=noise2(vec2(along*1.6,across*7.))*.0042+noise2(vec2(along*7.5,across*3.))*.0014+drift*.0048;
		float y=across+wave;
		float band=detail(vec2(along*2.2,y*195.));
		float stripe=detail(vec2(along*5.2,y*620.));
		float pores=detail(vec2(along*24.,y*1750.));
		float figure=detail(vec2(along*1.15,y*50.+drift*2.6));
		float grain=band*.23+stripe*.19+pores*.12+figure*.17;
		c=vec3(.22,.125,.082)*(1.+grain*1.32)+vec3(.034,.010,.005)*(band+.5*figure);
		float burl=noise2(vec2(along*2.6,y*58.));
		float veins=detail(vec2(along*3.6,y*330.+burl*3.));
		c+=vec3(.072,.033,.015)*(burl+.45*veins);
		// 色相在深枣红与暖棕之间轻微游走
		c*=mix(vec3(.95,.90,.86),vec3(1.06,1.01,.96),.5+.5*noise2(vec2(along*.8,y*26.)));
		rough=.24+.07*grain;spec=.26;
		vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,normalize(NORMAL));
		float fres=pow(1.-clamp(abs(dot(normalize(NORMAL),VIEW)),0.,1.),4.);
		float clear=pow(1.-clamp(abs(dot(normalize(NORMAL),VIEW)),0.,1.),5.5);
		vec2 lamp=abs(pos.xz+ray.xz*((1.34-pos.y)/max(.001,ray.y)));
		float pane=(1.-smoothstep(1.32,1.62,lamp.x))*(1.-smoothstep(.26,.43,lamp.y))*step(.01,ray.y);
		pane*=.55+.45*smoothstep(.008,.055,min(abs(lamp.x-.49),lamp.y));
		float strip=exp(-abs(ray.y-.22)*20.)*(.57+.43*cos(along*3.3));
		float sheen=exp(-abs(ray.y-.58)*5.);
		// 清漆层：在原有灯箱倒影上加一档随视角收紧的镜面反光 + 掠射天光，漆面有层次但不过亮
		float lacquer=.90+.20*(.5+.5*noise2(vec2(along*1.7,y*44.)));
		EMISSION=(vec3(.95,.86,.72)*(.049*pane*lacquer+.026*strip*lacquer+.008*sheen)+vec3(.028,.016,.010)*fres+vec3(.075,.070,.065)*clear*.20)*(.88+.24*grain);
		// 背光面与台座侧壁用木色本身做少量回光，保持红木色而不是一片死黑。
		EMISSION+=c*(.025+.26*vert+.06*fres)*(.82+.36*grain);
		float aa=max(.0001,fwidth(pos.y)*.55);
		float rib=abs(pos.y+.012);
		float trim_zone=smoothstep(.55,.86,vert);
		float trim_groove=(1.-smoothstep(.0021,.0048+aa,rib))*trim_zone*min(1.,.0026/aa);
		float trim=(1.-smoothstep(.0005,.0015+aa,rib))*trim_zone*min(1.,.0016/aa);
		float eaa=max(.0001,fwidth(edge));
		float rail=abs(edge+.108);
		float wire_zone=smoothstep(.75,.97,fn.y);
		float wire_groove=(1.-smoothstep(.0013,.0030+fwidth(edge)*.7,rail))*min(1.,.0020/eaa)*wire_zone;
		float wire=(1.-smoothstep(.00035,.0011+fwidth(edge)*.5,rail))*min(1.,.0012/eaa)*wire_zone;
		float inner_edge=abs(edge);
		float inlay=(1.-smoothstep(.00032,.00095+fwidth(edge)*.5,inner_edge))*min(1.,.001/eaa)*smoothstep(.72,.96,fn.y);
		float gilt=max(trim,wire);
		// 金线嵌入处先压一条细槽暗影，再让金线中心起一道倒角高光、两侧收暗，不再是生硬平涂亮条
		float groove=max(trim_groove*(1.-trim),wire_groove*(1.-wire));
		c*=1.-groove*.45;
		float ridge=max((1.-smoothstep(0.0,.00072+aa,rib))*trim_zone,(1.-smoothstep(0.0,.00055+fwidth(edge)*.5,rail))*wire_zone);
		c=mix(c,vec3(.46,.31,.15)+vec3(.25,.20,.115)*ridge*(1.-inlay),gilt);
		c=mix(c,vec3(.52,.50,.44),inlay*.85);
		rough=mix(rough,.40,gilt);spec=mix(spec,.32,gilt);
		EMISSION+=gilt*(vec3(.105,.074,.036)+vec3(.130,.098,.048)*ridge)+vec3(.048,.048,.042)*inlay+vec3(.045,.022,.012)*exp(-abs(ray.y+.06)*24.)*vert;
		if(pos.y<-.095){c*=.82;EMISSION*=.78;}
		if(pos.y<-.036){
			c*=.90+.10*(1.-smoothstep(-.071,-.046,pos.y));
		}
		// 库边内侧（袋口里侧）压成暗皮革，避免袋口露出亮木
		if(abs(fn.y)<.35 && dot(fn.xz,q)<0.0){
			c=vec3(.034,.030,.032);
			rough=.78;spec=.08;EMISSION=vec3(0.);
		}
	
		// 袋口空腔内露出的木面压成暗皮革，避免透过袋网看到棕色木格
		bool mid_p=abs(q.x)<.5;
		vec2 pc_p=mid_p?vec2(sign(q.x)*.00146,sign(q.y)*.889):vec2(sign(q.x)*1.7845,sign(q.y)*.889);
		if(length(q-pc_p)<.122 && pos.y<.034){
			c=vec3(.014,.014,.016);
			rough=.86;spec=.05;EMISSION=vec3(0.);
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
		// 袋口包角：由浅卡其皮革改为黑色缎面模压袋口（贴合参考游戏的黑塑袋腔观感）。
		// 保留极轻的皮纹/模压细颗粒，主体用低明度冷黑 + 掠射缎面高光表达圆润倒角。
		vec3 w=pow(abs(face),vec3(5.));
		w/=max(.001,dot(w,vec3(1.)));
		vec3 p=pos*4.2;
		vec3 hide=texture(hide_grain,p.zy).rgb*w.x+texture(hide_grain,p.xz).rgb*w.y+texture(hide_grain,p.xy).rgb*w.z;
		float grain=dot(hide,vec3(.33,.51,.16))-(OUTPUT_IS_SRGB?.497:.224);
		float shade=.78+.22*smoothstep(-.012,rail_top,pos.y);
		vec3 base=vec3(.048,.051,.058)*shade*(1.+.14*grain);
		vec3 n=normalize(NORMAL);
		vec3 v=normalize(VIEW);
		float fres=pow(1.-clamp(dot(n,v),0.,1.),3.6);
		float top=smoothstep(.25,.75,n.y);
		base+=vec3(.020,.022,.026)*top*(.45+.55*shade);
		base+=vec3(.032,.035,.041)*fres*.50;
		// 保留原缝线走向，但压成同色压边线，不再出现亮色装饰线
		bool mid=abs(q.x)<.2;
		vec2 ext=mid?vec2(0.,sign(q.y)):sign(q)*.70710678;
		vec2 center=mid?vec2(sign(q.x)*.00146,sign(q.y)*.889):sign(q)*vec2(1.7845,.889);
		vec2 rv=q-center;
		// 朝袋腔内侧的面 + 越往下的袋壁越暗，补出真实袋腔的内侧阴影
		float facing_hole=dot(normalize(face.xz+vec2(1e-5)),normalize(rv+vec2(1e-5)));
		float inner=1.-smoothstep(-.25,.30,facing_hole);
		float depth=smoothstep(.010,-.085,pos.y);
		base*=1.-.58*max(inner*.85,depth);
		// 袋唇上缘一圈细亮边，提示厚度与倒角
		float rimtop=(1.-smoothstep(0.0,.006,abs(pos.y-rail_top)))*top;
		base+=vec3(.030,.032,.038)*rimtop;
		// 包角外沿落一圈柔和倒角高光，弱化平直切边与折面感
		float outer_d=mid?(1.021-abs(q.y)):min(1.911-abs(q.x),1.021-abs(q.y));
		float outer_bev=(1.-smoothstep(0.0,.018,max(0.,outer_d)))*top;
		base+=vec3(.016,.018,.021)*outer_bev;
		float arch=atan(q.y-center.y,q.x-center.x);
		float sew=smoothstep(-.2,.8,abs(pos.y-.014));
		float skirt=smoothstep(.32,.72,dot(face.xz,ext))*(1.-smoothstep(.25,.64,abs(face.y)));
		float seam=smoothstep(.0002,.0011,abs(pos.y-.014))*(1.-smoothstep(.0002,.0011,abs(pos.y-.014)));
		base*=1.-skirt*sew*0.18;
		c=base;
		float middle_fill=mid?skirt*.02:.0;
		EMISSION=c*.08+vec3(.007,.008,.010)*(fres*.5+top*.35)+base*middle_fill+vec3(.010,.011,.013)*rimtop;
		rough=clamp(.54+grain*.14,.42,.72);
		spec=.20;
		METALLIC=.0;
	}else if(kind==12){
		// 袋口包边圈（RolledLip）：做成黑色圆润包唇，有厚度高光、内侧阴影与包边过渡
		vec3 n=normalize(NORMAL);
		vec3 v=normalize(VIEW);
		bool mid=abs(q.x)<.2;
		vec2 center=mid?vec2(sign(q.x)*.00146,sign(q.y)*.889):vec2(sign(q.x)*1.7845,sign(q.y)*.889);
		vec2 rv=q-center;
		float facing_hole=dot(normalize(n.xz+vec2(1e-5)),normalize(rv+vec2(1e-5)));
		float inner=1.-smoothstep(-.35,.15,facing_hole);
		float top=smoothstep(.35,.90,n.y);
		float grain=detail(vec2(q.x*1900.,q.y*1900.));
		float fres=pow(1.-clamp(dot(n,v),0.,1.),3.0);
		vec3 base=vec3(.028,.030,.035)*(1.+.10*grain);
		// 圆唇顶部受光带 + 缎面掠射：模压袋唇的圆润倒角高光
		base+=vec3(.042,.044,.050)*top*.85;
		base+=vec3(.036,.039,.046)*fres*.55;
		// 朝向袋洞的一侧压暗，形成袋唇内侧阴影
		base*=1.-inner*.62;
		// 底部贴台呢处一圈接触阴影
		base*=mix(.55,1.,smoothstep(-.002,.008,pos.y));
		c=base;
		EMISSION=c*.06+vec3(.010,.011,.013)*(top*.45+fres*.35)*(1.-inner*.5);
		rough=clamp(.34+grain*.10,.26,.48);
		spec=.42;
		METALLIC=.0;
	}else if(kind==9){
		// 袋网：深炭灰细网，只在袋腔暗部隐约可见
		c=vec3(.135,.142,.156)*(.66+.34*smoothstep(.005,.15,-pos.y));
		EMISSION=c*.05;
		rough=.64;
		spec=.20;
		METALLIC=.0;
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
