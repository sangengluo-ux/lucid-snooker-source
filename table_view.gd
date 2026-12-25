extends "res://base_view.gd"

var sector_material: = ShaderMaterial.new()
var sector_plane: = PlaneMesh.new()
var old_mesh: Mesh
var old_material: Material
var hint: = Label.new()
var last_ball: = -1
var last_limit: = INF
var last_tick: = -100
var last_dir: = Vector2.ZERO
var crowd_mats: Array[ShaderMaterial] = []
var crowd_excite: = 0.0
var crowd_ready: = false

func _ready() -> void :
	super._ready()
	old_mesh = object_line.mesh
	old_material = object_line.material_override
	sector_material.shader = preload("res://fan.gdshader")
	sector_material.render_priority = -3
	sector_plane.size = Vector2(2.0 * Table.HALF_LENGTH, 2.0 * Table.HALF_WIDTH)
	sector_plane.center_offset = Vector3(0, 0.0072, 0)
	var layer: = CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	layer.add_child(hint)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.offset_left = 28
	hint.offset_right = 330
	hint.offset_top = -224
	hint.offset_bottom = -190
	hint.text = "F 取消拉杆"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var font: = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC"])
	hint.add_theme_font_override("font", font)
	hint.add_theme_font_size_override("font_size", 19)
	hint.add_theme_color_override("font_color", Color("#fff2be"))
	var bg: = StyleBoxFlat.new()
	bg.bg_color = Color(0.025, 0.043, 0.065, 0.88)
	bg.set_corner_radius_all(7)
	hint.add_theme_stylebox_override("normal", bg)
	hint.hide()
	process_priority = 50
	_finish_room()

func _process(delta: float) -> void :
	_update_crowd(delta)
	var game = get_tree().current_scene
	if game and game.model: _roll_returns(game, delta)
	_settle_fan(delta)
	hint.visible = game != null and game.charging and not game.menu.visible and not game.shot_in_progress

func cheer(strength: float = 1.0) -> void :
	crowd_excite = maxf(crowd_excite, strength)

func _update_crowd(delta: float) -> void :
	if crowd_excite <= 0.0:
		return
	crowd_excite = maxf(0.0, crowd_excite - delta * 0.38)
	for mat in crowd_mats:
		mat.set_shader_parameter("excite", crowd_excite)

func show_pot_guide(contact: AimGeometry.Contact, limit: = INF, power: float = 0.6, shot_speed: float = 4.05) -> void :
	var direction: = contact.object_direction.normalized()
	var center: = contact.object_center
	var angle: = 0.0
	var reach: = 0.0
	if contact.ball >= 0 and direction.length_squared() > 0.99:
		var line: = AimGeometry.pot_line(center, direction)
		angle = AimGeometry.pot_spread(contact, line.start.distance_to(line.finish), power)
		reach = AimGeometry.fan_reach(contact, power, shot_speed, limit)
	if angle <= 0.0 or limit <= R or reach < 0.03:
		if object_line.mesh == sector_plane:
			object_line.mesh = old_mesh
			object_line.material_override = old_material
		last_ball = -1
		last_dir = Vector2.ZERO
		target_ring.hide()
		super.show_pot_guide(contact, limit, power, shot_speed)
		return
	var same: = last_ball == contact.ball and last_dir.dot(direction) > 0.996 and object_line.visible
	if not same:
		shown_range = reach
	target_reach = reach
	last_ball = contact.ball
	last_dir = direction
	ghost.position = _on_table(contact.cue_center, 0.0015)
	ghost.show()
	target_ring.position = _on_table(center, 0.0015)
	target_ring.show()
	for edge in fan_edges:
		edge.hide()
	if object_line.mesh != sector_plane:
		object_line.mesh = sector_plane
		object_line.material_override = sector_material
	sector_material.set_shader_parameter("center_xz", center)
	sector_material.set_shader_parameter("heading", direction)
	sector_material.set_shader_parameter("spread", tan(angle))
	sector_material.set_shader_parameter("reach", shown_range)
	sector_material.set_shader_parameter("fade_length", maxf(0.03, reach))
	object_line.show()

var shown_range: = 0.5
var target_reach: = 0.5
func _settle_fan(delta: float):
	if last_ball < 0: return
	if absf(target_reach - shown_range) > 0.0004:
		shown_range = lerpf(shown_range, target_reach, 1.0 - exp( - delta * 26.0))
		if absf(target_reach - shown_range) < 0.0006:
			shown_range = target_reach
		sector_material.set_shader_parameter("reach", shown_range)

