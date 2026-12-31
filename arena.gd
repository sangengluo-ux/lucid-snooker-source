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
	var board: = _led_board_texture()
	for key in ["Home", "A", "B", "C"]:
		posters.append(_print(key + (".jpg" if key in ["B"] else ".png"), Color.WHITE).albedo_texture)
	var led: = Shader.new()
	led.code = "\r\nshader_type spatial;\r\nrender_mode unshaded, fog_disabled, cull_disabled;\r\nuniform sampler2D prior : source_color, filter_linear_mipmap_anisotropic, repeat_disable;\r\nuniform sampler2D poster : source_color, filter_linear_mipmap_anisotropic, repeat_disable;\r\nuniform float span;\r\nuniform vec2 portion;\r\nuniform float blend = 1.;\r\nvec3 screen_image(sampler2D tex, vec2 coords){\r\n\tvec2 dims=vec2(textureSize(tex,0));\r\n\tfloat aspect=dims.x/dims.y;\r\n\tfloat count=max(1.,round(span/aspect));\r\n\tvec2 scale=vec2(count,1.);\r\n\tvec2 p=vec2(fract(coords.x*count),coords.y);\r\n\treturn textureGrad(tex,p,dFdx(coords)*scale,dFdy(coords)*scale).rgb;\r\n}\r\nvoid fragment(){\r\n\tfloat along=portion.x+UV.x*portion.y;\r\n\tvec2 st=vec2(FRONT_FACING?along:1.-along,UV.y);\r\n\tvec3 c=mix(screen_image(prior,st),screen_image(poster,st),blend);\r\n\tc=pow(max(c,vec3(0.)),vec3(1.40));\r\n\tc=mix(vec3(dot(c,vec3(.299,.587,.114))),c,.42)*.52;\r\n\tc*=vec3(.93,.96,1.05)*(.955+.045*sin(UV.y*620.));\r\n\tfloat edge=min(UV.y,1.-UV.y);\r\n\tc=mix(vec3(.02,.025,.045),c,smoothstep(.019,.022,edge));\r\n\tfloat d=abs(edge-.024);\r\n\tfloat aa=max(.001,fwidth(edge)*.6);\r\n\tALBEDO=mix(c+vec3(.018,.12,.42)*exp(-d*42.),vec3(.34,.64,.96),1.-smoothstep(.009-aa,.009+aa,d));\r\n}\r\n"


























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
		mat.set_shader_parameter("poster", board)
		mat.set_shader_parameter("prior", board)
		var extent: float = width
		var start: = 0.0
		if i >= 6:
			var k: = (i - 6) % 4
			var pair: Array = runs[i + 2 if k < 2 else i - 2]
			var other: float = pair[0].distance_to(pair[1])
			extent += other
			if k == 1 or k == 2: start = other
		mat.set_shader_parameter("portion", Vector2(start / extent, width / extent))
		mat.set_shader_parameter("span", extent / 0.62)

		var quad: = QuadMesh.new()
		quad.size = Vector2(width + 0.003, 0.62)
		var face = _panel("Board" + str(i), quad, mat)
		face.position = Vector3(mid.x, FLOOR_Y + 0.31, mid.y)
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

const PORTAL_V: = [1.0, 0.741, 0.345, 0.0]
const HEIGHTS: = [0.0, 0.038, 2.04, RUN]
const PORTAL_DEPTH: = [0.0, 1.37, 1.37, RUN]
var _aud_mats: Array[ShaderMaterial] = []
var _aud_excite: = 0.0
const AUD_ROWS: = 9
const AUD_ROW_H: = [43.0, 44.0, 52.0, 53.0, 57.0, 60.0, 66.0, 69.0, 82.0]
const AUD_ROW_W: = 1360.0
const SOLO_COLS: = 8
const SOLO_ROWS: = 6

