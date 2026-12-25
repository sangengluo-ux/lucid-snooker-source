extends RefCounted

const Table: = preload("res://table_physics.gd")
const Rules: = preload("res://snooker_rules.gd")
const Preview: = preload("res://shot_preview.gd")
const NAMES: = ["阿鸡", "老色", "阿宝", "老猫", "老表"]
const CHINESE: = [true, true, true, true, true]
const LEVEL_NAMES: = ["1级 · 入门", "2级 · 职业", "3级 · 大师"]
const LEVEL_NOTES: = [
	"1级 入门：参考世界第12–16位（艾伦、韦克林、常冰玉、肖国栋、周跃龙）的击球风格，准度与走位一般，防守偏松，会有明显失误。",
	"2级 职业：参考世界第6–11位（希金斯、墨菲、凯伦·威尔逊、威廉姆斯、霍金斯、奥沙利文）的控场与均衡，机会不好会主动做安全球。",
	"3级 大师：参考世界第1–5位（吴宜泽、赵心童、特鲁姆普、罗伯逊、塞尔比）的连续进攻与防守控制，每场随机匹配一位的击球习惯。"
]

# 难度档位参数（0=入门 / 1=职业 / 2=大师）。
# 思路从“能不能进”升级为职业球员的单杆期望值：
# 1) 进攻要同时权衡进球把握、下一杆走位、以及打丢后留给对手的机会；
# 2) 没有好机会或走位不理想时，主动打回球/防守：优先把母球留到库边或开球区、不给对手简单球；
# 3) 比分落后才更积极抢攻，领先时更重视回球与安全球，而不是每一杆都硬拼。
const TRAP_BEHIND: = [0.06, 0.10, 0.13]
const TRAP_CLEARANCE: = [0.0, 0.03, 0.05]
const SAFETY_VARIATION: = [0.20, 0.14, 0.10]
const SAFETY_CONTROL: = [0.15, 0.58, 0.82]
const SAFETY_NOISE: = [0.75, 0.42, 0.24]
const POT_BASE: = [7.5, 10.0, 10.5]
const POINT_WEIGHT: = [2.4, 3.0, 3.2]
const CONT_WEIGHT: = [2.4, 6.0, 7.2]
const OPP_RISK_WEIGHT: = [6.0, 12.5, 15.5]
const SAFETY_BASE: = [8.0, 8.8, 9.0]
const SAFETY_OPP_WEIGHT: = [4.0, 7.4, 9.0]
const EXEC_SIGMA: = [0.00068, 0.00044, 0.00028]
const EXEC_SAFETY_SIGMA: = [0.0045, 0.0030, 0.0018]
const EXEC_PACE: = [0.042, 0.036, 0.028]
const ESCAPE_TRIES: = [2, 4, 5]

# 现役世界排名前 16 的击球习惯档案（2026-12-21 官方排名），按三档 AI 实力分组。
# pot=进球能力，safety=安全球执行与落点控制，position=连续走位，aggr=进攻意愿，
# safe=防守意愿，long=长台把握，thin=偏好蹭球堆薄边回安全区，tempo=出杆节奏（越大越慢、越耐心）。
# 数据与风格依据：WST 2025/26–2026/27 赛季平均出杆时间、破百/50+、胜率，及 2026 世锦赛安全球成功率
# （吴宜泽 81.4% 仅次于塞尔比）等公开统计与技战术评述整理，数值用于相对强弱与习惯差异，不是对真实球员的精确复刻。
const PRO_STYLES: = [
	[
		{"name": "马克·艾伦", "rank": 12, "pot": 0.94, "safety": 0.84, "position": 0.89, "aggr": 1.10, "safe": 0.95, "long": 1.06, "thin": 1.02, "tempo": 1.00},
		{"name": "克里斯·韦克林", "rank": 13, "pot": 0.91, "safety": 0.82, "position": 0.86, "aggr": 1.00, "safe": 1.00, "long": 1.00, "thin": 1.00, "tempo": 1.03},
		{"name": "常冰玉", "rank": 14, "pot": 0.93, "safety": 0.78, "position": 0.85, "aggr": 1.12, "safe": 0.86, "long": 1.05, "thin": 0.92, "tempo": 0.96},
		{"name": "肖国栋", "rank": 15, "pot": 0.92, "safety": 0.86, "position": 0.88, "aggr": 1.00, "safe": 1.08, "long": 1.00, "thin": 1.06, "tempo": 1.04},
		{"name": "周跃龙", "rank": 16, "pot": 0.91, "safety": 0.79, "position": 0.87, "aggr": 1.06, "safe": 0.92, "long": 1.12, "thin": 0.96, "tempo": 1.00}
	],
	[
		{"name": "约翰·希金斯", "rank": 6, "pot": 0.94, "safety": 0.96, "position": 0.96, "aggr": 0.94, "safe": 1.16, "long": 1.00, "thin": 1.16, "tempo": 1.08},
		{"name": "肖恩·墨菲", "rank": 7, "pot": 0.96, "safety": 0.83, "position": 0.92, "aggr": 1.14, "safe": 0.86, "long": 1.10, "thin": 0.98, "tempo": 0.98},
		{"name": "凯伦·威尔逊", "rank": 8, "pot": 0.94, "safety": 0.87, "position": 0.90, "aggr": 1.04, "safe": 0.94, "long": 1.02, "thin": 0.98, "tempo": 0.93},
		{"name": "马克·威廉姆斯", "rank": 9, "pot": 0.95, "safety": 0.88, "position": 0.92, "aggr": 1.08, "safe": 0.92, "long": 1.14, "thin": 1.04, "tempo": 0.91},
		{"name": "巴里·霍金斯", "rank": 10, "pot": 0.92, "safety": 0.93, "position": 0.88, "aggr": 0.90, "safe": 1.14, "long": 1.00, "thin": 1.12, "tempo": 1.08},
		{"name": "罗尼·奥沙利文", "rank": 11, "pot": 0.96, "safety": 0.88, "position": 0.98, "aggr": 1.16, "safe": 0.96, "long": 1.12, "thin": 1.08, "tempo": 0.80}
	],
	[
		{"name": "吴宜泽", "rank": 1, "pot": 0.95, "safety": 0.92, "position": 0.92, "aggr": 1.16, "safe": 0.90, "long": 1.10, "thin": 0.94, "tempo": 0.94},
		{"name": "赵心童", "rank": 2, "pot": 0.97, "safety": 0.86, "position": 0.94, "aggr": 1.18, "safe": 0.86, "long": 1.15, "thin": 0.92, "tempo": 0.86},
		{"name": "贾德·特鲁姆普", "rank": 3, "pot": 0.96, "safety": 0.90, "position": 0.93, "aggr": 1.12, "safe": 0.92, "long": 1.18, "thin": 1.00, "tempo": 0.95},
		{"name": "尼尔·罗伯逊", "rank": 4, "pot": 0.95, "safety": 0.92, "position": 0.97, "aggr": 1.04, "safe": 1.00, "long": 1.16, "thin": 1.06, "tempo": 1.02},
		{"name": "马克·塞尔比", "rank": 5, "pot": 0.94, "safety": 0.99, "position": 0.95, "aggr": 0.88, "safe": 1.25, "long": 0.94, "thin": 1.18, "tempo": 1.18}
	]
]


