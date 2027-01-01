extends RefCounted

const HALF_LENGTH: = 3.569 / 2.0
const HALF_WIDTH: = 1.778 / 2.0
const TABLE_HEIGHT: = 0.864
const BALL_RADIUS: = 0.02625
const BAULK_X: = - HALF_LENGTH + 0.737
const D_RADIUS: = 0.292
const SPOTS: = [
	Vector2(BAULK_X, D_RADIUS), Vector2(BAULK_X, - D_RADIUS), Vector2(BAULK_X, 0.0), 
	Vector2.ZERO, Vector2(HALF_LENGTH / 2.0, 0.0), Vector2(HALF_LENGTH - 0.324, 0.0)
]
# v5.3.9 按用户要求把球桌切回最原始那代（v5.0.2 / 莫里斯那代）的物理袋口与旧折线袋角。
# CORNER_GAP / SIDE_GAP 为库边在袋口处的收口起点；SIDE_POCKET / CORNER_POCKET 为袋口判定参数。
const CORNER_GAP: = 0.111
const SIDE_GAP: = 0.094
const SUBSTEPS: = 8
const STOP_SPEED: = 0.0005
const SLIDING_FRICTION: = 1.18
const SPIN_LIMIT: = 0.8
const CUSHION_FRICTION: = 0.14

# x: 袋口两鼻之间宽度；y: 捕获/阴影判定半径；z: 袋口中心内缩深度；w: 袋角回弹（最原始 v5.0.2 值）。
const SIDE_POCKET: = Vector4(0.094, 0.047, 0.046, 0.68)
const CORNER_POCKET: = Vector4(0.1, 0.05, 0.048, 0.74)

const SIDE_CAPTURE: = Vector4(0.18, 4.4, 0.12, 0.005)
const CORNER_CAPTURE: = Vector4(0.23, 3.05, 0.37, 0.02)

const POCKETS: = [
	Vector2( - HALF_LENGTH, - HALF_WIDTH), Vector2(0.0, - HALF_WIDTH), 
	Vector2(HALF_LENGTH, - HALF_WIDTH), Vector2( - HALF_LENGTH, HALF_WIDTH), 
	Vector2(0.0, HALF_WIDTH), Vector2(HALF_LENGTH, HALF_WIDTH)
]

class Ball:
	var location: Vector2
	var previous_location: Vector2
	var velocity: = Vector2.ZERO
	var roll: = Vector2.ZERO
	var side_spin: = 0.0
	var throw_scale: = 1.0
	var cushion_time: = 0.0
	var cushion_hits: = 0
	var cushion_lift: = 0.0
	var lip_speed: = 0.0
	var falling: = -1.0
	var sunk: = false
	var value: int

	func _init(at: Vector2, points: int) -> void :
		location = at
		previous_location = at
		value = points

const FALL_TIME: = 0.18
const DROP_SCALE: = 0.8

var balls: Array[Ball] = []
var rails: Array[Vector4] = []
var jaws: Array[Vector4] = []
var jaw_pockets: = PackedInt32Array()
var jaw_inward: = PackedVector2Array()
var rail_profiles: Array[PackedVector2Array] = []
var first_contact: = -1
var first_contacts: Array[int] = []
var capture_impacts: = false
var trace_contacts: = false
var contact_log: Array[Dictionary] = []
var trace_step: = 0
var impacts: = PackedVector4Array()
var elevation: = 0.0
var curve_time: = 0.0
var curve_angle: = 0.0
var curve_duration: = 0.0
var first_contact_position: = Vector2.ZERO
var last_collision_position: = Vector2.ZERO

var rolling_deceleration: = 0.262
var cushion_restitution: = 0.94
var ball_restitution: = 0.97

