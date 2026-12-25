class_name ChalkRig
extends Node3D



signal finished

const CUBE: = 0.0242
const TIP_R: = 0.00475
const LEAN: = 0.42
const CHALK_YAW: = 0.3

const ARRIVE: = 0.26
const SCRUB: = 2.2
const DEPART: = 0.3
const STROKE: = 0.44
const AMP: = 0.0048

const C_POWDER: = Color("#4a90cf")
const C_POWDER_WORN: = Color("#8cc3e8")
const C_PAPER: = Color("#252c34")
const C_TIP_DRY: = Color("#6d8ea2")
const C_TIP_WET: = Color("#5ca8da")

enum Phase{IDLE, ARRIVE, SCRUB, DEPART, HOLD, DONE}

var cam: Camera3D
var holder: Node3D
var chalk_node: Node3D
var dust: CPUParticles3D
var crumb: CPUParticles3D
var powder_mat: StandardMaterial3D
var tip_mat: StandardMaterial3D
var powder_skin_mat: StandardMaterial3D
var audio: AudioStreamPlayer
var cam_eye: = Vector3.ZERO
var cam_look: = Vector3.ZERO

var built: = false
var playing: = false
var phase: = Phase.IDLE
var clock: = 0.0
var turn: = 0

func open(point: Vector3, facing: Vector2) -> void :
	if not built:
		_build()
	playing = true
	phase = Phase.ARRIVE
	clock = 0.0
	turn = 0
	visible = true
	var yaw: = atan2(facing.x, facing.y)
	global_transform = Transform3D(Basis(Vector3.UP, yaw), point + Vector3(0, 0.3, 0))
	holder.rotation = Vector3(LEAN, 0.0, 0.06)
	chalk_node.position = Vector3(0, 0.016, 0)
	chalk_node.rotation = Vector3(0.0, CHALK_YAW, 0.0)
	_aim_camera()
	if cam:
		cam.current = true
	if dust:
		dust.emitting = false
	if crumb:
		crumb.emitting = false
	if tip_mat:
		tip_mat.albedo_color = C_TIP_DRY
	if powder_skin_mat:
		powder_skin_mat.albedo_color.a = 0.0
	if audio and audio.stream:
		audio.play()

func close() -> void :
	playing = false
	phase = Phase.IDLE
	visible = false
	if audio:
		audio.stop()

func _ready() -> void :
	if not built:
		_build()