class Candidate:
	var direction: Vector2
	var speed: float
	var merit: float
	var object_run: = 0.0
	var cue_run: = 0.0
	var fullness: = 1.0
	var middle: = false
	var target: = -1
	var pocket_id: = -1
	var pressured: = false
	var tip: = Vector2.ZERO
	var elevation: = 0.0
	var is_safety: = false
	var safety_kind: = ""
	var aim_ball: = -1
	var bias: = 0.0
	var result_ev: = 0.0
	var result_opp: = 0.0
	var result_conf: = 0.0

	func duplicate_shot() -> Candidate:
		var other: = Candidate.new(direction, speed, merit)
		other.target = target
		other.pocket_id = pocket_id
		other.cue_run = cue_run
		other.object_run = object_run
		other.fullness = fullness
		other.middle = middle
		other.tip = tip
		other.elevation = elevation
		other.is_safety = is_safety
		other.safety_kind = safety_kind
		other.aim_ball = aim_ball
		other.bias = bias
		return other

	func _init(line: Vector2, pace: float, rank: float) -> void :
		direction = line
		speed = pace
		merit = rank

var simulation: = Preview.new()
var candidates: Array[Candidate] = []
var selected: Candidate
var index: = -1
var ready: = false
var best_result: = - INF
var safety_only: = false
var selected_scores: = false
var level: = 1
var profile: = 0
var active_pro: Dictionary = {}
var active_pro_index: = -1

func reset_style() -> void :
	active_pro_index = -1
	active_pro = {}

func _ensure_pro_style() -> void :
	var tier: Array = PRO_STYLES[clampi(level, 0, 2)]
	if active_pro_index < 0 or active_pro_index >= tier.size():
		rng.randomize()
		active_pro_index = rng.randi_range(0, tier.size() - 1)
	active_pro = tier[active_pro_index]

func _sp(key: String, fallback: float) -> float:
	if active_pro.is_empty():
		return fallback
	return float(active_pro.get(key, fallback))

func style_display_name() -> String:
	_ensure_pro_style()
	return str(active_pro.get("name", "职业"))

func _tempo_norm() -> float:
	# 0 = 快节奏（奥沙利文/赵心童），1 = 慢而耐心（塞尔比/希金斯）。
	return clampf((_sp("tempo", 1.0) - 0.80) / 0.40, 0.0, 1.0)

var attack_value: = 1.0
var opening: = false
var score_gap: = 0
var attack_floor_now: = 0.5
var table_opp_chance: = 0.0
var evaluated_pots: = 0
var evaluated_safeties: = 0

var rng: = RandomNumberGenerator.new()

const BREAKS = [
	Vector3(0.19, 0.81, 3.9), Vector3(0.205, 0.81, 3.9), Vector3(0.238, 0.81, 4.38)]
var pattern: = 0
var last_break: = -1
var previous_trap: = false
var seek_trap: = false
var reply_rules: = Rules.new()
var safety_trials: = 0

const OPEN_ROUTES: = [
	[Vector2(0, - 0.12), Vector2(1, 0.09), Vector2(2, - 0.1)], 
	[Vector2(0, - 0.06), Vector2(1, 0.05), Vector2(2, - 0.05)], 
	[Vector2(0, 0), Vector2(1, 0), Vector2(2, 0)]
]
var pace_shift: = 0.0

func choose_opening_position(table: Table, difficulty: = 1) -> void :
	var routes: Array = OPEN_ROUTES[clampi(difficulty, 0, 2)]
	var pick: = rng.randi_range(0, routes.size() - 1)
	if pick == last_break:
		pick = (pick + rng.randi_range(1, routes.size() - 1)) % routes.size()
	last_break = pick
	pattern = int(routes[pick].x)
	pace_shift = routes[pick].y
	var side: = -1.0 if rng.randf() < [0.65, 0.32, 0.55, 0.7, 0.31][profile] else 1.0
	var at: = Vector2(Table.BAULK_X - 0.085, side * BREAKS[pattern].x)
	if table.valid_cue_position(at): table.place_ball(0, at)
	else: table.spot_cue()