func _init() -> void :
	for side: float in [-1.0, 1.0]:
		var z: = side * HALF_WIDTH
		var x: = side * HALF_LENGTH
		rails.append(Vector4( - HALF_LENGTH + CORNER_GAP, z, - SIDE_GAP, z))
		rails.append(Vector4(SIDE_GAP, z, HALF_LENGTH - CORNER_GAP, z))
		rails.append(Vector4(x, - HALF_WIDTH + CORNER_GAP, x, HALF_WIDTH - CORNER_GAP))
	for rail in rails:
		var a: = Vector2(rail.x, rail.y)
		var b: = Vector2(rail.z, rail.w)
		var along: = a.direction_to(b)
		var outward: = rail_outward(a, b)
		var start: = _jaw(a, - along, outward)
		var finish: = _jaw(b, along, outward)
		var profile: = PackedVector2Array()
		for i in range(start.size() - 1, - 1, - 1):
			profile.append(start[i])
		profile.append_array(finish)
		rail_profiles.append(profile)
		for i in range(profile.size() - 1):
			if i == start.size() - 1:
				continue
			var p: = profile[i]
			var q: = profile[i + 1]
			jaws.append(Vector4(p.x, p.y, q.x, q.y))
			jaw_pockets.append(_nearest_pocket((p + q) * 0.5))
			var inward: = p.direction_to(q).orthogonal()
			jaw_inward.append( - inward if inward.dot(outward) > 0.0 else inward)

static func _jaw(start: Vector2, toward: Vector2, outward: Vector2) -> PackedVector2Array:

	const SIDE: = [94, 85, 78, 71, 65, 60, 56, 52, 49, 47, 45, 42, 40]
	const CORNER: = [111, 95, 81, 68, 57, 47, 39, 32, 26, 23, 20, 14, 11]
	const DEPTH: = [0, 2, 4, 8, 12, 17, 22, 28, 34, 38, 42, 48, 54]
	var profile: = SIDE if absf(start.x) < 0.1 else CORNER
	var path: = PackedVector2Array()
	for i in range(13):
		path.append(start + toward * ((profile[0] - profile[i]) * 0.001) + outward * (DEPTH[i] * 0.001))
	return path

static func rail_outward(a: Vector2, b: Vector2) -> Vector2:
	var middle: = (a + b) * 0.5
	return Vector2(0, signf(middle.y)) if absf(a.x - b.x) > 0.01 else Vector2(signf(middle.x), 0)

static func is_middle_pocket(index: int) -> bool:
	return index == 1 or index == 4

static func pocket_outward(index: int) -> Vector2:
	var edge: Vector2 = POCKETS[index]
	return Vector2(signf(edge.x), signf(edge.y)).normalized()

static func pocket_center(index: int) -> Vector2:
	return POCKETS[index] + pocket_outward(index) * pocket_profile(index).z

static func pocket_profile(index: int) -> Vector4:
	return SIDE_POCKET if is_middle_pocket(index) else CORNER_POCKET

static func pocket_capture(index: int) -> Vector4:
	return SIDE_CAPTURE if is_middle_pocket(index) else CORNER_CAPTURE

static func pocket_axes(index: int) -> Vector2:
	var profile: = pocket_profile(index)
	return Vector2(profile.x * 0.5, profile.y)

static func pocket_point(index: int, angle: float, scale_factor: float = 1.0) -> Vector2:
	var normal: = pocket_outward(index)
	return pocket_center(index) + normal.orthogonal().rotated(angle) * (pocket_profile(index).y * scale_factor)

static func _nearest_pocket(point: Vector2) -> int:
	var nearest: = 0
	for i in range(1, POCKETS.size()):
		if point.distance_squared_to(POCKETS[i]) < point.distance_squared_to(POCKETS[nearest]):
			nearest = i
	return nearest

static func opening_radius(index: int, point: Vector2) -> float:
	return point.distance_to(pocket_center(index)) / pocket_profile(index).y

static func catches_at(index: int, point: Vector2) -> bool:
	return opening_radius(index, point) <= DROP_SCALE

func reset(positions: Array[Vector2], values: Array[int] = []) -> void :
	balls.clear()
	first_contact = -1
	first_contacts.clear()
	for i in range(positions.size()):
		var value: = values[i] if not values.is_empty() else int(i != 0)
		balls.append(Ball.new(positions[i], value))

func moving() -> bool:
	for ball in balls:
		if _is_moving(ball):
			return true
	return false

static func _is_moving(ball: Ball) -> bool:
	return not ball.sunk and (ball.falling >= 0.0 or ball.velocity != Vector2.ZERO or ball.roll != Vector2.ZERO)



