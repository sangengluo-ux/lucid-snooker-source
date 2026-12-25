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
const BALL_RESIN: = preload("res://ball_resin.gdshader")
const Preview: = preload("res://shot_preview.gd")
const AimGeometry: = preload("res://aim_geometry.gd")
const Arena: = preload("res://arena.gd")
const BALL_COLOURS: = ["#e6d8bf", "#b01a23", "#d19a16", "#0d6b37", "#7d3e1f", "#1c4f96", "#c25a72", "#17191d"]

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
		resin.set_shader_parameter("resin_roughness", 0.085)
		resin.set_shader_parameter("coat_amount", 0.90)
		resin.set_shader_parameter("coat_roughness", 0.04)
		resin.set_shader_parameter("softbox_gain", 1.18)
		resin.set_shader_parameter("albedo_gain", 0.98)
		resin.set_shader_parameter("fill_glow", 0.006)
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
	var brass: = _mat(Color("#e6c47e"), 0.22)
	brass.metallic = 0.90
	brass.metallic_specular = 0.56
	var brass_dark: = _mat(Color("#b18645"), 0.32)
	brass_dark.metallic = 0.85
	brass_dark.metallic_specular = 0.52
	var fiber: = _mat(Color("#17191b"), 0.32)
	var wrap: = ShaderMaterial.new()
	wrap.shader = CUE_WRAP
	wrap.set_shader_parameter("leather_color", Color(0.085, 0.078, 0.072))
	wrap.set_shader_parameter("leather_high", Color(0.20, 0.175, 0.15))
	wrap.set_shader_parameter("stitch_color", Color(0.52, 0.44, 0.32))
	wrap.set_shader_parameter("length_m", 0.30)
	var backing: = _mat(Color("#182126"), 0.56)
	var bumper: = _mat(Color("#131313"), 0.52)
	tip_material = _mat(Color("#5f84a0"), 0.82)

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

	# 高架杆零件较多，提前创建并隐藏，避免第一次出现时在击球帧里同步建网格。
	_make_rest()
	spider.hide()
	_prewarm_rest()

func _prewarm_rest() -> void :
	# 用两帧把架杆的着色器管线在加载阶段编译好，防止第一次举架时卡顿和画面撕裂。
	if not spider:
		return
	spider.position = Vector3(0.0, -0.22, 0.0)
	spider.scale = Vector3.ONE * 0.01
	spider.show()
	await get_tree().process_frame
	await get_tree().process_frame
	if spider:
		spider.hide()
		spider.scale = Vector3.ONE
		spider.position = Vector3.ZERO

func set_tip_chalk(level: float) -> void :
	if not tip_material:
		return
	var dry: = Color("#6d8ea2")
	var wet: = Color("#5ca8da")
	tip_material.albedo_color = dry.lerp(wet, clampf(level, 0.0, 1.0))
	tip_material.roughness = lerpf(0.88, 0.72, clampf(level, 0.0, 1.0))

