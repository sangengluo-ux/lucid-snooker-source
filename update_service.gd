extends Node

const REPO := "sangengluo-ux/lucid-snooker-updates"
const MANIFEST_URL := "https://github.com/%s/releases/latest/download/version.json" % REPO
const API_RELEASE_URL := "https://api.github.com/repos/%s/releases/latest" % REPO
const CHECK_TIMEOUT := 10.0
const API_TIMEOUT := 12.0
const DOWNLOAD_TIMEOUT := 1800.0
# 分块并行下载：GitHub 跨境直连单连接速度会掉到 40–60 KB/s，且旧版 600 秒总超时会在 10 分钟时
# 把下到一半的包直接判失败。改成 4MB 分块 × 6 路并发 Range 下载，已完成分块跨重试/重启复用（断点续传），
# 单块 15 秒无进展才重连，不再有总时长超时。
const CHUNK_SIZE := 4194304
const CHUNK_PARALLEL := 6
const CHUNK_TIMEOUT := 300.0
const CHUNK_STALL_MS := 15000
const CHUNK_MAX_TRIES := 10
const RESOLVE_TIMEOUT := 15.0
const SIGNED_REFRESH_MS := 1800000
const API_JSON_HEADERS := ["Accept: application/vnd.github+json", "User-Agent: LucidSnooker-Update"]
const API_ASSET_HEADERS := ["Accept: application/octet-stream", "User-Agent: LucidSnooker-Update"]

var current_version: String = "5.0.0"
var manifest_url: String = MANIFEST_URL
var status: String = "idle" # idle / checking / available / up_to_date / downloading / applying / error
var latest_version: String = ""
var latest_manifest: Dictionary = {}
var update_available: bool = false
var error_text: String = ""
var _manifest_via_api: bool = false
var _api_asset_urls: Dictionary = {}

var _active_request: HTTPRequest = null
var _file_index: int = 0
var _file_count: int = 0
var _file_done_bytes: int = 0
var _current_expected: int = 0
var _total_bytes: int = 0

var _parts: Array = []
var _parts_done: int = 0
var _parts_chunk_count: int = 0
var _parts_queue: Array = []
var _parts_failed: bool = false
var _signed_url: String = ""
var _signed_source: String = ""
var _signed_ms: int = 0
var _speed_bytes: int = 0
var _speed_ms: int = 0
var _speed_bps: float = 0.0
var _retry_count: int = 0

var _font: SystemFont
var _badge_layer: CanvasLayer
var _badge_panel: PanelContainer
var _version_label: Label
var _update_button: Button
var _prompt_layer: CanvasLayer
var _prompt_title: Label
var _prompt_notes: Label
var _prompt_meta: Label
var _prompt_update_button: Button
var _progress_layer: CanvasLayer
var _progress_title: Label
var _progress_bar: ProgressBar
var _progress_detail: Label

func _migrate_legacy_settings() -> void:
	# One-time copy from a previous LUCID/Snooker user dir so existing camera/control/music settings survive the rename.
	var new_cfg: String = ProjectSettings.globalize_path("user://player_library.cfg")
	if FileAccess.file_exists(new_cfg):
		return
	var current_dir: String = new_cfg.get_base_dir()
	var base: String = current_dir.get_base_dir()
	var d: DirAccess = DirAccess.open(base)
	if d == null:
		return
	d.include_hidden = true
	var best_path: String = ""
	var best_time: int = 0
	d.list_dir_begin()
	while true:
		var n: String = d.get_next()
		if n == "":
			break
		if n == "." or n == ".." or not d.current_is_dir():
			continue
		var dir_path: String = base.path_join(n)
		if dir_path == current_dir:
			continue
		var cfg_path: String = dir_path.path_join("player_library.cfg")
		if not FileAccess.file_exists(cfg_path):
			continue
		var log_path: String = dir_path.path_join("updates").path_join("update.log")
		var mark: String = FileAccess.get_file_as_string(log_path) if FileAccess.file_exists(log_path) else ""
		if not mark.contains("lucid-snooker-updates"):
			continue
		var t: int = int(FileAccess.get_modified_time(cfg_path))
		if t >= best_time:
			best_time = t
			best_path = cfg_path
	d.list_dir_end()
	if best_path != "":
		DirAccess.make_dir_recursive_absolute(current_dir)
		var err: int = DirAccess.copy_absolute(best_path, new_cfg)
		print("UPDATE legacy_settings_migrated err=%d" % err)

func _ready() -> void:
	_migrate_legacy_settings()
	current_version = str(ProjectSettings.get_setting("application/config/version", "5.0.0"))
	var env_url: String = OS.get_environment("LUCID_UPDATE_MANIFEST_URL").strip_edges()
	if env_url != "":
		manifest_url = env_url
	_log("service_ready version=%s manifest=%s" % [current_version, manifest_url])
	if OS.has_feature("editor"):
		return
	if DisplayServer.get_name() != "headless":
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(["Microsoft YaHei", "Arial"])
		_build_prompt_ui()
		_build_progress_ui()
		get_tree().create_timer(1.6).timeout.connect(func() -> void: check_for_updates(false))
	elif OS.get_environment("LUCID_UPDATE_AUTO") == "1":
		get_tree().create_timer(0.8).timeout.connect(func() -> void: check_for_updates(true))

