extends RefCounted

const Table: = preload("res://table_physics.gd")
const FIRST_COLOUR: = 16
const COLOUR_NAMES: = ["黄球", "绿球", "棕球", "蓝球", "粉球", "黑球"]

enum Phase{RED, COLOUR, CLEARANCE, COMPLETE}

var phase: = Phase.RED
var clearance_value: = 2
var score: = 0
var current_break: = 0
var penalty: = 0
var reds_left: = 15
var balls_on_table: Array[int] = []
var computer_score: = 0
var player: = 0
var winner: = -1
var respotted_black: = false
var foul_choice: = false
var free_available: = false
var nominated: = -1
var last_foul: = false
var last_points: = 0
var opponent_name: = "阿鸡"
var miss_available: = false
var before_shot: = PackedVector2Array()
var before_sunk: = PackedByteArray()
var before_phase: = Phase.RED
var before_reds: = 15
var before_clearance: = 2
var before_free: = false
var before_nomination: = -1
var over_before: = false

func remaining() -> int:
	if phase == Phase.COMPLETE: return 0
	if phase == Phase.CLEARANCE: return (7 + clearance_value) * (8 - clearance_value) / 2
	return reds_left * 8 + 27 + (7 if phase == Phase.COLOUR else 0)

func beyond() -> bool:
	return absi(score - computer_score) > remaining()

func rack(table: Table) -> void :
	phase = Phase.RED
	clearance_value = 2
	score = 0
	current_break = 0
	penalty = 0
	reds_left = 15
	computer_score = 0
	player = 0
	winner = -1
	respotted_black = false
	foul_choice = false
	free_available = false
	nominated = -1
	last_foul = false
	miss_available = false
	last_points = 0
	var positions: Array[Vector2] = [Vector2(Table.BAULK_X - 0.115, 0.08)]
	var values: Array[int] = [0]
	var spacing: = 2.0 * Table.BALL_RADIUS + 0.0001
	var pink: Vector2 = Table.SPOTS[4]
	for row in range(5):
		var x: = pink.x + spacing * (1.0 + sqrt(3.0) * row * 0.5)
		for column in range(row + 1):
			positions.append(Vector2(x, (column - row * 0.5) * spacing))
			values.append(1)
	for index in range(Table.SPOTS.size()):
		positions.append(Table.SPOTS[index])
		values.append(index + 2)
	table.reset(positions, values)

func target_label() -> String:
	if nominated >= 0:
		return "指定自由球"
	match phase:
		Phase.RED:
			return "红球"
		Phase.COLOUR:
			return "任选一颗彩球"
		Phase.CLEARANCE:
			return COLOUR_NAMES[clearance_value - 2]
	return "已清台"

func begin_shot(table: Table) -> void :
	table.first_contact = -1
	balls_on_table.clear()
	before_shot.clear()
	before_sunk.clear()
	before_phase = phase
	before_reds = reds_left
	before_clearance = clearance_value
	before_free = free_available
	before_nomination = nominated
	over_before = beyond()
	for i in range(table.balls.size()):
		before_shot.append(table.balls[i].location)
		before_sunk.append(int(table.balls[i].sunk))
		if not table.balls[i].sunk:
			balls_on_table.append(i)

func can_hit(value: int) -> bool:
	match phase:
		Phase.RED:
			return value == 1
		Phase.COLOUR:
			return value >= 2
		Phase.CLEARANCE:
			return value == clearance_value
	return false

func can_hit_index(table: Table, index: int) -> bool:
	return index == nominated if nominated >= 0 else can_hit(table.balls[index].value)

func free_candidates(table: Table) -> Array[int]:
	var candidates: Array[int] = []
	for i in range(1, table.balls.size()):
		if not table.balls[i].sunk and not can_hit(table.balls[i].value):
			candidates.append(i)
	return candidates

func nominate(table: Table, index: int) -> bool:
	if not free_available or (index >= 0 and not free_candidates(table).has(index)):
		return false
	nominated = index
	return true