func _build() -> void :
	built = true

	holder = Node3D.new()
	holder.name = "CueHead"
	add_child(holder)


	var ash: = ShaderMaterial.new()
	ash.shader = preload("res://cue_ash.gdshader")
	ash.set_shader_parameter("wood_light", Color(0.88, 0.79, 0.64))
	ash.set_shader_parameter("wood_dark", Color(0.64, 0.52, 0.36))
	ash.set_shader_parameter("streak_tint", Color(0.30, 0.20, 0.11))
	ash.set_shader_parameter("streak_strength", 0.62)
	ash.set_shader_parameter("fiber_frequency", 18.0)
	ash.set_shader_parameter("roughness_low", 0.26)
	ash.set_shader_parameter("roughness_high", 0.43)
	ash.set_shader_parameter("sheen", 0.48)
	ash.set_shader_parameter("splice_strength", 0.0)
	var brass: = _mat(Color("#e6c47e"), 0.22)
	brass.metallic = 0.90
	brass.metallic_specular = 0.56
	tip_mat = _mat(C_TIP_DRY, 0.82)


	_cyl(holder, Vector3(0, -0.00275, 0), 0.0045, 0.0047, 0.0055, tip_mat, 48)
	var nose: = SphereMesh.new()
	nose.radius = 0.0045
	nose.height = 0.009
	nose.radial_segments = 24
	nose.rings = 12
	var nose_node: = MeshInstance3D.new()
	nose_node.mesh = nose
	nose_node.material_override = tip_mat
	nose_node.position = Vector3(0, -0.0002, 0)
	nose_node.scale = Vector3(1.0, 0.4, 1.0)
	holder.add_child(nose_node)

	_cyl(holder, Vector3(0, -0.01025, 0), 0.0048, 0.00476, 0.011, brass, 48)

	var seam: = _mat(Color("#232a2e"), 0.55)
	_cyl(holder, Vector3(0, -0.0056, 0), 0.00478, 0.00478, 0.0005, seam, 48)
	_cyl(holder, Vector3(0, -0.01585, 0), 0.00479, 0.00479, 0.0005, seam, 48)

	_cyl(holder, Vector3(0, -0.12575, 0), 0.00476, 0.0076, 0.22, ash, 48)


	powder_skin_mat = StandardMaterial3D.new()
	powder_skin_mat.albedo_color = Color(C_POWDER.r, C_POWDER.g, C_POWDER.b, 0.0)
	powder_skin_mat.roughness = 1.0
	powder_skin_mat.metallic_specular = 0.05
	powder_skin_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	powder_skin_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	powder_skin_mat.emission_enabled = true
	powder_skin_mat.emission = C_POWDER * 0.07

	powder_skin_mat.albedo_texture = _blotch(128, 3317)
	powder_skin_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var skin_nose: = SphereMesh.new()
	skin_nose.radius = 0.00456
	skin_nose.height = 0.00912
	skin_nose.radial_segments = 24
	skin_nose.rings = 12
	var skin_node: = MeshInstance3D.new()
	skin_node.mesh = skin_nose
	skin_node.material_override = powder_skin_mat
	skin_node.position = Vector3(0, -0.0002, 0)
	skin_node.scale = Vector3(1.0, 0.4, 1.0)
	skin_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(skin_node)
	var skin_rim: = _cyl(holder, Vector3(0, -0.003, 0), 0.00458, 0.00462, 0.005, powder_skin_mat, 40)
	skin_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


	chalk_node = Node3D.new()
	chalk_node.name = "Chalk"
	add_child(chalk_node)
	var powder_h: = 0.5
	powder_mat = _mat(Color(1, 1, 1), 0.97)
	powder_mat.albedo_texture = _speckle(Image.create(48, 48, false, Image.FORMAT_RGB8), C_POWDER, 0.045, 5)
	powder_mat.emission_enabled = true
	powder_mat.emission = C_POWDER * 0.13
	powder_mat.emission_energy_multiplier = 1.0
	powder_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	powder_mat.metallic_specular = 0.12
	powder_mat.normal_enabled = true
	powder_mat.normal_texture = _grain_normal(160)
	powder_mat.uv1_triplanar = true
	powder_mat.uv1_scale = Vector3(330, 330, 330)
	var paper_mat: = _mat(Color(1, 1, 1), 0.66)
	paper_mat.albedo_texture = _speckle(Image.create(32, 32, false, Image.FORMAT_RGB8), C_PAPER, 0.014, 9)
	paper_mat.emission_enabled = true
	paper_mat.emission = C_PAPER * 0.05
	paper_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	paper_mat.metallic_specular = 0.22

	var ph: = CUBE * powder_h

	var hx: = CUBE * 0.5
	var chips: = []
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var rr: float = 0.0033 + 0.0005 * (sx * sz)
			chips.append({
				"c": Vector3(sx * (hx + rr * 0.62), - ph * 0.05, sz * (hx + rr * 0.62)), 
				"r": rr, 
				"d": 0.0016})

	chips.append({"c": Vector3(hx + 0.0014, ph * 0.42, - hx * 0.1), "r": 0.0024, "d": 0.00055})
	chips.append({"c": Vector3( - hx * 0.98, ph * 0.3, hx + 0.0015), "r": 0.0021, "d": 0.00045})

	chips.append({"c": Vector3(hx * 0.12, ph * 0.66, - (hx + 0.0018)), "r": 0.0024, "d": 0.0004})
	chips.append({"c": Vector3( - hx * 0.2, ph * 0.3, hx + 0.0018), "r": 0.0022, "d": 0.00038})
	chips.append({"c": Vector3( - hx * 0.52, ph * 0.52, - (hx + 0.0014)), "r": 0.0018, "d": 0.00034})
	chips.append({"c": Vector3(hx * 0.44, ph * 0.2, hx + 0.0014), "r": 0.0016, "d": 0.0003})

	chips.append({"c": Vector3(hx * 0.24, -0.0026, - hx * 0.18), "r": 0.003, "d": 0.00028})
	chips.append({"c": Vector3( - hx * 0.32, -0.0026, hx * 0.28), "r": 0.0028, "d": 0.00024})
	var powder_mesh: = _carved_box(Vector3(CUBE, ph, CUBE), 0.0004, chips, 0.00018, 5, 18, false)
	var powder_node: = MeshInstance3D.new()
	powder_node.mesh = powder_mesh
	powder_node.material_override = powder_mat
	powder_node.position = Vector3(0, ph * 0.5, 0)
	chalk_node.add_child(powder_node)


	var paper_chips: = [
		{"c": Vector3( - CUBE * 0.52, CUBE * 0.34, - CUBE * 0.52), "r": 0.0026, "d": 0.0005}, 
		{"c": Vector3(CUBE * 0.52, CUBE * 0.62, CUBE * 0.52), "r": 0.0022, "d": 0.0004}, 
	]
	var paper_mesh: = _carved_box(Vector3(CUBE * 1.008, CUBE * (1.0 - powder_h), CUBE * 1.008), 
		0.00028, paper_chips, 6e-05, 17, 12, false)
	var paper_node: = MeshInstance3D.new()
	paper_node.mesh = paper_mesh
	paper_node.material_override = paper_mat
	paper_node.position = Vector3(0, CUBE * (powder_h + (1.0 - powder_h) * 0.5), 0)
	chalk_node.add_child(paper_node)


	var seal: = _carved_box(Vector3(CUBE * 1.018, CUBE * 0.014, CUBE * 1.018), 0.00022, [], 4e-05, 23, 6, false)
	var seal_node: = MeshInstance3D.new()
	seal_node.mesh = seal
	seal_node.material_override = paper_mat
	seal_node.position = Vector3(0, CUBE * 0.998, 0)
	chalk_node.add_child(seal_node)

	_box(chalk_node, Vector3(0, CUBE * 0.742, 0), 
		Vector3(CUBE * 1.024, CUBE * 0.006, CUBE * 1.024), paper_mat)

	var logo: = _logo_texture()
	if logo:
		var aspect: = float(logo.get_width()) / float(logo.get_height())
		_label(logo, aspect, Vector3(0, CUBE * 1.0085, 0), CUBE * 0.58, Vector3( - PI * 0.5, PI - 0.704, 0))
		_label(logo, aspect, Vector3(0, CUBE * 0.858, - CUBE * 0.5145), CUBE * 0.56, Vector3(0, PI, 0))


	var dot: = _soft_dot(32)
	dust = _puffs(dot, 0.55, 30, 0.0013, 0.42)
	crumb = _puffs(dot, 0.85, 12, 0.0019, 0.22)
	crumb.one_shot = true
	crumb.explosiveness = 0.9

	cam = Camera3D.new()
	cam.fov = 26.0
	cam.near = 0.008
	cam.far = 12.0
	add_child(cam)

	audio = AudioStreamPlayer.new()
	audio.stream = _make_scrub()
	audio.volume_db = -9.0
	add_child(audio)
	visible = false


