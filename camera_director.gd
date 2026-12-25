class_name CameraDirector
extends Node

enum Shot{NONE, LONG_POT, THIN_CUT}
enum State{DEFAULT, TRANSITION_IN, FOLLOW, HOLD, TRANSITION_OUT}
enum Mode{ON, OFF, FIRST}
const T = preload("res://table_physics.gd")
const Aim = preload("res://aim_geometry.gd")
const AI = preload("res://computer_player.gd")
@export_group("高位全景")
@export var wide_height: = 3.2
@export var wide_distance: = 2.6
@export var wide_pitch: = 60.0
@export var wide_fov: = 32.0
@export_group("袋口低机位")
@export var low_distance: = 1.0
@export var low_height: = 0.55
@export var low_fov: = 40.0
@export_group("触发")
@export var minimum_cue_run: = T.HALF_LENGTH
@export var minimum_object_run: = 0.9
@export var minimum_cut: = 55.0
@export var minimum_probability: = 0.9

@export var aim_uncertainty_deg: = 0.031
@export var cooldown_shots: = 6
@export_group("切镜")
@export var blend_in: = 0.5
@export var blend_out: = 0.65
@export var pot_hold: = 0.75
@export var foul_hold: = 0.9
@export var unlock_delay: = 0.45
@export_range(0, 0.05) var pot_zoom: = 0.03
@export var preference: = Mode.FIRST

var state: = State.DEFAULT
var kind: = Shot.NONE
var serial: = 0
var last_cut: = -100
var elapsed: = 0.0
var lock_left: = 0.0
var hold_time: = 0.0
var ball_id: = -1
var pocket_id: = -1
var forced: = Shot.NONE
var game
var normal_camera: Camera3D
var broadcast: = Camera3D.new()
var surface: = SubViewport.new()
var dissolve_camera: = Camera3D.new()
var overlay: = TextureRect.new()
var boxes: Array[AABB] = []
var anchor: = Vector3.ZERO
var center: = Vector3.ZERO
var start_fov: = 40.0
var arrived: = false
var previewing: = false
var input_shield: = Control.new()
var static_pass_ready: = false

func configure(owner_game, camera: Camera3D) -> void :
	game = owner_game
	normal_camera = camera
	game.add_child(broadcast)
	add_child(surface)
	surface.world_3d = game.get_world_3d()
	surface.render_target_update_mode = SubViewport.UPDATE_DISABLED
	surface.msaa_3d = camera.get_viewport().msaa_3d
	surface.add_child(dissolve_camera)
	surface.size = Vector2i(camera.get_viewport().get_visible_rect().size)
	dissolve_camera.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 3.2, 2.6)).looking_at(Vector3.ZERO)
	surface.render_target_update_mode = SubViewport.UPDATE_ONCE
	var layer: = CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	layer.add_child(overlay)
	overlay.texture = surface.get_texture()
	overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.hide()
	var input_layer: = CanvasLayer.new()
	input_layer.layer = 5
	add_child(input_layer)
	input_layer.add_child(input_shield)
	input_shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	input_shield.mouse_filter = Control.MOUSE_FILTER_STOP
	input_shield.hide()
	for piece in game.table_view.find_children("*", "MeshInstance3D", true, false):
		if piece.mesh is BoxMesh and piece.layers == 1:
			var box: AABB = piece.global_transform * piece.get_aabb()
			if box.end.y > 0.08:
				boxes.append(box)
	camera.make_current()
	broadcast.attributes = camera.attributes
	dissolve_camera.attributes = camera.attributes
	set_process_priority(20)

func JudgeShotType(cue_run: float, object_run: float, cut: float, probability: float, visible_balls: bool, hidden_pocket: bool) -> Shot:
	if probability < minimum_probability or not visible_balls:
		return Shot.NONE
	if cut >= minimum_cut:
		return Shot.THIN_CUT
	if cue_run > minimum_cue_run:
		return Shot.LONG_POT
	return Shot.NONE

