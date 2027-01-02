extends Node3D

const Table: = preload("res://table_physics.gd")
const TableView: = preload("res://table_view.gd")
const Rules: = preload("res://snooker_rules.gd")
const ChalkScene: = preload("res://chalk_rig.gd")
const Preview: = preload("res://shot_preview.gd")
const CueTip: = preload("res://cue_tip_control.gd")
const Opponent: = preload("res://computer_player.gd")
const Scoreboard: = preload("res://match_scoreboard.gd")
const SpinIcon: = preload("res://spin_icon.gd")
const MainMenu: = preload("res://main_menu.gd")
const OnlineLobbyScript: = preload("res://online_lobby.gd")
const AimGeometry: = preload("res://aim_geometry.gd")
const MatchAudio: = preload("res://match_audio.gd")
const Director: = preload("res://camera_director.gd")
const Broadcast: = preload("res://broadcast_camera.gd")
const UI: = preload("res://ui_theme.gd")
const PREVIEW_POWER: = 0.6
const AI_STROKE_TIME: = 0.24
const DRILLS: = ["标准球局", "直球入袋", "反角薄球", "一库走位", "自由练习", "杆法对比", "清彩", "蛇彩", "中袋斜入"]
const HINTS: = [
	"先打红球。按 W 入位或起身观察。", 
	"让白球沿同一条线把红球送进右上角袋。", 
	"从红球侧面切入，试着把它送进右上角袋。", 
	"先让白球碰一次库边，观察它停在哪里。", 
	"尝试清掉台面上的五颗红球。", 
	"同一球型、同一力度，分别试高、中、低杆。", 
	"按黄、绿、棕、蓝、粉、黑顺序清彩，进袋球不复位。", 
	"整列红球和彩球练习，进袋球不复位。", 
	"从薄边切红球进中袋，按 R 可重摆。"
]
const GOLD: = Color("#eacb86")
const IVORY: = Color("#f4eadb")
const MUTED: = Color("#a9bdb5")
const CHARGE_TIME: = 1.25
const STROKE_PULL_PER_PIXEL: = 0.0034
const STROKE_SPEED_REFERENCE: = 3.6
const AIM_RADIANS_PER_PIXEL: = 0.0018
const CAMERA_TRANSITION: = 0.36
const SHOT_TRACK_TIME: = 0.85
const STANCE_ENTER_TIME: = 0.42
const STANCE_RETURN_TIME: = 1.6
# 后斯诺居中后视：视点需高于球杆在镜头平面处的中心线这么多，避免抬高后的球杆穿过视线。
const BLOCKER_EYE_CLEARANCE: = 0.075
const BLOCKER_RAISE_REFERENCE: = 0.45

@export_range(0.2, 1.5, 0.01) var rolling_deceleration: = 0.262
@export_range(0.3, 0.99, 0.01) var cushion_restitution: = 0.94
@export_range(2.0, 6.0, 0.1) var max_shot_speed: = 4.8

var model: = Table.new()
var rules: = Rules.new()
var preview: = Preview.new()
var opponent: = Opponent.new()
var table_view: TableView
var camera: Camera3D
var status_label: Label
var score_label: Label
var controls_label: Label
var strength
var strength_title: Label
var drill_select: OptionButton
var reverse_button: Button
var view_button: Button
var tip_control: CueTip
var elevation_button: Button
func _elevate(degrees: float):
	model.elevation = degrees
	table_view.elevation = degrees
	elevation_button.text = "扎杆 E   ·   " + ("关" if degrees == 0 else str(int(degrees)) + "°")
	preview_power = -1.0
	live_power = -1.0

func _cycle_elevation():
	if in_stance and not charging and not shot_in_progress:
		_elevate(fmod(model.elevation + 10.0, 50.0))

var tip_label: Label
var tip_panel: PanelContainer
var tip_button: SpinIcon
var scoreboard: Scoreboard
var drill: = 0
var shots: = 0
var score: = 0
var scored_balls: = 0
var in_stance: = false
var view_progress: = 0.0
var charging: = false
var stroke_dragging: = false
var stroke_had_backswing: = false
var stroke_peak_speed: = 0.0
var stroke_max_pull: = 0.0
var stroke_forward_distance: = 0.0
var stroke_forward_time: = 0.0
var stroke_last_motion_time: = 0.0
var shot_in_progress: = false
var charge: = 0.0
var selected_power: = -1.0
var tip: = Vector2.ZERO
var aim: = Vector2.RIGHT
var camera_cue: = Vector2.ZERO
var observation_yaw: = 0.0
var observation_distance: = 1.0
var observation_distance_target: = 1.0
var orbit_target: = Vector3.ZERO
var orbit_target_target: = Vector3.ZERO
var orbit_pitch: = 0.0
var rebound_lift: = 0.0
var rebound_seen: = false
# 落袋镜头：等球完全落袋且台面停稳后，先停顿片刻，再缓慢升到高位俯视，停留后返回。
const REBOUND_HOLD_TIME: = 0.55
const REBOUND_RISE_TIME: = 2.6
const REBOUND_TOP_HOLD: = 0.9
var rebound_elapsed: = 0.0
var rebound_hold_elapsed: = 0.0
var rebound_top_elapsed: = 0.0
var rebound_settled: = false
var rebound_done: = false
var shot_ball_active: Array[bool] = []
var return_to_cue: = 0.0
var stable_time: = 0.0
var preview_aim: = Vector2.ZERO
var preview_power: = -1.0
var preview_tip: = Vector2.ZERO
var preview_origin: = Vector2.INF
var live_aim: = Vector2.ZERO
var live_cue: = Vector2.INF
var live_power: = -1.0
var live_tip: = Vector2.INF
var shot_wait: = 0.0
var ai_stage: = 0
var human_aim: = Vector2.RIGHT
var fine_pitch: = 0.0
var pitch_target: = 0.0
var ai_elapsed: = 0.0
var stance_camera_from: = Transform3D.IDENTITY
var stance_fov_from: = 50.0
var stance_camera_blend: = 1.0
var stance_blend_duration: = STANCE_ENTER_TIME
# 后斯诺（白球后方有障碍球）时，保持击球线正后方的居中机位，按球杆高度平滑抬高视点，
# 模拟 ShootersPool 和真人抬起视线越过障碍球的做法，不做左右侧移。
var blocker_raise: = 0.0
var ai_stroke: = 0.0
var cinematic: = true
var quick_shot: = false
var camera_mode_button
var broadcast_button
var broadcast_camera_option
var broadcast_camera_index: = 0
var broadcast_view: = true
var camera_attributes: CameraAttributesPractical
var shot_view: = false
var shot_view_blend: = 1.0
var shot_view_from: = Transform3D.IDENTITY
var shot_view_fov: = 50.0
var sound: = MatchAudio.new()
var music_button
var cue_path_button
var aim_guide_button
var stroke_mode_button: Control
var stroke_mode: = 0
var settings_button: Button
var _status_seen: = ""
var _status_tween: Tween
var settings_panel: Control
var settings_open: = false
var show_cue_path: = true
var show_aim_guide: = true
var shot_white_track: = Vector2.ZERO
var shot_initial_white: = Vector2.ZERO
var shot_focus: = Vector2.ZERO
var shot_target: = -1
var spin_open: = false
var match_time: = 0.0
var displayed_second: = -1
var mode: = 0
var difficulty: = 1
var gameplay_ui: Control
var chalk_rig: ChalkScene
var chalk_busy: = false
var menu: MainMenu
var decision_panel: PanelContainer

var free_select: OptionButton
var in_hand: = false
var placement: = Vector2.ZERO
var spin_editing: = false
var alt_spin_held: = false
var alt_spin_dragging: = false
var alt_spin_start_mouse: = Vector2.ZERO
var alt_spin_start_tip: = Vector2.ZERO
var power_value: Label
var first_breaker: = 0
var match_frames: = 1
var frame_wins: = Vector2i.ZERO
var frame_counted: = false
var reset_button: Button
var library: = preload("res://player_library.gd").new()
var custom_points: Array[Vector2] = []
var custom_values: Array[int] = []
var custom_title: = ""
@onready var director: Director = $CameraDirector
var directed_speed: = 0.0
var directed_tip: = Vector2.ZERO
var trace_shot: = {}

var concession: = ConfirmationDialog.new()
var offered: = false
var pending_offer: = false
var waiting_offer: = false

var online_active: = false
var my_seat: = 0
var online_host_name: = "锤锤"
var online_guest_name: = "球友"
var online_lobby: Control
var online_notice: AcceptDialog
var awaiting_online_state: = false
var pending_state: Dictionary = {}
var decision_pending: = false
# 联机对手实时瞄准姿态：用于在自己的等待回合显示对手的球杆、方向、力度与加塞。
var remote_aim_active: = false
var remote_cue_tip: = Vector2.ZERO
var remote_cue_power: = 0.0
var remote_cue_elevation: = 0.0
var cue_sync_timer: = 0.0
var cue_sync_was_active: = false

func _remaining() -> int:
	return rules.remaining()

var restore_button: Button
var replay_button: Button
var on_select: OptionButton
var exceeded: = false
var tip_seconds: = 0.0
var next_by_r: = false
var forced_wide: = false
var opposite: = false
var retry_goal: = 0

func _check_offer():
	if online_active or mode != 0 or drill != 0 or rules.foul_choice or _finished(): return
	var lead: = rules.score - rules.computer_score
	var left: = _remaining()
	if lead > left and not exceeded:
		tip_seconds = 3.2
	exceeded = lead > left
	if - lead <= left:
		next_by_r = false
		offered = false
	elif not offered:
		offered = true
		pending_offer = true
		concession.title = "对手已超分"
		concession.dialog_text = "对手已超分 %d 分，是否结束本局？" % ( - lead - left)
		concession.ok_button_text = "结束本局" if frame_wins.y + 1 >= floori(match_frames * 0.5) + 1 else "继续下一局"
		concession.cancel_button_text = "继续本局"

func _frame_call():
	var human: = rules.winner == 0
	sound.report(0 if human else opponent.profile + 1, rules.score if human else rules.computer_score, true, rules.computer_score if human else rules.score)

func _answer_offer(accept: bool):
	if not waiting_offer or rules.foul_choice: return
	waiting_offer = false
	next_by_r = not accept
	if accept:
		rules.free_available = false
		in_hand = false
		table_view.show_d_placement(false, Vector2.ZERO, false)
		rules._end_frame(model, true)
		_commit_frame()
		if not ending:
			_reset()
			return
		_set_stance(false)
		status_label.text = "%s认输 · 本局 %d : %d · 局分 %d : %d · 按 R 继续" % [rules.opponent_name if rules.winner == 0 else "玩家", rules.score, rules.computer_score, frame_wins.x, frame_wins.y]
		_update_rule_controls()
		_refresh_hud()
	_sync_pointer()

var stats: = preload("res://match_stats.gd").new()
var final_panel: = preload("res://match_final.tscn").instantiate()
var ending: = false

func _commit_frame() -> void :
	if mode != 0 or drill != 0 or frame_counted or rules.foul_choice or not _finished() or rules.winner < 0: return
	var wins: = frame_wins
	wins[rules.winner] += 1
	if not stats.commit(rules, wins): return
	frame_wins = wins
	frame_counted = true
	sound.cheer(true)
	_frame_call()
	if maxi(wins.x, wins.y) >= floori(match_frames * 0.5) + 1:
		ending = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		reset_button.disabled = true

func _input(event: InputEvent) -> void :
	if not ending and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if settings_open:
			_close_settings()
			get_viewport().set_input_as_handled()
			return
		if menu == null or menu.visible or library.visible or chalk_busy or pending_offer or waiting_offer:
			return
		_open_settings()
		get_viewport().set_input_as_handled()
		return
	if not ending and menu and not menu.visible and not library.visible and not settings_open and event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_R:
			get_viewport().set_input_as_handled()
			_reset_action()
			return
		if event.physical_keycode == KEY_F and charging:
			get_viewport().set_input_as_handled()
			_cancel_charge()
			return
		if event.physical_keycode == KEY_W and director.lock_left <= 0 and not chalk_busy and director.state == Director.State.DEFAULT and not director.previewing and not waiting_offer:
			get_viewport().set_input_as_handled()
			_toggle_wide()
			return
	if not ending: return
	if event is InputEventKey:
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			final_panel.close_once()
	elif not final_panel.visible or not (event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag):
		get_viewport().set_input_as_handled()

func _return_from_final() -> void :
	if not ending: return
	ending = false
	_open_menu(true)

func _ready() -> void :
	add_child(final_panel)
	final_panel.continued.connect(_return_from_final)
	add_child(concession)
	concession.cancel_button_text = "继续比赛"
	concession.confirmed.connect(_answer_offer.bind(true))
	concession.canceled.connect(_answer_offer.bind(false))

	library.visible = false
	add_child(library)
	library.play_layout.connect(_use_layout)
	library.visibility_changed.connect( func(): if not library.visible and menu != null: _sync_pointer())
	add_child(sound)
	model.capture_impacts = true
	model.rolling_deceleration = rolling_deceleration
	model.cushion_restitution = cushion_restitution
	table_view = TableView.new()
	add_child(table_view)
	camera = Camera3D.new()
	add_child(camera)
	camera.near = 0.025
	camera.current = true
	camera_attributes = CameraAttributesPractical.new()
	camera_attributes.dof_blur_far_enabled = true
	camera_attributes.dof_blur_far_distance = 7.4
	camera_attributes.dof_blur_far_transition = 5.2
	camera_attributes.dof_blur_amount = 0.05
	camera.attributes = camera_attributes
	get_viewport().size_changed.connect(_update_camera)
	get_window().focus_exited.connect(_focus_lost)
	get_window().focus_entered.connect(_focus_returned)
	_build_hud()
	_load_cue_path_setting()
	_load_broadcast_setting()
	chalk_rig = ChalkScene.new()
	add_child(chalk_rig)
	chalk_rig.finished.connect(_chalk_done)
	director.configure(self, camera)
	library.camera_setting.item_selected.connect( func(index: int): director.preference = index)
	library.camera_setting.select(director.preference)
	library.debug_view.item_selected.connect(_debug_view)
	_setup_online_ui()
	_reset()
	_open_menu()
	menu.play_intro(sound)

func _setup_online_ui() -> void :
	# 联机界面必须挂在 CanvasLayer 下，直接挂在 Node3D 根节点上的 Control 不会渲染。
	var overlay: = CanvasLayer.new()
	overlay.layer = 30
	overlay.name = "OnlineUI"
	add_child(overlay)
	online_notice = AcceptDialog.new()
	online_notice.title = "网络对战"
	online_notice.ok_button_text = "返回主菜单"
	online_notice.dialog_autowrap = true
	online_notice.min_size = Vector2i(420, 160)
	overlay.add_child(online_notice)
	online_lobby = OnlineLobbyScript.new()
	overlay.add_child(online_lobby)
	online_lobby.start_match_requested.connect(_on_online_start_requested)
	online_lobby.closed.connect(_on_online_lobby_closed)
	menu.online_requested.connect(_open_online_lobby)
	Online.match_started.connect(_on_online_match_started)
	Online.action_received.connect(_on_online_action)
	Online.room_closed.connect(_on_online_room_closed)

func _open_online_lobby() -> void :
	if online_lobby == null:
		return
	settings_open = false
	if settings_panel != null:
		settings_panel.hide()
	_cancel_charge()
	_set_stance(false)
	if menu != null:
		menu.main.hide()
	online_lobby.open()

func _on_online_lobby_closed() -> void :
	if menu != null and menu.visible:
		menu._show_cover()
	_sync_pointer()

func _on_online_start_requested(payload: Dictionary) -> void :
	if online_active or not Online.is_host:
		return
	var frames_count: int = clampi(int(payload.get("match_frames", 1)), 1, 35)
	var host_n: String = str(payload.get("host_name", Online.host_name))
	var guest_n: String = str(payload.get("guest_name", Online.guest_name))
	var full: Dictionary = {
		host_name = host_n, 
		guest_name = guest_n, 
		match_frames = frames_count, 
	}
	Online.send_match_start(full)
	_setup_online_match(host_n, guest_n, frames_count, 0)

func _on_online_match_started(payload: Dictionary) -> void :
	if online_active:
		return
	var host_n: String = str(payload.get("host_name", "锤锤"))
	var guest_n: String = str(payload.get("guest_name", Online.local_name))
	var frames_count: int = clampi(int(payload.get("match_frames", 1)), 1, 35)
	_setup_online_match(host_n, guest_n, frames_count, 1)

