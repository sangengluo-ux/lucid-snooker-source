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
var declared_colour: = -1
var last_foul: = false
var last_points: = 0
var last_miss: = false
var opponent_name: = "阿鸡"
var miss_available: = false
var miss_streak: = 0
var miss_sequence_active: = false
var miss_original_full: = false
var miss_warned: = false
var decision_note: = ""
var before_shot: = PackedVector2Array()
var before_sunk: = PackedByteArray()
var before_phase: = Phase.RED
var before_reds: = 15
var before_clearance: = 2
var before_free: = false
var before_nomination: = -1
var before_declared_colour: = -1
var over_before: = false
var shot_from_original: = false
var shot_warned: = false
var shot_sequence_full: = false
var shot_full_ball: = false
# 击球前白球到“本球”是否存在直线通路（未被斯诺克），决定未先击中目标球时是否判 Foul and a Miss。
var shot_direct_on: = false
var shot_touch_on: Array[int] = []

func remaining() -> int:
	if phase == Phase.COMPLETE: return 0
	var total: int = 0
	if phase == Phase.CLEARANCE:
		total = (7 + clearance_value) * (8 - clearance_value) / 2
	else:
		total = reds_left * 8 + 27 + (7 if phase == Phase.COLOUR else 0)
	if free_available:
		# 自由球相当于额外一颗球：红球在台可多 1 分红球 + 7 分彩球，彩球阶段多该彩球分值。
		if phase == Phase.RED: total += 8
		elif phase == Phase.COLOUR: total += 7
		elif phase == Phase.CLEARANCE: total += clearance_value
	return total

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
	declared_colour = -1
	last_foul = false
	last_points = 0
	last_miss = false
	miss_available = false
	miss_streak = 0
	miss_sequence_active = false
	miss_original_full = false
	miss_warned = false
	decision_note = ""
	shot_from_original = false
	shot_warned = false
	shot_sequence_full = false
	shot_full_ball = false
	shot_direct_on = false
	shot_touch_on.clear()
	before_free = false
	before_nomination = -1
	before_declared_colour = -1
	over_before = false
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
		if phase == Phase.COLOUR and declared_colour >= 2:
			return "自由球（按%s计）" % COLOUR_NAMES[declared_colour - 2]
		return "指定自由球"
	if free_available and phase == Phase.COLOUR and declared_colour >= 2:
		return "本球（%s）" % COLOUR_NAMES[declared_colour - 2]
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
	table.first_contacts.clear()
	balls_on_table.clear()
	before_shot.clear()
	before_sunk.clear()
	before_phase = phase
	before_reds = reds_left
	before_clearance = clearance_value
	before_free = free_available
	before_nomination = nominated
	before_declared_colour = declared_colour
	over_before = beyond()
	for i in range(table.balls.size()):
		before_shot.append(table.balls[i].location)
		before_sunk.append(int(table.balls[i].sunk))
		if not table.balls[i].sunk:
			balls_on_table.append(i)
	shot_from_original = miss_sequence_active
	shot_warned = miss_warned
	shot_sequence_full = miss_original_full
	shot_touch_on = _touching_on_indices(table)
	shot_full_ball = _full_ball_available(table)
	shot_direct_on = _direct_on_available(table)
	miss_sequence_active = false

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
	if index <= 0 or index >= table.balls.size():
		return false
	if nominated >= 0:
		return index == nominated
	if free_available and phase == Phase.COLOUR and declared_colour >= 2:
		return table.balls[index].value == declared_colour
	return can_hit(table.balls[index].value)

func available_colours(table: Table) -> Array[int]:
	var values: Array[int] = []
	for i in range(FIRST_COLOUR, table.balls.size()):
		if not table.balls[i].sunk:
			values.append(table.balls[i].value)
	return values

func declare_colour(value: int) -> bool:
	if not free_available or phase != Phase.COLOUR:
		return false
	if value < 2 or value > 7:
		return false
	if value == declared_colour:
		return true
	declared_colour = value
	nominated = -1
	return true

func free_candidates(table: Table) -> Array[int]:
	var candidates: Array[int] = []
	for i in range(1, table.balls.size()):
		var ball: = table.balls[i]
		if ball.sunk:
			continue
		if phase == Phase.COLOUR:
			if declared_colour >= 2:
				if ball.value != declared_colour:
					candidates.append(i)
			else:
				candidates.append(i)
		elif not can_hit(ball.value):
			candidates.append(i)
	return candidates