static func _spin_ratio(tip: Vector2) -> float:
	return tip.y * 2.15 + 0.16 * maxf(tip.y, 0.0) + 0.235 * (1.0 - smoothstep(0.0, 0.24, tip.length()))

func strike(direction: Vector2, speed: float, tip: Vector2 = Vector2.ZERO) -> void :
	first_contact = -1
	first_contacts.clear()
	var cue: = balls[0]
	var offset: = tip.limit_length(SPIN_LIMIT)
	curve_time = 0.0
	curve_angle = deg_to_rad(15.0) * sin(deg_to_rad(elevation)) * offset.x / SPIN_LIMIT
	curve_duration = clampf(0.72 / maxf(0.4, speed), 0.14, 0.75)
	cue.velocity = direction * speed
	cue.roll = direction * (speed * _spin_ratio(offset))
	cue.side_spin = speed * offset.x * 1.22
	# 侧旋传给目标球的偏转（throw）：高/低杆和大力击球都会明显减小，最多打六折/七折。
	cue.throw_scale = _throw_scale(speed, offset)

static func _throw_scale(speed: float, tip: Vector2) -> float:
	return (1.0 - 0.40 * clampf(absf(tip.y) / 0.55, 0.0, 1.0)) * lerpf(1.0, 0.78, smoothstep(2.2, 6.5, speed))

# 侧旋 throw 上限：tan(1.6°) ≈ 0.028；斜率从原来的 slip / 7 收窄到 slip / 13.5。
const THROW_LIMIT: = 0.028
const THROW_FACTOR: = 13.5

func throw_deflection(speed: float, tip: Vector2, cut_angle: float) -> float:
	# 估算目标球被侧旋带偏的角度（弧度）：与 _collide_balls 的 jt 公式保持一致，供瞄准扇形预览使用。
	var side: float = speed * tip.x * 1.22
	if absf(side) < 1e-05:
		return 0.0
	var approach: = speed * maxf(0.2, cos(cut_angle))
	var impulse: = (1.0 + ball_restitution) * 0.5 * approach
	var jt: = clampf( - side * _throw_scale(speed, tip) / THROW_FACTOR, - THROW_LIMIT * impulse, THROW_LIMIT * impulse)
	return atan2(jt, impulse)

func spot_cue() -> void :
	for row in range(6):
		var x: = BAULK_X - 0.087 - row * 0.032
		for col in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6, 7, -7, 8, -8]:
			var point: = Vector2(x, float(col) * 0.032)
			if point.distance_to(Vector2(BAULK_X, 0.0)) <= D_RADIUS and spot_available(point):
				place_ball(0, point)
				return

func spot_available(point: Vector2, excluded: int = -1) -> bool:
	for i in range(balls.size()):
		var ball: = balls[i]
		if i == excluded:
			continue
		if not ball.sunk and point.distance_squared_to(ball.location) <= (2.0 * BALL_RADIUS + 5e-05) ** 2:
			return false
	return true

func valid_cue_position(point: Vector2) -> bool:
	return point.x <= BAULK_X + 0.0001 and point.distance_squared_to(Vector2(BAULK_X, 0.0)) <= D_RADIUS ** 2 and spot_available(point, 0)

func place_ball(index: int, point: Vector2) -> void :
	balls[index].location = point
	balls[index].velocity = Vector2.ZERO
	balls[index].roll = Vector2.ZERO
	balls[index].side_spin = 0.0
	balls[index].cushion_time = 0.0
	balls[index].lip_speed = 0.0
	balls[index].falling = -1.0
	balls[index].sunk = false