func _aim_camera() -> void :
	if not cam:
		return
	var basis: = holder.global_transform.basis
	var axis: = (basis * Vector3.UP).normalized()
	var side: = Vector3.UP.cross(axis).normalized()
	var front: = axis.cross(side).normalized()
	var face: = holder.global_transform.origin
	cam_eye = face + side * 0.118 + front * 0.162 + Vector3.UP * 0.068
	cam_look = face + axis * 0.004
	cam.look_at_from_position(cam_eye, cam_look, Vector3.UP)

func _process(delta: float) -> void :
	if not playing:
		return
	clock += delta
	match phase:
		Phase.ARRIVE:
			_pose_arrive(clampf(clock / ARRIVE, 0.0, 1.0))
			if clock >= ARRIVE:
				phase = Phase.SCRUB
				clock = 0.0
				dust.emitting = true
				crumb.restart()
		Phase.SCRUB:
			_pose_scrub(clock)
			if clock >= SCRUB:
				phase = Phase.DEPART
				clock = 0.0
				dust.emitting = false
		Phase.DEPART:
			_pose_depart(clampf(clock / DEPART, 0.0, 1.0))
			if clock >= DEPART:
				phase = Phase.HOLD
				clock = 0.0
		Phase.HOLD:

			if clock >= 0.1:
				visible = false
				phase = Phase.DONE
				finished.emit()
		Phase.DONE:
			playing = false
			phase = Phase.IDLE

func _pose_arrive(u: float) -> void :
	var k: = 1.0 - (1.0 - u) * (1.0 - u)

	var settle: = 0.00045 * sin(TAU * 1.6 * u) * (1.0 - u) * (1.0 - u)
	chalk_node.position = Vector3(0, lerpf(0.016, 0.0, k) + settle, 0)
	chalk_node.rotation = Vector3(lerpf(0.06, 0.0, k), CHALK_YAW, lerpf(0.05, 0.0, k))
	_sync_dust()