func _default_colour(table: Table, free_index: int) -> int:
	var free_value: int = table.balls[free_index].value
	for value in range(7, 1, -1):
		if value == free_value:
			continue
		var index: int = FIRST_COLOUR + value - 2
		if index < table.balls.size() and not table.balls[index].sunk:
			return value
	return -1

func nominate(table: Table, index: int) -> bool:
	if not free_available:
		return false
	if index < 0:
		nominated = -1
		return true
	if index >= table.balls.size() or table.balls[index].sunk:
		return false
	if phase == Phase.COLOUR:
		if declared_colour < 2:
			declared_colour = _default_colour(table, index)
		if declared_colour < 2 or table.balls[index].value == declared_colour:
			return false
	elif not free_candidates(table).has(index):
		return false
	nominated = index
	return true

func choose_after_foul(table: Table, replay: bool, restore: bool = false) -> bool:
	if not foul_choice:
		return false
	if restore and not replay:
		return false
	decision_note = ""
	if restore and not restore_after_miss(table):
		return false
	foul_choice = false
	miss_available = false
	nominated = -1
	declared_colour = -1
	if replay:
		player = 1 - player
		# WPBSA 规则 12(f)：要求犯规方重打或复位时，自由球选项作废。
		free_available = false
		if restore:
			miss_sequence_active = true
			if miss_streak >= 2 and miss_original_full:
				miss_warned = true
				decision_note = "裁判警告：再有一次未击中目标球，本局将判给对手。"
			else:
				decision_note = "已要求对手从原球位重解。"
		else:
			# 要求对手从当前位置重打会结束 Foul and Miss 连续序列（规则 14(d)(iii)）。
			miss_streak = 0
			miss_original_full = false
			miss_warned = false
			miss_sequence_active = false
			decision_note = "已要求对手从当前球位重打。"
	else:
		miss_streak = 0
		miss_original_full = false
		miss_warned = false
		miss_sequence_active = false
		free_available = not free_candidates(table).is_empty() and _snookered(table)
		decision_note = "判自由球，可指定一颗球，或直接打本球。" if free_available else "已接手当前球位。"
	return true

func restore_after_miss(table: Table) -> bool:
	if not foul_choice or not miss_available or before_sunk.size() != table.balls.size() or before_shot.size() != table.balls.size():
		return false
	for i in range(table.balls.size()):
		table.place_ball(i, before_shot[i])
		table.balls[i].sunk = before_sunk[i] != 0
		table.balls[i].previous_location = before_shot[i]
		table.balls[i].cushion_hits = 0
		table.balls[i].cushion_lift = 0.0
	table.first_contact = -1
	table.first_contacts.clear()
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

func _has_clear_ball(table: Table, origin: Vector2, only_blocker: = -1, target_value: = -1) -> bool:
	var diameter: = Table.BALL_RADIUS * 2.0
	for index in range(1, table.balls.size()):
		var ball: = table.balls[index]
		if ball.sunk:
			continue
		var is_target: bool = ball.value == target_value if target_value > 0 else can_hit(ball.value)
		if not is_target:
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
				if table.balls[i].sunk:
					continue
				if only_blocker != -1:
					if i != only_blocker:
						continue
				elif can_hit(table.balls[i].value):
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

func _touching_on_indices(table: Table) -> Array[int]:
	var touching: Array[int] = []
	if table.balls[0].sunk:
		return touching
	var cue: = table.balls[0].location
	var limit: = Table.BALL_RADIUS * 2.0 + 0.0008
	for i in range(1, table.balls.size()):
		var ball: = table.balls[i]
		if ball.sunk or cue.distance_squared_to(ball.location) > limit * limit:
			continue
		if nominated >= 0:
			if i == nominated:
				touching.append(i)
		elif phase == Phase.RED:
			if ball.value == 1:
				touching.append(i)
		elif phase == Phase.COLOUR:
			if ball.value >= 2:
				if declared_colour < 2 or ball.value == declared_colour:
					touching.append(i)
		elif phase == Phase.CLEARANCE:
			if ball.value == clearance_value:
				touching.append(i)
	return touching