func step(delta: float) -> void :
	if capture_impacts:
		impacts.clear()
	var dt: = delta / SUBSTEPS
	for substep in range(SUBSTEPS):
		if trace_contacts: trace_step += 1
		for ball in balls:
			ball.lip_speed = move_toward(ball.lip_speed, 0.0, dt * 18.0)
			if ball.falling >= 0.0:
				ball.falling += dt
				if ball.falling >= FALL_TIME:
					ball.sunk = true
					ball.falling = -1.0
				continue
			ball.previous_location = ball.location
			ball.cushion_time = maxf(0.0, ball.cushion_time - dt)
			if not _is_moving(ball):
				continue
			if ball == balls[0] and curve_angle != 0.0 and first_contact < 0 and curve_time < curve_duration:
				var prior: = smoothstep(0.0, curve_duration, curve_time)
				curve_time += dt
				var bend: = curve_angle * (smoothstep(0.0, curve_duration, curve_time) - prior)
				ball.velocity = ball.velocity.rotated(bend)
				ball.roll = ball.roll.rotated(bend)
			ball.location += ball.velocity * dt
			_apply_cloth(ball, dt)
		for ball in balls:
			if not ball.sunk and ball.falling < 0.0 and (absf(ball.location.x) > HALF_LENGTH - 0.07 or absf(ball.location.y) > HALF_WIDTH - 0.07):
				_collide_rails(ball)
				_check_pocket(ball, dt)
		var contacts: = 0
		for pass_index in range(7):
			if pass_index >= 2 and contacts == 0: break
			contacts = 0
			var active: = 0
			for k in balls.size():
				if balls[k].velocity != Vector2.ZERO: active |= 1 << k
			for i in range(balls.size()):
				if active >> i == 0: break
				if balls[i].sunk or balls[i].falling >= 0.0:
					continue
				for j in range(i + 1, balls.size()):
					if active & ((1 << i) | (1 << j)) == 0: continue
					if balls[j].sunk or balls[j].falling >= 0.0 or (balls[i].velocity == Vector2.ZERO and balls[j].velocity == Vector2.ZERO):
						continue
					var contact: = _collide_balls(balls[i], balls[j], dt)
					if balls[j].velocity != Vector2.ZERO: active |= 1 << j
					if balls[i].velocity != Vector2.ZERO: active |= 1 << i
					if contact: contacts += 1
					if contact and i == 0 and first_contact == -1:
						first_contact = j
						first_contact_position = last_collision_position
						first_contacts.clear()
						first_contacts.append(j)
						# 同一瞬间贴住白球的其它目标球也算同时首碰（WPBSA 规则 6）。
						var near_limit: = BALL_RADIUS * 2.0 + 0.0012
						for k in range(1, balls.size()):
							if k == j or balls[k].sunk or balls[k].falling >= 0.0: continue
							if balls[k].location.distance_squared_to(first_contact_position) <= near_limit * near_limit:
								first_contacts.append(k)
						first_contacts.sort()
			for ball in balls:
				if not ball.sunk and ball.falling < 0.0 and (absf(ball.location.x) > HALF_LENGTH - 0.07 or absf(ball.location.y) > HALF_WIDTH - 0.07):
					_keep_ball_on_bed(ball)

func _apply_cloth(ball: Ball, dt: float) -> void :


	var slip: = ball.roll - ball.velocity
	var friction: = slip.limit_length(SLIDING_FRICTION * dt * 3.5) / 3.5
	ball.velocity += friction
	ball.roll -= friction * 2.5
	if slip.length_squared() < 1.6e-05 or ball.velocity.is_equal_approx(ball.roll):
		var v: = ball.velocity.length()
		if v < 0.105:
			ball.velocity = ball.velocity.normalized() * pow(maxf(0.0, sqrt(v) - rolling_deceleration * dt / (2.0 * sqrt(0.105))), 2.0)
		else:
			ball.velocity = ball.velocity.move_toward(Vector2.ZERO, rolling_deceleration * dt)
		ball.roll = ball.velocity
	ball.side_spin = move_toward(ball.side_spin, 0.0, dt * (0.33 + absf(ball.side_spin) * 0.19))
	if maxf(ball.velocity.length_squared(), ball.roll.length_squared()) < STOP_SPEED * STOP_SPEED:
		ball.velocity = Vector2.ZERO
		ball.roll = Vector2.ZERO
		ball.side_spin = 0.0

