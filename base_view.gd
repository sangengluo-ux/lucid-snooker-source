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
	ash.set_shader_parameter("wood_light", Color(0.87, 0.77, 0.61))
	ash.set_shader_parameter("wood_dark", Color(0.53, 0.39, 0.26))
	ash.set_shader_parameter("streak_tint", Color(0.27, 0.18, 0.1))
	ash.set_shader_parameter("streak_strength", 0.95)
	ash.set_shader_parameter("fiber_frequency", 12.0)
	ash.set_shader_parameter("roughness_low", 0.28)
	ash.set_shader_parameter("roughness_high", 0.5)
	ash.set_shader_parameter("sheen", 0.44)
	var ebony: = ShaderMaterial.new()
	ebony.shader = CUE_ASH
	ebony.set_shader_parameter("wood_light", Color(0.21, 0.17, 0.15))
	ebony.set_shader_parameter("wood_dark", Color(0.1, 0.08, 0.07))
	ebony.set_shader_parameter("streak_tint", Color(0.04, 0.03, 0.03))
	ebony.set_shader_parameter("streak_strength", 0.7)
	ebony.set_shader_parameter("fiber_frequency", 22.0)
	ebony.set_shader_parameter("roughness_low", 0.17)
	ebony.set_shader_parameter("roughness_high", 0.33)
	ebony.set_shader_parameter("sheen", 0.6)
	var brass: = _mat(Color("#e3c589"), 0.19)
	brass.metallic = 0.55
	brass.metallic_specular = 0.72
	var brass_dark: = _mat(Color("#b08b46"), 0.3)
	brass_dark.metallic = 0.5
	brass_dark.metallic_specular = 0.66
	var wrap: = _mat(Color("#2a2b2e"), 0.82)
	var bumper: = _mat(Color("#131313"), 0.52)
	tip_material = _mat(Color("#455055"), 0.86)

	_cue_section(-0.0855, 0.0055, 0.0047, 0.0045, tip_material)
	var nose: = SphereMesh.new()
	nose.radius = 0.0045
	nose.height = 0.009
	nose.radial_segments = 24
	nose.rings = 12
	var nose_node: = _mesh(cue_stick, Vector3(0, 0, -0.0885), nose, tip_material)
	nose_node.rotation.x = PI / 2.0
	nose_node.scale = Vector3(1.0, 0.4, 1.0)

	_cue_section(-0.078, 0.011, 0.0048, 0.00476, brass)

	_cue_section(0.4015, 0.949, 0.0108, 0.00476, ash)

	_cue_section(0.8795, 0.007, 0.0113, 0.0113, brass)

	_cue_section(1.1258, 0.485, 0.0148, 0.0113, ebony)

	_cue_section(1.115, 0.3, 0.01432, 0.01216, wrap)
	_cue_section(0.9665, 0.0022, 0.01222, 0.01222, brass_dark)
	_cue_section(1.2635, 0.0022, 0.0144, 0.0144, brass_dark)

	_cue_section(1.3725, 0.009, 0.01492, 0.01488, brass_dark)
	_cue_section(1.38, 0.006, 0.0143, 0.013, bumper)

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
	var dry: = Color("#5a7a86")
	var wet: = Color("#59a3d4")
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
		_place_rest(balls, frame, origin, axis.z)

func _make_rest() -> void :
	spider = Node3D.new()
	spider.name = "SpiderRest"
	add_child(spider)
	var metal: = _mat(Color("#b18c48"), 0.34)
	metal.metallic = 0.52
	metal.metallic_specular = 0.62
	var rubber: = _mat(Color("#242019"), 0.55)
	var maple: = ShaderMaterial.new()
	maple.shader = CUE_ASH
	maple.set_shader_parameter("wood_light", Color(0.79, 0.57, 0.34))
	maple.set_shader_parameter("wood_dark", Color(0.58, 0.38, 0.21))
	maple.set_shader_parameter("streak_tint", Color(0.31, 0.18, 0.1))
	maple.set_shader_parameter("streak_strength", 0.6)
	maple.set_shader_parameter("fiber_frequency", 11.0)
	maple.set_shader_parameter("roughness_low", 0.3)
	maple.set_shader_parameter("roughness_high", 0.46)
	maple.set_shader_parameter("sheen", 0.38)
	for i in 19:
		var mat: Material = maple if i == 18 else (rubber if i in [0, 8, 9, 17] else metal)
		var shape: Mesh
		if i in [0, 9]:

			var pad: = SphereMesh.new()
			pad.radius = 1.0
			pad.height = 2.0
			pad.radial_segments = 20
			pad.rings = 10
			shape = pad
		else:
			var rod: = CylinderMesh.new()
			rod.radial_segments = 20
			rod.top_radius = 1.0
			rod.bottom_radius = 1.0
			rod.height = 1.0
			shape = rod
		rest_parts.append(_mesh(spider, Vector3.ZERO, shape, mat))

	var boss: = CylinderMesh.new()
	boss.radial_segments = 24
	boss.top_radius = 1.0
	boss.bottom_radius = 1.0
	boss.height = 1.0
	rest_parts.append(_mesh(spider, Vector3.ZERO, boss, metal))

	for i in 3:
		var cap: = SphereMesh.new()
		cap.radius = 1.0
		cap.height = 2.0
		cap.radial_segments = 20
		cap.rings = 10
		rest_parts.append(_mesh(spider, Vector3.ZERO, cap, rubber if i < 2 else maple))

	# 架杆是细小辅助模型，关闭逐零件阴影通道，避免出现瞬间增加大量 shadow draw call。
	for part in rest_parts:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _cap(i: int, at: Vector3, r: float) -> void :
	rest_parts[i].visible = true
	rest_parts[i].transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * r), at)

