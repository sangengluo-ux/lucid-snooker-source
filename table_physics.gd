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
# Stage62：按真实比赛规格重定袋口。GB/T 22751-2008（等同采用 WPBSA 2007 竞赛规则）表 1：
# 英式斯诺克球台 袋口 角袋 83mm、中袋 87mm（±1mm）；WPBSA 模板口径“最近距离 85.0mm”。
# 旧值 96/110 是为了迁就 GDRE 恢复资产的视觉袋口（视觉 137/164mm）而放大的，
# 现在视觉库边与袋口都由 table_cushions.gd / table_pockets.gd 程序化生成，
# 直接取用这两个常数，视觉与物理天然一致，不再需要迁就。
# 角袋 83 是沿 45° 斜向两库头之间的最短距离，中袋 87 是两库头之间的直线距离。
const CORNER_MOUTH: = 0.083
const SIDE_MOUTH: = 0.087
# 库边收口：让库边线段靠近袋口的那一端（袋口鼻尖）正好落在物理袋角的起点上。
const CORNER_GAP: = CORNER_MOUTH * 0.70710678
const SIDE_GAP: = SIDE_MOUTH * 0.5
const JAW_DEPTH: = 0.090
const JAW_THROAT: = 0.012
const JAW_SEGMENTS: = 12
const CORNER_TAPER: = 0.0008
const SIDE_TAPER: = 0.0006
const CORNER_FLARE: = 0.034
const SIDE_FLARE: = 0.024
const SUBSTEPS: = 8
const STOP_SPEED: = 0.0005
const SLIDING_FRICTION: = 1.18
const SPIN_LIMIT: = 0.8
const CUSHION_FRICTION: = 0.14

# x: 袋口两鼻之间宽度；y: 捕获/阴影判定半径（沿用旧值，袋口阴影与相机判定范围保持不变）；z: 0；w: 袋角回弹。
const SIDE_POCKET: = Vector4(SIDE_MOUTH, 0.049605, 0.0, 0.50)
const CORNER_POCKET: = Vector4(CORNER_MOUTH, 0.042075, 0.0, 0.52)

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
	for index in POCKETS.size():
		_build_jaws(index)

func _build_jaws(index: int) -> void :
	# WPBSA 风格：两鼻间袋口为官方宽度，向里先略收至喉部，再圆滑外扩成喇叭形袋腔。
	var center: = pocket_center(index)
	var outward: = pocket_outward(index)
	var tangent: = outward.orthogonal()
	var profile: = pocket_profile(index)
	var half: = profile.x * 0.5
	var corner: = not is_middle_pocket(index)
	var taper: = CORNER_TAPER if corner else SIDE_TAPER
	var flare: = CORNER_FLARE if corner else SIDE_FLARE
	for side: float in [ - 1.0, 1.0]:
		var points: = PackedVector2Array()
		for i in range(JAW_SEGMENTS + 1):
			var depth: float
			var lateral: float
			if i <= 3:
				var u: = float(i) / 3.0
				depth = JAW_THROAT * u
				lateral = half - taper * u
			else:
				var u: = float(i - 3) / float(JAW_SEGMENTS - 3)
				depth = lerpf(JAW_THROAT, JAW_DEPTH, u)
				lateral = half - taper + (taper + flare) * smoothstep(0.0, 1.0, u)
			points.append(center + outward * depth + tangent * (lateral * side))
		_append_jaw(points, index)

func _append_jaw(points: PackedVector2Array, index: int) -> void :
	var center: = pocket_center(index)
	var outward: = pocket_outward(index)
	for i in range(points.size() - 1):
		var p: = points[i]
		var q: = points[i + 1]
		jaws.append(Vector4(p.x, p.y, q.x, q.y))
		jaw_pockets.append(index)
		var normal: = p.direction_to(q).orthogonal()
		var middle: = (p + q) * 0.5
		var reference: = center + outward * maxf(0.0, (middle - center).dot(outward))
		if normal.dot(reference - middle) < 0.0:
			normal = - normal
		jaw_inward.append(normal)

static func rail_outward(a: Vector2, b: Vector2) -> Vector2:
	var middle: = (a + b) * 0.5
	return Vector2(0, signf(middle.y)) if absf(a.x - b.x) > 0.01 else Vector2(signf(middle.x), 0)

static func is_middle_pocket(index: int) -> bool:
	return index == 1 or index == 4

static func pocket_outward(index: int) -> Vector2:
	var edge: Vector2 = POCKETS[index]
	return Vector2(signf(edge.x), signf(edge.y)).normalized()

static func pocket_center(index: int) -> Vector2:
	# 袋口中心：中袋在台边中点；角袋在两颗库鼻连线中点（朝台内收 CORNER_GAP / 2）。
	if is_middle_pocket(index):
		return POCKETS[index]
	var edge: Vector2 = POCKETS[index]
	return edge + Vector2( - signf(edge.x), - signf(edge.y)) * (CORNER_GAP * 0.5)