func _check_pocket(ball: Ball, dt: float) -> void :
	var index: = _nearest_pocket(ball.location)
	var radius: = opening_radius(index, ball.location)
	var center: = pocket_center(index)
	var axis: = pocket_outward(index)
	var offset: = ball.location - center
	if radius > 0.93 and offset.dot(axis) > 0 and absf(offset.dot(axis.orthogonal())) < pocket_axes(index).x:

		var inward: = - offset.normalized()
		var approach: = ball.velocity.dot(inward)
		if approach < 0:
			if trace_contacts:
				contact_log.append({"substep": trace_step, "ball": balls.find(ball), "position": ball.location, "velocity": ball.velocity, "normal": inward, "pocket": index, "jaw": -1})
			ball.lip_speed = maxf(ball.lip_speed, - approach)
			ball.velocity -= inward * approach * 1.55
			ball.roll = ball.roll.lerp(ball.velocity, 0.55)
		ball.location = center + offset * (0.93 / radius)
		radius = opening_radius(index, ball.location)
	var corner: = not is_middle_pocket(index)
	var slow: = 1.0 - smoothstep(0.08, 0.45, ball.velocity.length())
	var drop: = 0.88 + 0.05 * slow if corner else 0.82 + 0.10 * slow
	if radius <= drop:

		var speed: = ball.velocity.length()
		var direct: = maxf(0.0, ball.velocity.dot(axis))
		var strength: = maxf(ball.lip_speed, speed * 0.55 + direct * 0.45)
		_note_impact(ball.location, strength, 2)
		ball.lip_speed = 0.0
		ball.falling = 0.0
		ball.velocity = Vector2.ZERO
		ball.roll = Vector2.ZERO
		ball.side_spin = 0.0
	elif radius < 1.0:

		# 只有球心已经越过台边、且处在袋口中间净空区时，才让重力把球送进袋。
		# 碰到袋角皮头的慢球不会再被从台边吸走，而是按袋角弹性向外回弹。
		var edge_depth: float = (ball.location - POCKETS[index]).dot(axis)
		var lateral_offset: float = absf(offset.dot(axis.orthogonal()))
		var clear_half_width: float = maxf(0.008, pocket_axes(index).x - BALL_RADIUS * 0.72)
		if edge_depth > 0.0 and lateral_offset < clear_half_width:
			var settle: float = 1.0 - smoothstep(0.15, 0.9, ball.velocity.length())
			var pull: float = (0.55 + 1.65 * (1.0 - radius)) * (0.65 + 0.35 * settle)
			var downhill: = ball.location.direction_to(center)
			var impulse: = downhill * pull * dt
			ball.velocity += impulse
			ball.roll += impulse

func _keep_ball_on_bed(ball: Ball) -> void :
	if opening_radius(_nearest_pocket(ball.location), ball.location) < 1.0:
		return
	var x_limit: = HALF_LENGTH - BALL_RADIUS
	var z_limit: = HALF_WIDTH - BALL_RADIUS
	var near_corner: = absf(ball.location.x) > HALF_LENGTH - CORNER_GAP and absf(ball.location.y) > HALF_WIDTH - CORNER_GAP
	var near_middle: = absf(ball.location.x) < SIDE_GAP
	if near_corner or near_middle:
		var pocket: = _nearest_pocket(ball.location)
		var normal: = pocket_outward(pocket)
		var offset: = ball.location - pocket_center(pocket)
		if offset.dot(normal) > 0.0 and absf(offset.dot(normal.orthogonal())) > pocket_axes(pocket).x + BALL_RADIUS * 0.12:
			near_corner = false
			near_middle = false
	if not near_corner and absf(ball.location.x) > x_limit:
		ball.location.x = signf(ball.location.x) * x_limit
		if ball.velocity.x * ball.location.x > 0.0:
			ball.velocity.x *= - cushion_restitution
			ball.roll.x = ball.velocity.x
	if not near_corner and not near_middle and absf(ball.location.y) > z_limit:
		ball.location.y = signf(ball.location.y) * z_limit
		if ball.velocity.y * ball.location.y > 0.0:
			ball.velocity.y *= - cushion_restitution
			ball.roll.y = ball.velocity.y

