shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

uniform vec2 motion = vec2(0.0, 1.0);
uniform float speed = 0.0;
uniform float lift = 0.0;
// 接触暗部自身的颜色：球底用深绿（压在台呢上更自然），桌腿用纯黑（压在黑地毯上不能比地毯亮）。
uniform vec3 tint = vec3(0.010, 0.022, 0.014);

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	vec2 m = length(motion) > 0.001 ? normalize(motion) : vec2(1.0, 0.0);
	vec2 across_m = vec2(-m.y, m.x);
	// 球快速滚动时底部阴影沿运动方向轻微拉长、横向收窄，并稍微变淡变柔；
	// 球静止时保持紧贴球底的深色接触暗部 + 短而柔和的半影。
	float stretch = mix(1.0, 1.30, speed);
	float narrow = mix(1.0, 0.88, speed);
	vec2 q = vec2(dot(p, m) / stretch, dot(p, across_m) / narrow);
	float core = 1.0 - smoothstep(0.34 + 0.05 * lift, 0.80 + 0.10 * lift, length(q));
	vec2 sp = p - vec2(0.055, 0.035);
	vec2 sq = vec2(dot(sp, m) / (stretch * 1.08), dot(sp, across_m) / narrow);
	float penumbra = 1.0 - smoothstep(0.30, 0.86, length(sq));
	float alpha = core * 0.84 + penumbra * 0.12;
	alpha *= mix(1.0, 0.88, speed) * (1.0 - 0.22 * lift);
	ALBEDO = tint;
	ALPHA = clamp(alpha, 0.0, 0.86);
}