func _make_crowd_mat(tex: Texture2D, mirror: bool, seed: float, dim: float) -> ShaderMaterial:
	var mat: = ShaderMaterial.new()
	mat.shader = preload("res://audience_live.gdshader")
	mat.set_shader_parameter("aud_tex", tex)
	mat.set_shader_parameter("row_count", AUD_ROWS)
	mat.set_shader_parameter("mirror_x", 1.0 if mirror else 0.0)
	mat.set_shader_parameter("seed", seed)
	mat.set_shader_parameter("dim", dim)
	mat.set_shader_parameter("excite", 0.0)
	mat.set_shader_parameter("look", 0.0)
	_aud_mats.append(mat)
	return mat

func set_crowd_excite(value: float) -> void :
	_aud_excite = clampf(value, 0.0, 1.6)
	for mat in _aud_mats:
		mat.set_shader_parameter("excite", _aud_excite)

func set_crowd_look(value: float) -> void :
	for mat in _aud_mats:
		mat.set_shader_parameter("look", clampf(value, -1.0, 1.0))

func _led_board_texture() -> Texture2D:
	# 世锦赛式围屏：深藏青底板 + 金色赛事字标，替换原先的卡通插画贴图。
	var vp: = SubViewport.new()
	vp.size = Vector2i(640, 120)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var bg: = ColorRect.new()
	bg.color = Color("#080d18")
	bg.size = Vector2(640, 120)
	vp.add_child(bg)
	var font: = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Arial"])
	font.font_weight = 700
	var label: = Label.new()
	label.text = "LUCID SNOOKER"
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", 46)
	label.add_theme_color_override("font_color", Color("#f2d7a3"))
	label.position = Vector2(0, 30)
	label.size = Vector2(640, 60)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vp.add_child(label)
	add_child(vp)
	return vp.get_texture()