func _setup_online_match(host_name: String, guest_name: String, frames_count: int, seat: int) -> void :
	sound.game_music(true)
	director.last_cut = -100
	mode = 0
	difficulty = 1
	online_active = true
	sound.announce_quiet()
	my_seat = seat
	online_host_name = host_name
	online_guest_name = guest_name
	awaiting_online_state = false
	pending_state = {}
	decision_pending = false
	_clear_remote_aim()
	first_breaker = 0
	match_frames = maxi(1, frames_count)
	frame_wins = Vector2i.ZERO
	ending = false
	final_panel.shown = false
	_join_analysis()
	director.cancel()
	_cancel_charge()
	stats.start_match()
	opponent.profile = 0
	rules.opponent_name = guest_name if seat == 0 else host_name
	scoreboard.set_home(host_name)
	scoreboard.set_visitor(guest_name, false, false)
	drill = 0
	drill_select.select(0)
	drill_select.visible = false
	get_tree().call_group("lucid_venue", "restart_boards")
	if online_lobby != null:
		online_lobby.close_now()
	menu.hide()
	gameplay_ui.show()
	_reset()
	if seat == 0:
		status_label.text = "白球在手：在 D 区选择空位后确认。"
		_broadcast_state()
	else:
		status_label.text = "等待 %s 摆球…" % host_name
	status_label.visible = true
	_refresh_hud()
	_update_rule_controls()
	_sync_pointer()

func _start_mode(chosen: int, level: int) -> void :
	sound.game_music(true)
	director.last_cut = -100
	online_active = false
	my_seat = 0
	awaiting_online_state = false
	pending_state = {}
	decision_pending = false
	_clear_remote_aim()
	mode = chosen
	if mode == 0: sound.announce_quiet()
	difficulty = level
	first_breaker = menu.opening_player.selected
	match_frames = menu.frame_count.get_selected_id()
	frame_wins = Vector2i.ZERO
	ending = false
	final_panel.shown = false
	if mode == 0: stats.start_match()
	opponent.profile = maxi(0, menu.opponent_select.selected)
	opponent.reset_style()
	scoreboard.set_home("锤锤")
	scoreboard.set_visitor(Opponent.NAMES[opponent.profile], Opponent.CHINESE[opponent.profile], opponent.profile == 2)
	rules.opponent_name = Opponent.NAMES[opponent.profile]
	drill = 6 if mode == 2 else 0
	drill_select.select(drill)
	drill_select.visible = mode == 2
	get_tree().call_group("lucid_venue", "restart_boards")
	menu.hide()
	gameplay_ui.show()
	_reset()

func _open_menu(keep_calls: = false) -> void :
	if ending: return
	if online_active:
		online_active = false
		my_seat = 0
		awaiting_online_state = false
		pending_state = {}
		decision_pending = false
		shot_in_progress = false
		in_hand = false
		_clear_remote_aim()
		if Online.is_in_room() or Online.busy:
			Online.leave_room_async()
	if online_lobby != null:
		online_lobby.close_now()
	settings_open = false
	if settings_panel:
		settings_panel.hide()
	_join_analysis()
	sound.game_music(false, keep_calls)
	director.cancel()
	_cancel_charge()
	_set_stance(false)
	gameplay_ui.hide()
	menu.show_rules(false)
	menu.show()
	_sync_pointer()
	_draw_aim()

func _snapshot_state(round_reset: bool = false) -> Dictionary:
	var balls: Array = []
	for b in model.balls:
		balls.append([b.location.x, b.location.y, b.sunk])
	var r: Dictionary = {
		phase = int(rules.phase), 
		clearance_value = rules.clearance_value, 
		score = rules.score, 
		current_break = rules.current_break, 
		penalty = rules.penalty, 
		reds_left = rules.reds_left, 
		balls_on_table = Array(rules.balls_on_table), 
		computer_score = rules.computer_score, 
		player = rules.player, 
		winner = rules.winner, 
		respotted_black = rules.respotted_black, 
		foul_choice = rules.foul_choice, 
		free_available = rules.free_available, 
		nominated = rules.nominated, 
		declared_colour = rules.declared_colour, 
		last_foul = rules.last_foul, 
		last_points = rules.last_points, 
		last_miss = rules.last_miss, 
		miss_available = rules.miss_available, 
		miss_streak = rules.miss_streak, 
		miss_sequence_active = rules.miss_sequence_active, 
		miss_original_full = rules.miss_original_full, 
		miss_warned = rules.miss_warned, 
		decision_note = rules.decision_note, 
		before_shot = rules.before_shot, 
		before_sunk = rules.before_sunk, 
		before_phase = int(rules.before_phase), 
		before_reds = rules.before_reds, 
		before_clearance = rules.before_clearance, 
		before_free = rules.before_free, 
		before_nomination = rules.before_nomination, 
		over_before = rules.over_before, 
	}
	return {
		"balls": balls, 
		"rules": r, 
		"frame_wins": frame_wins, 
		"frame_counted": frame_counted, 
		"ending": ending, 
		"match_frames": match_frames, 
		"first_breaker": first_breaker, 
		"in_hand": in_hand, 
		"placement": placement, 
		"elevation": model.elevation, 
		"status": status_label.text if status_label != null else "", 
		"round_reset": round_reset, 
		"host_name": online_host_name, 
		"guest_name": online_guest_name, 
	}

func _broadcast_state(round_reset: bool = false) -> void :
	if not online_active or not Online.is_host or not Online.in_room:
		return
	Online.send_state(_snapshot_state(round_reset))

func _clear_remote_aim() -> void :
	remote_aim_active = false
	remote_cue_tip = Vector2.ZERO
	remote_cue_power = 0.0
	remote_cue_elevation = 0.0
	cue_sync_timer = 0.0
	cue_sync_was_active = false

func _restore_rules_state(r: Dictionary) -> void :
	rules.phase = int(r.get("phase", Rules.Phase.RED))
	rules.clearance_value = int(r.get("clearance_value", 2))
	rules.score = int(r.get("score", 0))
	rules.current_break = int(r.get("current_break", 0))
	rules.penalty = int(r.get("penalty", 0))
	rules.reds_left = int(r.get("reds_left", 15))
	rules.balls_on_table.clear()
	for v in r.get("balls_on_table", []):
		rules.balls_on_table.append(int(v))
	rules.computer_score = int(r.get("computer_score", 0))
	rules.player = int(r.get("player", 0))
	rules.winner = int(r.get("winner", -1))
	rules.respotted_black = bool(r.get("respotted_black", false))
	rules.foul_choice = bool(r.get("foul_choice", false))
	rules.free_available = bool(r.get("free_available", false))
	rules.nominated = int(r.get("nominated", -1))
	rules.declared_colour = int(r.get("declared_colour", -1))
	rules.last_foul = bool(r.get("last_foul", false))
	rules.last_points = int(r.get("last_points", 0))
	rules.last_miss = bool(r.get("last_miss", false))
	rules.miss_available = bool(r.get("miss_available", false))
	rules.miss_streak = int(r.get("miss_streak", 0))
	rules.miss_sequence_active = bool(r.get("miss_sequence_active", false))
	rules.miss_original_full = bool(r.get("miss_original_full", false))
	rules.miss_warned = bool(r.get("miss_warned", false))
	rules.decision_note = str(r.get("decision_note", ""))
	var bs: Variant = r.get("before_shot", PackedVector2Array())
	rules.before_shot = bs if bs is PackedVector2Array else PackedVector2Array(bs)
	var bk: Variant = r.get("before_sunk", PackedByteArray())
	rules.before_sunk = bk if bk is PackedByteArray else PackedByteArray(bk)
	rules.before_phase = int(r.get("before_phase", Rules.Phase.RED))
	rules.before_reds = int(r.get("before_reds", 15))
	rules.before_clearance = int(r.get("before_clearance", 2))
	rules.before_free = bool(r.get("before_free", false))
	rules.before_nomination = int(r.get("before_nomination", -1))
	rules.over_before = bool(r.get("over_before", false))

func _receive_online_state(payload: Dictionary) -> void :
	if not online_active or Online.is_host:
		return
	if shot_in_progress:
		pending_state = payload
		return
	_apply_online_state(payload)

func _apply_online_state(payload: Dictionary) -> void :
	var round_reset: bool = bool(payload.get("round_reset", false))
	awaiting_online_state = false
	pending_state = {}
	decision_pending = false
	shot_in_progress = false
	quick_shot = false
	ending = bool(payload.get("ending", false))
	final_panel.shown = false
	_clear_remote_aim()
	if round_reset:
		frame_wins = payload.get("frame_wins", Vector2i.ZERO)
		match_frames = int(payload.get("match_frames", match_frames))
		first_breaker = int(payload.get("first_breaker", 0))
		_reset()
	shot_in_progress = false
	quick_shot = false
	awaiting_online_state = false
	forced_wide = false
	opposite = false
	_elevate(float(payload.get("elevation", 0.0)))
	tip_control.set_tip(Vector2.ZERO)
	spin_open = false
	spin_editing = false
	tip_panel.hide()
	online_host_name = str(payload.get("host_name", online_host_name))
	online_guest_name = str(payload.get("guest_name", online_guest_name))
	rules.opponent_name = online_guest_name if my_seat == 0 else online_host_name
	scoreboard.set_home(online_host_name)
	scoreboard.set_visitor(online_guest_name, false, false)
	var ball_data: Array = payload.get("balls", [])
	if ball_data.size() == model.balls.size():
		for i in range(model.balls.size()):
			var d: Variant = ball_data[i]
			var b: Table.Ball = model.balls[i]
			model.place_ball(i, Vector2(float(d[0]), float(d[1])))
			b.previous_location = b.location
			b.sunk = bool(d[2])
			b.falling = -1.0
			b.cushion_hits = 0
			b.cushion_lift = 0.0
	model.first_contact = -1
	model.first_contacts.clear()
	model.impacts.clear()
	_restore_rules_state(payload.get("rules", {}))
	frame_wins = payload.get("frame_wins", frame_wins)
	frame_counted = bool(payload.get("frame_counted", frame_counted))
	match_frames = int(payload.get("match_frames", match_frames))
	first_breaker = int(payload.get("first_breaker", first_breaker))
	ending = bool(payload.get("ending", ending))
	in_hand = bool(payload.get("in_hand", false))
	placement = payload.get("placement", Vector2(Table.BAULK_X - 0.115, 0.08))
	camera_cue = model.balls[0].location
	preview_power = -1.0
	live_power = -1.0
	table_view.hide_prediction()
	table_view.show_balls(model.balls)
	# 先清掉统计和临时加塞显示，避免残留状态影响下一杆输入。
	_cancel_charge()
	alt_spin_held = false
	alt_spin_dragging = false
	if tip_control != null:
		tip_control.cancel_drag()
	var host_status: String = str(payload.get("status", ""))
	_refresh_hud()
	_update_rule_controls()
	if ending:
		shot_view = false
		_set_stance(false)
		status_label.text = host_status if host_status != "" else "比赛结束。"
		status_label.visible = true
		_update_camera()
	elif rules.foul_choice:
		shot_view = false
		_set_stance(false)
		shot_wait = 0.12
		if _is_local_decision_turn():
			status_label.text = host_status if host_status != "" else "对手犯规，请选择接手、让对手重打或复位重解。"
		else:
			status_label.text = "%s 正在选择接手、重打或复位重解…" % rules.opponent_name
		status_label.visible = true
		_update_camera()
	elif in_hand:
		_begin_placement()
		placement = payload.get("placement", placement)
		table_view.show_d_placement(not _computer_turn(), placement, model.valid_cue_position(placement))
		status_label.text = ("白球在手：在 D 区选择空位后确认。" if not _computer_turn() else "%s 正在摆球…" % rules.opponent_name)
		status_label.visible = true
	elif not _computer_turn():
		shot_view = false
		_prepare_human_stance()
		if rules.free_available:
			status_label.text = "判自由球。可指定一颗球，或直接打本球。"
			status_label.visible = true
		else:
			status_label.text = rules.turn_text()
			status_label.visible = false
		_update_rule_controls()
	else:
		shot_view = false
		_set_stance(false)
		status_label.text = "等待 %s 出杆…" % rules.opponent_name
		status_label.visible = true
		_update_camera()
	_draw_aim()
	_sync_pointer()

func _on_online_action(kind: String, payload: Dictionary) -> void :
	if not online_active:
		return
	match kind:
		"shot":
			_on_remote_shot(payload)
		"cue_placed":
			_on_remote_cue_placed(payload.get("pos", Vector2.ZERO))
		"cue_state":
			_on_remote_cue_state(payload)
		"foul_choice":
			if Online.is_host:
				_apply_foul_choice(bool(payload.get("replay", false)), bool(payload.get("restore", false)))
				_broadcast_state()
		"nominate":
			if Online.is_host:
				var chosen: int = int(payload.get("chosen", -1))
				var on_value: int = int(payload.get("on_value", -1))
				if rules.phase == Rules.Phase.COLOUR:
					if on_value >= 2:
						rules.declare_colour(on_value)
					elif on_value == -1:
						rules.declared_colour = -1
				if rules.nominate(model, chosen):
					_announce_free_choice(chosen)
					_refresh_hud()
					_update_rule_controls()
					_broadcast_state()
		"state":
			_receive_online_state(payload)

func _on_online_room_closed(message: String) -> void :
	if not online_active:
		return
	online_active = false
	my_seat = 0
	awaiting_online_state = false
	pending_state = {}
	decision_pending = false
	shot_in_progress = false
	in_hand = false
	ending = false
	_clear_remote_aim()
	_cancel_charge()
	_set_stance(false)
	director.cancel()
	_open_menu(true)
	if online_notice != null:
		online_notice.dialog_text = message if message != "" else "联机已断开，请返回主菜单。"
		online_notice.popup_centered()

func _on_remote_cue_placed(pos: Vector2) -> void :
	if not online_active or shot_in_progress:
		return
	_clear_remote_aim()
	model.place_ball(0, pos)
	in_hand = false
	camera_cue = pos
	shot_view = false
	table_view.show_d_placement(false, pos, false)
	table_view.show_balls(model.balls)
	_set_stance(false)
	status_label.text = "%s 已摆好白球，等待出杆…" % rules.opponent_name
	status_label.visible = true
	_update_camera()
	_update_rule_controls()
	_refresh_hud()
	_draw_aim()

func _on_remote_shot(payload: Dictionary) -> void :
	if not online_active or shot_in_progress or ending:
		return
	_clear_remote_aim()
	pending_state = {}
	awaiting_online_state = false
	var cue: Vector2 = payload.get("cue", model.balls[0].location)
	var remote_aim: Vector2 = payload.get("aim", aim)
	var speed: float = float(payload.get("speed", 4.0))
	var offset: Vector2 = payload.get("tip", Vector2.ZERO)
	var elev: float = float(payload.get("elevation", 0.0))
	model.place_ball(0, cue)
	in_hand = false
	table_view.show_d_placement(false, cue, false)
	camera_cue = cue
	_elevate(elev)
	if remote_aim.length_squared() > 0.0001:
		aim = remote_aim.normalized()
		human_aim = aim
	table_view.show_balls(model.balls)
	_refresh_hud()
	_update_rule_controls()
	_launch(speed, offset, true, true)

func _on_remote_cue_state(payload: Dictionary) -> void :
	if not online_active or shot_in_progress or ending or not _computer_turn() or in_hand or rules.foul_choice:
		remote_aim_active = false
		return
	if not bool(payload.get("active", false)):
		remote_aim_active = false
		return
	var dir: Vector2 = payload.get("aim", Vector2.ZERO)
	if dir.length_squared() < 0.0001:
		remote_aim_active = false
		return
	aim = dir.normalized()
	remote_cue_tip = payload.get("tip", Vector2.ZERO)
	remote_cue_power = clampf(float(payload.get("power", 0.0)), 0.0, 1.0)
	remote_cue_elevation = float(payload.get("elevation", 0.0))
	if absf(model.elevation - remote_cue_elevation) > 0.05:
		_elevate(remote_cue_elevation)
	remote_aim_active = true

