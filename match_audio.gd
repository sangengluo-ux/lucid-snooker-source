extends Node3D
var lobby: AudioStreamMP3
var crowd: = AudioStreamPlayer.new()
var applause: Array[AudioStreamMP3] = []
var crowd_level: = -14.0
var next_clap: = 0
var pause_time: = 0.0
var duck: = 0.0

func cheer(victory: = false):
	var index: = 3 if victory else next_clap
	if not victory: next_clap = (next_clap + 1) % 3
	crowd_level = -6.0 if victory else -13.0
	crowd.volume_db = crowd_level
	crowd.stream = applause[index]
	crowd.pitch_scale = 1.0 if victory else 1.0
	crowd.play()
	pause_time = 0.82 if victory else 0.35
	if is_inside_tree():
		get_tree().call_group("lucid_crowd", "cheer", 1.55 if victory else 1.0)

func reward(table, rules, prior: int, drops: Dictionary) -> bool:
	if rules.last_foul or rules.last_points <= 0 or drops.is_empty(): return false
	var notable: bool = rules.current_break / 15 > prior / 15
	for i in drops:
		var obj: Vector2 = rules.before_shot[i]
		var cue: Vector2 = rules.before_shot[0]
		var pocket: Vector2 = table.POCKETS[drops[i]]
		var angle: = absf((obj - cue).angle_to(pocket - obj))
		if cue.distance_to(obj) > table.HALF_LENGTH or angle >= deg_to_rad(55.0): notable = true
	if notable: cheer()
	return notable

const CUE = 3
const POCKET_DROP = 4
var music_enabled: = true
var music = AudioStreamPlayer.new()
var calls = AudioStreamPlayer.new()
var queue = []
var ball_clips = []
var rail_soft = []
var rail_firm = []
var corner_soft = []
var corner_firm = []
var side_soft = []
var side_firm = []
var cue_clips = []
var pocket_clips = []
var voices = []
var cursor = 0
var match_track: AudioStreamMP3
var in_game = false
var activity = 0.0
var bus_name = "TableMix"


func _load_clips(prefix: String, count: int) -> Array:
	var result = []
	for i in count:
		result.append(load("res://media/impact/%s_%d.wav" % [prefix, i]) as AudioStreamWAV)
	return result


func _ready():
	var bus = AudioServer.get_bus_index(bus_name)
	if bus < 0:
		AudioServer.add_bus()
		bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, bus_name)
		var limiter = AudioEffectHardLimiter.new()
		limiter.ceiling_db = -4.0
		AudioServer.add_bus_effect(bus, limiter)
	ball_clips = _load_clips("ball", 11)
	# rail_0/1 are soft, rail_2/3 are firm; keep the velocity banks explicit.
	rail_soft = _load_clips("rail", 2)
	rail_firm = [load("res://media/impact/rail_2.wav") as AudioStreamWAV, load("res://media/impact/rail_3.wav") as AudioStreamWAV]
	corner_soft = [load("res://media/impact/corner_0.wav") as AudioStreamWAV, load("res://media/impact/corner_1.wav") as AudioStreamWAV]
	corner_firm = [load("res://media/impact/corner_2.wav") as AudioStreamWAV, load("res://media/impact/corner_3.wav") as AudioStreamWAV]
	side_soft = [load("res://media/impact/side_0.wav") as AudioStreamWAV, load("res://media/impact/side_1.wav") as AudioStreamWAV]
	side_firm = [load("res://media/impact/side_2.wav") as AudioStreamWAV, load("res://media/impact/side_3.wav") as AudioStreamWAV]
	cue_clips = _load_clips("cue", 3)
	pocket_clips = _load_clips("pocket", 3)
	for i in 32:
		var p = AudioStreamPlayer3D.new()
		p.unit_size = 3.6
		p.attenuation_filter_db = 0.0
		p.max_distance = 20
		p.bus = bus_name
		add_child(p)
		voices.append(p)
	add_child(music)
	add_child(calls)
	calls.finished.connect(next_call)
	calls.volume_db = -2.5
	add_child(crowd)
	for player in [calls, crowd, music]: player.bus = bus_name
	for i in 4: applause.append(load("res://media/crowd%d.mp3" % i) as AudioStreamMP3)
	lobby = load("res://media/intro.mp3") as AudioStreamMP3
	match_track = load("res://media/music.mp3") as AudioStreamMP3
	game_music(false)

func game_music(active, keep_calls: = false):
	if not keep_calls:
		queue.clear()
		crowd.stop()
		pause_time = 0.0
		calls.stop()
	in_game = active
	if not active:
		# 开场和主菜单不自动播放背景音乐；进入比赛后仍可播放比赛音乐。
		music.stop()
		return
	if music.stream == match_track and music.playing:
		return
	music.stream = match_track
	music.stream.loop = true
	music.volume_db = -20.786
	music.play()
	music.stream_paused = not music_enabled

func set_music_enabled(on):
	music_enabled = on
	music.stream_paused = not on


func _free_voice(priority: bool) -> AudioStreamPlayer3D:
	for i in voices.size():
		var index: int = (cursor + i) % voices.size()
		if not priority and index >= voices.size() - 3:
			continue
		var player: AudioStreamPlayer3D = voices[index]
		if not player.playing:
			cursor = (index + 1) % voices.size()
			return player
	return null

func _pick_clip(bank: Array) -> AudioStreamWAV:
	return bank[randi() % bank.size()] as AudioStreamWAV

var last_ball_clip: int = -1