func _light_room() -> void :
	var world: = WorldEnvironment.new()
	var env: = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0c0d12")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#6e7488")
	env.ambient_light_energy = 0.25
	# 赛事转播色调：ACES 高光滚降 + 轻微对比，让灯下的台呢和球更立体，暗部保持冷调层次。
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.02
	env.glow_enabled = true
	env.glow_intensity = 0.24
	env.glow_strength = 0.82
	env.glow_bloom = 0.055
	env.glow_hdr_threshold = 1.06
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
	env.volumetric_fog_density = 0.006
	env.volumetric_fog_albedo = Color("#93a6cf")
	env.volumetric_fog_emission = Color("#0a0f1e")
	env.volumetric_fog_anisotropy = 0.28
	env.volumetric_fog_length = 30.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_ambient_inject = 0.35
	world.environment = env
	add_child(world)
	var key: = DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-65, -32, 0)
	key.light_color = Color("#ffe2bd")
	key.light_energy = 0.16
	key.light_specular = 0.7
	key.shadow_enabled = true
	key.shadow_bias = 0.003
	key.shadow_normal_bias = 0.012
	add_child(key)
	var fill: = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-36, 135, 0)
	fill.light_color = Color("#8a6a52")
	fill.light_energy = 0.19
	add_child(fill)
	for x in [-1.04, 0.0, 1.04]:
		var lamp: = SpotLight3D.new()
		add_child(lamp)
		lamp.position = Vector3(x, 1.31, 0.0)
		lamp.look_at(Vector3(x * 0.8, 0.0, 0.0), Vector3.FORWARD)
		lamp.light_color = Color("#fff6e8")
		lamp.light_energy = 1.12
		lamp.light_specular = 0.9
		lamp.spot_range = 5.5
		lamp.spot_angle = 58.0
		lamp.spot_angle_attenuation = 0.46
		lamp.shadow_enabled = true
		lamp.shadow_bias = 0.0035
		lamp.shadow_normal_bias = 0.014
	var probe: = ReflectionProbe.new()
	probe.position = Vector3(0.0, 1.05, 0.0)
	probe.size = Vector3(4.8, 2.4, 3.0)
	probe.intensity = 0.72
	probe.max_distance = 8.0
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(probe)
	self.ball_reflections = probe
	_refresh_ball_reflections.call_deferred()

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
		var sphere: = SphereMesh.new()
		sphere.radius = R
		sphere.height = R * 2.0
		sphere.radial_segments = 64
		sphere.rings = 40
		_mesh(holder, Vector3.UP * R, sphere, ball_materials[0])
		var shadow: = PlaneMesh.new()
		shadow.size = Vector2.ONE * R * 3.6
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
	cue_slope = 0.0
	if not active:
		return
	var cue: = balls[0].location
	var offset: = Vector2( - direction.y, direction.x) * (tip.x * R)
	var gap: = 0.075 + power * 0.18 if stroke < 0.0 else lerpf(0.23, 0.0, stroke)
	if in_stance:
		_pose_stick(balls, - direction, offset, tip, gap)

var spider: Node3D
var debug_rest: = false
var tip_material: StandardMaterial3D
var elevation: = 0.0
var cue_slope: = 0.0
var rest_parts: Array[MeshInstance3D] = []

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

	if rail < 1.8:
		var need: = maxf(0.0, SHAFT_CLEARANCE + 0.007 * rail - R - y) * (1.0 - smoothstep(1.74, 1.8, rail))
		lift = need * (1.0 - smoothstep(0.065, 0.21, rail))
		pitch = atan2(need - lift, maxf(0.02, rail - 0.017))
	pitch = maxf(pitch, deg_to_rad(elevation))
	var blocked: = false
	for i in range(1, balls.size()):
		var ball: = balls[i]
		if ball.sunk or ball.falling >= 0: continue
		var v: = ball.location - base
		var along: = v.dot(back)
		var side: = absf(v.dot(across))
		var radius: = R + 0.008 + 0.007 * maxf(along, 0.0)
		if along < 0.012 or along > 1.8 or side >= radius: continue
		var clearance: = sqrt(radius * radius - side * side)
		if along * sin(pitch) + y + lift >= clearance: continue
		blocked = true

		y = maxf(y, - 0.003)
		pitch = maxf(pitch, asin(clampf((clearance - y - lift) / along, 0.0, 0.83)))
	if blocked:
		pitch = maxf(pitch, 0.205)

	if rail < 1.8:
		lift = maxf(lift, (SHAFT_CLEARANCE + 0.007 * rail - R - y / cos(pitch) - maxf(0.0, rail - 0.017) * tan(pitch)) * (1.0 - smoothstep(1.74, 1.8, rail)))
	var frame: = Basis(Vector3.UP, atan2(back.x, back.y))
	var axis: = frame * Basis(Vector3.RIGHT, - pitch)
	var origin: = _on_table(base, R + lift) + axis.y * y
	var surface: = sqrt(maxf(0.0, R * R - offset.length_squared() - y * y))
	cue_stick.transform = Transform3D(axis, origin + axis.z * (surface + 0.0904 + gap))
	cue_slope = tan(pitch)
	if spider: spider.hide()
	if blocked or debug_rest:
		_place_rest(balls, frame, origin, axis.z, gap + R * 0.96 + 0.030)