func _pose_scrub(t: float) -> void :
	var w: = TAU / STROKE

	var ph: = w * t + 0.16 * sin(2.0 * w * t)
	var s: = sin(ph)
	var c: = cos(ph)
	var jitter_x: = 0.00014 * sin(6.7 * t + 0.6) + 9e-05 * sin(11.9 * t + 2.1)
	var jitter_y: = 7e-05 * sin(9.3 * t + 1.2)

	var grind: = 5.5e-05 * sin(39.0 * t) + 3e-05 * sin(61.0 * t + 1.7)
	var x: = AMP * s + jitter_x + grind * 0.7
	var press: = 0.00042 * absf(s)

	var seat: = -0.0005 * sin(PI * clampf(t / 0.18, 0.0, 1.0))
	var y: = jitter_y - press + seat + grind

	var z: = 0.00022 * sin(2.0 * w * t + 0.4) + 0.00032 * s
	chalk_node.position = Vector3(x, y, z)
	var tilt: = - AMP * w * c * 3.2
	chalk_node.rotation = Vector3(
		0.05 * cos(2.0 * w * t) + 0.06 * sin(9.3 * t) + 0.004 * sin(27.0 * t), 
		CHALK_YAW + 0.1 * sin(0.5 * w * t) - 0.05 * c, 
		tilt + 0.0035 * sin(33.0 * t + 0.8))

	holder.rotation = Vector3(LEAN + 0.0016 * press * 1000.0, 0.0, 0.06 + 0.0016 * x * 60.0)
	_sync_dust()

	var now_turn: = int(floor((ph + PI * 0.5) / PI))
	if now_turn != turn:
		turn = now_turn
		crumb.restart()

	var prog: = clampf(t / SCRUB, 0.0, 1.0)
	if tip_mat:
		tip_mat.albedo_color = C_TIP_DRY.lerp(C_TIP_WET, prog * 0.9)
	if powder_skin_mat:
		var grow: = smoothstep(0.04, 0.85, prog)
		powder_skin_mat.albedo_color = Color(C_POWDER.lerp(C_POWDER_WORN, grow * 0.55).r, C_POWDER.lerp(C_POWDER_WORN, grow * 0.55).g, C_POWDER.lerp(C_POWDER_WORN, grow * 0.55).b, grow * 0.86)

	if cam and cam_eye != Vector3.ZERO:
		var drift: = Vector3(
			0.00055 * sin(1.7 * t + 0.4), 
			0.00042 * sin(1.31 * t + 1.9), 
			0.00035 * sin(2.1 * t + 2.7))
		cam.look_at_from_position(cam_eye + drift, cam_look, Vector3.UP)

func _pose_depart(u: float) -> void :
	var k: = u * u

	var ease_out: = sin(PI * clampf(u, 0.0, 1.0))
	chalk_node.position = Vector3(
		lerpf(0.0, 0.006, k) + 0.0002 * ease_out, 
		lerpf(0.0, 0.02, k) + 0.00018 * ease_out, 
		lerpf(0.0, -0.004, k))
	chalk_node.rotation = Vector3(
		lerpf(-0.05, -0.16, k) - 0.01 * ease_out, 
		CHALK_YAW + 0.12 * k, 
		lerpf(0.0, 0.1, k) + 0.012 * ease_out)
	holder.rotation = Vector3(lerpf(LEAN, LEAN - 0.004, k), 0.0, 0.06)
	_sync_dust()
	if cam and cam_eye != Vector3.ZERO:
		cam.look_at_from_position(cam_eye, cam_look, Vector3.UP)

func _sync_dust() -> void :
	var at: = chalk_node.global_position
	if dust:
		dust.global_position = at + Vector3(0, -0.0009, 0)
	if crumb:
		crumb.global_position = at + Vector3(0, -0.0012, 0)



func _mat(color: Color, roughness: float) -> StandardMaterial3D:
	var material: = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return material

func _cyl(parent: Node3D, at: Vector3, top: float, bottom: float, height: float, material: Material, segments: int) -> MeshInstance3D:
	var shape: = CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	shape.radial_segments = segments
	shape.rings = 1
	var node: = MeshInstance3D.new()
	node.mesh = shape
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node




