## 免费联机管理器：Epic Online Services（EOS）大厅 + P2P/中继。
## 朋友端不需要注册任何账号；启动时使用 EOS 设备 ID 匿名登录。
## 房间由玩家电脑临时主持（2 人房间），不需要任何自购服务器。
extends Node

signal state_changed
signal room_created(code: String)
signal room_joined
signal peer_joined(peer_name: String)
signal peer_left(peer_name: String)
signal room_closed(message: String)
signal match_started(payload: Dictionary)
signal action_received(kind: String, payload: Dictionary)

enum Phase { IDLE, HOSTING, GUEST_WAITING, IN_MATCH }

const GAME_ID: String = "lucid_snooker"
const PROTOCOL_VERSION: int = 2
const BUCKET: String = "lucid_snooker_v1"
const HOST_DEFAULT_NAME: String = "锤锤"
const GUEST_DEFAULT_NAME: String = "球友"

var phase: int = Phase.IDLE
var is_host: bool = false
var in_room: bool = false
var in_match: bool = false
var busy: bool = false
var room_code: String = ""
var local_name: String = HOST_DEFAULT_NAME
var host_name: String = HOST_DEFAULT_NAME
var guest_name: String = ""
var status_text: String = ""
var last_error: String = ""
var use_eos: bool = false

var _leaving: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _guest_peer_id: int = 2

func _ready() -> void:
	_rng.randomize()
	use_eos = HMultiplayer.transport == HMultiplayer.Transport.EOS
	HMultiplayer.peer_joined.connect(_on_peer_joined)
	HMultiplayer.peer_left.connect(_on_peer_left)
	HMultiplayer.ended.connect(_on_ended)

func _reset_state() -> void:
	phase = Phase.IDLE
	is_host = false
	in_room = false
	in_match = false
	busy = false
	room_code = ""
	guest_name = ""
	host_name = HOST_DEFAULT_NAME
	status_text = ""
	_leaving = false

func is_in_room() -> bool:
	return in_room or HMultiplayer.is_active()

func opponent_name() -> String:
	if is_host:
		return guest_name if guest_name != "" else GUEST_DEFAULT_NAME
	return host_name if host_name != "" else HOST_DEFAULT_NAME

func sanitize_name(raw: String, fallback: String = GUEST_DEFAULT_NAME) -> String:
	var text: String = raw.strip_edges().replace("\n", " ").replace("\r", " ").replace("\t", " ")
	while text.contains("  "):
		text = text.replace("  ", " ")
	if text.length() > 10:
		text = text.substr(0, 10)
	if text == "":
		text = fallback
	return text

func _credentials_ready() -> bool:
	var creds: HCredentials = HCredentials.from_project_settings()
	return creds.product_id != "" and creds.sandbox_id != "" and creds.deployment_id != "" and creds.client_id != "" and creds.client_secret != ""

func _ensure_login_async(display_name: String) -> bool:
	local_name = sanitize_name(display_name, HOST_DEFAULT_NAME if is_host else GUEST_DEFAULT_NAME)
	HMultiplayer.display_name = local_name
	if not use_eos:
		return true
	if HAuth.is_logged_in():
		return true
	if not HPlatform.is_ready():
		if not _credentials_ready():
			last_error = "联机服务尚未配置，请使用已配置联机凭证的版本。"
			return false
		if not await HPlatform.setup_eos_async():
			last_error = "联机服务初始化失败：%s" % EOS.result_str(HPlatform.last_result)
			return false
	if not await HAuth.login_anonymous_async(local_name):
		last_error = "联机登录失败：%s" % EOS.result_str(HAuth.last_result)
		return false
	return HAuth.is_logged_in()

func _new_room_code() -> String:
	return "%06d" % _rng.randi_range(100000, 999999)

func _host_settings(code: String) -> Dictionary:
	return {
		max_players = 2,
		bucket_id = BUCKET,
		attributes = {
			game = GAME_ID,
			room_code = code,
			ver = PROTOCOL_VERSION,
		},
	}

func _lobby_attr(lobby: HLobby, key: String, fallback: Variant = null) -> Variant:
	if lobby == null:
		return fallback
	return lobby.get_attribute_value(key, fallback)

func _search_rooms_async(code: String) -> Array[HLobby]:
	if not use_eos:
		return []
	return await HLobbies.search_by_attribute_async([
		{key = EOS.Lobby.SEARCH_BUCKET_ID, value = BUCKET, comparison = EOS.ComparisonOp.Equal},
		{game = GAME_ID, room_code = code},
	])

func _code_in_use_async(code: String) -> bool:
	if not use_eos:
		return false
	var found: Array[HLobby] = await _search_rooms_async(code)
	for lobby: HLobby in found:
		if lobby != null and int(_lobby_attr(lobby, "ver", 0)) == PROTOCOL_VERSION:
			return true
	return false

