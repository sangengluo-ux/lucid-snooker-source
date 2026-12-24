extends RefCounted

const Table: = preload("res://table_physics.gd")

class Contact:
	var ball: = -1
	var distance: = INF
	var cue_center: = Vector2.ZERO
	var object_center: = Vector2.ZERO
	var object_direction: = Vector2.ZERO
	var cut_angle: = 0.0

class PotLine:
	var start: = Vector2.ZERO
	var finish: = Vector2.ZERO
	var near_mouth: = INF
	var pocket: = -1

static func first_contact(table: Table, direction: Vector2) -> Contact:
	var result: = Contact.new()
	var cue: = table.balls[0].location
	var diameter: = 2.0 * Table.BALL_RADIUS
	for i in range(1, table.balls.size()):
		var ball: = table.balls[i]
		if ball.sunk:
			continue
		var relative: = ball.location - cue
		var forward: = relative.dot(direction)
		var across: = relative.cross(direction)
		var remaining: = diameter * diameter - across * across
		if forward <= 0.0 or remaining < -1e-08:
			continue
		var at: = maxf(0.0, forward - sqrt(maxf(0.0, remaining)))
		if at < result.distance:
			result.distance = at
			result.ball = i
			result.cue_center = cue + direction * at
			result.object_center = ball.location
			result.object_direction = result.cue_center.direction_to(ball.location)
			result.cut_angle = absf(direction.angle_to(result.object_direction))
	return result

static func rail_distance(at: Vector2, direction: Vector2, inset: = Table.BALL_RADIUS) -> float:
	var limit: = Vector2(Table.HALF_LENGTH, Table.HALF_WIDTH) - Vector2.ONE * inset
	var axis: = Vector2.INF
	if absf(direction.x) > 1e-05:
		axis.x = (signf(direction.x) * limit.x - at.x) / direction.x
	if absf(direction.y) > 1e-05:
		axis.y = (signf(direction.y) * limit.y - at.y) / direction.y
	return maxf(0.0, minf(axis.x, axis.y))

static func pot_line(origin: Vector2, direction: Vector2) -> PotLine:
	var line: = PotLine.new()
	line.start = origin + direction * Table.BALL_RADIUS
	var boundary: = rail_distance(origin, direction, 0.0)
	line.finish = origin + direction * boundary
	for index in range(Table.POCKETS.size()):
		var mouth: = Table.pocket_center(index)
		var offset: = mouth - origin
		var depth: = offset.dot(direction)
		if depth < 0.0 or absf(depth - boundary) > 0.245 or direction.dot(Table.pocket_outward(index)) < 0.21:
			continue
		var across: = absf(offset.cross(direction))
		line.near_mouth = minf(line.near_mouth, across)
		var tolerance: = Table.pocket_axes(index).x - Table.BALL_RADIUS * 0.6
		if across <= tolerance and line.pocket < 0:
			line.pocket = index
			line.finish = origin + direction * depth
	return line

static func aim_scale(table: Table, direction: Vector2) -> float:
	var contact: = first_contact(table, direction)
	if contact.ball < 0 or contact.distance > rail_distance(table.balls[0].location, direction) + 0.02:
		return 1.0
	var line: = pot_line(contact.object_center, contact.object_direction)
	return lerpf(0.3, 1.0, smoothstep(0.035, 0.17, line.near_mouth))

static func pot_spread(contact: Contact, object_travel: float, power: float = 0.6) -> float:
	var cut: = smoothstep(deg_to_rad(1.5), deg_to_rad(50.0), contact.cut_angle)
	var speed: = clampf(power, 0.0, 1.0)
	# 切得越薄甩点越大；发力越大，球在台呢上滚动的散角越收束。
	# 保留最小扇角，正撞或接近正撞时也不会退化成一条直线。
	var width: = 4.0 + 17.0 * sqrt(cut)
	var speed_scale: = lerpf(1.45, 0.60, sqrt(speed))
	return deg_to_rad(clampf(width * speed_scale, 2.4, 26.0))

static func fan_reach(contact: Contact, power: float, shot_speed: float, travel_limit: float = INF) -> float:
	var cut: = clampf(contact.cut_angle, 0.0, deg_to_rad(78.0))
	var object_speed: = maxf(0.0, shot_speed) * maxf(0.14, cos(cut)) * 0.95
	# 彩球获得的动能决定它能滚多远：长度随彩球速度平方增长。
	var reach: = clampf(0.075 + 0.028 * object_speed * object_speed, 0.075, 0.90)
	var rail: = rail_distance(contact.object_center, contact.object_direction, 0.0)
	# 球贴库时保底长度，让扇形在库边前被自然截断，而不是缩成细线。
	reach = minf(reach, maxf(rail - 0.025, 0.095))
	if is_finite(travel_limit):
		reach = minf(reach, maxf(travel_limit - 0.008, 0.08))
	return maxf(reach, 0.075)