const REST_GROOVE_Y: = 0.1120
const REST_COMB_BOTTOM: = 0.1038
const REST_COMB_HALF: = 0.0385
const REST_COMB_THICK: = 0.0019
const REST_COMB_RADIUS: = 0.0096
const REST_COMB_BASE_Y: = 0.1216
const REST_COMB_CENTERS: = [-0.0235, 0.0, 0.0235]
const REST_REACH: = 0.150
const REST_HUB_Y: = 0.062
const REST_FOOT_X: = 0.0605
const REST_FOOT_Z: = 0.0310

func _rest_top(x: float) -> float:
	# 赛事实拍中的长臂蜘蛛架桥头是一片很薄的黄铜梳板，三道上开口圆弧槽托住球杆。
	var y: = REST_COMB_BASE_Y + 0.0034 * smoothstep(0.0360, REST_COMB_HALF, absf(x))
	for c in REST_COMB_CENTERS:
		var dx: float = x - float(c)
		if absf(dx) < REST_COMB_RADIUS:
			y = minf(y, REST_COMB_BASE_Y - REST_COMB_RADIUS + sqrt(maxf(0.0, REST_COMB_RADIUS * REST_COMB_RADIUS - dx * dx)))
	return y

func _rest_head_mesh() -> ArrayMesh:
	# 薄黄铜梳板：沿宽度方向放样，三槽开口，四边细倒角，厚度只有约 4 毫米。
	var rc: = 0.0009
	var d: = REST_COMB_THICK
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx: = 104
	var rings: Array = []
	for i in range(nx + 1):
		var x: = - REST_COMB_HALF + 2.0 * REST_COMB_HALF * float(i) / float(nx)
		var top: = _rest_top(x)
		var pr: Array = []
		var specs: = [
			[Vector2(d - rc, REST_COMB_BOTTOM + rc), - PI * 0.5, 0.0], 
			[Vector2(d - rc, top - rc), 0.0, PI * 0.5], 
			[Vector2( - d + rc, top - rc), PI * 0.5, PI], 
			[Vector2( - d + rc, REST_COMB_BOTTOM + rc), PI, PI * 1.5]
		]
		for ci in 4:
			var spec = specs[ci]
			for k in 5:
				if ci > 0 and k == 0: continue
				var a: float = lerpf(float(spec[1]), float(spec[2]), float(k) / 4.0)
				var c: Vector2 = spec[0]
				pr.append(Vector3(x, c.y + sin(a) * rc, c.x + cos(a) * rc))
		rings.append(pr)
	var count: int = (rings[0] as Array).size()
	for i in nx:
		var ra: Array = rings[i]
		var rb: Array = rings[i + 1]
		for j in count:
			var j2: = (j + 1) % count
			var a: Vector3 = ra[j]
			var b: Vector3 = ra[j2]
			var c: Vector3 = rb[j2]
			var dd: Vector3 = rb[j]
			st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
			st.add_vertex(a); st.add_vertex(dd); st.add_vertex(c)
	for xs in [-1.0, 1.0]:
		var ring_end: Array = rings[0] if xs < 0.0 else rings[nx]
		var center: = Vector3(float(xs) * REST_COMB_HALF, (REST_COMB_BOTTOM + REST_COMB_BASE_Y) * 0.5, 0.0)
		for j in count:
			var j2: = (j + 1) % count
			var p0: Vector3 = ring_end[j]
			var p1: Vector3 = ring_end[j2]
			if xs < 0.0:
				st.add_vertex(center); st.add_vertex(p0); st.add_vertex(p1)
			else:
				st.add_vertex(center); st.add_vertex(p1); st.add_vertex(p0)
	st.generate_normals()
	return st.commit()

func _rest_bezier(p0: Vector3, c0: Vector3, c1: Vector3, p1: Vector3, steps: int) -> Array:
	var pts: Array = []
	for k in range(steps + 1):
		var t: = float(k) / float(steps)
		var u: = 1.0 - t
		pts.append(p0 * (u * u * u) + c0 * (3.0 * u * u * t) + c1 * (3.0 * u * t * t) + p1 * (t * t * t))
	return pts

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