func _pick_ball_clip() -> AudioStreamWAV:
	if ball_clips.is_empty(): return null
	var index: int = randi() % ball_clips.size()
	if ball_clips.size() > 1 and index == last_ball_clip:
		index = (index + randi_range(1, ball_clips.size() - 1)) % ball_clips.size()
	last_ball_clip = index
	return ball_clips[index] as AudioStreamWAV


func play_impact(kind: int, at: Vector2, speed: float):
	if kind < 0 or kind > POCKET_DROP: return
	var t = smoothstep(0.02, [3.1, 3.6, 2.45, 5.6, 2.2][kind], speed)
	var gain = lerpf(0.075, 1.0, pow(t, 0.37)) / sqrt(1.0 + activity * 0.38)
	activity += gain
	if kind == POCKET_DROP:
		# 落袋：球落入袋口瞬间的一声短促闷响（真实台球录音，已低通成斯诺克皮袋口质感），
		# 不再使用旧版在塑料球槽里连续弹跳的录音。
		var drop_voice: = _free_voice(true)
		if drop_voice == null: return
		drop_voice.position = Vector3(at.x, 0.03, at.y)
		drop_voice.stream = _pick_clip(pocket_clips)
		drop_voice.volume_db = lerpf(-7.0, 0.0, smoothstep(0.05, 2.0, speed))
		drop_voice.pitch_scale = randf_range(0.96, 1.02)
		drop_voice.play()
		return
	if kind != 1:
		var clip: AudioStreamWAV
		var db: = 0.0
		var pitch: = 1.0
		if kind == CUE:
			# 真实台球厅录音的皮头击球：软/中/发力三档，去掉旧版闷响与二次杂音，保留清脆短促的“笃”声。
			var speed_t: = clampf(speed / 4.8, 0.0, 1.0)
			var strike: = 0 if speed_t < 0.35 else (1 if speed_t < 0.72 else 2)
			clip = cue_clips[strike]
			db = lerpf(-14.5, -4.0, pow(speed_t, 0.6))
			pitch = randf_range(0.98, 1.02) + 0.015 * speed_t
		elif kind == 0:
			# 电视台斯诺克比赛实机录下的 11 个不同碰撞瞬间：自然长短、音高与尾音各不相同。
			clip = _pick_ball_clip()
			db = lerpf(-21.0, -5.0, pow(clampf(speed / 4.8, 0.0, 1.0), 0.75))
			pitch = randf_range(0.95, 1.05) + 0.025 * clampf(speed / 4.8, 0.0, 1.0)
		else:
			var ring: = speed >= 1.48
			if absf(at.x) < 0.2:
				clip = _pick_clip(side_firm if ring else side_soft)
			else:
				clip = _pick_clip(corner_firm if ring else corner_soft)
			db = lerpf(-15.0, -6.5, smoothstep(1.48, 3.4, speed)) if ring else lerpf(-22.0, -13.0, smoothstep(0.0, 1.48, speed))
			pitch = randf_range(0.97, 1.03) + (0.012 if ring else 0.0)
		var voice: = _free_voice(kind == CUE or kind == 2)
		if voice == null: return
		voice.position = Vector3(at.x, 0.03, at.y)
		voice.stream = clip
		voice.volume_db = db - linear_to_db(sqrt(1.0 + maxf(activity - gain, 0.0) * 0.38))
		voice.pitch_scale = pitch
		voice.play()
		return

	var p: = _free_voice(false)
	if p == null: return
	p.position = Vector3(at.x, 0.03, at.y)
	p.stream = _pick_clip(rail_firm if t >= 0.5 else rail_soft)
	p.volume_db = linear_to_db(gain) - 8.5
	p.pitch_scale = randf_range(0.955, 1.045)
	p.play()

func _process(dt):
	activity *= exp( - dt * 17.0)
	pause_time = maxf(0.0, pause_time - dt)
	if not calls.playing and not queue.is_empty() and pause_time <= 0.0: next_call()
	var talking: bool = calls.playing or not queue.is_empty()
	duck = move_toward(duck, 10.0 if talking else (5.0 if crowd.playing else 0.0), dt * (60.0 if talking else 9.0))
	music.volume_db = (-20.786 if in_game else -16.0) - duck
	crowd.volume_db = move_toward(crowd.volume_db, crowd_level - (6.0 if calls.playing else 0.0), dt * 45.0)

func _queue_referee(call_name: String):
	queue.append(call_name)
	if not calls.playing and pause_time <= 0.0: next_call()

func announce_foul(points: int):
	_queue_referee("ref_foul%d" % clampi(points, 4, 7))

func announce_miss():
	_queue_referee("ref_miss")

func announce_free_ball():
	_queue_referee("ref_free")

func announce_quiet():
	_queue_referee("ref_quiet")

func number(n: int):
	if n == 0: queue.append("v8")
	elif n <= 155: queue.append(str(n))
	else:
		queue.append("v10" if n < 200 else "v11")
		if n > 200: number(n - 200)
		elif n < 200: number(n - 100)

func report(player: int, points: int, ended: bool, other: int = -1):
	if ended: queue.append("v" + str(player))
	number(points)
	if other >= 0:
		queue.append("v9")
		number(other)
		queue.append("v6")
	if not calls.playing and pause_time <= 0.0: next_call()

func next_call():
	if queue.is_empty(): return
	calls.stream = load("res://media/" + queue.pop_front() + ".wav") as AudioStreamWAV
	calls.play()