func begin(table: Table, rules: Rules, maximum_speed: float, conservative: = false, difficulty: = 1, break_off: = false) -> void :
	opening = break_off
	search_escape = false
	safety_only = conservative
	level = clampi(difficulty, 0, 2)
	_ensure_pro_style()
	var gap: = rules.score - rules.computer_score
	score_gap = gap
	var available: = rules.remaining()
	attack_value = 0.78 if gap > available else clampf(1.0 + float(gap) / 95.0, 0.72, 1.42)
	selected_scores = false
	var cue: = table.balls[0].location
	if opening:

		var side: = signf(cue.y)
		var outer: = table.balls[11 if side < 0 else 15].location
		var route: Vector3 = BREAKS[pattern]
		var offset: = route.y * 2 * Table.BALL_RADIUS
		var line: = cue.direction_to(outer).rotated(side * asin(offset / cue.distance_to(outer)))
		selected = Candidate.new(line, minf(maximum_speed, route.z + pace_shift), 1.0)
		selected.tip = Vector2( - side * 0.45, 0.32)
		candidates.assign([selected])
		best_result = 1.0
		ready = true
		return

	safety_trials = 0
	evaluated_pots = 0
	evaluated_safeties = 0
	var trap_rate: float = TRAP_BEHIND[level] if gap > available else TRAP_CLEARANCE[level]
	# 慢节奏、耐心的战术型球员更愿意主动做斯诺克；快节奏进攻手较少刻意藏球。
	trap_rate *= lerpf(0.82, 1.18, _tempo_norm())
	seek_trap = not previous_trap and rng.randf() < trap_rate
	reply_rules.phase = rules.phase
	reply_rules.clearance_value = rules.clearance_value
	reply_rules.reds_left = rules.reds_left
	reply_rules.nominated = rules.nominated
	reply_rules.declared_colour = rules.declared_colour
	reply_rules.free_available = rules.free_available
	table_opp_chance = _opponent_chance(table, rules)
	var pots: Array[Candidate] = []
	var reachable_safety: Array = []
	var blocked: Array[Candidate] = []
	var banks: Array[Candidate] = []
	for i in range(1, table.balls.size()):
		var ball: = table.balls[i]
		if ball.sunk or not rules.can_hit_index(table, i):
			continue
		var direct: = cue.direction_to(ball.location)
		var distance: = cue.distance_to(ball.location)
		var pace: = minf(maximum_speed, 1.34 + distance * 0.81)
		if _open_path(table, cue, ball.location.move_toward(cue, 2.0 * Table.BALL_RADIUS), i):
			# 每个可正常碰到的目标球，都准备“轻推回球 / 低杆拉回 / 薄球回球”等防守选择；
			# 不再只把母球随便碰一下，而是用模拟结果比较谁给对手的机会最少、母球落点更安全。
			reachable_safety.append({
				"index": i,
				"distance": distance,
				"direct": _make_direct_safeties(direct, distance, i, maximum_speed, table.rolling_deceleration),
				"cut": _make_cut_safeties(table, cue, ball, i, direct, distance, maximum_speed)
			})
			if not conservative:
				for p in range(Table.POCKETS.size()):
					var pocket: Vector2 = Table.pocket_center(p)
					var normal: = ball.location.direction_to(pocket)
					var ghost: = ball.location - normal * (2.0 * Table.BALL_RADIUS)
					var direction: = cue.direction_to(ghost)
					var fullness: = direction.dot(normal)
					if fullness < 0.2 or not _open_path(table, cue, ghost, i) or not _open_path(table, ball.location, pocket, i):
						continue
					var reach: = ball.location.distance_to(pocket)
					var exit_speed: = sqrt(0.24 + 2.0 * table.rolling_deceleration * reach)
					var speed: = clampf(sqrt(0.58 * distance + pow(exit_speed * 1.53 / fullness, 2.0)), 1.12, maximum_speed)
					var merit: = fullness * 6.0 - reach * 1.18 - distance * 1.42
					merit -= 2.8 * smoothstep(1.35, 2.45, distance) + 3.0 * (1.0 - smoothstep(0.4, 0.8, fullness))
					if rules.phase == Rules.Phase.COLOUR:
						merit += [0.0, 0.0, 0.0, 0.1, 0.25, 0.6, 1.9, 2.65][ball.value]
					var pot: = Candidate.new(direction, speed, merit)
					pot.target = i
					pot.pocket_id = p
					pot.aim_ball = i
					pot.object_run = reach
					pot.cue_run = distance
					pot.fullness = fullness
					pot.middle = Table.is_middle_pocket(p)
					pots.append(pot)
		else:
			blocked.append(Candidate.new(direct, pace, - distance))
			for end in [-1.0, 1.0]:
				var x_end: float = end * (Table.HALF_LENGTH - Table.BALL_RADIUS)
				var reflected: = Vector2(2 * x_end - ball.location.x, ball.location.y)
				var rail_hit: = cue.lerp(reflected, (x_end - cue.x) / (reflected.x - cue.x))
				if absf(rail_hit.y) < Table.HALF_WIDTH - 0.13 and _open_path(table, cue, rail_hit, i):
					banks.append(Candidate.new(cue.direction_to(reflected), minf(maximum_speed, 1.6 + cue.distance_to(reflected) * 0.65), - cue.distance_to(reflected)))
			for side: float in [-1.0, 1.0]:
				var rail: = side * (Table.HALF_WIDTH - Table.BALL_RADIUS)
				var mirrored: = Vector2(ball.location.x, 2.0 * rail - ball.location.y)
				var path: = cue.direction_to(mirrored)
				if absf(path.y) < 0.001:
					continue
				var to_rail: = (rail - cue.y) / path.y
				var rebound: = cue + path * to_rail
				if to_rail > 0.0 and absf(rebound.x) < Table.HALF_LENGTH - 0.13 and absf(rebound.x) > 0.11 and _open_path(table, cue, rebound, i):
					var run: = cue.distance_to(mirrored)
					var compensated: = cue.direction_to(Vector2(cue.x + (mirrored.x - cue.x) * 0.91, mirrored.y))
					banks.append(Candidate.new(compensated, minf(maximum_speed, 1.7 + run * 0.66), - run))

	# ============ 进攻候选：先挑几何上最有希望的 4 个进球点，只对最好的两个做走位变线 ============
	pots.sort_custom( func(a: Candidate, b: Candidate) -> bool: return a.merit > b.merit)
	var top_pots: Array = pots.slice(0, 4)
	var fit_pots: Array[Candidate] = []
	var attack_noise: float = float([2.2, 1.05, 0.72][level])
	for pi in range(top_pots.size()):
		var pot: Candidate = top_pots[pi]
		pot.is_safety = false
		pot.aim_ball = pot.target
		pot.bias = rng.randf_range(-1.0, 1.0) * attack_noise
		fit_pots.append(pot)
		if pi == 0:
			# 柔和跟进：减速并略抬高杆，争取留下更近的下一颗球。
			var follow_shot: Candidate = pot.duplicate_shot()
			follow_shot.speed = minf(maximum_speed, maxf(1.02, pot.speed * 0.86))
			follow_shot.tip = Vector2(0.0, 0.14)
			follow_shot.bias = pot.bias * 0.55
			fit_pots.append(follow_shot)
			# 定杆/低杆：控制母球不跟着目标球跑远，是围球走位最常用的杆法。
			var stun_shot: Candidate = pot.duplicate_shot()
			stun_shot.speed = minf(maximum_speed, pot.speed * 1.05)
			stun_shot.tip = Vector2(0.0, -0.26)
			stun_shot.bias = pot.bias * 0.5
			fit_pots.append(stun_shot)
			# 一侧加塞变线：让母球撞库后改变落点，给下一颗彩球/红球留位置。
			var side_shot: Candidate = pot.duplicate_shot()
			side_shot.speed = minf(maximum_speed, pot.speed * 1.16)
			side_shot.tip = Vector2(0.28 if pot.pocket_id % 2 == 0 else - 0.28, 0.12)
			side_shot.bias = pot.bias * 0.45
			fit_pots.append(side_shot)
		elif pi == 1:
			var follow_second: Candidate = pot.duplicate_shot()
			follow_second.speed = minf(maximum_speed, maxf(1.02, pot.speed * 0.88))
			follow_second.tip = Vector2(0.0, 0.12)
			follow_second.bias = pot.bias * 0.5
			fit_pots.append(follow_second)

	# ============ 防守/回球候选：把“蹭球堆薄边回安全区”放在首位，轻推只留对照 ============
	reachable_safety.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.distance) < float(b.distance))
	var clustered_entries: Array = []
	for entry in reachable_safety:
		if _cluster_count(table, int(entry.index)) >= 1:
			clustered_entries.append(entry)
	var pool: Array[Candidate] = []
	for rank in range(mini(4, reachable_safety.size())):
		var entry: Dictionary = reachable_safety[rank]
		var direct_opts: Array = entry.direct
		var cut_opts: Array = entry.cut
		var thin_opts: Array[Candidate] = []
		var other_cuts: Array[Candidate] = []
		for c in cut_opts:
			if c.safety_kind == "thin": thin_opts.append(c)
			else: other_cuts.append(c)
		if rank == 0:
			for k in range(mini(4, thin_opts.size())): _push_unique(pool, thin_opts[k])
			if other_cuts.size() > 0: _push_unique(pool, other_cuts[0])
			if direct_opts.size() > 1: _push_unique(pool, direct_opts[1])
			if direct_opts.size() > 0: _push_unique(pool, direct_opts[0])
		elif rank == 1:
			if thin_opts.size() > 0: _push_unique(pool, thin_opts[0])
			if other_cuts.size() > 0: _push_unique(pool, other_cuts[0])
			if direct_opts.size() > 1: _push_unique(pool, direct_opts[1])
			elif direct_opts.size() > 0: _push_unique(pool, direct_opts[0])
		elif rank == 2:
			if cut_opts.size() > 0: _push_unique(pool, _prefer_thin(cut_opts))
			if direct_opts.size() > 1: _push_unique(pool, direct_opts[1])
		else:
			if cut_opts.size() > 0: _push_unique(pool, _prefer_thin(cut_opts))
	# 有球堆时，把球堆前缘的薄边方案作为独立战术加入候选，保证一定会被模拟评估。
	for entry in clustered_entries:
		for c in entry.cut:
			if c.safety_kind == "thin":
				_push_unique(pool, c)
				break
		if pool.size() >= 12: break
	for entry in reachable_safety:
		if pool.size() >= 12: break
		for c in entry.cut:
			if pool.size() >= 12: break
			if c.safety_kind == "thin": _push_unique(pool, c)
		for c in entry.cut:
			if pool.size() >= 12: break
			if c.safety_kind != "thin": _push_unique(pool, c)
		if pool.size() >= 12: break
	# 轻推贴球只保留一条作为对照，防止候选表被“轻推贴堆”占满。
	var soft_kept: = 0
	var trimmed: Array[Candidate] = []
	for c in pool:
		if c.safety_kind == "soft":
			soft_kept += 1
			if soft_kept > 1: continue
		trimmed.append(c)
	if trimmed.size() < 6 and not reachable_safety.is_empty():
		for entry in reachable_safety:
			for option in entry.direct:
				if trimmed.size() >= 10: break
				_push_unique(trimmed, option)
			for option in entry.cut:
				if trimmed.size() >= 10: break
				_push_unique(trimmed, option)
			if trimmed.size() >= 10: break
	var ordered_safeties: Array[Candidate] = []
	ordered_safeties.assign(trimmed.slice(0, 12))
	var variation: float = SAFETY_VARIATION[level] * lerpf(1.05, 0.90, _tempo_norm())
	for safety in ordered_safeties:
		safety.is_safety = true
		safety.target = -1
		safety.speed = minf(maximum_speed, maxf(0.45, safety.speed * rng.randf_range(1.0 - variation, 1.0 + variation)))
		safety.bias = rng.randf_range(-1.0, 1.0)
	if ordered_safeties.is_empty():
		for line in _edges(table, rules, cue):
			var edge_shot: Candidate = Candidate.new(line, minf(maximum_speed, 3.2), 0.3)
			edge_shot.is_safety = true
			edge_shot.bias = rng.randf_range(-1.0, 1.0)
			ordered_safeties.append(edge_shot)

	# 交错排布进攻与防守候选，保证搜索预算内一定同时比较过“攻”和“守”，
	# 不会再像以前那样只模拟了前几杆进攻就匆忙下结论。
	candidates.clear()
	var pot_cursor: = 0
	var safety_cursor: = 0
	while pot_cursor < fit_pots.size() or safety_cursor < ordered_safeties.size():
		if pot_cursor < fit_pots.size():
			candidates.append(fit_pots[pot_cursor])
			pot_cursor += 1
		if safety_cursor < ordered_safeties.size():
			candidates.append(ordered_safeties[safety_cursor])
			safety_cursor += 1
	if ordered_safeties.is_empty() and not blocked.is_empty():
		banks.sort_custom( func(a: Candidate, b: Candidate) -> bool: return a.merit > b.merit)
		for bank in banks.slice(0, 5):
			bank.is_safety = true
			candidates.append(bank)
			for turn in [ - 0.017, 0.017]:
				var bank_alt: Candidate = Candidate.new(bank.direction.rotated(turn), bank.speed, bank.merit - 0.1)
				bank_alt.is_safety = true
				candidates.append(bank_alt)
		var nearest: = blocked[0]
		for angle: float in [-0.052, 0.052, -0.12, 0.12, 0.0]:
			var blocked_alt: Candidate = Candidate.new(nearest.direction.rotated(angle), nearest.speed, nearest.merit)
			blocked_alt.is_safety = true
			candidates.append(blocked_alt)
	if candidates.is_empty():
		var fallback_shot: Candidate = Candidate.new(cue.direction_to(Vector2.ZERO), minf(2.2, maximum_speed), 0.0)
		fallback_shot.is_safety = true
		candidates.append(fallback_shot)
	search_escape = ordered_safeties.is_empty() or not failed_lines.is_empty() or ( not blocked.is_empty() and pots.is_empty() and rules._snookered(table))
	escape_limit = maximum_speed
	var fresh: = candidates.filter( func(c: Candidate) -> bool: return _fresh(c.direction))
	if not fresh.is_empty(): candidates.assign(fresh)
	selected = candidates[0]
	ready = false
	best_result = - INF
	index = -1