func _update_online_cue_sync(delta: float) -> void :
	if not online_active or not Online.in_room or _computer_turn() or _finished() or ending:
		if cue_sync_was_active:
			Online.send_cue_state({active = false})
		cue_sync_was_active = false
		cue_sync_timer = 0.0
		return
	var active: bool = in_stance and view_progress >= 0.85 and stance_camera_blend >= 0.85 and not shot_in_progress and not in_hand and not rules.foul_choice and not menu.visible and not settings_open and not chalk_busy
	cue_sync_timer -= delta
	if cue_sync_timer > 0.0:
		return
	cue_sync_timer = 0.04 if active else 0.18
	var shown_power: float = clampf(selected_power, 0.0, 1.0) if stroke_mode == 1 and not charging else charge
	Online.send_cue_state({
		active = active, 
		cue = model.balls[0].location, 
		aim = aim, 
		tip = tip, 
		power = _display_power(shown_power), 
		elevation = model.elevation, 
	})
	cue_sync_was_active = active

func _reset() -> void :
	if ending: return
	if chalk_busy:
		chalk_rig.close()
		_chalk_done()
	concession.hide()
	forced_wide = false
	opposite = false
	next_by_r = false
	exceeded = false
	tip_seconds = 0.0
	retry_goal = 0
	scoreboard.clear_margin()
	if mode == 0: stats.reset_frame()
	_join_analysis()
	director.cancel()
	_cancel_charge()
	offered = false
	pending_offer = false
	waiting_offer = false
	frame_counted = false
	ai_stage = 0
	stance_camera_blend = 1.0
	stance_blend_duration = STANCE_ENTER_TIME
	shot_view = false
	rebound_lift = 0.0
	rebound_elapsed = 0.0
	rebound_hold_elapsed = 0.0
	rebound_top_elapsed = 0.0
	rebound_settled = false
	rebound_done = false
	return_to_cue = 0.0
	rebound_seen = false
	shot_ball_active.clear()
	ai_stroke = 0.0
	quick_shot = false
	opponent.previous_trap = false
	opponent.failed_lines.clear()
	in_hand = false
	table_view.show_d_placement(false, Vector2.ZERO, false)
	_set_spin(false)
	selected_power = PREVIEW_POWER if stroke_mode == 1 else -1.0
	pitch_target = 0.0
	fine_pitch = 0.0
	match_time = 0.0
	displayed_second = -1
	_elevate(0.0)
	tip_control.set_tip(Vector2.ZERO)
	shot_in_progress = false
	shots = 0
	score = 0
	scored_balls = 0
	var pocket: = Table.pocket_center(2)
	var object: = Vector2(1.11, -0.51)
	var travel: = object.direction_to(pocket)
	var positions: Array[Vector2] = []
	var values: Array[int] = []
	match drill:
		0:
			rules.rack(model)
			if mode == 0:
				rules.player = (first_breaker + frame_wins.x + frame_wins.y) % 2
			model.balls[0].sunk = true
			aim = model.balls[0].location.direction_to(model.balls[6].location)
		1:
			positions.assign([object - travel * 0.79, object])
			aim = travel
		2:
			var ghost: = object - travel * Table.BALL_RADIUS * 2.0
			var cue: = ghost - travel.rotated( - PI / 3.0) * 0.65
			positions.assign([cue, object])
			aim = cue.direction_to(ghost)
		3:
			positions.assign([Vector2(-1.12, 0.39), Vector2(0.68, 0.19)])
			aim = Vector2(0.8, -0.6)
		4:
			positions.assign([Vector2(-1.1, 0.12), Vector2(0.7, 0.06), Vector2(0.97, 0.3), 
				Vector2(1.2, -0.35), Vector2(0.3, -0.47), Vector2(-0.88, -0.29)])
			aim = positions[0].direction_to(positions[1])
		5:
			var spin_object: = object - travel * 0.56
			positions.assign([spin_object - travel * 0.27, spin_object])
			aim = travel
		6:
			positions.append(Vector2(-1.15, 0.1))
			values.append(0)
			for i in range(Table.SPOTS.size()):
				positions.append(Table.SPOTS[i])
				values.append(i + 2)
			aim = positions[0].direction_to(positions[1])
		7:
			positions.assign([Vector2(-1.17, 0.14), Vector2(-0.87, 0.44), Vector2(-0.87, -0.44), Vector2(-0.92, 0.0), 
				Vector2.ZERO, Vector2(0.91, 0.0), Vector2(1.48, 0.0)])
			values.assign([0, 2, 3, 4, 5, 6, 7])
			for x: float in [0.2, 0.36, 0.52, 0.68, 0.83, 1.04, 1.18, 1.33, -0.17, -0.33]:
				positions.append(Vector2(x, 0.0))
				values.append(1)
			aim = positions[0].direction_to(positions[8])
		8:
			var red: = Vector2(0.17, -0.5)
			var line: = red.direction_to(Table.POCKETS[1] + Vector2.UP * 0.014)
			var contact: = red - line * Table.BALL_RADIUS * 2.0
			aim = line.rotated(0.24)
			positions.assign([contact - aim * 0.4, red])
		9:
			positions.assign(custom_points)
			values.assign(custom_values)
			aim = positions[0].direction_to(positions[1])
	if drill != 0:
		rules.foul_choice = false
		rules.free_available = false
		model.reset(positions, values)
	camera_cue = model.balls[0].location
	human_aim = aim
	fine_pitch = 0.0
	in_stance = false
	view_progress = 0.0
	orbit_target = Vector3.ZERO
	orbit_target_target = Vector3.ZERO
	observation_distance = 1.0
	observation_distance_target = 1.0
	observation_yaw = 0.0
	orbit_pitch = 0.0
	_set_stance(false)
	preview_power = -1.0
	live_power = -1.0
	table_view.hide_prediction()
	_update_camera()
	status_label.text = HINTS[drill] if drill < HINTS.size() else custom_title
	if drill == 0:
		_begin_placement()
	table_view.show_balls(model.balls)
	_refresh_hud()
	_draw_aim()
	_update_rule_controls()

func _choose_drill(index: int) -> void :
	drill = index
	drill_select.select(index)
	_reset()

func _reset_action() -> void :
	if ending: return
	if online_active and not Online.is_host:
		return
	if not online_active and (next_by_r or waiting_offer or pending_offer) and not _finished() and not rules.foul_choice:
		_join_analysis()
		director.cancel()
		shot_in_progress = false
		concession.hide()
		pending_offer = false
		waiting_offer = true
		_answer_offer(true)
		return
	if mode == 0 and frame_counted and maxi(frame_wins.x, frame_wins.y) >= match_frames / 2 + 1:
		_open_menu()
		return
	_reset()
	if online_active and Online.is_host:
		_broadcast_state(true)

func _reverse_view():
	if charging or shot_in_progress or in_hand or _computer_turn() or _finished() or rules.foul_choice or chalk_busy or director.state != Director.State.DEFAULT or menu.visible or library.visible: return
	if not in_stance:
		forced_wide = false
		_set_stance(true)
		view_progress = 1.0
		stance_camera_blend = 1.0
	opposite = not opposite
	_update_camera()

func _toggle_wide():
	if not in_hand and not shot_in_progress and not _computer_turn() and in_stance:
		orbit_target = Vector3.ZERO
		orbit_target_target = Vector3.ZERO
		observation_distance = 1.0
		observation_distance_target = 1.0
		orbit_pitch = 0.0
	opposite = false
	if in_hand or shot_in_progress or _computer_turn() or rules.foul_choice or _finished():
		forced_wide = not forced_wide
		_update_camera()
	else:
		forced_wide = false
		_set_stance( not in_stance)
	_update_camera()

func _update_camera() -> void :
	if forced_wide or (opposite and in_stance and not shot_view):
		var sign_end: = 1.0 if forced_wide or camera_cue.x <= 0 else -1.0
		var eye_z: = Vector3(3.16 * sign_end, 3.62, 0.0) if forced_wide else Vector3(3.26 * sign_end, 2.56 + fine_pitch, 0.0)
		camera.global_transform = Transform3D(Basis.IDENTITY, eye_z).looking_at(Vector3(sign_end * 0.42, 0.0, 0.0))
		camera.fov = 59.0 if forced_wide else 56.0
		camera.set_cull_mask_value(2, forced_wide)
		return
	if in_hand and not _computer_turn():
		var eye_d: = Vector3(Table.BAULK_X - 0.14, 2.36, 0.65)
		var placement_view: = Transform3D(Basis.IDENTITY, eye_d).looking_at(Vector3(Table.BAULK_X + 0.12, 0.0, 0.0))
		var progress: = smoothstep(0.0, 1.0, stance_camera_blend)
		camera.global_transform = stance_camera_from.interpolate_with(placement_view, progress)
		camera.fov = lerpf(stance_fov_from, 37.0, progress)
		camera.set_cull_mask_value(2, false)
		return
	var viewport_size: = get_viewport().get_visible_rect().size
	var aspect: = viewport_size.x / maxf(viewport_size.y, 1.0)
	if shot_view:
		var anchor: = Vector2(shot_view_from.origin.x, shot_view_from.origin.z)
		var toward_layout: = anchor.direction_to(shot_focus)
		# 出杆后只做小幅、慢速的跟随：降低机位横移和镜头推进幅度，避免每杆都像切镜头。
		var drag: = ((shot_white_track - shot_initial_white) * 0.32).limit_length(0.7)
		drag -= toward_layout * maxf(0.0, drag.dot(toward_layout) - maxf(0.0, anchor.distance_to(shot_focus) - 0.62))
		var track_eye: = shot_view_from.origin + Vector3(drag.x, 0.09, drag.y)
		var gap: = shot_focus.distance_to(shot_white_track)
		var white_weight: = clampf(0.3 + gap * 0.09, 0.3, 0.55)
		var framing: = shot_focus.lerp(shot_white_track, white_weight)
		var eye_on_table: = Vector2(track_eye.x, track_eye.z)
		if framing.distance_squared_to(eye_on_table) < 0.31:
			framing = eye_on_table + eye_on_table.direction_to(shot_focus) * 0.56
		var track_pose: = Transform3D(Basis.IDENTITY, track_eye).looking_at(Vector3(framing.x, 0.027, framing.y))
		var track_blend: = smoothstep(0, 1, shot_view_blend)
		camera.global_transform = shot_view_from.interpolate_with(track_pose, track_blend)
		camera.fov = lerpf(shot_view_fov, maxf(shot_view_fov, 58.5), track_blend)
		camera.set_cull_mask_value(2, view_progress > 0.5)
		if not rebound_seen:
			return
		var end_side: = -1.0 if shot_view_from.origin.x < 0.0 else 1.0
		var playhead: = clampf(shot_view_blend, 0.0, 1.0)
		var shift: = clampf(shot_white_track.y * 0.34, -0.3, 0.3)
		var drift: = sin(playhead * PI * 0.8) * 0.12
		var eye: = Vector3(end_side * (2.9 - drift), 1.82 + drift + rebound_lift * 1.6, shift + end_side * drift)
		var center: = Vector3( - end_side * 0.15, 0.0, shift * 0.34)
		var layout: = Transform3D(Basis.IDENTITY, eye).looking_at(center)
		const LENS: = 56.0
		var frame_rect: = Vector2(Table.HALF_LENGTH + 0.15, Table.HALF_WIDTH + 0.12)
		var tangent: = tan(deg_to_rad(LENS * 0.5)) * 0.86
		var required: = 0.0
		var world_to_view: = layout.affine_inverse()
		for x in [ - frame_rect.x, frame_rect.x]:
			for z in [ - frame_rect.y, frame_rect.y]:
				var corner: = world_to_view * Vector3(x, 0.0, z)
				var depth: = maxf(absf(corner.x) / (tangent * aspect), absf(corner.y) / tangent)
				required = maxf(required, depth + corner.z)
		layout.origin += layout.basis.z * required
		camera.global_transform = camera.global_transform.interpolate_with(layout, rebound_lift)
		camera.fov = lerpf(camera.fov, LENS, rebound_lift)
		if return_to_cue > 0.0:
			var at: = Vector3(shot_white_track.x, 0, shot_white_track.y)
			var forward: = Vector3(aim.x, 0, aim.y)
			var follow: = Transform3D(Basis.IDENTITY, at - forward * 0.85 + Vector3.UP * 0.4).looking_at(at + forward * 0.65)
			camera.global_transform = camera.global_transform.interpolate_with(follow, smoothstep(0.0, 1.0, return_to_cue))
		camera.set_cull_mask_value(2, false)
		return
	var overview_eye: Vector3
	var overview_target: Vector3 = orbit_target
	var overview_fov: float = 50.0
	var overview_lamp: = true
	if broadcast_view:
		# 转播固定机位：默认斜侧高位（2026 决赛参考帧），可切换预设；鼠标拖动/滚轮仍在选定机位上环绕缩放。
		var presets: = Broadcast.fixed_presets()
		var preset: Dictionary = presets[clampi(broadcast_camera_index, 0, presets.size() - 1)]
		var base_target: Vector3 = preset.target
		var base_eye: Vector3 = preset.position
		overview_lamp = bool(preset.get("lamp_visible", true))
		var focus: = base_target + orbit_target.rotated(Vector3.UP, observation_yaw)
		overview_target = focus
		var offset: = (base_eye - base_target).rotated(Vector3.UP, observation_yaw)
		offset.y += orbit_pitch * 0.92
		overview_eye = overview_target + offset * observation_distance
		overview_eye.y = maxf(overview_eye.y, 0.28)
		overview_fov = Broadcast.fov_from_focal(float(preset.get("focal", 58.0))) * maxf(1.0, 1.6 / maxf(aspect, 0.01))
	else:
		overview_eye = Vector3(-3.62, 2.72 + orbit_pitch, 2.86).rotated(Vector3.UP, observation_yaw)
		overview_eye *= observation_distance * maxf(1.0, 1.46 / maxf(aspect, 0.01))
		overview_eye.y = maxf(0.33 - 0.25 * 0.95, overview_eye.y)
		overview_eye += orbit_target
	var overview: = Transform3D(Basis.IDENTITY, overview_eye).looking_at(overview_target)
	var cue: = Vector3(camera_cue.x, 0.0, camera_cue.y)
	var forward: = Vector3(aim.x, 0.0, aim.y)
	# 高架杆（后斯诺蜘蛛架）已取消。常规击球、低架杆与后斯诺统一保持击球线正后方的居中机位：
	# 参照 ShootersPool 的第一人称做法，后斯诺时不向左右偏移，只按抬高后的球杆高度抬高视点，
	# 并适当放宽视野、调整注视距离，让白球、后方障碍球、完整球杆与前方进球线同时清楚可见。
	var stance_back: = 0.90 if broadcast_view else 0.69
	var stance_height: = 0.44 if broadcast_view else 0.33
	var raise_ratio: = clampf(blocker_raise / BLOCKER_RAISE_REFERENCE, 0.0, 1.0)
	var stance_fov: = 45.0 if broadcast_view else 57.0
	var look_dist: = 0.77
	if broadcast_view:
		look_dist = lerpf(0.77, 0.90, raise_ratio)
		stance_fov = lerpf(45.0, 62.0, raise_ratio)
	else:
		look_dist = lerpf(0.77, 0.66, raise_ratio)
		stance_fov = lerpf(57.0, 65.0, raise_ratio)
	var eye_height: = stance_height + blocker_raise + fine_pitch * 0.95
	if table_view.has_cue_blocker and table_view.cue_eye_height > 0.0:
		# 方向键压低视线时也不能低于安全高度，否则抬高后的球杆会再次横穿镜头。
		eye_height = maxf(eye_height, table_view.cue_eye_height + BLOCKER_EYE_CLEARANCE)
	var eye: = cue - forward * stance_back + Vector3.UP * eye_height
	var stance: = Transform3D(Basis.IDENTITY, eye).looking_at(cue + forward * look_dist + Vector3.UP * (0.045 + fine_pitch * 0.1))
	var blend: = smoothstep(0.0, 1.0, view_progress)
	camera.fov = lerpf(overview_fov, stance_fov, blend)
	if camera_attributes:
		camera_attributes.dof_blur_far_distance = lerpf(7.4, 4.85, blend)
		camera_attributes.dof_blur_amount = 0.05
	var desired: = overview.interpolate_with(stance, blend)
	if stance_camera_blend < 1.0:
		camera.fov = lerpf(stance_fov_from, camera.fov, smoothstep(0.0, 1.0, stance_camera_blend))
	camera.global_transform = stance_camera_from.interpolate_with(desired, smoothstep(0.0, 1.0, stance_camera_blend)) if stance_camera_blend < 1.0 else desired
	camera.set_cull_mask_value(2, (view_progress < 0.05 and overview_lamp) or (view_progress > 0.98 and stance_camera_blend > 0.98))

