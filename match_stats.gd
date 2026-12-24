extends RefCounted
const T = preload("res://table_physics.gd")
const A = preload("res://aim_geometry.gd")
const R = preload("res://snooker_rules.gd")
const AI = preload("res://computer_player.gd")
enum {POINTS, BALLS, ATTACK, HIT, LONG, LONG_HIT, SAFETY, HELD, BEST}
var match_id: = 0
var frame_id: = 0
var serial: = 0
var frames: = {}
var events: = []
var active: = {}
var pending: = -1
var run: = 0
var current: = []
var totals: = []

func blank() -> Array:
	return [[0, 0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0, 0, 0, 0]]

func start_match() -> void :
	match_id += 1
	frames.clear()
	totals = blank()
	reset_frame()

func reset_frame() -> void :
	frame_id = frames.size() + 1
	current = blank()
	events = []
	active = {}
	pending = -1
	run = 0

func key() -> String:
	return "%d/%d" % [match_id, frame_id]

static func is_long(a: Vector2, b: Vector2) -> bool:

	return a.distance_to(b) > Vector2(T.HALF_LENGTH, 0).x

func lock(table: T, rules: R, aim: Vector2, speed: float, tip: Vector2, opening: bool, plan = null) -> void :
	if not active.is_empty() or frames.has(key()): return
	serial += 1
	var cue: = table.balls[0].location
	var c: = A.first_contact(table, aim)
	var target: = c.ball
	var pocket: = -1
	var kind: = "unknown"
	var why: = "no_direct_intent"
	var direct: = target > 0 and c.distance <= A.rail_distance(cue, aim) + 0.001 and rules.can_hit_index(table, target)
	if plan != null and plan.target > 0 and plan.pocket_id >= 0:
		target = plan.target
		pocket = plan.pocket_id
		kind = "attack"
		why = "planned_pot"
	elif opening and plan != null:
		kind = "safety"
		why = "break_off"
	elif not direct:
		if rules._snookered(table) or (plan != null and not opening):
			kind = "escape"
			why = "indirect_escape"
	elif plan != null and not plan.pressured:
		kind = "safety"
		why = "planned_safety"
	else:
		var reach: = table.straight_reach(speed, tip)
		var ray: = c.object_direction
		var mouth_distance: = A.rail_distance(c.object_center, ray, 0.0)
		var available: = maxf(0.0, reach - c.distance)
		var impact_speed: = sqrt(2.0 * table.rolling_deceleration * available) * maxf(0.0, ray.dot(aim))
		var travel: = table.straight_reach(impact_speed, Vector2.ZERO)
		for i in T.POCKETS.size():
			var delta: = T.pocket_center(i) - c.object_center
			var depth: = delta.dot(ray)
			if depth <= 0.0 or absf(depth - mouth_distance) > 0.245 or ray.dot(T.pocket_outward(i)) < 0.21: continue
			if absf(delta.cross(ray)) > T.pocket_axes(i).x + 0.4 * T.BALL_RADIUS: continue
			if travel < mouth_distance or not AI._open_path(table, c.object_center, c.object_center + ray * mouth_distance, target): continue
			kind = "attack"
			why = "clear_reachable_pocket"
			pocket = i
			break
		if pocket < 0 and reach >= c.distance:
			if rules._snookered(table) and not opening:
				kind = "escape"
				why = "snookered"
			elif opening or c.cut_angle > 0.75 or travel < 0.45 or (mouth_distance > 0.0 and A.pot_line(c.object_center, ray).near_mouth > 0.18):
				kind = "safety"
				why = "break_off" if opening else "controlled_contact"
	var obj: = table.balls[target].location if target > 0 else Vector2.ZERO
	active = {"match_id": match_id, "frame_id": frame_id, "shot_id": serial, "player": rules.player, 
		"cue": cue, "object": obj, "target": target, "pocket": pocket, "intent": kind, "reason": why, 
		"long": kind == "attack" and is_long(cue, obj), "respotted": rules.respotted_black}


func drops(table: T, rules: R) -> Dictionary:
	var result: = {}
	for i in rules.balls_on_table:
		if i > 0 and table.balls[i].sunk:
			result[i] = T._nearest_pocket(table.balls[i].location)
	return result

func settle(rules: R, potted: Dictionary) -> void :
	if active.is_empty(): return
	var e: = active
	active = {}
	var who: int = e.player
	var row: Array = current[who]
	var scored: = not rules.last_foul and rules.last_points > 0
	if pending >= 0 and pending != who:
		current[pending][SAFETY] += 1
		current[pending][HELD] += int( not scored)
	pending = -1
	var success: bool = scored and potted.get(e.target, -2) == e.pocket
	if e.intent == "attack":
		row[ATTACK] += 1
		row[HIT] += int(success)
		if e.long:
			row[LONG] += 1
			row[LONG_HIT] += int(success)
	elif e.intent == "safety":
		if rules.last_foul: row[SAFETY] += 1
		elif not scored and rules.player != who and rules.winner < 0: pending = who
	if scored:
		row[BALLS] += potted.size()
		run += rules.last_points
		row[BEST] = maxi(row[BEST], run)
	if not scored or rules.player != who or rules.winner >= 0 or rules.respotted_black != e.respotted: run = 0
	e.merge({"foul": rules.last_foul, "points": rules.last_points, "drops": potted, "hit": success})
	events.append(e)

func commit(rules: R, wins: Vector2i) -> bool:
	if frames.has(key()) or rules.winner < 0 or rules.foul_choice or rules.phase != R.Phase.COMPLETE: return false
	current[0][POINTS] = rules.score
	current[1][POINTS] = rules.computer_score
	frames[key()] = {"winner": rules.winner, "wins": wins, "stats": current.duplicate(true), "shots": events.duplicate(true)}
	for i in 2:
		for j in BEST: totals[i][j] += current[i][j]
		totals[i][BEST] = maxi(totals[i][BEST], current[i][BEST])
	pending = -1
	run = 0
	return true

static func pct(hits: int, tries: int) -> String:
	return "—" if tries == 0 else "%d%%" % roundi(100.0 * hits / tries)

func values(i: int) -> Array:
	var s: Array = totals[i]
	return [str(s[POINTS]), str(s[BALLS]), pct(s[HIT], s[ATTACK]), pct(s[LONG_HIT], s[LONG]), pct(s[HELD], s[SAFETY]), str(s[BEST])]
