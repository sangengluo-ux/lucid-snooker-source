extends SceneTree

# 云端 AI 试玩员：不渲染画面，直接驱动游戏真实的规则、物理与 AI 决策模块，
# 由两名 AI 选手完整对打若干局，并把异常与体验观察写入反馈报告。
# 运行方式：
#   godot --headless --path <repo> --script .github/playtest/ai_playtest.gd

const Table = preload("res://table_physics.gd")
const Rules = preload("res://snooker_rules.gd")
const Computer = preload("res://computer_player.gd")

const FPS: = 60.0
const DT: = 1.0 / 60.0
const MAX_SPEED: = 4.8
const MAX_SHOT_SECONDS: = 25.0
const EXTRA_THINK_MS: = 900
const DEFAULT_PAIRS: = [[2, 2], [2, 1], [1, 0]]
const LEVEL_LABELS: = ["入门", "职业", "大师"]
const MAX_BUG_EXAMPLES: = 4
const REPORT_BASENAME: = "ai-playtest-report"

var frames: = 3
var max_shots: = 240
var think_budget_ms: = 1800
var seed_base: = 20261225
var output_dir: = ""
var pairs: Array = []
var frame_reports: Array = []
var bug_registry: Dictionary = {}
var suggestions: Array = []
var coverage: Dictionary = {
	"frames_total": 0,
	"frames_completed": 0,
	"shots": 0,
	"fouls": 0,
	"misses": 0,
	"free_balls": 0,
	"free_nominations": 0,
	"respotted_black": 0,
	"three_miss_forfeits": 0,
	"foul_accept": 0,
	"foul_replay": 0,
	"foul_restore": 0,
	"planner_early_stops": 0,
}
var started_ms: = 0
var started_at: = ""
var version_text: = ""
var config_note: = ""


func _initialize() -> void :
	_load_config()
	started_ms = Time.get_ticks_msec()
	started_at = Time.get_datetime_string_from_system()
	version_text = str(ProjectSettings.get_setting("application/config/version", "unknown"))
	seed(seed_base)
	print("AI_PLAYTEST_START version=%s frames=%d max_shots=%d think_ms=%d seed=%d" % [version_text, frames, max_shots, think_budget_ms, seed_base])

	for i in range(frames):
		var pair: Array = pairs[i % pairs.size()]
		var diff0: int = clampi(int(pair[0]), 0, 2)
		var diff1: int = clampi(int(pair[1]), 0, 2)
		var frame_seed: int = seed_base + i * 7919
		print("AI_PLAYTEST_FRAME_BEGIN frame=%d pair=%d:%d seed=%d" % [i + 1, diff0, diff1, frame_seed])
		var report: Dictionary = _run_frame(i, frame_seed, diff0, diff1)
		frame_reports.append(report)
		coverage.frames_total += 1
		if bool(report.completed):
			coverage.frames_completed += 1
		coverage.shots += int(report.shots)
		coverage.fouls += int(report.fouls)
		coverage.misses += int(report.misses)
		coverage.free_balls += int(report.free_turns)
		coverage.free_nominations += int(report.free_nominations)
		coverage.respotted_black += int(bool(report.respotted_black))
		coverage.three_miss_forfeits += int(report.three_miss_forfeits)
		coverage.foul_accept += int(report.decisions.accept)
		coverage.foul_replay += int(report.decisions.replay)
		coverage.foul_restore += int(report.decisions.restore)
		coverage.planner_early_stops += int(report.planner_early_stops)
		print("AI_PLAYTEST_FRAME_END frame=%d completed=%s score=%d:%d shots=%d fouls=%d elapsed_ms=%d" % [
			i + 1, str(report.completed), int(report.scores[0]), int(report.scores[1]),
			int(report.shots), int(report.fouls), int(report.elapsed_ms)
		])

	_build_suggestions()
	var summary: Dictionary = _build_summary()
	var paths: Dictionary = _write_reports(summary)
	print("AI_PLAYTEST_REPORT_JSON %s" % paths.json)
	print("AI_PLAYTEST_REPORT_MD %s" % paths.md)
	print("AI_PLAYTEST_DONE bugs=%d suggestions=%d shots=%d elapsed_ms=%d" % [
		int(summary.bug_total), suggestions.size(), int(coverage.shots), int(summary.elapsed_ms)
	])
	quit(0)