func advance(table: Table, rules: Rules) -> void :
	if ready:
		return
	if search_escape:
		search_escape = false
		_escape(table, rules, escape_limit)
		selected = candidates[0]
	if index < 0 or simulation.complete:
		index += 1
		if index == candidates.size():
			ready = true
			return
		var prior_angle: = table.elevation
		table.elevation = candidates[index].elevation
		simulation.start(table, candidates[index].direction, candidates[index].speed, candidates[index].tip)
		table.elevation = prior_angle
	simulation.advance(5500)

	if simulation.contact_index >= 0 and not rules.can_hit_index(table, simulation.contact_index):
		simulation.complete = true
		return
	if not simulation.complete:
		return
	var legal: = simulation.contact_index >= 0 and rules.can_hit_index(table, simulation.contact_index)
	var points: = 0
	var value: = table.balls[simulation.contact_index].value if simulation.contact_index >= 0 else -1
	var declared: = rules.declared_colour
	var free_ball: = rules.nominated >= 0
	var on_value: = 1
	if rules.phase == Rules.Phase.CLEARANCE:
		on_value = rules.clearance_value
	elif rules.phase == Rules.Phase.COLOUR:
		if free_ball and declared >= 2:
			on_value = declared
		elif declared >= 2:
			on_value = declared
		elif free_ball and value >= 2:
			on_value = value
		else:
			on_value = value if value >= 2 else 0
	if simulation.table.balls[0].sunk:
		legal = false
	for i in range(table.balls.size()):
		if table.balls[i].sunk or not simulation.table.balls[i].sunk:
			continue
		var potted: = table.balls[i].value
		var free: = i == rules.nominated
		if free:
			legal = legal and on_value > 0
			points += on_value if on_value > 0 else 1
		else:
			legal = legal and potted == on_value
			points += potted
	var result: = simulation.table
	var plan: = candidates[index]
	var intended: = plan.target > 0 and simulation.contact_index == plan.target and result.balls[plan.target].sunk and Table._nearest_pocket(result.balls[plan.target].location) == plan.pocket_id
	if intended:
		if free_ball and plan.target == rules.nominated:
			if table.balls[plan.target].value >= 2:
				rules._respot_colour(result, plan.target)
			else:
				rules._respot_red(result, plan.target)
		elif rules.phase == Rules.Phase.COLOUR and plan.target >= Rules.FIRST_COLOUR:
			rules._respot_colour(result, plan.target)
	var next_value: = -1
	var next_any_colour: = false
	if points > 0:
		match rules.phase:
			Rules.Phase.RED:
				next_value = 2
				next_any_colour = true
			Rules.Phase.COLOUR:
				next_value = 1 if rules.reds_left > 0 else 2
			Rules.Phase.CLEARANCE:
				if free_ball and plan.target == rules.nominated:
					next_value = rules.clearance_value
				else:
					next_value = mini(7, rules.clearance_value + 1)
	else:
		next_value = rules.clearance_value if rules.phase == Rules.Phase.CLEARANCE else (1 if rules.reds_left > 0 else 2)
	var position: = _next_chance(result, next_value, next_any_colour) if points > 0 else 0.0
	var landing: = result.balls[0].location
	var distance_to_rail: = minf(Table.HALF_LENGTH - absf(landing.x), Table.HALF_WIDTH - absf(landing.y))
	var rail: = 1.0 - smoothstep(0.026, 0.24, distance_to_rail)
	var baulk: = 1.0 - smoothstep(Table.BAULK_X - 0.04, Table.BAULK_X + 0.28, landing.x)
	var opp_after: = _opponent_chance(result, rules) if not result.balls[0].sunk else 1.2
	var control: float = SAFETY_CONTROL[level] * _sp("safety", 0.9)
	var aggr: float = _sp("aggr", 1.0)
	var safe_pref: float = _sp("safe", 1.0)
	var thin_pref: float = _sp("thin", 1.0)
	var pos_pref: float = _sp("position", 0.92)
	var nearest_after: = 99.0
	if plan.is_safety or plan.target < 1:
		for j in range(1, result.balls.size()):
			if result.balls[j].sunk: continue
			nearest_after = minf(nearest_after, landing.distance_to(result.balls[j].location))
	var safe_zone: = baulk > 0.35 or rail > 0.42
	# “贴住球堆”不能算作对手被做斯诺克：母球如果停在球堆旁没有回到库边/开球区，
	# 即使对手暂时没有直接进球机会，也按 hugging 扣分，避免 AI 把轻推贴堆当成好防守。
	var hugging: = nearest_after < 0.16 and baulk < 0.30 and rail < 0.32
	var trapped: = legal and not result.balls[0].sunk and not hugging and reply_rules._snookered(result)
	# 防守时统计被碰动的红球数量：职业安全球只轻蹭球堆边缘，不会把整堆球撞散送给对手。
	var disturbed: = 0
	var scattered: = 0
	if plan.is_safety or plan.target < 1:
		for bi in range(1, result.balls.size()):
			if table.balls[bi].sunk or result.balls[bi].sunk: continue
			var moved_sq: = result.balls[bi].location.distance_squared_to(table.balls[bi].location)
			if moved_sq > 0.02 * 0.02:
				disturbed += 1
			if moved_sq > 0.05 * 0.05:
				scattered += 1
	var confidence: = 0.0
	var ev: = - INF
	var counted_pot: = false
	var counted_safety: = false
	if not legal:
		ev = -70.0 - points * 2.0 - plan.bias
	elif points > 0 and intended:
		# 进攻期望值 = 进球把握 ×（本杆得分 + 下一杆走位机会） − 打丢概率 × 留给对手的机会。
		# 这会让 AI 学会：没有把握、或者打丢会把好局送给对手时，主动改打回球/防守。
		confidence = _pot_confidence(plan)
		var risk_weight: float = OPP_RISK_WEIGHT[level]
		var aggr_n: float = clampf((aggr - 0.85) / 0.35, 0.0, 1.0)
		# 塞尔比/希金斯这类控制型更看重打丢代价；赵心童/特鲁姆普更愿意承担进攻风险。
		risk_weight *= lerpf(1.14, 0.86, aggr_n)
		if score_gap < 0:
			risk_weight *= 1.0 + 0.28 * clampf(float(-score_gap) / 30.0, 0.0, 1.0)
		elif score_gap > 0:
			risk_weight *= 1.0 - 0.16 * clampf(float(score_gap) / 30.0, 0.0, 1.0)
		var miss_chance: float = clampf(maxf(table_opp_chance, opp_after * 0.85), 0.0, 1.25)
		var continuation: float = (position + 0.10) * CONT_WEIGHT[level] * pos_pref
		ev = confidence * (POT_BASE[level] + points * POINT_WEIGHT[level] * attack_value + continuation)
		ev -= (1.0 - confidence) * miss_chance * risk_weight
		ev += (aggr - 1.0) * 2.4
		ev -= maxf(0.0, plan.speed - 4.5) * 0.35
		ev -= maxf(0.0, plan.tip.length() - 0.22) * 1.1
		# 领先时宁可不冒进，落后时才提高进攻意愿；清彩阶段按台面价值自然更积极。
		if score_gap < 0:
			ev -= 0.018 * minf(28.0, float(-score_gap))
		elif score_gap > 0:
			ev += 0.012 * minf(36.0, float(score_gap))
		ev += plan.bias
		counted_pot = true
	elif points > 0:
		# 防守/过渡球意外碰进，按真实落点给分，但不把它当成主要战术。
		confidence = 0.55
		ev = 7.0 + points * 2.2 * attack_value + position * 3.5 + plan.bias * 0.4
		counted_safety = true
	elif plan.is_safety or plan.target < 1:
		# 防守/回球期望值：核心是压缩对手的可进球机会，同时把母球留到库边或开球区；
		# 对手完全没机会时，做斯诺克才值得额外奖励。
		if plan.target < 0: safety_trials += 1
		ev = SAFETY_BASE[level]
		ev += control * (1.15 * rail + 0.95 * baulk)
		ev -= opp_after * SAFETY_OPP_WEIGHT[level]
		if trapped:
			ev += (2.4 + 2.6 * control) if seek_trap else (1.1 + 1.8 * control)
		if baulk > 0.35 and rail > 0.35:
			ev += 0.55 * control
		# 职业安全球习惯：优先蹭球堆薄边让母球借力回安全区，而不是轻推贴住球堆。
		ev += (safe_pref - 1.0) * 1.5
		if plan.safety_kind == "thin":
			ev += 0.65 * thin_pref
			if plan.aim_ball > 0 and _cluster_count(table, plan.aim_ball) >= 1:
				# 蹭球堆薄边的奖励必须和“母球回到库边/开球区”绑定，不能只碰一下球堆停在台面中央也加分。
				ev += (1.15 if safe_zone else 0.20) * thin_pref
			if safe_zone:
				ev += 0.65 + 1.15 * control * thin_pref
		if hugging:
			ev -= (1.5 + 1.8 * control) * (0.85 + 0.25 * safe_pref)
		if plan.safety_kind == "soft" and not safe_zone:
			ev -= 0.90
		# 轻蹭球堆外沿只应带动 1~3 颗球；撞散一大片红球即使母球落点安全也要扣分，
		# 避免把“薄边回球”打成大力开球式的散球堆。
		if disturbed > 2:
			ev -= minf(3.6, float(disturbed - 2) * 0.30)
		if scattered > 0:
			ev -= minf(2.6, float(scattered) * 0.52)
		if safety_only:
			ev += 2.0
		ev += plan.bias * SAFETY_NOISE[level]
		counted_safety = true
	else:
		# 计划进攻但模拟结果显示打丢：这种选择远不如直接打一杆有控制的防守。
		confidence = _pot_confidence(plan)
		ev = -12.0 - opp_after * (4.0 + 0.35 * OPP_RISK_WEIGHT[level]) - maxf(0.0, plan.speed - 3.0) * 0.6 + plan.bias * 0.3
		counted_pot = true
	if not _fresh(plan.direction):
		ev -= 25.0
	if counted_pot: evaluated_pots += 1
	if counted_safety: evaluated_safeties += 1
	plan.result_ev = ev
	plan.result_opp = opp_after
	plan.result_conf = confidence
	plan.merit = ev
	if ev > best_result:
		selected = plan
		best_result = ev
		selected_scores = legal and points > 0