func _smooth_observation_camera(delta: float) -> void :
	var changed: = false
	var weight: = 1.0 - exp( - delta * 7.0)
	if not is_equal_approx(observation_distance, observation_distance_target):
		observation_distance = lerpf(observation_distance, observation_distance_target, weight)
		if absf(observation_distance - observation_distance_target) < 0.0012:
			observation_distance = observation_distance_target
		changed = true
	if not orbit_target.is_equal_approx(orbit_target_target):
		orbit_target = orbit_target.lerp(orbit_target_target, weight)
		if orbit_target.distance_to(orbit_target_target) < 0.0012:
			orbit_target = orbit_target_target
		changed = true
	if changed:
		_update_camera()

func _set_stance(active: bool) -> void :
	if in_stance and not active and charging and not stroke_dragging:
		selected_power = charge
	if active and shot_view:
		stance_camera_from = camera.global_transform
		stance_fov_from = camera.fov
		stance_camera_blend = 0.0
		stance_blend_duration = STANCE_RETURN_TIME
		view_progress = 1.0
	if active:
		if not shot_view:
			stance_blend_duration = STANCE_ENTER_TIME
		shot_view = false
	else:
		shot_view = false
	in_stance = active
	view_button.text = "起身  W" if in_stance else "入位  W"
	if not active:
		_cancel_charge()
		_set_spin(false)
	_sync_pointer()

func _end_spin_edit() -> void :
	if spin_editing:
		spin_editing = false
		_sync_pointer()

func _notification(what: int) -> void :
	# 切出窗口/失焦时可能收不到 Alt 或鼠标左键的松开事件，必须主动清空加塞拖动状态，
	# 否则下一次按 Alt 时残留的拖动状态又会让击球点跟着鼠标跑。
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if alt_spin_held or alt_spin_dragging:
			alt_spin_held = false
			alt_spin_dragging = false
			if tip_control != null:
				tip_control.cancel_drag()
			_sync_pointer()

func _sync_pointer() -> void :
	if not is_inside_tree():
		return
	var capture: = not spin_open and not alt_spin_held and not settings_open and in_stance and not _computer_turn() and not _finished() and not in_hand and not rules.foul_choice and not menu.visible and not shot_in_progress and not chalk_busy
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE

func _set_spin(active: bool) -> void :
	if active and not in_stance: return
	spin_open = active
	spin_editing = active
	tip_panel.visible = active
	_sync_pointer()

func _update_spin_hud() -> void :
	if tip_panel == null:
		return
	if tip_button != null:
		tip_button.visible = false
	var can_show: = in_stance and view_progress >= 0.85 and stance_camera_blend >= 0.85 and not shot_in_progress and not in_hand and not menu.visible and not settings_open and not _computer_turn() and not rules.foul_choice and not _finished()
	tip_panel.visible = can_show and (alt_spin_held or alt_spin_dragging)
	if not tip_panel.visible and tip_control != null:
		tip_control.cancel_drag()
	if tip_panel.visible and gameplay_ui != null:
		tip_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
		tip_panel.offset_left = maxf(24.0, gameplay_ui.size.x - 296.0)
		tip_panel.offset_top = 112.0
		tip_panel.offset_right = maxf(280.0, gameplay_ui.size.x - 24.0)
		tip_panel.offset_bottom = 462.0

func _computer_turn() -> bool:
	if _finished():
		return false
	if online_active:
		return rules.player != my_seat
	return mode == 0 and drill == 0 and rules.player == 1

func _is_ai_turn() -> bool:
	return not online_active and mode == 0 and drill == 0 and rules.player == 1 and not _finished()

func _is_local_decision_turn() -> bool:
	if online_active:
		return rules.player == my_seat
	return rules.player == 0

func _finished() -> bool:
	if drill == 0:
		return rules.phase == Rules.Phase.COMPLETE
	return score == model.balls.size() - 1