func _load_config() -> void :
	frames = maxi(1, _env_int("LUCID_PLAYTEST_FRAMES", 3))
	max_shots = maxi(20, _env_int("LUCID_PLAYTEST_MAX_SHOTS", 240))
	think_budget_ms = clampi(_env_int("LUCID_PLAYTEST_THINK_MS", 1800), 150, 2200)
	seed_base = _env_int("LUCID_PLAYTEST_SEED", 20261225)
	output_dir = OS.get_environment("LUCID_PLAYTEST_OUT")
	if output_dir.is_empty():
		output_dir = ProjectSettings.globalize_path("res://build/playtest")
	pairs = DEFAULT_PAIRS.duplicate(true)
	var raw: String = OS.get_environment("LUCID_PLAYTEST_PAIRS").strip_edges()
	if not raw.is_empty():
		var parsed: Array = []
		for item in raw.split(",", false):
			var parts: PackedStringArray = item.strip_edges().split(":", false)
			if parts.size() != 2 or not parts[0].strip_edges().is_valid_int() or not parts[1].strip_edges().is_valid_int():
				continue
			parsed.append([clampi(int(parts[0]), 0, 2), clampi(int(parts[1]), 0, 2)])
		if not parsed.is_empty():
			pairs = parsed
	config_note = "最大杆数=%d，思考预算=%dms/杆，随机种子=%d" % [max_shots, think_budget_ms, seed_base]


func _env_int(name: String, fallback: int) -> int:
	var text: String = OS.get_environment(name).strip_edges()
	if text.is_valid_int():
		return int(text)
	return fallback