func _pot_confidence(c: Candidate) -> float:
	if c.target < 1: return 0.0
	var cut: float = clampf(1.0 - c.fullness, 0.0, 0.95)
	var cue_t: float = smoothstep(0.55, 2.35, c.cue_run)
	var obj_t: float = smoothstep(0.55, 2.10, c.object_run)
	var long_pot: float = _sp("long", 1.0)
	var ability: float = _sp("pot", 0.93)
	# 长台见长的球员（特鲁姆普/罗伯逊/赵心童）距离惩罚更小；塞尔比等更偏控制。
	var distance_scale: float = clampf(2.0 - long_pot, 0.78, 1.14)
	var p: float = 0.97 - 0.66 * cut - 0.13 * cue_t * distance_scale - 0.06 * obj_t
	p += (ability - 0.94) * 0.30
	if c.middle: p -= 0.03 + 0.05 * cut
	p -= maxf(0.0, c.tip.length() - 0.20) * 0.05
	p -= 0.02 * smoothstep(3.8, 6.2, c.speed)
	return clampf(p, 0.08, 0.975)

func _opponent_chance(state: Table, rules: Rules) -> float:
	if state.balls.is_empty() or state.balls[0].sunk:
		return 0.0
	match rules.phase:
		Rules.Phase.RED:
			return clampf(_next_chance(state, 1, false), 0.0, 1.25)
		Rules.Phase.COLOUR:
			return clampf(_next_chance(state, 0, true), 0.0, 1.25)
		Rules.Phase.CLEARANCE:
			return clampf(_next_chance(state, rules.clearance_value, false), 0.0, 1.25)
	return 0.0