func _finish_room():
	var table = find_child("TableUltra", true, false)
	for sx in [-1.0, 0.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var bind: = MeshInstance3D.new()
			var ring: = TorusMesh.new()
			ring.inner_radius = 0.02815
			ring.outer_radius = 0.0309
			ring.rings = 64
			ring.ring_segments = 12
			bind.mesh = ring
			bind.scale = Vector3(1.0, 1.08, 1.0)
			bind.position = Vector3(sx * 1.819903 if sx != 0 else - 0.00146, - 0.1035, sz * (0.92297 if sx != 0 else 0.935))
			var leather: = StandardMaterial3D.new()
			leather.albedo_color = Color("#baa88d")
			leather.roughness = 0.82
			bind.material_override = leather
			bind.name = "NetBinding"
			bind.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			table.add_child(bind)
	var boards = []
	var span: = 0.0
	for i in [2, 3, 4]:
		var panel = find_child("Board" + str(i), true, false)
		boards.append(panel)
		span += panel.mesh.size.x
	var cursor: = 0.0
	var shared: Shader = Shader.new()
	var src: String = boards[0].material_override.shader.code
	var image_func: = "vec3 screen_image(sampler2D tex,vec2 coords){\r\n vec2 dims=vec2(textureSize(tex,0));\r\n float aspect=dims.x/dims.y;\r\n if(aspect>7.0) return texture(tex,coords).rgb;\r\n // Fit each compact poster at native aspect left of the trophy.\r\n float anchor=aspect<3.0 ? .335 : (aspect<4.1 ? .332 : .424);\r\n float factor=span/aspect;\r\n vec2 p=vec2((coords.x-anchor)*factor+.5,coords.y);\r\n vec3 ink=texture(tex,clamp(p,vec2(.0002),vec2(.9998))).rgb;\r\n float outside=max(-p.x,p.x-1.);\r\n vec3 paper=texture(tex,vec2(p.x<.5?.001:.999,.1)).rgb;\r\n return mix(ink,paper,smoothstep(0.,.06,outside));\r\n}\r\n"













	shared.code = src.left(src.find("vec3 screen_image")) + image_func + src.substr(src.find("void fragment()"))
	for panel in boards:
		var mat: ShaderMaterial = panel.material_override
		var params = {}
		for key in ["poster", "prior", "blend"]: params[key] = mat.get_shader_parameter(key)
		mat.shader = shared
		for key in params: mat.set_shader_parameter(key, params[key])
		mat.set_shader_parameter("span", span / 0.94)
		mat.set_shader_parameter("portion", Vector2(cursor, panel.mesh.size.x) / span)
		cursor += panel.mesh.size.x
	_stands()

func _stands():
	var stands = []
	var arrays = []
	for i in 8:
		var node = find_child("Stand" + str(i), true, false)
		stands.append(node)
		arrays.append(node.mesh.surface_get_arrays(0))
	var seats = load("res://arena_audience.png") if ResourceLoader.exists("res://arena_audience.png") else stands[2].material_override.albedo_texture
	var corner = stands[3].material_override.albedo_texture
	var tunnel = stands[1].material_override.albedo_texture
	crowd_mats.clear()
	for i in 8:
		var n = (i + 1) % 8
		for row in 61:
			var left = row * 49 + 48
			var right = row * 49
			var join = (arrays[i][0][left] + arrays[n][0][right]) * 0.5
			arrays[i][0][left] = join
			arrays[n][0][right] = join
	for i in 8:
		var a = arrays[i]
		var second: = PackedVector2Array()
		for row in 61:
			var start: = row * 49
			var width: float = a[0][start].distance_to(a[0][start + 48])
			for x in 49:
				var k = start + x
				a[Mesh.ARRAY_TEX_UV][k] = Vector2(x / 48.0, (a[0][k].y + 0.818) / 4.25)
				second.append(Vector2(width, 0.0))
		a[Mesh.ARRAY_TEX_UV2] = second
		var mesh: = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		stands[i].mesh = mesh
		var mat: = ShaderMaterial.new()
		mat.shader = preload("res://stands.gdshader")
		mat.set_shader_parameter("section", i)
		mat.set_shader_parameter("seats", seats)
		mat.set_shader_parameter("corner", corner)
		mat.set_shader_parameter("tunnel", tunnel)
		mat.set_shader_parameter("excite", 0.0)
		stands[i].material_override = mat
		crowd_mats.append(mat)
	if not crowd_ready:
		crowd_ready = true
		add_to_group("lucid_crowd")







const MatchRules = preload("res://snooker_rules.gd")
var returns: = [[], [], [], [], [], []]
var tracked: = {}
var prev_sunk: = {}
var rack_cue
var prior_shots: = -1

func _mouth(n: int) -> Vector3:
	var x: float = [-1.819903, - 0.00146, 1.819903][n >> 1]
	return Vector3(x, - 0.10576, (0.935 if n in [2, 3] else 0.92297) * (-1.0 if n % 2 == 0 else 1.0))

func _rail(n: int, s: float) -> Vector3:
	var c: = _mouth(n)
	return Vector3(c.x + ( - s if n >= 4 else s), - 0.13747 - 0.429 * s, c.z + (0.011 * s if n >= 4 else 0.0))

func _remove_return(e: Dictionary):
	returns[e.bin].erase(e)
	tracked.erase(e.id)
	e.skin.hide()
	e.skin.queue_free()

func _begin_return(game, i: int, ball):
	var n: = 0
	var best: = INF
	for j in 6:
		var c: = _mouth(j)
		var d: float = ball.location.distance_squared_to(Vector2(c.x, c.z))
		if d < best:
			best = d
			n = j
	if best > 0.14 * 0.14: return
	var skin: = MeshInstance3D.new()
	skin.mesh = ball_nodes[i].get_child(0).mesh
	skin.material_override = ball_materials[ball.value]
	skin.layers = ball_nodes[i].get_child(0).layers
	# 袋口回球动画会沿库边/轨道移动，不能继续投射真实阴影，否则俯视时阴影会飞到球桌结构外。
	skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(skin)
	var keep: bool = ball.value == 1 or (ball.value > 1 and (game.rules.phase == MatchRules.Phase.CLEARANCE or game.drill == 6))
	var entry: = {"id": i, "ball": ball, "bin": n, "skin": skin, "age": 0.0, "along": 0.0, "drop": 0.0, "fall_speed": 0.0, "speed": 0.16, "keep": keep, "start": Vector3(ball.location.x, R, ball.location.y)}
	tracked[i] = entry
	returns[n].append(entry)
	skin.position = entry.start
	skin.hide()

func _roll_returns(game, delta: float):
	var balls = game.model.balls
	if balls.is_empty(): return
	if rack_cue != balls[0] or game.shots < prior_shots:
		for e in tracked.values(): _remove_return(e)
		prev_sunk.clear()
		rack_cue = balls[0]
	prior_shots = game.shots
	for e in tracked.values():
		if e.id >= balls.size() or balls[e.id] != e.ball or ( not e.ball.sunk and e.ball.falling < 0.0):
			_remove_return(e)
	for i in mini(balls.size(), ball_nodes.size()):
		var b = balls[i]
		if not tracked.has(i) and (b.falling >= 0.0 or (b.sunk and not prev_sunk.get(i, true) and game.shots > 0)):
			_begin_return(game, i, b)
		prev_sunk[i] = b.sunk
		if tracked.has(i): ball_nodes[i].hide()
	for n in 6:
		var lane: Array = returns[n]
		if lane.is_empty(): continue

		while lane.size() > 7:
			_remove_return(lane[0])
		var prev = null
		for entry in lane.duplicate():
			if prev != null and prev.skin.position.y > - 0.053: break
			var skin: MeshInstance3D = entry.skin
			var dt: = minf(delta, 0.05)
			var floor_y: float = _rail(n, 0.0).y
			var stop: = 0.245
			var min_y: = floor_y
			if prev != null:
				stop = maxf(0.0, prev.along - 0.049)

				if prev.along < 0.04899:
					min_y = maxf(floor_y, prev.skin.position.y + 0.053)
					if prev.along > 0.0: min_y = floor_y + 0.053
			skin.show()
			entry.age += dt
			if entry.drop < R - floor_y:
				entry.fall_speed = minf(1.5, entry.fall_speed + 8.4 * dt)
				entry.drop = minf(R - min_y, entry.drop + entry.fall_speed * dt)
				if entry.drop >= R - min_y: entry.fall_speed = 0.0
				var y: float = R - entry.drop
				var p: Vector3 = entry.start.lerp(_mouth(n), 1.0 - smoothstep( - 0.055, R, y))
				p.y = y

				skin.position = p
			else:
				var old: float = entry.along
				entry.speed = minf(0.7, entry.speed + 2.65 * dt)
				entry.along = minf(stop, old + entry.speed * dt)
				skin.position = _rail(n, entry.along)
				skin.rotate_z((1.0 if n >= 4 else -1.0) * (entry.along - old) * 1.088 / R)
				if entry.along >= stop: entry.speed = 0.0
			if not entry.keep and entry.age >= 0.76:
				_remove_return(entry)
				continue
			prev = entry