func _make_crowd_solo_mat(tex: Texture2D) -> StandardMaterial3D:
	var m: = StandardMaterial3D.new()
	m.albedo_texture = tex
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.34
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
func _build_audience() -> void :
	# 八面看台：6 面为 9 排真实克鲁斯堡现场观众，分别贴在 9 级真实阶梯上，
	# 每个人独立呼吸、转头看球、鼓掌；入口两面保留蓝色通道。不再是整面视频墙或静态海报。
	_aud_mats.clear()
	var rng: = RandomNumberGenerator.new()
	rng.seed = 20261231
	var crowd_x: Array[Transform3D] = []
	var crowd_dim: Array[float] = []
	var audience: = load("res://media/audience/audience_rows.png") as Texture2D
	if audience == null:
		push_error("Missing audience row atlas")
		return
	var backing: = _material("#0d0a13", 0.97)
	var fascia: = _material("#070910", 0.88)
	var tunnel: = _print("12-tunnel.jpg", Color.WHITE)
	var inner: = _ring(0.0)
	var outer: = _ring(RUN)
	var columns: = 48
	for i in 8:
		var j: = (i + 1) % 8
		var entrance: = i == 1 or i == 7
		var surface: = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var row: = 0
		for section in 3:
			var segments: = 12 if section == 0 else 24
			for step in range(0 if section == 0 else 1, segments + 1):
				var fraction: = float(step) / segments
				var h: = lerpf(HEIGHTS[section], HEIGHTS[section + 1], fraction)
				var left: = inner[i].lerp(outer[i], h / RUN)
				var right: = inner[j].lerp(outer[j], h / RUN)
				var depth: = lerpf(PORTAL_DEPTH[section], PORTAL_DEPTH[section + 1], fraction)
				var outline: = _ring(depth)
				var a: = outline[i] if i in [0, 1, 2, 7] else left
				var b: = outline[j] if i in [0, 1, 2, 7] else right
				a.y = FLOOR_Y + h
				b.y = FLOOR_Y + h
				var v: = lerpf(PORTAL_V[section], PORTAL_V[section + 1], fraction)
				for col in columns + 1:
					var u: = float(col) / columns
					var point: = a.lerp(b, u)
					if not entrance:
						var blend: = smoothstep(0.0, 0.23, minf(u, 1.0 - u))
						point = point.lerp(left.lerp(right, u), blend)
						v = 1.0 - h / RUN
					if col == columns: point = b
					if col == 0: point = a
					surface.set_uv(Vector2(u, v))
					surface.add_vertex(point)
					if row > 0 and col > 0:
						var k: = row * (columns + 1) + col
						var prev: = k - columns - 1
						for idx in [k - 1, k, prev, k - 1, prev, prev - 1]:
							surface.add_index(idx)
				row += 1
		_panel("Stand%d" % i, surface.commit(), tunnel if entrance else backing)
		if entrance:
			continue
		var solo_tex: Texture2D = load("res://media/audience/audience_solo.png")
		var mat: = _make_crowd_solo_mat(solo_tex)
		# 观众：每人一块立牌（真人照片切出的独立人物），按真实座椅网格错位摆放，
		# 每块随机取不同的人、不同身高和倾斜，排间留出座椅缝隙，避免瓦片和人头墙。
		var solo: = SurfaceTool.new()
		solo.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in AUD_ROWS:
			var t: = 1.0 - (float(k) + 0.5) / float(AUD_ROWS)
			var ra: = inner[i].lerp(outer[i], t)
			var rb: = inner[j].lerp(outer[j], t)
			var base_y: = FLOOR_Y + RUN * t + 0.02
			var width: = Vector2(rb.x - ra.x, rb.z - ra.z).length()
			var count: int = maxi(3, int(round(width / 0.50)))
			var depth: = float(k) / float(AUD_ROWS - 1)
			var dim: = lerpf(1.15, 0.06, pow(depth, 0.90))
			var tint: = Color(0.92 * dim, 0.96 * dim, 1.08 * dim)
			var tint_top: = Color(0.60 * dim, 0.64 * dim, 0.80 * dim)
			var cells_total: int = SOLO_COLS * SOLO_ROWS
			var bag: = []
			for c in cells_total:
				bag.append(c)
			for idx in range(cells_total - 1, 0, -1):
				var jj: = rng.randi_range(0, idx)
				var tmp = bag[idx]
				bag[idx] = bag[jj]
				bag[jj] = tmp
			var skip: int = (i * 11 + k * 5) % cells_total
			for s in count:
				var u: = (float(s) + 0.5) / float(count)
				var pos: = ra.lerp(rb, u)
				pos.y = base_y
				var to_center: = Vector3( - pos.x, 0.0, - pos.z)
				if to_center.length() < 0.001:
					to_center = Vector3.BACK
				to_center = to_center.normalized()
				var yaw: = atan2(to_center.x, to_center.z) + rng.randf_range( - 0.16, 0.16)
				var basis: = Basis(Vector3.UP, yaw)
				var hgt: = rng.randf_range(0.82, 1.02)
				var wid: = hgt * rng.randf_range(0.66, 0.76)
				var cell: int = bag[(s + skip) % cells_total]
				var cell_w: = 1.0 / float(SOLO_COLS)
				var cell_h: = 1.0 / float(SOLO_ROWS)
				var u_l: = float(cell % SOLO_COLS) * cell_w + cell_w * 0.16
				var u_r: = u_l + cell_w * 0.66
				var cv: = float(int(cell / SOLO_COLS)) * cell_h + cell_h * 0.04
				var dv: = cell_h * 0.72
				if rng.randf() < 0.5:
					var swap_u: = u_l
					u_l = u_r
					u_r = swap_u
				var sink: = 0.24
				var l0: = pos + basis * Vector3( - wid * 0.5, - sink, 0.0)
				var r0: = pos + basis * Vector3(wid * 0.5, - sink, 0.0)
				var l1: = l0 + Vector3(0.0, hgt, 0.0)
				var r1: = r0 + Vector3(0.0, hgt, 0.0)
				for q in [[l0, Vector2(u_l, cv + dv), tint], [r0, Vector2(u_r, cv + dv), tint], [r1, Vector2(u_r, cv), tint_top], [l0, Vector2(u_l, cv + dv), tint], [r1, Vector2(u_r, cv), tint_top], [l1, Vector2(u_l, cv), tint_top]]:
					solo.set_uv(q[1])
					solo.set_color(q[2])
					solo.add_vertex(q[0])
		_panel("Audience%d" % i, solo.commit(), mat)
		# 最前排下方的深色围挡/扶手，遮住看台与地面接缝并形成前后景层次。
		var fa: = inner[i]
		var fb: = inner[j]
		fa.y = FLOOR_Y - 0.02
		fb.y = FLOOR_Y - 0.02
		var ft: = 0.24
		var edge: = SurfaceTool.new()
		edge.begin(Mesh.PRIMITIVE_TRIANGLES)
		var p_a: = Vector3(fa.x, fa.y, fa.z)
		var p_b: = Vector3(fb.x, fb.y, fb.z)
		var p_c: = Vector3(fb.x, fb.y + ft, fb.z)
		var p_d: = Vector3(fa.x, fa.y + ft, fa.z)
		for q in [p_a, p_b, p_c, p_a, p_c, p_d]:
			edge.add_vertex(q)
		_panel("Balcony%d" % i, edge.commit(), fascia)
	_emit_crowd_3d(crowd_x, crowd_dim)