func _collide_rails(ball: Ball) -> void :
	for rail in rails:
		var start: = Vector2(rail.x, rail.y)
		var finish: = Vector2(rail.z, rail.w)
		_collide_segment(ball, rail, - rail_outward(start, finish))
	for first in range(0, jaws.size(), 12):
		var start: = Vector2(jaws[first].x, jaws[first].y)
		if start.distance_squared_to(ball.location) > 0.141 * 0.141:
			continue
		var nearest: = -1
		var best: = BALL_RADIUS * BALL_RADIUS
		for i in range(first, first + 12):
			var segment: = jaws[i]
			var foot: = Geometry2D.get_closest_point_to_segment(ball.location, Vector2(segment.x, segment.y), Vector2(segment.z, segment.w))
			var dist: = foot.distance_squared_to(ball.location)
			if dist < best:
				best = dist
				nearest = i
		if nearest >= 0:
			var id: = jaw_pockets[nearest]
			if not is_middle_pocket(id) and opening_radius(id, ball.location) < 0.98:
				continue
			_collide_segment(ball, jaws[nearest], jaw_inward[nearest], jaw_pockets[nearest])

func _collide_segment(ball: Ball, segment: Vector4, inward: Vector2, pocket: = -1) -> void :
	var start: = Vector2(segment.x, segment.y)
	var finish: = Vector2(segment.z, segment.w)
	var lower: = start.min(finish) - Vector2.ONE * (BALL_RADIUS + 0.007)
	var upper: = start.max(finish) + Vector2.ONE * (BALL_RADIUS + 0.007)
	if ball.location.x < lower.x or ball.location.x > upper.x or ball.location.y < lower.y or ball.location.y > upper.y:
		return
	var along: = start.direction_to(finish)
	var position_along: = (ball.location - start).dot(along)
	var run: = start.distance_to(finish)
	var nearest: = start + along * clampf(position_along, 0.0, run)
	var offset: = ball.location - nearest
	var normal: = inward
	if position_along < 0.0 or position_along > run:
		if offset.length_squared() >= BALL_RADIUS * BALL_RADIUS or offset.dot(inward) < 0.0:
			return
		if offset.length_squared() > 1e-08:
			normal = offset.normalized()
	elif offset.dot(inward) >= BALL_RADIUS or offset.dot(inward) < - BALL_RADIUS:
		return
	ball.location = nearest + normal * BALL_RADIUS
	ball.previous_location = ball.location
	var approach: = ball.velocity.dot(normal)
	if approach < 0.0:
		if trace_contacts:
			contact_log.append({"substep": trace_step, "ball": balls.find(ball), "position": ball.location, "velocity": ball.velocity, "normal": normal, "pocket": pocket, "jaw": jaws.find(segment) / 12 if pocket >= 0 else -1})
		if pocket >= 0:
			ball.lip_speed = maxf(ball.lip_speed, - approach)
		if ball == balls[0]: curve_angle = 0.0
		ball.cushion_hits += 1
		_note_impact(nearest, - approach, 1)
		var tangent: = Vector2(normal.y, - normal.x)
		var slip: = ball.velocity.dot(tangent) - ball.side_spin
		var bounce: = cushion_restitution if pocket < 0 else pocket_profile(pocket).w
		if pocket < 0:

			bounce *= lerpf(0.935, 0.825, smoothstep(0.25, 3.6, - approach))
		if pocket >= 0:
			# 袋角皮头保留足够的回弹，慢速擦到袋角会弹回台面，而不是被“吃掉”速度。
			bounce *= lerpf(0.76, 1.0, smoothstep(0.06, 1.25, - approach))
		if pocket >= 0 and not is_middle_pocket(pocket):
			var into: = ball.velocity.dot(ball.location.direction_to(pocket_center(pocket)))
			if into > 0.0:
				var graze: = clampf( - approach / maxf(0.001, ball.velocity.length()), 0.0, 1.0)
				bounce *= lerpf(0.70, 0.95, smoothstep(0.25, 0.86, graze))
		var friction: = CUSHION_FRICTION if pocket < 0 else pocket_capture(pocket).x
		var friction_limit: = - approach * (1.0 + bounce) * friction
		var friction_impulse: = clampf( - slip / 3.5, - friction_limit, friction_limit)
		ball.velocity -= (1.0 + bounce) * approach * normal
		ball.velocity += tangent * friction_impulse
		ball.side_spin -= friction_impulse * 2.5


		var nose_height_ratio: = 0.17 if pocket < 0 else 0.22
		ball.roll -= (2.5 * nose_height_ratio * (1.0 + bounce) * approach) * normal
		if - approach > 0.95:
			ball.cushion_time = 0.085
			ball.cushion_lift = clampf(( - approach - 0.95) * 0.0028 + absf(friction_impulse) * 0.002, 0.0, 0.007)