func _log(message: String) -> void:
	print("UPDATE ", message)
	var dir_path: String = ProjectSettings.globalize_path("user://updates")
	DirAccess.make_dir_recursive_absolute(dir_path)
	var log_path: String = dir_path.path_join("update.log")
	var f: FileAccess = FileAccess.open(log_path, FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open(log_path, FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_line("%s %s" % [Time.get_datetime_string_from_system(), message])
		f.close()

func _panel_style(bg: Color = Color("#0c2028f5"), border: Color = Color("#86b3a9aa")) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	return sb

func _button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	return sb

func _make_button(text: String, primary: bool = false) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 14)
	if primary:
		b.add_theme_stylebox_override("normal", _button_style(Color("#176f65"), Color("#edce86")))
		b.add_theme_stylebox_override("hover", _button_style(Color("#218b7d"), Color("#ffe3a5")))
		b.add_theme_stylebox_override("pressed", _button_style(Color("#12564f"), Color("#edce86")))
		b.add_theme_color_override("font_color", Color("#fff8ec"))
	else:
		b.add_theme_stylebox_override("normal", _button_style(Color("#15313a"), Color("#57727a")))
		b.add_theme_stylebox_override("hover", _button_style(Color("#1c424b"), Color("#8db0aa")))
		b.add_theme_stylebox_override("pressed", _button_style(Color("#10252d"), Color("#57727a")))
		b.add_theme_color_override("font_color", Color("#eaf2ed"))
	return b

func _build_badge_ui() -> void:
	_badge_layer = CanvasLayer.new()
	_badge_layer.layer = 70
	add_child(_badge_layer)
	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_layer.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_bottom", 14)
	var holder: HBoxContainer = HBoxContainer.new()
	holder.alignment = BoxContainer.ALIGNMENT_END
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(holder)
	var top_col: VBoxContainer = VBoxContainer.new()
	top_col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(top_col)
	_badge_panel = PanelContainer.new()
	var badge_style: StyleBoxFlat = _panel_style(Color("#08181dd9"), Color("#6c8d8788"))
	badge_style.content_margin_left = 12
	badge_style.content_margin_right = 12
	badge_style.content_margin_top = 7
	badge_style.content_margin_bottom = 7
	_badge_panel.add_theme_stylebox_override("panel", badge_style)
	top_col.add_child(_badge_panel)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	_badge_panel.add_child(row)
	_version_label = Label.new()
	_version_label.text = "v" + current_version
	_version_label.add_theme_font_override("font", _font)
	_version_label.add_theme_font_size_override("font_size", 12)
	_version_label.add_theme_color_override("font_color", Color("#9eb6ad"))
	row.add_child(_version_label)
	_update_button = _make_button("检查更新", false)
	_update_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_update_button.custom_minimum_size.y = 30
	_update_button.pressed.connect(_on_badge_pressed)
	row.add_child(_update_button)

func _build_prompt_ui() -> void:
	_prompt_layer = CanvasLayer.new()
	_prompt_layer.layer = 85
	add_child(_prompt_layer)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.005, 0.018, 0.024, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_prompt_layer.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center: CenterContainer = CenterContainer.new()
	_prompt_layer.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(590, 0)
	panel.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(panel)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	_prompt_title = Label.new()
	_prompt_title.add_theme_font_override("font", _font)
	_prompt_title.add_theme_font_size_override("font_size", 26)
	_prompt_title.add_theme_color_override("font_color", Color("#f2e8dc"))
	_prompt_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_prompt_title)
	_prompt_notes = Label.new()
	_prompt_notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt_notes.custom_minimum_size.x = 520
	_prompt_notes.add_theme_font_override("font", _font)
	_prompt_notes.add_theme_font_size_override("font_size", 15)
	_prompt_notes.add_theme_color_override("font_color", Color("#d3e2dc"))
	col.add_child(_prompt_notes)
	_prompt_meta = Label.new()
	_prompt_meta.add_theme_font_override("font", _font)
	_prompt_meta.add_theme_font_size_override("font_size", 13)
	_prompt_meta.add_theme_color_override("font_color", Color("#9db3ab"))
	_prompt_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_prompt_meta)
	var actions: HBoxContainer = HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 12)
	col.add_child(actions)
	var later: Button = _make_button("稍后", false)
	later.custom_minimum_size = Vector2(100, 40)
	later.pressed.connect(func() -> void: _prompt_layer.hide())
	actions.add_child(later)
	_prompt_update_button = _make_button("立即更新", true)
	_prompt_update_button.custom_minimum_size = Vector2(150, 40)
	_prompt_update_button.pressed.connect(_on_update_pressed)
	actions.add_child(_prompt_update_button)
	_prompt_layer.hide()

func _build_progress_ui() -> void:
	_progress_layer = CanvasLayer.new()
	_progress_layer.layer = 86
	add_child(_progress_layer)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.005, 0.018, 0.024, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_progress_layer.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center: CenterContainer = CenterContainer.new()
	_progress_layer.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(540, 0)
	panel.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(panel)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)
	_progress_title = Label.new()
	_progress_title.text = "正在下载更新…"
	_progress_title.add_theme_font_override("font", _font)
	_progress_title.add_theme_font_size_override("font_size", 22)
	_progress_title.add_theme_color_override("font_color", Color("#f2e8dc"))
	_progress_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_progress_title)
	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0
	_progress_bar.max_value = 100
	_progress_bar.value = 0
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = Vector2(480, 22)
	col.add_child(_progress_bar)
	_progress_detail = Label.new()
	_progress_detail.text = "正在连接更新服务器…"
	_progress_detail.add_theme_font_override("font", _font)
	_progress_detail.add_theme_font_size_override("font_size", 14)
	_progress_detail.add_theme_color_override("font_color", Color("#b9cdc4"))
	_progress_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_progress_detail)
	_progress_layer.hide()

func _refresh_badge() -> void:
	if _update_button == null:
		return
	_version_label.text = "v" + current_version
	_update_button.disabled = false
	match status:
		"checking":
			_update_button.text = "检查更新中…"
			_update_button.disabled = true
		"available":
			_update_button.text = "发现新版 v%s" % latest_version
		"up_to_date":
			_update_button.text = "已是最新"
		"downloading":
			_update_button.text = "正在下载更新…"
			_update_button.disabled = true
		"applying":
			_update_button.text = "正在应用更新…"
			_update_button.disabled = true
		"error":
			_update_button.text = "检查更新失败 · 重试"
		_:
			_update_button.text = "检查更新"

func _on_badge_pressed() -> void:
	if status == "available":
		_show_prompt()
	elif status in ["idle", "up_to_date", "error"]:
		check_for_updates(false)

