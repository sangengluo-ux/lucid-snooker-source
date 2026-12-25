extends Node3D

const EventType: = preload("res://event_type.gd")

const FLOOR_Y: = -0.818
const TV_CAMERA: = preload("res://assets/broadcast_camera.glb")

func _ready() -> void :
	var floor_mat: = _material("#000000", 1.0)
	floor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_box(Vector3(0, FLOOR_Y - 0.079, 0), Vector3(20, 0.15, 22), floor_mat)
	var rim: = [Vector2(-2.23, -5.18), Vector2(2.23, -5.18), Vector2(3.8, -3.61), Vector2(3.8, 3.61), Vector2(2.23, 5.18), Vector2(-2.23, 5.18), Vector2(-3.8, 3.61), Vector2(-3.8, -3.61)]
	var roof: = QuadMesh.new()
	roof.size = Vector2(20, 22)
	var sky: = _panel("StarCeiling", roof, _print("sky.jpg", Color.WHITE))
	sky.rotation.x = PI * 0.5
	sky.position.y = FLOOR_Y + RUN - 0.004

	var backing: = SphereMesh.new()
	backing.radius = 35.0
	backing.height = 70.0
	var outer_mat: = floor_mat.duplicate() as StandardMaterial3D
	outer_mat.cull_mode = BaseMaterial3D.CULL_FRONT
	_panel("OuterDark", backing, outer_mat)
	add_to_group("lucid_venue")
	_carpet(rim)
	_perimeter(rim)
	_seating()
	_cup()
	_place_tv_cameras()
	_build_audience()
	_build_stage_display()
	for side: float in [-1.0, 1.0]:
		var ambience: = OmniLight3D.new()
		ambience.position = Vector3(0.8, 1.7, side * 3.96)
		ambience.light_color = Color("#d89a5a")
		ambience.light_energy = 0.16
		ambience.omni_range = 5.2
		add_child(ambience)

	var stands: = Node3D.new()
	stands.name = "TournamentBowl"
	add_child(stands)
	for part in get_children():
		if part != stands: part.reparent(stands, false)
	stands.rotation.y = - PI / 2
	_build_lamp()
	for piece in get_children():
		if piece is GeometryInstance3D and piece.layers == 2:
			_fixture.append(piece)

var _fixture: Array[GeometryInstance3D] = []
var _faded: = false
func _clear_sightline():
	var cam: = get_viewport().get_camera_3d()
	if not cam or not cam.get_cull_mask_value(2): return
	var eye: = cam.global_position
	var t: = 1.36 / maxf(eye.y, 1.36)
	var fade: = eye.y > 1.36 and absf(eye.z * t) < 0.42 + 0.96 * (1.0 - t) and absf(eye.x * t) < 1.6 + 1.88 * (1.0 - t)
	if fade == _faded: return
	_faded = fade
	for piece in _fixture:
		if piece is Label3D:
			piece.modulate.a = 0.12 if fade else 1.0
		elif piece is MeshInstance3D:
			var paint: = piece.material_override as StandardMaterial3D
			paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if fade else BaseMaterial3D.TRANSPARENCY_DISABLED
			paint.albedo_color.a = 0.035 if fade else 1.0

func _place_tv_cameras() -> void :

	for side in [1]:
		var rig: = TV_CAMERA.instantiate() as Node3D
		rig.name = "BroadcastBaulk" if side < 0 else "BroadcastBlack"
		add_child(rig)
		rig.position = Vector3(0, FLOOR_Y, -4.85)
		rig.rotation.y = atan2( - rig.position.x, - rig.position.z)
		rig.scale = Vector3.ONE * 1.17

const VENUE: = "res://media/venue/"
const RUN: = 4.25


func _print(file: String, tint: Color) -> StandardMaterial3D:
	var texture: = load(VENUE + file) as Texture2D
	if texture == null:
		push_error("Missing venue image: " + file)
		return _material("#100b14", 0.6)
	var mat: = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = texture
	mat.albedo_color = tint
	mat.texture_repeat = false
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat

func _panel(label: String, geometry: Mesh, mat: Material) -> MeshInstance3D:
	var node: = MeshInstance3D.new()
	node.name = label
	node.mesh = geometry
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

var posters: Array[Texture2D] = []
var walls: Array[ShaderMaterial] = []
var elapsed: = 0.0
var slide: = 0
func restart_boards() -> void :
	elapsed = 0.0
	slide = 0
	for mat in walls:
		mat.set_shader_parameter("prior", posters[0])
		mat.set_shader_parameter("poster", posters[0])

func _process(delta: float) -> void :
	_clear_sightline()
	elapsed += delta
	if elapsed >= (20.0 if slide == 0 else 12.0):
		elapsed = 0.0
		slide = (slide + 1) % posters.size()
		for mat in walls:
			mat.set_shader_parameter("prior", posters[posmod(slide - 1, posters.size())])
			mat.set_shader_parameter("poster", posters[slide])
	if elapsed - delta < 2.0:
		for mat in walls:
			mat.set_shader_parameter("blend", smoothstep(0.0, 2.0, elapsed))

func _perimeter(rim: Array) -> void :
	for key in ["Home", "A", "B", "C"]:
		posters.append(_print(key + (".jpg" if key in ["B"] else ".png"), Color.WHITE).albedo_texture)
	var led: = Shader.new()
	led.code = "\r\nshader_type spatial;\r\nrender_mode unshaded, fog_disabled, cull_disabled;\r\nuniform sampler2D prior : source_color, filter_linear_mipmap_anisotropic, repeat_disable;\r\nuniform sampler2D poster : source_color, filter_linear_mipmap_anisotropic, repeat_disable;\r\nuniform float span;\r\nuniform vec2 portion;\r\nuniform float blend = 1.;\r\nvec3 screen_image(sampler2D tex, vec2 coords){\r\n\tvec2 dims=vec2(textureSize(tex,0));\r\n\tfloat aspect=dims.x/dims.y;\r\n\tfloat count=max(1.,round(span/aspect));\r\n\tvec2 scale=vec2(count,1.);\r\n\tvec2 p=vec2(fract(coords.x*count),coords.y);\r\n\treturn textureGrad(tex,p,dFdx(coords)*scale,dFdy(coords)*scale).rgb;\r\n}\r\nvoid fragment(){\r\n\tfloat along=portion.x+UV.x*portion.y;\r\n\tvec2 st=vec2(FRONT_FACING?along:1.-along,UV.y);\r\n\tvec3 c=mix(screen_image(prior,st),screen_image(poster,st),blend);\r\n\tc=pow(max(c,vec3(0.)),vec3(1.40));\r\n\tc=mix(vec3(dot(c,vec3(.299,.587,.114))),c,1.28)*.60;\r\n\tc*=vec3(.93,.96,1.05)*(.955+.045*sin(UV.y*620.));\r\n\tfloat edge=min(UV.y,1.-UV.y);\r\n\tc=mix(vec3(.02,.025,.045),c,smoothstep(.019,.022,edge));\r\n\tfloat d=abs(edge-.024);\r\n\tfloat aa=max(.001,fwidth(edge)*.6);\r\n\tALBEDO=mix(c+vec3(.018,.12,.42)*exp(-d*42.),vec3(.34,.64,.96),1.-smoothstep(.009-aa,.009+aa,d));\r\n}\r\n"


























	var runs: Array = []
	for i in [0, 2, 3, 4, 5, 6]:
		runs.append([rim[i], rim[(i + 1) % 8]])
	for side in [-1.0, 1.0]:
		runs.append([Vector2(side * 2.23, -5.18), Vector2(side * 3.18, -5.67)])
		runs.append([Vector2(side * 4.17, -4.68), Vector2(side * 3.8, -3.61)])

		runs.append([Vector2(side * 3.18, -5.67), Vector2(side * 4.155, -6.645)])
		runs.append([Vector2(side * 5.145, -5.655), Vector2(side * 4.17, -4.68)])
	for i in runs.size():
		var a: Vector2 = runs[i][0]
		var b: Vector2 = runs[i][1]
		var mid = (a + b) * 0.5
		var width = a.distance_to(b)
		var mat: = ShaderMaterial.new()
		mat.shader = led
		mat.set_shader_parameter("poster", posters[0])
		mat.set_shader_parameter("prior", posters[0])
		var extent: float = width
		var start: = 0.0
		if i >= 6:
			var k: = (i - 6) % 4
			var pair: Array = runs[i + 2 if k < 2 else i - 2]
			var other: float = pair[0].distance_to(pair[1])
			extent += other
			if k == 1 or k == 2: start = other
		mat.set_shader_parameter("portion", Vector2(start / extent, width / extent))
		mat.set_shader_parameter("span", extent / 0.94)
		walls.append(mat)
		var quad: = QuadMesh.new()
		quad.size = Vector2(width + 0.003, 0.94)
		var face = _panel("Board" + str(i), quad, mat)
		face.position = Vector3(mid.x, FLOOR_Y + 0.47, mid.y)
		face.rotation.y = - (b - a).angle()