func _crowd_scaled(mesh: ArrayMesh, pivot: Vector3, factor: float) -> ArrayMesh:
	var arrays: = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in verts.size():
		verts[i] = pivot + (verts[i] - pivot) * factor
		normals[i] = normals[i].normalized()
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var out: = ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out
func _crowd_torso_pose(pose: int) -> ArrayMesh:
	# 三种坐姿变体：手放大腿 / 抱臂 / 左手托腮前倾，用来打散“一排同姿势假人”的观感。
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bulk: = 0.96
	_st_ellipsoid(st, Vector3(0.0, 0.585, -0.035), Vector3(0.158 * bulk, 0.125, 0.138), Basis.IDENTITY, 12, 6)
	_st_ellipsoid(st, Vector3(0.0, 0.690, -0.015), Vector3(0.154 * bulk, 0.150, 0.124 * bulk), Basis.IDENTITY, 12, 6)
	_st_ellipsoid(st, Vector3(0.0, 0.840, 0.0), Vector3(0.170 * bulk, 0.190, 0.116 * bulk), Basis.IDENTITY, 14, 7)
	for sx in [-1.0, 1.0]:
		var s: float = float(sx)
		_st_ellipsoid(st, Vector3(s * 0.132, 0.948, 0.0), Vector3(0.050, 0.050, 0.064), Basis.IDENTITY, 10, 5)
		if pose == 0:
			_st_limb(st, Vector3(s * 0.166, 0.932, 0.005), Vector3(s * 0.186, 0.712, 0.102), 0.048, 0.056, 10, 6)
			_st_limb(st, Vector3(s * 0.186, 0.712, 0.102), Vector3(s * 0.112, 0.596, 0.248), 0.042, 0.049, 10, 6)
		elif pose == 1:
			_st_limb(st, Vector3(s * 0.166, 0.932, 0.005), Vector3(s * 0.192, 0.742, 0.052), 0.046, 0.054, 10, 6)
			_st_limb(st, Vector3(s * 0.192, 0.742, 0.052), Vector3( - s * 0.030, 0.792, 0.196), 0.040, 0.047, 10, 6)
		elif pose == 2 and s < 0.0:
			_st_limb(st, Vector3(s * 0.166, 0.932, 0.005), Vector3(s * 0.196, 0.756, 0.028), 0.046, 0.054, 10, 6)
			_st_limb(st, Vector3(s * 0.196, 0.756, 0.028), Vector3(s * 0.052, 0.952, 0.092), 0.040, 0.046, 10, 6)
		else:
			_st_limb(st, Vector3(s * 0.166, 0.932, 0.005), Vector3(s * 0.188, 0.700, 0.070), 0.046, 0.054, 10, 6)
			_st_limb(st, Vector3(s * 0.188, 0.700, 0.070), Vector3(s * 0.130, 0.600, 0.230), 0.040, 0.047, 10, 6)
	_st_ellipsoid(st, Vector3(0.0, 1.015, -0.006), Vector3(0.084, 0.030, 0.078), Basis.IDENTITY, 10, 5)
	return st.commit()