func _rest_tube(parent: Node3D, points: Array, radius_a: float, radius_b: float, mat: Material, sides: int = 12) -> MeshInstance3D:
	# 连续弯管：沿一条平滑路径扫掠圆截面，避免多段圆柱拼接出难看的接缝和黑环。
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	var n: int = points.size()
	var prev_n1: = Vector3.ZERO
	for i in n:
		var p: Vector3 = points[i]
		var t: Vector3
		if i == 0: t = ((points[1] as Vector3) - p).normalized()
		elif i == n - 1: t = (p - (points[i - 1] as Vector3)).normalized()
		else: t = ((points[i + 1] as Vector3) - (points[i - 1] as Vector3)).normalized()
		var n1: Vector3
		if i == 0:
			var ref: = Vector3(0.0, 0.0, 1.0)
			if absf(t.z) > 0.88:
				ref = Vector3(1.0, 0.0, 0.0)
			n1 = t.cross(ref).normalized()
		else:
			# 平行输运法线：避免弯管切向变化时参考轴突然翻转，导致管身出现扭结或缺口。
			n1 = prev_n1 - t * prev_n1.dot(t)
			if n1.length_squared() < 0.000001:
				n1 = t.cross(Vector3(1.0, 0.0, 0.0))
			n1 = n1.normalized()
		prev_n1 = n1
		var n2: = t.cross(n1).normalized()
		var r: = lerpf(radius_a, radius_b, float(i) / float(maxi(1, n - 1)))
		var pr: Array = []
		for k in sides:
			var a: = TAU * float(k) / float(sides)
			pr.append(p + (n1 * cos(a) + n2 * sin(a)) * r)
		rings.append(pr)
	for i in range(n - 1):
		var ra: Array = rings[i]
		var rb: Array = rings[i + 1]
		for k in sides:
			var k2: = (k + 1) % sides
			var a: Vector3 = ra[k]
			var b: Vector3 = ra[k2]
			var c: Vector3 = rb[k2]
			var dd: Vector3 = rb[k]
			st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
			st.add_vertex(a); st.add_vertex(c); st.add_vertex(dd)
	st.generate_normals()
	var node: = MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = mat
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