func _full_ball_available(table: Table) -> bool:
	if table.balls[0].sunk:
		return false
	if not _touching_on_indices(table).is_empty():
		return true
	var origin: = table.balls[0].location
	var actual_on_full: = false
	if phase == Phase.RED:
		for i in range(1, FIRST_COLOUR):
			if table.balls[i].sunk:
				continue
			if _central_path_clear(table, origin, i, true):
				actual_on_full = true
				break
	elif phase == Phase.COLOUR:
		if declared_colour >= 2:
			var index: int = FIRST_COLOUR + declared_colour - 2
			actual_on_full = not table.balls[index].sunk and _central_path_clear(table, origin, index, false)
		else:
			for i in range(FIRST_COLOUR, table.balls.size()):
				if table.balls[i].sunk:
					continue
				if _central_path_clear(table, origin, i, false):
					actual_on_full = true
					break
	elif phase == Phase.CLEARANCE:
		var index: int = FIRST_COLOUR + clearance_value - 2
		actual_on_full = not table.balls[index].sunk and _central_path_clear(table, origin, index, false)
	if actual_on_full:
		return true
	if nominated >= 0:
		return _central_path_clear(table, origin, nominated, false)
	return false

func _central_path_clear(table: Table, origin: Vector2, target_index: int, only_colours_block: bool) -> bool:
	var target: = table.balls[target_index].location
	var offset: = target - origin
	var distance: = offset.length()
	var diameter: = Table.BALL_RADIUS * 2.0
	if distance <= diameter + 0.0001:
		return true
	var end_point: = target - offset / distance * diameter
	for i in range(1, table.balls.size()):
		if i == target_index or table.balls[i].sunk:
			continue
		if only_colours_block and table.balls[i].value == 1:
			continue
		var near: = Geometry2D.get_closest_point_to_segment(table.balls[i].location, origin, end_point)
		if near.distance_squared_to(table.balls[i].location) < (diameter + 0.0006) ** 2:
			return false
	return true

func _direct_on_available(table: Table) -> bool:
	# WPBSA 规则 14(c)：击球前白球到“本球（或可能成为本球的球）”是否存在一条不被非本球阻挡的直线通路，
	# 哪怕只能看到球的边缘也算。存在 → 未先击中要判 Foul and a Miss；完全看不到本球 → 只判普通犯规。
	# 注意：规则 17“斯诺克”要求两颗极端边缘都被挡，比 14(c) 更严，不能直接用 _snookered 代替这里的判断。
	if table.balls[0].sunk:
		# 白球在手（D 区摆球）：只要 D 区存在能直接看到本球的摆球点，就不算完全无法击中。
		return not _snookered(table)
	var origin: = table.balls[0].location
	if nominated >= 0:
		return _edge_clear(table, origin, nominated, false)
	if phase == Phase.COLOUR and declared_colour >= 2:
		return _edge_clear(table, origin, FIRST_COLOUR + declared_colour - 2, false)
	for index in range(1, table.balls.size()):
		var ball: = table.balls[index]
		if ball.sunk or not can_hit(ball.value):
			continue
		if _edge_clear(table, origin, index, true):
			return true
	return false

func _edge_clear(table: Table, origin: Vector2, target_index: int, skip_on_as_blockers: bool) -> bool:
	# 白球到目标球任一侧极端边缘的直线通路是否畅通；skip_on_as_blockers=true 时“本球”不算障碍（红球阶段的其它红球等）。
	if target_index < 1 or target_index >= table.balls.size() or table.balls[target_index].sunk:
		return false
	var target: = table.balls[target_index].location
	var offset: = target - origin
	var diameter: = Table.BALL_RADIUS * 2.0
	if offset.length() <= diameter + 0.0001:
		return true
	var deviation: = asin(diameter / offset.length())
	var run: = sqrt(offset.length_squared() - diameter * diameter)
	for side: float in [-1.0, 1.0]:
		var edge: = origin + offset.normalized().rotated(side * deviation) * run
		var clear: = true
		for i in range(1, table.balls.size()):
			if i == target_index or table.balls[i].sunk:
				continue
			if skip_on_as_blockers and can_hit(table.balls[i].value):
				continue
			var near: = Geometry2D.get_closest_point_to_segment(table.balls[i].location, origin, edge)
			if near.distance_squared_to(table.balls[i].location) < (diameter - 8e-05) ** 2:
				clear = false
				break
		if clear:
			return true
	return false

