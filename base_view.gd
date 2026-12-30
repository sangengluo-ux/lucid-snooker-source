extends Node3D

const Table: = preload("res://table_physics.gd")
const R: = Table.BALL_RADIUS
const TablePro: = preload("res://table_pro.gd")
const SHAFT_CLEARANCE: = TablePro.RAIL_TOP + 0.0085
const CONTACT_SHADOW: = preload("res://contact_shadow.gdshader")
const AIM_GUIDE: = preload("res://aim_guide.gdshader")
const CUE_GUIDE: = preload("res://cue_path.gdshader")
const AIM_LANE: = preload("res://aim_lane.gdshader")
const CUE_TINT: = Color("#cef8f7")
const CUE_ASH: = preload("res://cue_ash.gdshader")
const CUE_WRAP: = preload("res://cue_wrap.gdshader")
const CUE_SOLID: = preload("res://cue_solid.gdshader")
const BALL_RESIN: = preload("res://ball_resin.gdshader")
const Preview: = preload("res://shot_preview.gd")
const AimGeometry: = preload("res://aim_geometry.gd")
const Arena: = preload("res://arena.gd")
const BALL_COLOURS: = ["#f2eee0", "#b01a23", "#d19a16", "#0d6b37", "#7d3e1f", "#1c4f96", "#c25a72", "#17191d"]
# 拱门高架杆（蜘蛛架）总开关。
# 按用户要求暂时关闭，等以后确定合适方案再打开；关闭时不创建蜘蛛架、不触发后斯诺高架姿态。
# X 型延长架杆（低架杆）不受此开关影响，仍正常使用，并统一采用默认垂直击球机位。
const HIGH_REST_ENABLED: = false

var aim_line: MeshInstance3D
var object_line: MeshInstance3D
var fan_edges: Array[MeshInstance3D] = []
var cue_line: MeshInstance3D
var marker: MeshInstance3D
var head_marker: MeshInstance3D
var ghost: MeshInstance3D
var target_ring: MeshInstance3D
var guides: Node3D
var aim_guides: Node3D
var aim_assist_enabled: = true
var cue_stick: Node3D
# 当前击球机位参数，由 practice.gd 每帧同步，用来判断球杆在画面里是否会压到白球后方的障碍球。
var stance_back: = 0.90
# 白球后方（镜头与白球之间）存在障碍球时为 true；practice.gd 据此保持居中后视并抬高视点。
var has_cue_blocker: = false
# 当前球杆中心线在镜头平面处的高度（台面以上），供后斯诺时抬高视点避开球杆。
var cue_eye_height: = 0.0
var ball_nodes: Array[Node3D] = []
var ball_materials: Array[ShaderMaterial] = []
var shadow_material: = ShaderMaterial.new()
var ball_reflections: ReflectionProbe
var stop_material: = StandardMaterial3D.new()
var placement_marker: MeshInstance3D
var placement_material: StandardMaterial3D

func _ready() -> void :
	# 先摆好场馆和球桌，再建立反射探针，让球面真正反射出看台、围挡和球台，
	# 而不是在空场景里拍一张全黑的探针图。
	add_child(Arena.new())
	var visual: = TablePro.load_table()
	if visual:
		add_child(visual)
	else:
		push_error("TableUltra could not be loaded")
	_light_room()
	for color in BALL_COLOURS:
		var resin: = ShaderMaterial.new()
		resin.shader = BALL_RESIN
		resin.set_shader_parameter("base_color", Color(color))
		resin.set_shader_parameter("resin_roughness", 0.20)
		resin.set_shader_parameter("coat_amount", 0.30)
		resin.set_shader_parameter("coat_roughness", 0.17)
		resin.set_shader_parameter("softbox_gain", 6.0)
		resin.set_shader_parameter("albedo_gain", 0.98)
		resin.set_shader_parameter("fill_glow", 0.002)
		ball_materials.append(resin)
	shadow_material.shader = CONTACT_SHADOW
	guides = Node3D.new()
	add_child(guides)
	aim_guides = Node3D.new()
	guides.add_child(aim_guides)
	aim_line = _guide(CUE_TINT, false, AIM_LANE, aim_guides)
	object_line = _guide(Color.WHITE, false, AIM_GUIDE, aim_guides)
	for i in range(2):
		var edge: = _guide(Color.WHITE, false, AIM_GUIDE, aim_guides)
		edge.hide()
		fan_edges.append(edge)
	cue_line = _guide(Color.WHITE, true, CUE_GUIDE)
	stop_material = _mat(CUE_TINT, 1.0, 0.16)
	marker = _disc(guides, Vector3.ZERO, 0.008, 0.002, stop_material)

	var head_material: = _mat(CUE_TINT, 1.0, 0.16)
	head_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	head_material.albedo_color.a = 0.92
	head_marker = _disc(guides, Vector3.ZERO, 0.007, 0.0024, head_material)
	head_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head_marker.hide()
	var ring: = TorusMesh.new()
	ring.inner_radius = R - 0.0016
	ring.outer_radius = R
	ring.rings = 64
	ring.ring_segments = 8
	var ghost_material: = StandardMaterial3D.new()
	ghost_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_material.albedo_color = Color(0.93, 0.96, 0.90, 0.50)
	ghost = _mesh(aim_guides, Vector3.ZERO, ring, ghost_material)
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 外缘半径 R、圆心相距 2R：两个指示圈外缘在任意视角都只相切于一点。
	var halo: = TorusMesh.new()
	halo.inner_radius = R - 0.0016
	halo.outer_radius = R
	halo.rings = 64
	halo.ring_segments = 8
	var halo_material: = StandardMaterial3D.new()
	halo_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_material.albedo_color = Color(0.93, 0.96, 0.90, 0.36)
	target_ring = _mesh(aim_guides, Vector3.ZERO, halo, halo_material)
	target_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	target_ring.hide()
	var place_shape: = SphereMesh.new()
	place_shape.radius = R
	place_shape.height = R * 2.0
	placement_material = _mat(Color("#d1edec"), 0.28, 0.1)
	placement_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	placement_marker = _mesh(self, Vector3.ZERO, place_shape, placement_material)
	placement_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	placement_marker.hide()
	cue_stick = Node3D.new()
	add_child(cue_stick)
	var ash: = ShaderMaterial.new()
	ash.shader = CUE_ASH
	ash.set_shader_parameter("wood_light", Color(0.88, 0.79, 0.64))
	ash.set_shader_parameter("wood_dark", Color(0.61, 0.48, 0.33))
	ash.set_shader_parameter("streak_tint", Color(0.30, 0.20, 0.11))
	ash.set_shader_parameter("streak_strength", 0.74)
	ash.set_shader_parameter("fiber_frequency", 18.0)
	ash.set_shader_parameter("roughness_low", 0.26)
	ash.set_shader_parameter("roughness_high", 0.43)
	ash.set_shader_parameter("sheen", 0.48)
	ash.set_shader_parameter("splice_strength", 1.0)
	ash.set_shader_parameter("splice_start", 0.19)
	ash.set_shader_parameter("splice_end", 0.4745)
	ash.set_shader_parameter("veneer_color", Color(0.90, 0.81, 0.64))
	ash.set_shader_parameter("grain_wobble", 1.0)
	ash.set_shader_parameter("pore_strength", 0.30)
	var ebony: = ShaderMaterial.new()
	ebony.shader = CUE_ASH
	ebony.set_shader_parameter("wood_light", Color(0.095, 0.070, 0.055))
	ebony.set_shader_parameter("wood_dark", Color(0.025, 0.018, 0.016))
	ebony.set_shader_parameter("streak_tint", Color(0.014, 0.010, 0.008))
	ebony.set_shader_parameter("streak_strength", 0.72)
	ebony.set_shader_parameter("fiber_frequency", 24.0)
	ebony.set_shader_parameter("roughness_low", 0.15)
	ebony.set_shader_parameter("roughness_high", 0.30)
	ebony.set_shader_parameter("sheen", 0.58)
	ebony.set_shader_parameter("pore_strength", 0.5)
	var brass: = _cue_mat(Color("#e6c47e"), 0.22, 0.90, 0.56)
	var brass_dark: = _cue_mat(Color("#b18645"), 0.32, 0.85, 0.52)
	var fiber: = _cue_mat(Color("#17191b"), 0.32)
	var wrap: = ShaderMaterial.new()
	wrap.shader = CUE_WRAP
	wrap.set_shader_parameter("leather_color", Color(0.085, 0.078, 0.072))
	wrap.set_shader_parameter("leather_high", Color(0.20, 0.175, 0.15))
	wrap.set_shader_parameter("stitch_color", Color(0.52, 0.44, 0.32))
	wrap.set_shader_parameter("length_m", 0.30)
	var backing: = _cue_mat(Color("#182126"), 0.56)
	var bumper: = _cue_mat(Color("#131313"), 0.52)
	tip_material = _cue_mat(Color("#5f84a0"), 0.82)

	# 蓝巧粉皮头：先一层深色衬片，再是略收弧的皮头，最后套黄铜先角。
	_cue_section(-0.0858, 0.0048, 0.00455, 0.00455, tip_material)
	var nose: = SphereMesh.new()
	nose.radius = 0.00455
	nose.height = 0.0091
	nose.radial_segments = 28
	nose.rings = 14
	var nose_node: = _mesh(cue_stick, Vector3(0, 0, -0.08830), nose, tip_material)
	nose_node.rotation.x = PI / 2.0
	nose_node.scale = Vector3(1.0, 0.40, 1.0)
	_cue_section(-0.08340, 0.0014, 0.00462, 0.00462, backing)

	_cue_section(-0.0780, 0.0112, 0.00480, 0.00478, brass)
	_cue_section(-0.07265, 0.0007, 0.00479, 0.00479, fiber)

	# 白蜡杆身含四角黑檀插花，插花尖端向前延伸约 28cm。
	_cue_section(0.4018, 0.949, 0.01085, 0.00479, ash)

	_cue_section(0.8780, 0.0034, 0.0110, 0.0110, brass)
	_cue_section(0.8812, 0.0030, 0.01105, 0.01105, fiber)

	_cue_section(1.1255, 0.4856, 0.01485, 0.01105, ebony)

	_cue_section(1.115, 0.300, 0.01435, 0.01220, wrap)
	_cue_section(0.9585, 0.0040, 0.01195, 0.01195, brass)
	_cue_section(0.9628, 0.0044, 0.01210, 0.01210, fiber)
	_cue_section(1.2680, 0.0040, 0.01446, 0.01446, brass)
	_cue_section(1.2730, 0.0045, 0.01448, 0.01448, fiber)

	_cue_section(1.3715, 0.0075, 0.01505, 0.01498, brass_dark)
	_cue_section(1.3788, 0.0060, 0.01440, 0.01310, bumper)
	var butt_cap: = SphereMesh.new()
	butt_cap.radius = 0.01435
	butt_cap.height = 0.0287
	butt_cap.radial_segments = 28
	butt_cap.rings = 14
	var butt_node: = _mesh(cue_stick, Vector3(0, 0, 1.3818), butt_cap, bumper)
	butt_node.rotation.x = PI / 2.0
	butt_node.scale = Vector3(1.0, 0.32, 1.0)

	# X 型低架杆始终准备；拱门高架杆按开关决定是否创建和预热，避免第一次出现时卡顿。
	_make_cross_rest()
	cross_rest.hide()
	if HIGH_REST_ENABLED:
		_make_spider_rest()
		spider.hide()
	_prewarm_rest()