func _carved_box(size: Vector3, r: float, chips: Array, amp: float, seed_value: int, subdiv: int, _split_worn: bool) -> ArrayMesh:
	var h: = size * 0.5
	var ih: = Vector3(maxf(h.x - r, 0.0), maxf(h.y - r, 0.0), maxf(h.z - r, 0.0))
	var body: = SurfaceTool.new()
	body.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in 3:
		var t1: = (a + 1) % 3
		var t2: = (a + 2) % 3
		for side in [-1.0, 1.0]:
			var grid: = []
			for i in subdiv + 1:
				var row: = []
				for j in subdiv + 1:
					var p0: = Vector3.ZERO
					p0[a] = side * h[a]

					var ti: = -1.0 + 2.0 * float(i) / float(subdiv)
					var tj: = -1.0 + 2.0 * float(j) / float(subdiv)
					var ui: = signf(ti) * (1.0 - pow(1.0 - absf(ti), 2.0))
					var uj: = signf(tj) * (1.0 - pow(1.0 - absf(tj), 2.0))
					p0[t1] = ui * h[t1]
					p0[t2] = uj * h[t2]
					var clamped: = Vector3(
						clampf(p0.x, - ih.x, ih.x), 
						clampf(p0.y, - ih.y, ih.y), 
						clampf(p0.z, - ih.z, ih.z))
					var dir: = p0 - clamped
					if dir.length_squared() < 1e-14:
						dir = Vector3.ZERO
						dir[a] = side
					var n0: = dir.normalized()
					var disp: = _cav_disp(p0, chips, amp, seed_value)
					var pos: = clamped + n0 * (r + disp)

					var tbx: = n0.cross(Vector3.UP)
					if tbx.length_squared() < 1e-08:
						tbx = n0.cross(Vector3.RIGHT)
					tbx = tbx.normalized()
					var tby: = n0.cross(tbx).normalized()
					var e: = 0.0004
					var gx: = (_cav_disp(p0 + tbx * e, chips, amp, seed_value)
						- _cav_disp(p0 - tbx * e, chips, amp, seed_value)) / (2.0 * e)
					var gy: = (_cav_disp(p0 + tby * e, chips, amp, seed_value)
						- _cav_disp(p0 - tby * e, chips, amp, seed_value)) / (2.0 * e)
					var nrm: = (n0 - tbx * gx - tby * gy).normalized()
					row.append([pos, nrm])
				grid.append(row)
			for i in subdiv:
				for j in subdiv:
					var quad: = [grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]]
					for tri in [[0, 1, 2], [0, 2, 3]]:
						var va: Array = quad[tri[0]]
						var vb: Array = quad[tri[1]]
						var vc: Array = quad[tri[2]]
						var pa: Vector3 = va[0]
						var pb: Vector3 = vb[0]
						var pc: Vector3 = vc[0]

						var centroid: = (pa + pb + pc) / 3.0
						var gn: = (pb - pa).cross(pc - pa)
						if gn.dot(centroid) < 0.0:
							var tmp: = vb
							vb = vc
							vc = tmp
						for v in [va, vb, vc]:
							body.set_normal(v[1])
							body.set_color(Color.WHITE)
							body.add_vertex(v[0])
	return body.commit()


func _cav_disp(p: Vector3, chips: Array, amp: float, seed_value: int) -> float:
	var d: = amp * (_fbm(p * 620.0, seed_value) - 0.5) * 2.0

	d += amp * 1.4 * (_fbm(p * 68.0, seed_value + 11) - 0.5) * 2.0

	d += amp * 1.35 * (_fbm(p * 235.0, seed_value + 23) - 0.5) * 2.0
	for chip in chips:
		var c: Vector3 = chip["c"]
		var rr: float = chip["r"]
		var dist: = (p - c).length()
		if dist < rr:
			d -= float(chip["d"]) * smoothstep(1.0, 0.0, dist / rr)
	return d


func _cav_gradient(p: Vector3, chips: Array) -> Vector3:
	var g: = Vector3.ZERO
	for chip in chips:
		var c: Vector3 = chip["c"]
		var rr: float = chip["r"]
		var v: = p - c
		var dist: = v.length()
		if dist < rr and dist > 1e-07:
			var x: = dist / rr
			g += v.normalized() * (6.0 * float(chip["d"]) * x * (1.0 - x) / rr)
	return g