func _show_prompt(title_override: String = "", notes_override: String = "") -> void:
	if _prompt_layer == null:
		return
	if title_override != "":
		_prompt_title.text = title_override
	else:
		_prompt_title.text = "发现新版本 v%s" % latest_version
	var notes: String = notes_override if notes_override != "" else str(latest_manifest.get("notes", "包含最新的游戏改动与问题修复。"))
	_prompt_notes.text = notes
	var files: Array = latest_manifest.get("files", [])
	var bytes: int = 0
	for entry in files:
		bytes += int(entry.get("size", 0))
	if bytes > 0:
		_prompt_meta.text = "本次需要下载约 %.1f MB，下载完成后会自动重启并应用更新。" % (bytes / 1048576.0)
	else:
		_prompt_meta.text = "下载完成后会自动重启并应用更新。"
	_prompt_update_button.disabled = false
	_prompt_update_button.text = "立即更新"
	_prompt_layer.show()

func check_for_updates(silent: bool = true) -> void:
	if status in ["checking", "downloading", "applying"]:
		return
	status = "checking"
	error_text = ""
	_refresh_badge()
	_log("check_start")
	var req: HTTPRequest = HTTPRequest.new()
	req.timeout = CHECK_TIMEOUT
	req.max_redirects = 8
	add_child(req)
	_active_request = req
	req.request_completed.connect(_on_manifest_response.bind(req))
	var err: int = req.request(manifest_url)
	if err != OK:
		req.queue_free()
		_active_request = null
		_on_check_failed("无法发起更新检查（错误 %d）" % err)
		return
	if silent and _prompt_layer != null and status == "checking":
		_refresh_badge()

func _on_manifest_response(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, req: HTTPRequest) -> void:
	if req != _active_request:
		return
	_active_request = null
	req.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS:
		await _check_api_fallback("连接更新服务器失败（%d）" % result)
		return
	if response_code < 200 or response_code >= 300:
		await _check_api_fallback("更新服务器返回错误（HTTP %d）" % response_code)
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		await _check_api_fallback("更新清单格式不正确")
		return
	_manifest_via_api = false
	_apply_manifest(parsed as Dictionary)

func _get_bytes(url: String, headers: PackedStringArray, timeout: float) -> Dictionary:
	var req: HTTPRequest = HTTPRequest.new()
	req.timeout = timeout
	req.max_redirects = 10
	add_child(req)
	var err: int = req.request(url, headers)
	if err != OK:
		req.queue_free()
		return {"ok": false, "code": 0, "body": PackedByteArray()}
	var res: Array = await req.request_completed
	req.queue_free()
	var result: int = int(res[0])
	var code: int = int(res[1])
	var body: PackedByteArray = res[3]
	return {"ok": result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300, "code": code, "body": body}