func _prewarm_rest() -> void :
	# 用两帧把两种架杆的着色器管线在加载阶段编译好，防止第一次举架时卡顿和画面撕裂。
	for rest_node in [spider, cross_rest]:
		if not rest_node:
			continue
		rest_node.position = Vector3(0.0, -0.22, 0.0)
		rest_node.scale = Vector3.ONE * 0.01
		rest_node.show()
	await get_tree().process_frame
	await get_tree().process_frame
	for rest_node in [spider, cross_rest]:
		if rest_node:
			rest_node.hide()
			rest_node.scale = Vector3.ONE
			rest_node.position = Vector3.ZERO

func set_tip_chalk(level: float) -> void :
	if not tip_material:
		return
	var dry: = Color("#6d8ea2")
	var wet: = Color("#5ca8da")
	tip_material.set_shader_parameter("albedo", dry.lerp(wet, clampf(level, 0.0, 1.0)))
	tip_material.set_shader_parameter("roughness", lerpf(0.88, 0.72, clampf(level, 0.0, 1.0)))

func _light_room() -> void :
	var world: = WorldEnvironment.new()
	var env: = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#171c26")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#7c869c")
	env.ambient_light_energy = 0.45
	# 赛事转播色调：ACES 高光滚降 + 轻微对比，让灯下的台呢和球更立体，暗部保持冷调层次。
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.04
	env.adjustment_saturation = 1.02
	env.glow_enabled = true
	env.glow_intensity = 0.12
	env.glow_strength = 0.82
	env.glow_bloom = 0.025
	env.glow_hdr_threshold = 1.25
	env.glow_hdr_scale = 1.2
	env.ssr_enabled = true
	env.ssr_max_steps = 64
	env.ssr_fade_in = 0.12
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.2
	# 屏幕空间环境光遮蔽：给球、库边、袋口和台座补上电视镜头里必要的接触层次。
	env.ssao_enabled = true
	env.ssao_radius = 0.24
	env.ssao_intensity = 1.65
	env.ssao_power = 1.45
	env.ssao_detail = 0.55
	env.ssao_horizon = 0.06
	env.ssao_light_affect = 0.08
	env.ssao_ao_channel_affect = 0.35
	# 场馆内极淡的冷色薄雾，只为远景观众席/射灯增加空气感，不遮挡球台与瞄准线。
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.008
	env.volumetric_fog_albedo = Color("#93a6cf")
	env.volumetric_fog_emission = Color("#0a0f1e")
	env.volumetric_fog_anisotropy = 0.28
	env.volumetric_fog_length = 30.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_ambient_inject = 0.35
	world.environment = env
	add_child(world)
	_add_shadow_lift()
	var key: = DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-65, -32, 0)
	key.light_color = Color("#ffe2bd")
	key.light_energy = 0.22
	key.light_specular = 0.45
	key.shadow_enabled = true
	key.shadow_bias = 0.003
	key.shadow_normal_bias = 0.012
	key.light_angular_distance = 3.5
	add_child(key)
	var fill: = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-36, 135, 0)
	fill.light_color = Color("#8a6a52")
	fill.light_energy = 0.26
	add_child(fill)
	for x in [-1.25, 0.0, 1.25]:
		var lamp: = SpotLight3D.new()
		add_child(lamp)
		# 真实克鲁斯堡灯架高约 2.5-3 m：光源抬高后镜面高光的立体角变小，
		# 球面高光从"过曝平台"变回小而亮的灯箱倒影，台呢靠提高灯能量补回亮度。
		lamp.position = Vector3(x, 2.55, 0.0)
		lamp.look_at(Vector3(x * 0.7, 0.0, 0.0), Vector3.FORWARD)
		lamp.light_color = Color("#fff6e8")
		lamp.light_energy = 1.65
		lamp.light_specular = 0.030
		lamp.spot_range = 9.0
		lamp.spot_angle = 46.0
		lamp.spot_angle_attenuation = 0.3
		lamp.shadow_enabled = true
		# Broadcast soft-source tuning: soften the hard CG shadow edge without adding more lights.
		lamp.light_size = 1.40
		lamp.shadow_blur = 2.0
		lamp.shadow_bias = 0.0035
		lamp.shadow_normal_bias = 0.014
	var probe: = ReflectionProbe.new()
	probe.position = Vector3(0.0, 1.05, 0.0)
	probe.size = Vector3(4.8, 2.4, 3.0)
	probe.intensity = 0.40
	probe.max_distance = 8.0
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(probe)
	self.ball_reflections = probe
	_refresh_ball_reflections.call_deferred()

func _add_shadow_lift() -> void :
	# 转播级黑位：真实信号没有死黑，暗部按 (1-c)^2 曲线抬起，只影响暗部，中高光几乎不动。
	var layer: = CanvasLayer.new()
	layer.layer = -1
	add_child(layer)
	var rect: = ColorRect.new()
	rect.anchor_right = 1.0
	rect.anchor_bottom = 1.0
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh: = Shader.new()
	sh.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float lift = 0.006;