func point3(p: Vector2) -> Vector3:
	return Vector3(p.x, T.BALL_RADIUS, p.y)

func blocked(eye: Vector3, at: Vector3) -> bool:
	for box in boxes:
		if box.intersects_segment(eye, at) != null:
			return true
	return false

func ball_visible(eye: Vector3, idx: int) -> bool:
	var dest: = point3(game.model.balls[idx].location)
	var side: = (dest - eye).cross(Vector3.UP).normalized() * T.BALL_RADIUS * 0.85
	for offset: Vector3 in [Vector3.UP * T.BALL_RADIUS * 0.9, side, - side]:
		var end: = dest + offset
		if blocked(eye, end): continue
		var clear: = true
		for i in game.model.balls.size():
			var other = game.model.balls[i]
			if i == idx or other.sunk: continue
			var p: = point3(other.location)
			if Geometry3D.get_closest_point_to_segment(p, eye, end).distance_to(p) < T.BALL_RADIUS:
				clear = false
				break
		if clear: return true
	return false

func clear_pot_path(model: T, origin: Vector2, ray: Vector2, index: int) -> bool:
	var mouth: = T.pocket_center(index)
	var far: = (mouth - origin).dot(ray)
	if far <= 0.0 or not T.catches_at(index, origin + ray * far): return false
	var near: = 0.0
	for iteration in 9:
		var middle: = (near + far) * 0.5
		if T.catches_at(index, origin + ray * middle): far = middle
		else: near = middle
	var end: = origin + ray * far
	for rail in model.rails:
		var pair: = Geometry2D.get_closest_points_between_segments(origin, end, Vector2(rail.x, rail.y), Vector2(rail.z, rail.w))
		if pair[0].distance_squared_to(pair[1]) < T.BALL_RADIUS * T.BALL_RADIUS: return false
	for i in model.jaws.size():
		if model.jaw_pockets[i] != index: continue
		var seg: = model.jaws[i]
		var pair: = Geometry2D.get_closest_points_between_segments(origin, end, Vector2(seg.x, seg.y), Vector2(seg.z, seg.w))
		if pair[0].distance_squared_to(pair[1]) < T.BALL_RADIUS * T.BALL_RADIUS: return false
	return true

var prediction: T
var distance_run: = 0.0
var tested: = 0
var predicting: = false

func predict(direction: Vector2, speed: float, tip: Vector2) -> bool:
	var model: T = game.model
	var hit: = Aim.first_contact(model, direction)
	if hit.ball <= 0: return false
	ball_id = hit.ball
	var white = model.balls[0].location
	distance_run = white.distance_to(hit.object_center)
	var cut = rad_to_deg(absf(white.direction_to(hit.object_center).angle_to(hit.object_direction)))
	if distance_run <= minimum_cue_run and cut < minimum_cut - 12.0: return false
	if model.straight_reach(speed, tip) < hit.distance * 0.97: return false
	var sim = preload("res://shot_preview.gd").new()
	sim.start(model, direction, speed, tip)
	prediction = sim.table
	tested = 0
	predicting = true
	state = State.TRANSITION_IN
	input_shield.show()
	return true

func resolve_prediction():
	var deadline: = Time.get_ticks_usec() + 4300
	while tested < 1200:
		prediction.step(1.0 / 60.0)
		tested += 1
		var obj = prediction.balls[ball_id]
		if obj.falling >= 0 or obj.sunk:
			pocket_id = T._nearest_pocket(obj.location)
			var start: Vector2 = game.model.balls[ball_id].location
			var cue: Vector2 = game.model.balls[0].location
			var end: = T.pocket_center(pocket_id)
			var angle: = rad_to_deg(absf(cue.direction_to(start).angle_to(start.direction_to(end))))
			kind = JudgeShotType(distance_run, start.distance_to(end), angle, 1.0, true, false)
			break
		if not prediction.moving() or (prediction.first_contact >= 0 and obj.velocity == Vector2.ZERO): break
		if prediction.first_contact > 0 and prediction.first_contact != ball_id: break
		if Time.get_ticks_usec() >= deadline: return
	predicting = false
	prediction = null
	if not activate():
		cancel()
		game.release_directed_shot()