func _fbm(p: Vector3, seed_value: int) -> float:
	var total: = 0.0
	var weight: = 0.5
	var q: = p
	for o in 3:
		total += weight * _vnoise(q, seed_value + o * 37)
		q *= 2.03
		weight *= 0.5
	return total / 0.875

func _vnoise(p: Vector3, seed_value: int) -> float:
	var xi: = int(floor(p.x))
	var yi: = int(floor(p.y))
	var zi: = int(floor(p.z))
	var fx: = p.x - float(xi)
	var fy: = p.y - float(yi)
	var fz: = p.z - float(zi)
	var ux: = fx * fx * (3.0 - 2.0 * fx)
	var uy: = fy * fy * (3.0 - 2.0 * fy)
	var uz: = fz * fz * (3.0 - 2.0 * fz)
	var c000: = _hash3(xi, yi, zi, seed_value)
	var c100: = _hash3(xi + 1, yi, zi, seed_value)
	var c010: = _hash3(xi, yi + 1, zi, seed_value)
	var c110: = _hash3(xi + 1, yi + 1, zi, seed_value)
	var c001: = _hash3(xi, yi, zi + 1, seed_value)
	var c101: = _hash3(xi + 1, yi, zi + 1, seed_value)
	var c011: = _hash3(xi, yi + 1, zi + 1, seed_value)
	var c111: = _hash3(xi + 1, yi + 1, zi + 1, seed_value)
	var x00: = lerpf(c000, c100, ux)
	var x10: = lerpf(c010, c110, ux)
	var x01: = lerpf(c001, c101, ux)
	var x11: = lerpf(c011, c111, ux)
	return lerpf(lerpf(x00, x10, uy), lerpf(x01, x11, uy), uz)

func _hash3(x: int, y: int, z: int, seed_value: int) -> float:
	var n: = x * 374761393 + y * 668265263 + z * 1274126177 + seed_value * 2654435761
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	n = n & 2147483647
	return float(n % 100003) / 100003.0

func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var shape: = BoxMesh.new()
	shape.size = size
	var node: = MeshInstance3D.new()
	node.mesh = shape
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node


func _label(tex: Texture2D, aspect: float, at: Vector3, width: float, euler: Vector3) -> MeshInstance3D:
	var shape: = QuadMesh.new()
	shape.size = Vector2(width, width / aspect)
	var material: = StandardMaterial3D.new()
	material.albedo_texture = tex
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	material.roughness = 0.62
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node: = MeshInstance3D.new()
	node.mesh = shape
	node.material_override = material
	node.position = at
	node.rotation = euler
	chalk_node.add_child(node)
	return node