func _fetch_api_release() -> Dictionary:
	_api_asset_urls.clear()
	var res: Dictionary = await _get_bytes(API_RELEASE_URL, PackedStringArray(API_JSON_HEADERS), API_TIMEOUT)
	if not bool(res.get("ok", false)):
		_log("api_release_failed code=%d" % int(res.get("code", 0)))
		return {}
	var parsed: Variant = JSON.parse_string((res.get("body", PackedByteArray()) as PackedByteArray).get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		_log("api_release_invalid_json")
		return {}
	var release: Dictionary = parsed as Dictionary
	for item in (release.get("assets", []) as Array):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var asset: Dictionary = item as Dictionary
		var asset_name: String = str(asset.get("name", "")).strip_edges()
		var asset_url: String = str(asset.get("url", "")).strip_edges()
		if asset_name != "" and asset_url != "":
			_api_asset_urls[asset_name] = asset_url
	return release

func _load_api_manifest() -> Dictionary:
	var release: Dictionary = await _fetch_api_release()
	if release.is_empty():
		return {}
	var manifest_asset_url: String = str(_api_asset_urls.get("version.json", ""))
	if manifest_asset_url == "":
		_log("api_manifest_asset_missing")
		return {}
	var res: Dictionary = await _get_bytes(manifest_asset_url, PackedStringArray(API_ASSET_HEADERS), API_TIMEOUT)
	if not bool(res.get("ok", false)):
		_log("api_manifest_failed code=%d" % int(res.get("code", 0)))
		return {}
	var parsed: Variant = JSON.parse_string((res.get("body", PackedByteArray()) as PackedByteArray).get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		_log("api_manifest_invalid_json")
		return {}
	_log("api_manifest_ok")
	return parsed as Dictionary

func _check_api_fallback(direct_error: String) -> void:
	# 部分网络/热点会把 github.com 解析到不可达的地址；api.github.com 仍可用时自动改走 API 取清单。
	_log("direct_check_failed " + direct_error)
	var data: Dictionary = await _load_api_manifest()
	if data.is_empty():
		_on_check_failed(direct_error)
		return
	_manifest_via_api = true
	_apply_manifest(data)

func _apply_manifest(data: Dictionary) -> void:
	var remote_version: String = str(data.get("version", "")).strip_edges()
	if remote_version == "":
		_on_check_failed("更新清单缺少版本号")
		return
	latest_manifest = data
	latest_version = remote_version
	_log("manifest latest=%s current=%s files=%d via=%s" % [latest_version, current_version, (data.get("files", []) as Array).size(), "api" if _manifest_via_api else "direct"])
	if not _is_newer(remote_version, current_version):
		update_available = false
		status = "up_to_date"
		_refresh_badge()
		if OS.get_environment("LUCID_UPDATE_TEST_QUIT") == "1":
			_test_quit_soon()
		return
	update_available = true
	status = "available"
	_refresh_badge()
	_log("update_available latest=%s" % latest_version)
	if OS.get_environment("LUCID_UPDATE_AUTO") == "1":
		_on_update_pressed()
	else:
		_show_prompt()

func _on_check_failed(message: String) -> void:
	error_text = message
	status = "error"
	_refresh_badge()
	_log("check_failed " + message)

func _test_quit_soon() -> void:
	await get_tree().create_timer(1.0).timeout
	_log("test_quit")
	get_tree().quit(0)

func _is_newer(remote: String, local: String) -> bool:
	var a: Array = _version_parts(remote)
	var b: Array = _version_parts(local)
	var n: int = maxi(a.size(), b.size())
	for i in range(n):
		var av: int = int(a[i]) if i < a.size() else 0
		var bv: int = int(b[i]) if i < b.size() else 0
		if av > bv:
			return true
		if av < bv:
			return false
	return false

func _version_parts(value: String) -> Array:
	var out: Array = []
	var cleaned: String = value.strip_edges().trim_prefix("v").trim_prefix("V")
	var main_part: String = cleaned.split("-")[0].split("+")[0]
	for piece in main_part.split("."):
		var digits: String = ""
		for ch in piece:
			if ch >= "0" and ch <= "9":
				digits += ch
			else:
				break
		out.append(int(digits) if digits != "" else 0)
	return out

func _on_update_pressed() -> void:
	if _prompt_layer != null:
		_prompt_layer.hide()
	if not update_available or latest_manifest.is_empty():
		return
	if status in ["downloading", "applying"]:
		return
	begin_update()

func begin_update() -> void:
	status = "downloading"
	error_text = ""
	_log("download_start version=%s" % latest_version)
	var files: Array = latest_manifest.get("files", [])
	if files.is_empty():
		_fail_download("更新清单里没有需要下载的文件。")
		return
	var updates_dir: String = ProjectSettings.globalize_path("user://updates")
	var staging_dir: String = updates_dir.path_join("staging")
	DirAccess.make_dir_recursive_absolute(updates_dir)
	# 断点续传：清单（文件大小/哈希）没变就保留上次下好的分块，不再每次从 0 开始。
	var meta_path: String = updates_dir.path_join("download_meta.json")
	var manifest_sig: String = _manifest_signature(files)
	var keep_staging: bool = false
	if DirAccess.dir_exists_absolute(staging_dir) and FileAccess.file_exists(meta_path):
		var old_meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
		if typeof(old_meta) == TYPE_DICTIONARY and str((old_meta as Dictionary).get("sig", "")) == manifest_sig:
			keep_staging = true
	if not keep_staging:
		_remove_dir_recursive(staging_dir)
		DirAccess.make_dir_recursive_absolute(staging_dir)
		var mf: FileAccess = FileAccess.open(meta_path, FileAccess.WRITE)
		if mf != null:
			mf.store_string(JSON.stringify({"sig": manifest_sig, "version": latest_version}))
			mf.close()
	_log("staging_%s" % ("resume" if keep_staging else "fresh"))
	_parts_chunk_count = 0
	_parts.clear()
	_parts_done = 0
	_speed_bps = 0.0
	_speed_ms = 0
	_speed_bytes = 0
	_retry_count = 0
	var base_url: String = str(latest_manifest.get("base_url", "")).strip_edges()
	if base_url == "":
		base_url = "https://github.com/%s/releases/download/v%s/" % [REPO, latest_version]
	if not base_url.ends_with("/"):
		base_url += "/"
	_total_bytes = 0
	for entry in files:
		_total_bytes += int((entry as Dictionary).get("size", 0))
	_file_count = files.size()
	_file_index = 0
	_file_done_bytes = 0
	_current_expected = 0
	if _progress_layer != null:
		_progress_title.text = "正在下载更新 v%s…" % latest_version
		_progress_bar.value = 0
		_progress_detail.text = "正在连接更新服务器…"
		_progress_layer.show()
	for idx in range(files.size()):
		var entry: Dictionary = files[idx] as Dictionary
		_file_index = idx
		var file_name: String = str(entry.get("path", "")).strip_edges()
		if file_name == "" or file_name.contains("/") or file_name.contains("\\") or file_name == ".." or file_name == ".":
			_fail_download("更新清单包含无效文件名。")
			return
		var asset_name: String = str(entry.get("asset", file_name)).strip_edges()
		var entry_url: String = str(entry.get("url", "")).strip_edges()
		var use_api: bool = false
		var download_url: String = entry_url
		if download_url == "" or _manifest_via_api:
			download_url = str(_api_asset_urls.get(asset_name, ""))
			use_api = download_url != ""
		if download_url == "":
			download_url = base_url + asset_name.uri_encode()
		if _manifest_via_api and not use_api and entry_url == "":
			var release_probe: Dictionary = await _fetch_api_release()
			if not release_probe.is_empty():
				download_url = str(_api_asset_urls.get(asset_name, ""))
				use_api = download_url != ""
		if download_url == "":
			_fail_download("下载 %s 失败，更新清单缺少下载地址。" % file_name)
			return
		var dest: String = staging_dir.path_join(file_name)
		var expected_size: int = int(entry.get("size", -1))
		_current_expected = expected_size
		_log("file_download %d/%d %s via=%s" % [idx + 1, files.size(), file_name, "api" if use_api else "direct"])
		var file_headers: PackedStringArray = PackedStringArray(API_ASSET_HEADERS) if use_api else PackedStringArray()
		_file_index = idx
		_parts_chunk_count = 0
		_parts.clear()
		_parts_done = 0
		_speed_bps = 0.0
		_speed_ms = 0
		_speed_bytes = 0
		var err: int = await _download_any(download_url, dest, file_headers, expected_size)
		if err != OK and not use_api and entry_url == "":
			_log("direct_download_failed %s" % file_name)
			var release_retry: Dictionary = await _fetch_api_release()
			var api_url: String = str(_api_asset_urls.get(asset_name, ""))
			if not release_retry.is_empty() and api_url != "":
				use_api = true
				download_url = api_url
				_log("retry_download_via_api %s" % file_name)
				_parts_chunk_count = 0
				_parts.clear()
				_parts_done = 0
				err = await _download_any(download_url, dest, PackedStringArray(API_ASSET_HEADERS), expected_size)
		if err != OK:
			_fail_download("下载 %s 失败，请检查网络后重试。" % file_name)
			return
		if expected_size > 0:
			var f: FileAccess = FileAccess.open(dest, FileAccess.READ)
			if f == null or f.get_length() != expected_size:
				_fail_download("下载 %s 大小不正确，请重试。" % file_name)
				return
		var expected_hash: String = str(entry.get("sha256", "")).strip_edges().to_lower()
		if expected_hash != "":
			var actual_hash: String = _sha256_file(dest)
			if actual_hash != expected_hash:
				_fail_download("%s 校验失败，请重试。" % file_name)
				return
			_log("file_verified %s sha256=%s" % [file_name, actual_hash.substr(0, 12)])
		_file_done_bytes += expected_size if expected_size > 0 else _file_size(dest)
		_file_index = idx + 1
		if _progress_bar != null:
			_progress_bar.value = 100.0 if idx + 1 >= files.size() else clampf(float(_file_done_bytes) / float(maxi(_total_bytes, 1)) * 100.0, 0.0, 99.0)
	_log("download_complete files=%d bytes=%d" % [files.size(), _file_done_bytes])
	DirAccess.remove_absolute(meta_path)
	_launch_apply_script(staging_dir)

func _manifest_signature(files: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for entry in files:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var e: Dictionary = entry as Dictionary
		parts.append("%s|%s|%s" % [str(e.get("path", "")), str(e.get("size", "")), str(e.get("sha256", "")).to_lower()])
	return "|".join(parts)

func _download_any(url: String, dest: String, headers: PackedStringArray, expected: int) -> int:
	if expected > 0 and url != "":
		return await _download_file_fast(url, dest, headers, expected)
	_parts_chunk_count = 0
	return await _download_file(url, dest, headers)

func _part_path(parts_dir: String, index: int) -> String:
	return parts_dir.path_join("part_%03d.bin" % index)

func _resolve_signed(url: String, headers: PackedStringArray) -> String:
	# api.github.com 的资产地址会 302 到带签名的临时直链（约 1 小时有效）：先单独取 Location，
	# 之后所有分块 Range 请求直连这个直链，不再每块都绕一次 API 重定向。
	var req: HTTPRequest = HTTPRequest.new()
	req.timeout = RESOLVE_TIMEOUT
	req.max_redirects = 0
	add_child(req)
	var t0: int = Time.get_ticks_msec()
	var err: int = req.request(url, headers)
	if err != OK:
		req.queue_free()
		return ""
	var res: Array = await req.request_completed
	req.queue_free()
	var code: int = int(res[1])
	var location: String = ""
	for h in (res[2] as PackedStringArray):
		if h.to_lower().begins_with("location:"):
			location = h.substr(h.find(":") + 1).strip_edges()
			break
	if code >= 300 and code < 400 and location != "":
		_signed_url = location
	elif code == 200:
		_signed_url = url
	else:
		_log("signed_resolve_failed code=%d result=%d ms=%d" % [code, int(res[0]), Time.get_ticks_msec() - t0])
		return ""
	_signed_source = url
	_signed_ms = Time.get_ticks_msec()
	_log("signed_ok code=%d ms=%d" % [code, _signed_ms - t0])
	return _signed_url

func _download_file_fast(url: String, dest: String, headers: PackedStringArray, expected: int) -> int:
	# 4MB 分块 × 6 路并发 Range 下载 + 断点续传：已完成且大小正确的小块直接复用；
	# 每块独立超时（300 秒）和停滞重连（15 秒无新字节就换一条新连接），取消总时长超时。
	var parts_dir: String = dest + ".parts"
	DirAccess.make_dir_recursive_absolute(parts_dir)
	var count: int = int(ceili(float(expected) / float(CHUNK_SIZE)))
	_parts.clear()
	_parts_done = 0
	_parts_failed = false
	_parts_queue.clear()
	_retry_count = 0
	_parts_chunk_count = count
	for i in range(count):
		var start: int = i * CHUNK_SIZE
		var size: int = mini(CHUNK_SIZE, expected - start)
		var path: String = _part_path(parts_dir, i)
		var part: Dictionary = {"index": i, "start": start, "size": size, "path": path, "state": "queued", "tries": 0, "req": null, "last_got": 0, "last_ms": 0, "result": - 1, "code": 0}
		if _file_size(path) == size:
			part["state"] = "done"
			_parts_done += size
		else:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
			_parts_queue.append(i)
		_parts.append(part)
	_log("chunked_begin file=%s bytes=%d chunks=%d pending=%d parallel=%d" % [dest.get_file(), expected, count, _parts_queue.size(), CHUNK_PARALLEL])
	if _parts_queue.is_empty():
		var merged_now: int = _merge_parts(dest, parts_dir, count)
		_parts_chunk_count = 0
		return merged_now
	var t_begin: int = Time.get_ticks_msec()
	var resolve_failures: int = 0
	while _parts_done < expected and not _parts_failed:
		var now_ms: int = Time.get_ticks_msec()
		if _signed_url == "" or _signed_source != url or now_ms - _signed_ms > SIGNED_REFRESH_MS:
			_signed_url = ""
			var ok_url: String = await _resolve_signed(url, headers)
			if ok_url == "":
				resolve_failures += 1
				if resolve_failures >= 4:
					_parts_failed = true
					_log("chunked_resolve_gave_up tries=%d" % resolve_failures)
					break
				await get_tree().create_timer(1.5).timeout
				continue
			resolve_failures = 0
		# 补充并发到 CHUNK_PARALLEL
		var active: int = 0
		for p0 in _parts:
			if str(p0["state"]) == "active":
				active += 1
		while active < CHUNK_PARALLEL and not _parts_queue.is_empty() and not _parts_failed:
			var idx: int = int(_parts_queue.pop_front())
			var p: Dictionary = _parts[idx]
			if str(p["state"]) == "done":
				continue
			p["tries"] = int(p["tries"]) + 1
			if int(p["tries"]) > CHUNK_MAX_TRIES:
				p["state"] = "failed"
				_parts_failed = true
				_log("chunk_gave_up %d tries=%d" % [idx, int(p["tries"])])
				break
			var req: HTTPRequest = HTTPRequest.new()
			req.timeout = CHUNK_TIMEOUT
			req.max_redirects = 0
			req.download_file = str(p["path"])
			add_child(req)
			var s: int = int(p["start"])
			var e: int = s + int(p["size"]) - 1
			var err: int = req.request(_signed_url, PackedStringArray(["Range: bytes=%d-%d" % [s, e]]))
			if err != OK:
				req.queue_free()
				p["state"] = "queued"
				_chunk_retry(p, "request_err_%d" % err)
				continue
			p["req"] = req
			p["state"] = "active"
			p["last_got"] = 0
			p["last_ms"] = Time.get_ticks_msec()
			p["result"] = - 1
			p["code"] = 0
			var this_req: HTTPRequest = req
			var bound: Dictionary = p
			req.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void :
				if bound["req"] == this_req:
					bound["result"] = result
					bound["code"] = code
			)
			active += 1
		await get_tree().create_timer(0.05).timeout
		# 检查活动分块
		now_ms = Time.get_ticks_msec()
		for p in _parts:
			if str(p["state"]) != "active":
				continue
			var r: HTTPRequest = p["req"]
			if int(p["result"]) >= 0:
				var res_b: int = int(p["result"])
				var code_b: int = int(p["code"])
				if is_instance_valid(r):
					r.queue_free()
				p["req"] = null
				if res_b == HTTPRequest.RESULT_SUCCESS and (code_b == 200 or code_b == 206) and _file_size(str(p["path"])) == int(p["size"]):
					p["state"] = "done"
					_parts_done += int(p["size"])
				else:
					if code_b == 401 or code_b == 403 or code_b == 404:
						_signed_url = ""
					_chunk_retry(p, "result=%d code=%d" % [res_b, code_b])
			else:
				var got: int = int(r.get_downloaded_bytes()) if is_instance_valid(r) else 0
				if got > int(p["last_got"]):
					p["last_got"] = got
					p["last_ms"] = now_ms
				elif now_ms - int(p["last_ms"]) > CHUNK_STALL_MS:
					if is_instance_valid(r):
						r.queue_free()
					p["req"] = null
					_signed_url = ""
					_chunk_retry(p, "stall_%ds" % int(CHUNK_STALL_MS / 1000))
	if _parts_failed:
		# 收尾：释放还在跑的分块（已完成的保留，下次可续传）
		for p in _parts:
			if str(p["state"]) == "active" and p["req"] != null and is_instance_valid(p["req"]):
				(p["req"] as HTTPRequest).queue_free()
			p["req"] = null
		_parts_chunk_count = 0
		_log("chunked_failed done=%d/%d" % [_parts_done, expected])
		return ERR_CANT_CONNECT
	var merged: int = _merge_parts(dest, parts_dir, count)
	_parts_chunk_count = 0
	_parts.clear()
	_log("chunked_done bytes=%d ms=%d avg_kbps=%.0f retries=%d" % [expected, Time.get_ticks_msec() - t_begin, float(expected) / 1024.0 / maxf(0.001, float(Time.get_ticks_msec() - t_begin) / 1000.0), _retry_count])
	return merged

func _chunk_retry(part: Dictionary, why: String) -> void:
	# 分块失败/卡住：删掉半截文件，重新排队；超过上限则整体失败（已完成分块保留供续传）。
	DirAccess.remove_absolute(str(part["path"]))
	part["tries"] = int(part["tries"]) + 1
	_retry_count += 1
	part["state"] = "queued"
	part["last_got"] = 0
	part["result"] = - 1
	_log("chunk_retry %d tries=%d reason=%s" % [int(part["index"]), int(part["tries"]), why])
	if int(part["tries"]) > CHUNK_MAX_TRIES:
		part["state"] = "failed"
		_parts_failed = true
		_log("chunk_gave_up %d" % int(part["index"]))
	else:
		_parts_queue.append(int(part["index"]))

func _merge_parts(dest: String, parts_dir: String, count: int) -> int:
	var out: FileAccess = FileAccess.open(dest, FileAccess.WRITE)
	if out == null:
		return ERR_CANT_CREATE
	for i in range(count):
		var path: String = _part_path(parts_dir, i)
		var f: FileAccess = FileAccess.open(path, FileAccess.READ)
		if f == null:
			out.close()
			return ERR_FILE_CANT_OPEN
		var remaining: int = f.get_length()
		while remaining > 0:
			var buf: PackedByteArray = f.get_buffer(mini(1048576, remaining))
			if buf.is_empty():
				break
			out.store_buffer(buf)
			remaining -= buf.size()
		f.close()
	out.close()
	for i in range(count):
		DirAccess.remove_absolute(_part_path(parts_dir, i))
	DirAccess.remove_absolute(parts_dir)
	_log("chunked_merged %s bytes=%d" % [dest.get_file(), _file_size(dest)])
	return OK

func _download_file(url: String, dest: String, headers: PackedStringArray) -> int:
	var req: HTTPRequest = HTTPRequest.new()
	req.timeout = DOWNLOAD_TIMEOUT
	req.max_redirects = 10
	req.download_file = dest
	add_child(req)
	_active_request = req
	var err: int = req.request(url, headers)
	if err != OK:
		_active_request = null
		req.queue_free()
		return err
	var res: Array = await req.request_completed
	if req == _active_request:
		_active_request = null
	req.queue_free()
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS:
		return int(res[0])
	var code: int = int(res[1])
	if code < 200 or code >= 300:
		return ERR_CANT_CONNECT
	return OK

func _process(_delta: float) -> void:
	if status != "downloading" or _progress_bar == null:
		return
	var got_total: int = 0
	if _parts_chunk_count > 0:
		# 分块并发下载：进行中的各分块字节数相加。
		var inflight: int = 0
		for part in _parts:
			if str(part["state"]) == "active":
				var req_v: Variant = part["req"]
				if req_v != null and is_instance_valid(req_v):
					inflight += int((req_v as HTTPRequest).get_downloaded_bytes())
		got_total = _file_done_bytes + _parts_done + inflight
	else:
		if _active_request == null:
			return
		var current: int = int(_active_request.get_downloaded_bytes())
		if _current_expected <= 0:
			var body_size: int = int(_active_request.get_body_size())
			if body_size > 0:
				_current_expected = body_size
		got_total = _file_done_bytes + current
	var now_ms: int = Time.get_ticks_msec()
	if _speed_ms == 0:
		_speed_ms = now_ms
		_speed_bytes = got_total
	else:
		var dt: int = now_ms - _speed_ms
		if dt >= 500:
			var inst: float = float(got_total - _speed_bytes) / (float(dt) / 1000.0)
			_speed_bps = inst if _speed_bps <= 0.0 else lerpf(_speed_bps, maxf(inst, 0.0), 0.35)
			_speed_ms = now_ms
			_speed_bytes = got_total
	var total_est: int = maxi(_total_bytes, _file_done_bytes + maxi(_current_expected, 1))
	var pct_val: float = clampf(float(got_total) / float(total_est) * 100.0, 0.0, 99.5)
	_progress_bar.value = pct_val
	var current_file: int = mini(_file_index + 1, _file_count)
	var got_mb: float = got_total / 1048576.0
	var total_mb: float = _total_bytes / 1048576.0 if _total_bytes > 0 else 0.0
	var detail: String = ""
	if total_mb > 0.0:
		detail = "第 %d / %d 个文件 · %.1f / %.1f MB" % [current_file, _file_count, got_mb, total_mb]
	else:
		detail = "第 %d / %d 个文件 · %.1f MB" % [current_file, got_mb]
	if _speed_bps >= 1048576.0:
		detail += " · %.1f MB/s" % (_speed_bps / 1048576.0)
	elif _speed_bps >= 1024.0:
		detail += " · %.0f KB/s" % (_speed_bps / 1024.0)
	if _retry_count > 0:
		detail += " · 已自动重连 %d 次（断点续传）" % _retry_count
	_progress_detail.text = detail

func _fail_download(message: String) -> void:
	_log("download_failed " + message)
	error_text = message
	status = "available"
	_refresh_badge()
	if _progress_layer != null:
		_progress_layer.hide()
	_show_prompt("更新下载失败", message + "\n请检查网络连接后点击“立即更新”重试。")

func _file_size(path: String) -> int:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return 0
	var size: int = f.get_length()
	f.close()
	return size

func _sha256_file(path: String) -> String:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	var length: int = f.get_length()
	while f.get_position() < length:
		var chunk: PackedByteArray = f.get_buffer(mini(1048576, length - f.get_position()))
		if chunk.is_empty():
			break
		ctx.update(chunk)
	f.close()
	return ctx.finish().hex_encode()

func _remove_dir_recursive(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	var d: DirAccess = DirAccess.open(path)
	if d == null:
		return
	d.include_hidden = true
	d.list_dir_begin()
	var name: String = d.get_next()
	while name != "":
		if name != "." and name != "..":
			var full: String = path.path_join(name)
			if d.current_is_dir():
				_remove_dir_recursive(full)
			else:
				DirAccess.remove_absolute(full)
		name = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(path)

func _launch_apply_script(staging_dir: String) -> void:
	status = "applying"
	_refresh_badge()
	if _progress_layer != null:
		_progress_title.text = "下载完成，正在重启更新…"
		_progress_detail.text = "请稍候，游戏会自动关闭并重新打开。"
		_progress_bar.value = 100.0
	var exe_path: String = OS.get_executable_path()
	var exe_name: String = exe_path.get_file()
	var install_dir: String = exe_path.get_base_dir()
	var updates_dir: String = ProjectSettings.globalize_path("user://updates")
	var script_path: String = updates_dir.path_join("apply_update.ps1")
	var script_text: String = """param(
  [int]$GamePid,
  [string]$InstallDir,
  [string]$StagedDir,
  [string]$ExeName,
  [string]$Version,
  [string]$LogFile
)
$ErrorActionPreference = 'Stop'
function Log($m) {
  try { Add-Content -LiteralPath $LogFile -Value ("$(Get-Date -Format o) $m") -Encoding UTF8 } catch {}
}
function CopyRetry($src, $dst) {
  # Retry briefly if Windows has not released the file handle yet.
  for ($i = 0; $i -lt 30; $i++) {
    try {
      Copy-Item -LiteralPath $src -Destination $dst -Force -ErrorAction Stop
      return
    } catch {
      Start-Sleep -Milliseconds 300
    }
  }
  Copy-Item -LiteralPath $src -Destination $dst -Force -ErrorAction Stop
}
function RenameRetry($src, $newName) {
  for ($i = 0; $i -lt 30; $i++) {
    try {
      Rename-Item -LiteralPath $src -NewName $newName -ErrorAction Stop
      return $true
    } catch {
      Start-Sleep -Milliseconds 300
    }
  }
  return $false
}
function VersionedName([string]$Name, [string]$VersionText, [bool]$IsFile) {
  $ver = "v" + $VersionText
  if ($IsFile) {
    $base = [IO.Path]::GetFileNameWithoutExtension($Name)
    $ext = [IO.Path]::GetExtension($Name)
    $m = [regex]::Match($base, 'v[0-9]+(?:[.][0-9]+)*')
    if ($m.Success) {
      $base = $base.Substring(0, $m.Index) + $ver + $base.Substring($m.Index + $m.Length)
    } else {
      $base = $base + "-" + $ver
    }
    return $base + $ext
  }
  $m = [regex]::Match($Name, 'v[0-9]+(?:[.][0-9]+)*')
  if ($m.Success) {
    return $Name.Substring(0, $m.Index) + $ver + $Name.Substring($m.Index + $m.Length)
  }
  return $Name + "-" + $ver
}
Log "apply_start pid=$GamePid exe=$ExeName dir=$InstallDir target=v$Version"
$InstallDir = [IO.Path]::GetFullPath($InstallDir)
$StagedDir = [IO.Path]::GetFullPath($StagedDir)
$originalInstallDir = $InstallDir
$backupRoot = Join-Path $env:TEMP ("LucidSnookerUpdateBackup_" + $GamePid)
$backupDir = Join-Path $backupRoot "files"
$originalExeName = $ExeName
$finalExeName = $ExeName
$newExeName = VersionedName $ExeName $Version $true
try {
  $deadline = (Get-Date).AddSeconds(45)
  while (Get-Process -Id $GamePid -ErrorAction SilentlyContinue) {
    if ((Get-Date) -gt $deadline) { throw 'timeout waiting for game exit' }
    Start-Sleep -Milliseconds 200
  }
  Start-Sleep -Milliseconds 900
  if (Test-Path -LiteralPath $backupDir) { Remove-Item -LiteralPath $backupDir -Recurse -Force -ErrorAction SilentlyContinue }
  New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
  Get-ChildItem -LiteralPath $InstallDir -Directory -Filter '_backup_v*' -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
  $oldExePath = Join-Path $InstallDir $ExeName
  $oldPckFiles = @(Get-ChildItem -LiteralPath $InstallDir -File -Filter '*.pck' -ErrorAction SilentlyContinue)
  foreach ($p in $oldPckFiles) {
    CopyRetry $p.FullName (Join-Path $backupDir $p.Name)
  }
  if (Test-Path -LiteralPath $oldExePath) {
    CopyRetry $oldExePath (Join-Path $backupDir $ExeName)
  }
  # Rename the exe first so the PCK can be named after its final base name.
  if ($newExeName -ine $ExeName) {
    $targetExePath = Join-Path $InstallDir $newExeName
    if (Test-Path -LiteralPath $targetExePath) {
      Log "exe_target_exists $newExeName"
    } elseif (Test-Path -LiteralPath $oldExePath) {
      if (RenameRetry $oldExePath $newExeName) {
        $finalExeName = $newExeName
        Log "exe_renamed $ExeName -> $newExeName"
      } else {
        Log "exe_rename_failed $ExeName"
      }
    }
  }
  $finalBase = [IO.Path]::GetFileNameWithoutExtension($finalExeName)
  $finalPckName = $finalBase + ".pck"
  $files = @(Get-ChildItem -LiteralPath $StagedDir -File)
  foreach ($f in $files) {
    $destName = $f.Name
    if ($f.Extension -ieq '.pck') { $destName = $finalPckName }
    $dest = Join-Path $InstallDir $destName
    CopyRetry $f.FullName $dest
    Log "copied $($f.Name) -> $destName size=$($f.Length)"
  }
  foreach ($p in $oldPckFiles) {
    if ($p.Name -ine $finalPckName) {
      Remove-Item -LiteralPath (Join-Path $InstallDir $p.Name) -Force -ErrorAction SilentlyContinue
      Log "old_pck_removed $($p.Name)"
    }
  }
  $currentFolderName = Split-Path -Path $InstallDir -Leaf
  $newFolderName = VersionedName $currentFolderName $Version $false
  if ($newFolderName -ine $currentFolderName) {
    $targetFolder = Join-Path (Split-Path -Path $InstallDir -Parent) $newFolderName
    if (Test-Path -LiteralPath $targetFolder) {
      Log "folder_target_exists $newFolderName"
    } elseif (RenameRetry $InstallDir $newFolderName) {
      $InstallDir = $targetFolder
      Log "folder_renamed $currentFolderName -> $newFolderName"
    } else {
      Log "folder_rename_failed $currentFolderName"
    }
  }
  $launchPath = Join-Path $InstallDir $finalExeName
  Log "launch_new $finalExeName dir=$InstallDir"
  Start-Process -FilePath $launchPath -WorkingDirectory $InstallDir
  Remove-Item -LiteralPath $backupRoot -Recurse -Force -ErrorAction SilentlyContinue
  Log "apply_done version=$Version exe=$finalExeName folder=$(Split-Path -Path $InstallDir -Leaf)"
} catch {
  Log "apply_error $($_.Exception.Message)"
  $restoreDir = $InstallDir
  if (-not (Test-Path -LiteralPath $restoreDir)) { $restoreDir = $originalInstallDir }
  $backupFiles = @(Get-ChildItem -LiteralPath $backupDir -File -ErrorAction SilentlyContinue)
  foreach ($f in $backupFiles) {
    try {
      CopyRetry $f.FullName (Join-Path $restoreDir $f.Name)
      Log "restored $($f.Name)"
    } catch {}
  }
  Get-ChildItem -LiteralPath $restoreDir -File -Filter '*.pck' -ErrorAction SilentlyContinue | Where-Object { $backupFiles.Name -notcontains $_.Name } | ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue }
  if ($finalExeName -ine $originalExeName) {
    try { Remove-Item -LiteralPath (Join-Path $restoreDir $finalExeName) -Force -ErrorAction SilentlyContinue } catch {}
  }
  try {
    Start-Process -FilePath (Join-Path $restoreDir $originalExeName) -WorkingDirectory $restoreDir
    Log "relaunch_old"
  } catch {}
  Remove-Item -LiteralPath $backupRoot -Recurse -Force -ErrorAction SilentlyContinue
}
"""
	# Write UTF-8 with BOM so Windows PowerShell 5.1 never mis-decodes the script on non-UTF-8 locales.
	var sf: FileAccess = FileAccess.open(script_path, FileAccess.WRITE)
	if sf == null:
		_fail_download("无法写入更新脚本，请检查磁盘权限。")
		return
	sf.store_buffer(PackedByteArray([0xEF, 0xBB, 0xBF]))
	sf.store_buffer(script_text.to_utf8_buffer())
	sf.close()
	var apply_log: String = updates_dir.path_join("apply.log")
	var args: PackedStringArray = PackedStringArray([
		"-NoProfile",
		"-ExecutionPolicy", "Bypass",
		"-WindowStyle", "Hidden",
		"-File", script_path,
		"-GamePid", str(OS.get_process_id()),
		"-InstallDir", install_dir,
		"-StagedDir", staging_dir,
		"-ExeName", exe_name,
		"-Version", latest_version,
		"-LogFile", apply_log,
	])
	var pid: int = OS.create_process("powershell.exe", args, false)
	_log("apply_script_started pid=%d script=%s" % [pid, script_path])
	if pid <= 0:
		status = "available"
		_refresh_badge()
		if _progress_layer != null:
			_progress_layer.hide()
		_show_prompt("更新启动失败", "无法启动更新脚本，请稍后重试。")
		return
	await get_tree().create_timer(0.9).timeout
	get_tree().quit(0)