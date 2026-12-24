shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// 台呢（kind=0）与包边（kind=1）共用：同一套织纹与绒面噪声，
// 品牌字样直接绣进台呢，不额外叠一层贴图，所以没有“贴上去”的图层感。
uniform sampler2D logo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int kind = 0;
uniform vec2 logo_size = vec2(0.66, 0.211);
uniform float logo_edge = 0.045;
uniform vec2 half = vec2(1.7845, 0.889);
uniform vec3 tint = vec3(1.0);

varying vec3 pos;
varying vec3 nrm;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash21(vec2 p) {
	vec3 p3 = fract(p.xyx * vec3(.1031, .1030, .0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise2(vec2 p) {
	vec2 b = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(b), hash21(b + vec2(1, 0)), f.x), mix(hash21(b + vec2(0, 1)), hash21(b + vec2(1, 1)), f.x), f.y) - .5;
}

float detail(vec2 p) {
	return noise2(p) * (1. - smoothstep(.36, 1.25, max(length(dFdx(p)), length(dFdy(p)))));
}

void fragment() {
	vec2 q = pos.xz;
	vec2 dist = half - abs(q);
	float edge = min(dist.x, dist.y);

	// 绒面：三层粗细不同的绒毛 + 一层大尺度色差
	float nap = detail(q * vec2(880., 1340.)) * .138 + detail(q * vec2(1750., 600.)) * .085;
	nap += detail(q * vec2(112., 181.)) * .052 + noise2(q * vec2(14., 28.)) * .025;

	// 织纹：经纬交织的细小方格
	vec2 weave_uv = q * vec2(1240., 1240.);
	float weave = (sin(weave_uv.x * 6.2831) * sin(weave_uv.y * 6.2831)) * .5 + .5;
	float weave_fade = 1.0 - smoothstep(.25, .9, max(length(dFdx(weave_uv)), length(dFdy(weave_uv))));

	vec3 c;
	if (kind == 1) {
		// 包边：按朝向给不同方向织纹，避免同一个方向拉伸
		vec3 w = pow(abs(nrm), vec3(3.0));
		w /= max(dot(w, vec3(1.)), .001);
		nap = nap * w.y + .158 * (w.x * detail(pos.zy * 1150.) + w.z * detail(pos.xy * 1150.));
		c = vec3(.086, .340, .208) * (1. + nap);
		c *= .74 + .26 * smoothstep(.002, .040, pos.y);
		c *= .9 + .1 * smoothstep(-.02, -.09, pos.z);
	} else {
		c = vec3(.100, .371, .246) * (1. + nap);
		c *= .73 + .27 * smoothstep(-.004, .043, edge);
		c -= vec3(.012, .020, .014) * (1.0 - smoothstep(.10, .30, edge));
	}
	c *= 1.0 + .055 * (weave - .5) * weave_fade;
	c *= tint;

	// 袋口：台呢在袋口处收成暗腔，避免平铺的布面把袋口糊住
	if (kind == 0) {
		vec2 aq = abs(q);
		float corn = length(vec2(half.x - aq.x, half.y - aq.y)) - .118;
		float mid = length(vec2(aq.x * .82, (half.y - aq.y) * 1.15)) - .078;
		float hole = smoothstep(.014, -.026, min(corn, mid));
		c = mix(c, vec3(.010, .014, .012), hole);
	}

	// 品牌绣标：两个短边居中，同一朝向，绣线顺着台呢的绒面走
	float side = sign(q.x);
	float ax = abs(q.x);
	float zz = q.y * side;
	vec2 luv = vec2((zz + logo_size.x * .5) / logo_size.x, ((half.x - logo_edge) - ax) / logo_size.y);
	float inx = smoothstep(0.0, 0.010, luv.x) * smoothstep(1.0, 0.990, luv.x);
	float iny = smoothstep(0.0, 0.018, luv.y) * smoothstep(1.0, 0.972, luv.y);
	float region = kind == 0 ? inx * iny : 0.0;
	if (region > 0.001) {
		vec4 ink = texture(logo, clamp(luv, vec2(0.0025), vec2(0.9975)));
		float cov = smoothstep(.42, .60, ink.a) * region;
		float ring = smoothstep(.04, .45, ink.a) * region;
		// 绣线：细密顺纹，压掉布料绒面，字面平整不显图层
		float bundle = detail(vec2(luv.x * logo_size.x * 2600., luv.y * logo_size.y * 1100.));
		float threadline = .5 + .5 * sin(luv.y * logo_size.y * 3400. * 6.2831 + bundle * .7);
		vec3 thread = ink.rgb * (.93 + .07 * bundle + .05 * threadline);
		c = mix(c, thread, cov);
		c *= 1.0 - .13 * (ring - cov);
	}

	ALBEDO = OUTPUT_IS_SRGB ? c : pow(c, vec3(2.2));
	ROUGHNESS = kind == 1 ? .965 : .955;
	SPECULAR = .095;
	RIM = .12;
	RIM_TINT = .6;
}