func _run_frame(frame_index: int, frame_seed: int, diff0: int, diff1: int) -> Dictionary:
	seed(frame_seed)
	var table = Table.new()
	var rules = Rules.new()
	rules.rack(table)
	rules.player = frame_index % 2
	table.balls[0].sunk = true

	var diffs: = [diff0, diff1]
	var planners: = [Computer.new(), Computer.new()]
	for p in range(2):
		planners[p].rng.seed = frame_seed + 101 * (p + 1)
		planners[p].profile = (frame_index + p * 2 + (frame_seed % 5)) % Computer.NAMES.size()
		planners[p].level = diffs[p]

	var in_hand: = true
	var shot_no: = 0
	var fouls: = 0
	var misses: = 0
	var scoring_shots: = 0
	var free_turns: = 0
	var free_nominations: = 0
	var free_ball_scores: = 0
	var decisions: = {"accept": 0, "replay": 0, "restore": 0}
	var max_break: = 0
	var three_miss_forfeits: = 0
	var respotted_black: = false
	var total_think_ms: = 0.0
	var max_think_ms: = 0.0
	var total_sim_seconds: = 0.0
	var max_sim_seconds: = 0.0
	var planner_early_stops: = 0
	var aborted_reason: = ""
	var last_result_text: = ""
	var last_direction: = [Vector2.RIGHT, Vector2.RIGHT]
	var frame_started_ms: = Time.get_ticks_msec()
	var max_sim_steps: = int(MAX_SHOT_SECONDS * FPS)

	while rules.phase != Rules.Phase.COMPLETE and shot_no < max_shots:
		var p: int = rules.player
		if p < 0 or p > 1:
			_report_bug("INVALID_PLAYER", "high", "规则引擎返回了无效的击球方编号",
				frame_index, shot_no, "rules.player=%d" % p)
			aborted_reason = "invalid_player"
			break
		if table.balls[0].sunk:
			in_hand = true
		var planner = planners[p]
		var shot_phase_before: int = rules.phase
		var reds_before: int = rules.reds_left
		var score_before: = [rules.score, rules.computer_score]

		if in_hand:
			if shot_no == 0:
				planner.choose_opening_position(table, diffs[p])
			else:
				planner.choose_in_hand(table, rules)
			in_hand = false
			if table.balls[0].sunk:
				_report_bug("CUE_PLACEMENT_FAILED", "high", "白球在手时 AI 未能把白球摆回台面",
					frame_index, shot_no, "上一杆后白球仍处于落袋状态")
				table.spot_cue()
			if not table.valid_cue_position(table.balls[0].location):
				_report_bug("CUE_INVALID_POSITION", "medium", "AI 摆出的白球位置不合法或与其他球重叠",
					frame_index, shot_no, "位置=%s" % str(table.balls[0].location))

		var free_this_turn: bool = bool(rules.free_available) and not bool(rules.foul_choice)
		if free_this_turn:
			free_turns += 1
			planner.nominate_free(table, rules)
			if rules.nominated >= 0:
				free_nominations += 1

		var planning: Dictionary = _plan_shot(planner, table, rules, diffs[p], shot_no == 0)
		total_think_ms += float(planning.ms)
		max_think_ms = maxf(max_think_ms, float(planning.ms))
		if bool(planning.early):
			planner_early_stops += 1
		if not bool(planning.ready) or planner.selected == null:
			_report_bug("PLANNER_NO_SHOT", "high", "AI 在规定时间内没有选出可用球路",
				frame_index, shot_no, "难度=%s，思考 %.0fms，扫描 %.0fms" % [
					LEVEL_LABELS[diffs[p]], float(planning.ms), float(planning.calls) * 5.5
				])
			aborted_reason = "planner_no_shot"
			break

		var direction: Vector2 = planner.execution_direction()
		last_direction[p] = direction
		var speed: float = planner.selected.speed
		var tip: Vector2 = planner.selected.tip
		var elevation: float = planner.selected.elevation
		if is_nan(direction.x) or is_nan(direction.y) or is_nan(speed) or speed <= 0.0:
			_report_bug("INVALID_SHOT_PARAMETERS", "high", "AI 给出了无效的出杆方向或力度",
				frame_index, shot_no, "方向=%s 力度=%s 加塞=%s 仰角=%s" % [str(direction), str(speed), str(tip), str(elevation)])
			aborted_reason = "invalid_shot_parameters"
			break

		rules.begin_shot(table)
		table.elevation = elevation
		table.strike(direction, speed, tip)
		var sim_steps: = 0
		while table.moving() and sim_steps < max_sim_steps:
			table.step(DT)
			sim_steps += 1
		table.elevation = 0.0
		var sim_seconds: = float(sim_steps) / FPS
		total_sim_seconds += sim_seconds
		max_sim_seconds = maxf(max_sim_seconds, sim_seconds)
		if table.moving():
			_report_bug("SHOT_NEVER_SETTLES", "high", "击球后超过 %.0f 秒所有球仍未停稳" % MAX_SHOT_SECONDS,
				frame_index, shot_no, "难度=%s，力度=%.2f，已模拟 %.1fs" % [LEVEL_LABELS[diffs[p]], speed, sim_seconds])
			aborted_reason = "simulation_timeout"
			break

		var p0_before: int = rules.score
		var p1_before: int = rules.computer_score
		last_result_text = rules.finish_shot(table, true, true)
		shot_no += 1
		var d0: int = rules.score - p0_before
		var d1: int = rules.computer_score - p1_before
		var scored_points: int = d0 + d1
		if scored_points > 0 and not rules.last_foul:
			scoring_shots += 1
			if free_this_turn and rules.last_points > 0:
				free_ball_scores += 1
		if rules.last_foul:
			fouls += 1
		if rules.last_miss:
			misses += 1
		max_break = maxi(max_break, rules.current_break)
		if rules.respotted_black:
			respotted_black = true
		if rules.phase == Rules.Phase.COMPLETE and rules.last_miss and last_result_text.find("第三次") >= 0:
			three_miss_forfeits += 1
		if p == 0 or not rules.last_foul:
			planners[1].failed_lines.clear()

		if rules.phase != Rules.Phase.COMPLETE and rules.foul_choice:
			var chooser: int = rules.player
			var decision: Dictionary = _choose_foul_decision(table, rules, shot_no)
			var accepted: bool = rules.choose_after_foul(table, bool(decision.replay), bool(decision.restore))
			if not accepted:
				_report_bug("FOUL_CHOICE_REJECTED", "high", "规则引擎拒绝了合法的犯规后选择",
					frame_index, shot_no, "选择=%s，miss_available=%s，miss_streak=%d" % [
						str(decision.kind), str(rules.miss_available), rules.miss_streak
					])
				if rules.foul_choice:
					rules.choose_after_foul(table, false, false)
			else:
				decisions[decision.kind] += 1
				if bool(decision.replay) and (chooser == 0 or bool(decision.restore)):
					var offender: int = 1 - chooser
					planners[offender].failed_lines.append(last_direction[offender])
					if planners[offender].failed_lines.size() > 12:
						planners[offender].failed_lines.pop_front()

		if rules.phase != Rules.Phase.COMPLETE and rules.foul_choice:
			_report_bug("FOUL_CHOICE_STUCK", "high", "处理犯规选择后仍在等待犯规方或被犯规方做决定",
				frame_index, shot_no, "result=%s" % last_result_text)

		_check_invariants(table, rules, frame_index, shot_no, shot_phase_before, reds_before, score_before)

	if rules.phase != Rules.Phase.COMPLETE:
		if shot_no >= max_shots and aborted_reason.is_empty():
			_report_bug("FRAME_SHOT_LIMIT", "medium", "单局超过 %d 杆仍未分出胜负" % max_shots,
				frame_index, shot_no, "当前比分 %d:%d，阶段=%s" % [rules.score, rules.computer_score, _phase_label(rules.phase)])
			aborted_reason = "shot_limit"
		elif aborted_reason.is_empty():
			aborted_reason = "unknown"

	var elapsed_ms: int = Time.get_ticks_msec() - frame_started_ms
	return {
		"frame": frame_index + 1,
		"seed": frame_seed,
		"difficulties": [diff0, diff1],
		"first_breaker": frame_index % 2,
		"completed": rules.phase == Rules.Phase.COMPLETE,
		"aborted_reason": aborted_reason,
		"winner": rules.winner,
		"scores": [rules.score, rules.computer_score],
		"shots": shot_no,
		"fouls": fouls,
		"misses": misses,
		"scoring_shots": scoring_shots,
		"free_turns": free_turns,
		"free_nominations": free_nominations,
		"free_ball_scores": free_ball_scores,
		"decisions": decisions,
		"max_break": max_break,
		"three_miss_forfeits": three_miss_forfeits,
		"respotted_black": respotted_black,
		"think_avg_ms": snappedf(total_think_ms / maxf(1.0, float(shot_no)), 0.1),
		"think_max_ms": snappedf(max_think_ms, 0.1),
		"sim_avg_seconds": snappedf(total_sim_seconds / maxf(1.0, float(shot_no)), 0.01),
		"sim_max_seconds": snappedf(max_sim_seconds, 0.01),
		"planner_early_stops": planner_early_stops,
		"elapsed_ms": elapsed_ms,
		"last_result": last_result_text,
	}