static func pocket_local(index: int, point: Vector2) -> Vector2:
	# x: 越过袋口线的深度（向外为正）；y: 沿袋口线的横向偏移。
	var relative: = point - pocket_center(index)
	var normal: = pocket_outward(index)
	return Vector2(relative.dot(normal), relative.dot(normal.orthogonal()))

static func pocket_half_width(index: int, depth: float) -> float:
	var profile: = pocket_profile(index)
	var half: = profile.x * 0.5
	var corner: = not is_middle_pocket(index)
	var taper: = CORNER_TAPER if corner else SIDE_TAPER
	var flare: = CORNER_FLARE if corner else SIDE_FLARE
	if depth <= JAW_THROAT:
		return half - taper * clampf(depth / JAW_THROAT, 0.0, 1.0)
	var u: = clampf((depth - JAW_THROAT) / (JAW_DEPTH - JAW_THROAT), 0.0, 1.0)
	return half - taper + (taper + flare) * smoothstep(0.0, 1.0, u)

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
	var local: = pocket_local(index, point)
	return absf(local.x) <= 0.025 and absf(local.y) <= pocket_half_width(index, maxf(local.x, 0.0))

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
	var local: = pocket_local(index, ball.location)
	var axis: = pocket_outward(index)
	var corner: = not is_middle_pocket(index)
	var speed: = ball.velocity.length()
	# 球心越过两库鼻连线后开始受袋口重力约束：慢球刚过袋口线就落，快球需要再进深一点。
	# 判定按「球边过口」：可用半径 = 袋腔半宽 - 球半径，83mm 口 + 52.5mm 球 => 球心只有 ±15.25mm。
	# 超过这个范围的偏球不再被提前吸进，先撞库鼻、再靠喇叭形袋腔往深处才能真正落袋。
	var drop_depth: = lerpf(0.0015, 0.014, smoothstep(0.12, 2.8, speed)) if corner else lerpf(0.002, 0.016, smoothstep(0.12, 2.8, speed))
	var half_width: = pocket_half_width(index, maxf(local.x, 0.0)) + 0.002 - BALL_RADIUS
	if local.x > drop_depth and absf(local.y) <= half_width:
		var direct: = maxf(0.0, ball.velocity.dot(axis))
		var strength: = maxf(ball.lip_speed, speed * 0.55 + direct * 0.45)
		_note_impact(ball.location, strength, 4)
		ball.lip_speed = 0.0
		ball.falling = 0.0
		ball.velocity = Vector2.ZERO
		ball.roll = Vector2.ZERO
		ball.side_spin = 0.0

func _keep_ball_on_bed(ball: Ball) -> void :
	var pocket: = _nearest_pocket(ball.location)
	var local: = pocket_local(pocket, ball.location)
	var x_limit: = HALF_LENGTH - BALL_RADIUS
	var z_limit: = HALF_WIDTH - BALL_RADIUS
	var near_corner: = absf(ball.location.x) > HALF_LENGTH - CORNER_GAP and absf(ball.location.y) > HALF_WIDTH - CORNER_GAP
	var near_middle: = absf(ball.location.x) < SIDE_GAP
	if near_corner or near_middle:
		var corridor: = pocket_half_width(pocket, maxf(local.x, 0.0)) + BALL_RADIUS * 0.5
		if local.x > 0.02 and absf(local.y) > corridor:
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

static func _near_pocket_nose(point: Vector2, index: int) -> bool:
	# 库边鼻尖 = 袋口两端与库边相接的端点；球心离鼻尖 40mm 以内（沿库边约 30mm）才算撞鼻尖，
	# 其余库边仍走普通库边回弹，不能被袋角阻尼误伤。
	var tangent: = pocket_outward(index).orthogonal()
	var half: = pocket_profile(index).x * 0.5
	var center: = pocket_center(index)
	var reach: = BALL_RADIUS + 0.014
	return point.distance_squared_to(center + tangent * half) < reach * reach or point.distance_squared_to(center - tangent * half) < reach * reach

func _collide_rails(ball: Ball) -> void :
	# 撞到库边靠近袋口的那一段（鼻尖）= 按袋角（阻尼更大）处理，
	# 不再用整条库边的回弹系数把球高速弹回台面。
	var nearby: = _nearest_pocket(ball.location)
	var at_nose: = _near_pocket_nose(ball.location, nearby)
	for rail in rails:
		var start: = Vector2(rail.x, rail.y)
		var finish: = Vector2(rail.z, rail.w)
		_collide_segment(ball, rail, - rail_outward(start, finish), nearby if at_nose else - 1)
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
			# 袋角皮头比库边更吸振：慢球擦角会被软化送向袋内，而不是硬弹回台面。
			bounce *= lerpf(0.72, 1.0, smoothstep(0.06, 1.25, - approach))
		if pocket >= 0 and not is_middle_pocket(pocket):
			var into: = ball.velocity.dot(ball.location.direction_to(pocket_center(pocket)))
			if into > 0.0:
				var graze: = clampf( - approach / maxf(0.001, ball.velocity.length()), 0.0, 1.0)
				bounce *= lerpf(0.64, 0.94, smoothstep(0.25, 0.86, graze))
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
