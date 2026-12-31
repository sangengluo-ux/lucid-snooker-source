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
		// 台呢开袋口：在袋口漏斗足迹内裁掉布面，避免布平面穿过袋腔（数值与 table_pockets.gd 的
	// EXT/口宽同步：角袋口线 |x|+|z|=2.610、中袋口线 |z|=0.893，向库体侧 56mm 内为袋腔）。
	// lip=口沿 3mm 深色皮带，压住布边，读成包边。
	float lip=0.;
	if(kind==1 || kind==9){
		vec2 ba=abs(q);
		float s1=ba.x+ba.y;
		float lat=abs((ba.x-ba.y-0.8955)/1.41421);
		bool inC=(s1>2.6260 && s1<2.6932 && lat<0.0470);
		bool inM=(ba.x<0.0470 && ba.y>0.8970 && ba.y<0.9470);
		if(inC || inM){discard;}
		float outC=max(max(2.6260-s1,s1-2.6932),lat-0.0470);
		float outM=max(max(ba.x-0.0470,0.8970-ba.y),ba.y-0.9470);
		lip=1.-smoothstep(0.0015,0.0075,min(outC,outM));
		lip*=lip;
	}
if(kind==1 || kind==5){
		// 纯毛台呢（Strachan 10 号风格）：对照参考实拍——均匀细密的短绒颗粒 + 顺毛方向短纤维，去掉大块斑驳。
		float fuzz=detail(uv*vec2(1650.,1650.))*.092+detail(uv*vec2(2450.,2450.))*.072+detail(uv*vec2(3300.,3300.))*.042;
		float fibre=detail(vec2(uv.x*560.,uv.y*1500.))*.048+detail(vec2(uv.x*250.,uv.y*820.))*.030;
		float nap=fuzz+fibre;
		vec3 weights=vec3(0.,1.,0.);
		if(kind==5){
			weights=pow(abs(face),vec3(3.0));
			weights/=max(dot(weights,vec3(1.)),.001);
			float side_nap=detail(pos.zy*880.)*.080+detail(pos.xy*880.)*.080+detail(pos.zy*1850.)*.062+detail(pos.xy*1850.)*.062+detail(pos.zy*2900.)*.040+detail(pos.xy*2900.)*.040+detail(pos.zy*4200.)*.026+detail(pos.xy*4200.)*.026;
			float top_nap=fuzz+fibre;
			nap=weights.y*top_nap+(1.-weights.y)*side_nap;
			nap+=detail(vec2(pos.x*110.+pos.z*34.,pos.y*1700.))*.028;
			vec2 rail_nap=abs(q.x)>abs(q.y)?vec2(pos.z*86.,pos.y*3200.):vec2(pos.x*86.,pos.y*3200.);
			nap+=detail(rail_nap)*.022+detail(rail_nap*vec2(1.9,1.0))*.013;
			nap+=(detail(vec2(pos.x*23.,pos.z*23.))-0.5)*.085;
		}else{
			nap+=detail(vec2(uv.x*105.,uv.y*1450.))*.022;
			nap+=detail(vec2(uv.x*46.,uv.y*520.))*.010;
			nap+=detail(vec2(uv.x*95.,uv.y*4200.))*.026+
				detail(vec2(uv.x*38.,uv.y*2600.))*.020;
		}
		// 亮祖母绿台呢底色（对照参考实拍取样：中景约 RGB 38,118,51）
		// Stage58：库头端面（离袋口 85mm 内的侧立面）不该被长纤维掠射项刷成发白面板，
		// 真实参考帧里端面只是比库顶暗一级的同一块台呢。
		vec2 pq2=abs(q);
		float d_throat=min(length(vec2(pq2.x-1.72581,pq2.y-0.889)),length(vec2(pq2.x,pq2.y-0.889)));
		float throat_l=(1.-smoothstep(0.0,0.085,d_throat))*(1.-weights.y);
		c=vec3(.2130,.2945,.2320)*(1.+nap*(kind==5?2.10:1.55)*(1.-.62*throat_l));
		// 绒面方向光泽：沿台长纤维方向的视角掠射泛光，近景不再是均匀麻布感。
		if(kind==1){
			vec3 fn=normalize(NORMAL);
			vec2 gA=vec2(detail(uv*3200.),detail(uv*3200.+vec2(13.7,5.3)));
			vec2 gB=vec2(detail(uv*1600.),detail(uv*1600.+vec2(31.1,17.9)));
			NORMAL=normalize(fn+vec3(gA.x*.075+gB.x*.048,0.,gA.y*.075+gB.y*.048));
		}else if(kind==5){
			vec3 fn=normalize(NORMAL);
			vec2 gC=vec2(detail(pos.zy*2600.),detail(pos.zy*2600.+vec2(9.3,4.7)));
			vec2 gD=vec2(detail(pos.xy*2600.),detail(pos.xy*2600.+vec2(6.1,8.9)));
			vec3 pert=vec3(gC.x+gD.x,0.,gC.y+gD.y)*.042;
			pert-=fn*dot(pert,fn);
			NORMAL=normalize(fn+pert);
		}
		vec3 nrm=normalize(NORMAL);
		vec3 vdir3=normalize(VIEW);
		float vel=pow(1.-clamp(abs(dot(nrm,vdir3)),0.,1.),2.25);
		vec2 vflat=normalize(vdir3.xz+vec2(.0001));
		float napf=dot(vflat,normalize(vec2(1.0,.16)));
		float sheen=vel*(.58+.42*napf);
		c*=1.+sheen*(kind==1?.24:.27);
		vec2 felt_uv=q*2.9;
		if(kind==1){
			float light_pool=exp(-dot(q*vec2(.50,.86),q*vec2(.50,.86))*0.70);
			c*=.660+.620*light_pool;
			c*=.995+.010*smoothstep(-.004,.048,edge);
			c*=1.+.016*detail(q*vec2(8.,130.));
			// 远景绒毛：detail() 在远距会被导数淡出，改用屏幕空间稳定颗粒，保证广角也能读出呢面
			c*=1.+.075*(hash21(floor(FRAGCOORD.xy*0.5))-.5);
			// 经纬编织：世界坐标驱动的经/纬线，近景读出织纹、远景由导数自动退化成平均色
			vec2 wp=q*vec2(620.,620.);
			vec2 wf=abs(fract(wp)-0.5);
			float wl=exp(-wf.x*15.)*.55+exp(-wf.y*15.)*.45;
			vec2 wp2=q*vec2(1150.,1150.);
			vec2 wf2=abs(fract(wp2)-0.5);
			float wl2=exp(-wf2.x*17.)*.5+exp(-wf2.y*17.)*.5;
			float wlod2=1.-smoothstep(.30,1.05,max(length(dFdx(wp2)),length(dFdy(wp2))));
			float wlod=1.-smoothstep(.30,1.05,max(length(dFdx(wp)),length(dFdy(wp))));
			wl*=.62+.76*detail(uv*42.);
				c*=1.+((wl-.52)*.052+.006)*wlod;
				c*=1.+(wl2-.50)*.020*wlod2;
			// 袋口边缘收一道柔和阴影：藏住台呢切口的多边形折边，读起来像包边压进袋口
			c*=mix(.84,1.,smoothstep(.006,.054,d));
			// Stage64：库脚压在台呢上的接触阴影。真实台呢在库脚外 15mm 内明显压暗一级，
			// 越贴近越深，往外平滑消失；没有它就等于一块悬空的绿布，库脚读成硬切边。
			float d_foot=min(1.7845-abs(q.x),0.889-abs(q.y));
			float foot_ao=1.-smoothstep(0.0015,0.019,d_foot);
			foot_ao*=foot_ao;
			c*=1.-.26*foot_ao;
			vec3 felt_tex=texture(felt_color,felt_uv).rgb;
			float felt_luma=dot(felt_tex,vec3(.299,.587,.114));
			c*=mix(vec3(1.),felt_tex/max(felt_luma,.001),.16);
			c*=1.+(felt_luma-.126)*2.6;
			float felt_ao_value=texture(felt_ao,felt_uv).r;
			c*=mix(1.,felt_ao_value,.06);
			EMISSION=c*(.078+.048*light_pool)*vec3(.97,1.,.97);
			if(lip>0.){c*=mix(1.,.045,lip);EMISSION*=mix(1.,.045,lip);}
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
			// Stage67: 库边布与台呢是同一块布，实拍两处亮度基本一致（真值 108-165 vs 108-165）；
			// 原来库边没有光池项，整条比台呢暗一档、还掉饱和，远看像水泥条。
			float pool5=exp(-dot(q*vec2(.55,.95),q*vec2(.55,.95))*0.95);
			c*=.94+.40*pool5;
			// 库边：贴台面处留接触暗带
			float contact_band=smoothstep(0.0, rail_top*0.11, pos.y);
			c*=mix(0.62, 1.0, contact_band);
			// 库鼻圆角高光：立面靠顶一圈 + 顶面靠库鼻一条柔和亮带，模拟包布圆边受光
			float top_face=smoothstep(.55,.90,face.y);
			float wall_face=1.-smoothstep(.35,.75,abs(face.y));
			bool end_rail=abs(q.x)>1.80;
			float across=end_rail?abs(q.x):abs(q.y);
			float half_len=end_rail?1.7845:.889;
			float from_nose=across-half_len;
			float bevel=1.-smoothstep(0.0,.018,abs(from_nose));
			c*=1.+wall_face*bevel*.034*smoothstep(.40,.98,pos.y/rail_top);
			c*=1.+top_face*bevel*.046;
			// 包布翻过库鼻的那条折缝：真实库鼻顶端是一条细暗线，不是一道亮边
			float wrap_seam=(1.-smoothstep(0.0006,0.0032,abs(from_nose+0.0016)))*smoothstep(.55,.92,face.y);
			c*=1.-.16*wrap_seam;
			// 库鼻到台面的收影：台呢侧脚部阴影已在 kind1 里给，这里给库鼻立面底缘一级更深的过渡
			c*=1.-.10*(1.-smoothstep(0.0,0.0055,pos.y))*smoothstep(.30,.86,abs(face.y));
			// Stage58：库头已是真实 45 度平端面 + 4mm 包布圆边（网格重建），
			// Stage56 那套压暗整块轴向面再伪亮带的做法不再需要，而且它把库鼻立面一起压暗了两成。
			// 端面只按咽喉位置做一级压暗：下半截更暗（被库顶遮挡），上半截靠圆边仍受光。
			c*=1.-.22*throat_l;
			c*=1.-.12*throat_l*(1.-smoothstep(.28,.86,pos.y/rail_top));
			// 库鼻顶端（袋口唇里的那段包布）在真实球台上被袋唇和库顶遮住，不读成亮绿三角
			c*=1.-.44*smoothstep(.50,.96,throat_l);
			// 库边与木框衔接处压一条柔和过渡暗带，弱化生硬台阶
			float from_back=.0545-from_nose;
			float seam=top_face*(1.-smoothstep(0.0,.014,from_back));
			c*=1.-seam*.30;
			// 库背上缘给一点柔和倒角亮线，衔接木框更自然
			float lip=(1.-smoothstep(.006,.016,abs(from_back-.006)))*(1.-top_face*.6);
			c*=1.+lip*.04;
			c*=.94+.06*smoothstep(0.0, rail_top, pos.y);
			vec2 cuv=weights.y>.5?felt_uv:(abs(face.x)>abs(face.z)?vec2(pos.z,pos.y)*2.9:vec2(pos.x,pos.y)*2.9);
			float cl=dot(texture(felt_color,cuv).rgb,vec3(.299,.587,.114));
			c*=1.+(cl-.126)*2.2;
			// Stage58：端面/袋口侧不做随高度提亮（真实参考里端面不会比库顶亮），
			// 咽喉深度处只保留底色，避免近景读成一块发白的面板。
			EMISSION=c*(0.098+0.058*smoothstep(0.0, rail_top, pos.y)*(1.-0.60*throat_l))*vec3(.97,1.,.97);
			// Stage67：库边布顶面补一层按布料本色给的直射光（顶灯打在库顶那部分），
			// 否则它只吃偏蓝环境光，同一块布在库边读成灰绿水泥。
			EMISSION+=vec3(.013,.055,.013)*(0.60+0.40*pool5)
				*smoothstep(.06,.62,pos.y/rail_top)*(1.-0.55*smoothstep(.40,.95,throat_l));
		}
		float grazing=pow(1.-clamp(abs(dot(VIEW,NORMAL)),0.,1.),3.);
		c+=vec3(.006,.014,.010)*grazing;
		rough=.94;spec=.06;
		if(kind==1){
			float felt_rough_tex=texture(felt_roughness,felt_uv).r;
			rough=mix(.84,.97,felt_rough_tex);
			NORMAL_MAP=texture(felt_normal,felt_uv).rgb;
			NORMAL_MAP_DEPTH=.72;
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
		rough=.42+.10*grain;spec=.13;
		// 袋口内侧的木框内立面：真实球台这里被袋口皮革衬里覆盖、且无光，读作近黑。
		// 只压 y<0.0355（不进库顶面）且限定在袋腔两侧 6cm 以内的内立面。
		vec2 ba=abs(pos.xz);
		float inck=step(1.778,ba.x)*step(.882,ba.y)*(1.-step(1.872,ba.x))*(1.-step(.978,ba.y));
		float inm=step(.884,ba.y)*(1.-step(.958,ba.y))*(1.-step(.062,ba.x));
		float pkm=clamp(inck+inm,0.,1.)*(1.-step(.0355,pos.y));
		c*=mix(1.,.14,pkm);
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
		// Stage61：袋口内衬整块重建后的着色。几何现在是「皮革面（口部平台/唇边/袋背立板）→ 袋喉 → 网袋」三段，
		// 所以按 pos.y 分段上色，不再用旧的「包布鼓角 + 外侧牛皮拱边」径向逻辑（那套对应的是已删除的鼓包几何）。
		vec3 n=normalize(NORMAL);
		float upy=clamp(n.y,-1.,1.);
		float lum=smoothstep(-.05,.85,upy);
		vec3 pp=pos*9.0;
		vec3 hide=texture(hide_grain,pp.zy).rgb*abs(face.x)+texture(hide_grain,pp.xz).rgb*abs(face.y)+texture(hide_grain,pp.xy).rgb*abs(face.z);
		float grain=dot(hide,vec3(.33,.51,.16))-(OUTPUT_IS_SRGB?.497:.224);
		float fine=detail(q*1700.)*.55+detail(q*3200.)*.45;
		// 1) 皮革：口部平台、唇边、袋背立板共用，朝上的面稍亮，立板越靠木框顶越亮一点
		vec3 leat=vec3(.024,.016,.011);
		// 袋腔内壁随深度迅速入暗：真实袋口在唇边以内 3cm 基本读作黑色，不读成棕色平板
		float dk=1.-smoothstep(-.005,.0002,pos.y);
		leat*=mix(1.,.10,dk);
		leat*=mix(.66,.55,lum);
		leat*=1.+.18*grain+.12*fine;
		float wallf=1.-lum;
		leat*=mix(1.,.18,wallf);
		// 唇边（口沿那一圈窄边）提一点暖度，让袋口有可读的边界而不是纯黑洞
		float lipr=1.-smoothstep(0.,.004,abs(pos.y));
		leat+=vec3(.0022,.0016,.0010)*lipr;
		vec3 c=leat;
		// Stage65：袋口衬是象牙白皮革，但实拍里只在两处露出来 —— 口沿平台那一圈薄边，
		// 和木框顶角那条滚边；袋腔与立板中下部仍是深色，否则整片白会读成立在袋口里的白板。
		vec3 liner=vec3(.262,.236,.196);
		liner*=mix(.80,1.,lum);
		liner*=1.+.12*grain;
		float upf=smoothstep(.35,.85,upy);
		float lipf=0.;
		// 只给立板顶到木框顶那 5mm 一条滚边：实拍象牙白皮革就是压在木框顶角上的那圈滚边，
// 口沿平台本身在袋口里是暗的，不能整圈染白（会读成立在袋口里的白板）
float capf=smoothstep(.0335,.0392,pos.y);
		liner*=mix(.48,1.,max(lipf,smoothstep(.028,.039,pos.y)));
		liner+=vec3(.008,.007,.005)*lipr;
		c=mix(c,liner,clamp(max(lipf,capf),0.,1.));
		// 2) 袋喉：材质仍是皮革，随深度压暗；上段留一点被顶灯余光照到的过渡，避免一开口纯黑
		float d=clamp((-.0014-pos.y)/.100,0.,1.);
		vec3 throat=mix(leat*vec3(.55,.53,.50),vec3(.010,.009,.008),pow(d,.85));
		c=mix(c,throat,smoothstep(-.0003,-.0026,pos.y));
		// 3) 网袋：细密菱形网眼（不做开孔，避免透出背景）
		// 45 度旋转后取等距网线：得到真实菱形网眼，而不是原来的正弦摩尔纹（近景读成梳齿）
		vec2 nu=vec2(q.x+q.y,q.x-q.y)*300.;
		vec2 fr=abs(fract(nu)-.5);
		float strand=max(1.-smoothstep(.040,.075,fr.x),1.-smoothstep(.040,.075,fr.y));
		float net=.16+.84*strand;
		net*=.86+.14*sin(pos.y*190.);
		vec3 netc=vec3(.024,.023,.021)*net;
		c=mix(c,netc,smoothstep(-.082,-.112,pos.y));
		c*=mix(1.,.52,smoothstep(-.150,-.196,pos.y));
		EMISSION=c*(.52+.28*lum)+vec3(.0018,.0018,.0020);
		rough=.72+.16*smoothstep(-.02,-.12,pos.y); spec=.05; METALLIC=.0;
	}else if(kind==12){
		// 袋口橡胶包边圈（RolledLip）：实拍世锦赛球台袋口的哑光黑橡胶内衬圈，与台呢齐平、内沿沉入洞口
		vec3 n=normalize(NORMAL);
		bool mid=abs(q.x)<.2;
		vec2 center=mid?vec2(sign(q.x)*.00146,sign(q.y)*.889):sign(q.x)*vec2(1.7845,.889);
		vec2 rv=q-center;
		float rlen=length(rv);
		float top=smoothstep(.45,.90,n.y);
		float grain=detail(q*2600.);
		vec3 base=vec3(.0165,.0165,.0185)*(1.+.08*grain);
		base*=mix(.45,1.,smoothstep(.082,.094,rlen));
		base+=vec3(.009,.009,.010)*top*smoothstep(.090,.096,rlen);
		c=base;
		EMISSION=c*1.0;
		rough=.86; spec=.08; METALLIC=.0;
	}else if(kind==9){
		// 袋网：深炭灰细网，只在袋腔暗部隐约可见
		c=vec3(.030,.032,.036)*(.62+.38*smoothstep(.005,.15,-pos.y));
		EMISSION=c*.02;
		rough=.92;
		spec=.04;
		METALLIC=.0;
	}else if(kind==3){
		// Approximate the broad arena softboxes on polished brass, also below the apron.
		vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,normalize(NORMAL));
		float broad=pow(max(0.,1.-abs(ray.y-.39)),6.);
		float strip=pow(max(0.,1.-abs(ray.y-.63)),36.);
		float rim=pow(1.-abs(dot(normalize(NORMAL),VIEW)),3.);
		// Stage66: legs are turned polished mahogany per the reference frame, the old gilded brass read as dirty metal
		vec3 gold=vec3(.40,.128,.080);
		c=gold;
		rough=.46;
		spec=.34;
		METALLIC=.42;
		float window=pow(abs(dot(ray.xz,vec2(.8944,.4472))),6.);
		float edge_light=pow(abs(dot(ray.xz,vec2(-.600,.800))),26.);
		float backing=.034;
		float pool=kind==3?smoothstep(-.821,-.793,pos.y)*(1.-.53*smoothstep(-.34,-.15,pos.y)):1.;
		float sheen=.083*smoothstep(-.05,.012,pos.y);
		EMISSION=pool*(gold*(backing+.10*broad+.06*rim+.075*window+sheen)+vec3(.60,.36,.22)*(.16*strip+.10*edge_light)+vec3(.07,.088,.12)*exp(-abs(ray.y+.23)*9.));
	}else if(kind==7){
		c=vec3(.84,.855,.764);
	}else if(kind==10 || kind==11){
		// Stage54：Bracket/Hardware 原来用亮蓝金属 + 0.43~0.73 自发光，
		// 桌下被顶灯一打就变成几根发光的白线，一眼假。改成深铁色、低自发光。
		c=kind==10?vec3(.135,.128,.122):vec3(.055,.053,.051);
		rough=kind==10?.45:.62;METALLIC=kind==10?.35:.22;spec=kind==10?.30:.16;
		EMISSION=c*(.12);
	}else{
		c=vec3(.62,.61,.57)*(.42+.58*smoothstep(.005,.14,-pos.y));
		EMISSION=c*.46;
		rough=.59;
	}
	// 袋口阴影：真实球台在袋唇以内、高度 3cm 以下是全暗的（被袋唇与库顶遮住），
	// 所有材质统一乘这个因子，避免库鼻顶端那段包布读成两片荧光绿三角。
	float psh=1.;
	{
		vec2 pb=abs(q);
		float zc=smoothstep(2.5072,2.5872,pb.x+pb.y);
		float zm=smoothstep(.812,.872,pb.y)*(1.-smoothstep(.0554,.0680,pb.x));
		float zone=clamp(zc+zm,0.,1.)*(1.-smoothstep(.022,.036,pos.y));
		psh=kind==4?1.:1.-.62*zone;
	}
	c*=psh;
	EMISSION*=psh;
	ALBEDO=OUTPUT_IS_SRGB?c:pow(c,vec3(2.2));
	ROUGHNESS=rough;SPECULAR=spec;
}