func _logo_texture() -> Texture2D:
	var path: = "res://assets/chalk_logo.png"
	var texture: = load(path) as Texture2D
	if texture != null:
		return texture
	if not FileAccess.file_exists(path):
		return null
	var image: = Image.new()
	if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		return null
	if image.is_compressed():
		image.decompress()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _grain_wood() -> ImageTexture:
	var w: = 96
	var h: = 384
	var image: = Image.create(w, h, false, Image.FORMAT_RGB8)
	var rng: = RandomNumberGenerator.new()
	rng.seed = 4711
	var dark: = Color("#cfa877")
	var light: = Color("#e8cfa6")
	var lines: = []
	for i in 26:
		lines.append({
			"x": rng.randf() * w, 
			"w": rng.randf_range(0.8, 4.6), 
			"a": rng.randf_range(0.1, 0.34), 
		})
	for y in h:
		for x in w:
			var grain: = 0.0
			for l in lines:
				var dx: = absf(float(x) - float(l["x"]))
				if dx < 3.0:
					grain += l["a"] * (1.0 - dx / 3.0)
			var tone: = clampf(grain * 0.62 + rng.randf_range(-0.03, 0.03) + 0.19, 0.0, 1.0)
			image.set_pixel(x, y, dark.lerp(light, 1.0 - tone))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _grain_normal(size: int) -> ImageTexture:
	var rng: = RandomNumberGenerator.new()
	rng.seed = 771
	var heights: = []
	heights.resize(size * size)
	for i in size * size:
		heights[i] = rng.randf()

	for pass_index in 2:
		var next: = []
		next.resize(size * size)
		for y in size:
			for x in size:
				var sum: = 0.0
				var count: = 0
				for oy in [-1, 0, 1]:
					for ox in [-1, 0, 1]:
						var nx: int = (x + ox + size) % size
						var ny: int = (y + oy + size) % size
						sum += heights[ny * size + nx]
						count += 1
				next[y * size + x] = sum / float(count)
		heights = next
	var image: = Image.create(size, size, false, Image.FORMAT_RGB8)
	var strength: = 1.45
	for y in size:
		for x in size:
			var hl: float = heights[y * size + (x - 1 + size) % size]
			var hr: float = heights[y * size + (x + 1) % size]
			var hu: float = heights[((y - 1 + size) % size) * size + x]
			var hd: float = heights[((y + 1) % size) * size + x]
			var n: = Vector3((hl - hr) * strength, (hu - hd) * strength, 1.0).normalized()
			image.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _speckle(image: Image, base: Color, amp: float, seed_value: int) -> ImageTexture:
	var rng: = RandomNumberGenerator.new()
	rng.seed = seed_value
	for y in image.get_height():
		for x in image.get_width():
			var n: = rng.randf_range( - amp, amp)
			image.set_pixel(x, y, Color(
				clampf(base.r + n, 0.0, 1.0), 
				clampf(base.g + n, 0.0, 1.0), 
				clampf(base.b + n, 0.0, 1.0)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _blotch(size: int, seed_value: int) -> ImageTexture:
	var small: = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var rng: = RandomNumberGenerator.new()
	rng.seed = seed_value
	for y in 16:
		for x in 16:
			var a: = 0.42 + 0.58 * rng.randf()
			small.set_pixel(x, y, Color(1, 1, 1, a))
	small.resize(size, size, Image.INTERPOLATE_BILINEAR)
	small.generate_mipmaps()
	return ImageTexture.create_from_image(small)

func _soft_dot(size: int) -> ImageTexture:
	var image: = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half: = float(size) * 0.5
	for y in size:
		for x in size:
			var dx: = (float(x) + 0.5 - half) / half
			var dy: = (float(y) + 0.5 - half) / half
			var d: = sqrt(dx * dx + dy * dy)
			var a: = clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			image.set_pixel(x, y, Color(1, 1, 1, a))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _puffs(dot: Texture2D, lifetime: float, amount: int, size: float, alpha: float) -> CPUParticles3D:
	var node: = CPUParticles3D.new()
	node.emitting = false
	node.one_shot = false
	node.amount = amount
	node.lifetime = lifetime
	node.local_coords = false
	node.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	node.emission_sphere_radius = 0.0016
	node.direction = Vector3(0, -1, 0)
	node.spread = 55.0
	node.gravity = Vector3(0, -0.55, 0)
	node.initial_velocity_min = 0.004
	node.initial_velocity_max = 0.026
	node.scale_amount_min = 0.7
	node.scale_amount_max = 1.8
	node.damping_min = 0.03
	node.damping_max = 0.14
	var quad: = QuadMesh.new()
	quad.size = Vector2(size, size)
	var material: = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.albedo_texture = dot
	material.albedo_color = Color(0.9, 0.94, 1.0, alpha)
	material.vertex_color_use_as_albedo = true
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	quad.material = material
	node.mesh = quad
	var ramp: = Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.0))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	ramp.add_point(0.2, Color(1, 1, 1, 1.0))
	ramp.add_point(0.7, Color(1, 1, 1, 0.5))
	node.color_ramp = ramp
	add_child(node)
	return node


func _make_scrub() -> AudioStreamWAV:
	var rate: = 22050
	var total: = int(rate * (ARRIVE + SCRUB + DEPART + 0.4))
	var data: = PackedByteArray()
	data.resize(total * 2)
	var rng: = RandomNumberGenerator.new()
	rng.seed = 20261216
	var prev: = 0.0
	var w: = TAU / STROKE
	var start: = ARRIVE
	for i in total:
		var time: = float(i) / float(rate)
		var env: = 0.0
		if time > start and time < start + SCRUB:
			var local: = time - start
			env = 0.32 + 0.68 * absf(sin(w * local))
			env *= smoothstep(0.0, 0.05, local) * (1.0 - smoothstep(SCRUB - 0.06, SCRUB, local))
			env *= 0.85
		var noise: = rng.randf_range(-1.0, 1.0)
		var value: = lerpf(prev, noise, 0.58) * env
		prev = noise
		data.encode_s16(i * 2, clampi(int(value * 30000.0), -32768, 32767))
	var stream: = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = data
	return stream