func _make_direct_safeties(direct: Vector2, distance: float, ball_index: int, maximum_speed: float, decel: float) -> Array[Candidate]:
	var options: Array[Candidate] = []
	var reach: float = sqrt(maxf(0.045, 2.0 * decel * maxf(0.08, distance - 2.0 * Table.BALL_RADIUS)))
	# 轻推回球：力量刚好碰到目标球，把母球留在原地附近（只作对照方案）。
	var roll_shot: Candidate = Candidate.new(direct, clampf(reach * 1.30, 0.55, maximum_speed), - distance + 0.30)
	roll_shot.is_safety = true
	roll_shot.safety_kind = "soft"
	roll_shot.aim_ball = ball_index
	options.append(roll_shot)
	# 低杆回拉：把母球从目标球附近拉回开球区，是职业球员最常用的安全球杆法之一。
	var screw_shot: Candidate = Candidate.new(direct, clampf(reach * 1.60, 0.62, maximum_speed), - distance + 0.34)
	screw_shot.is_safety = true
	screw_shot.safety_kind = "screw"
	screw_shot.aim_ball = ball_index
	screw_shot.tip = Vector2(0.0, - 0.34)
	options.append(screw_shot)
	# 稍带力度的定杆，用于把母球送到库边。
	var firm_shot: Candidate = Candidate.new(direct, clampf(reach * 2.04, 0.70, maximum_speed), - distance + 0.26)
	firm_shot.is_safety = true
	firm_shot.safety_kind = "firm"
	firm_shot.aim_ball = ball_index
	options.append(firm_shot)
	return options

func _make_cut_safeties(table: Table, cue: Vector2, ball: Table.Ball, ball_index: int, direct: Vector2, distance: float, maximum_speed: float) -> Array[Candidate]:
	var options: Array[Candidate] = []
	var reach: float = sqrt(maxf(0.045, 2.0 * table.rolling_deceleration * maxf(0.08, distance - 2.0 * Table.BALL_RADIUS)))
	var perpendicular: = direct.orthogonal()
	var clustered: = _cluster_count(table, ball_index) >= 1
	# [横向偏移(球半径), 力量系数, 先验分, 左右塞, 高低杆, 类型]
	# 薄边方案偏移接近 2R（约65°~80°切角），并带一点回旋/侧旋，让母球借力弹库或回到开球区。
	var specs: = [
		[1.46, 1.50, 0.22, 0.0, 0.0, "cut"], [-1.46, 1.50, 0.22, 0.0, 0.0, "cut"],
		[0.88, 1.55, 0.16, 0.0, 0.0, "cut"], [-0.88, 1.55, 0.16, 0.0, 0.0, "cut"]
	]
	if clustered:
		# 球堆边缘：偏移接近 2R（约75°~85°切角）的超薄蹭边球，用中等力量让母球滑向库边安全区；
		# 球堆只被轻碰外沿（通常只移动边缘1~3颗），不会像大力薄球那样把整堆红球撞散或把母球堵在球堆旁。
		specs.append_array([
			[1.975, 2.48, 0.27, 0.12, -0.10, "thin"], [-1.975, 2.48, 0.27, -0.12, -0.10, "thin"],
			[1.945, 2.30, 0.26, 0.0, -0.06, "thin"], [-1.945, 2.30, 0.26, 0.0, -0.06, "thin"],
			[1.992, 2.15, 0.25, -0.10, 0.0, "thin"], [-1.992, 2.15, 0.25, 0.10, 0.0, "thin"],
			[1.74, 1.62, 0.24, 0.10, -0.18, "thin"], [-1.74, 1.62, 0.24, -0.10, -0.18, "thin"]
		])
	else:
		specs.append_array([
			[1.74, 1.62, 0.24, 0.10, -0.18, "thin"], [-1.74, 1.62, 0.24, -0.10, -0.18, "thin"],
			[1.91, 1.84, 0.23, 0.10, -0.24, "thin"], [-1.91, 1.84, 0.23, -0.10, -0.24, "thin"]
		])
	for spec in specs:
		var aim_point: = ball.location + perpendicular * float(spec[0]) * Table.BALL_RADIUS
		var line: = cue.direction_to(aim_point)
		if line.length_squared() < 0.5:
			continue
		# 母球实际在“幽灵球”位置碰到目标球；路径检测必须只查到幽灵球位置，
		# 不能把瞄准点算进净空，否则贴着球堆的薄边球会被相邻红球误判为阻挡。
		var rel: = cue - ball.location
		var bq: = 2.0 * rel.dot(line)
		var cq: = rel.length_squared() - 4.0 * Table.BALL_RADIUS * Table.BALL_RADIUS
		var disc: = bq * bq - 4.0 * cq
		if disc < 0.0:
			continue
		var hit_t: = ( - bq - sqrt(disc)) * 0.5
		if hit_t <= 0.0:
			continue
		var ghost: = cue + line * hit_t
		if not _open_path(table, cue, ghost, ball_index):
			continue
		var shot: Candidate = Candidate.new(line, clampf(reach * float(spec[1]), 0.55, maximum_speed), - distance + float(spec[2]))
		shot.is_safety = true
		shot.safety_kind = str(spec[5])
		shot.aim_ball = ball_index
		shot.tip = Vector2(float(spec[3]), float(spec[4]))
		options.append(shot)
	return options

func _cluster_count(table: Table, ball_index: int) -> int:
	if ball_index < 1 or ball_index >= table.balls.size():
		return 0
	var p: Vector2 = table.balls[ball_index].location
	var count: = 0
	for j in range(1, table.balls.size()):
		if j == ball_index or table.balls[j].sunk:
			continue
		if table.balls[j].location.distance_squared_to(p) < 0.135 * 0.135:
			count += 1
	return count

func _push_unique(pool: Array[Candidate], item: Candidate) -> void:
	if not pool.has(item):
		pool.append(item)

func _prefer_thin(opts: Array) -> Candidate:
	for c in opts:
		if c.safety_kind == "thin":
			return c
	return opts[0]