func _plan_shot(planner, table, rules, difficulty: int, break_off: bool) -> Dictionary:
	var started: int = Time.get_ticks_usec()
	planner.begin(table, rules, MAX_SPEED, false, difficulty, break_off)
	var calls: int = 0
	var early: = false
	if not planner.ready:
		var budget_us: int = think_budget_ms * 1000
		var early_us: int = int(minf(620.0, float(think_budget_ms) * 0.4)) * 1000
		var hard_deadline: int = started + budget_us
		var extra_deadline: int = hard_deadline + EXTRA_THINK_MS * 1000
		var absolute_deadline: int = extra_deadline + 3000000
		while not planner.ready:
			var now: int = Time.get_ticks_usec()
			if now - started >= early_us and planner.evaluated_pots >= 2 and planner.evaluated_safeties >= 2 and planner.best_result >= 13.5:
				planner.ready = true
				early = true
				break
			if now >= hard_deadline and planner.best_result > -1.0:
				planner.ready = true
				early = true
				break
			if now >= extra_deadline and planner.index >= 3:
				planner.ready = true
				early = true
				break
			if now >= absolute_deadline or calls >= 5000:
				break
			planner.advance(table, rules)
			calls += 1
	var elapsed_ms: float = float(Time.get_ticks_usec() - started) / 1000.0
	return {
		"ready": planner.ready and planner.selected != null,
		"ms": elapsed_ms,
		"calls": calls,
		"early": early,
	}