func _unhandled_input(event: InputEvent) -> void :
	if chalk_busy: return
	if ending or pending_offer or waiting_offer: return
	if settings_open:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			_close_settings()
			get_viewport().set_input_as_handled()
		return
	if menu.visible or library.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		table_view.toggle_pocket_debug(model)
		return
	if director.previewing:
		if event is InputEventKey and event.pressed:
			director.cancel()
			library.debug_view.select(0)
		return
	if director.state != Director.State.DEFAULT or director.lock_left > 0:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if shot_in_progress or (_computer_turn() and ai_stage == 2):
			quick_shot = true
			if ai_stage == 2:
				shot_wait = minf(shot_wait, 0.12)
			_update_camera()
			return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_toggle_settings()
		get_viewport().set_input_as_handled()
		return
	if rules.foul_choice:
		if _is_local_decision_turn() and not decision_pending and event is InputEventKey and event.pressed and not event.echo:
			if event.physical_keycode == KEY_ENTER:
				_handle_foul(false)
			elif event.physical_keycode == KEY_F:
				_handle_foul(true, false)
			elif event.physical_keycode == KEY_G and rules.miss_available:
				_handle_miss()
		if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
			_toggle_settings()
			get_viewport().set_input_as_handled()
		return
	if in_hand:
		if event is InputEventMouseMotion:
			_update_placement(event.position)
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_update_placement(event.position)
			_confirm_placement()
		elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_ENTER:
			_confirm_placement()
		elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
			_open_settings()
		return
	var can_shoot: = in_stance and view_progress >= 0.85 and stance_camera_blend >= 0.85 and not shot_in_progress and not _finished() and not _computer_turn()
	if event is InputEventKey and (event.keycode == KEY_ALT or event.physical_keycode == KEY_ALT):
		if event.echo:
			return
		alt_spin_held = event.pressed and can_shoot and not charging
		alt_spin_dragging = false
		if tip_control != null:
			tip_control.cancel_drag()
		_sync_pointer()
		return
	if event is InputEventMouseMotion and alt_spin_dragging:
		# 拖动中必须同时满足：Alt 仍按住、左键仍按住、处于可击球状态。
		# 任一条件失效立即结束拖动，绝不因鼠标悬停或残留状态移动击球点。
		if not alt_spin_held or not can_shoot or (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			alt_spin_dragging = false
			if tip_control != null:
				tip_control.cancel_drag()
			_sync_pointer()
			return
		_drag_alt_cue_tip(event.position)
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and (alt_spin_held or event.alt_pressed) and can_shoot and not charging:
			alt_spin_held = true
			alt_spin_dragging = _point_is_on_cue_ball(event.position)
			if tip_control != null:
				tip_control.cancel_drag()
			if alt_spin_dragging:
				# 按下时只记录起点，不立刻把击球点吸到鼠标位置；真正拖动后按位移相对移动。
				alt_spin_start_mouse = event.position
				alt_spin_start_tip = tip
			_sync_pointer()
			return
		if not event.pressed and alt_spin_dragging:
			alt_spin_dragging = false
			if tip_control != null:
				tip_control.cancel_drag()
			_sync_pointer()
			return
	if event is InputEventKey and event.pressed:
		if event.echo:
			return
		if event.physical_keycode == KEY_T:
			_start_chalk()
			return
		if event.physical_keycode == KEY_SPACE and stroke_mode == 1:
			get_viewport().set_input_as_handled()
			if can_shoot and not charging:
				_fire_wheel_shot()
			return
		match event.physical_keycode:
			KEY_R:
				_reset_action()
			KEY_M:
				_toggle_music()
			KEY_W, KEY_V:
				if not _computer_turn() and not shot_in_progress:
					_set_stance( not in_stance)
			KEY_ESCAPE:
				if spin_open:
					_set_spin(false)
				else:
					_toggle_settings()
			KEY_Z:
				if can_shoot and not charging:
					_reverse_view()
			KEY_E:
				if can_shoot and not event.echo: _cycle_elevation()
			KEY_C:
				if can_shoot and not charging:
					tip_control.set_tip(Vector2.ZERO)
			KEY_TAB:
				if free_select.visible:
					var next: = (free_select.selected + 1) % free_select.item_count
					free_select.select(next)
					_nominate_free(next)
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
				if mode == 2:
					_choose_drill(int(event.physical_keycode - KEY_1))
	if shot_in_progress or _finished():
		return
	var remote_observing: bool = online_active and _computer_turn() and not in_hand and not rules.foul_choice and not ending
	if _computer_turn() and not remote_observing:
		return
	if not in_stance:
		if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			observation_yaw -= event.relative.x * 0.006
			orbit_pitch = clampf(orbit_pitch + event.relative.y * 0.014, -2.72, 5.0)
			_update_camera()
		elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var hit = _project_table(event.position, 0.0)
			if hit != null:
				# 只更新缩放目标，每帧在 _process 里平滑追踪，避免滚轮每格造成镜头突变。
				var zoom_factor: = 0.88 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 0.88
				var distance: = clampf(observation_distance_target * zoom_factor, 0.15, 1.6)
				orbit_target_target = hit + (orbit_target_target - hit) * (distance / maxf(observation_distance_target, 0.01))
				orbit_target_target = orbit_target_target.clamp(Vector3( - Table.HALF_LENGTH, 0, - Table.HALF_WIDTH), Vector3(Table.HALF_LENGTH, 0, Table.HALF_WIDTH))
				observation_distance_target = distance
		return
	if spin_open: return
	if event is InputEventMouseButton and event.pressed and stroke_mode == 1 and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if can_shoot and not charging:
			_adjust_wheel_power(1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseMotion and stroke_dragging and charging:
		_update_stroke(event)
		return
	if event is InputEventMouseMotion and not charging and not alt_spin_held and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
		if can_shoot and absf(event.relative.x) > 0.0:
			if spin_editing and absf(event.relative.x) < 2.0:
				return
			_end_spin_edit()
			var turn: float = (-1.0 if opposite else 1.0) * event.relative.x * AIM_RADIANS_PER_PIXEL * AimGeometry.aim_scale(model, aim)
			aim = aim.rotated(turn).normalized()
			_update_camera()
	if event is InputEventMouseButton and can_shoot:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if stroke_mode == 0 and event.pressed and not event.alt_pressed:
				_begin_stroke()
			elif stroke_mode == 0 and not event.pressed and stroke_dragging:
				_release_stroke()

func _begin_stroke() -> void :
	_end_spin_edit()
	charge = 0.0
	charging = true
	stroke_dragging = true
	stroke_had_backswing = false
	stroke_peak_speed = 0.0
	stroke_max_pull = 0.0
	stroke_forward_distance = 0.0
	stroke_forward_time = 0.0
	stroke_last_motion_time = Time.get_ticks_msec() / 1000.0

func _update_stroke(event: InputEventMouseMotion) -> void :
	var now: = Time.get_ticks_msec() / 1000.0
	var delta_time: = clampf(now - stroke_last_motion_time, 1.0 / 240.0, 0.1)
	stroke_last_motion_time = now
	var movement: = event.relative.y * _stroke_pull_per_pixel()
	if movement > 0.0:
		charge = clampf(charge + movement, 0.0, 1.0)
		stroke_max_pull = maxf(stroke_max_pull, charge)
		if charge >= 0.08:
			stroke_had_backswing = true
	elif movement < 0.0:
		var forward_speed: = -movement / delta_time
		stroke_peak_speed = maxf(stroke_peak_speed, forward_speed)
		if stroke_had_backswing:
			stroke_forward_distance += -movement
			stroke_forward_time += delta_time
		charge = maxf(0.0, charge + movement)
		if stroke_had_backswing and charge <= 0.025:
			_fire_stroke()

func _stroke_pull_per_pixel() -> float:
	var viewport_height: = maxf(get_viewport().get_visible_rect().size.y, 1.0)
	var display_scale: = maxf(viewport_height / 800.0, 1.0)
	return STROKE_PULL_PER_PIXEL / display_scale

func _release_stroke() -> void :
	if not charging:
		return
	if stroke_had_backswing and stroke_peak_speed >= STROKE_SPEED_REFERENCE * 0.32:
		_fire_stroke()
	else:
		_cancel_charge()
		_sync_pointer()

func _fire_stroke() -> void :
	if not stroke_had_backswing:
		_cancel_charge()
		return
	var average_speed: = stroke_forward_distance / maxf(stroke_forward_time, 1.0 / 60.0)
	if average_speed <= 0.01:
		average_speed = stroke_peak_speed
	var speed_ratio: = smoothstep(0.18, 1.0, clampf(average_speed / STROKE_SPEED_REFERENCE, 0.0, 1.0))
	var pull_power: = clampf(stroke_max_pull, 0.0, 1.0)
	var raw_power: = pull_power * lerpf(0.62, 1.04, speed_ratio)
	var power: = pow(clampf(raw_power, 0.035, 1.0), 1.28)
	selected_power = power
	charge = power
	if not _fire():
		_cancel_charge()

func _adjust_wheel_power(direction: float) -> void :
	if selected_power < 0.0:
		selected_power = PREVIEW_POWER
	selected_power = clampf(roundf((selected_power + direction * 0.02) * 100.0) / 100.0, 0.02, 1.0)
	live_power = -1.0
	preview_power = -1.0
	guide_idle = 0.0
	_sync_pointer()

func _fire_wheel_shot() -> void :
	if stroke_mode != 1 or charging or selected_power < 0.0:
		return
	charge = clampf(selected_power, 0.02, 1.0)
	if not _fire():
		_cancel_charge()

func _fire() -> bool:
	if in_hand or shot_in_progress or _computer_turn() or rules.foul_choice or _finished() or menu.visible or (online_lobby != null and online_lobby.visible):
		return false
	_end_spin_edit()
	alt_spin_held = false
	alt_spin_dragging = false
	_set_spin(false)
	human_aim = aim
	var speed: = _shot_speed(_display_power(charge))
	# 鼠标手势已经完成拉杆/推送，不能再插入电影镜头预演和切镜等待；
	# 否则物理出杆会比玩家的推送动作晚数百毫秒。AI 仍可使用 director。
	_launch(speed, tip, true)
	return true

func release_directed_shot() -> void :
	if ai_stage == 4 and director.state == Director.State.DEFAULT:

		ai_stage = 3
		shot_wait = AI_STROKE_TIME
		return
	ai_stage = 0
	_launch(directed_speed, directed_tip)

func _reset_tip_after_shot() -> void :
	# 每杆出杆后击球点自动回中，避免上一杆的加塞残留到下一杆。
	if tip == Vector2.ZERO:
		return
	tip = Vector2.ZERO
	if tip_button != null:
		tip_button.tip = tip
		tip_button.queue_redraw()

func _apply_guide_throw(contact: AimGeometry.Contact, speed: float) -> void :
	# 侧塞会让目标球偏转（throw）：实时进球扇形按实际偏转后的方向画，避免“线说能进、球却偏出去”。
	if contact == null or contact.ball < 0 or absf(tip.x) < 0.005:
		return
	if contact.object_direction.length_squared() < 0.5:
		return
	contact.object_direction = contact.object_direction.rotated(model.throw_deflection(speed, tip, contact.cut_angle))

func _launch(speed: float, offset: Vector2, responsive_camera: bool = false, from_network: bool = false) -> void :
	if ending: return
	if online_active and not from_network:
		Online.send_shot({cue = model.balls[0].location, aim = aim, speed = speed, tip = offset, elevation = model.elevation})
	if mode == 0 and drill == 0 and not online_active:
		stats.lock(model, rules, aim, speed, offset, shots == 0, opponent.selected if rules.player == 1 else null)
	_cancel_charge()
	if model.trace_contacts:
		model.contact_log.clear()
		var positions: = []
		for ball in model.balls:
			positions.append([ball.location.x, ball.location.y, ball.value, ball.sunk])
		trace_shot = {"balls": positions, "direction": aim, "speed": speed, "tip": offset}
	if drill == 0:
		rules.begin_shot(model)
	model.strike(aim, speed, offset)
	_reset_tip_after_shot()
	shot_in_progress = true
	quick_shot = responsive_camera or not cinematic
	shot_view = true
	shot_view_blend = 0.0
	shot_view_from = camera.global_transform
	rebound_seen = false
	rebound_lift = 0.0
	rebound_elapsed = 0.0
	rebound_hold_elapsed = 0.0
	rebound_top_elapsed = 0.0
	rebound_settled = false
	rebound_done = false
	shot_ball_active.clear()
	for ball in model.balls:
		shot_ball_active.append(not ball.sunk)
	return_to_cue = 0.0
	stable_time = 0.0
	shot_view_fov = camera.fov
	shot_white_track = model.balls[0].location
	shot_initial_white = shot_white_track
	var contact: = AimGeometry.first_contact(model, aim)
	shot_target = contact.ball
	var cluster: = _object_layout()
	shot_focus = contact.object_center.lerp(cluster, 0.42) if contact.ball > 0 else cluster
	var eye_on_table: = Vector2(camera.position.x, camera.position.z)
	if shot_focus.distance_squared_to(eye_on_table) < 0.13:
		shot_focus = eye_on_table + aim * 0.57
	sound.play_impact(MatchAudio.CUE, model.balls[0].location, speed)
	_sync_pointer()
	shots += 1
	scored_balls = score
	status_label.text = (rules.opponent_name + "已出杆") if _computer_turn() else "等待台面停稳…"
	_refresh_hud()
	_draw_aim()

func _start_chalk() -> void :
	if chalk_busy or chalk_rig == null:
		return
	if shot_in_progress or _finished() or _computer_turn() or in_hand or rules.foul_choice:
		return
	if menu.visible or settings_open or library.visible or director.previewing:
		return
	if director.state != Director.State.DEFAULT or director.lock_left > 0:
		return
	chalk_busy = true
	_cancel_charge()
	_set_spin(false)
	if table_view:
		table_view.show_aim(false, model.balls, aim, 0.0, false, Vector2.ZERO, false)
	if gameplay_ui:
		gameplay_ui.hide()
	status_label.visible = false
	var ball: = model.balls[0].location
	var back: = _object_layout().direction_to(ball)
	if back.length_squared() < 0.0001:
		back = - aim
	chalk_rig.open(Vector3(ball.x, 0.0, ball.y), back)
	if chalk_rig.cam:
		chalk_rig.cam.current = true
	_sync_pointer()

func _chalk_done() -> void :
	if not chalk_busy:
		return
	chalk_busy = false
	if table_view:
		table_view.set_tip_chalk(1.0)
	if camera:
		camera.current = true
	if gameplay_ui:
		gameplay_ui.show()
	_refresh_hud()
	_draw_aim()
	_sync_pointer()

func _cancel_charge() -> void :
	charging = false
	stroke_dragging = false
	stroke_had_backswing = false
	stroke_peak_speed = 0.0
	stroke_max_pull = 0.0
	stroke_forward_distance = 0.0
	stroke_forward_time = 0.0
	charge = 0.0

func _focus_lost() -> void :
	_cancel_charge()
	# 电脑回合或球还在滚动时切出窗口，只取消玩家输入，不能把 AI 的入位镜头/瞄准状态清掉，
	# 否则恢复窗口后 AI 可能停在半途的机位与状态里。
	if _computer_turn() or shot_in_progress or director.state != Director.State.DEFAULT:
		return
	_set_stance(false)

func _focus_returned() -> void :
	_sync_pointer()
	if not _is_ai_turn() or shot_in_progress or _finished() or rules.foul_choice or in_hand:
		return
	if menu.visible or settings_open or ending or waiting_offer or pending_offer:
		return
	# 窗口最小化期间主循环可能被系统节流，AI 的线程/镜头状态在恢复后可能停在旧阶段。
	# 回到窗口时只要 AI 还没真正出杆，就干净地重开这一回合的决策与镜头，保证一定有动作。
	_join_analysis()
	if director.state != Director.State.DEFAULT or director.previewing:
		director.cancel()
	ai_stage = 0
	ai_elapsed = 0.0
	shot_wait = 0.0
	ai_stroke = 0.0
	stance_camera_blend = 0.0
	status_label.text = "%s 正在重新思考这一杆…" % rules.opponent_name



const STROKE_MAP: = [
	Vector3(0.0, 0.055, 3.0), Vector3(0.05, 0.29, 6.0), Vector3(0.1, 0.69, 9.0), 
	Vector3(0.15, 1.23, 12.0), Vector3(0.2, 1.91, 12.5), Vector3(0.25, 2.48, 8.0), 
	Vector3(0.35, 2.99, 4.1), Vector3(0.58, 3.9, 4.3), 
	Vector3(0.8, 5.12, 6.0), Vector3(1.0, 7.35, 11.0)]

func _shot_speed(power: float) -> float:
	var p: = clampf(power, 0.0, 1.0)
	for i in range(1, STROKE_MAP.size()):
		var b: Vector3 = STROKE_MAP[i]
		if p > b.x: continue
		var a: Vector3 = STROKE_MAP[i - 1]
		var span: = b.x - a.x
		var t: float = clampf((p - a.x) / span, 0.0, 1.0)
		var speed: = lerpf(a.y, b.y, t * t * (3.0 - 2.0 * t)) + span * t * (1.0 - t) * ((1.0 - t) * a.z - t * b.z)
		return speed * max_shot_speed / 4.8
	return 7.35 * max_shot_speed / 4.8

func _process(delta: float) -> void :
	_update_spin_hud()
	_watch_status_message()
	if online_active and awaiting_online_state and not shot_in_progress and not pending_state.is_empty():
		var buffered: Dictionary = pending_state
		pending_state = {}
		_apply_online_state(buffered)
	if settings_open:
		return
	if ending:
		if not final_panel.shown and director.state == Director.State.DEFAULT and director.lock_left <= 0 and not director.previewing:
			gameplay_ui.hide()
			if online_active:
				var winner_name: String = online_host_name if rules.winner == 0 else online_guest_name
				final_panel.present(stats, frame_wins, match_frames, "网络对战", winner_name, online_host_name, online_guest_name)
			else:
				final_panel.present(stats, frame_wins, match_frames, "最终结果", "", "锤锤", rules.opponent_name)
		return
	if waiting_offer: return
	if pending_offer:
		if director.state == Director.State.DEFAULT and director.lock_left <= 0:
			pending_offer = false
			waiting_offer = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			concession.popup_centered(Vector2i(425, 170))
		return
	if chalk_busy:
		if chalk_rig and chalk_rig.cam:
			chalk_rig.cam.current = true
		return
	if menu.visible or library.visible:
		return
	if online_active:
		_update_online_cue_sync(delta)
	if director.previewing or director.state == Director.State.TRANSITION_IN:
		return
	if not _finished():
		match_time += delta
	if int(match_time) != displayed_second:
		_refresh_hud()
	if director.state == Director.State.DEFAULT and director.lock_left <= 0:
		_smooth_controls(delta)
	var next: = move_toward(view_progress, 1.0 if in_stance else 0.0, delta / CAMERA_TRANSITION)
	if next != view_progress:
		view_progress = next
		_update_camera()
	if _is_ai_turn() and not shot_in_progress and director.state == Director.State.DEFAULT:
		if rules.foul_choice:
			shot_wait -= delta
			if shot_wait <= 0.0:
				var snookered: bool = rules._snookered(model)
				var no_free: bool = rules.free_candidates(model).is_empty()
				if rules.miss_available and ((rules.miss_streak >= 2 and rules.miss_original_full) or (snookered and no_free)):
					# 对手从原球位连续未击中且面对满球机会时，继续让他重解；
					# 第二次 Miss 后再次要求重解会触发裁判警告，第三次再失手直接判负。
					_handle_miss()
				elif snookered and no_free:
					# 没有自由球可用的斯诺克，让犯规方从当前位置重打而不是自己解球。
					_handle_foul(true, false)
				else:
					_handle_foul(false)
		else:
			_play_computer(delta)
	if not shot_view:
		_smooth_observation_camera(delta)
	if shot_view:
		shot_view_blend = minf(1.0, shot_view_blend + delta / SHOT_TRACK_TIME)
		var white: = model.balls[0]
		if rebound_seen and not rebound_done:
			if not rebound_settled:
				# 先等所有球和落袋动画停稳，不在球还在滚动时提前抬镜。
				if not model.moving():
					rebound_settled = true
					rebound_hold_elapsed = 0.0
			elif rebound_hold_elapsed < REBOUND_HOLD_TIME:
				rebound_hold_elapsed = minf(rebound_hold_elapsed + delta, REBOUND_HOLD_TIME)
				rebound_lift = 0.0
			elif rebound_elapsed < REBOUND_RISE_TIME:
				rebound_elapsed = minf(rebound_elapsed + delta, REBOUND_RISE_TIME)
				var rise_t: = clampf(rebound_elapsed / REBOUND_RISE_TIME, 0.0, 1.0)
				rebound_lift = rise_t * rise_t * (3.0 - 2.0 * rise_t)
			else:
				rebound_lift = 1.0
				rebound_top_elapsed = minf(rebound_top_elapsed + delta, REBOUND_TOP_HOLD)
				if rebound_top_elapsed >= REBOUND_TOP_HOLD:
					rebound_done = true
		if not white.sunk:
			var lead: = (white.velocity * 0.085).limit_length(0.24)
			var track_point: = (white.location + lead).clamp(
				Vector2( - Table.HALF_LENGTH, - Table.HALF_WIDTH), 
				Vector2(Table.HALF_LENGTH, Table.HALF_WIDTH))
			shot_white_track = shot_white_track.lerp(track_point, 1.0 - exp( - delta * 6.5))
		var focus: = _object_layout()
		if model.first_contact > 0:
			shot_target = model.first_contact
		if shot_target > 0 and not model.balls[shot_target].sunk:
			focus = model.balls[shot_target].location.lerp(focus, 0.58)
		shot_focus = shot_focus.lerp(focus, 1.0 - exp( - delta * 5.0))
		_update_camera()
	elif not _computer_turn() and stance_camera_blend < 1.0:
		stance_camera_blend = minf(1.0, stance_camera_blend + delta / maxf(0.05, stance_blend_duration))
		_update_camera()
	elif not camera_cue.is_equal_approx(model.balls[0].location) and not model.balls[0].sunk:
		camera_cue = camera_cue.lerp(model.balls[0].location, 1.0 - exp( - delta * 11.0))
		_update_camera()
	if charging and not stroke_dragging:
		var elapsed: = (sqrt(0.16 + 2.4 * charge) - 0.4) / 1.2
		var progress: = minf(elapsed + delta / CHARGE_TIME, 1.0)
		charge = progress * (0.4 + 0.6 * progress)
	var online_observer: bool = online_active and _computer_turn() and not shot_in_progress and not in_hand and not rules.foul_choice and not _finished()
	var shown_power: = charge if charging else selected_power
	if online_observer:
		# 等待对手时，力度条改为实时显示对手的出杆力度，给观战方有用的信息。
		strength.value = remote_cue_power * 100.0 if remote_aim_active else 0.0
		power_value.text = ("%d%%" % roundi(remote_cue_power * 100.0)) if remote_aim_active else "—"
	else:
		strength.value = maxf(0.0, _display_power(shown_power)) * 100.0
		power_value.text = "%d%%" % roundi(strength.value) if shown_power >= 0.0 else "—"
	if strength_title != null:
		strength_title.text = "对手出杆力度" if online_observer else "拉杆 / 出杆力度"
	var online_waiting: bool = online_active and not shot_in_progress and not _finished() and (in_hand or _computer_turn())
	status_label.visible = _finished() or rules.foul_choice or online_waiting or ( not shot_in_progress and rules.free_available and not _computer_turn())
	if tip_seconds > 0:
		tip_seconds = maxf(0.0, tip_seconds - delta)
		if not rules.foul_choice and not _finished():
			status_label.text = "您已超分"
			status_label.visible = true
	controls_label.visible = online_observer or (not _computer_turn() and not shot_in_progress and (in_hand or (in_stance and not rules.foul_choice)))
	if online_observer:
		controls_label.text = "按住左键拖动旋转视角 · 滚轮缩放"
	elif in_hand:
		controls_label.text = "在 D 区选球位 · 左键或 Enter 确认"
	elif stroke_dragging:
		controls_label.text = "向后拉杆蓄势，再向前平滑推送出杆" if charge < 0.10 else "向前推送！推送速度决定出杆力度"
	elif stroke_mode == 1:
		controls_label.text = "左右移动瞄准 · 滚轮调力度 · 空格出杆"
	else:
		controls_label.text = "左右移动瞄准 · 按住左键向后拉杆，再向前推送出杆"
	_update_preview(delta)
	_draw_aim()

func _object_layout() -> Vector2:
	var center: = Vector2.ZERO
	var count: = 0
	for i in range(1, model.balls.size()):
		var ball: = model.balls[i]
		if not ball.sunk:
			center += ball.location
			count += 1
	return center / count if count > 0 else Vector2.ZERO

func _smooth_controls(delta: float) -> void :
	if spin_open or not get_window().has_focus() or shot_in_progress or rules.foul_choice or in_hand or _computer_turn():
		return
	if not in_stance: return
	if charging:
		return
	var horizontal: = int(Input.is_physical_key_pressed(KEY_RIGHT)) - int(Input.is_physical_key_pressed(KEY_LEFT))
	var vertical: = int(Input.is_physical_key_pressed(KEY_UP)) - int(Input.is_physical_key_pressed(KEY_DOWN))
	if horizontal != 0 or vertical != 0:
		_end_spin_edit()
	var yaw_step: = horizontal * delta * 0.055
	pitch_target = clampf(pitch_target + vertical * delta * 0.23, -0.25, 0.24)
	var old_pitch: = fine_pitch
	fine_pitch = lerpf(fine_pitch, pitch_target, 1.0 - exp( - delta * 13.0))
	if absf(yaw_step) > 2e-06:
		aim = aim.rotated(yaw_step * AimGeometry.aim_scale(model, aim)).normalized()
	if absf(yaw_step) > 2e-06 or not is_equal_approx(old_pitch, fine_pitch):
		_update_camera()

var guide_idle: = 0.0
func _update_preview(_delta: float) -> void :
	if shot_in_progress or _finished() or _computer_turn() or in_hand or rules.foul_choice:
		return
	var power: = _guide_power()
	var guide_speed: = _shot_speed(power)
	var origin: = model.balls[0].location
	if aim != preview_aim or tip != preview_tip or power != preview_power or origin != preview_origin:
		preview_aim = aim
		preview_power = power
		preview_tip = tip
		preview_origin = origin
		preview.start(model, aim, guide_speed, tip)
		guide_idle = 0.0
		# 架杆预览需要 live_in/live_hit，即使关闭回球线也必须刷新，不能沿用旧路径。
		if show_cue_path or model.elevation > 0.0:
			var trail: = preview.live_path()
			if show_cue_path:
				table_view.show_moving_path(trail)
		if model.elevation > 0.0:
			if preview.live_in.size() >= 2:
				table_view.show_incoming(preview.live_in, Table.BALL_RADIUS if preview.live_hit.ball >= 0 else 0.0)
				_apply_guide_throw(preview.live_hit, guide_speed)
				table_view.show_pot_guide(preview.live_hit, INF, power, guide_speed)
			else:
				# 预览刚重启时 live_in 只有起点：先用直线瞄准带兜底，绝不把白线清空。
				var cue: = model.balls[0].location
				var rail: = AimGeometry.rail_distance(cue, aim)
				var shape: = AimGeometry.first_contact(model, aim)
				if shape.distance > rail + 0.012:
					shape.ball = -1
				shape.cut_angle = absf(aim.angle_to(shape.object_direction))
				_apply_guide_throw(shape, guide_speed)
				table_view.show_live_guide(cue, aim, minf(shape.distance, rail), Table.BALL_RADIUS if shape.ball >= 0 else 0.0)
				table_view.show_pot_guide(shape, INF, power, guide_speed)
		return
	if not preview.complete or guide_idle < 0.095:
		guide_idle += _delta
		if not preview.complete: preview.advance(2600)

		if not preview.complete or guide_idle < 0.095:
			return
		guide_idle = 1.0
		if model.elevation > 0.0 and preview.incoming.size() >= 2:
			table_view.show_incoming(preview.incoming, Table.BALL_RADIUS if preview.contact_index > 0 else 0.0)
		if show_cue_path:
			table_view.show_prediction(preview)
		if model.elevation > 0.0 and preview.contact_index > 0 and preview.object_path.size() > 1 and preview.impact_line != Vector2.ZERO:
			var shape: = AimGeometry.Contact.new()
			shape.ball = preview.contact_index
			shape.object_center = preview.initial_positions[shape.ball]
			shape.cue_center = preview.contact_position
			shape.distance = origin.distance_to(shape.cue_center)
			shape.object_direction = preview.impact_line
			var approach: = aim
			if model.elevation > 0.0 and preview.incoming.size() > 1: approach = preview.incoming[-2].direction_to(preview.incoming[-1])
			shape.cut_angle = absf(approach.angle_to(shape.cue_center.direction_to(shape.object_center)))
			var limit: = INF
			var bounce: = -1
			for k in range(1, preview.object_path.size()):
				var leg: = preview.object_path[k] - preview.object_path[k - 1]
				if leg.length() > 0.0001 and leg.normalized().dot(shape.object_direction) < 0.994:
					bounce = k
					limit = shape.object_center.distance_to(preview.object_path[k - 1])
					break
			if bounce < 0 and preview.complete and not preview.table.balls[shape.ball].sunk:
				limit = minf(limit, shape.object_center.distance_to(preview.object_path[-1]))
			table_view.show_pot_guide(shape, limit, power, guide_speed)
		elif model.elevation > 0.0:
			table_view.show_pot_guide(AimGeometry.Contact.new())
	elif show_cue_path and not table_view.cue_line.visible:
		table_view.show_prediction(preview)

func _display_power(raw: float) -> float:
	return roundi(clampf(raw, 0.0, 1.0) * 100.0) / 100.0

func _guide_power() -> float:
	if charging:
		return _display_power(charge)
	return _display_power(selected_power) if selected_power >= 0.0 else PREVIEW_POWER

func _update_live_guide(power: float = 0.6) -> void :
	if not show_aim_guide:
		table_view.hide_aim_guides()
		return
	if model.elevation > 0.0:
		return
	var cue: = model.balls[0].location
	var shown_power: = _display_power(power)
	# 每帧都重绘瞄准带，避免架杆切回平杆、菜单开关或预览覆盖后留下空白表面导致瞄准线消失。
	live_cue = cue
	live_aim = aim
	live_tip = tip
	live_power = shown_power
	var rail_distance: = AimGeometry.rail_distance(cue, aim)
	var shape: = AimGeometry.first_contact(model, aim)
	if shape.distance > rail_distance + 0.012:
		shape.ball = -1
	shape.cut_angle = absf(aim.angle_to(shape.object_direction))
	_apply_guide_throw(shape, _shot_speed(shown_power))
	table_view.show_pot_guide(shape, INF, shown_power, _shot_speed(shown_power))
	table_view.show_live_guide(cue, aim, minf(shape.distance, rail_distance), Table.BALL_RADIUS if shape.ball >= 0 else 0.0)

var analyst: = Thread.new()
var stop_analysis: = false

func _join_analysis():
	stop_analysis = true
	if analyst.is_started(): analyst.wait_to_finish()
	stop_analysis = false

func _exit_tree():
	_join_analysis()

func _search_shots(planner: Opponent, snapshot: Table, rule_copy: Rules):
	if retry_goal > 0 and planner.failed_lines.size() + 1 >= retry_goal:
		if planner.certify(snapshot, rule_copy, func(): return stop_analysis): return
	# 给 AI 足够的时间完整比较“进攻走位”和“回球防守”两类方案；
	# 简单好球会在同时评估过几组攻防后提前定案，只有复杂球型才会多想一会儿。
	var started: = Time.get_ticks_msec()
	var deadline: = started + 2200
	var early_check: = started + 620
	while not planner.ready and not stop_analysis:
		var now: = Time.get_ticks_msec()
		if now >= early_check and planner.evaluated_pots >= 2 and planner.evaluated_safeties >= 2 and planner.best_result >= 13.5:
			planner.ready = true
			break
		if now >= deadline and planner.best_result > -1.0:
			planner.ready = true
			break
		if now >= deadline + 900 and planner.index >= 3:
			planner.ready = true
			break
		planner.advance(snapshot, rule_copy)

func _play_computer(delta: float) -> void :
	if ai_stage == 0:
		if in_hand:
			if shots == 0:
				opponent.choose_opening_position(model, difficulty)
			else:
				opponent.choose_in_hand(model, rules)
			in_hand = false
			camera_cue = model.balls[0].location
			table_view.show_d_placement(false, Vector2.ZERO, false)
			table_view.show_balls(model.balls)
		if rules.free_available:
			opponent.nominate_free(model, rules)
		opponent.begin(model, rules, _shot_speed(1.0), false, difficulty, shots == 0)
		status_label.text = "%s · %s风格 正在思考走位与防守…" % [rules.opponent_name, opponent.style_display_name()]
		ai_elapsed = 0.0
		ai_stage = 1
	ai_elapsed += delta
	if ai_stage == 2:
		stance_camera_blend = minf(1.0, stance_camera_blend + delta / (0.2 if quick_shot or not cinematic else maxf(0.85, stance_blend_duration)))
		_update_camera()
	if ai_stage == 1:
		if not analyst.is_started() and not opponent.ready:
			var snapshot: = Table.new()
			snapshot.rolling_deceleration = model.rolling_deceleration
			snapshot.cushion_restitution = model.cushion_restitution
			snapshot.ball_restitution = model.ball_restitution
			for b in model.balls:
				var copy: = Table.Ball.new(b.location, b.value)
				copy.sunk = b.sunk
				snapshot.balls.append(copy)
			var rule_copy: = Rules.new()
			rule_copy.phase = rules.phase
			rule_copy.clearance_value = rules.clearance_value
			rule_copy.nominated = rules.nominated
			rule_copy.declared_colour = rules.declared_colour
			rule_copy.reds_left = rules.reds_left
			rule_copy.current_break = rules.current_break
			rule_copy.player = rules.player
			rule_copy.score = rules.score
			rule_copy.computer_score = rules.computer_score
			rule_copy.free_available = rules.free_available
			rule_copy.winner = rules.winner
			if analyst.start(_search_shots.bind(opponent, snapshot, rule_copy)) != OK:
				opponent.advance(model, rules)
		if analyst.is_started():
			if analyst.is_alive(): return
			analyst.wait_to_finish()
		if opponent.ready:
			var actual: = opponent.execution_direction()
			_elevate(opponent.selected.elevation)
			_point_computer_camera(actual)
			var difficult: = not opponent.selected_scores or opponent.selected.merit < 9.5
			shot_wait = 0.23 if quick_shot or not cinematic else maxf(0.48, (0.91 if difficult else 0.68) - ai_elapsed)
			ai_stage = 2
			ai_stroke = 0.0
	elif ai_stage == 2:
		shot_wait -= delta
		if shot_wait <= 0.0 and stance_camera_blend >= 0.999:
			directed_speed = opponent.selected.speed
			directed_tip = opponent.selected.tip
			stance_camera_blend = 1.0
			_update_camera()
			if opponent.selected_scores and director.begin(aim, directed_speed, directed_tip):
				ai_stage = 4
			else:
				ai_stage = 3
				shot_wait = AI_STROKE_TIME
	elif ai_stage == 3:
		shot_wait = maxf(0.0, shot_wait - delta)
		ai_stroke = pow(1.0 - shot_wait / AI_STROKE_TIME, 2.0)
		if shot_wait <= 0.0:
			ai_stage = 0
			_launch(directed_speed, directed_tip)

func sync_ai_stroke(progress: float):
	if ai_stage != 4: return
	ai_stroke = progress * progress
	_draw_aim()

func _point_computer_camera(direction: Vector2) -> void :
	aim = direction
	camera_cue = model.balls[0].location
	_set_stance(true)
	stance_camera_from = camera.global_transform
	stance_fov_from = camera.fov
	stance_camera_blend = 0.0
	view_progress = 1.0

func _physics_process(delta: float) -> void :
	if menu.visible or settings_open or not shot_in_progress:
		return
	var white: = model.balls[0]
	model.step(delta)
	if not rebound_seen and not forced_wide and director.state == Director.State.DEFAULT:
		# 只有球真正完全落袋（sunk，而不是刚接触袋口）才进入落袋镜头；
		# 随后先停稳、再缓慢升到高位俯视，避免球还在袋口时就急促抬镜。
		for i in range(model.balls.size()):
			if i < shot_ball_active.size() and shot_ball_active[i] and model.balls[i].sunk:
				rebound_seen = true
				rebound_elapsed = 0.0
				rebound_hold_elapsed = 0.0
				rebound_top_elapsed = 0.0
				rebound_lift = 0.0
				rebound_settled = not model.moving()
				rebound_done = false
				break
	for impact in model.impacts:
		sound.play_impact(int(impact.w), Vector2(impact.x, impact.y), impact.z)
	if drill != 0:
		score = 0
		for i in range(1, model.balls.size()):
			if model.balls[i].sunk:
				score += 1
	table_view.show_balls(model.balls)
	_refresh_hud()
	if not model.moving() and (quick_shot or shot_view_blend >= 0.65) and (not rebound_seen or rebound_done):
		_finish_shot()

func _finish_shot() -> void :
	forced_wide = false
	opposite = false
	shot_in_progress = false
	quick_shot = false
	_elevate(0.0)
	tip_control.set_tip(Vector2.ZERO)
	spin_open = false
	spin_editing = false
	tip_panel.hide()
	if online_active and not Online.is_host:
		# 客机只负责把球滚到停稳；最终比分、球权、球位以房主下发的权威状态为准。
		awaiting_online_state = true
		status_label.text = "等待对手同步本杆结果…"
		status_label.visible = true
		table_view.show_balls(model.balls)
		_refresh_hud()
		_update_rule_controls()
		_update_camera()
		_sync_pointer()
		_draw_aim()
		if not pending_state.is_empty():
			var buffered: Dictionary = pending_state
			pending_state = {}
			_apply_online_state(buffered)
		return
	if drill == 0:
		var run_before: = rules.current_break
		var before: = rules.player
		var penalty_before: = rules.penalty
		if before == 0: opponent.failed_lines.clear()
		var fallen: = stats.drops(model, rules)
		var was_over: = rules.beyond()
		status_label.text = rules.finish_shot(model, mode == 0, true)
		if mode == 0 and not _finished():
			var step_points: = rules.clearance_value if rules.phase == Rules.Phase.CLEARANCE else (7 if rules.phase == Rules.Phase.COLOUR else 1)
			scoreboard.margin(rules.score - rules.computer_score, _remaining(), was_over, step_points)
		if before == 0 or not rules.last_foul:
			retry_goal = 0
			opponent.failed_lines.clear()
		scoreboard.record_pots(model, fallen, rules.last_points > 0 and not rules.last_foul, run_before)
		if mode == 0: stats.settle(rules, fallen)
		if not _finished(): sound.reward(model, rules, run_before, fallen)
		if rules.last_foul: sound.announce_foul(rules.penalty - penalty_before)
		if rules.last_foul and rules.last_miss: sound.announce_miss()
		var voice_id: = 0 if before == 0 else opponent.profile + 1
		if _finished():
			if mode == 0: _commit_frame()
			else: _frame_call()
		elif rules.last_points > 0 and not rules.last_foul:
			sound.report(voice_id, rules.current_break, false)
		elif run_before > 0:
			sound.report(voice_id, run_before, true)
		_check_offer()
		if not online_active and mode == 0 and before == 1 and rules.player == 0:
			opponent.previous_trap = not rules.last_foul and rules._snookered(model)
			aim = human_aim
		if rules.foul_choice:
			shot_wait = 0.12
			_set_stance(false)
		elif model.balls[0].sunk and not _finished():
			_begin_placement()
		elif _finished():
			_set_stance(false)
			if mode == 0:
				var winner: = "玩家" if rules.winner == 0 else rules.opponent_name
				var match_over: = maxi(frame_wins.x, frame_wins.y) >= match_frames / 2 + 1
				status_label.text = "%s赢得%s · %d:%d" % [winner, "比赛" if match_over else "本局", frame_wins.x, frame_wins.y]
		table_view.show_balls(model.balls)
		_refresh_hud()
	elif _finished():
		status_label.text = "练习完成，按 R 重摆，或切换球型。"
	elif model.balls[0].sunk:
		_begin_placement()
	elif score > scored_balls:
		status_label.text = "红球入袋，继续瞄准下一颗。"
	else:
		status_label.text = "台面已停稳，可以继续出杆。"
	if _finished(): next_by_r = false
	if online_active and _computer_turn() and not rules.foul_choice and not in_hand and not _finished():
		_set_stance(false)
		status_label.text = "等待 %s 出杆…" % rules.opponent_name
		_update_camera()
	if not online_active and not pending_offer and _computer_turn() and not rules.foul_choice:
		_play_computer(0.0)
	elif not _computer_turn() and not rules.foul_choice and not in_hand and not _finished():
		_prepare_human_stance()
	preview_power = -1.0
	live_power = -1.0
	table_view.hide_prediction()
	_update_camera()
	_update_rule_controls()
	if online_active and Online.is_host:
		_broadcast_state()
	_sync_pointer()

func _prepare_human_stance() -> void :
	var white: = model.balls[0].location
	var target: = _object_layout()
	var best: = INF
	var best_index: = -1
	for i in range(1, model.balls.size()):
		var ball: = model.balls[i]
		if ball.sunk or (drill == 0 and not rules.can_hit_index(model, i)):
			continue
		var line: = white.direction_to(ball.location)
		var distance: = white.distance_to(ball.location)
		var covered: = AimGeometry.first_contact(model, line).ball != i
		var rank: = distance + (2.0 if covered else 0.0)
		if rank < best:
			best = rank
			target = ball.location
			best_index = i
	var direction: = white.direction_to(target)
	if best_index >= 0:
		direction = _clear_aim_direction(white, target, best_index, direction)
	if direction.length_squared() > 0.0:
		aim = direction
	human_aim = aim
	stance_camera_from = camera.global_transform
	stance_fov_from = camera.fov
	stance_camera_blend = 0.0
	camera_cue = white
	view_progress = 1.0
	_set_stance(true)

func _clear_aim_direction(white: Vector2, target: Vector2, target_index: int, base: Vector2) -> Vector2:
	if base.length_squared() < 0.0001:
		return base
	var first: = AimGeometry.first_contact(model, base).ball
	if _aim_ball_is_legal(first, target_index):
		return base
	# 初始自动瞄准如果被其他球挡住（例如开球时蓝球挡在红球前面），
	# 绕目标微调一个小角度去切目标球群的边缘，避免第一杆还没动就直接犯规。
	for step in [0.008, -0.008, 0.016, -0.016, 0.025, -0.025, 0.035, -0.035, 0.05, -0.05, 0.07, -0.07]:
		var candidate: = base.rotated(step)
		var hit: = AimGeometry.first_contact(model, candidate).ball
		if _aim_ball_is_legal(hit, target_index):
			return candidate
	return base

func _aim_ball_is_legal(ball_index: int, fallback_index: int) -> bool:
	if ball_index <= 0:
		return false
	if drill == 0:
		return rules.can_hit_index(model, ball_index)
	return ball_index == fallback_index or model.balls[ball_index].value > 0

func _draw_aim() -> void :
	var single_ai_show: bool = not online_active and _computer_turn() and ai_stage >= 2
	var remote_show: bool = online_active and _computer_turn() and remote_aim_active
	var show: = ( not _computer_turn() or single_ai_show or remote_show) and not menu.visible and not settings_open and not shot_in_progress and not _finished() and not in_hand and not rules.foul_choice
	if show and drill == 0 and rules.phase == Rules.Phase.COLOUR:
		var value: int = rules.declared_colour if rules.declared_colour >= 2 else 0
		if value < 2 and rules.nominated < 0:
			var first: = AimGeometry.first_contact(model, aim).ball
			value = model.balls[first].value if first >= Rules.FIRST_COLOUR else 0
		if scoreboard.target != value:
			scoreboard.target = value
			scoreboard.queue_redraw()
	if show and not _computer_turn():
		_update_live_guide(_guide_power())
	# 同步当前击球机位参数；后斯诺时露出抬高后的球杆，镜头保持居中并随球杆高度抬高视点。
	table_view.stance_back = 0.90 if broadcast_view else 0.69
	var previous_slope: = table_view.cue_slope
	var shown_cue_power: = clampf(selected_power, 0.0, 1.0) if stroke_mode == 1 and not charging else charge
	var shown_tip: Vector2 = tip
	var shown_in_stance: bool = in_stance
	var shown_guides: bool = not _computer_turn() and show_aim_guide
	var shown_stroke: float = -1.0
	if single_ai_show:
		shown_tip = opponent.selected.tip if opponent.selected != null else Vector2.ZERO
		shown_stroke = ai_stroke
	elif remote_show:
		# 对手回合只露出对手的实体球杆和瞄准方向，不显示本地辅助线或自动瞄准带。
		shown_in_stance = true
		shown_guides = false
		shown_tip = remote_cue_tip
		shown_cue_power = remote_cue_power
	table_view.show_aim(show, model.balls, aim, shown_cue_power, shown_in_stance, shown_tip, shown_guides, shown_stroke)

	var previous_raise: = blocker_raise
	var stance_h: = 0.44 if broadcast_view else 0.33
	var raise_target: = 0.0
	if shown_in_stance and table_view.has_cue_blocker:
		raise_target = clampf(table_view.cue_eye_height + BLOCKER_EYE_CLEARANCE - stance_h, 0.0, 0.60)
	if stance_camera_blend < 1.0:
		blocker_raise = raise_target
	else:
		var raise_delta: = get_process_delta_time()
		blocker_raise = lerpf(blocker_raise, raise_target, 1.0 - exp( - raise_delta * 11.0))
		if absf(blocker_raise - raise_target) < 0.0005:
			blocker_raise = raise_target
	var raise_changed: bool = not is_equal_approx(previous_raise, blocker_raise)
	if (not is_equal_approx(previous_slope, table_view.cue_slope) or raise_changed) and (in_stance or remote_show) and not shot_view:
		_update_camera()

func _begin_placement() -> void :
	if shot_view:
		stance_camera_from = camera.global_transform
		stance_fov_from = camera.fov
		stance_camera_blend = 0.0
		stance_blend_duration = STANCE_RETURN_TIME
		shot_view = false
	in_hand = true
	placement = Vector2(Table.BAULK_X - 0.115, 0.08)
	_set_stance(false)
	_update_camera()
	table_view.show_d_placement( not _computer_turn(), placement, model.valid_cue_position(placement))
	if not _computer_turn():
		status_label.text = "白球在手：在 D 区选择空位后确认。"

func _project_table(screen_point: Vector2, height: float) -> Variant:
	return Plane(Vector3.UP, height).intersects_ray(camera.project_ray_origin(screen_point), camera.project_ray_normal(screen_point))

func _update_placement(screen_point: Vector2) -> void :
	if _computer_turn(): return
	var hit = _project_table(screen_point, Table.BALL_RADIUS)
	if hit != null:
		placement = Vector2(hit.x, hit.z)
		table_view.show_d_placement(true, placement, model.valid_cue_position(placement))

func _confirm_placement() -> void :
	forced_wide = false
	if not in_hand or _computer_turn() or not model.valid_cue_position(placement):
		status_label.text = "请选择 D 区线内且没有重叠的位置。"
		return
	model.place_ball(0, placement)
	shot_view = false
	in_hand = false
	camera_cue = placement
	table_view.show_d_placement(false, placement, false)
	table_view.show_balls(model.balls)
	status_label.text = "白球已就位。"
	_prepare_human_stance()
	preview_power = -1.0
	live_power = -1.0
	_update_camera()
	_update_rule_controls()
	if online_active:
		Online.send_cue_placed(placement)

func _handle_miss() -> void :
	_handle_foul(true, true)

func _handle_retry() -> void :
	_handle_foul(true, false)

func _handle_foul(replay: bool, restore: = false) -> void :
	if online_active:
		if not Online.is_host:
			if decision_pending:
				return
			decision_pending = true
			Online.send_foul_choice(replay, restore)
			status_label.text = "已提交选择，等待对手确认…"
			status_label.visible = true
			_update_rule_controls()
			_sync_pointer()
			return
		_apply_foul_choice(replay, restore)
		_broadcast_state()
		return
	_apply_foul_choice(replay, restore)

func _apply_foul_choice(replay: bool, restore: = false) -> void :
	var reset_layout: = replay and (rules.player == 0 or restore)
	if not rules.choose_after_foul(model, replay, restore):
		return
	if rules.free_available:
		sound.announce_free_ball()
	if reset_layout:
		if _is_ai_turn() and opponent.selected != null:
			if retry_goal == 0:

				var roll: = randf()
				var skill: = clampi(difficulty, 0, 2)
				retry_goal = 2 if roll < [0.18, 0.42, 0.66][skill] else (3 if roll < [0.52, 0.82, 0.95][skill] else 4)
			opponent.failed_lines.append(aim.normalized())
			if opponent.failed_lines.size() > 12: opponent.failed_lines.pop_front()
		in_hand = false
		camera_cue = model.balls[0].location
		table_view.show_d_placement(false, Vector2.ZERO, false)
		table_view.hide_prediction()
		table_view.show_balls(model.balls)
		preview_power = -1.0
		live_power = -1.0
		_refresh_hud()
	if rules.free_available:
		status_label.text = "判自由球。可指定一颗球，或直接打本球。"
	elif rules.decision_note != "":
		status_label.text = rules.decision_note + "  " + rules.turn_text()
	else:
		status_label.text = rules.turn_text()
	if model.balls[0].sunk:
		_begin_placement()
	_check_offer()
	if _is_ai_turn():
		if not pending_offer: _play_computer(0.0)
	elif not _computer_turn() and not in_hand and not _finished():
		_prepare_human_stance()
	elif online_active and _computer_turn() and not rules.foul_choice and not in_hand:
		_set_stance(false)
		status_label.text = "等待 %s 出杆…" % rules.opponent_name
		_update_camera()
	_update_rule_controls()
	_sync_pointer()

func _nominate_free(index: int) -> void :
	if not free_select.visible or index < 0 or index >= free_select.item_count:
		return
	var chosen: = free_select.get_item_id(index) - 1
	var on_value: = -1
	if rules.phase == Rules.Phase.COLOUR and on_select != null and on_select.visible and on_select.selected >= 0:
		var picked: = on_select.get_item_id(on_select.selected)
		if picked >= 2:
			on_value = picked
			rules.declare_colour(on_value)
	if rules.nominate(model, chosen):
		_announce_free_choice(chosen)
		_refresh_hud()
		call_deferred("_update_rule_controls")
		if online_active:
			if Online.is_host:
				_broadcast_state()
			else:
				Online.send_nominate(chosen, on_value)

func _announce_free_choice(chosen: int) -> void :
	if chosen >= 0 and chosen < model.balls.size():
		var text: = "已指定 %s 为自由球" % _ball_label(model.balls[chosen].value)
		if rules.phase == Rules.Phase.COLOUR and rules.declared_colour >= 2:
			text += "（按%s计）" % Rules.COLOUR_NAMES[rules.declared_colour - 2]
		status_label.text = text + "。"
	elif rules.phase == Rules.Phase.COLOUR and rules.declared_colour >= 2:
		status_label.text = "本球按%s计（%d 分）。" % [Rules.COLOUR_NAMES[rules.declared_colour - 2], rules.declared_colour]
	else:
		status_label.text = "使用本球。"

func _on_on_colour_selected(index: int) -> void :
	if rules.phase != Rules.Phase.COLOUR or not rules.free_available:
		return
	if index < 0 or index >= on_select.item_count:
		return
	var value: = on_select.get_item_id(index)
	var sync_value: = -1
	if value >= 2 and rules.declare_colour(value):
		sync_value = value
		status_label.text = "本球声明为%s；可指定一颗自由球，或不指定直接打本球。" % Rules.COLOUR_NAMES[value - 2]
	else:
		rules.declared_colour = -1
		rules.nominated = -1
		status_label.text = "本球可任选一颗彩球；可指定自由球。"
	_refresh_hud()
	call_deferred("_update_rule_controls")
	if online_active:
		if Online.is_host:
			_broadcast_state()
		else:
			Online.send_nominate(rules.nominated, sync_value)

func _free_label(value: int) -> String :
	var name_text: = _ball_label(value)
	if rules.phase == Rules.Phase.RED:
		return "指定 %s（按红球 1 分）" % name_text
	if rules.phase == Rules.Phase.COLOUR and rules.declared_colour >= 2:
		return "指定 %s（按%s %d 分）" % [name_text, Rules.COLOUR_NAMES[rules.declared_colour - 2], rules.declared_colour]
	if rules.phase == Rules.Phase.CLEARANCE:
		return "指定 %s（按%s %d 分）" % [name_text, _ball_label(rules.clearance_value), rules.clearance_value]
	return "指定 %s" % name_text

func _ball_label(value: int) -> String:
	return "红球" if value == 1 else Rules.COLOUR_NAMES[value - 2]

func _update_rule_controls() -> void :
	var can_choose: = mode == 0 and rules.foul_choice and _is_local_decision_turn() and not decision_pending
	decision_panel.visible = can_choose
	replay_button.visible = can_choose
	restore_button.visible = can_choose and rules.miss_available
	restore_button.disabled = not rules.miss_available
	free_select.visible = mode == 0 and _is_local_decision_turn() and rules.free_available and not in_hand and not shot_in_progress and not rules.foul_choice and not decision_pending
	if on_select != null:
		on_select.visible = free_select.visible and rules.phase == Rules.Phase.COLOUR
	if free_select.visible:
		free_select.clear()
		free_select.add_item("不指定自由球（打本球）", 0)
		for i in rules.free_candidates(model):
			free_select.add_item(_free_label(model.balls[i].value), i + 1)
			if rules.nominated == i:
				free_select.select(free_select.item_count - 1)
	if on_select != null and on_select.visible:
		on_select.clear()
		on_select.add_item("本球色：自动（首碰彩球）", 0)
		for value in range(7, 1, -1):
			if rules.available_colours(model).has(value):
				on_select.add_item("本球色：%s（%d 分）" % [Rules.COLOUR_NAMES[value - 2], value], value)
		if rules.declared_colour >= 2:
			for k in range(on_select.item_count):
				if on_select.get_item_id(k) == rules.declared_colour:
					on_select.select(k)
					break
		else:
			on_select.select(0)

func _refresh_hud() -> void :
	displayed_second = int(match_time)
	scoreboard.update_scores(rules.score if drill == 0 else score, rules.computer_score, rules.player if drill == 0 else 0, mode == 0 and drill == 0, displayed_second, _finished())
	reset_button.disabled = ending or (online_active and not Online.is_host)
	reset_button.text = "下一局  R" if next_by_r else "重摆  R"
	if mode == 0:
		scoreboard.frame_text = "%d   (%d)   %d" % [frame_wins.x, match_frames, frame_wins.y]
		if frame_counted:
			reset_button.text = "再赛  R" if maxi(frame_wins.x, frame_wins.y) >= match_frames / 2 + 1 else "下一局  R"
		if online_active and not Online.is_host:
			reset_button.text = "等待房主开始下一局"
	if drill == 0:
		var ball: = 1
		if rules.phase == Rules.Phase.RED: ball = 1
		elif rules.phase == Rules.Phase.CLEARANCE: ball = rules.clearance_value
		elif rules.phase == Rules.Phase.COLOUR:
			if rules.declared_colour >= 2:
				ball = rules.declared_colour
			else:
				var idx: = shot_target if shot_in_progress else AimGeometry.first_contact(model, aim).ball
				ball = model.balls[idx].value if idx >= Rules.FIRST_COLOUR else 0
		scoreboard.state(-1 if _finished() else ball, shots, rules.current_break, rules.current_break + _remaining())
		score_label.text = rules.target_label()
	else:
		scoreboard.state(-1, 0, 0, 0)
		score_label.text = "进球  %d / %d      杆数  %d" % [score, model.balls.size() - 1, shots]

func _watch_status_message() -> void :
	if status_label == null:
		return
	var text_now: = status_label.text
	if text_now == _status_seen:
		return
	_status_seen = text_now
	var tint: = IVORY
	if text_now.contains("判负") or text_now.contains("犯规") or text_now.contains("Miss") or text_now.contains("miss") or text_now.contains("警告"):
		tint = UI.WARN
	elif text_now.contains("自由球") or text_now.contains("超分"):
		tint = UI.CYAN
	status_label.add_theme_color_override("font_color", tint)
	if _status_tween != null and _status_tween.is_valid():
		_status_tween.kill()
	if status_label.visible:
		status_label.modulate.a = 0.0
		_status_tween = create_tween()
		_status_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_status_tween.tween_property(status_label, "modulate:a", 1.0, UI.T_PANEL)

func _build_focus_overlay(parent: Control) -> void :
	var overlay: = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader: = Shader.new()
	shader.code = """
shader_type canvas_item;

void fragment() {
	float top = 1.0 - smoothstep(0.10, 0.76, UV.y);
	vec2 q = (UV - vec2(0.5, 0.58)) / vec2(0.96, 0.78);
	float edge = smoothstep(0.88, 1.34, length(q));
	float alpha = clamp(max(top * 0.20, edge * 0.08), 0.0, 0.22);
	COLOR = vec4(0.014, 0.009, 0.005, alpha);
}
"""
	var material: = ShaderMaterial.new()
	material.shader = shader
	overlay.material = material
	parent.add_child(overlay)

func _build_hud() -> void :
	var canvas: = CanvasLayer.new()
	add_child(canvas)
	var screen: = Control.new()
	gameplay_ui = screen
	canvas.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_focus_overlay(screen)

	var header: = _hud_panel(screen, false, 56)
	var heading: = HBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_theme_constant_override("separation", 10)
	header.add_child(heading)
	var brand_cn: = _label(heading, "露西德", 15, UI.GOLD)
	brand_cn.add_theme_font_override("font", UI.sans(650))
	brand_cn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var brand_en: = _label(heading, "LUCID", 11, UI.DIM)
	brand_en.add_theme_font_override("font", UI.mono(700))
	brand_en.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var brand_divider: = ColorRect.new()
	brand_divider.color = Color("#ffffff2b")
	brand_divider.custom_minimum_size = Vector2(1, 16)
	brand_divider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brand_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_child(brand_divider)
	status_label = _label(heading, "", 17, IVORY)
	status_label.add_theme_font_override("font", UI.sans(600))
	status_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status_label.hide()

	var buttons: = HBoxContainer.new()
	buttons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 8)
	header.add_child(buttons)
	drill_select = OptionButton.new()
	drill_select.focus_mode = Control.FOCUS_NONE
	drill_select.custom_minimum_size = Vector2(154, 40)
	UI.style_option(drill_select, "hud", 15, 40)
	for drill_name in DRILLS:
		drill_select.add_item(drill_name)
	drill_select.item_selected.connect(_choose_drill)
	buttons.add_child(drill_select)
	free_select = OptionButton.new()
	free_select.focus_mode = Control.FOCUS_NONE
	UI.style_option(free_select, "hud", 15, 40)
	free_select.item_selected.connect(_nominate_free)
	buttons.add_child(free_select)
	on_select = OptionButton.new()
	on_select.focus_mode = Control.FOCUS_NONE
	UI.style_option(on_select, "hud", 15, 40)
	on_select.custom_minimum_size = Vector2(218, 40)
	on_select.item_selected.connect(_on_on_colour_selected)
	on_select.visible = false
	buttons.add_child(on_select)
	settings_button = _button(buttons, "设置  ESC", _toggle_settings, "hud")

	var footer: = _hud_panel(screen, true, 40)
	var meters: = VBoxContainer.new()
	meters.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meters.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meters.add_theme_constant_override("separation", 8)
	footer.add_child(meters)
	controls_label = _label(meters, "", 15, MUTED)
	score_label = _label(footer, "", 15, GOLD)
	score_label.add_theme_font_override("font", UI.sans(600))
	score_label.custom_minimum_size.x = 275
	var spacer: = Control.new()
	spacer.custom_minimum_size.x = 78
	footer.add_child(spacer)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_build_tip_panel(screen)
	_build_power_meter(screen)
	scoreboard = Scoreboard.new()
	screen.add_child(scoreboard)
	scoreboard.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	scoreboard.offset_left = 0
	scoreboard.offset_right = 0
	scoreboard.offset_top = -81
	scoreboard.offset_bottom = -37
	var version_label: Label = _label(screen, "v" + str(ProjectSettings.get_setting("application/config/version", "5.0.0")), 11, Color("#9d947d"))
	version_label.name = "VersionLabel"
	version_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	version_label.offset_left = -90
	version_label.offset_top = -25
	version_label.offset_right = -16
	version_label.offset_bottom = -7
	var decision: = PanelContainer.new()
	decision_panel = decision
	screen.add_child(decision)
	decision.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	decision.offset_left = -300
	decision.offset_right = 300
	decision.offset_top = -208
	decision.offset_bottom = -146
	var decision_style: = UI.flat(Color("#0b1d28f2"), Color("#c9a86a66"), 12, 1, 12.0, 8.0)
	decision_style.shadow_color = Color("#00000059")
	decision_style.shadow_size = 14
	decision_style.shadow_offset = Vector2(0, 4)
	decision.add_theme_stylebox_override("panel", decision_style)
	var rule_panel: = HBoxContainer.new()
	rule_panel.alignment = BoxContainer.ALIGNMENT_CENTER
	rule_panel.add_theme_constant_override("separation", 10)
	decision.add_child(rule_panel)
	var accept_button: = _button(rule_panel, "接手  Enter", func() -> void : _handle_foul(false), "primary")
	accept_button.custom_minimum_size.x = 132
	replay_button = _button(rule_panel, "让对手重打  F", _handle_retry)
	replay_button.custom_minimum_size.x = 152
	restore_button = _button(rule_panel, "复位重解  G", _handle_miss)
	restore_button.custom_minimum_size.x = 132
	_build_settings_panel(screen)
	menu = MainMenu.new()
	canvas.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.start_game.connect(_start_mode)
	menu.music_toggle_requested.connect(_toggle_music)

func _build_settings_panel(screen: Control) -> void :
	settings_panel = Control.new()
	settings_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	screen.add_child(settings_panel)

	var dim: = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.008, 0.02, 0.03, 0.7)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	settings_panel.add_child(dim)

	var center: = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settings_panel.add_child(center)

	var panel: = PanelContainer.new()
	panel.custom_minimum_size = Vector2(840, 0)
	panel.add_theme_stylebox_override("panel", UI.panel(Color("#0b1d28f4"), Color("#c9a86a55"), 18))
	center.add_child(panel)

	var column: = VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)

	var head: = HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	column.add_child(head)
	var title_box: = VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	head.add_child(title_box)
	var title_label: = _label(title_box, "设置 / 暂停", 26, UI.IVORY)
	title_label.add_theme_font_override("font", UI.sans(700))
	_label(title_box, "比赛已暂停  ·  修改立即生效", 13, UI.MUTED)
	var esc_hint: = HBoxContainer.new()
	esc_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	esc_hint.add_theme_constant_override("separation", 6)
	head.add_child(esc_hint)
	var esc_text: = _label(esc_hint, "关闭并继续", 13, UI.MUTED)
	esc_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	esc_hint.add_child(UI.make_keycap("ESC"))

	var rule_line: = ColorRect.new()
	rule_line.color = Color("#c9a86a33")
	rule_line.custom_minimum_size.y = 1
	rule_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(rule_line)

	var columns: = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	column.add_child(columns)
	var left: = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	columns.add_child(left)
	var right: = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	columns.add_child(right)

	# 画面与运镜
	var view_group: = _settings_group(left, "画面与运镜")
	view_button = _settings_action_row(view_group, "入位  W", func() -> void : _run_settings_action(_toggle_wide))
	reverse_button = _settings_action_row(view_group, "对侧  Z", func() -> void : _run_settings_action(_reverse_view))
	camera_mode_button = UI.make_toggle_row("慢速运镜", cinematic, _toggle_camera_mode, "开：电影感慢速走位 · 关：快速切换")
	view_group.add_child(camera_mode_button)
	broadcast_button = UI.make_toggle_row("转播画面", broadcast_view, _toggle_broadcast, "自动切换的电视转播机位")
	view_group.add_child(broadcast_button)
	var camera_row: = HBoxContainer.new()
	camera_row.add_theme_constant_override("separation", 10)
	camera_row.custom_minimum_size.y = 44
	view_group.add_child(camera_row)
	var camera_label: = _label(camera_row, "固定机位", 15, UI.IVORY)
	camera_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	camera_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	broadcast_camera_option = OptionButton.new()
	for preset in Broadcast.fixed_presets():
		broadcast_camera_option.add_item(str(preset.name))
	UI.style_option(broadcast_camera_option, "hud", 14, 40)
	broadcast_camera_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	broadcast_camera_option.item_selected.connect(_select_broadcast_camera)
	camera_row.add_child(broadcast_camera_option)

	# 辅助线
	var line_group: = _settings_group(left, "辅助线")
	aim_guide_button = UI.make_toggle_row("瞄准线", show_aim_guide, _toggle_aim_guide, "白球去向与碰撞辅助线")
	line_group.add_child(aim_guide_button)
	cue_path_button = UI.make_toggle_row("回球线", show_cue_path, _toggle_cue_path, "击球后的预测走位路线")
	line_group.add_child(cue_path_button)

	# 出杆与操作
	var stroke_group: = _settings_group(right, "出杆与操作")
	var stroke_row: = HBoxContainer.new()
	stroke_row.add_theme_constant_override("separation", 10)
	stroke_row.custom_minimum_size.y = 46
	stroke_group.add_child(stroke_row)
	var stroke_label: = _label(stroke_row, "出杆方式", 15, UI.IVORY)
	stroke_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stroke_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stroke_mode_button = UI.make_segmented(["鼠标推送", "滚轮 + 空格"], stroke_mode, _set_stroke_mode)
	stroke_mode_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stroke_row.add_child(stroke_mode_button)
	_settings_action_row(stroke_group, "键位说明", _open_rules_from_settings)

	# 声音与其他
	var other_group: = _settings_group(right, "声音与其他")
	music_button = UI.make_toggle_row("音乐", sound.music_enabled, _toggle_music, "大厅与对局背景音乐")
	other_group.add_child(music_button)
	reset_button = _settings_action_row(other_group, "重摆  R", func() -> void : _run_settings_action(_reset_action))
	_settings_action_row(other_group, "返回主菜单", func() -> void : _run_settings_action(_open_menu))

	var resume: = UI.make_button("继续比赛", "primary", 17, 46)
	resume.pressed.connect(_close_settings)
	column.add_child(resume)
	settings_panel.hide()