func rail_blocks(eye: Vector3, dest: Vector3) -> bool:
	var a: = Vector2(eye.x, eye.z)
	var b: = Vector2(dest.x, dest.z)
	for seg in game.model.rails:
		var hit = Geometry2D.segment_intersects_segment(a, b, Vector2(seg.x, seg.y), Vector2(seg.z, seg.w))
		if hit != null and lerpf(eye.y, dest.y, a.distance_to(hit) / maxf(0.001, a.distance_to(b))) < 0.046:
			return true
	return false

func arrange(choice: Shot, preview: = false) -> bool:
	var white: = point3(game.model.balls[0].location)
	var obj: = point3(game.model.balls[ball_id].location)
	var mouth: = point3(T.pocket_center(pocket_id))
	center = (white + obj) * 0.5
	if choice == Shot.LONG_POT:
		anchor = mouth + (mouth - obj).normalized() * low_distance
		anchor.y = low_height
		start_fov = low_fov
	else:
		var axis: = (white - obj).normalized()
		anchor = axis * wide_distance + Vector3.UP * wide_height
		var forward: = ( - axis * cos(deg_to_rad(wide_pitch)) + Vector3.DOWN * sin(deg_to_rad(wide_pitch))).normalized()
		var pose: = Transform3D(Basis.IDENTITY, anchor).looking_at(anchor + forward)
		var tangent: = tan(deg_to_rad(wide_fov / 2)) * 0.9
		var screen: = normal_camera.get_viewport().get_visible_rect().size
		var aspect: = screen.x / maxf(1, screen.y)
		var extra: = 0.0
		for x in [ - T.HALF_LENGTH - 0.15, T.HALF_LENGTH + 0.15]:
			for z in [ - T.HALF_WIDTH - 0.15, T.HALF_WIDTH + 0.15]:
				var corner: = pose.affine_inverse() * Vector3(x, 0, z)
				extra = maxf(extra, corner.z + maxf(absf(corner.x) / (tangent * aspect), absf(corner.y) / tangent))
		anchor += pose.basis.z * extra
		center = anchor + forward * (anchor.y / - forward.y)
		start_fov = wide_fov
	if not preview and (blocked(anchor, obj) or blocked(anchor, white) or rail_blocks(anchor, obj)): return false
	broadcast.global_transform = Transform3D(Basis.IDENTITY, anchor).looking_at(center)
	broadcast.fov = start_fov
	broadcast.near = normal_camera.near
	broadcast.cull_mask = normal_camera.cull_mask
	broadcast.set_cull_mask_value(2, false)
	return true

func begin(direction: Vector2, speed: float, tip: Vector2) -> bool:
	serial += 1
	ball_id = -1
	pocket_id = -1
	if preference == Mode.OFF or (preference == Mode.FIRST and last_cut > 0) or serial - last_cut <= cooldown_shots: return false
	kind = Shot.NONE
	if forced == Shot.NONE: return predict(direction, speed, tip)
	if forced != Shot.NONE:
		kind = forced
		if ball_id < 1 or ball_id >= game.model.balls.size() or game.model.balls[ball_id].sunk:
			for i in range(1, game.model.balls.size()):
				if not game.model.balls[i].sunk:
					ball_id = i
					break
		if ball_id < 1 or ball_id >= game.model.balls.size(): return false
		pocket_id = T._nearest_pocket(game.model.balls[ball_id].location)
	return activate()