func create_room_async(display_name: String = HOST_DEFAULT_NAME) -> bool:
	if busy or HMultiplayer.is_active():
		last_error = "已经在房间中。"
		return false
	busy = true
	is_host = true
	phase = Phase.HOSTING
	last_error = ""
	status_text = "正在创建房间…"
	state_changed.emit()
	if not await _ensure_login_async(display_name):
		_reset_state()
		status_text = last_error
		state_changed.emit()
		room_closed.emit(last_error)
		return false
	HMultiplayer.display_name = local_name
	host_name = local_name
	guest_name = ""
	room_code = ""
	var ok: bool = false
	var tries: int = 6 if use_eos else 1
	for attempt in range(tries):
		var code: String = _new_room_code()
		if use_eos and await _code_in_use_async(code):
			continue
		room_code = code
		var settings: Dictionary = {} if not use_eos else _host_settings(code)
		ok = await HMultiplayer.host_async(settings)
		if ok:
			break
	busy = false
	if not ok:
		var reason: String = EOS.result_str(HMultiplayer.last_result)
		if not use_eos and (reason == "" or HMultiplayer.last_result == EOS.Result.NoConnection):
			reason = "本地端口被占用或无法监听"
		last_error = "创建房间失败：%s" % reason
		_reset_state()
		status_text = last_error
		state_changed.emit()
		room_closed.emit(last_error)
		return false
	in_room = true
	phase = Phase.HOSTING
	status_text = "房间已创建，等待朋友加入…"
	state_changed.emit()
	room_created.emit(room_code)
	return true

func join_room_async(code_input: String, display_name: String = GUEST_DEFAULT_NAME) -> bool:
	if busy or HMultiplayer.is_active():
		last_error = "已经在房间中。"
		return false
	var code: String = code_input.strip_edges()
	if use_eos and (code.length() != 6 or not code.is_valid_int()):
		last_error = "请输入 6 位数字房间码。"
		status_text = last_error
		state_changed.emit()
		return false
	busy = true
	is_host = false
	phase = Phase.GUEST_WAITING
	last_error = ""
	status_text = "正在加入房间…"
	state_changed.emit()
	if not await _ensure_login_async(display_name):
		_reset_state()
		status_text = last_error
		state_changed.emit()
		room_closed.emit(last_error)
		return false
	HMultiplayer.display_name = local_name
	var target: Variant = null
	if not use_eos:
		target = "127.0.0.1:%d" % HMultiplayer.enet_port
		room_code = code if code != "" else "本地测试"
	else:
		var found: Array[HLobby] = []
		for attempt in range(6):
			found = await _search_rooms_async(code)
			if not found.is_empty():
				break
			await get_tree().create_timer(0.8).timeout
		var chosen: HLobby = null
		for lobby: HLobby in found:
			if lobby == null:
				continue
			if int(_lobby_attr(lobby, "ver", 0)) != PROTOCOL_VERSION:
				last_error = "房间版本不一致，请让朋友使用同一版游戏。"
				continue
			if lobby.open_slots <= 0:
				last_error = "房间已满，请让房主重新创建房间。"
				continue
			chosen = lobby
			break
		if chosen == null:
			if last_error == "":
				last_error = "没找到房间 %s，请确认房间码正确且朋友已创建房间。" % code
			busy = false
			_reset_state()
			status_text = last_error
			state_changed.emit()
			room_closed.emit(last_error)
			return false
		target = chosen
		room_code = code
	var ok: bool = await HMultiplayer.join_async(target)
	busy = false
	if not ok:
		var reason: String = EOS.result_str(HMultiplayer.last_result)
		if not use_eos:
			reason = "本地测试连接失败（请先创建房间）"
		elif HMultiplayer.last_result == EOS.Result.TimedOut:
			reason = "连接超时，请确认房主网络正常后重试。"
		elif HMultiplayer.last_result == EOS.Result.NoConnection:
			reason = "无法连到房主，请稍后重试。"
		last_error = "加入失败：%s" % reason
		_reset_state()
		status_text = last_error
		state_changed.emit()
		room_closed.emit(last_error)
		return false
	in_room = true
	phase = Phase.GUEST_WAITING
	guest_name = local_name
	var hn: String = HMultiplayer.get_peer_display_name(1)
	if hn == "":
		hn = HOST_DEFAULT_NAME
	host_name = hn
	status_text = "已加入 %s 的房间，等待房主开始…" % host_name
	state_changed.emit()
	room_joined.emit()
	return true

func leave_room_async(silent: bool = false) -> void:
	if _leaving:
		return
	_leaving = true
	var was_active: bool = HMultiplayer.is_active() or busy
	if was_active:
		await HMultiplayer.leave_async()
	_reset_state()
	if not silent:
		state_changed.emit()

func _on_peer_joined(peer_id: int) -> void:
	if not is_host:
		return
	var pname: String = HMultiplayer.get_peer_display_name(peer_id)
	_guest_peer_id = peer_id
	guest_name = sanitize_name(pname, GUEST_DEFAULT_NAME)
	phase = Phase.HOSTING
	status_text = "对手已加入：%s" % guest_name
	state_changed.emit()
	peer_joined.emit(guest_name)