func finish_shot(table: Table, duel: bool = false, interactive: bool = false) -> String:
	var surrogate: = nominated
	var declared: = declared_colour
	var was_from_original: = shot_from_original
	var prev_streak: = miss_streak
	var prev_full: = miss_original_full
	var prev_warned: = shot_warned
	var was_sequence_full: = shot_sequence_full
	var current_full: = shot_full_ball
	var touch_indices: Array[int] = shot_touch_on.duplicate()
	var start_location: = before_shot[0] if not before_shot.is_empty() else table.balls[0].location

	nominated = -1
	free_available = false
	declared_colour = -1
	foul_choice = false
	last_foul = false
	last_miss = false
	miss_available = false
	last_points = 0
	decision_note = ""
	miss_sequence_active = false

	var first_indices: Array[int] = []
	var touch_leg: = false
	if table.first_contact >= 0:
		for idx in table.first_contacts:
			if idx > 0 and not first_indices.has(idx):
				first_indices.append(idx)
		if first_indices.is_empty():
			first_indices.append(table.first_contact)
	elif not touch_indices.is_empty():
		first_indices.append(touch_indices[0])
		touch_leg = true
	var push_foul: = false
	if table.first_contact >= 0 and touch_indices.has(table.first_contact):
		if table.first_contact_position.distance_to(start_location) <= 0.012:
			push_foul = true
	var first: int = table.balls[first_indices[0]].value if not first_indices.is_empty() else -1

	var target: int = 1
	if phase == Phase.COLOUR:
		if surrogate >= 0 and declared >= 2:
			target = declared
		elif declared >= 2:
			target = declared
		elif touch_leg and first >= 2:
			target = first
		elif first_indices.size() == 1 and first >= 2:
			target = first
		else:
			target = -1
	elif phase == Phase.CLEARANCE:
		target = clearance_value

	var first_illegal: = false
	var played_at_red_foul: = false
	var first_values: Array[int] = []
	for idx in first_indices:
		var contact_value: int = table.balls[idx].value
		if idx == surrogate and target > 0:
			# 规则 12(a)(ii)：被提名的自由球按本球的分值计，不按它原本的彩球分值罚分。
			contact_value = target
		first_values.append(contact_value)
	if first_indices.is_empty():
		first_illegal = true
	elif surrogate >= 0:
		if first_indices.size() == 1:
			first_illegal = first_indices[0] != surrogate
		elif first_indices.size() == 2 and first_indices.has(surrogate):
			var other: int = first_indices[0] if first_indices[1] == surrogate else first_indices[1]
			var other_on: bool = false
			if phase == Phase.RED:
				other_on = table.balls[other].value == 1
			elif phase == Phase.CLEARANCE:
				other_on = table.balls[other].value == clearance_value
			elif phase == Phase.COLOUR:
				other_on = declared >= 2 and table.balls[other].value == declared
			if not other_on:
				first_illegal = true
		else:
			first_illegal = true
		if phase == Phase.COLOUR:
			for idx in first_indices:
				if idx != surrogate and table.balls[idx].value == 1:
					played_at_red_foul = true
	else:
		match phase:
			Phase.RED:
				for idx in first_indices:
					if table.balls[idx].value != 1:
						first_illegal = true
			Phase.COLOUR:
				if first_indices.size() != 1:
					first_illegal = true
				elif first < 2:
					first_illegal = true
					played_at_red_foul = true
				elif declared >= 2 and first != declared:
					first_illegal = true
			Phase.CLEARANCE:
				if first_indices.size() != 1:
					first_illegal = true
				elif first != clearance_value:
					first_illegal = true

	var foul: = first_illegal or push_foul
	var highest: = 4
	if target > highest:
		highest = target
	for value in first_values:
		highest = maxi(highest, value)
	if played_at_red_foul:
		highest = 7

	var points: = 0
	var actual_target_potted: = false
	var free_potted: = false
	var pocketed_colours: Array[int] = []
	var pocketed_free_reds: Array[int] = []
	for index in balls_on_table:
		var ball: = table.balls[index]
		if not ball.sunk:
			continue
		var is_free: = index == surrogate
		if is_free:
			free_potted = true
			var free_value: int = target if target > 0 else 1
			highest = maxi(highest, free_value)
			points += free_value
			if ball.value >= 2:
				pocketed_colours.append(index)
			elif ball.value == 1:
				pocketed_free_reds.append(index)
			continue
		if ball.value == 1:
			reds_left -= 1
		elif ball.value >= 2:
			pocketed_colours.append(index)
		highest = maxi(highest, ball.value)
		var is_target_ball: bool = target > 0 and ball.value == target
		if not is_target_ball:
			foul = true
		else:
			actual_target_potted = true
		points += ball.value
	if free_potted and actual_target_potted and target != 1:
		points -= target

	if surrogate >= 0 and not foul and not table.balls[0].sunk and points == 0:
		var remaining_objects: = 0
		for i in range(1, table.balls.size()):
			remaining_objects += int(not table.balls[i].sunk)
		if remaining_objects > 2:
			var check_target: int = target if target > 0 else (1 if phase == Phase.RED else clearance_value)
			if not _has_clear_ball(table, table.balls[0].location, surrogate, check_target):
				foul = true
				highest = maxi(highest, maxi(4, check_target))

	pocketed_colours.sort()
	pocketed_colours.reverse()
	if foul or phase != Phase.CLEARANCE:
		for index in pocketed_colours:
			_respot_colour(table, index)
	else:
		if free_potted and surrogate >= 0:
			if table.balls[surrogate].value >= 2:
				_respot_colour(table, surrogate)
			else:
				_respot_red(table, surrogate)
	for index in pocketed_free_reds:
		_respot_red(table, index)

	if foul:
		last_foul = true
		current_break = 0
		penalty += highest
		var miss_called: = false
		if interactive and first_illegal:
			var continuing_full_sequence: bool = was_from_original and prev_full and prev_streak >= 1
			# WPBSA 规则 14(a)(ii)：击球前白球被斯诺克、根本看不到/打不到本球时，未击中不判 Foul and a Miss，
			# 只按普通犯规罚分（对手可选接手或让犯规方从当前球位重打，没有“复位重解”）。
			if shot_direct_on and (continuing_full_sequence or (not over_before and not beyond())):
				miss_called = true
		var third_miss: bool = false
		if miss_called:
			last_miss = true
			miss_available = true
			if was_from_original:
				miss_streak = prev_streak + 1
				miss_original_full = prev_full
				if prev_warned and prev_full and prev_streak >= 2:
					third_miss = true
			else:
				miss_streak = 1
				miss_original_full = current_full or was_sequence_full
				miss_warned = false
		else:
			miss_streak = 0
			miss_original_full = false
			miss_warned = false
		if duel:
			if player == 0:
				computer_score += highest
			else:
				score += highest
			var offender: = "锤锤" if player == 0 else opponent_name
			player = 1 - player
			if third_miss:
				_award_frame(player)
				var awarded_to: = "锤锤" if player == 0 else opponent_name
				return "第三次未击中目标球，本局判给 %s。  %d : %d" % [awarded_to, score, computer_score]
			if phase == Phase.CLEARANCE and clearance_value == 7:
				return _end_frame(table, interactive)
			# 犯规后若红球已清完，下一杆仍然是“任选一颗彩球”的 COLOUR 阶段；
			# 只有合法打进这颗彩球后才按黄绿棕蓝粉黑进入 CLEARANCE。
			if phase != Phase.CLEARANCE:
				phase = Phase.RED if reds_left > 0 else Phase.COLOUR
			foul_choice = interactive
			if interactive:
				if last_miss:
					return "%s 犯规，对手加 %d 分（Foul and a miss）。可接手、让对手重打，或复位重解。" % [offender, highest]
				if first_illegal and not shot_direct_on:
					return "%s 犯规，对手加 %d 分（被斯诺克未先击中目标球，不判 miss）。可接手，或让对手从当前球位重打。" % [offender, highest]
				return "%s 犯规，对手加 %d 分。可接手，或让对手从当前球位重打。" % [offender, highest]
			if table.balls[0].sunk:
				table.spot_cue()
			return "%s 犯规，对手加 %d 分。%s。" % [offender, highest, turn_text()]
		if phase != Phase.CLEARANCE:
			phase = Phase.RED if reds_left > 0 else Phase.COLOUR
		if interactive:
			# 单人练习/无对手模式没有“接手或让对手重打”的选择环节；
			# 白球落袋时必须直接留给 UI 进入 D 区摆球，不能停在犯规选择状态。
			if table.balls[0].sunk:
				return "白球落袋，罚 %d 分，下一杆从 D 区摆球。" % highest
			return "犯规，罚 %d 分。下一杆打%s。" % [highest, target_label()]
		if table.balls[0].sunk:
			table.spot_cue()
			return "白球落袋，罚 %d 分，下一杆从 D 区摆球。" % highest
		return "犯规，罚 %d 分。下一杆打%s。" % [highest, target_label()]

	miss_streak = 0
	miss_original_full = false
	miss_warned = false
	miss_sequence_active = false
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
			if points > 0:
				phase = Phase.CLEARANCE if reds_left <= 0 else Phase.RED
			else:
				phase = Phase.RED if reds_left > 0 else Phase.COLOUR
		Phase.CLEARANCE:
			if actual_target_potted:
				if clearance_value == 7:
					if duel:
						return _end_frame(table, interactive)
					phase = Phase.COMPLETE
					return "清台完成，按 R 重新开球。"
				clearance_value += 1
				if clearance_value == 7 and duel and absi(score - computer_score) > 7:
					return _end_frame(table, interactive)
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
		free_available = false
		nominated = -1
		declared_colour = -1
		foul_choice = false
		miss_available = false
		miss_streak = 0
		miss_sequence_active = false
		miss_original_full = false
		miss_warned = false
		phase = Phase.CLEARANCE
		clearance_value = 7
		reds_left = 0
		table.balls[21].sunk = true
		table.balls[0].sunk = true
		_respot_colour(table, 21)
		# 规则 4(b)(ii)：重摆黑球后双方抽签决定谁先打。
		player = randi() % 2
		if not interactive:
			table.spot_cue()
		return "比分相同，重摆黑球；抽签后由 %s 从 D 区先打。" % ("锤锤 " if player == 0 else opponent_name)
	phase = Phase.COMPLETE
	winner = 0 if score > computer_score else 1
	free_available = false
	nominated = -1
	declared_colour = -1
	return "%s获胜  %d : %d  ·  按 R 再开一局" % ["锤锤 " if winner == 0 else opponent_name, score, computer_score]