func _rest_block(parent: Node3D, at: Vector3, size: Vector3, mat: Material, axis: Vector3 = Vector3.UP) -> MeshInstance3D:
	var box: = BoxMesh.new()
	box.size = size
	var node: = MeshInstance3D.new()
	node.mesh = box
	node.material_override = mat
	var basis: = Basis.IDENTITY
	if axis.dot(Vector3.UP) < -0.999:
		basis = Basis(Vector3.RIGHT, PI)
	elif axis.dot(Vector3.UP) < 0.999:
		basis = Basis(Quaternion(Vector3.UP, axis.normalized()))
	node.transform = Transform3D(basis, at)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func _make_rest() -> void :
	spider = Node3D.new()
	spider.name = "SpiderRest"
	add_child(spider)
	# 按职业赛事转播中的黄铜 Extended Spider Rest 重做：
	# 细弯管四足、双珠节轴座、向前伸出的杏仁形双细臂、三槽薄梳板桥头，尾部插一根浅色腊木长杆。
	var brass: = _mat(Color("#d9b268"), 0.21)
	brass.metallic = 0.84
	brass.metallic_specular = 0.58
	brass.rim_enabled = true
	brass.rim = 0.07
	brass.rim_tint = 0.60
	brass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var brass_edge: = _mat(Color("#b78c4a"), 0.29)
	brass_edge.metallic = 0.86
	brass_edge.metallic_specular = 0.54
	var rubber: = _mat(Color("#0c0c0b"), 0.74)
	rubber.metallic_specular = 0.35

	# 1) 三槽薄梳板桥头，位于长臂最前端。
	var head: = MeshInstance3D.new()
	head.mesh = _rest_head_mesh()
	head.material_override = brass
	head.position = Vector3(0.0, 0.0, - REST_REACH)
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	spider.add_child(head)

	# 2) 双细臂：从分叉点轻轻向外鼓出，再上扬接到梳板下角。
	var arm_z: = - REST_REACH + REST_COMB_THICK + 0.0002
	for sx in [-1.0, 1.0]:
		var p0: = Vector3(float(sx) * 0.0045, 0.0760, -0.0320)
		var c0: = Vector3(float(sx) * 0.0150, 0.0830, -0.0610)
		var c1: = Vector3(float(sx) * 0.0460, 0.0960, -0.1080)
		var p1: = Vector3(float(sx) * 0.0335, 0.1092, arm_z)
		_rest_tube(spider, _rest_bezier(p0, c0, c1, p1, 28), 0.0029, 0.0025, brass, 14)
		_rest_sphere(spider, Vector3(float(sx) * 0.0335, 0.1092, arm_z + 0.0012), 0.0031, brass, 1.0, 16)
		_rest_sphere(spider, Vector3(float(sx) * 0.0335, 0.1092, arm_z - 0.0022), 0.0027, brass, 1.0, 14)

	# 3) 分叉点与上扬的短颈。
	_rest_sphere(spider, Vector3(0.0, 0.0760, -0.0320), 0.0046, brass, 1.0, 20)
	_rest_tube(spider, _rest_bezier(
		Vector3(0.0, REST_HUB_Y - 0.0010, -0.0235),
		Vector3(0.0, REST_HUB_Y + 0.0030, -0.0265),
		Vector3(0.0, 0.0690, -0.0290),
		Vector3(0.0, 0.0760, -0.0320), 10), 0.0034, 0.0031, brass, 14)

	# 4) 轴座：尾部黄铜套筒接腊木长杆（电视镜头里从手边伸向架杆的那根浅色杆）。
	_rest_rod(spider, Vector3(0.0, REST_HUB_Y, 0.0445), Vector3(0.0, REST_HUB_Y, -0.0015), 0.0084, 0.0080, brass, 28)
	_rest_rod(spider, Vector3(0.0, REST_HUB_Y, 0.0465), Vector3(0.0, REST_HUB_Y, 0.0415), 0.0091, 0.0091, brass_edge, 28)
	_rest_rod(spider, Vector3(0.0, REST_HUB_Y, 0.0210), Vector3(0.0, REST_HUB_Y, 0.0180), 0.0088, 0.0088, brass_edge, 28)
	_rest_rod(spider, Vector3(0.0, REST_HUB_Y, 0.0020), Vector3(0.0, REST_HUB_Y, -0.0030), 0.0089, 0.0084, brass_edge, 28)
	# 轴座前端的双珠节。
	_rest_sphere(spider, Vector3(0.0, REST_HUB_Y, -0.0070), 0.0067, brass, 1.0, 24)
	_rest_sphere(spider, Vector3(0.0, REST_HUB_Y, -0.0146), 0.0060, brass, 1.0, 24)
	_rest_sphere(spider, Vector3(0.0, REST_HUB_Y, -0.0206), 0.0052, brass, 1.0, 22)

	# 5) 四条细黄铜腿：从轴座成对拱起外撇、平滑弯向桌面，末端黑橡胶脚套。
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var fx: float = float(sx) * REST_FOOT_X
			var fz: float = float(sz) * REST_FOOT_Z
			var start: = Vector3(float(sx) * 0.0040, REST_HUB_Y, float(sz) * 0.0040)
			var leg_pts: Array = _rest_bezier(
				start,
				Vector3(float(sx) * 0.0300, REST_HUB_Y + 0.0360, float(sz) * 0.0100),
				Vector3(float(sx) * 0.0640, REST_HUB_Y + 0.0080, float(sz) * 0.0360),
				Vector3(fx, 0.0170, fz), 22)
			_rest_tube(spider, leg_pts, 0.0026, 0.0022, brass, 14)
			# 铜箍与黑色橡胶脚套（圆头，只比铜管略粗，不喧宾夺主）。
			_rest_rod(spider, Vector3(fx, 0.0200, fz), Vector3(fx, 0.0150, fz), 0.0031, 0.0030, brass_edge, 18)
			_rest_rod(spider, Vector3(fx, 0.0156, fz), Vector3(fx + float(sx) * 0.0006, 0.0046, fz + float(sz) * 0.0002), 0.0029, 0.0039, rubber, 20)
			_rest_sphere(spider, Vector3(fx + float(sx) * 0.0006, 0.0044, fz + float(sz) * 0.0002), 0.0040, rubber, 0.86, 20)

	# 6) 腊木架杆长杆。转播特写里，桥头后方有一根浅色长杆与球杆平行伸向球员手边。
	var pole_mat: = ShaderMaterial.new()
	pole_mat.shader = CUE_ASH
	pole_mat.set_shader_parameter("wood_light", Color(0.80, 0.69, 0.48))
	pole_mat.set_shader_parameter("wood_dark", Color(0.52, 0.39, 0.22))
	pole_mat.set_shader_parameter("streak_tint", Color(0.23, 0.15, 0.075))
	pole_mat.set_shader_parameter("streak_strength", 0.88)
	pole_mat.set_shader_parameter("fiber_frequency", 13.0)
	pole_mat.set_shader_parameter("roughness_low", 0.46)
	pole_mat.set_shader_parameter("roughness_high", 0.66)
	pole_mat.set_shader_parameter("sheen", 0.22)
	pole_mat.set_shader_parameter("splice_strength", 0.0)
	pole_mat.set_shader_parameter("grain_wobble", 1.25)
	pole_mat.set_shader_parameter("pore_strength", 0.42)
	var pole: = CylinderMesh.new()
	pole.top_radius = 0.0090
	pole.bottom_radius = 0.0066
	pole.height = 1.28
	pole.radial_segments = 28
	pole.rings = 18
	var pole_node: = MeshInstance3D.new()
	pole_node.mesh = pole
	pole_node.material_override = pole_mat
	pole_node.rotation.x = PI * 0.5
	pole_node.position = Vector3(0.0, REST_HUB_Y, 0.0420 + 0.6400)
	pole_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	spider.add_child(pole_node)