func choose_after_foul(table: Table, replay: bool, restore: = false) -> bool:
	if not foul_choice:
		return false
	var reset_layout: = replay and (player == 0 or restore)
	if reset_layout and not restore_after_miss(table):
		return false
	foul_choice = false
	miss_available = false
	nominated = -1
	if replay:
		player = 1 - player
		free_available = reset_layout and before_free
		if free_available: nominated = before_nomination
	else:
		free_available = not free_candidates(table).is_empty() and _snookered(table)
	return true

func restore_after_miss(table: Table) -> bool:
	if not foul_choice or not miss_available or over_before or beyond() or before_sunk.size() != table.balls.size() or before_shot.size() != table.balls.size():
		return false
	for i in range(table.balls.size()):
		table.place_ball(i, before_shot[i])
		table.balls[i].sunk = before_sunk[i] != 0
		table.balls[i].previous_location = before_shot[i]
		table.balls[i].cushion_hits = 0
		table.balls[i].cushion_lift = 0.0
	table.first_contact = -1
	table.impacts.clear()
	clearance_value = before_clearance
	phase = before_phase
	reds_left = before_reds
	return true

func _snookered(table: Table) -> bool:
	if not table.balls[0].sunk:
		return not _has_clear_ball(table, table.balls[0].location)

	for row in range(13):
		for col in range(-12, 13):
			var point: = Vector2(Table.BAULK_X - row * Table.D_RADIUS / 12.0, col * Table.D_RADIUS / 12.0)
			if table.valid_cue_position(point) and _has_clear_ball(table, point):
				return false
	return true

func _has_clear_ball(table: Table, origin: Vector2, only_blocker: = -1) -> bool:
	var diameter: = Table.BALL_RADIUS * 2.0
	for index in range(1, table.balls.size()):
		var ball: = table.balls[index]
		if ball.sunk or not can_hit(ball.value):
			continue
		var offset: = ball.location - origin
		if offset.length() <= diameter + 0.0001:
			return true
		var deviation: = asin(diameter / offset.length())
		var run: = sqrt(offset.length_squared() - diameter * diameter)
		var clear: = true
		for side: float in [-1.0, 1.0]:
			var edge: = origin + offset.normalized().rotated(side * deviation) * run
			for i in range(1, table.balls.size()):
				if table.balls[i].sunk or can_hit(table.balls[i].value) or (only_blocker != -1 and i != only_blocker):
					continue
				var near: = Geometry2D.get_closest_point_to_segment(table.balls[i].location, origin, edge)
				if near.distance_squared_to(table.balls[i].location) < (diameter - 8e-05) ** 2:
					clear = false
					break
			if not clear:
				break
		if clear:
			return true
	return false