func _choose_foul_decision(table, rules, shot_no: int) -> Dictionary:
	var snookered: bool = rules._snookered(table)
	var no_free: bool = rules.free_candidates(table).is_empty()
	var wants_restore: bool = rules.miss_available and rules.miss_streak >= 2 and rules.miss_original_full
	var wants_miss: bool = rules.miss_available and snookered and no_free
	if wants_restore or wants_miss:
		# 每隔几杆故意选择“从当前球位重打”，让自动试玩也能覆盖到不同判罚分支。
		if shot_no % 5 == 0:
			return {"kind": "replay", "replay": true, "restore": false}
		return {"kind": "restore", "replay": true, "restore": true}
	if snookered and no_free:
		return {"kind": "replay", "replay": true, "restore": false}
	return {"kind": "accept", "replay": false, "restore": false}


func _check_invariants(table, rules, frame_index: int, shot_no: int, phase_before: int, reds_before: int, score_before: Array) -> void :
	var unsunk_reds: = 0
	var active_positions: Array = []
	for i in range(table.balls.size()):
		var ball = table.balls[i]
		if is_nan(ball.location.x) or is_nan(ball.location.y):
			_report_bug("BALL_NAN_POSITION", "high", "球的位置出现非法数值（NaN）",
				frame_index, shot_no, "球号=%d，位置=%s" % [i, str(ball.location)])
			continue
		if ball.sunk:
			continue
		if ball.value == 1:
			unsunk_reds += 1
		if absf(ball.location.x) > Table.HALF_LENGTH + 0.22 or absf(ball.location.y) > Table.HALF_WIDTH + 0.22:
			_report_bug("BALL_OUT_OF_BOUNDS", "high", "台面球飞出球台边界",
				frame_index, shot_no, "球号=%d，分值=%d，位置=(%.3f, %.3f)" % [i, ball.value, ball.location.x, ball.location.y])
		active_positions.append([i, ball.location])

	if rules.reds_left != unsunk_reds:
		_report_bug("RED_COUNT_MISMATCH", "high", "红球剩余计数与台面实际红球数量不一致",
			frame_index, shot_no, "规则红球数=%d，台面红球数=%d，处理前阶段=%s" % [
				rules.reds_left, unsunk_reds, _phase_label(phase_before)
			])
	if rules.score < 0 or rules.computer_score < 0:
		_report_bug("NEGATIVE_SCORE", "high", "比分出现负数",
			frame_index, shot_no, "比分=%d:%d，击球前=%s" % [rules.score, rules.computer_score, str(score_before)])
	if rules.remaining() < 0:
		_report_bug("NEGATIVE_REMAINING", "high", "剩余分值计算为负数",
			frame_index, shot_no, "remaining=%d，阶段=%s，红球=%d" % [
				rules.remaining(), _phase_label(rules.phase), rules.reds_left
			])
	if rules.phase == Rules.Phase.RED and unsunk_reds <= 0:
		_report_bug("RED_PHASE_NO_REDS", "high", "规则仍处于红球阶段，但台面已没有红球",
			frame_index, shot_no, "红球计数=%d" % rules.reds_left)
	if rules.phase == Rules.Phase.CLEARANCE:
		if rules.clearance_value < 2 or rules.clearance_value > 7:
			_report_bug("BAD_CLEARANCE_VALUE", "high", "清彩阶段的目标球分值越界",
				frame_index, shot_no, "clearance_value=%d" % rules.clearance_value)
		else:
			var target_on_table: = false
			for i in range(1, table.balls.size()):
				if not table.balls[i].sunk and table.balls[i].value == rules.clearance_value:
					target_on_table = true
					break
			if not target_on_table:
				_report_bug("CLEARANCE_TARGET_MISSING", "high", "清彩阶段的目标彩球不在台面上",
					frame_index, shot_no, "目标分值=%d，红球=%d" % [rules.clearance_value, rules.reds_left])
	if rules.free_available and rules.foul_choice:
		_report_bug("FREE_BALL_DURING_FOUL_CHOICE", "medium", "等待犯规方选择时同时标记了自由球",
			frame_index, shot_no, "阶段=%s" % _phase_label(rules.phase))

	var min_gap: = 2.0 * Table.BALL_RADIUS - 0.006
	for a in range(active_positions.size()):
		for b in range(a + 1, active_positions.size()):
			var ia: int = int(active_positions[a][0])
			var ib: int = int(active_positions[b][0])
			var pos_a: Vector2 = active_positions[a][1]
			var pos_b: Vector2 = active_positions[b][1]
			var gap: float = pos_a.distance_to(pos_b)
			if gap < min_gap:
				_report_bug("BALL_OVERLAP", "medium", "两颗静止球出现明显重叠",
					frame_index, shot_no, "球 %d 与球 %d 间距=%.4f（标准直径=%.4f）" % [
						ia, ib, gap, 2.0 * Table.BALL_RADIUS
					])
				return

	if reds_before < 0 or rules.reds_left > 15:
		_report_bug("RED_COUNT_RANGE", "high", "红球计数值超出合法范围",
			frame_index, shot_no, "击球前=%d，击球后=%d" % [reds_before, rules.reds_left])


