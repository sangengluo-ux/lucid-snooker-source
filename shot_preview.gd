extends RefCounted

const Table: = preload("res://table_physics.gd")
const STEP: = 1.0 / 60.0
const MAX_STEPS: = 1050

var table: = Table.new()
var incoming: = PackedVector2Array()
var object_path: = PackedVector2Array()
var cue_path: = PackedVector2Array()
var contact_index: = -1
var complete: = true
var cue_stopped: = false
var contact_position: = Vector2.ZERO
var initial_positions: = PackedVector2Array()
var elapsed_steps: = 0
var expected_contact: = false
var target_distance: = INF
var impact_line: = Vector2.ZERO
var cue_direction: = Vector2.ZERO
var cue_path_closed: = false
var object_path_closed: = false

func start(source: Table, direction: Vector2, speed: float, tip: Vector2 = Vector2.ZERO) -> void :
	incoming.clear()
	object_path.clear()
	cue_path.clear()
	initial_positions.clear()
	cue_path_closed = false
	object_path_closed = false
	table.balls.clear()
	table.first_contact = -1
	table.first_contacts.clear()
	table.rolling_deceleration = source.rolling_deceleration
	table.cushion_restitution = source.cushion_restitution
	table.ball_restitution = source.ball_restitution
	for ball in source.balls:
		var copy: = Table.Ball.new(ball.location, ball.value)
		copy.sunk = ball.sunk
		table.balls.append(copy)
		initial_positions.append(ball.location)
	table.elevation = source.elevation
	table.strike(direction, speed, tip)
	impact_line = Vector2.ZERO
	cue_direction = direction
	target_distance = direct_target_distance(source, direction)
	expected_contact = target_distance < INF
	incoming.append(table.balls[0].location)
	contact_index = -1
	cue_stopped = false
	elapsed_steps = 0
	complete = false



const Geometry = preload("res://aim_geometry.gd")
var live_in: = PackedVector2Array()
var live_hit: = Geometry.Contact.new()
func live_path() -> PackedVector2Array:
	var path: = PackedVector2Array()
	var origin: = table.balls[0]
	var cue: = Table.Ball.new(origin.location, 0)
	cue.velocity = origin.velocity
	cue.roll = origin.roll
	cue.side_spin = origin.side_spin
	var skip: = -1
	var elapsed: = 0.0
	live_in = PackedVector2Array([origin.location])
	live_hit = Geometry.Contact.new()
	var diameter: = Table.BALL_RADIUS * 2.0
	var clearance: = 0.0
	for tick in 360:
		var speed: = cue.velocity.length()
		if speed < Table.STOP_SPEED and cue.roll.length() < Table.STOP_SPEED:
			break
		var edge: = minf(Table.HALF_LENGTH - absf(cue.location.x), Table.HALF_WIDTH - absf(cue.location.y))

		var dt: = minf(0.045, maxf(0.004, edge - Table.BALL_RADIUS) / maxf(0.1, speed))
		if edge < 0.04:
			dt = minf(dt, 0.006)
		if skip < 0 and cue.cushion_hits == 0 and table.curve_angle != 0.0 and elapsed < table.curve_duration:
			dt = minf(dt, 0.008)
			var bend: = table.curve_angle * (smoothstep(0.0, table.curve_duration, elapsed + dt) - smoothstep(0.0, table.curve_duration, elapsed))
			cue.velocity = cue.velocity.rotated(bend)
			cue.roll = cue.roll.rotated(bend)
			elapsed += dt
		var step: = cue.velocity * dt
		var run: = step.length()
		var nearest: = INF
		var hit: = -1
		if run > 1e-06 and clearance <= run:
			var axis: = step / run
			clearance = INF
			for i in range(1, table.balls.size()):
				var other: = table.balls[i]
				if i == skip or other.sunk: continue
				var offset: = other.location - cue.location
				clearance = minf(clearance, offset.length_squared())
				var along: = offset.dot(axis)
				if along <= 0.0 or along > run + diameter: continue
				var across: = offset.cross(axis)
				var disc: = diameter * diameter - across * across
				if disc < 0.0: continue
				var at: = maxf(0.0, along - sqrt(disc))
				if at <= run and at < nearest:
					nearest = at
					hit = i
			clearance = sqrt(clearance) - diameter
		if hit >= 0:
			dt *= nearest / run
			step = step.normalized() * nearest
		clearance -= step.length()
		cue.previous_location = cue.location
		cue.location += step
		table._apply_cloth(cue, dt)
		var hits: = cue.cushion_hits
		if absf(cue.location.x) >= Table.HALF_LENGTH - 0.03 or absf(cue.location.y) >= Table.HALF_WIDTH - 0.03:
			table._collide_rails(cue)
			table._check_pocket(cue, dt)
			if cue.falling >= 0.0:
				if not path.is_empty(): _append(path, cue.location)
				break
			table._keep_ball_on_bed(cue)
		if table.elevation > 0.0 and skip < 0 and hits == 0:
			_append(live_in, cue.location)
			if hit >= 0:
				live_hit.ball = hit
				live_hit.cue_center = cue.location
				live_hit.object_center = table.balls[hit].location
				live_hit.object_direction = cue.location.direction_to(live_hit.object_center)
				live_hit.distance = origin.location.distance_to(cue.location)
				live_hit.cut_angle = absf(cue.velocity.angle_to(live_hit.object_direction))
		if hit >= 0:
			_append(path, cue.location)
			var normal: = cue.location.direction_to(table.balls[hit].location)
			cue.velocity -= normal * (cue.velocity.dot(normal) * (1.0 + table.ball_restitution) * 0.5)
			skip = hit
			clearance = 0.0
		elif not path.is_empty() or cue.cushion_hits > hits:
			_append(path, cue.location)
		if cue.cushion_hits >= 5: break
	return path