func _settings_group(parent: Control, title: String) -> VBoxContainer:
	if parent.get_child_count() > 0:
		var gap: = Control.new()
		gap.custom_minimum_size.y = 6
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(gap)
	var group: = VBoxContainer.new()
	group.add_theme_constant_override("separation", 6)
	parent.add_child(group)
	var head: = HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	group.add_child(head)
	var accent: = ColorRect.new()
	accent.color = UI.GOLD
	accent.custom_minimum_size = Vector2(3, 13)
	accent.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(accent)
	var label: = _label(head, title, 13, UI.GOLD)
	label.add_theme_font_override("font", UI.sans(650))
	var rows: = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	group.add_child(rows)
	return rows

func _settings_action_row(parent: Control, text: String, callback: Callable) -> Button:
	var button: = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(callback)
	UI.decorate_row(button, 15, 44.0)
	parent.add_child(button)
	return button

func _run_settings_action(action: Callable) -> void :
	_close_settings()
	action.call()

func _open_rules_from_settings() -> void :
	_close_settings()
	_open_menu()
	menu.show_rules(true)

func _toggle_settings() -> void :
	if settings_open:
		_close_settings()
	else:
		_open_settings()

func _open_settings() -> void :
	if ending or menu.visible or library.visible or chalk_busy:
		return
	_cancel_charge()
	alt_spin_held = false
	alt_spin_dragging = false
	settings_open = true
	if settings_panel:
		settings_panel.show()
	_sync_pointer()