func _report_bug(code: String, severity: String, title: String, frame_index: int, shot_no: int, detail: String) -> void:
	if not bug_registry.has(code):
		bug_registry[code] = {
			"code": code,
			"severity": severity,
			"title": title,
			"count": 0,
			"examples": [],
		}
	var rec: Dictionary = bug_registry[code]
	rec.count = int(rec.count) + 1
	var examples: Array = rec.examples
	if examples.size() < MAX_BUG_EXAMPLES:
		examples.append({
			"frame": frame_index + 1,
			"shot": shot_no,
			"detail": detail,
		})


func _build_suggestions() -> void :
	suggestions.clear()
	var completed: Array = []
	for report in frame_reports:
		if bool(report.completed):
			completed.append(report)
	var sample: Array = completed if not completed.is_empty() else frame_reports
	var total_shots: = 0
	var total_fouls: = 0
	var total_think: = 0.0
	for report in sample:
		total_shots += int(report.shots)
		total_fouls += int(report.fouls)
		total_think += float(report.think_avg_ms) * float(report.shots)

	if completed.size() < frames:
		suggestions.append({
			"level": "稳定性",
			"title": "有对局未能正常打完",
			"detail": "%d/%d 局未能自然结束，详见上方问题列表。" % [frames - completed.size(), frames],
		})
	if total_shots > 0 and total_fouls * 100 / total_shots >= 12:
		suggestions.append({
			"level": "AI 对局体验",
			"title": "AI 犯规率偏高",
			"detail": "共 %d 杆中犯规 %d 次（%d%%），可以抽查解球/贴库球的路线选择。" % [
				total_shots, total_fouls, total_fouls * 100 / total_shots
			],
		})
	if total_shots > 0:
		var avg_think_ms: float = total_think / float(total_shots)
		if avg_think_ms > 950.0:
			suggestions.append({
				"level": "AI 节奏",
				"title": "AI 平均思考时间偏长",
				"detail": "平均每杆 %.0fms，玩家等待感可能偏慢；可继续优化 AI 早停阈值。" % avg_think_ms,
			})
	if not completed.is_empty():
		var avg_shots: float = float(total_shots) / float(maxi(1, sample.size()))
		if avg_shots > 110.0:
			suggestions.append({
				"level": "对局节奏",
				"title": "单局平均杆数偏多",
				"detail": "平均每局 %.0f 杆，可能存在较多防守回合或重解，建议检查 AI 安全球是否过度保守。" % avg_shots,
			})
	var gaps: Array = []
	if int(coverage.free_balls) == 0:
		gaps.append("自由球")
	if int(coverage.misses) == 0:
		gaps.append("Miss 判罚")
	if int(coverage.respotted_black) == 0:
		gaps.append("重摆黑球")
	if int(coverage.three_miss_forfeits) == 0:
		gaps.append("三次 Miss 判负")
	if int(coverage.foul_replay) == 0:
		gaps.append("要求从当前球位重打")
	if int(coverage.foul_restore) == 0:
		gaps.append("复位重解")
	if not gaps.is_empty():
		suggestions.append({
			"level": "测试覆盖",
			"title": "本轮样本未触发部分边角规则",
			"detail": "未覆盖：%s。可以增加对局数或更换随机种子继续覆盖。" % "、".join(gaps),
		})