func _next_chance(table: Table, value: int, any_colour: bool) -> float:
	var white: = table.balls[0].location
	var chance: = 0.0
	for i in range(1, table.balls.size()):
		var ball: = table.balls[i]
		if ball.sunk or (ball.value < 2 if any_colour else ball.value != value):
			continue
		if not _open_path(table, white, ball.location, i):
			continue
		chance = maxf(chance, 0.05)
		for pocket in range(Table.POCKETS.size()):
			var mouth: Vector2 = Table.pocket_center(pocket)
			var normal: = ball.location.direction_to(mouth)
			var ghost: = ball.location - normal * (2.0 * Table.BALL_RADIUS)
			var full: = white.direction_to(ghost).dot(normal)
			if full < 0.38 or not _open_path(table, white, ghost, i) or not _open_path(table, ball.location, mouth, i):
				continue
			if absf(ghost.x) > Table.HALF_LENGTH - Table.BALL_RADIUS or absf(ghost.y) > Table.HALF_WIDTH - Table.BALL_RADIUS: continue
			var distance: = white.distance_to(ghost) + ball.location.distance_to(mouth)
			var quality: = full * full / (1.0 + distance * 0.34)
			quality *= 1.0 - 0.65 * smoothstep(1.0, 2.2, white.distance_to(ghost))
			if any_colour:
				quality *= [0.0, 0.0, 0.48, 0.51, 0.54, 0.88, 1.1, 1.25][ball.value]

				var incoming: = white.direction_to(ghost)
				var tangent: = incoming - normal * full
				var recovery: = 0.0
				for red in range(1, mini(Rules.FIRST_COLOUR, table.balls.size())):
					if table.balls[red].sunk: continue
					var lane: = table.balls[red].location - ghost
					var alignment: = tangent.normalized().dot(lane.normalized())
					recovery = maxf(recovery, (0.65 + 0.35 * alignment) / (1.0 + lane.length() * 0.7))
				if recovery > 0.0: quality *= 0.77 + 0.52 * recovery
			if any_colour or value == 1:
				quality *= 1.0 + 0.14 * smoothstep(0.003, 0.04, 1.0 - full) - 0.08 * smoothstep(0.12, 0.28, 1.0 - full)
			chance = maxf(chance, quality)
	return chance

func nominate_free(table: Table, rules: Rules) -> void :
	var white: = table.balls[0].location
	var best: = - INF
	var chosen: = -1
	for i in rules.free_candidates(table):
		var ball: = table.balls[i]
		if not _open_path(table, white, ball.location, i):
			continue
		var rating: = 0.5 - white.distance_to(ball.location) * 0.17
		for p in range(Table.POCKETS.size()):
			var mouth: Vector2 = Table.pocket_center(p)
			var fullness: = white.direction_to(ball.location).dot(ball.location.direction_to(mouth))
			if fullness > 0.37 and _open_path(table, ball.location, mouth, i):
				rating = maxf(rating, fullness * 2.3 - ball.location.distance_to(mouth) * 0.54)
		if rating > best:
			best = rating
			chosen = i
	if chosen >= 0:
		rules.nominate(table, chosen)

func execution_direction() -> Vector2:
	if not selected_scores or selected.target < 1:
		# 防守和普通击球也带一点自然的出杆误差，避免 AI 每一杆都像机器一样精确。
		var s_sigma: float = EXEC_SAFETY_SIGMA[clampi(level, 0, 2)] * (1.85 - _sp("safety", 0.9))
		s_sigma *= lerpf(1.05, 0.94, _tempo_norm())
		var safety_error: float = clampf(rng.randfn(0.0, s_sigma), -2.5 * s_sigma, 2.5 * s_sigma)
		var safety_pace: float = EXEC_PACE[clampi(level, 0, 2)] * 0.65 * lerpf(1.05, 0.92, _tempo_norm())
		var pace_scale: float = clampf(rng.randfn(1.0, safety_pace), 0.9, 1.1)
		selected.speed = minf(escape_limit, selected.speed * pace_scale)
		return selected.direction.rotated(safety_error)
	var c: = selected
	var cut: = 1.0 - c.fullness
	var longness: = smoothstep(1.1, 2.45, c.cue_run)
	var ability: float = _sp("pot", 0.93)
	var sigma: float = EXEC_SIGMA[clampi(level, 0, 2)]
	sigma *= (0.55 + 0.64 * longness + 0.33 * c.object_run + 0.65 * cut) * (1.9 - ability)
	sigma *= lerpf(1.05, 0.93, clampf((_sp("long", 1.0) - 0.94) / 0.24, 0.0, 1.0))
	sigma *= 1.0 + 0.18 * c.tip.length() + (0.13 if c.middle else 0.0)
	var error: = clampf(rng.randfn(0.0, sigma), -2.45 * sigma, 2.45 * sigma)
	var pace: float = EXEC_PACE[clampi(level, 0, 2)] * lerpf(1.06, 0.92, _tempo_norm())
	selected.speed = minf(escape_limit, selected.speed * clampf(rng.randfn(1.0, pace), 0.9, 1.1))
	return c.direction.rotated(error)

static func _open_path(table: Table, start: Vector2, finish: Vector2, exclude: int) -> bool:
	for i in range(1, table.balls.size()):
		if i == exclude or table.balls[i].sunk:
			continue
		var point: = table.balls[i].location
		var nearest: = Geometry2D.get_closest_point_to_segment(point, start, finish)
		if point.distance_squared_to(nearest) < (2.0 * Table.BALL_RADIUS + 0.0007) ** 2:
			return false
	return true

var search_escape: = false
var escape_limit: = 4.8
var failed_lines: Array[Vector2] = []

func choose_in_hand(table: Table, rules: Rules) -> void :
	var best: = - INF
	var chosen: = Vector2.ZERO
	var diameter: = 2.0 * Table.BALL_RADIUS
	var targets: Array[int] = []
	for i in range(1, table.balls.size()):
		if not table.balls[i].sunk and rules.can_hit_index(table, i): targets.append(i)
	for row in range(12):
		for col in range(-12, 13):
			var pt: = Vector2(Table.BAULK_X - 0.004 - row * 0.024, col * 0.024)
			if not table.valid_cue_position(pt): continue
			var space: = 0.17
			for b in table.balls:
				if b != table.balls[0] and not b.sunk: space = minf(space, pt.distance_to(b.location))
			var score: = space * 4.0 + rng.randf_range(0.0, 0.24)
			var best_lane: = 0.0
			var count: = 0
			for i in targets:
				var obj: = table.balls[i].location
				var d: = pt.distance_to(obj)
				if not _open_path(table, pt, obj.move_toward(pt, diameter), i): continue
				count += 1
				var lane: = 10.0 - d
				for p in range(Table.POCKETS.size()):
					var pocket: Vector2 = Table.pocket_center(p)
					var n: = obj.direction_to(pocket)
					var g: = obj - n * diameter
					var full: = pt.direction_to(g).dot(n)
					if full < 0.52 or not _open_path(table, pt, g, i) or not _open_path(table, obj, pocket, i): continue
					lane = maxf(lane, 11.0 + full * 4.0 - d - obj.distance_to(pocket) * 0.75)
				best_lane = maxf(best_lane, lane)
			if count == 0 and best < 6.0 and row % 2 == 0 and col % 2 == 0:
				var sides: = _edges(table, rules, pt)
				if not sides.is_empty(): best_lane = 3.0 + minf(1.0, sides.size() * 0.2)
			score += best_lane + 0.25 * mini(count, 4)
			if score > best:
				best = score
				chosen = pt
	if best > - INF: table.place_ball(0, chosen)
	else: table.spot_cue()