func advance(microseconds: int = 2100) -> void :
	var deadline: = Time.get_ticks_usec() + microseconds
	while not complete:
		table.step(STEP)
		elapsed_steps += 1
		var cue: = table.balls[0]
		if contact_index < 0 and table.first_contact >= 0:
			contact_index = table.first_contact
			impact_line = table.balls[contact_index].velocity.normalized()
			contact_position = table.first_contact_position
			if cue.cushion_hits == 0: _append(incoming, contact_position)
			cue_path.append(contact_position)
			object_path.append(initial_positions[contact_index])
		if contact_index < 0 and not cue_path_closed:
			if cue.cushion_hits == 0 or cue_path.is_empty(): _append(incoming, cue.location)
			if cue.cushion_hits > 0 and cue_path.is_empty():
				cue_path.append(cue.location)
		if not cue_path_closed and (contact_index >= 0 or cue.cushion_hits > 0):
			_append(cue_path, cue.location)
		cue_path_closed = cue.sunk or cue.falling >= 0.0
		if contact_index >= 0 and not object_path_closed:
			var obj: = table.balls[contact_index]
			_append(object_path, obj.location)
			object_path_closed = obj.sunk or obj.falling >= 0.0
		if not table.moving() or elapsed_steps >= MAX_STEPS:
			complete = true
			cue_stopped = not cue.sunk and cue.velocity == Vector2.ZERO and cue.roll == Vector2.ZERO
			if contact_index >= 0:
				if not cue_path_closed: _set_endpoint(cue_path, cue.location)
				if not object_path_closed: _set_endpoint(object_path, table.balls[contact_index].location)
			elif not cue_path_closed:
				_set_endpoint(incoming if cue_path.is_empty() else cue_path, cue.location)
		if Time.get_ticks_usec() >= deadline:
			return

static func _append(path: PackedVector2Array, point: Vector2) -> void :
	var count: = path.size()
	if count > 0 and path[count - 1].distance_squared_to(point) < 1e-07:
		return

	if count >= 2:
		var start: = path[count - 2]
		var first: = start.direction_to(path[count - 1])
		var next: = path[count - 1].direction_to(point)
		if first.dot(next) > 0.9998 and absf((point - start).cross(first)) < 0.00045:
			path[count - 1] = point
			return
	path.append(point)

func falls_short() -> bool:
	if not complete or not cue_stopped or not expected_contact or contact_index >= 0 or incoming.size() < 2:
		return false
	var offset: = incoming[-1] - incoming[0]
	return absf(offset.cross(cue_direction)) < 0.004 and offset.dot(cue_direction) < target_distance - 0.002

static func direct_target_distance(source: Table, direction: Vector2) -> float:
	var origin: = source.balls[0].location
	var distance: = INF
	for i in range(1, source.balls.size()):
		var ball: = source.balls[i]
		var offset: = ball.location - origin
		var forward: = offset.dot(direction)
		var discriminant: = (Table.BALL_RADIUS * 2.0) ** 2 - offset.cross(direction) ** 2
		if not ball.sunk and forward > 0.0 and discriminant >= 0.0:
			distance = minf(distance, forward - sqrt(discriminant))
	return distance

static func _set_endpoint(path: PackedVector2Array, point: Vector2) -> void :
	if path.size() >= 2 and path[-1].distance_squared_to(point) < 1e-07:
		path[-1] = point
	else:
		_append(path, point)