func _close_settings() -> void :
	settings_open = false
	if settings_panel:
		settings_panel.hide()
	_sync_pointer()

func _toggle_camera_mode() -> void :
	cinematic = not cinematic
	if camera_mode_button != null:
		camera_mode_button.set_on(cinematic)
	if not cinematic:
		quick_shot = true

func _toggle_music() -> void :
	sound.set_music_enabled( not sound.music_enabled)
	if music_button != null:
		music_button.set_on(sound.music_enabled)
	if menu != null and menu.music_button != null:
		menu.music_button.text = "音乐 开" if sound.music_enabled else "音乐 关"

func _set_stroke_mode(index: int) -> void :
	stroke_mode = clampi(index, 0, 1)
	if stroke_mode_button != null:
		stroke_mode_button.set_selected(stroke_mode)
	library.store_value("view", "stroke_mode", stroke_mode)
	_cancel_charge()
	alt_spin_held = false
	alt_spin_dragging = false
	live_power = -1.0
	preview_power = -1.0
	live_cue = Vector2.INF
	guide_idle = 0.0
	selected_power = PREVIEW_POWER if stroke_mode == 1 else -1.0
	_sync_pointer()

func _toggle_stroke_mode() -> void :
	_set_stroke_mode(1 - stroke_mode)