func _build_summary() -> Dictionary:
	var bugs: Array = []
	for code in bug_registry.keys():
		bugs.append(bug_registry[code])
	bugs.sort_custom(func(a, b): return _severity_rank(a.severity) > _severity_rank(b.severity))
	var bug_total: = 0
	for bug in bugs:
		bug_total += int(bug.count)
	var run_url: = ""
	var server: String = OS.get_environment("GITHUB_SERVER_URL")
	var repo: String = OS.get_environment("GITHUB_REPOSITORY")
	var run_id: String = OS.get_environment("GITHUB_RUN_ID")
	if not server.is_empty() and not repo.is_empty() and not run_id.is_empty():
		run_url = "%s/%s/actions/runs/%s" % [server, repo, run_id]
	var commit: String = OS.get_environment("GITHUB_SHA")
	return {
		"version": version_text,
		"godot": str(Engine.get_version_info().get("string", "unknown")),
		"generated_at": started_at,
		"elapsed_ms": Time.get_ticks_msec() - started_ms,
		"config": config_note,
		"commit": commit,
		"run_url": run_url,
		"frames": frame_reports,
		"coverage": coverage,
		"bugs": bugs,
		"bug_total": bug_total,
		"suggestions": suggestions,
	}


func _write_reports(summary: Dictionary) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(output_dir)
	var json_path: String = output_dir.path_join(REPORT_BASENAME + ".json")
	var md_path: String = output_dir.path_join(REPORT_BASENAME + ".md")
	var json_file = FileAccess.open(json_path, FileAccess.WRITE)
	if json_file != null:
		json_file.store_string(JSON.stringify(summary, "  "))
		json_file.close()
	var md_file = FileAccess.open(md_path, FileAccess.WRITE)
	if md_file != null:
		md_file.store_string(_render_markdown(summary))
		md_file.close()
	return {"json": json_path, "md": md_path}