func _cup() -> void :
	var f: = FileAccess.open("res://media/cup.bin", FileAccess.READ)
	if not f: return
	var shader: = preload("res://trophy.gdshader")
	while f.get_position() < f.get_length():
		var key: = f.get_32()
		var n: = f.get_32()
		var num: = f.get_32()
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
		arr[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
		arr[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
		arr[Mesh.ARRAY_INDEX] = f.get_buffer(num * 4).to_int32_array()
		var geo: = ArrayMesh.new()
		geo.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mat: = ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("k", key)
		mat.set_shader_parameter("mark", posters[0])
		_panel("Cup" + str(key), geo, mat).position = Vector3(0, 0.007, 6.82)

func _ring(depth: float) -> PackedVector3Array:
	var x: = 4.5 + depth
	var z: = 6.0 + depth
	var cut: = 1.65 + (2.0 - sqrt(2.0)) * depth
	var y: = FLOOR_Y + depth
	return PackedVector3Array([
		Vector3( - x + cut, y, - z), Vector3(x - cut, y, - z), 
		Vector3(x, y, - z + cut), Vector3(x, y, z - cut), 
		Vector3(x - cut, y, z), Vector3( - x + cut, y, z), 
		Vector3( - x, y, z - cut), Vector3( - x, y, - z + cut)])

func _corner_print() -> ShaderMaterial:


	var shader: = Shader.new()
	shader.code = "\r\nshader_type spatial;\r\nrender_mode unshaded, cull_back;\r\nuniform sampler2D center_bank : source_color, filter_linear_mipmap_anisotropic, repeat_disable;\r\nuniform sampler2D wings : source_color, filter_linear_mipmap_anisotropic, repeat_disable;\r\nvoid fragment(){\r\n\tfloat h=1.0-UV.y;\r\n\tfloat span=(613.0/2048.0)*(7.1+3.52*h)/(2.333+3.52*h);\r\n\tfloat local=(UV.x-.5)/span;\r\n\tvec3 original=texture(center_bank,vec2(local+.5,UV.y)).rgb;\r\n\tfloat v=UV.y<.65 ? UV.y*.57/.65 : (UV.y<.955 ? .57+(UV.y-.65)*.27/.305 : .84+(UV.y-.955)*.16/.045);\r\n\tvec3 extra=texture(wings,vec2(.5+local*.445,v)).rgb;\r\n\tALBEDO=mix(original,extra,smoothstep(.463,.5,abs(local)));\r\n}\r\n"














	var mat: = ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("center_bank", _print("10-short.jpg", Color.WHITE).albedo_texture)
	mat.set_shader_parameter("wings", _print("corner.png", Color.WHITE).albedo_texture)
	return mat

const AUD_ROWS: = 10
const AUD_FIRST_DEPTH: = 0.04
const AUD_ROW_DEPTH: = 0.42
const AUD_BASE_H: = 0.13
const AUD_RISER: = 0.285
const AUD_SEAT_PITCH: = 0.54
const AUD_SEAT_DEPTH: = 0.23
var crowd_mats: Array[ShaderMaterial] = []

func _ring_pt(i: int, d: float) -> Vector2:
	# 与 _ring(d) 同一套八边形碗形外扩规则，只返回平面坐标，便于逐排生成看台台阶。
	var x: = 4.5 + d
	var z: = 6.0 + d
	var cut: = 1.65 + (2.0 - sqrt(2.0)) * d
	match i:
		0: return Vector2( - x + cut, - z)
		1: return Vector2(x - cut, - z)
		2: return Vector2(x, - z + cut)
		3: return Vector2(x, z - cut)
		4: return Vector2(x - cut, z)
		5: return Vector2( - x + cut, z)
		6: return Vector2( - x, z - cut)
		_: return Vector2( - x, - z + cut)

func _aud_inward(a: Vector2, b: Vector2) -> Vector2:
	var tangent: = (b - a).normalized()
	var inward: = Vector2( - tangent.y, tangent.x)
	if inward.dot( - (a + b) * 0.5) < 0.0:
		inward = - inward
	return inward

func _aud_aisles(i: int) -> Array:
	if i == 2 or i == 6:
		return [0.29, 0.71]
	if i == 0 or i == 4:
		return [0.5]
	return []

func _aud_row_y(r: int) -> float:
	return FLOOR_Y + AUD_BASE_H + float(r) * AUD_RISER

func _st_quad_col(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, normal: Vector3, color: Color) -> void :
	st.set_color(color)
	st.set_normal(normal)
	for p in [p0, p1, p2, p0, p2, p3]:
		st.add_vertex(p)

func _st_tube(st: SurfaceTool, a: Vector3, b: Vector3, radius: float, color: Color, sides: int = 6) -> void :
	var axis: = (b - a)
	if axis.length_squared() < 1e-8:
		return
	var dir: = axis.normalized()
	var side: = dir.cross(Vector3.UP)
	if side.length_squared() < 0.001:
		side = dir.cross(Vector3.RIGHT)
	side = side.normalized()
	var other: = dir.cross(side).normalized()
	var prev_a: = Vector3.ZERO
	var prev_b: = Vector3.ZERO
	var prev_n: = Vector3.ZERO
	for k in sides + 1:
		var ang: = TAU * float(k % sides) / float(sides)
		var n: = side * cos(ang) + other * sin(ang)
		var pa: = a + n * radius
		var pb: = b + n * radius
		if k > 0:
			_st_quad_col(st, prev_a, pa, pb, prev_b, (n + prev_n).normalized(), color)
		prev_a = pa
		prev_b = pb
		prev_n = n

func _crowd_shader() -> Shader:
	var shader: = Shader.new()
	shader.code = "\r\nshader_type spatial;\r\nrender_mode cull_disabled;\r\nuniform float excite = 0.0;\r\nuniform float bob_scale = 1.0;\r\nuniform float glow = 0.12;\r\nuniform float surface_rough = 0.86;\r\nuniform float specular_amount = 0.22;\r\nvarying vec3 tint;\r\nvarying vec3 local_pos;\r\nvoid vertex(){\r\n\ttint = COLOR.rgb;\r\n\tlocal_pos = VERTEX;\r\n\tif(bob_scale > 0.001){\r\n\t\tvec3 wp = MODEL_MATRIX[3].xyz;\r\n\t\tfloat phase = fract(sin(dot(wp.xz, vec2(12.9898, 78.233))) * 43758.5453) * 6.28318;\r\n\t\tfloat breathe = sin(TIME * 1.15 + phase) * 0.0011;\r\n\t\tfloat clap = pow(max(0.0, sin(TIME * (3.2 + 1.7 * fract(phase * 1.7)) + phase * 3.0)), 2.0);\r\n\t\tVERTEX.y += (breathe + clap * excite * 0.020) * bob_scale;\r\n\t}\r\n}\r\nvoid fragment(){\r\n\tfloat facing = clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0);\r\n\tfloat weave = 0.955 + 0.045 * sin(local_pos.y * 135.0 + local_pos.x * 95.0 + local_pos.z * 85.0) * sin(local_pos.x * 70.0 - local_pos.z * 110.0);\r\n\tvec3 c = tint * weave * (0.88 + 0.12 * facing);\r\n\tALBEDO = c;\r\n\tEMISSION = c * glow * (0.55 + 0.45 * facing);\r\n\tROUGHNESS = surface_rough;\r\n\tSPECULAR = specular_amount;\r\n}\r\n"
	return shader

func _crowd_mat(shader: Shader, glow: float, rough: float, specular: float, bob: float = 1.0) -> ShaderMaterial:
	var mat: = ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("glow", glow)
	mat.set_shader_parameter("surface_rough", rough)
	mat.set_shader_parameter("specular_amount", specular)
	mat.set_shader_parameter("bob_scale", bob)
	crowd_mats.append(mat)
	return mat

func set_crowd_excite(value: float) -> void :
	for mat in crowd_mats:
		mat.set_shader_parameter("excite", clampf(value, 0.0, 1.6))

func _build_audience() -> void :
	# 真正的立体观众席：十排阶梯看台 + 实体靠背座椅 + 穿不同时装的观众，
	# 取代以前把观众照片直接贴在斜面上的做法。
	crowd_mats.clear()
	var rng: = RandomNumberGenerator.new()
	rng.seed = 20261225
	var audience: = Node3D.new()
	audience.name = "Audience3D"
	add_child(audience)
	var shell: = SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trims: = SurfaceTool.new()
	trims.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rails: = SurfaceTool.new()
	rails.begin(Mesh.PRIMITIVE_TRIANGLES)

	var deck_color: = Color("#1d2848")
	var riser_color: = Color("#0c1224")
	var aisle_color: = Color("#3a5088")
	var rear_color: = Color("#080d1c")
	var trim_color: = Color("#a9b6d8")
	var rail_color: = Color("#8e9bb4")
	var top_y: = _aud_row_y(AUD_ROWS - 1)
	var roof_y: = FLOOR_Y + RUN

	for i in 8:
		var j: = (i + 1) % 8
		var aisles: = _aud_aisles(i)
		# 前排矮挡板 + 黄铜压边
		var f0: = _ring_pt(i, 0.0)
		var f1: = _ring_pt(j, 0.0)
		var f0d: = _ring_pt(i, AUD_FIRST_DEPTH)
		var f1d: = _ring_pt(j, AUD_FIRST_DEPTH)
		var front_in: = _aud_inward(f0, f1)
		var front_top: = _aud_row_y(0) + 0.03
		var n_front: = Vector3(front_in.x, 0.0, front_in.y)
		_st_quad_col(shell, Vector3(f0.x, FLOOR_Y, f0.y), Vector3(f1.x, FLOOR_Y, f1.y), Vector3(f1.x, front_top, f1.y), Vector3(f0.x, front_top, f0.y), n_front, Color("#0b1730"))
		# 顶端最前排的台面也铺出来（挡板到第一排前沿之间）
		_st_quad_col(shell, Vector3(f0d.x, _aud_row_y(0), f0d.y), Vector3(f1d.x, _aud_row_y(0), f1d.y), Vector3(f1.x, _aud_row_y(0), f1.y), Vector3(f0.x, _aud_row_y(0), f0.y), Vector3.UP, Color("#141c35"))
		_st_quad_col(trims, Vector3(f0.x, front_top + 0.004, f0.y), Vector3(f1.x, front_top + 0.004, f1.y), Vector3(f1.x, front_top + 0.024, f1.y), Vector3(f0.x, front_top + 0.024, f0.y), n_front, trim_color)

		for r in AUD_ROWS:
			var ds: = AUD_FIRST_DEPTH + float(r) * AUD_ROW_DEPTH
			var de: = minf(ds + AUD_ROW_DEPTH, RUN)
			var y: = _aud_row_y(r)
			var prev_y: = FLOOR_Y if r == 0 else _aud_row_y(r - 1)
			var a0: = _ring_pt(i, ds)
			var b0: = _ring_pt(j, ds)
			var a1: = _ring_pt(i, de)
			var b1: = _ring_pt(j, de)
			var inward: = _aud_inward(a0, b0)
			var n_in: = Vector3(inward.x, 0.0, inward.y)
			# 立面与踏步
			_st_quad_col(shell, Vector3(a0.x, prev_y, a0.y), Vector3(b0.x, prev_y, b0.y), Vector3(b0.x, y, b0.y), Vector3(a0.x, y, a0.y), n_in, riser_color)
			_st_quad_col(shell, Vector3(a0.x, y, a0.y), Vector3(b0.x, y, b0.y), Vector3(b1.x, y, b1.y), Vector3(a1.x, y, a1.y), Vector3.UP, deck_color)
			# 台阶前沿的细金属压条 / LED 台阶灯
			var na: = _ring_pt(i, ds + 0.010)
			var nb: = _ring_pt(j, ds + 0.010)
			var ma: = _ring_pt(i, ds + 0.034)
			var mb: = _ring_pt(j, ds + 0.034)
			_st_quad_col(trims, Vector3(na.x, y + 0.003, na.y), Vector3(nb.x, y + 0.003, nb.y), Vector3(mb.x, y + 0.003, mb.y), Vector3(ma.x, y + 0.003, ma.y), Vector3.UP, trim_color)
			# 过道：在踏步上铺一条稍亮的防滑通道，并配扶手
			var dc: = ds + AUD_SEAT_DEPTH
			var ac: = _ring_pt(i, dc)
			var bc: = _ring_pt(j, dc)
			var width_c: = ac.distance_to(bc)
			for u_center: float in aisles:
				var hu: = 0.48 / maxf(width_c, 0.2)
				var t1: = clampf(u_center - hu, 0.02, 0.98)
				var t2: = clampf(u_center + hu, 0.02, 0.98)
				var s0: = _ring_pt(i, ds + 0.012).lerp(_ring_pt(j, ds + 0.012), t1)
				var s1: = _ring_pt(i, ds + 0.012).lerp(_ring_pt(j, ds + 0.012), t2)
				var s2: = _ring_pt(i, de - 0.012).lerp(_ring_pt(j, de - 0.012), t2)
				var s3: = _ring_pt(i, de - 0.012).lerp(_ring_pt(j, de - 0.012), t1)
				_st_quad_col(shell, Vector3(s0.x, y + 0.0015, s0.y), Vector3(s1.x, y + 0.0015, s1.y), Vector3(s2.x, y + 0.0015, s2.y), Vector3(s3.x, y + 0.0015, s3.y), Vector3.UP, aisle_color)
		# 后墙：从最高一排坐席背后一直到顶棚，补上旧照片墙拆掉后的空洞
		var wa: = _ring_pt(i, RUN)
		var wb: = _ring_pt(j, RUN)
		var w_in: = _aud_inward(wa, wb)
		var n_wall: = Vector3(w_in.x, 0.0, w_in.y)
		_st_quad_col(shell, Vector3(wa.x, top_y, wa.y), Vector3(wb.x, top_y, wb.y), Vector3(wb.x, roof_y, wb.y), Vector3(wa.x, roof_y, wa.y), n_wall, rear_color)
		# 后墙竖向吸音格栅，避免看台顶部是一整块死黑蓝墙
		var wall_width: = wa.distance_to(wb)
		var slat_count: = maxi(3, int(wall_width / 1.15))
		for sl in range(1, slat_count):
			var su: = float(sl) / float(slat_count)
			var shu: = 0.075 / maxf(wall_width, 0.5)
			var sa: = wa.lerp(wb, clampf(su - shu, 0.01, 0.99))
			var sb: = wa.lerp(wb, clampf(su + shu, 0.01, 0.99))
			_st_quad_col(shell, Vector3(sa.x, top_y + 0.04, sa.y), Vector3(sb.x, top_y + 0.04, sb.y), Vector3(sb.x, roof_y - 0.16, sb.y), Vector3(sa.x, roof_y - 0.16, sa.y), n_wall, Color("#16223f"))
		# 后墙顶部的暖色线性灯槽，给上层看台一点轮廓光
		var wa2: = _ring_pt(i, RUN - 0.06)
		var wb2: = _ring_pt(j, RUN - 0.06)
		_st_quad_col(trims, Vector3(wa2.x, roof_y - 0.17, wa2.y), Vector3(wb2.x, roof_y - 0.17, wb2.y), Vector3(wb2.x, roof_y - 0.10, wb2.y), Vector3(wa2.x, roof_y - 0.10, wa2.y), n_wall, Color("#e0b57e"))

		# 扶手：每条过道两侧各一根细扶手，立柱随台阶升高
		for u_center: float in aisles:
			for side_sign in [-1.0, 1.0]:
				var prev_top: = Vector3.ZERO
				var have_prev: = false
				for r in AUD_ROWS:
					var ds2: = AUD_FIRST_DEPTH + float(r) * AUD_ROW_DEPTH
					var dc2: = ds2 + AUD_SEAT_DEPTH
					var ac2: = _ring_pt(i, dc2)
					var bc2: = _ring_pt(j, dc2)
					var w2: = ac2.distance_to(bc2)
					var t2: = clampf(u_center + float(side_sign) * (0.48 + 0.035) / maxf(w2, 0.2), 0.02, 0.98)
					var p: = ac2.lerp(bc2, t2)
					var y2: = _aud_row_y(r)
					# 立柱
					_st_tube(rails, Vector3(p.x, y2, p.y), Vector3(p.x, y2 + 0.82, p.y), 0.013, rail_color, 6)
					var rail_top: = Vector3(p.x, y2 + 0.82, p.y)
					if have_prev:
						_st_tube(rails, prev_top, rail_top, 0.017, rail_color, 6)
					prev_top = rail_top
					have_prev = true

	var shell_mesh: = shell.commit()
	var shell_mat: = StandardMaterial3D.new()
	shell_mat.vertex_color_use_as_albedo = true
	shell_mat.roughness = 0.9
	shell_mat.metallic_specular = 0.12
	shell_mat.emission_enabled = true
	shell_mat.emission = Color("#3c4a78")
	shell_mat.emission_energy_multiplier = 0.10
	shell_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_panel("AudienceTiers", shell_mesh, shell_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var trim_mat: = StandardMaterial3D.new()
	trim_mat.vertex_color_use_as_albedo = true
	trim_mat.metallic = 0.35
	trim_mat.roughness = 0.42
	trim_mat.emission_enabled = true
	trim_mat.emission = Color("#8fa8dc")
	trim_mat.emission_energy_multiplier = 0.72
	trim_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_panel("AudienceStepTrim", trims.commit(), trim_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var rail_mat: = StandardMaterial3D.new()
	rail_mat.vertex_color_use_as_albedo = true
	rail_mat.metallic = 0.55
	rail_mat.roughness = 0.36
	rail_mat.metallic_specular = 0.5
	rail_mat.emission_enabled = true
	rail_mat.emission = Color("#8596b8")
	rail_mat.emission_energy_multiplier = 0.34
	rail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_panel("AudienceRails", rails.commit(), rail_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 颜色方案：深蓝/靛青球馆座椅，观众服装以深色外套为主，夹少量酒红、驼色、灰白和品牌粉。
	var seat_palette: = [Color("#24356c"), Color("#2a3f7e"), Color("#2e468a"), Color("#263a74"), Color("#344d92"), Color("#3a3270"), Color("#1e2d5c")]
	var clothes_palette: = [Color("#1b2236"), Color("#222a3c"), Color("#2b3140"), Color("#3a3f4c"), Color("#172b4b"), Color("#243d69"), Color("#4b5f86"), Color("#5c1f2c"), Color("#7a2838"), Color("#1f3b36"), Color("#2c4636"), Color("#4d3a2a"), Color("#7a5b3a"), Color("#8b6a45"), Color("#a58a62"), Color("#b8b3a8"), Color("#6d6f78"), Color("#40324f"), Color("#5b2c4a"), Color("#8f3c66"), Color("#b85584"), Color("#d98cab"), Color("#27201d"), Color("#101114"), Color("#324a5d"), Color("#43606e")]
	var trousers_palette: = [Color("#14171f"), Color("#1a2130"), Color("#232a3a"), Color("#2d3340"), Color("#1c2c4a"), Color("#3a3b42"), Color("#4a4338"), Color("#17191d")]
	var skin_palette: = [Color("#e8bd97"), Color("#dba67f"), Color("#c98d65"), Color("#b37850"), Color("#96603d"), Color("#784b30"), Color("#eec9ac"), Color("#bf835c")]
	var hair_palette: = [Color("#0d0a08"), Color("#16100c"), Color("#1c1410"), Color("#231912"), Color("#2a1d15"), Color("#33241a"), Color("#3d2b1e"), Color("#4a3524"), Color("#5a402a"), Color("#6b4f34"), Color("#3a3836"), Color("#56514b")]

	var seat_tf: Array[Transform3D] = []
	var seat_col: Array[Color] = []
	var jacket_tf: Array[Transform3D] = []
	var jacket_col: Array[Color] = []
	var shirt_tf: Array[Transform3D] = []
	var shirt_col: Array[Color] = []
	var legs_tf: Array[Transform3D] = []
	var legs_col: Array[Color] = []
	var skin_tf: Array[Transform3D] = []
	var skin_col: Array[Color] = []
	var hair_tf: Array[Transform3D] = []
	var hair_col: Array[Color] = []

	for i in 8:
		var j: = (i + 1) % 8
		var aisles: = _aud_aisles(i)
		var diagonal: = i % 2 == 1
		var occupancy: = 0.88 if diagonal else 0.93
		for r in AUD_ROWS:
			var ds: = AUD_FIRST_DEPTH + float(r) * AUD_ROW_DEPTH
			var dc: = ds + AUD_SEAT_DEPTH
			var y: = _aud_row_y(r)
			var ac: = _ring_pt(i, dc)
			var bc: = _ring_pt(j, dc)
			var width: = ac.distance_to(bc)
			var inward: = _aud_inward(ac, bc)
			var fwd: = Vector3(inward.x, 0.0, inward.y)
			var right: = Vector3.UP.cross(fwd).normalized()
			var base_basis: = Basis(right, Vector3.UP, fwd)
			var margin: = 0.34
			var count: = maxi(1, int((width - 2.0 * margin) / AUD_SEAT_PITCH))
			var pitch: = (width - 2.0 * margin) / float(count)
			for k in count:
				var along_m: = margin + (float(k) + 0.5) * pitch
				var t: = along_m / width
				var skip: = false
				for u_center: float in aisles:
					if absf(t - u_center) * width < 0.54:
						skip = true
						break
				if skip:
					continue
				var p2: = ac.lerp(bc, t)
				var yaw_j: = rng.randf_range(-0.035, 0.035)
				var seat_b: = base_basis * Basis(Vector3.UP, yaw_j)
				var seat_o: = Vector3(p2.x, y + 0.002, p2.y)
				seat_tf.append(Transform3D(seat_b, seat_o))
				var seat_c: Color = seat_palette[rng.randi() % seat_palette.size()]
				seat_col.append(seat_c)
				if rng.randf() > occupancy:
					continue
				var child: = rng.randf() < 0.045
				var height: = rng.randf_range(0.93, 1.06) * (0.74 if child else 1.0)
				var wide: = height * rng.randf_range(0.95, 1.04)
				var yaw_p: = rng.randf_range(-0.11, 0.11)
				var person_b: = (base_basis * Basis(Vector3.UP, yaw_p)).scaled(Vector3(wide, height, wide))
				var person_tf: = Transform3D(person_b, seat_o)
				var cloth: Color = clothes_palette[rng.randi() % clothes_palette.size()]
				if rng.randf() < 0.58:
					jacket_tf.append(person_tf)
					jacket_col.append(cloth)
				else:
					shirt_tf.append(person_tf)
					shirt_col.append(cloth)
				var leg_c: Color = trousers_palette[rng.randi() % trousers_palette.size()]
				var skin_c: Color = skin_palette[rng.randi() % skin_palette.size()]
				var hair_c: Color = hair_palette[rng.randi() % hair_palette.size()]
				legs_tf.append(person_tf)
				legs_col.append(leg_c)
				skin_tf.append(person_tf)
				skin_col.append(skin_c)
				hair_tf.append(person_tf)
				hair_col.append(hair_c)

	var shader: = _crowd_shader()
	var seat_mat: = _crowd_mat(shader, 0.095, 0.78, 0.20, 0.0)
	var jacket_mat: = _crowd_mat(shader, 0.135, 0.88, 0.18, 1.0)
	var shirt_mat: = _crowd_mat(shader, 0.145, 0.84, 0.20, 1.0)
	var legs_mat: = _crowd_mat(shader, 0.110, 0.90, 0.14, 1.0)
	var skin_mat: = _crowd_mat(shader, 0.120, 0.70, 0.24, 1.0)
	var hair_mat: = _crowd_mat(shader, 0.030, 0.58, 0.26, 1.0)
	_add_multimesh(audience, "AudienceSeats", _crowd_seat_mesh(), seat_tf, seat_col, seat_mat)
	_add_multimesh(audience, "CrowdJackets", _crowd_torso_mesh(true), jacket_tf, jacket_col, jacket_mat)
	_add_multimesh(audience, "CrowdShirts", _crowd_torso_mesh(false), shirt_tf, shirt_col, shirt_mat)
	_add_multimesh(audience, "CrowdLegs", _crowd_legs_mesh(), legs_tf, legs_col, legs_mat)
	_add_multimesh(audience, "CrowdSkin", _crowd_skin_mesh(), skin_tf, skin_col, skin_mat)
	_add_multimesh(audience, "CrowdHair", _crowd_hair_mesh(), hair_tf, hair_col, hair_mat)

	for side in [-1.0, 1.0]:
		for end in [-1.0, 1.0]:
			var lamp: = OmniLight3D.new()
			lamp.position = Vector3(side * 4.6, 2.35, end * 3.7)
			lamp.light_color = Color("#9db2e6")
			lamp.light_energy = 0.55
			lamp.omni_range = 8.0
			lamp.omni_attenuation = 1.3
			lamp.shadow_enabled = false
			audience.add_child(lamp)

func _add_multimesh(parent: Node3D, label: String, mesh: ArrayMesh, transforms: Array[Transform3D], colors: Array[Color], mat: Material) -> void :
	if transforms.is_empty():
		return
	var mm: = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for k in transforms.size():
		mm.set_instance_transform(k, transforms[k])
		mm.set_instance_color(k, colors[k % colors.size()])
	var inst: = MultiMeshInstance3D.new()
	inst.name = label
	inst.multimesh = mm
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.custom_aabb = AABB(Vector3(-11.0, FLOOR_Y - 0.2, -13.0), Vector3(22.0, 5.8, 26.0))
	parent.add_child(inst)

func _st_ellipsoid(st: SurfaceTool, center: Vector3, radii: Vector3, basis: Basis = Basis.IDENTITY, seg: int = 14, rings: int = 8) -> void :
	# 生成带平滑法线的椭球体，用于衣服躯干、头部、四肢与软包座椅。
	for iy in rings:
		var th0: = PI * float(iy) / float(rings)
		var th1: = PI * float(iy + 1) / float(rings)
		for ix in seg:
			var ph0: = TAU * float(ix) / float(seg)
			var ph1: = TAU * float(ix + 1) / float(seg)
			var pts: Array[Vector3] = []
			for corner in [[th0, ph0], [th0, ph1], [th1, ph0], [th1, ph1]]:
				var th: float = corner[0]
				var ph: float = corner[1]
				pts.append(Vector3(sin(th) * cos(ph) * radii.x, cos(th) * radii.y, sin(th) * sin(ph) * radii.z))
			for tri in [[0, 1, 2], [1, 3, 2]]:
				for ci in tri:
					var p: Vector3 = pts[ci]
					var n_local: = Vector3(p.x / (radii.x * radii.x), p.y / (radii.y * radii.y), p.z / (radii.z * radii.z)).normalized()
					st.set_normal((basis * n_local).normalized())
					st.add_vertex(center + basis * p)

func _st_limb(st: SurfaceTool, a: Vector3, b: Vector3, rx: float, rz: float, seg: int = 10, rings: int = 6) -> void :
	var d: = b - a
	var length: = d.length()
	if length < 0.0001:
		return
	var basis: = Basis.IDENTITY
	var up: = Vector3.UP
	var dir: = d / length
	if dir.dot(up) < -0.999:
		basis = Basis(Vector3.RIGHT, PI)
	elif dir.dot(up) < 0.999:
		basis = Basis(Quaternion(up, dir))
	_st_ellipsoid(st, (a + b) * 0.5, Vector3(rx, length * 0.5 * 1.08, rz), basis, seg, rings)

func _st_box(st: SurfaceTool, center: Vector3, half: Vector3, basis: Basis = Basis.IDENTITY) -> void :
	var axes: Array[Vector3] = [basis.x, basis.y, basis.z]
	for axis in 3:
		var ui: int = (axis + 1) % 3
		var vi: int = (axis + 2) % 3
		for sign in [-1.0, 1.0]:
			var n: Vector3 = axes[axis] * float(sign)
			var u: Vector3 = axes[ui] * half[ui]
			var v: Vector3 = axes[vi] * half[vi]
			var c: Vector3 = center + n * half[axis]
			var a: Vector3 = c - u - v
			var b: Vector3 = c + u - v
			var d: Vector3 = c + u + v
			var e: Vector3 = c - u + v
			st.set_normal(n)
			for p in [a, b, d, a, d, e]:
				st.add_vertex(p)

func _crowd_seat_mesh() -> ArrayMesh:
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 座盆软垫
	_st_ellipsoid(st, Vector3(0.0, 0.405, -0.005), Vector3(0.225, 0.052, 0.205), Basis.IDENTITY, 12, 6)
	# 靠背软垫（略向后仰）
	_st_ellipsoid(st, Vector3(0.0, 0.715, -0.205), Vector3(0.228, 0.245, 0.058), Basis(Vector3.RIGHT, -0.11), 12, 7)
	# 两侧扶手与支脚
	for sx in [-1.0, 1.0]:
		var x: float = float(sx) * 0.252
		_st_box(st, Vector3(x, 0.605, -0.02), Vector3(0.022, 0.032, 0.195), Basis.IDENTITY)
		_st_box(st, Vector3(x, 0.50, -0.155), Vector3(0.018, 0.125, 0.026), Basis.IDENTITY)
	return st.commit()

func _crowd_torso_mesh(jacket: bool) -> ArrayMesh:
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bulk: = 1.05 if jacket else 0.92
	# 骨盆与腹部、胸腔：胸腔上沿留出脖子，不再和头连成一个肉球
	_st_ellipsoid(st, Vector3(0.0, 0.585, -0.035), Vector3(0.158 * bulk, 0.125, 0.138), Basis.IDENTITY, 12, 6)
	_st_ellipsoid(st, Vector3(0.0, 0.690, -0.015), Vector3(0.154 * bulk, 0.150, 0.124 * bulk), Basis.IDENTITY, 12, 6)
	_st_ellipsoid(st, Vector3(0.0, 0.840, 0.0), Vector3(0.170 * bulk, 0.190, 0.116 * bulk), Basis.IDENTITY, 14, 7)
	for sx in [-1.0, 1.0]:
		var s: float = float(sx)
		# 肩头
		_st_ellipsoid(st, Vector3(s * 0.148, 0.945, 0.0), Vector3(0.056, 0.056, 0.070), Basis.IDENTITY, 10, 5)
		# 上臂：从肩向下、略向前倾
		_st_limb(st, Vector3(s * 0.178, 0.932, 0.005), Vector3(s * 0.198, 0.712, 0.102), 0.048, 0.056, 10, 6)
		# 前臂搭在大腿上，双手放在膝上
		_st_limb(st, Vector3(s * 0.198, 0.712, 0.102), Vector3(s * 0.118, 0.596, 0.248), 0.042, 0.049, 10, 6)
	if jacket:
		# 外套领口一圈厚度，让夹克比衬衫更厚实
		_st_ellipsoid(st, Vector3(0.0, 1.015, -0.006), Vector3(0.086, 0.030, 0.080), Basis.IDENTITY, 10, 5)
	return st.commit()

func _crowd_legs_mesh() -> ArrayMesh:
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 臀胯
	_st_ellipsoid(st, Vector3(0.0, 0.535, -0.025), Vector3(0.182, 0.115, 0.155), Basis.IDENTITY, 12, 6)
	for sx in [-1.0, 1.0]:
		var s: float = float(sx)
		# 大腿向前平放在座盆上
		_st_limb(st, Vector3(s * 0.100, 0.535, -0.01), Vector3(s * 0.108, 0.535, 0.31), 0.078, 0.080, 10, 6)
		# 小腿自然垂下
		_st_limb(st, Vector3(s * 0.108, 0.525, 0.31), Vector3(s * 0.110, 0.19, 0.345), 0.060, 0.064, 10, 6)
		# 鞋
		_st_ellipsoid(st, Vector3(s * 0.110, 0.105, 0.385), Vector3(0.058, 0.060, 0.105), Basis.IDENTITY, 10, 5)
	return st.commit()

func _crowd_skin_mesh() -> ArrayMesh:
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 脖子：从衣领略高出，与头部分明
	_st_ellipsoid(st, Vector3(0.0, 1.070, 0.0), Vector3(0.052, 0.068, 0.054), Basis.IDENTITY, 10, 5)
	# 头骨
	_st_ellipsoid(st, Vector3(0.0, 1.195, 0.012), Vector3(0.086, 0.106, 0.094), Basis.IDENTITY, 16, 9)
	# 鼻梁与耳廓的小体积，让侧脸不是光滑圆球
	_st_ellipsoid(st, Vector3(0.0, 1.185, 0.103), Vector3(0.016, 0.024, 0.020), Basis.IDENTITY, 8, 4)
	for sx in [-1.0, 1.0]:
		_st_ellipsoid(st, Vector3(float(sx) * 0.086, 1.195, 0.0), Vector3(0.016, 0.028, 0.020), Basis.IDENTITY, 8, 4)
		# 双手放在膝上
		_st_ellipsoid(st, Vector3(float(sx) * 0.122, 0.588, 0.262), Vector3(0.042, 0.040, 0.056), Basis.IDENTITY, 10, 5)
	return st.commit()

func _crowd_hair_mesh() -> ArrayMesh:
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 发帽：明显大于头骨并向后偏移，包住头顶、两鬓与后脑，露出脸
	_st_ellipsoid(st, Vector3(0.0, 1.230, -0.014), Vector3(0.096, 0.086, 0.100), Basis.IDENTITY, 14, 7)
	_st_ellipsoid(st, Vector3(0.0, 1.195, -0.054), Vector3(0.090, 0.092, 0.055), Basis.IDENTITY, 12, 6)
	_st_ellipsoid(st, Vector3(0.0, 1.278, 0.020), Vector3(0.086, 0.040, 0.075), Basis.IDENTITY, 12, 5)
	# 深色眼睛，额前留一点发帘压住发际线，让脸不再是一片肉色鸡蛋
	for sx in [-1.0, 1.0]:
		var s: float = float(sx)
		_st_ellipsoid(st, Vector3(s * 0.031, 1.205, 0.099), Vector3(0.0115, 0.0075, 0.0085), Basis.IDENTITY, 8, 4)
	_st_ellipsoid(st, Vector3(0.0, 1.264, 0.050), Vector3(0.072, 0.024, 0.044), Basis.IDENTITY, 10, 5)
	return st.commit()



func _build_stage_display() -> void :
	var poster_texture: = load("res://media/screen.jpg") as Texture2D
	if poster_texture == null:
		push_warning("Missing stage poster")
		return
	var ink: = _material("#100b14", 0.6)

	var board_w: = 4.88
	var size: = Vector2(board_w, board_w * poster_texture.get_height() / poster_texture.get_width())
	var center: = Vector3(0, 1.29, 5.56)

	var bezel: = QuadMesh.new()
	bezel.size = size + Vector2(0.08, 0.08)
	var frame: = _panel("StageFrame", bezel, ink)
	frame.position = center - Vector3(0, 0, 0.068)
	frame.rotation.y = PI
	var poster: = MeshInstance3D.new()
	var panel: = QuadMesh.new()
	panel.size = size
	var paint: = StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_texture = poster_texture
	paint.texture_repeat = false
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	panel.material = paint
	poster.mesh = panel
	poster.name = "MatchPoster"
	poster.position = center - Vector3(0, 0, 0.074)
	poster.rotation.y = PI
	poster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(poster)
	var rear: = poster.duplicate() as MeshInstance3D
	rear.rotation.y = 0.0
	rear.position = center - Vector3(0, 0, 0.062)
	add_child(rear)

func _screen_text(value: String, at: Vector3, size: int, pixels: float, color: Color, font: Font) -> void :
	var label: = Label3D.new()
	label.text = value
	label.font = font
	label.font_size = size
	label.pixel_size = pixels
	label.modulate = color
	label.outline_size = 0
	label.rotation.y = PI
	label.position = at
	add_child(label)


func _shell(at: Vector3, length_m: float, width_m: float, depth: float, r: float, mat: StandardMaterial3D):
	var outline: = PackedVector2Array()
	for corner in 4:
		var center: = Vector2((length_m * 0.5 - r) * (1 if corner in [0, 3] else -1), (width_m * 0.5 - r) * (1 if corner < 2 else -1))
		for j in 11:
			outline.append(center + Vector2.from_angle((corner + j * 0.1) * PI * 0.5) * r)
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h: = Vector3.UP * depth * 0.5
	for i in outline.size():
		var a: = outline[i]
		var b: = outline[(i + 1) % outline.size()]
		var u: = Vector3(a.x, 0, a.y)
		var v: = Vector3(b.x, 0, b.y)
		for p in [h, v + h, u + h, - h, u - h, v - h, u - h, u + h, v + h, u - h, v + h, v - h]:
			st.add_vertex(p)
	st.generate_normals()
	var piece: = _panel("Pendant", st.commit(), mat)
	piece.layers = 2
	piece.position = at
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_lamp() -> void :
	var body: = _material("#142136", 0.31, 0.22)
	var trim: = _material("#d0aa6e", 0.27, 0.5)
	trim.metallic = 0.52
	var graphite: = _material("#080f1d", 0.45, 0.2)
	var frost: = _material("#e9f3ff", 0.6, 0.94)
	var glow: = _material("#ffe5bc", 0.4, 1.38)
	var y: = 1.36
	_shell(Vector3(0, y + 0.132, 0), 3.02, 0.694, 0.072, 0.095, graphite)
	_shell(Vector3(0, y + 0.086, 0), 3.16, 0.806, 0.092, 0.116, body)
	_shell(Vector3(0, y + 0.037, 0), 3.162, 0.808, 0.009, 0.117, trim)
	_shell(Vector3(0, y + 0.018, 0), 3.13, 0.78, 0.032, 0.11, graphite)
	_shell(Vector3(0, y, 0), 3.074, 0.724, 0.006, 0.09, glow)
	_shell(Vector3(0, y - 0.006, 0), 3.057, 0.707, 0.008, 0.084, body)
	for side in [-1.0, 1.0]:
		for x in [ - 0.978, 0.0, 0.978]:
			var pos: = Vector3(x, y - 0.013, side * 0.161)
			_shell(pos, 0.961, 0.287, 0.009, 0.046, graphite)
			_shell(pos - Vector3.UP * 0.005, 0.943, 0.268, 0.006, 0.04, frost)
		for x in [-1.14, 1.14]:
			var anchor: = Vector3(x, y + 0.165, side * 0.235)
			var drop: = FLOOR_Y + RUN - anchor.y
			_box(anchor + Vector3.UP * drop * 0.5, Vector3(0.009, drop, 0.009), graphite, 2)
			_shell(anchor + Vector3.UP * 0.022, 0.046, 0.046, 0.046, 0.021, trim)
			_shell(anchor + Vector3.UP * (drop - 0.022), 0.09, 0.09, 0.04, 0.04, body)
		for x in [ - 0.926, 0.926]:
			_box(Vector3(x, y + 0.086, side * 0.404), Vector3(1.012, 0.003, 0.002), trim, 2)
		var brand_font: = SystemFont.new()
		brand_font.font_names = PackedStringArray(["Microsoft YaHei", "Arial"])
		brand_font.font_weight = 700
		for end in [false, true]:
			var mark: = Label3D.new()
			mark.text = "露西德" if end else "露西德     •     L U C I D   S N O O K E R"
			mark.font = brand_font
			mark.font_size = 68 if end else 58
			mark.pixel_size = 0.00079
			mark.outline_size = 0
			mark.modulate = Color("#ffdfa4")
			mark.position = Vector3(side * 1.581, y + 0.087, 0) if end else Vector3(0, y + 0.087, side * 0.405)
			mark.rotation.y = side * PI * 0.5 if end else (PI if side < 0 else 0.0)
			mark.layers = 2
			add_child(mark)

func _box(at: Vector3, size: Vector3, material: StandardMaterial3D, layer: int = 1) -> void :
	var shape: = BoxMesh.new()
	shape.size = size
	var node: = MeshInstance3D.new()
	node.mesh = shape
	node.material_override = material
	node.position = at
	node.layers = layer
	if layer == 2:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func _material(color: String, roughness: float, emission: float = 0.0) -> StandardMaterial3D:
	var material: = StandardMaterial3D.new()
	material.albedo_color = Color(color)
	material.roughness = roughness
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = material.albedo_color
		material.emission_energy_multiplier = emission
	return material






func _carpet(rim: Array):
	var floor_mesh: = SurfaceTool.new()
	floor_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer: = _ring(0.0)
	for i in 8:
		var j: = (i + 1) % 8
		var verts: = [Vector2.ZERO, rim[i], rim[j]]
		var a: = Vector2(outer[i].x, outer[i].z)
		var b: = Vector2(outer[j].x, outer[j].z)
		verts.append_array([rim[i], a, b, rim[i], b, rim[j]])
		for v in verts:
			floor_mesh.set_normal(Vector3.UP)
			floor_mesh.add_vertex(Vector3(v.x, FLOOR_Y, v.y))
	var shader: = Shader.new()
	shader.code = "\r\nshader_type spatial;\r\nrender_mode cull_disabled;\r\nuniform int style=1;\r\nfloat line(float d,float w,float aa){return (1.-smoothstep(max(0.,w-aa),w+aa,abs(d)))*min(1.,w/aa);}\r\nfloat hash2(vec2 p){vec3 t=fract(p.xyx*.1031);t+=dot(t,t.yzx+33.33);return fract((t.x+t.y)*t.z);}\r\nfloat noise2(vec2 p){\r\n\tvec2 q=floor(p),f=fract(p);f=f*f*(3.-2.*f);\r\n\treturn mix(mix(hash2(q),hash2(q+vec2(1.,0.)),f.x),mix(hash2(q+vec2(0.,1.)),hash2(q+vec2(1.)),f.x),f.y)-.5;\r\n}\r\nvarying vec2 bed;\r\nfloat seg(vec2 p,vec2 a,vec2 b){\r\n\tvec2 v=b-a;\r\n\treturn length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.,1.));\r\n}\r\nvoid vertex(){bed=VERTEX.xz;}\r\nvoid fragment(){\r\n\tvec2 box=abs(bed)-vec2(.99,1.92);\r\n\tfloat d=length(max(box,vec2(0.)))+min(max(box.x,box.y),0.);\r\n\tfloat shadow=mix(.29,1.,smoothstep(-.28,.36,d));\r\n\tvec2 p=vec2(abs(bed.x),bed.y);\r\n\tfloat gap=min(seg(p,vec2(0.,-5.18),vec2(2.23,-5.18)),seg(p,vec2(3.8,-3.61),vec2(3.8,3.61)));\r\n\tgap=min(gap,min(seg(p,vec2(2.23,5.18),vec2(3.8,3.61)),seg(p,vec2(0.,5.18),vec2(2.23,5.18))));\r\n\tgap=min(gap,min(seg(p,vec2(2.23,-5.18),vec2(3.18,-5.67)),seg(p,vec2(3.8,-3.61),vec2(4.17,-4.68))));\r\n\tgap=min(gap,min(seg(p,vec2(3.18,-5.67),vec2(4.155,-6.645)),seg(p,vec2(4.17,-4.68),vec2(5.145,-5.655))));\r\n\tvec2 u=abs(bed);\r\n\tvec3 base=vec3(.044,.059,.102);\r\n\tfloat radius=length(bed/vec2(3.45,4.75));\r\n\tfloat pool=exp(-1.52*radius*radius);\r\n\tfloat nap=fract(52.982*fract(dot(floor(bed*212.),vec2(.06711,.00583))))-.5;\r\n\tfloat grain=nap*(1.-smoothstep(.002,.008,length(fwidth(bed))));\r\n\tfloat cloud=noise2(bed*3.)*.043+noise2(bed*27.)*.038+grain*.10;\r\n\tfloat aa=max(.003,length(fwidth(bed))*.62);\r\n\tfloat hem=max(u.x-3.02,u.y-3.99);\r\n\tvec3 cloth=base;\r\n\tif(style==0){\r\n\t\t// Indigo velvet, uninterrupted across the playing floor.\r\n\t\tcloth=mix(base,vec3(.167,.234,.344),pool)*(.98+cloud+.012*sin(bed.y*11.));\r\n\t}else if(style==1){\r\n\t\t// Cut corners echo the perimeter. A fine silver-blue double binding.\r\n\t\tfloat cut=max(hem,(u.x+u.y-6.25)*.707);\r\n\t\tfloat inset=1.-smoothstep(-.005,.005,cut);\r\n\t\tfloat stitch=line(cut+.09,.009,aa)+.48*line(cut+.135,.005,aa);\r\n\t\tcloth=mix(base,(vec3(.111,.148,.211)+vec3(.161,.165,.17)*pool)*(1.+cloud),inset);\r\n\t\tcloth+=vec3(.125,.17,.21)*stitch;\r\n\t}else if(style==2){\r\n\t\t// Claret theatre carpet, shaded border and narrow bronze piping.\r\n\t\tfloat inside=1.-smoothstep(-.01,.01,hem);\r\n\t\tvec3 red=mix(vec3(.16,.049,.089),vec3(.416,.091,.151),pool);\r\n\t\tred*=.76+.24*(1.-smoothstep(-.22,-.19,hem));\r\n\t\tcloth=mix(base,red*(1.+cloud),inside)+vec3(.29,.22,.126)*line(hem+.145,.009,aa);\r\n\t}else{\r\n\t\t// Dark petrol, alternating directional pile and a wide feathered edge.\r\n\t\tfloat h=max(u.x-3.04,u.y-4.08);\r\n\t\tfloat chevron=.015*sin(14.*(bed.y+.62*u.x));\r\n\t\tvec3 teal=mix(vec3(.048,.101,.15),vec3(.098,.286,.302),pool);\r\n\t\tcloth=mix(base,teal*(1.+cloud+chevron),1.-smoothstep(-.46,.16,h));\r\n\t}\r\n\tvec3 spill=vec3(.10,.052,.022)*exp(-gap*8.);\r\n\tif(!OUTPUT_IS_SRGB){cloth=pow(cloth,vec3(2.2));spill=pow(spill,vec3(1.6));}\r\n\tvec2 chair=vec2(abs(bed.x)-2.885,bed.y-3.765);\r\n\tvec2 local_seat=vec2(chair.x-chair.y,chair.x+chair.y)*.7071;\r\n\tshadow*=1.-.84*exp(-pow(length(local_seat/vec2(.55,.46)),3.));\r\n\tshadow*=1.-.8*exp(-pow(length(vec2(abs(bed.x)-2.10,bed.y-4.27))/.28,3.));\r\n\tALBEDO=cloth*shadow;\r\n\tEMISSION=cloth*shadow*.11+spill*.6;\r\n\tROUGHNESS=.98;\r\n\tSPECULAR=.06;\r\n}\r\n"





































































	var cloth: = ShaderMaterial.new()
	cloth.shader = shader
	_panel("Carpet", floor_mesh.commit(), cloth)

func _seating():
	var doc: = GLTFDocument.new()
	var state: = GLTFState.new()
	if doc.append_from_buffer(FileAccess.get_file_as_bytes("res://media/lounge.bin"), "", state) != OK:
		push_error("Seat load failed")
		return
	var sofa: = doc.generate_scene(state) as Node3D
	var aux: = GLTFState.new()
	if doc.append_from_buffer(FileAccess.get_file_as_bytes("res://media/side.bin"), "", aux) != OK:
		push_error("Side table load failed")
		return
	var tea: = doc.generate_scene(aux) as Node3D
	var textile: = Shader.new()
	textile.code = "\r\nshader_type spatial;\r\nrender_mode cull_disabled;\r\nvarying vec3 pt;\r\nuniform vec3 tone;\r\nvoid vertex(){pt=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}\r\nvoid fragment(){\r\n\tvec2 v=vec2(pt.x+pt.z*.71,pt.y+pt.z*.63)*730.;\r\n\tfloat speck=fract(52.982*fract(dot(floor(v),vec2(.06711,.00583))))-.5;\r\n\tfloat weave=1.+.13*speck*(1.-smoothstep(.55,2.,length(fwidth(v))));\r\n\tfloat rim=pow(1.-abs(dot(NORMAL,VIEW)),3.);\r\n\tvec3 col=tone*weave*(.7+.3*smoothstep(-.83,-.30,pt.y));\r\n\tALBEDO=OUTPUT_IS_SRGB?col:pow(col,vec3(2.2));\r\n\tEMISSION=ALBEDO*(.24+.11*rim);\r\n\tROUGHNESS=.86;SPECULAR=.14;\r\n}\r\n"
















	var fabric: = ShaderMaterial.new()
	fabric.shader = textile
	fabric.set_shader_parameter("tone", Vector3(0.79, 0.734, 0.666))
	var linen: = fabric.duplicate() as ShaderMaterial
	linen.set_shader_parameter("tone", Vector3(0.719, 0.639, 0.544))
	var pad: = _pillow()
	for chair_index in 2:
		var side: float = -1.0 if chair_index == 0 else 1.0
		var theme: Dictionary = _chair_theme(chair_index)
		var pivot: = Node3D.new()
		pivot.name = theme.node_name
		add_child(pivot)
		pivot.position = Vector3(side * 2.885, FLOOR_Y, 3.765)
		pivot.rotation.y = - side * PI * 0.75
		var seat: = sofa.duplicate() as Node3D
		pivot.add_child(seat)
		seat.rotation.y = 0.50455
		seat.scale = Vector3.ONE * 0.00144
		seat.position = Vector3( - 0.0151, 0.3495, 0.0631)
		var chair_fabric: = fabric.duplicate() as ShaderMaterial
		chair_fabric.set_shader_parameter("tone", _color_vector(theme.base))
		for piece in seat.find_children("*", "MeshInstance3D", true, false):
			if piece.name != "610004": piece.material_override = chair_fabric
		var pillow: = MeshInstance3D.new()
		pillow.mesh = pad
		var pillow_fabric: = linen.duplicate() as ShaderMaterial
		pillow_fabric.set_shader_parameter("tone", _color_vector(theme.cushion))
		pillow.material_override = pillow_fabric
		pillow.position = Vector3(0, 0.451, - 0.159)
		pillow.rotation = Vector3( - 0.27, 0.025, - 0.045)
		pivot.add_child(pillow)
		_build_chair_character(pillow, chair_index, theme)
		var desk: = tea.duplicate() as Node3D
		add_child(desk)
		desk.position = Vector3(2.1 * side, FLOOR_Y - 0.018, 4.27)
		desk.scale = Vector3.ONE * 0.00093
	tea.free()
	sofa.free()

func _color_vector(color: Color) -> Vector3:
	return Vector3(color.r, color.g, color.b)

func _chair_theme(index: int) -> Dictionary:
	if index == 0:
		return {
			"node_name": "PinkBeanChair",
			"base": Color("#ee9fbe"),
			"cushion": Color("#ffd9e7"),
			"belly": Color("#fff5f7"),
			"dark": Color("#402637"),
			"accent": Color("#8057b8"),
			"blush": Color("#f0719d"),
			"tongue": Color("#ff8b91")
		}
	return {
		"node_name": "WhiteYetiChair",
		"base": Color("#eaf6fb"),
		"cushion": Color("#ffffff"),
		"belly": Color("#d9f0fb"),
		"dark": Color("#2e526d"),
		"accent": Color("#9ed8f2"),
		"blush": Color("#b9e6f7"),
		"nose": Color("#f2a93b")
	}

func _chair_ellipsoid(parent: Node3D, at: Vector3, half_size: Vector3, color: Color) -> MeshInstance3D:
	var mesh: = SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 24
	mesh.rings = 12
	var part: = MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.scale = half_size
	var material: = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.82
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 0.999:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func _chair_cone(parent: Node3D, at: Vector3, radius: float, height: float, color: Color, tilt_z: float) -> MeshInstance3D:
	var mesh: = CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 20
	var part: = MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.rotation.z = tilt_z
	var material: = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.78
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func _build_chair_character(face_root: Node3D, index: int, theme: Dictionary) -> void:
	var belly_color: Color = theme.belly
	var dark: Color = theme.dark
	var blush: Color = theme.blush
	if index == 0:
		_chair_ellipsoid(face_root, Vector3(0.0, -0.052, 0.079), Vector3(0.158, 0.073, 0.010), belly_color)
	else:
		_chair_ellipsoid(face_root, Vector3(0.0, 0.002, 0.078), Vector3(0.207, 0.112, 0.012), Color("#f8fdff"))
		_chair_ellipsoid(face_root, Vector3(0.0, -0.047, 0.087), Vector3(0.132, 0.052, 0.010), belly_color)
	for side in [-1.0, 1.0]:
		_chair_ellipsoid(face_root, Vector3(0.112 * side, -0.006, 0.092), Vector3(0.022, 0.012, 0.005), Color(blush.r, blush.g, blush.b, 0.58))
		_chair_ellipsoid(face_root, Vector3(0.074 * side, 0.034, 0.094), Vector3(0.014, 0.020, 0.006), dark)
		_chair_ellipsoid(face_root, Vector3(0.078 * side + 0.004, 0.042, 0.100), Vector3(0.0045, 0.006, 0.0025), Color.WHITE)
	if index == 0:
		var horn_color: Color = theme.accent
		for side in [-1.0, 1.0]:
			_chair_cone(face_root, Vector3(0.145 * side, 0.145, 0.012), 0.030, 0.078, horn_color, -0.38 * side)
		_chair_ellipsoid(face_root, Vector3(0.0, -0.014, 0.096), Vector3(0.021, 0.025, 0.006), dark)
		_chair_ellipsoid(face_root, Vector3(0.0, -0.025, 0.102), Vector3(0.012, 0.009, 0.004), theme.tongue)
	else:
		var fur: Color = theme.cushion
		var ice: Color = theme.accent
		for tuft in 9:
			var u: float = float(tuft) / 8.0 * 2.0 - 1.0
			var arc: float = 1.0 - absf(u)
			var radius: float = 0.024 + 0.009 * arc
			_chair_ellipsoid(face_root, Vector3(0.19 * u, 0.112 + 0.018 * arc, 0.026), Vector3(radius, radius * 0.92, radius * 0.72), fur)
		for side in [-1.0, 1.0]:
			_chair_ellipsoid(face_root, Vector3(0.214 * side, 0.055, 0.018), Vector3(0.034, 0.044, 0.024), fur)
			_chair_ellipsoid(face_root, Vector3(0.218 * side, 0.055, 0.041), Vector3(0.017, 0.025, 0.008), ice)
		_chair_ellipsoid(face_root, Vector3(0.0, 0.006, 0.101), Vector3(0.034, 0.022, 0.020), theme.nose)
		_chair_ellipsoid(face_root, Vector3(0.0, -0.041, 0.092), Vector3(0.017, 0.011, 0.005), dark)

func _pillow() -> Mesh:
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in [-1.0, 1.0]:
		var start: = 0 if face < 0.0 else 65 * 33
		for j in 33:
			for i in 65:
				var u: = i / 32.0 - 1.0
				var v: = j / 16.0 - 1.0
				var puff: = pow(maxf(0.0, (1.0 - u * u) * (1.0 - v * v)), 0.53)
				var fold: = 0.006 * sin(u * 27.0 + v * 2.0) * pow(absf(v), 3.0) + 0.003 * cos(17.0 * v) * pow(absf(u), 4.0)
				var h: = 0.08 * puff + fold * puff - 0.005 * exp( - v * v * 135.0) * puff
				st.add_vertex(Vector3(0.236 * u * (1.0 + 0.045 * v * v), 0.127 * v * (1.0 + 0.06 * u * u), face * h))
				if i * j > 0:
					var k: = start + j * 65 + i
					for idx in ([k, k - 1, k - 66, k, k - 66, k - 65] if face < 0.0 else [k, k - 66, k - 1, k, k - 65, k - 66]): st.add_index(idx)
	st.generate_normals()
	return st.commit()