func straight_reach(speed: float, tip: Vector2) -> float:
	var sliding_time: = speed * absf(1.0 - _spin_ratio(tip)) / (SLIDING_FRICTION * 3.5)
	var roll_speed: = speed * (2.5 + _spin_ratio(tip)) / 3.5
	var low: = minf(0.105, roll_speed)
	var tail: = (2.0 * sqrt(0.105) * pow(low, 1.5) / 3.0 - low * low * 0.5) / rolling_deceleration
	return (speed + roll_speed) * 0.5 * sliding_time + roll_speed * roll_speed / (2.0 * rolling_deceleration) + tail

func _collide_balls(a: Ball, b: Ball, dt: float) -> bool:
	var offset: = b.location - a.location
	var diameter: = BALL_RADIUS * 2.0
	var distance_squared: = offset.length_squared()
	var distance: = sqrt(distance_squared)
	var normal: = offset / distance if distance > 1e-05 else Vector2.RIGHT
	var impact_normal: = normal
	var hit_fraction: = -1.0
	var previous_offset: = b.previous_location - a.previous_location
	var change: = offset - previous_offset
	var length_squared: = change.length_squared()
	if previous_offset.length_squared() >= diameter * diameter and length_squared > 1e-09:
		var projection: = previous_offset.dot(change)
		var discriminant: = projection * projection - length_squared * (previous_offset.length_squared() - diameter * diameter)
		if discriminant >= 0.0:
			var impact: = ( - projection - sqrt(discriminant)) / length_squared
			if impact >= 0.0 and impact <= 1.0:
				hit_fraction = impact
				impact_normal = (previous_offset + change * impact).normalized()


	if distance_squared >= diameter * diameter and hit_fraction < 0.0:
		return false
	last_collision_position = a.previous_location.lerp(a.location, hit_fraction) if hit_fraction >= 0.0 else a.location
	var crossed_between_samples: = distance_squared >= diameter * diameter
	if crossed_between_samples:
		a.location = a.previous_location.lerp(a.location, hit_fraction)
		b.location = b.previous_location.lerp(b.location, hit_fraction)
	else:
		var along: = offset.dot(impact_normal)
		var corrected: = sqrt(maxf(0.0, diameter * diameter - offset.cross(impact_normal) ** 2))
		var separation: = impact_normal * (corrected - along) * 0.5
		a.location -= separation
		b.location += separation
	var approach: = (b.velocity - a.velocity).dot(impact_normal)
	if approach < 0.0:
		_note_impact((a.location + b.location) * 0.5, - approach, 0)
		var impulse: = impact_normal * (1.0 + ball_restitution) * approach * 0.5
		a.velocity += impulse
		b.velocity -= impulse
		var tang: = Vector2( - impact_normal.y, impact_normal.x)
		var slip: = - a.side_spin - b.side_spin
		var lim: = THROW_LIMIT * impulse.length()
		var jt: = clampf(slip * a.throw_scale / THROW_FACTOR, - lim, lim)
		a.velocity -= jt * tang
		b.velocity += jt * tang
		a.side_spin += 2.5 * jt
		b.side_spin += 2.5 * jt
		if crossed_between_samples:

			var remainder: = dt * (1.0 - hit_fraction)
			a.location += a.velocity * remainder
			b.location += b.velocity * remainder
		a.previous_location = a.location
		b.previous_location = b.location
		return true
	return false

func _note_impact(point: Vector2, speed: float, kind: int) -> void :
	if capture_impacts and (kind == 2 or speed >= 0.035):
		impacts.append(Vector4(point.x, point.y, speed, float(kind)))