func _render_markdown(summary: Dictionary) -> String:
	var lines: Array[String] = []
	lines.append("# 露西德斯诺克 · 云端 AI 试玩反馈")
	lines.append("")
	lines.append("- 游戏版本：%s" % summary.version)
	lines.append("- 生成时间：%s" % summary.generated_at)
	lines.append("- 运行引擎：Godot %s" % summary.godot)
	lines.append("- 试玩配置：%s" % summary.config)
	if not str(summary.commit).is_empty():
		lines.append("- 源码提交：`%s`" % str(summary.commit).substr(0, 12))
	if not str(summary.run_url).is_empty():
		lines.append("- 云端运行记录：%s" % summary.run_url)
	lines.append("")
	lines.append("## 结论")
	lines.append("")
	if int(summary.bug_total) == 0:
		lines.append("本轮自动对局已完成，**未发现规则、物理或 AI 决策流程异常**。")
	else:
		lines.append("本轮发现 **%d 类、共 %d 次**异常，优先处理下表问题。" % [summary.bugs.size(), int(summary.bug_total)])
	lines.append("")
	lines.append("## 对局统计")
	lines.append("")
	lines.append("| 局 | 难度（甲 vs 乙） | 结果 | 比分 | 杆数 | 犯规 | Miss | 自由球 | 最高单杆 | 耗时 |")
	lines.append("| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |")
	for report in frame_reports:
		var diffs: Array = report.difficulties
		var label: String = "%s vs %s" % [LEVEL_LABELS[int(diffs[0])], LEVEL_LABELS[int(diffs[1])]]
		var score_text: String = "%d : %d" % [int(report.scores[0]), int(report.scores[1])]
		var result_text: = "未完成"
		if bool(report.completed):
			var winner: int = int(report.winner)
			result_text = "甲胜" if winner == 0 else ("乙胜" if winner == 1 else "重摆")
		lines.append("| %d | %s | %s | %s | %d | %d | %d | %d | %d | %.1fs |" % [
			int(report.frame), label, result_text, score_text, int(report.shots), int(report.fouls),
			int(report.misses), int(report.free_turns), int(report.max_break), float(report.elapsed_ms) / 1000.0
		])
	lines.append("")
	lines.append("整体：完成 %d/%d 局，共 %d 杆，犯规 %d 次，Miss %d 次，自由球 %d 次，平均思考 %.0fms/杆。" % [
		int(coverage.frames_completed), int(coverage.frames_total), int(coverage.shots), int(coverage.fouls),
		int(coverage.misses), int(coverage.free_balls),
		_average_think_ms()
	])
	lines.append("")
	lines.append("## 发现的问题")
	lines.append("")
	if summary.bugs.is_empty():
		lines.append("无。")
		lines.append("")
	else:
		for bug in summary.bugs:
			lines.append("### [%s] %s（%s，出现 %d 次）" % [_severity_label(str(bug.severity)), bug.title, bug.code, int(bug.count)])
			lines.append("")
			for example in bug.examples:
				lines.append("- 第 %d 局第 %d 杆：%s" % [int(example.frame), int(example.shot), example.detail])
			lines.append("")
	lines.append("## 体验与改进建议")
	lines.append("")
	if suggestions.is_empty():
		lines.append("本轮没有额外的体验告警。")
	else:
		for item in suggestions:
			lines.append("- **%s · %s**：%s" % [item.level, item.title, item.detail])
	lines.append("")
	lines.append("## 覆盖到的规则场景")
	lines.append("")
	lines.append("- 自由球回合：%d 次（其中指定自由球 %d 次）" % [int(coverage.free_balls), int(coverage.free_nominations)])
	lines.append("- Foul and a miss：%d 次" % int(coverage.misses))
	lines.append("- 犯规后接手 / 从当前位置重打 / 复位重解：%d / %d / %d 次" % [
		int(coverage.foul_accept), int(coverage.foul_replay), int(coverage.foul_restore)
	])
	lines.append("- 重摆黑球：%d 次；三次 Miss 判负：%d 次" % [
		int(coverage.respotted_black), int(coverage.three_miss_forfeits)
	])
	lines.append("")
	lines.append("> 本报告由自动试玩脚本生成，只覆盖规则、物理、AI 决策和整局流程；界面布局与美术观感不在此轮无头测试范围内。")
	lines.append("")
	return "\n".join(lines)


func _average_think_ms() -> float:
	var total_shots: = 0
	var total_think: = 0.0
	for report in frame_reports:
		total_shots += int(report.shots)
		total_think += float(report.think_avg_ms) * float(report.shots)
	if total_shots <= 0:
		return 0.0
	return total_think / float(total_shots)


func _severity_rank(severity: String) -> int:
	match severity:
		"high":
			return 3
		"medium":
			return 2
		_:
			return 1


func _severity_label(severity: String) -> String:
	match severity:
		"high":
			return "严重"
		"medium":
			return "一般"
		_:
			return "提示"


func _phase_label(phase: int) -> String:
	match phase:
		Rules.Phase.RED:
			return "红球阶段"
		Rules.Phase.COLOUR:
			return "彩球阶段"
		Rules.Phase.CLEARANCE:
			return "清彩阶段"
		Rules.Phase.COMPLETE:
			return "本局结束"
	return "未知阶段"