func finish_shot(table: Table, duel: bool = false, interactive: bool = false) -> String:
	var first: = table.balls[table.first_contact].value if table.first_contact >= 0 else -1
	var surrogate: = nominated
	nominated = -1
	free_available = false
	foul_choice = false
	last_foul = false
	miss_available = false
	last_points = 0
	var target: = 1
	if phase == Phase.COLOUR:
		target = first if first >= 2 else -1
	elif phase == Phase.CLEARANCE:
		target = clearance_value
	var foul: = first < 0 or (table.first_contact != surrogate if surrogate >= 0 else first != target)
	var points: = 0
	var actual_target_potted: = false
	var free_potted: = false
	var highest: = maxi(4, maxi(first if table.first_contact != surrogate else target, target))
	var pocketed_colours: Array[int] = []
	for index in balls_on_table:
		var ball: = table.balls[index]
		if not ball.sunk:
			continue
		var is_free: = index == surrogate
		highest = maxi(highest, target if is_free else ball.value)
		foul = foul or ( not is_free and ball.value != target)
		free_potted = free_potted or is_free
		actual_target_potted = actual_target_potted or ( not is_free and ball.value == target)
		if ball.value == 1:
			reds_left -= 1
		elif ball.value >= 2:
			pocketed_colours.append(index)
		points += target if is_free else ball.value

	if surrogate >= 0 and not table.balls[0].sunk and points == 0 and not table.balls[surrogate].sunk:
		var remaining: = 0
		for i in range(1, table.balls.size()):
			remaining += int( not table.balls[i].sunk)
		if remaining > 2 and not _has_clear_ball(table, table.balls[0].location, surrogate):
			foul = true
	if free_potted and actual_target_potted and target != 1:
		points -= target

	if foul or phase != Phase.CLEARANCE:
		pocketed_colours.sort()
		pocketed_colours.reverse()
		for index in pocketed_colours:
			_respot_colour(table, index)
	elif free_potted:
		_respot_colour(table, surrogate)

	if foul:
		last_foul = true
		current_break = 0
		penalty += highest
		if duel:
			if player == 0:
				computer_score += highest
			else:
				score += highest
			var offender: = "锤锤" if player == 0 else opponent_name
			player = 1 - player
			if phase == Phase.CLEARANCE and clearance_value == 7:
				return _end_frame(table, interactive)
			if phase != Phase.CLEARANCE:
				phase = Phase.RED if reds_left > 0 else Phase.CLEARANCE
			miss_available = interactive and not over_before and not beyond() and (first < 0 or (table.first_contact != surrogate if surrogate >= 0 else first != target))
			foul_choice = interactive
			if table.balls[0].sunk and not interactive:
				table.spot_cue()
			return "%s 犯规，对手加 %d 分。%s" % [offender, highest, ("可接手或要求复位重解。" if miss_available else "请从当前局面接手。") if interactive else turn_text() + "。"]
		if phase != Phase.CLEARANCE:
			phase = Phase.RED if reds_left > 0 else Phase.CLEARANCE
		if table.balls[0].sunk:
			if not interactive:
				table.spot_cue()
			return "白球落袋，罚 %d 分，下一杆从 D 区摆球。" % highest
		return "犯规，罚 %d 分。下一杆打%s。" % [highest, target_label()]

	if duel and player == 1:
		computer_score += points
	else:
		score += points
	current_break = current_break + points if points > 0 else 0
	last_points = points
	match phase:
		Phase.RED:
			if points > 0:
				phase = Phase.COLOUR
		Phase.COLOUR:
			phase = Phase.RED if reds_left > 0 else Phase.CLEARANCE
		Phase.CLEARANCE:
			if actual_target_potted:
				if clearance_value == 7:
					if duel:
						return _end_frame(table, interactive)
					phase = Phase.COMPLETE
					return "清台完成，按 R 重新开球。"
				clearance_value += 1
	if points > 0:
		if duel:
			return "本杆 +%d。%s。" % [points, turn_text()]
		return "本杆得 %d 分。下一杆打%s。" % [points, target_label()]
	if duel:
		player = 1 - player
		return "本杆未进球。%s。" % turn_text()
	return "本杆未进球。下一杆打%s。" % target_label()

func turn_text() -> String:
	return "%s击球 · %s" % ["锤锤 " if player == 0 else opponent_name + " ", target_label()]

func _end_frame(table: Table, interactive: = false) -> String:
	if score == computer_score:
		respotted_black = true
		current_break = 0
		table.balls[21].sunk = true
		table.balls[0].sunk = true
		_respot_colour(table, 21)
		if not interactive:
			table.spot_cue()
		return "比分相同，重摆黑球。%s先打。" % ("锤锤 " if player == 0 else opponent_name)
	phase = Phase.COMPLETE
	winner = 0 if score > computer_score else 1
	return "%s获胜  %d : %d  ·  按 R 再开一局" % ["锤锤 " if winner == 0 else opponent_name, score, computer_score]

func _respot_colour(table: Table, index: int) -> void :
	var own: Vector2 = Table.SPOTS[index - FIRST_COLOUR]
	if table.spot_available(own):
		table.place_ball(index, own)
		return
	for spot in range(Table.SPOTS.size() - 1, -1, -1):
		if table.spot_available(Table.SPOTS[spot]):
			table.place_ball(index, Table.SPOTS[spot])
			return
	var limit: = Table.HALF_LENGTH - Table.BALL_RADIUS
	for direction: float in [1.0, -1.0]:
		var x: = own.x + direction * 0.001
		while absf(x) <= limit:
			var point: = Vector2(x, own.y)
			if table.spot_available(point):
				table.place_ball(index, point)
				return
			x += direction * 0.001