func _toggle_aim_guide() -> void :
	show_aim_guide = not show_aim_guide
	if aim_guide_button != null:
		aim_guide_button.set_on(show_aim_guide)
	library.store_value("view", "aim_guide", show_aim_guide)
	table_view.set_aim_assist_enabled(show_aim_guide)
	if show_aim_guide:
		live_cue = Vector2.INF
		preview_power = -1.0
	else:
		table_view.hide_aim_guides()

func _toggle_cue_path() -> void :
	show_cue_path = not show_cue_path
	if cue_path_button != null:
		cue_path_button.set_on(show_cue_path)
	library.store_value("view", "cue_path", show_cue_path)
	if show_cue_path:
		preview_power = -1.0
		live_cue = Vector2.INF
		guide_idle = 0.0
	else:
		table_view.hide_prediction()

func _load_cue_path_setting() -> void :
	show_cue_path = bool(library.data.get_value("view", "cue_path", true))
	show_aim_guide = bool(library.data.get_value("view", "aim_guide", true))
	stroke_mode = clampi(int(library.data.get_value("view", "stroke_mode", 0)), 0, 1)
	if cue_path_button != null:
		cue_path_button.set_on(show_cue_path)
	if aim_guide_button != null:
		aim_guide_button.set_on(show_aim_guide)
	if stroke_mode_button != null:
		stroke_mode_button.set_selected(stroke_mode)
	if table_view:
		table_view.set_aim_assist_enabled(show_aim_guide)
		if not show_cue_path:
			table_view.hide_prediction()
		if not show_aim_guide:
			table_view.hide_aim_guides()

func _load_broadcast_setting() -> void :
	broadcast_view = bool(library.data.get_value("view", "broadcast", true))
	broadcast_camera_index = clampi(int(library.data.get_value("view", "broadcast_camera", 0)), 0, Broadcast.fixed_presets().size() - 1)
	if broadcast_button != null:
		broadcast_button.set_on(broadcast_view)
	if broadcast_camera_option != null:
		broadcast_camera_option.select(broadcast_camera_index)

func _toggle_broadcast() -> void :
	broadcast_view = not broadcast_view
	if broadcast_button != null:
		broadcast_button.set_on(broadcast_view)
	library.store_value("view", "broadcast", broadcast_view)
	_update_camera()

func _select_broadcast_camera(index: int) -> void :
	broadcast_camera_index = clampi(index, 0, Broadcast.fixed_presets().size() - 1)
	if broadcast_camera_option != null:
		broadcast_camera_option.select(broadcast_camera_index)
	observation_yaw = 0.0
	observation_distance = 1.0
	observation_distance_target = 1.0
	orbit_pitch = 0.0
	orbit_target = Vector3.ZERO
	orbit_target_target = Vector3.ZERO
	library.store_value("view", "broadcast_camera", broadcast_camera_index)
	_update_camera()

func _use_layout(title: String, points: Array[Vector2], values: Array[int]) -> void :
	custom_points.assign(points)
	custom_values.assign(values)
	custom_title = title if not title.is_empty() else "个人球型"
	if drill_select.item_count == DRILLS.size():
		drill_select.add_item(custom_title)
	else:
		drill_select.set_item_text(DRILLS.size(), custom_title)
	_choose_drill(DRILLS.size())

func _debug_view(index: int) -> void :
	if index == 0: return
	library.hide()
	if index == 3:
		table_view.toggle_pocket_debug(model)
	else:
		director.debug_preview(index)
	library.debug_view.select(0)

func _build_power_meter(screen: Control) -> void :
	var panel: = PanelContainer.new()
	screen.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.offset_left = 27
	panel.offset_right = 337
	panel.offset_top = -202
	panel.offset_bottom = -140
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UI.glass(12, 14.0, 8.0))
	var column: = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	var header: = HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(header)
	strength_title = _label(header, "拉杆 / 出杆力度", 13, UI.MUTED)
	strength_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	power_value = _label(header, "—", 16, UI.GOLD)
	power_value.add_theme_font_override("font", UI.mono(700))
	power_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	strength = UI.PowerMeter.new()
	strength.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(strength)

func _build_tip_panel(screen: Control) -> void :
	tip_button = SpinIcon.new()
	tip_button.focus_mode = Control.FOCUS_NONE
	tip_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for state in ["normal", "hover", "pressed", "focus"]:
		tip_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	screen.add_child(tip_button)
	tip_button.tooltip_text = "击球点 / 加塞"
	tip_button.custom_minimum_size = Vector2(90, 90)
	tip_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tip_button.offset_left = -133
	tip_button.offset_right = -27
	tip_button.offset_top = 70
	tip_button.offset_bottom = 160
	tip_panel = PanelContainer.new()
	screen.add_child(tip_panel)
	tip_panel.hide()
	tip_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tip_panel.offset_left = -290
	tip_panel.offset_right = -27
	tip_panel.offset_top = 126
	tip_panel.offset_bottom = 430
	var background: = UI.glass(12, 16.0, 10.0)
	tip_panel.add_theme_stylebox_override("panel", background)
	var column: = VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	tip_panel.add_child(column)
	var tip_title: = _label(column, "击球点 / 加塞", 15, UI.IVORY)
	tip_title.add_theme_font_override("font", UI.sans(650))
	tip_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip_label = _label(column, "中杆", 15, GOLD)
	tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip_control = CueTip.new()
	tip_control.changed.connect(_tip_changed)
	column.add_child(tip_control)
	elevation_button = _button(column, "扎杆 E   ·   关", _cycle_elevation)
	_label(column, "Alt + 左键拖动白球选点", 13, MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tip_hint: = _label(column, "也可拖动圆盘 · C 回中", 13, MUTED)
	tip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _tip_changed(offset: Vector2) -> void :
	tip = offset
	var vertical: = "高杆" if tip.y > 0.04 else ("低杆" if tip.y < -0.04 else "中杆")
	var horizontal: = "左塞" if tip.x < -0.04 else ("右塞" if tip.x > 0.04 else "")
	tip_label.text = vertical if horizontal.is_empty() else "%s · %s" % [vertical, horizontal]
	if tip_button != null:
		tip_button.tip = tip
		tip_button.queue_redraw()

func _cue_ball_world_center() -> Vector3:
	var white: = model.balls[0].location
	return Vector3(white.x, Table.BALL_RADIUS, white.y)

func _cue_ball_screen_radius() -> float:
	if camera == null:
		return 0.0
	var center3: = _cue_ball_world_center()
	var center_screen: = camera.unproject_position(center3)
	var edge_screen: = camera.unproject_position(center3 + camera.global_transform.basis.x * Table.BALL_RADIUS)
	return center_screen.distance_to(edge_screen)

func _point_is_on_cue_ball(screen_position: Vector2) -> bool:
	if camera == null:
		return false
	var radius: = _cue_ball_screen_radius()
	if radius <= 1.0:
		return false
	return screen_position.distance_to(camera.unproject_position(_cue_ball_world_center())) <= radius * 1.12

func _drag_alt_cue_tip(screen_position: Vector2) -> void :
	if camera == null or tip_control == null or not alt_spin_held or not alt_spin_dragging:
		return
	var radius: = maxf(_cue_ball_screen_radius(), 1.0)
	var displacement: = (screen_position - alt_spin_start_mouse) / radius
	tip_control.set_tip(Vector2(alt_spin_start_tip.x + displacement.x, alt_spin_start_tip.y - displacement.y))

func _hud_panel(parent: Control, bottom: bool, height: int) -> HBoxContainer:
	var panel: = PanelContainer.new()
	parent.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE if bottom else Control.PRESET_TOP_WIDE)
	panel.offset_left = 27
	panel.offset_right = -27
	if bottom:
		panel.offset_bottom = -89
		panel.offset_top = -89 - height
	else:
		panel.offset_top = 16
		panel.offset_bottom = 16 + height
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UI.glass(14, 14.0, 8.0))
	var row: = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 18)
	panel.add_child(row)
	return row

func _label(parent: Control, text: String, size: int, color: Color) -> Label:
	var label: = Label.new()
	label.text = text
	label.add_theme_font_override("font", UI.sans(550))
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("#0b1418cc"))
	label.add_theme_constant_override("outline_size", 3)
	parent.add_child(label)
	return label

func _button(parent: Control, title: String, callback: Callable, kind: String = "secondary") -> Button:
	var button: = UI.make_button(title, kind, 15, 40.0)
	button.custom_minimum_size.x = 94
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _style_button(button: Control) -> void :
	UI.apply_button(button, "hud", 15)

func _style(fill: Color, border: Color, radius: int) -> StyleBoxFlat:
	return UI.flat(fill, border, radius, 1, 18.0, 8.0)