uniform float lo = 0.05;
uniform float hi = 0.30;
uniform float gamma_lift = 0.88;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = max(c.r, max(c.g, c.b));
	float t = 1.0 - smoothstep(lo, hi, l);
	// 暗部只补一点点，避免把黑压成灰；中间调用 gamma 抬，保住 p50 又不抬高 p1
	vec3 out_c = pow(clamp(c + lift * t, vec3(0.0), vec3(1.0)), vec3(gamma_lift));
	COLOR = vec4(min(out_c, vec3(1.0)), 1.0);
}
"""
	var mat: = ShaderMaterial.new()
	mat.shader = sh
	rect.material = mat
	layer.add_child(rect)


func _refresh_ball_reflections() -> void :
	if not ball_reflections:
		return
	# 等场馆、球桌完成首帧绘制后再抓取环境，避免探针只拍到黑背景。
	await get_tree().process_frame
	await get_tree().process_frame
	if not ball_reflections:
		return
	ball_reflections.update_mode = ReflectionProbe.UPDATE_ALWAYS
	await get_tree().process_frame
	await get_tree().process_frame
	if ball_reflections:
		ball_reflections.update_mode = ReflectionProbe.UPDATE_ONCE

func show_balls(balls: Array[Table.Ball]) -> void :
	while ball_nodes.size() < balls.size():
		var holder: = Node3D.new()
		add_child(holder)
		_mesh(holder, Vector3.UP * R, _ball_mesh(96, 128), ball_materials[0])
		var shadow: = PlaneMesh.new()
		shadow.size = Vector2.ONE * R * 3.0
		var contact_material: = shadow_material.duplicate() as ShaderMaterial
		var contact: = _mesh(holder, Vector3.UP * 0.0008, shadow, contact_material)
		contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ball_nodes.append(holder)
	for i in range(ball_nodes.size()):
		var node: = ball_nodes[i]
		node.visible = i < balls.size() and not balls[i].sunk
		if node.visible:
			var ball: = balls[i]
			var dropping: = ball.falling >= 0.0
			var pocket_index: = Table._nearest_pocket(ball.location)
			var pocket_radius: = Table.opening_radius(pocket_index, ball.location)
			var at_pocket_mouth: = pocket_radius <= 1.18
			var hide_shadow: = dropping or at_pocket_mouth
			node.position = _on_table(ball.location, -4.9 * pow(maxf(0.0, ball.falling), 2))
			var skin: = node.get_child(0) as MeshInstance3D
			skin.material_override = ball_materials[ball.value]
			skin.position.y = R + sin(PI * ball.cushion_time / 0.085) * ball.cushion_lift
			# 吸袋和下沉阶段都关闭投影；袋口附近同时收缩接触阴影，避免俯视阴影越过台边。
			skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if hide_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			var contact_shadow: = node.get_child(1) as MeshInstance3D
			if contact_shadow:
				var shadow_scale: = 1.0
				if pocket_radius < 1.38:
					shadow_scale = smoothstep(0.82, 1.24, pocket_radius)
				contact_shadow.scale = Vector3.ONE * shadow_scale
				contact_shadow.visible = not hide_shadow and shadow_scale > 0.02
				var shadow_shader: = contact_shadow.material_override as ShaderMaterial
				if shadow_shader:
					var planar_velocity: = ball.velocity
					var planar_speed: = clampf(planar_velocity.length() / 5.5, 0.0, 1.0)
					shadow_shader.set_shader_parameter("speed", planar_speed)
					if planar_velocity.length_squared() > 0.0001:
						shadow_shader.set_shader_parameter("motion", planar_velocity.normalized())
					var hop: = clampf((skin.position.y - R) / 0.02, 0.0, 1.0)
					shadow_shader.set_shader_parameter("lift", hop)

func show_d_placement(active: bool, at: Vector2, valid: bool) -> void :
	placement_marker.visible = active
	if active:
		placement_marker.position = _on_table(at, R)
		placement_material.albedo_color = Color("#e2fff4bd") if valid else Color("#ed574b9a")

func show_aim(active: bool, balls: Array[Table.Ball], direction: Vector2, power: float, in_stance: bool, tip: Vector2, show_guides: bool, stroke: float = -1.0) -> void :
	guides.visible = active
	aim_guides.visible = active and show_guides and aim_assist_enabled
	cue_stick.visible = active and in_stance
	if spider: spider.hide()
	if cross_rest: cross_rest.hide()
	cue_slope = 0.0
	has_cue_blocker = false
	cue_eye_height = 0.0
	if not active:
		return
	var cue: = balls[0].location
	var offset: = Vector2( - direction.y, direction.x) * (tip.x * R)
	var gap: = 0.075 + power * 0.18 if stroke < 0.0 else lerpf(0.23, 0.0, stroke)
	if in_stance:
		_pose_stick(balls, - direction, offset, tip, gap)

var spider: Node3D
var cross_rest: Node3D
var debug_rest: = false
var debug_cross_rest: = false
var tip_material: ShaderMaterial
var elevation: = 0.0
var cue_slope: = 0.0
var rest_parts: Array[MeshInstance3D] = []
var rest_blocker_along: = 0.0

func _rail_distance(p: Vector2, back: Vector2) -> float:
	var d: = INF
	if absf(back.x) > 1e-05:
		d = minf(d, (Table.HALF_LENGTH - 0.016 - signf(back.x) * p.x) / absf(back.x))
	if absf(back.y) > 1e-05:
		d = minf(d, (Table.HALF_WIDTH - 0.016 - signf(back.y) * p.y) / absf(back.y))
	return d

func _pose_stick(balls: Array[Table.Ball], back: Vector2, offset: Vector2, tip: Vector2, gap: float) -> void :
	var base: = balls[0].location + offset
	var across: = back.orthogonal()
	var rail: = _rail_distance(base, back)
	var y: = R * tip.y
	var lift: = 0.0
	var pitch: = 0.0
	# 普通击球（无架杆）时，白球贴近库边才需要抬高杆尾让球杆越过库边。
	if rail < 1.8:
		var need: = maxf(0.0, SHAFT_CLEARANCE + 0.007 * rail - R - y) * (1.0 - smoothstep(1.74, 1.8, rail))
		lift = need * (1.0 - smoothstep(0.065, 0.21, rail))
		pitch = atan2(need - lift, maxf(0.02, rail - 0.017))
	pitch = maxf(pitch, deg_to_rad(elevation))
	var base_lift: = lift
	var base_pitch: = pitch
	var raised_for_blocker: = false
	# 后斯诺判定：只看白球到持杆手（镜头）之间这一小段，白球后方明显更远的球并不挡架桥手。
	var blocked: = false
	var blocker: Table.Ball = null
	var blocker_along: = 0.0
	var blocker_lx: = 0.0
	for i in range(1, balls.size()):
		var ball: = balls[i]
		if ball.sunk or ball.falling >= 0.0: continue
		var v: = ball.location - base
		var along: = v.dot(back)
		if along < 0.012 or along > maxf(REST_SPIDER_RANGE, stance_back - 0.025): continue
		var side: = absf(v.dot(across))
		var radius: = R + 0.007 + 0.005 * along
		if side >= radius: continue
		var clearance: = sqrt(radius * radius - side * side)
		var cue_h: = R + lift + y / maxf(0.25, cos(pitch)) + along * tan(pitch)
		# 球心在 R 高度：球杆中心线与球心的垂直距离是 |cue_h - R|，不是 cue_h 本身。
		if absf(cue_h - R) >= clearance: continue
		blocked = true
		if blocker == null or along < blocker_along:
			blocker = ball
			blocker_along = along
			blocker_lx = v.dot(Vector2(back.y, - back.x))
	var frame: = Basis(Vector3.UP, atan2(back.x, back.y))
	var chosen_rest: = 0
	var spider_anchor: = Vector3.ZERO
	var cross_center: = Vector3.ZERO
	rest_blocker_along = 0.0
	if HIGH_REST_ENABLED and (blocked or debug_rest) and blocker != null:
		# 后斯诺：拱门蜘蛛架跨在障碍球上。三个槽里选一个对准球杆线，同时让障碍球留在拱洞中央。
		var preferred: = 0.0
		if absf(blocker_lx) > REST_SPIDER_GROOVE_X * 0.5:
			preferred = signf(blocker_lx) * REST_SPIDER_GROOVE_X
		var groove_candidates: Array[float] = [preferred]
		for gx in [- REST_SPIDER_GROOVE_X, 0.0, REST_SPIDER_GROOVE_X]:
			if not groove_candidates.has(gx):
				groove_candidates.append(gx)
		var support_pitch: = _spider_support_pitch(blocker_along, y, 0.0)
		var lx_axis: = Vector2(back.y, - back.x)
		var line_at: = base + back * blocker_along
		for gx in groove_candidates:
			var at_rest: = line_at + lx_axis * gx
			var candidate: = Vector3(at_rest.x, REST_SPIDER_ANCHOR_Y, at_rest.y)
			if not _spider_clear(balls, candidate, frame, blocker):
				continue
			spider_anchor = candidate
			pitch = support_pitch
			lift = 0.0
			chosen_rest = 2
			rest_blocker_along = blocker_along
			break
		if chosen_rest == 0:
			# 障碍球正好卡在两条凹槽之间（横向 12~17mm）：把拱门直接对中障碍球，球杆落在皇冠凸棱上，
			# 按凸棱实际高度重算仰角；实在摆不下（贴库/被别的球挤住）才只抬杆不显示蜘蛛架。
			var crown_x: = minf(absf(blocker_lx), REST_SPIDER_CROWN_SPAN - 0.004)
			var ridge_target: = _spider_crown_y(crown_x) + REST_SPIDER_CROWN_HALF + 0.0059
			var ridge_pitch: = _spider_support_pitch_at(blocker_along, y, 0.0, ridge_target)
			var ridge_at: = line_at + lx_axis * blocker_lx
			var ridge_candidate: = Vector3(ridge_at.x, REST_SPIDER_ANCHOR_Y, ridge_at.y)
			if _spider_clear(balls, ridge_candidate, frame, blocker):
				spider_anchor = ridge_candidate
				pitch = ridge_pitch
				lift = 0.0
				chosen_rest = 2
				rest_blocker_along = blocker_along
			else:
				# 极端贴库/被其他球挤住时摆不下蜘蛛架：仍把球杆抬到越过障碍球的高度，避免穿进球体。
				pitch = support_pitch
				lift = 0.0
	elif (rail > REST_CROSS_REACH or debug_cross_rest) and not blocked:
		# X 型架杆只用于延长：白球离近端库边超过正常架桥手可达距离时才出现；
		# 桥头竖直立在台布上，长杆从套筒向球员方向（+Z）上斜伸出，不再伸向目标球或白球。
		var nominal: = clampf(maxf(0.30, gap + 0.17), 0.29, 0.44)
		var reaches: Array[float] = [nominal]
		for step in [0.035, - 0.035, 0.07, - 0.07]:
			var candidate_reach: = clampf(nominal + float(step), 0.24, 0.54)
			if not reaches.has(candidate_reach):
				reaches.append(candidate_reach)
		for reach in reaches:
			var candidate_center: = Vector3(base.x + back.x * reach, REST_CROSS_CENTER_Y, base.y + back.y * reach)
			if not _cross_rest_clear(balls, candidate_center, frame):
				continue
			cross_center = candidate_center
			pitch = _cross_rest_pitch_for(reach, y)
			lift = 0.0
			chosen_rest = 1
			break
	if chosen_rest == 0 and not blocked:
		lift = base_lift
		pitch = base_pitch
	if not HIGH_REST_ENABLED:
		# 高架杆取消后不再画蜘蛛架。白球后方（镜头与白球之间）有障碍球时，
		# 球杆绕白球心抬高越过球体并保持完整可见；practice.gd 保持击球线正后方机位，
		# 按 cue_eye_height 抬高视点，像真实球员抬起视线一样从杆身上方越过障碍看清白球与目标。
		_scan_cue_blocker(balls, base, back, across)
		rest_blocker_along = 0.0
		var clear_pitch: = _cue_blocker_pitch(balls, base, back, across)
		if clear_pitch > 0.0:
			pitch = maxf(pitch, clear_pitch)
			raised_for_blocker = true
	var axis: = frame * Basis(Vector3.RIGHT, - pitch)
	var origin: = _on_table(base, R + lift) + axis.y * y
	var surface: = sqrt(maxf(0.0, R * R - offset.length_squared() - y * y))
	# 白球后方有球紧贴时，拉杆后撤不能退到障碍球后面去：把杆头收在障碍球前。
	var tip_limit: = INF
	var tip_radius: = 0.0040
	for i in range(1, balls.size()):
		var ball: = balls[i]
		if ball.sunk or ball.falling >= 0.0: continue
		var v: = ball.location - base
		var along: = v.dot(back)
		if along < 0.028 or along > 1.10: continue
		var side: = absf(v.dot(across))
		var reach: = R + tip_radius
		if side >= reach: continue
		var near_surface: = along - sqrt(reach * reach - side * side)
		if near_surface < tip_limit:
			tip_limit = near_surface
	var tip_gap: = gap
	if raised_for_blocker:
		# 斜视机位下侧看时，后撤距离会被透视放大成“球杆悬空脱节”；压缩到贴近白球的瞄准距离，
		# 拉杆/出杆时仍保留轻微前后行程。
		tip_gap = clampf(gap * 0.14, 0.0, 0.035)
	elif tip_limit < INF:
		tip_gap = clampf(minf(tip_gap, tip_limit - surface - 0.002), 0.0, tip_gap)
	cue_stick.transform = Transform3D(axis, origin + axis.z * (surface + 0.0904 + tip_gap))
	cue_slope = tan(pitch)
	cue_eye_height = R + lift + y / maxf(0.25, cos(pitch)) + stance_back * tan(pitch)
	if spider: spider.hide()
	if cross_rest: cross_rest.hide()
	if chosen_rest == 2:
		if not spider: _make_spider_rest()
		spider.transform = Transform3D(frame, spider_anchor)
		spider.show()
	elif chosen_rest == 1:
		if not cross_rest: _make_cross_rest()
		cross_rest.transform = Transform3D(frame, cross_center)
		cross_rest.show()

const CUE_BLOCKER_RANGE: = 1.60
const CUE_BLOCKER_MARGIN: = 0.0030

func _cue_blocker_pitch(balls: Array[Table.Ball], base: Vector2, back: Vector2, across: Vector2) -> float:
	# 球杆绕白球心抬高（杆头贴着白球表面向后上方滑），求能越过所有后方障碍球的最小仰角。
	# 杆径按白蜡杆身从杆头向杆尾变粗估算，并留 3mm 余量，避免视觉上仍与球面相交。
	var need_pitch: = 0.0
	for i in range(1, balls.size()):
		var ball: = balls[i]
		if ball.sunk or ball.falling >= 0.0: continue
		var v: = ball.location - base
		var along: = v.dot(back)
		if along < 0.028 or along > 1.40: continue
		var side: = absf(v.dot(across))
		var taper: = clampf((along - 0.06) / 0.90, 0.0, 1.0)
		var cue_r: = 0.0054 + 0.0050 * taper
		var need: = R + cue_r + CUE_BLOCKER_MARGIN
		if side >= need: continue
		var rise: = sqrt(need * need - side * side)
		var sin_pitch: = clampf(rise / maxf(along, 0.03), 0.0, 0.92)
		need_pitch = maxf(need_pitch, asin(sin_pitch))
	return need_pitch

func _scan_cue_blocker(balls: Array[Table.Ball], base: Vector2, back: Vector2, across: Vector2) -> void:
	# 扫描白球后方到镜头之间的球：只要有球挡在球杆后撤线上，就标记后斯诺斜视模式。
	var visible_limit: = clampf(stance_back - 0.02, 0.30, CUE_BLOCKER_RANGE)
	for i in range(1, balls.size()):
		var ball: = balls[i]
		if ball.sunk or ball.falling >= 0.0: continue
		var v: = ball.location - base
		var along: = v.dot(back)
		if along < 0.028 or along > visible_limit: continue
		var side: = absf(v.dot(across))
		var taper: = clampf(along / 1.5, 0.0, 1.0)
		var radius: = R + 0.0080 + 0.0048 * taper
		if side >= radius: continue
		has_cue_blocker = true
		return

const REST_TIP_RADIUS: = 0.0052
const REST_ARM_RADIUS: = 0.0044
const REST_ARM_HALF: = 0.0380
const REST_HUB_RADIUS: = 0.0072
const REST_V_DROP: = 0.0200
const REST_CROSS_CENTER_Y: = 0.0327
const REST_STICK_LEN: = 1.46
const REST_SOCKET_LEN: = 0.042
const REST_ARM_ANGLES: = [PI * 0.25, PI * 0.75, - PI * 0.25, - PI * 0.75]
const REST_CROSS_SPAN_UP: = 0.100
const REST_CROSS_REACH: = 1.56
const REST_SPIDER_RANGE: = 0.66
const REST_SPIDER_THICK: = 0.0044
const REST_SPIDER_CROWN_THICK: = 0.0049
const REST_SPIDER_ARCH_R: = 0.0445
const REST_SPIDER_ARCH_CY: = 0.0500
const REST_SPIDER_BAND_HALF: = 0.0055
const REST_SPIDER_LEG_X: = 0.0475
const REST_SPIDER_LEG_Y: = 0.0170
const REST_SPIDER_CROWN_HALF: = 0.0046
const REST_SPIDER_CROWN_SPAN: = 0.0470
const REST_SPIDER_GROOVE_X: = 0.0295
const REST_SPIDER_GROOVE_Y: = 0.1076
const REST_SPIDER_POLE_DOWN: = 0.004


func _rest_sphere(parent: Node3D, at: Vector3, radius: float, mat: Material, squash_y: float = 1.0, segments: int = 20) -> MeshInstance3D:
	var ball: = SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0 * squash_y
	ball.radial_segments = segments
	ball.rings = maxi(8, segments / 2)
	var node: = MeshInstance3D.new()
	node.mesh = ball
	node.material_override = mat
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(node)
	return node


func _rest_rod(parent: Node3D, a: Vector3, b: Vector3, ra: float, rb: float, mat: Material, sides: int = 24) -> MeshInstance3D:
	var rod: = CylinderMesh.new()
	rod.radial_segments = sides
	rod.rings = 4
	rod.top_radius = ra
	rod.bottom_radius = rb
	rod.height = a.distance_to(b) + 0.0008
	var node: = MeshInstance3D.new()
	node.mesh = rod
	node.material_override = mat
	var up: = (a - b).normalized()
	var basis: = Basis.IDENTITY
	if up.dot(Vector3.UP) < -0.999:
		basis = Basis(Vector3.RIGHT, PI)
	elif up.dot(Vector3.UP) < 0.999:
		basis = Basis(Quaternion(Vector3.UP, up))
	node.transform = Transform3D(basis, (a + b) * 0.5)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(node)
	return node


func _make_cross_rest() -> void :
	cross_rest = Node3D.new()
	cross_rest.name = "CrossRest"
	add_child(cross_rest)
	# X 型架杆：单纯用来延长，够不到白球时使用。
	# 整体铸造的黄铜 X 桥头（四臂互成 90°，每条臂末端套黑色橡胶防滑帽），中心旋接一根 1.5 米浅色腊木长杆；
	# 上 V 托住球杆、下 V 落在台布上。
	var brass: = _mat(Color("#d4a953"), 0.30)
	brass.metallic = 0.86
	brass.metallic_specular = 0.42
	brass.rim_enabled = true
	brass.rim = 0.02
	brass.rim_tint = 0.5
	brass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var brass_edge: = _mat(Color("#b38a41"), 0.34)
	brass_edge.metallic = 0.86
	brass_edge.metallic_specular = 0.40
	var rubber: = _mat(Color("#12110f"), 0.78)
	rubber.metallic_specular = 0.28

	# 1) 四条共面的黄铜臂：X 平面垂直于木杆轴线，上两条形成托杆的 V 槽，下两条落地支撑。
	# 按职业赛事实拍的黄铜十字头收细：臂径约 8.8 mm，黑胶头约 10.4 mm，中心座约 14.4 mm。
	for angle in REST_ARM_ANGLES:
		var dir: = Vector2(cos(float(angle)), sin(float(angle)))
		var p0: = Vector3(dir.x * 0.0030, dir.y * 0.0030, 0.0)
		var brass_end: = Vector3(dir.x * (REST_ARM_HALF - 0.0132), dir.y * (REST_ARM_HALF - 0.0132), 0.0)
		var cap_start: = Vector3(dir.x * (REST_ARM_HALF - 0.0158), dir.y * (REST_ARM_HALF - 0.0158), 0.0)
		var tip: = Vector3(dir.x * REST_ARM_HALF, dir.y * REST_ARM_HALF, 0.0)
		_rest_rod(cross_rest, p0, brass_end, REST_ARM_RADIUS * 1.10, REST_ARM_RADIUS * 0.96, brass, 28)
		_rest_sphere(cross_rest, Vector3(dir.x * 0.0080, dir.y * 0.0080, 0.0), REST_ARM_RADIUS * 1.08, brass, 1.0, 20)
		_rest_rod(cross_rest, cap_start, tip, REST_TIP_RADIUS * 0.96, REST_TIP_RADIUS, rubber, 26)
		_rest_sphere(cross_rest, tip, REST_TIP_RADIUS, rubber, 1.0, 22)

	# 2) 中心铸座：比旧版明显收细，保留十字臂交汇处的圆润鼓包。
	var hub: = _rest_sphere(cross_rest, Vector3.ZERO, REST_HUB_RADIUS, brass, 1.0, 28)
	hub.scale = Vector3(1.0, 1.0, 0.74)

	# 3) 桥头后侧的黄铜套筒 + 浅色腊木长杆（Ramin Rest Stick）。
	# 球杆从 X 头后方（本节点 +Z = 朝球员方向）穿过上 V 槽；长杆从套筒向球员方向伸出并略微上斜，
	# 由球员手握住杆尾，既不伸向白球/目标球，也不会在近处扫到台面上的球。
	# 架杆头始终保持竖直，不跟随球杆俯仰。
	var pole_pivot: = Node3D.new()
	pole_pivot.name = "CrossPole"
	pole_pivot.rotation.x = - REST_CROSS_SPAN_UP
	cross_rest.add_child(pole_pivot)
	_rest_rod(pole_pivot, Vector3(0.0, 0.0, 0.0025), Vector3(0.0, 0.0, 0.0190), 0.0088, 0.0087, brass, 28)
	_rest_rod(pole_pivot, Vector3(0.0, 0.0, 0.0180), Vector3(0.0, 0.0, REST_SOCKET_LEN), 0.0089, 0.0080, brass, 28)
	_rest_rod(pole_pivot, Vector3(0.0, 0.0, 0.0160), Vector3(0.0, 0.0, 0.0186), 0.0092, 0.0092, brass_edge, 28)
	_rest_rod(pole_pivot, Vector3(0.0, 0.0, REST_SOCKET_LEN - 0.0042), Vector3(0.0, 0.0, REST_SOCKET_LEN + 0.0004), 0.0085, 0.0085, brass_edge, 28)
	var pole_mat: = _rest_wood_mat()
	var pole_start: = 0.0335
	var pole_end: = pole_start + REST_STICK_LEN
	_rest_rod(pole_pivot, Vector3(0.0, 0.0, pole_start), Vector3(0.0, 0.0, pole_end), 0.0078, 0.0094, pole_mat, 36)
	# 杆尾的黑色橡胶防撞尾塞。
	_rest_rod(pole_pivot, Vector3(0.0, 0.0, pole_end - 0.012), Vector3(0.0, 0.0, pole_end + 0.007), 0.0096, 0.0098, rubber, 28)
	_rest_sphere(pole_pivot, Vector3(0.0, 0.0, pole_end + 0.007), 0.0098, rubber, 1.0, 24)

func _rest_wood_mat() -> ShaderMaterial:
	var mat: = ShaderMaterial.new()
	mat.shader = CUE_ASH
	mat.set_shader_parameter("wood_light", Color(0.87, 0.78, 0.60))
	mat.set_shader_parameter("wood_dark", Color(0.64, 0.51, 0.32))
	mat.set_shader_parameter("streak_tint", Color(0.34, 0.24, 0.12))
	mat.set_shader_parameter("streak_strength", 0.64)
	mat.set_shader_parameter("fiber_frequency", 8.5)
	mat.set_shader_parameter("roughness_low", 0.42)
	mat.set_shader_parameter("roughness_high", 0.60)
	mat.set_shader_parameter("sheen", 0.22)
	mat.set_shader_parameter("splice_strength", 0.0)
	mat.set_shader_parameter("grain_wobble", 0.95)
	mat.set_shader_parameter("pore_strength", 0.28)
	return mat

func _rest_brass_mat() -> StandardMaterial3D:
	var brass: = _mat(Color("#d4a953"), 0.30)
	brass.metallic = 0.86
	brass.metallic_specular = 0.42
	brass.rim_enabled = true
	brass.rim = 0.02
	brass.rim_tint = 0.5
	brass.cull_mode = BaseMaterial3D.CULL_DISABLED
	return brass

func _cross_rest_clear(balls: Array[Table.Ball], center: Vector3, basis: Basis) -> bool:
	# 桥头竖直立在台布上：水平方向只沿本地 X 展开，本地 Z 是薄薄的桥头厚度。
	var arm_reach: = REST_ARM_HALF + REST_TIP_RADIUS + 0.008
	var hub_reach: = REST_HUB_RADIUS + 0.008
	var reach_x: = arm_reach * absf(basis.x.x) + hub_reach * absf(basis.z.x)
	var reach_z: = arm_reach * absf(basis.x.z) + hub_reach * absf(basis.z.z)
	if absf(center.x) > Table.HALF_LENGTH - 0.016 - reach_x or absf(center.z) > Table.HALF_WIDTH - 0.016 - reach_z:
		return false
	for ball in balls:
		if ball.sunk or ball.falling >= 0.0: continue
		var ball_at: = Vector3(ball.location.x, R, ball.location.y)
		var rel: = ball_at - center
		if absf(rel.dot(basis.z)) > R + REST_ARM_RADIUS + 0.020:
			continue
		if ball_at.distance_to(center) < R + REST_HUB_RADIUS + 0.008:
			return false
		for angle in REST_ARM_ANGLES:
			var dir: = Vector2(cos(float(angle)), sin(float(angle)))
			var a_world: = center + basis * Vector3(dir.x * 0.006, dir.y * 0.006, 0.0)
			var b_world: = center + basis * Vector3(dir.x * REST_ARM_HALF, dir.y * REST_ARM_HALF, 0.0)
			var nearest: = Geometry3D.get_closest_point_to_segment(ball_at, a_world, b_world)
			if ball_at.distance_to(nearest) < R + REST_TIP_RADIUS + 0.008:
				return false
	return true

func _cross_rest_pitch_for(reach: float, y: float = 0.0) -> float:
	# 求 X 架杆俯角：桥头竖直，上 V 槽底（桥头中心 + REST_V_DROP）正好托住球杆。
	var target: = REST_CROSS_CENTER_Y + REST_V_DROP
	var lo: = 0.0
	var hi: = 0.60
	for i in 32:
		var mid: = (lo + hi) * 0.5
		var h: = R + y / cos(mid) + reach * tan(mid)
		if h < target:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5

func _spider_clear(balls: Array[Table.Ball], anchor: Vector3, frame: Basis, blocker: Table.Ball) -> bool:
	# 拱门脚、皇冠和长杆都必须留在台面内，两条腿不能压到其他球；障碍球应留在拱洞中央。
	var half_x: = 0.054
	var half_z: = 0.012
	var reach_x: = half_x * absf(frame.x.x) + half_z * absf(frame.z.x)
	var reach_z: = half_x * absf(frame.x.z) + half_z * absf(frame.z.z)
	if absf(anchor.x) > Table.HALF_LENGTH - 0.016 - 0.004 - reach_x or absf(anchor.z) > Table.HALF_WIDTH - 0.016 - 0.004 - reach_z:
		return false
	var lx_axis: = Vector2(frame.x.x, frame.x.z)
	var fz_axis: = Vector2(frame.z.x, frame.z.z)
	for ball in balls:
		if ball.sunk or ball.falling >= 0.0: continue
		var rel: = ball.location - Vector2(anchor.x, anchor.z)
		var lx: = rel.dot(lx_axis)
		var lz: = rel.dot(fz_axis)
		if ball == blocker:
			if absf(lx) > REST_SPIDER_ARCH_R - REST_SPIDER_BAND_HALF - R - 0.0005:
				return false
			continue
		for sx in [- REST_SPIDER_LEG_X, REST_SPIDER_LEG_X]:
			if Vector2(lx - float(sx), lz).length() < R + 0.0063 + 0.005:
				return false
		# 拱门下部圆脚（y=0.017~0.05）也要避开球体。
		for sx in [- 0.044, 0.044]:
			if Vector2(lx - float(sx), lz).length() < R + REST_SPIDER_BAND_HALF + 0.004:
				return false
	return true




const REST_SPIDER_ANCHOR_Y: = 0.0005

func _spider_crown_y(x: float) -> float:
	# 拱门架杆顶部的三槽皇冠轮廓：四个圆峰夹着三个下凹的托杆槽，槽心位于 x=0 与 ±REST_SPIDER_GROOVE_X。
	# 三个槽的槽底同高，球杆无论落在中槽还是侧槽，架杆俯角公式都给出正确的支承高度。
	var y: = 0.1022
	y += 0.0052 * smoothstep(0.0385, 0.0470, absf(x))
	y += 0.0060 * (exp( - pow((x + 0.0148) / 0.0068, 2.0)) + exp( - pow((x - 0.0148) / 0.0068, 2.0)))
	y -= 0.0052 * (exp( - pow((x + REST_SPIDER_GROOVE_X) / 0.0078, 2.0)) + exp( - pow(x / 0.0078, 2.0)) + exp( - pow((x - REST_SPIDER_GROOVE_X) / 0.0078, 2.0)))
	return y

func _rest_bezier2d(p0: Vector2, c0: Vector2, c1: Vector2, p1: Vector2, t: float) -> Vector2:
	var u: = 1.0 - t
	return p0 * (u * u * u) + c0 * (3.0 * u * u * t) + c1 * (3.0 * u * t * t) + p1 * (t * t * t)

func _rest_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3) -> void :
	st.set_normal(n)
	st.add_vertex(p0)
	st.add_vertex(p1)
	st.add_vertex(p2)
	st.set_normal(n)
	st.add_vertex(p0)
	st.add_vertex(p2)
	st.add_vertex(p3)

func _rest_plate_strip(parent: Node3D, bound_a: Array[Vector2], bound_b: Array[Vector2], thickness: float, mat: Material) -> MeshInstance3D:
	# 把两条二维边界围成的带状平面挤出成有厚度的黄铜片（前后面 + 四周侧壁）。
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: = bound_a.size()
	var h: = thickness * 0.5
	for i in range(n - 1):
		var a0: Vector2 = bound_a[i]
		var a1: Vector2 = bound_a[i + 1]
		var b0: Vector2 = bound_b[i]
		var b1: Vector2 = bound_b[i + 1]
		_rest_quad(st, Vector3(a0.x, a0.y, h), Vector3(a1.x, a1.y, h), Vector3(b1.x, b1.y, h), Vector3(b0.x, b0.y, h), Vector3(0.0, 0.0, 1.0))
		_rest_quad(st, Vector3(a0.x, a0.y, - h), Vector3(b0.x, b0.y, - h), Vector3(b1.x, b1.y, - h), Vector3(a1.x, a1.y, - h), Vector3(0.0, 0.0, - 1.0))
		var mid_a: = (a0 + a1) * 0.5
		var mid_b: = (b0 + b1) * 0.5
		var ta: = (a1 - a0).normalized()
		var na: = Vector2(ta.y, - ta.x)
		if na.dot(mid_a - mid_b) < 0.0:
			na = - na
		var n3a: = Vector3(na.x, na.y, 0.0)
		_rest_quad(st, Vector3(a0.x, a0.y, h), Vector3(a0.x, a0.y, - h), Vector3(a1.x, a1.y, - h), Vector3(a1.x, a1.y, h), n3a)
		var tb: = (b1 - b0).normalized()
		var nb: = Vector2(tb.y, - tb.x)
		if nb.dot(mid_b - mid_a) < 0.0:
			nb = - nb
		var n3b: = Vector3(nb.x, nb.y, 0.0)
		_rest_quad(st, Vector3(b0.x, b0.y, h), Vector3(b1.x, b1.y, h), Vector3(b1.x, b1.y, - h), Vector3(b0.x, b0.y, - h), n3b)
	# 两端封口
	var t0: = ((bound_a[1] - bound_a[0]) + (bound_b[1] - bound_b[0])).normalized()
	_rest_quad(st, Vector3(bound_a[0].x, bound_a[0].y, h), Vector3(bound_b[0].x, bound_b[0].y, h), Vector3(bound_b[0].x, bound_b[0].y, - h), Vector3(bound_a[0].x, bound_a[0].y, - h), Vector3( - t0.x, - t0.y, 0.0))
	var t1: = ((bound_a[n - 1] - bound_a[n - 2]) + (bound_b[n - 1] - bound_b[n - 2])).normalized()
	_rest_quad(st, Vector3(bound_a[n - 1].x, bound_a[n - 1].y, h), Vector3(bound_a[n - 1].x, bound_a[n - 1].y, - h), Vector3(bound_b[n - 1].x, bound_b[n - 1].y, - h), Vector3(bound_b[n - 1].x, bound_b[n - 1].y, h), Vector3(t1.x, t1.y, 0.0))
	var node: = MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(node)
	return node

func _rest_center_strip(parent: Node3D, center: Array[Vector2], widths: Array, thickness: float, mat: Material) -> MeshInstance3D:
	# 沿二维中心线按法线方向向两侧偏移，生成等宽/变宽带条的两条边界。
	var a: Array[Vector2] = []
	var b: Array[Vector2] = []
	var n: = center.size()
	for i in n:
		var prev: Vector2 = center[maxi(i - 1, 0)]
		var next: Vector2 = center[mini(i + 1, n - 1)]
		var t: = (next - prev).normalized()
		var nrm: = Vector2( - t.y, t.x)
		var w: = float(widths[i]) if i < widths.size() else float(widths[0])
		a.append(center[i] + nrm * w)
		b.append(center[i] - nrm * w)
	return _rest_plate_strip(parent, a, b, thickness, mat)

func _make_spider_rest() -> void :
	spider = Node3D.new()
	spider.name = "SpiderRest"
	add_child(spider)
	# 拱门形蜘蛛架（Spider Rest）：白球后面被粉球等挡住（后斯诺）时，用它跨在障碍球两侧。
	# 造型按职业赛事实拍：马蹄形黄铜拱门 + 三个托杆槽的皇冠顶 + 两个圆角三角形减重孔 + 两条带黑胶头的腿。
	var brass: = _rest_brass_mat()
	var brass_edge: = _mat(Color("#b68c44"), 0.32)
	brass_edge.metallic = 0.86
	brass_edge.metallic_specular = 0.42
	var rubber: = _mat(Color("#12110f"), 0.78)
	rubber.metallic_specular = 0.28

	# 1) 马蹄形拱门主体：左腿向上绕过半圆拱顶再落到右腿。
	var arch: Array[Vector2] = []
	arch.append(Vector2( - REST_SPIDER_LEG_X, REST_SPIDER_LEG_Y))
	arch.append(Vector2( - REST_SPIDER_LEG_X + 0.0018, 0.0330))
	for i in range(37):
		var ang: = PI - PI * float(i) / 36.0
		arch.append(Vector2(cos(ang) * REST_SPIDER_ARCH_R, REST_SPIDER_ARCH_CY + sin(ang) * REST_SPIDER_ARCH_R))
	arch.append(Vector2(REST_SPIDER_LEG_X - 0.0018, 0.0330))
	arch.append(Vector2(REST_SPIDER_LEG_X, REST_SPIDER_LEG_Y))
	_rest_center_strip(spider, arch, [REST_SPIDER_BAND_HALF], REST_SPIDER_THICK, brass)

	# 2) 皇冠顶带：三处下凹托杆槽，四个圆峰，两端收窄成圆润的羊角。
	var crown: Array[Vector2] = []
	var crown_w: Array = []
	for i in range(73):
		var x: = - REST_SPIDER_CROWN_SPAN + 2.0 * REST_SPIDER_CROWN_SPAN * float(i) / 72.0
		crown.append(Vector2(x, _spider_crown_y(x)))
		var taper: = 1.0 - 0.16 * smoothstep(REST_SPIDER_CROWN_SPAN - 0.012, REST_SPIDER_CROWN_SPAN, absf(x))
		crown_w.append(REST_SPIDER_CROWN_HALF * taper)
	_rest_center_strip(spider, crown, crown_w, REST_SPIDER_CROWN_THICK, brass)
	for sx in [-1.0, 1.0]:
		# 外角只是略微收圆的小圆角，不是装饰圆球；半径略小于顶带半宽，埋进顶带里自然过渡。
		var hx: = float(sx) * (REST_SPIDER_CROWN_SPAN - 0.0008)
		var hr: = REST_SPIDER_CROWN_HALF * 0.66
		var horn: = _rest_sphere(spider, Vector3(hx, _spider_crown_y(hx) - 0.0005, 0.0), hr, brass, 1.0, 18)
		horn.scale = Vector3(1.12, 1.12, REST_SPIDER_CROWN_THICK / (hr * 2.06))

	# 3) 左右肩部连接条：把皇冠两端和拱门外肩连起来，自然围出左右两个三角形镂空孔。
	for sx in [-1.0, 1.0]:
		var shoulder: Array[Vector2] = []
		for i in range(17):
			shoulder.append(_rest_bezier2d(
				Vector2(float(sx) * 0.0445, 0.1060), Vector2(float(sx) * 0.0518, 0.1015),
				Vector2(float(sx) * 0.0524, 0.0840), Vector2(float(sx) * 0.0472, 0.0690), float(i) / 16.0))
		_rest_center_strip(spider, shoulder, [0.0040], REST_SPIDER_CROWN_THICK - 0.0002, brass)

	# 4) 中央实心连接腹板：把皇冠中央与拱门顶连成整块黄铜板，左右保留三角形减重孔。
	#    真实蜘蛛架的杆套就铸造在这块实心板后面，而不是悬空贴在拱洞里。
	var web_center: Array[Vector2] = []
	var web_width: Array = []
	for i in range(17):
		var wy: = lerpf(0.0620, 0.1038, float(i) / 16.0)
		web_center.append(Vector2(0.0, wy))
		var w: = 0.0132
		w += 0.0052 * smoothstep(0.0620, 0.0725, wy)
		w -= 0.0018 * smoothstep(0.0900, 0.1038, wy)
		web_width.append(w)
	_rest_center_strip(spider, web_center, web_width, REST_SPIDER_CROWN_THICK - 0.0002, brass)

	# 5) 铸造在实心腹板上的圆形凸台 + 加粗法兰，杆套从这里向后伸出，和板身完全咬合成一体。
	var hub_y: = 0.0776
	var boss: = _rest_sphere(spider, Vector3(0.0, hub_y, 0.0), 0.0124, brass, 1.0, 28)
	boss.scale = Vector3(1.0, 1.0, 0.62)
	_rest_rod(spider, Vector3(0.0, hub_y, 0.0040), Vector3(0.0, hub_y, 0.0110), 0.0118, 0.0108, brass_edge, 32)
	_rest_rod(spider, Vector3(0.0, hub_y, 0.0098), Vector3(0.0, hub_y, 0.0228), 0.0102, 0.0090, brass, 32)
	_rest_rod(spider, Vector3(0.0, hub_y, 0.0212), Vector3(0.0, hub_y, 0.0252), 0.0093, 0.0091, brass_edge, 32)

	# 6) 两条腿底部的黄铜箍与黑色橡胶脚套。
	for sx in [-1.0, 1.0]:
		var fx: = float(sx) * REST_SPIDER_LEG_X
		_rest_rod(spider, Vector3(fx, 0.0325, 0.0), Vector3(fx, 0.0160, 0.0), 0.0064, 0.0059, brass_edge, 24)
		_rest_rod(spider, Vector3(fx, 0.0180, 0.0), Vector3(fx, 0.0058, 0.0), 0.0060, 0.0063, rubber, 24)
		_rest_sphere(spider, Vector3(fx, 0.0058, 0.0), 0.0063, rubber, 1.0, 24)

	# 7) 1.5 米浅色腊木长杆（杆径按职业赛事实拍约 16~18 mm）。
	# 蜘蛛架本身靠两条腿竖直站在台布上，不会跟着球杆俯仰；长杆从铸造套筒向球员方向（+Z）伸出，
	# 几乎水平（只下倾约 0.004 rad），整根杆始终高于台面上的球，不会穿进球身，也不会伸向目标球。
	var pole_pivot: = Node3D.new()
	pole_pivot.name = "SpiderPole"
	pole_pivot.position = Vector3(0.0, hub_y, 0.0)
	pole_pivot.rotation.x = REST_SPIDER_POLE_DOWN
	spider.add_child(pole_pivot)
	var pole_start: = 0.0220
	var pole_end: = pole_start + REST_STICK_LEN
	_rest_rod(pole_pivot, Vector3(0.0, 0.0, pole_start), Vector3(0.0, 0.0, pole_end), 0.0080, 0.0094, _rest_wood_mat(), 36)
	# 杆根整圈插入套筒：木杆起点在套筒内部，外露处只留一圈自然的黄铜箍口，没有悬空或断面。
	_rest_rod(pole_pivot, Vector3(0.0, 0.0, 0.0248), Vector3(0.0, 0.0, 0.0276), 0.0089, 0.0089, brass_edge, 32)
	_rest_rod(pole_pivot, Vector3(0.0, 0.0, pole_end - 0.012), Vector3(0.0, 0.0, pole_end + 0.007), 0.0094, 0.0096, rubber, 28)
	_rest_sphere(pole_pivot, Vector3(0.0, 0.0, pole_end + 0.007), 0.0096, rubber, 1.0, 24)

func _spider_support_pitch(along: float, y: float, lift: float) -> float:
	# 求球杆俯角：蜘蛛架竖直站在台布上，让球杆在障碍球位置刚好落进顶部的槽。
	# 障碍球越靠近白球，球杆就必须架得越陡；远了就接近平杆。
	return _spider_support_pitch_at(along, y, lift, REST_SPIDER_ANCHOR_Y + REST_SPIDER_GROOVE_Y)

func _spider_support_pitch_at(along: float, y: float, lift: float, target: float) -> float:
	if along <= 0.022:
		return 1.12
	var lo: = 0.0
	var hi: = 1.15
	for i in 36:
		var mid: = (lo + hi) * 0.5
		var h: = R + lift + y / cos(mid) + along * tan(mid)
		if h < target:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5

func rest_close() -> float:
	# 0~1：障碍球离白球越近越接近 1（两球相贴时=1），相机据此平滑前探，避开蜘蛛架皇冠对白球的遮挡。
	if rest_kind() != 2:
		return 0.0
	return 1.0 - smoothstep(0.08, 0.16, rest_blocker_along)

func rest_kind() -> int:
	# 0 无架杆，1 X 型延长架杆（低架杆），2 拱门蜘蛛架（后斯诺高架杆）。
	if HIGH_REST_ENABLED and spider != null and spider.visible:
		return 2
	if cross_rest != null and cross_rest.visible:
		return 1
	return 0

func show_moving_path(path: PackedVector2Array) -> void :
	marker.hide()
	head_marker.hide()
	cue_line.visible = path.size() > 1
	_cue_path(cue_line, path, 0.005)

func show_prediction(preview: Preview) -> void :
	cue_line.visible = true
	_cue_path(cue_line, preview.cue_path, 0.005)
	var growing: = not preview.complete and (preview.cue_path.size() > 1 or preview.incoming.size() > 1)
	head_marker.visible = growing
	if growing:
		var tip_point: Vector2 = preview.cue_path[-1] if preview.cue_path.size() > 1 else preview.incoming[-1]
		head_marker.position = _on_table(tip_point, 0.0122)
	var short: = preview.falls_short()
	marker.visible = preview.cue_stopped and (preview.cue_path.size() > 1 or (short and preview.incoming.size() > 1))
	if marker.visible:
		var color: = Color.WHITE
		stop_material.albedo_color = color
		stop_material.emission = color
		marker.position = _on_table(preview.incoming[-1] if short else preview.cue_path[-1], 0.009)

func show_live_guide(cue: Vector2, direction: Vector2, length: float, ring_radius: float = 0.0) -> void :
	var start: = cue + direction * R
	# 前方有幽灵指示圈时，瞄准带止于圈外缘，只指向圆圈而不穿过它。
	var end_length: = maxf(length - ring_radius, R)
	var end: = cue + direction * end_length
	var path: = PackedVector2Array([start, end]) if end_length > R + 0.001 else PackedVector2Array()
	show_incoming(path)

func show_incoming(path: PackedVector2Array, ring_radius: float = 0.0) -> void :
	# 母球到幽灵球的瞄准带：约三分之一球径宽的淡白色细带，两侧各一条亮边。
	var trimmed: = path
	if ring_radius > 0.0 and path.size() >= 2:
		trimmed = path.duplicate()
		var last: = trimmed.size() - 1
		var span: = trimmed[last - 1].distance_to(trimmed[last])
		if span > 1e-5:
			var back: = minf(ring_radius, span * 0.9)
			trimmed[last] = trimmed[last] - trimmed[last - 1].direction_to(trimmed[last]) * back
	_ribbon(aim_line, trimmed, R * 0.36, 0.0055, R * 0.32)
	# hide_aim_guides() 会把 aim_line 整体隐藏；重绘后必须显式恢复可见，否则白线会永久消失。
	var ribbon_mesh: = aim_line.mesh as ImmediateMesh
	aim_line.visible = trimmed.size() >= 2 and ribbon_mesh != null and ribbon_mesh.get_surface_count() > 0

func show_pot_guide(contact: AimGeometry.Contact, limit: = INF, power: float = 0.6, shot_speed: float = 4.05) -> void :
	object_line.visible = contact.ball >= 0
	# 指向彩球时：彩球底面贴布指示圈 + 瞄准带末端的幽灵球指示圈。
	ghost.visible = object_line.visible
	target_ring.visible = object_line.visible
	for edge in fan_edges:
		edge.hide()
	if not object_line.visible:
		return
	ghost.position = _on_table(contact.cue_center, 0.0015)
	target_ring.position = _on_table(contact.object_center, 0.0015)
	var line: = AimGeometry.pot_line(contact.object_center, contact.object_direction)
	var span: = line.start.distance_to(line.finish)
	var angle: = AimGeometry.pot_spread(contact, span, power)
	line.finish = contact.object_center + contact.object_direction * AimGeometry.rail_distance(contact.object_center, contact.object_direction, 0.003)
	if limit < INF:
		line.finish = contact.object_center + contact.object_direction * minf(limit, contact.object_center.distance_to(line.finish))
		if limit <= R:
			object_line.hide()
			return
	var material: = object_line.material_override as ShaderMaterial
	material.set_shader_parameter("fan", angle > 0.0)
	if angle <= 0.0:
		var path: = PackedVector2Array([line.start, line.finish]) if span > 0.008 else PackedVector2Array()
		_ribbon(object_line, path, 0.008, 0.0036)
		return
	var mesh: = object_line.mesh as ImmediateMesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	const SLICES: = 16
	var origin: = contact.object_center
	var fractions: Array[float] = []
	for i in range(1, SLICES + 1):
		fractions.append(float(i) / SLICES)
	for x in [ - Table.HALF_LENGTH, Table.HALF_LENGTH]:
		for z in [ - Table.HALF_WIDTH, Table.HALF_WIDTH]:
			var turn: = contact.object_direction.angle_to(origin.direction_to(Vector2(x, z)))
			if absf(turn) < angle:
				fractions.append((turn + angle) / (2.0 * angle))
	fractions.sort()
	var first_ray: = contact.object_direction.rotated( - angle)
	var prior: = origin + first_ray * minf(limit, AimGeometry.rail_distance(origin, first_ray, 0.003))
	var left_bound: = prior
	var last_fraction: = 0.0
	for fraction in fractions:
		var ray: = contact.object_direction.rotated(lerpf( - angle, angle, fraction))
		var endpoint: = origin + ray * minf(limit, AimGeometry.rail_distance(origin, ray, 0.003))
		_guide_vertex(mesh, line.start, 0.003, 0.0, 0.5)
		_guide_vertex(mesh, prior, 0.003, 1.0, last_fraction)
		_guide_vertex(mesh, endpoint, 0.003, 1.0, fraction)
		prior = endpoint
		last_fraction = fraction
	mesh.surface_end()
	for i in range(2):
		var edge: = fan_edges[i]
		edge.show()
		_ribbon(edge, PackedVector2Array([line.start, left_bound if i == 0 else prior]), 0.0026, 0.0036)

func set_aim_assist_enabled(enabled: bool) -> void :
	aim_assist_enabled = enabled
	if aim_guides:
		aim_guides.visible = enabled

func hide_prediction() -> void :
	cue_line.hide()
	marker.hide()
	head_marker.hide()

func hide_aim_guides() -> void :
	aim_line.hide()
	object_line.hide()
	ghost.hide()
	target_ring.hide()
	for edge in fan_edges:
		edge.hide()

func _guide(color: Color, trail: bool, shader: Shader = AIM_GUIDE, parent: Node3D = null) -> MeshInstance3D:
	var material: = ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("guide_color", color)
	material.set_shader_parameter("trail", trail)
	var line: = _mesh(parent if parent else guides, Vector3.ZERO, ImmediateMesh.new(), material)
	line.extra_cull_margin = 0.12
	material.render_priority = 3 if trail else 2 if shader == CUE_GUIDE else 1
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return line



func _cue_path(node: MeshInstance3D, path: PackedVector2Array, height: float) -> void :
	var mesh: = node.mesh as ImmediateMesh
	mesh.clear_surfaces()
	if path.size() < 2: return
	var last: = path[0]
	var previous: = Vector2.ZERO
	var distance: = 0.0
	for i in range(1, path.size() + 1):
		var final: = i == path.size()
		var following: = previous if final else last.direction_to(path[i])
		if following == Vector2.ZERO: continue
		if previous == Vector2.ZERO:
			mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
			previous = following
		mesh.surface_set_normal(Vector3(previous.x, 0.0, previous.y))
		mesh.surface_set_uv2(following)
		_guide_vertex(mesh, last, height, distance, 0.0)
		_guide_vertex(mesh, last, height, distance, 1.0)
		if not final:
			distance += last.distance_to(path[i])
			previous = following
			last = path[i]
	if previous == Vector2.ZERO: return
	mesh.surface_end()
	(node.material_override as ShaderMaterial).set_shader_parameter("length_m", distance)

func _ribbon(node: MeshInstance3D, path: PackedVector2Array, radius: float, height: float, end_radius: float = -1.0) -> void :
	var mesh: = node.mesh as ImmediateMesh
	mesh.clear_surfaces()
	if path.size() < 2:
		return
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var distance: = 0.0
	for i in range(path.size() - 1):
		var start: = path[i]
		var finish: = path[i + 1]
		if start.distance_squared_to(finish) < 1e-10: continue
		var across: = start.direction_to(finish).orthogonal() * radius
		var end_across: = across if end_radius < 0.0 else across.normalized() * end_radius
		mesh.surface_set_normal(Vector3(across.x, 0.0, across.y).normalized())
		var end_distance: = distance + start.distance_to(finish)
		_guide_vertex(mesh, start - across, height, distance, 0.0)
		_guide_vertex(mesh, start + across, height, distance, 1.0)
		_guide_vertex(mesh, finish + end_across, height, end_distance, 1.0)
		_guide_vertex(mesh, start - across, height, distance, 0.0)
		_guide_vertex(mesh, finish + end_across, height, end_distance, 1.0)
		_guide_vertex(mesh, finish - end_across, height, end_distance, 0.0)
		distance = end_distance
	(node.material_override as ShaderMaterial).set_shader_parameter("width_m", radius)
	(node.material_override as ShaderMaterial).set_shader_parameter("length_m", distance)
	(node.material_override as ShaderMaterial).set_shader_parameter("strength", 0.55 if node in fan_edges else 1.0)
	mesh.surface_end()

func _guide_vertex(mesh: ImmediateMesh, point: Vector2, height: float, distance: float, side: float) -> void :
	mesh.surface_set_uv(Vector2(distance, side))
	mesh.surface_add_vertex(_on_table(point, height))

func _cue_mat(color: Color, roughness: float, metallic: float = 0.0, specular: float = 0.5) -> ShaderMaterial:
	var material: = ShaderMaterial.new()
	material.shader = CUE_SOLID
	material.set_shader_parameter("albedo", color)
	material.set_shader_parameter("roughness", roughness)
	material.set_shader_parameter("metallic", metallic)
	material.set_shader_parameter("specular", specular)
	return material

func _cue_section(center: float, length: float, back: float, front: float, material: Material) -> void :
	var component: = CylinderMesh.new()
	component.top_radius = back
	component.bottom_radius = front
	component.height = length
	component.radial_segments = 32
	_mesh(cue_stick, Vector3(0, 0, center), component, material).rotation.x = PI / 2.0

func _on_table(point: Vector2, height: float) -> Vector3:
	return Vector3(point.x, height, point.y)

func _disc(parent: Node3D, at: Vector3, radius: float, height: float, material: StandardMaterial3D) -> MeshInstance3D:
	var shape: = CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = height
	shape.radial_segments = 40
	return _mesh(parent, at, shape, material)

func _mesh(parent: Node3D, at: Vector3, shape: Mesh, material: Material) -> MeshInstance3D:
	var node: = MeshInstance3D.new()
	node.mesh = shape
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node

func _mat(color: Color, roughness: float, glow: = 0.0) -> StandardMaterial3D:
	var material: = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = glow
	return material

func toggle_pocket_debug(model: Table) -> void :
	var existing: = get_node_or_null("PocketDebug") as MeshInstance3D
	if existing:
		existing.visible = not existing.visible
		model.trace_contacts = existing.visible
		return
	model.trace_contacts = true
	var lines: = ImmediateMesh.new()
	var mat: = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = true
	lines.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	for i in 6:
		for layer in [1.0, Table.DROP_SCALE]:
			for j in 64:
				for k in [j, j + 1]:
					lines.surface_set_color(Color.LIME_GREEN if layer == 1.0 else Color.DEEP_PINK)
					lines.surface_add_vertex(_on_table(Table.pocket_point(i, k * TAU / 64, layer), 0.008))
		for j in 24:
			for scale_factor in [Table.DROP_SCALE, 1.0]:
				lines.surface_set_color(Color.SKY_BLUE)
				lines.surface_add_vertex(_on_table(Table.pocket_point(i, j * TAU / 24, scale_factor), 0.008))
	for segment in model.jaws:
		for point in [Vector2(segment.x, segment.y), Vector2(segment.z, segment.w)]:
			lines.surface_set_color(Color.ORANGE)
			lines.surface_add_vertex(_on_table(point, 0.014))
	lines.surface_end()
	var node: = MeshInstance3D.new()
	node.name = "PocketDebug"
	node.mesh = lines
	add_child(node)

func _ball_mesh(p_rings: int, p_segments: int) -> ArrayMesh:
	var verts: = PackedVector3Array()
	var norms: = PackedVector3Array()
	var idx: = PackedInt32Array()
	for r in range(p_rings + 1):
		var phi: = lerpf(-PI * 0.5, PI * 0.5, float(r) / float(p_rings))
		for s in range(p_segments + 1):
			var theta: = TAU * float(s) / float(p_segments)
			var dir: = Vector3(cos(phi) * cos(theta), sin(phi), cos(phi) * sin(theta))
			verts.append(dir * R)
			norms.append(dir)
	for r in range(p_rings):
		for s in range(p_segments):
			var i0: = r * (p_segments + 1) + s
			var i1: = i0 + 1
			var i2: = i0 + p_segments + 1
			var i3: = i2 + 1
			idx.append(i0)
			idx.append(i1)
			idx.append(i2)
			idx.append(i1)
			idx.append(i3)
			idx.append(i2)
	var arr: = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var m: = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m