func _bar(i: int, a: Vector3, b: Vector3, r: float) -> void :
	var up: = (b - a).normalized()
	var right: = up.cross(Vector3.FORWARD).normalized()
	var basis: = Basis(right, up, right.cross(up))
	rest_parts[i].transform = Transform3D(basis.scaled_local(Vector3(r, a.distance_to(b) + 0.001, r)), (a + b) * 0.5)

func _place_rest(balls: Array[Table.Ball], frame: Basis, origin: Vector3, shaft: Vector3) -> void :
	if not spider: _make_rest()

	var psi: = 0.46
	var fx: = cos(psi)
	var fz: = sin(psi)

	for distance in [0.315, 0.35, 0.39, 0.44, 0.49, 0.55]:
		var seat: = origin + shaft * float(distance)
		var center: = Vector2(seat.x, seat.z)
		var lat_w: = Vector2(frame.x.x, frame.x.z)
		var back_w: = Vector2(frame.z.x, frame.z.z)
		for span in [0.063, 0.085, 0.111, 0.145]:
			var width: = float(span)
			var clear: = true
			for sign_x in [-1.0, 1.0]:
				var foot: = center + lat_w * (fx * width * float(sign_x)) + back_w * (fz * width * float(sign_x))
				if absf(foot.x) > Table.HALF_LENGTH - 0.022 or absf(foot.y) > Table.HALF_WIDTH - 0.022:
					clear = false
					break
				for ball in balls:
					if not ball.sunk and ball.location.distance_squared_to(foot) < 0.039 * 0.039:
						clear = false
						break
			if not clear: continue
			spider.transform = Transform3D(frame, _on_table(center, 0))
			spider.show()
			var h: = seat.y - 0.015
			var apex: = Vector3(0, h, 0)
			var butt: = Vector3( - 0.245, h + 0.105, 1.23)

			var axis: = (butt - apex).normalized()
			var lat: = Vector3.UP.cross(axis)
			if lat.length_squared() < 1e-06: lat = Vector3.RIGHT
			lat = lat.normalized()
			var vup: = (Vector3.UP - axis * axis.dot(Vector3.UP)).normalized()

			rest_parts[19].visible = true
			_bar(19, apex - axis * 0.01, apex + axis * 0.01, 0.0146)
			for j in 2:
				var s: = -1.0 if j == 0 else 1.0
				var foot_local: = Vector3(fx, 0.0, fz) * width * s
				var edge: = apex + lat * (s * 0.013) - vup * 0.0075 + axis * 0.001
				var ctrl: = (foot_local + edge) * 0.5 + lat * (s * 0.012) + Vector3(0, 0.016, 0)
				ctrl.y = minf(ctrl.y, apex.y - 0.004)
				var prev: = foot_local + Vector3(0, 0.0035, 0)
				for k in 5:
					var u: = float(k + 1) / 5.0
					var p: = foot_local * ((1.0 - u) * (1.0 - u)) + ctrl * (2.0 * (1.0 - u) * u) + edge * (u * u)
					_bar(j * 9 + k + 1, prev, p, 0.0034)
					prev = p
				_bar(j * 9, foot_local + Vector3(0, 0.0012, 0), foot_local + Vector3(0, 0.0056, 0), 0.0056)

				_bar(j * 9 + 8, apex + lat * (s * 0.006) + vup * 0.009 + axis * 0.001, apex + lat * (s * 0.026) + vup * 0.0175 + axis * 0.001, 0.0042)

				_cap(20 + j, apex + lat * (s * 0.026) + vup * 0.0175 + axis * 0.001, 0.005)
				rest_parts[j * 9 + 6].visible = false
				rest_parts[j * 9 + 7].visible = false
			rest_parts[15].visible = false

			rest_parts[6].visible = true
			_bar(6, apex + axis * 0.011, apex + axis * 0.026, 0.0108)
			_bar(18, apex - axis * 0.004, butt, 0.008)
			_cap(22, butt, 0.0082)
			return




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