func _rest_clear(balls: Array[Table.Ball], center: Vector2, frame: Basis, yaw: float, spread: float) -> bool:
	var turn: = Basis(Vector3.UP, yaw)
	var checks: Array = []
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			checks.append([Vector3(float(sx) * REST_FOOT_X * spread, 0.0, float(sz) * REST_FOOT_Z * spread), 0.030])
			checks.append([Vector3(float(sx) * 0.042 * spread, 0.030, float(sz) * 0.022 * spread), 0.027])
	checks.append([Vector3.ZERO, 0.024])
	for sx in [-1.0, 1.0]:
		checks.append([Vector3(float(sx) * 0.032 * spread, 0.0, - REST_REACH * spread), 0.030])
	for item in checks:
		var p: Vector3 = frame * (turn * (item[0] as Vector3))
		var foot: = Vector2(center.x + p.x, center.y + p.z)
		if absf(foot.x) > Table.HALF_LENGTH - 0.022 or absf(foot.y) > Table.HALF_WIDTH - 0.022:
			return false
		for ball in balls:
			if ball.sunk or ball.falling >= 0.0: continue
			if ball.location.distance_squared_to(foot) < float(item[1]) * float(item[1]):
				return false
	return true

func _place_rest(balls: Array[Table.Ball], frame: Basis, origin: Vector3, shaft: Vector3, min_comb: float = 0.0) -> void :
	if not spider: _make_rest()
	for distance in [0.205, 0.240, 0.275, 0.315, 0.360, 0.420, 0.490, 0.570]:
		# 桥头必须落在皮头后方，任何力度下球杆杆身都真的压在梳槽里。
		if float(distance) < min_comb: continue
		var comb_at: = origin + shaft * float(distance)
		for yaw in [0.0, 0.24, -0.24, 0.46, -0.46]:
			for spread in [1.0, 1.16, 0.86]:
				# 偏转让位时围绕梳槽接触点旋转：桥头中心始终留在球杆线上，只是后面的轴座和长杆稍稍让开。
				var turn: = Basis(Vector3.UP, float(yaw))
				var back: = frame * (turn * Vector3(0.0, 0.0, REST_REACH * float(spread)))
				var center: = Vector2(comb_at.x + back.x, comb_at.z + back.z)
				if not _rest_clear(balls, center, frame, float(yaw), float(spread)):
					continue
				var sy: = clampf((comb_at.y - 0.0067) / REST_GROOVE_Y, 0.60, 1.35)
				var basis: = frame * turn * Basis.from_scale(Vector3(float(spread), sy, float(spread)))
				var anchor: = _on_table(Vector2(comb_at.x, comb_at.z), 0.0) - basis * Vector3(0.0, 0.0, - REST_REACH)
				spider.transform = Transform3D(basis, anchor)
				spider.show()
				return
	spider.hide()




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