func _emit_crowd_3d(xf: Array[Transform3D], dim: Array[float]) -> void :
	if xf.is_empty():
		return
	var jacket_colours: Array[Color] = [Color("#14161a"), Color("#1b1f26"), Color("#22262e"), Color("#2b2f38"), Color("#3a3630"), Color("#4a3a30"), Color("#5a4632"), Color("#2a3a33"), Color("#6d2f2f"), Color("#8a8f96"), Color("#c4c8cd"), Color("#33465c")]
	var trouser_colours: Array[Color] = [Color("#12141a"), Color("#1a1c22"), Color("#22262e"), Color("#2d2620"), Color("#0e1013")]
	var skin_colours: Array[Color] = [Color("#d7b192"), Color("#c79a72"), Color("#a87a54"), Color("#e4c2a4"), Color("#8c6141")]
	var hair_colours: Array[Color] = [Color("#141116"), Color("#241d18"), Color("#3a2a1c"), Color("#4c443c"), Color("#0e0c10"), Color("#6b6259")]
	var mats: Array[Material] = []
	for pair in [[0.97, 0.02], [0.98, 0.0], [0.74, 0.0], [0.93, 0.0]]:
		var m: = StandardMaterial3D.new()
		m.albedo_color = Color.WHITE
		m.vertex_color_use_as_albedo = true
		m.roughness = pair[0]
		m.metallic_specular = 0.05
		mats.append(m)
	var legs: = _crowd_legs_mesh()
	var skin: = _crowd_scaled(_crowd_skin_mesh(), Vector3(0.0, 1.185, 0.0), 0.84)
	var hair: = _crowd_scaled(_crowd_hair_mesh(), Vector3(0.0, 1.185, 0.0), 0.84)
	var jacket_colour_set: Array[Color] = []
	var trouser_colour_set: Array[Color] = []
	var skin_colour_set: Array[Color] = []
	var hair_colour_set: Array[Color] = []
	for k in xf.size():
		var d: float = dim[k]
		var sd: float = pow(d, 0.78)
		var jc: Color = jacket_colours[(k * 7) % jacket_colours.size()]
		var tc: Color = trouser_colours[(k * 5) % trouser_colours.size()]
		var sc2: Color = skin_colours[(k * 3) % skin_colours.size()]
		var hc: Color = hair_colours[(k * 11) % hair_colours.size()]
		jacket_colour_set.append(Color(minf(1.0, jc.r * d), minf(1.0, jc.g * d), minf(1.0, jc.b * d)))
		trouser_colour_set.append(Color(minf(1.0, tc.r * d), minf(1.0, tc.g * d), minf(1.0, tc.b * d)))
		skin_colour_set.append(Color(minf(1.0, sc2.r * sd), minf(1.0, sc2.g * sd), minf(1.0, sc2.b * sd)))
		hair_colour_set.append(Color(minf(1.0, hc.r * d), minf(1.0, hc.g * d), minf(1.0, hc.b * d)))
	_add_multimesh(self, "CrowdTrousers", legs, xf, trouser_colour_set, mats[1])
	_add_multimesh(self, "CrowdSkin", skin, xf, skin_colour_set, mats[2])
	_add_multimesh(self, "CrowdHair", hair, xf, hair_colour_set, mats[3])
	for pose in 3:
		var sub_xf: Array[Transform3D] = []
		var sub_colour: Array[Color] = []
		for k in xf.size():
			if (k * 37 + 11) % 3 != pose:
				continue
			sub_xf.append(xf[k])
			sub_colour.append(jacket_colour_set[k])
		_add_multimesh(self, "CrowdJackets%d" % pose, _crowd_torso_pose(pose), sub_xf, sub_colour, mats[0])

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
	var bulk: = 0.96 if jacket else 0.88
	# 骨盆与腹部、胸腔：胸腔上沿留出脖子，不再和头连成一个肉球
	_st_ellipsoid(st, Vector3(0.0, 0.585, -0.035), Vector3(0.158 * bulk, 0.125, 0.138), Basis.IDENTITY, 12, 6)
	_st_ellipsoid(st, Vector3(0.0, 0.690, -0.015), Vector3(0.154 * bulk, 0.150, 0.124 * bulk), Basis.IDENTITY, 12, 6)
	_st_ellipsoid(st, Vector3(0.0, 0.840, 0.0), Vector3(0.170 * bulk, 0.190, 0.116 * bulk), Basis.IDENTITY, 14, 7)
	for sx in [-1.0, 1.0]:
		var s: float = float(sx)
		# 肩头
		_st_ellipsoid(st, Vector3(s * 0.132, 0.948, 0.0), Vector3(0.050, 0.050, 0.064), Basis.IDENTITY, 10, 5)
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
	# v5.3.8：原先是卡通插画贴图（media/screen.jpg），一眼就像游戏。
	# 世锦赛转播的背景是深色赛事背景板 + 金色赛事字标，这里改成程序化暗色板。
	var ink: = _board_material()
	var trim: = _material("#1a2230", 0.55)
	var board_w: = 4.88
	var size: = Vector2(board_w, board_w * 0.5625)
	var center: = Vector3(0, 1.29, 5.56)

	var bezel: = QuadMesh.new()
	bezel.size = size + Vector2(0.09, 0.09)
	var frame: = _panel("StageFrame", bezel, trim)
	frame.position = center - Vector3(0, 0, 0.082)
	frame.rotation.y = PI

	for offset in [0.074, 0.062]:
		var panel: = MeshInstance3D.new()
		var quad: = QuadMesh.new()
		quad.size = size
		panel.mesh = quad
		panel.material_override = ink
		panel.position = center - Vector3(0, 0, offset)
		panel.rotation.y = PI if offset > 0.07 else 0.0
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(panel)

	var brand: = SystemFont.new()
	brand.font_names = PackedStringArray(["Microsoft YaHei", "Arial"])
	brand.font_weight = 700
	_screen_text("LUCID SNOOKER", center - Vector3(0, 0.10, 0.094), 62, 0.0032, Color("#8e703f"), brand)
	_screen_text("WORLD CHAMPIONSHIP", center - Vector3(0, -0.16, 0.094), 26, 0.0024, Color("#4a4438"), brand)