func _award_frame(winner_index: int) -> void:
	phase = Phase.COMPLETE
	winner = winner_index
	current_break = 0
	free_available = false
	nominated = -1
	declared_colour = -1
	foul_choice = false
	miss_available = false
	miss_streak = 0
	miss_sequence_active = false
	miss_original_full = false
	miss_warned = false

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
	# 规则 7(g)：所有点位被占时，沿本位点位向顶库方向找最近空位。
	var x: = own.x + 0.001
	while x <= limit:
		var point: = Vector2(x, own.y)
		if table.spot_available(point):
			table.place_ball(index, point)
			return
		x += 0.001
	# 规则 7(h)：粉球/黑球顶库方向无空位时，在中线上离本位最近处放置。
	if index >= 20:
		x = own.x - 0.001
		while x >= - limit:
			var point: = Vector2(x, 0.0)
			if table.spot_available(point):
				table.place_ball(index, point)
				return
			x -= 0.001
	else:
		x = own.x - 0.001
		while x >= - limit:
			var point: = Vector2(x, own.y)
			if table.spot_available(point):
				table.place_ball(index, point)
				return
			x -= 0.001

func _respot_red(table: Table, index: int) -> void:
	var spacing: = 2.0 * Table.BALL_RADIUS + 0.0001
	var home: = Vector2(Table.SPOTS[4].x + spacing, 0.0)
	if table.spot_available(home):
		table.place_ball(index, home)
		return
	var limit: = Table.HALF_LENGTH - Table.BALL_RADIUS
	for direction: float in [-1.0, 1.0]:
		var x: = home.x + direction * 0.001
		while absf(x) <= limit:
			var point: = Vector2(x, 0.0)
			if table.spot_available(point):
				table.place_ball(index, point)
				return
			x += direction * 0.001
	table.place_ball(index, home)