func activate() -> bool:
	if kind == Shot.NONE: return false
	if not arrange(kind):
		if kind != Shot.LONG_POT or not arrange(Shot.THIN_CUT): return false
		kind = Shot.THIN_CUT
	last_cut = serial
	arrived = false
	state = State.TRANSITION_IN
	input_shield.show()
	elapsed = 0
	blend_pass(0.0)
	return true

func blend_pass(alpha: float) -> void :
	var size: = Vector2i(normal_camera.get_viewport().get_visible_rect().size)
	if not static_pass_ready or surface.size != size:
		surface.size = size
		dissolve_camera.global_transform = broadcast.global_transform
		dissolve_camera.fov = broadcast.fov
		dissolve_camera.near = broadcast.near
		dissolve_camera.cull_mask = broadcast.cull_mask
		surface.render_target_update_mode = SubViewport.UPDATE_ONCE
		static_pass_ready = true
	overlay.modulate.a = alpha
	overlay.show()

func end_blend() -> void :
	static_pass_ready = false
	overlay.hide()
	surface.render_target_update_mode = SubViewport.UPDATE_DISABLED

func cancel() -> void :
	predicting = false
	prediction = null
	previewing = false
	state = State.DEFAULT
	input_shield.hide()
	lock_left = 0
	ball_id = -1
	pocket_id = -1
	if normal_camera: normal_camera.make_current()
	end_blend()

func debug_preview(choice: Shot) -> void :
	for i in range(1, game.model.balls.size()):
		if game.model.balls[i].sunk: continue
		ball_id = i
		pocket_id = T._nearest_pocket(game.model.balls[i].location)
		arrange(choice, true)
		broadcast.make_current()
		previewing = true
		return

func _process(dt: float) -> void :
	lock_left = maxf(0, lock_left - dt)
	if state == State.DEFAULT:
		input_shield.visible = lock_left > 0 or previewing
		return
	if ball_id < 1 or ball_id >= game.model.balls.size():
		cancel()
		return
	if predicting:
		resolve_prediction()
		return
	elapsed += dt
	var white = game.model.balls[0]
	var target = game.model.balls[ball_id]
	match state:
		State.TRANSITION_IN:
			game.sync_ai_stroke(clampf(elapsed / maxf(0.001, blend_in), 0.0, 1.0))
			blend_pass(smoothstep(0, blend_in, elapsed))
			if elapsed + 1e-06 >= blend_in:
				broadcast.make_current()
				end_blend()
				state = State.FOLLOW
				elapsed = 0
				game.release_directed_shot()
		State.FOLLOW:
			var midpoint: = (point3(white.location) + point3(target.location)) * 0.5
			var screen: = broadcast.get_viewport().get_visible_rect()
			if kind == Shot.LONG_POT or not screen.grow_individual( - screen.size.x / 3, - screen.size.y / 3, - screen.size.x / 3, - screen.size.y / 3).has_point(broadcast.unproject_position(midpoint)):
				center = center.lerp(midpoint, 1.0 - exp(-12 * dt))
				broadcast.look_at(center)
			if white.sunk or white.falling >= 0 or target.sunk or target.falling >= 0 or not game.shot_in_progress:
				arrived = target.sunk or target.falling >= 0
				hold_time = foul_hold if white.sunk or white.falling >= 0 else (pot_hold if arrived else 0.0)
				state = State.HOLD
				elapsed = 0
		State.HOLD:
			if arrived: broadcast.fov = lerpf(start_fov, start_fov * (1 - pot_zoom), smoothstep(0, pot_hold, elapsed))
			if elapsed >= hold_time:
				normal_camera.make_current()
				state = State.TRANSITION_OUT
				elapsed = 0
				blend_pass(1.0)
		State.TRANSITION_OUT:
			blend_pass(1.0 - smoothstep(0, blend_out, elapsed))
			if elapsed >= blend_out:
				cancel()
				lock_left = unlock_delay
				input_shield.show()