func _fresh(line: Vector2) -> bool:
	for old in failed_lines:
		if old.dot(line) > 0.999997: return false
	return true


func _escape(table: Table, rules: Rules, limit: float) -> void :
	var probe: = Table.new()
	probe.rolling_deceleration = table.rolling_deceleration
	probe.cushion_restitution = table.cushion_restitution
	probe.ball_restitution = table.ball_restitution
	probe.balls.append(Table.Ball.new(table.balls[0].location, 0))
	var attempts: = 0
	var deadline: = Time.get_ticks_usec() + 175000
	var offset: = rng.randf()
	for k in 360:
		if Time.get_ticks_usec() > deadline: break
		var line: = Vector2.from_angle(TAU * fmod(offset + k * 0.618033989, 1.0))
		if not _fresh(line): continue
		var speed: = minf(limit, 2.45 + float(k % 4) * 0.44)
		probe.place_ball(0, table.balls[0].location)
		var spin: = Vector2.ZERO
		probe.elevation = 0.0
		if k % 3 == 1:
			probe.elevation = 30.0 if level < 2 else 40.0
			spin.x = 0.68 if k % 2 == 0 else - 0.68
		probe.strike(line, speed, spin)
		var ball: = probe.balls[0]
		for frame in 145:
			var start: = ball.location
			probe.step(1.0 / 60.0)
			var nearest: = INF
			var first: = -1
			for j in range(1, table.balls.size()):
				var b: = table.balls[j]
				if b.sunk: continue
				var pos: = Geometry2D.get_closest_point_to_segment(b.location, start, ball.location)
				if b.location.distance_squared_to(pos) < 0.0525 * 0.0525 and start.distance_squared_to(pos) < nearest:
					first = j
					nearest = start.distance_squared_to(pos)
			if first > 0:
				probe.first_contact = first
				break
			if ball.falling >= 0.0 or not probe.moving(): break
		if probe.first_contact > 0 and rules.can_hit_index(table, probe.first_contact):
			var shot: = Candidate.new(line, speed, -1.0)
			shot.elevation = probe.elevation
			shot.tip = spin
			candidates.insert(attempts, shot)
			attempts += 1
			if attempts >= ESCAPE_TRIES[level]: break


func _edges(table: Table, rules: Rules, pt: Vector2) -> Array[Vector2]:
	var lines: Array[Vector2] = []
	for i in range(1, table.balls.size()):
		var obj: = table.balls[i]
		if obj.sunk or not rules.can_hit_index(table, i): continue
		var dist: = pt.distance_to(obj.location)
		var dir: = pt.direction_to(obj.location)
		for side: float in [ - 0.62, 0.62, - 0.88, 0.88, - 0.96, 0.96]:
			var off: = Table.BALL_RADIUS * 2.0 * side
			var line: = dir.rotated(asin(clampf(off / dist, -1.0, 1.0)))
			var at: = pt + line * maxf(0.0, sqrt(maxf(0.0, dist * dist - off * off)) - Table.BALL_RADIUS * 2.0 * sqrt(1.0 - side * side))
			if _open_path(table, pt, at, i):
				lines.append(line)
				break
	return lines


func certify(table: Table, rules: Rules, cancel: Callable) -> bool:
	var probe: = Table.new()
	probe.rolling_deceleration = table.rolling_deceleration
	probe.cushion_restitution = table.cushion_restitution
	probe.ball_restitution = table.ball_restitution
	var origin: = table.balls[0].location
	probe.balls.append(Table.Ball.new(origin, 0))
	var dirs: Array[Vector2] = []
	var dx: = Table.HALF_LENGTH - Table.BALL_RADIUS
	var dy: = Table.HALF_WIDTH - Table.BALL_RADIUS
	for i in range(1, table.balls.size()):
		if table.balls[i].sunk or not rules.can_hit_index(table, i): continue
		var p: = table.balls[i].location
		for dst in [p, Vector2(2 * dx - p.x, p.y), Vector2(-2 * dx - p.x, p.y), Vector2(p.x, 2 * dy - p.y), Vector2(p.x, -2 * dy - p.y)]:
			dirs.append(origin.direction_to(dst))
	var seed: = rng.randf()
	var deadline: = Time.get_ticks_msec() + 3200
	for k in 4096:
		if cancel.call() or Time.get_ticks_msec() > deadline: return false
		var line: = Vector2.from_angle(TAU * fmod(seed + k * 0.618033989, 1.0))
		if k < dirs.size() * 5:
			line = dirs[k % dirs.size()].rotated([0.0, - 0.023, 0.023, - 0.052, 0.052][k / dirs.size()])
		var spin: = Vector2.ZERO
		probe.elevation = 0.0
		if not dirs.is_empty() and k % 3 == 2:
			probe.elevation = 30.0 if k % 4 < 2 else 40.0
			spin.x = 0.76 if k % 2 == 0 else - 0.76
			var bend: = deg_to_rad(15.0) * sin(deg_to_rad(probe.elevation)) * spin.x / Table.SPIN_LIMIT
			line = dirs[(k / 3) % dirs.size()].rotated( - bend * (0.25 + 0.74 * fmod(k * 0.38196600000000003, 1.0)))
		if not _fresh(line) and k < 120: continue
		var speed: = minf(escape_limit, 2.6 + 0.41 * (k % 5))
		probe.place_ball(0, origin)
		probe.strike(line, speed, spin)
		var cue: = probe.balls[0]
		var plausible: = false
		for frame in 155:
			var a: = cue.location
			probe.step(1.0 / 60.0)
			var delta: = cue.location - a
			if cue.sunk or cue.falling >= 0 or delta.length_squared() < 1e-12: break
			var first: = -1
			var best: = INF
			for j in range(1, table.balls.size()):
				var b: = table.balls[j]
				if b.sunk: continue
				var off: = b.location - a
				if off.length_squared() > 0.0225: continue
				var t: = clampf(off.dot(delta) / delta.length_squared(), 0.0, 1.0)
				if t < best and (off - t * delta).length_squared() < 0.0525 * 0.0525:
					first = j
					best = t
			if first >= 0:
				plausible = rules.can_hit_index(table, first)
				break
		if not plausible: continue
		var sim: = Table.new()
		sim.rolling_deceleration = table.rolling_deceleration
		sim.ball_restitution = table.ball_restitution
		sim.cushion_restitution = table.cushion_restitution
		for b in table.balls:
			var copy: = Table.Ball.new(b.location, b.value)
			copy.sunk = b.sunk
			sim.balls.append(copy)
		sim.elevation = probe.elevation
		sim.strike(line, speed, spin)
		for frame in 165:
			sim.step(1.0 / 60.0)
			if sim.first_contact >= 1 or sim.balls[0].sunk: break
		if sim.first_contact >= 1 and rules.can_hit_index(table, sim.first_contact):
			selected = Candidate.new(line, speed, 0.0)
			selected.tip = spin
			selected.elevation = sim.elevation
			selected_scores = false
			ready = true
			return true
	return false