func _board_material() -> ShaderMaterial :
	# Stage54c：纯黑面板在远景里读成“墙上的黑洞”，
	# 改成带上下渐变 + 字标背后暖光晕 + 极轻颗粒的实体背景板。
	var shader: = Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled;
float h21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
void fragment(){
	vec2 uv = UV;
	vec3 c = mix(vec3(.026,.032,.042), vec3(.062,.074,.094), clamp(uv.y,0.,1.));
	vec2 d = (uv - vec2(.5,.54)) * vec2(1.35,2.10);
	float halo = pow(max(0., 1.0 - length(d) * 1.75), 3.0);
	c += vec3(.60,.46,.24) * halo * 0.13;
	float edge = smoothstep(.0,.10,uv.x) * smoothstep(1.,.90,uv.x) * smoothstep(.0,.14,uv.y) * smoothstep(1.,.86,uv.y);
	c *= 0.72 + 0.28 * edge;
	c += vec3(h21(uv * vec2(1920.,1080.) ) - 0.5) * 0.004;
	ALBEDO = c;
}
"""
	var mat: = ShaderMaterial.new()
	mat.shader = shader
	return mat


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
	shader.code = "\r\nshader_type spatial;\r\nrender_mode cull_disabled;\r\nuniform int style=1;\r\nfloat line(float d,float w,float aa){return (1.-smoothstep(max(0.,w-aa),w+aa,abs(d)))*min(1.,w/aa);}\r\nfloat hash2(vec2 p){vec3 t=fract(p.xyx*.1031);t+=dot(t,t.yzx+33.33);return fract((t.x+t.y)*t.z);}\r\nfloat noise2(vec2 p){\r\n\tvec2 q=floor(p),f=fract(p);f=f*f*(3.-2.*f);\r\n\treturn mix(mix(hash2(q),hash2(q+vec2(1.,0.)),f.x),mix(hash2(q+vec2(0.,1.)),hash2(q+vec2(1.)),f.x),f.y)-.5;\r\n}\r\nvarying vec2 bed;\r\nfloat seg(vec2 p,vec2 a,vec2 b){\r\n\tvec2 v=b-a;\r\n\treturn length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.,1.));\r\n}\r\nvoid vertex(){bed=VERTEX.xz;}\r\nvoid fragment(){\r\n\tvec2 box=abs(bed)-vec2(.99,1.92);\r\n\tfloat d=length(max(box,vec2(0.)))+min(max(box.x,box.y),0.);\r\n\tfloat shadow=mix(.29,1.,smoothstep(-.28,.36,d));\r\n\tvec2 p=vec2(abs(bed.x),bed.y);\r\n\tfloat gap=min(seg(p,vec2(0.,-5.18),vec2(2.23,-5.18)),seg(p,vec2(3.8,-3.61),vec2(3.8,3.61)));\r\n\tgap=min(gap,min(seg(p,vec2(2.23,5.18),vec2(3.8,3.61)),seg(p,vec2(0.,5.18),vec2(2.23,5.18))));\r\n\tgap=min(gap,min(seg(p,vec2(2.23,-5.18),vec2(3.18,-5.67)),seg(p,vec2(3.8,-3.61),vec2(4.17,-4.68))));\r\n\tgap=min(gap,min(seg(p,vec2(3.18,-5.67),vec2(4.155,-6.645)),seg(p,vec2(4.17,-4.68),vec2(5.145,-5.655))));\r\n\tvec2 u=abs(bed);\r\n\tvec3 base=vec3(.044,.059,.102);\r\n\tfloat radius=length(bed/vec2(3.45,4.75));\r\n\tfloat pool=exp(-1.52*radius*radius);\r\n\tfloat nap=fract(52.982*fract(dot(floor(bed*212.),vec2(.06711,.00583))))-.5;\r\n\tfloat grain=nap*(1.-smoothstep(.002,.008,length(fwidth(bed))));\r\n\tfloat cloud=noise2(bed*3.)*.043+noise2(bed*27.)*.038+grain*.10;\r\n\tfloat aa=max(.003,length(fwidth(bed))*.62);\r\n\tfloat hem=max(u.x-3.02,u.y-3.99);\r\n\tvec3 cloth=base;\r\n\tif(style==0){\r\n\t\t// Indigo velvet, uninterrupted across the playing floor.\r\n\t\tcloth=mix(base,vec3(.167,.234,.344),pool)*(.98+cloud+.012*sin(bed.y*11.));\r\n\t}else if(style==1){\r\n\t\t// Cut corners echo the perimeter. A fine silver-blue double binding.\r\n\t\tfloat cut=max(hem,(u.x+u.y-6.25)*.707);\r\n\t\tfloat inset=1.-smoothstep(-.005,.005,cut);\r\n\t\tfloat stitch=line(cut+.09,.009,aa)+.48*line(cut+.135,.005,aa);\r\n\t\tcloth=mix(base,(vec3(.111,.148,.211)+vec3(.161,.165,.17)*pool)*(1.+cloud),inset);\r\n\t\tcloth+=vec3(.125,.17,.21)*stitch;\r\n\t}else if(style==2){\r\n\t\t// Claret theatre carpet, shaded border and narrow bronze piping.\r\n\t\tfloat inside=1.-smoothstep(-.01,.01,hem);\r\n\t\tvec3 red=mix(vec3(.16,.049,.089),vec3(.416,.091,.151),pool);\r\n\t\tred*=.76+.24*(1.-smoothstep(-.22,-.19,hem));\r\n\t\tcloth=mix(base,red*(1.+cloud),inside)+vec3(.29,.22,.126)*line(hem+.145,.009,aa);\r\n\t}else{\r\n\t\t// Dark petrol, alternating directional pile and a wide feathered edge.\r\n\t\tfloat h=max(u.x-3.04,u.y-4.08);\r\n\t\tfloat chevron=.015*sin(14.*(bed.y+.62*u.x));\r\n\t\tvec3 teal=mix(vec3(.048,.101,.15),vec3(.098,.286,.302),pool);\r\n\t\tcloth=mix(base,teal*(1.+cloud+chevron),1.-smoothstep(-.46,.16,h));\r\n\t}\r\n\tvec3 spill=vec3(.10,.052,.022)*exp(-gap*8.);\r\n\tif(!OUTPUT_IS_SRGB){cloth=pow(cloth,vec3(2.2));spill=pow(spill,vec3(1.6));}\r\n\tvec2 chair=vec2(abs(bed.x)-2.885,bed.y-3.765);\r\n\tvec2 local_seat=vec2(chair.x-chair.y,chair.x+chair.y)*.7071;\r\n\tshadow*=1.-.84*exp(-pow(length(local_seat/vec2(.55,.46)),3.));\r\n\tshadow*=1.-.8*exp(-pow(length(vec2(abs(bed.x)-2.10,bed.y-4.27))/.28,3.));\r\n\tALBEDO=cloth*shadow*.50;\r\n\tEMISSION=cloth*shadow*.10+spill*.30;\r\n\tROUGHNESS=.98;\r\n\tSPECULAR=.06;\r\n}\r\n"





































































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
	textile.code = "\r\nshader_type spatial;\r\nrender_mode cull_disabled;\r\nvarying vec3 pt;\r\nuniform vec3 tone;\r\nvoid vertex(){pt=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}\r\nvoid fragment(){\r\n\tvec2 v=vec2(pt.x+pt.z*.71,pt.y+pt.z*.63)*730.;\r\n\tfloat speck=fract(52.982*fract(dot(floor(v),vec2(.06711,.00583))))-.5;\r\n\tfloat weave=1.+.13*speck*(1.-smoothstep(.55,2.,length(fwidth(v))));\r\n\tfloat rim=pow(1.-abs(dot(NORMAL,VIEW)),3.);\r\n\tvec3 col=tone*weave*(.7+.3*smoothstep(-.83,-.30,pt.y));\r\n\tALBEDO=OUTPUT_IS_SRGB?col:pow(col,vec3(2.2));\r\n\tEMISSION=ALBEDO*(.05+.04*rim);\r\n\tROUGHNESS=.86;SPECULAR=.14;\r\n}\r\n"
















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
		var desk: = tea.duplicate() as Node3D
		add_child(desk)
		desk.position = Vector3(2.1 * side, FLOOR_Y - 0.018, 4.27)
		desk.scale = Vector3.ONE * 0.00093
	tea.free()
	sofa.free()

func _color_vector(color: Color) -> Vector3:
	return Vector3(color.r, color.g, color.b)

func _chair_theme(index: int) -> Dictionary:
	# 世锦赛选手座椅：深藏青绒面 + 暗木扶手 + 米色靠垫，不再是卡通角色造型。
	if index == 0:
		return {
			"node_name": "PlayerChairA",
			"base": Color("#1f2d44"),
			"cushion": Color("#16233a")
		}
	return {
		"node_name": "PlayerChairB",
		"base": Color("#22304a"),
		"cushion": Color("#19263c")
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
		_chair_ellipsoid(face_root, Vector3(0.0, 0.002, 0.078), Vector3(0.207, 0.112, 0.012), Color("#c4d4de"))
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