func _on_peer_left(peer_id: int) -> void:
	if not is_host:
		return
	var pname: String = guest_name if guest_name != "" else GUEST_DEFAULT_NAME
	if in_match:
		in_match = false
		status_text = "对手已离开比赛。"
		state_changed.emit()
		room_closed.emit(status_text)
		call_deferred("_close_room_after_peer_left")
		return
	guest_name = ""
	phase = Phase.HOSTING
	status_text = "对手已离开，等待新对手加入…"
	state_changed.emit()
	peer_left.emit(pname)

func _close_room_after_peer_left() -> void:
	await leave_room_async(true)
	state_changed.emit()

func _on_ended(reason: int) -> void:
	if _leaving:
		return
	var message: String = "房间已关闭。"
	match reason:
		HMultiplayer.EndReason.HOST_LEFT:
			message = "房主已离开，房间已关闭。"
		HMultiplayer.EndReason.KICKED:
			message = "你已被移出房间。"
		HMultiplayer.EndReason.DISCONNECTED:
			message = "与联机服务断开连接。"
		HMultiplayer.EndReason.LEFT:
			return
	in_match = false
	in_room = false
	busy = false
	phase = Phase.IDLE
	room_code = ""
	status_text = message
	last_error = message
	state_changed.emit()
	room_closed.emit(message)

func _remote_peer_id() -> int:
	if is_host:
		var ids: Array[int] = HMultiplayer.get_peer_ids()
		if ids.size() > 0:
			_guest_peer_id = ids[0]
		return _guest_peer_id
	return 1

func send_match_start(payload: Dictionary) -> void:
	if not in_room or not is_host:
		return
	in_match = true
	phase = Phase.IN_MATCH
	last_error = ""
	state_changed.emit()
	_rpc_match_start.rpc_id(_remote_peer_id(), payload)

func send_shot(payload: Dictionary) -> void:
	if not in_room or not HMultiplayer.is_active():
		return
	_rpc_shot.rpc_id(_remote_peer_id(), payload)

func send_cue_placed(pos: Vector2) -> void:
	if not in_room or not HMultiplayer.is_active():
		return
	_rpc_cue_placed.rpc_id(_remote_peer_id(), pos)

func send_cue_state(payload: Dictionary) -> void:
	# 实时同步对手瞄准姿态（瞄准方向、球杆、力度、加塞、仰角），高频低延迟，丢一帧不影响下一帧。
	if not in_room or not HMultiplayer.is_active():
		return
	_rpc_cue_state.rpc_id(_remote_peer_id(), payload)

func send_foul_choice(replay: bool, restore: bool) -> void:
	if not in_room or is_host:
		return
	_rpc_foul_choice.rpc_id(1, replay, restore)

func send_nominate(index: int, on_value: int = -1) -> void:
	if not in_room or is_host:
		return
	_rpc_nominate.rpc_id(1, index, on_value)

func send_state(payload: Dictionary) -> void:
	if not in_room or not is_host or not HMultiplayer.is_active():
		return
	_rpc_state.rpc_id(_remote_peer_id(), payload)

func send_round_reset(payload: Dictionary) -> void:
	if not in_room or not is_host or not HMultiplayer.is_active():
		return
	_rpc_round_reset.rpc_id(_remote_peer_id(), payload)

func send_leave_notice(message: String = "") -> void:
	if not in_room or not is_host or not HMultiplayer.is_active():
		return
	_rpc_host_notice.rpc_id(1, message)

@rpc("authority", "call_remote", "reliable")
func _rpc_match_start(payload: Dictionary) -> void:
	if is_host:
		return
	in_match = true
	phase = Phase.IN_MATCH
	last_error = ""
	host_name = str(payload.get("host_name", HOST_DEFAULT_NAME))
	guest_name = str(payload.get("guest_name", local_name))
	status_text = "对局开始"
	state_changed.emit()
	match_started.emit(payload)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_shot(payload: Dictionary) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	if sender == 0 or (not is_host and sender != 1):
		return
	action_received.emit("shot", payload)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_cue_placed(pos: Vector2) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	if sender == 0 or (not is_host and sender != 1):
		return
	action_received.emit("cue_placed", {pos = pos})

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_cue_state(payload: Dictionary) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	if sender == 0 or (not is_host and sender != 1):
		return
	action_received.emit("cue_state", payload)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_foul_choice(replay: bool, restore: bool) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	if not is_host or sender == 0 or sender == 1:
		return
	action_received.emit("foul_choice", {replay = replay, restore = restore})

@rpc("any_peer", "call_remote", "reliable")
func _rpc_nominate(index: int, on_value: int = -1) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	if not is_host or sender == 0 or sender == 1:
		return
	action_received.emit("nominate", {chosen = index, on_value = on_value})

@rpc("authority", "call_remote", "reliable")
func _rpc_state(payload: Dictionary) -> void:
	if is_host:
		return
	action_received.emit("state", payload)

@rpc("authority", "call_remote", "reliable")
func _rpc_round_reset(payload: Dictionary) -> void:
	if is_host:
		return
	action_received.emit("round_reset", payload)

@rpc("authority", "call_remote", "reliable")
func _rpc_host_notice(message: String) -> void:
	if is_host:
		return
	if message != "":
		status_text = message
		state_changed.emit()