## 网络对战大厅界面：创建/加入房间、显示 6 位房间码、等待对手、开始比赛。
extends Control

signal start_match_requested(payload: Dictionary)
signal closed

const GOLD: = Color("#f0d2a0")
const TEXT: = Color("#edf3f2")
const MUTED: = Color("#9fb4b5")
const ERROR: = Color("#ff9b8a")
const TEAL: = Color("#1b7d70")
const TEAL_HOVER: = Color("#27998a")

var _bg: ColorRect
var _card: PanelContainer
var _name_edit: LineEdit
var _code_edit: LineEdit
var _create_button: Button
var _join_button: Button
var _back_button: Button
var _copy_button: Button
var _start_button: Button
var _frames_option: OptionButton
var _home_box: VBoxContainer
var _room_box: VBoxContainer
var _frames_row: HBoxContainer
var _code_label: Label
var _waiting_label: Label
var _status_label: Label
var _font: SystemFont
var _code_font: SystemFont
var _leaving_ui: bool = false
var _busy_local: bool = true

func _ready() -> void :
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 50
	visible = false
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC"])
	_code_font = SystemFont.new()
	_code_font.font_names = PackedStringArray(["Arial", "Microsoft YaHei UI"])
	_code_font.font_weight = 800
	_build_ui()
	Online.state_changed.connect(_on_online_state_changed)
	Online.room_closed.connect(_on_room_closed)

func _build_ui() -> void :
	_bg = ColorRect.new()
	_bg.color = Color("#06121bfa")
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bg)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var edge_top := ColorRect.new()
	edge_top.color = Color("#c8a86855")
	edge_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(edge_top)
	edge_top.anchor_left = 0.0
	edge_top.anchor_right = 1.0
	edge_top.anchor_top = 0.069
	edge_top.anchor_bottom = 0.069
	edge_top.offset_bottom = 1

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(670, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0a222df2")
	style.border_color = Color("#b8a26a88")
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 46
	style.content_margin_right = 46
	style.content_margin_top = 34
	style.content_margin_bottom = 30
	style.shadow_color = Color("#00000080")
	style.shadow_size = 18
	_card.add_theme_stylebox_override("panel", style)
	center.add_child(_card)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	_card.add_child(root)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 14)
	root.add_child(title_row)
	var title := _label("网络对战", 34, GOLD)
	title_row.add_child(title)
	var badge := Label.new()
	badge.text = "免费直连 · 无需注册"
	badge.add_theme_font_override("font", _font)
	badge.add_theme_font_size_override("font_size", 14)
	badge.add_theme_color_override("font_color", Color("#0a222d"))
	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color = Color("#e7c984")
	badge_style.set_corner_radius_all(4)
	badge_style.content_margin_left = 10
	badge_style.content_margin_right = 10
	badge_style.content_margin_top = 3
	badge_style.content_margin_bottom = 3
	badge.add_theme_stylebox_override("normal", badge_style)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(badge)

	var subtitle := _label("朋友只需要打开同一个游戏，输入房间码即可。不用装 VPN、不用注册账号，也不占用房主之外任何人的电脑。", 14, MUTED)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.custom_minimum_size.x = 560
	root.add_child(subtitle)

	var rule := ColorRect.new()
	rule.color = Color("#c8a86844")
	rule.custom_minimum_size.y = 1
	root.add_child(rule)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 12)
	root.add_child(name_row)
	var name_label := _label("你的昵称", 16, Color("#c9dacd"))
	name_label.custom_minimum_size.x = 96
	name_row.add_child(name_label)
	_name_edit = LineEdit.new()
	_name_edit.max_length = 10
	_name_edit.placeholder_text = "输入昵称（最多 10 个字）"
	_name_edit.text = "锤锤"
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.custom_minimum_size.y = 44
	_style_line_edit(_name_edit, 19)
	name_row.add_child(_name_edit)

	_home_box = VBoxContainer.new()
	_home_box.add_theme_constant_override("separation", 14)
	root.add_child(_home_box)
	_create_button = _make_button("创建房间", true)
	_create_button.custom_minimum_size.y = 52
	_create_button.pressed.connect(_on_create_pressed)
	_home_box.add_child(_create_button)

	var or_row := HBoxContainer.new()
	or_row.add_theme_constant_override("separation", 12)
	_home_box.add_child(or_row)
	var line_l := ColorRect.new()
	line_l.color = Color("#ffffff20")
	line_l.custom_minimum_size.y = 1
	line_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	or_row.add_child(line_l)
	var or_label := _label("或者加入朋友的房间", 14, MUTED)
	or_row.add_child(or_label)
	var line_r := ColorRect.new()
	line_r.color = Color("#ffffff20")
	line_r.custom_minimum_size.y = 1
	line_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line_r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	or_row.add_child(line_r)

	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 12)
	_home_box.add_child(join_row)
	_code_edit = LineEdit.new()
	_code_edit.max_length = 6
	_code_edit.placeholder_text = "6 位数字房间码"
	_code_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_edit.custom_minimum_size.y = 52
	_style_line_edit(_code_edit, 26)
	_code_edit.add_theme_font_override("font", _code_font)
	_code_edit.add_theme_font_size_override("font_size", 26)
	_code_edit.text_submitted.connect( func(_t: String) -> void : _on_join_pressed())
	join_row.add_child(_code_edit)
	_join_button = _make_button("加入房间", false)
	_join_button.custom_minimum_size.x = 170
	_join_button.custom_minimum_size.y = 52
	_join_button.pressed.connect(_on_join_pressed)
	join_row.add_child(_join_button)

	_room_box = VBoxContainer.new()
	_room_box.add_theme_constant_override("separation", 10)
	_room_box.visible = false
	root.add_child(_room_box)
	var code_hint := _label("房间码（告诉朋友）", 15, MUTED)
	code_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_room_box.add_child(code_hint)
	_code_label = _label("------", 54, GOLD)
	_code_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code_label.add_theme_font_override("font", _code_font)
	_code_label.add_theme_constant_override("outline_size", 0)
	_room_box.add_child(_code_label)

	_frames_row = HBoxContainer.new()
	_frames_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_frames_row.add_theme_constant_override("separation", 12)
	_room_box.add_child(_frames_row)
	var frames_label := _label("比赛局数", 15, Color("#c9dacd"))
	_frames_row.add_child(frames_label)
	_frames_option = OptionButton.new()
	for item in [[1, "1 局 1 胜"], [3, "3 局 2 胜"], [5, "5 局 3 胜"]]:
		_frames_option.add_item(item[1], item[0])
	_frames_option.select(1)
	_frames_option.custom_minimum_size = Vector2(180, 38)
	_style_option(_frames_option)
	_frames_row.add_child(_frames_option)

	_waiting_label = _label("等待朋友加入…", 17, TEXT)
	_waiting_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_waiting_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_room_box.add_child(_waiting_label)

	var room_actions := HBoxContainer.new()
	room_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	room_actions.add_theme_constant_override("separation", 14)
	_room_box.add_child(room_actions)
	_copy_button = _make_button("复制房间码", false)
	_copy_button.custom_minimum_size = Vector2(180, 48)
	_copy_button.pressed.connect(_on_copy_pressed)
	room_actions.add_child(_copy_button)
	_start_button = _make_button("开始比赛", true)
	_start_button.custom_minimum_size = Vector2(200, 48)
	_start_button.pressed.connect(_on_start_pressed)
	room_actions.add_child(_start_button)

	_status_label = _label("", 15, MUTED)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.custom_minimum_size = Vector2(560, 42)
	root.add_child(_status_label)

	_back_button = _make_button("返回主菜单", false)
	_back_button.custom_minimum_size.y = 42
	_back_button.pressed.connect(_on_back_pressed)
	root.add_child(_back_button)

func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _style_line_edit(edit: LineEdit, font_size: int) -> void :
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#04141c")
	normal.border_color = Color("#42636a")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	edit.add_theme_stylebox_override("normal", normal)
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = Color("#e0c896")
	focus.bg_color = Color("#061b25")
	edit.add_theme_stylebox_override("focus", focus)
	edit.add_theme_font_override("font", _font)
	edit.add_theme_font_size_override("font_size", font_size)
	edit.add_theme_color_override("font_color", TEXT)
	edit.add_theme_color_override("font_placeholder_color", Color("#7a9296"))
	edit.add_theme_color_override("caret_color", GOLD)

func _make_button(text: String, primary: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size.y = 44
	button.add_theme_font_override("font", _font)
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", Color("#fff7e8") if primary else TEXT)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_focus_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color("#6f8588"))
	var normal := StyleBoxFlat.new()
	normal.bg_color = TEAL if primary else Color("#10303a")
	normal.border_color = Color("#e0c896") if primary else Color("#42636a")
	normal.border_width_bottom = 2
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 20
	normal.content_margin_right = 20
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = TEAL_HOVER if primary else Color("#17454b")
	hover.border_color = Color("#ffe3a8")
	for state in ["hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, hover)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color("#183039")
	disabled.border_color = Color("#31464b")
	button.add_theme_stylebox_override("disabled", disabled)
	return button

func _style_option(option: OptionButton) -> void :
	option.add_theme_font_override("font", _font)
	option.add_theme_font_size_override("font_size", 17)
	option.add_theme_color_override("font_color", TEXT)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#10303a")
	normal.border_color = Color("#42636a")
	normal.border_width_bottom = 2
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	option.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#17454b")
	hover.border_color = Color("#e0c896")
	for state in ["hover", "pressed", "focus"]:
		option.add_theme_stylebox_override(state, hover)

func open() -> void :
	visible = true
	_code_edit.text = ""
	_leaving_ui = false
	if not Online.is_in_room() and not Online.busy:
		Online.status_text = ""
		Online.last_error = ""
	_sync()
	if not Online.is_in_room():
		_name_edit.grab_focus()

func close_now() -> void :
	visible = false

func _on_online_state_changed() -> void :
	if visible:
		_sync()

func _on_room_closed(message: String) -> void :
	if not visible:
		return
	_sync()
	var clean: String = message.strip_edges()
	if clean != "":
		_show_status(clean, true)

func _show_status(message: String, is_error: bool = false) -> void :
	_status_label.text = message
	_status_label.add_theme_color_override("font_color", ERROR if is_error else MUTED)

func _sync() -> void :
	var active: bool = Online.is_in_room() or Online.busy
	var hosting_view: bool = Online.in_room and Online.is_host
	var joining_view: bool = Online.in_room and not Online.is_host
	_home_box.visible = not Online.in_room
	_room_box.visible = Online.in_room
	_name_edit.editable = not active
	_create_button.disabled = active
	_join_button.disabled = active
	_code_edit.editable = not active
	if hosting_view:
		_code_label.text = Online.room_code if Online.room_code != "" else "------"
		_frames_row.visible = true
		_copy_button.visible = true
		_start_button.visible = true
		_start_button.disabled = Online.busy or Online.guest_name == ""
		var has_guest: bool = Online.guest_name != ""
		_waiting_label.text = ("对手已加入：%s，可以开始比赛了。" % Online.guest_name) if has_guest else "等待朋友加入… 把上面的房间码发给他"
		_waiting_label.add_theme_color_override("font_color", Color("#b9f0c8") if has_guest else TEXT)
	elif joining_view:
		_code_label.text = Online.room_code if Online.room_code != "" else "------"
		_frames_row.visible = false
		_copy_button.visible = false
		_start_button.visible = false
		_waiting_label.text = "已加入 %s 的房间，等待房主开始…" % Online.host_name
		_waiting_label.add_theme_color_override("font_color", TEXT)
	_back_button.text = "取消并返回主菜单" if active else "返回主菜单"
	_back_button.disabled = Online.busy
	if Online.busy:
		_show_status(Online.status_text)
	elif Online.status_text != "":
		var err: bool = Online.last_error != "" and Online.status_text == Online.last_error
		_show_status(Online.status_text, err)
	else:
		_show_status("")

func _on_create_pressed() -> void :
	if Online.busy or Online.is_in_room():
		return
	var nickname: String = Online.sanitize_name(_name_edit.text, "锤锤")
	_name_edit.text = nickname
	await Online.create_room_async(nickname)
	if visible:
		_sync()
		if Online.in_room and Online.room_code != "":
			_show_status("房间已创建，把房间码发给朋友即可。")

func _on_join_pressed() -> void :
	if Online.busy or Online.is_in_room():
		return
	var code: String = _code_edit.text.strip_edges()
	var nickname: String = Online.sanitize_name(_name_edit.text, "球友")
	_name_edit.text = nickname
	if Online.use_eos and (code.length() != 6 or not code.is_valid_int()):
		_show_status("请输入朋友发给你的 6 位数字房间码。", true)
		_code_edit.grab_focus()
		return
	if not Online.use_eos and code == "":
		_show_status("本地测试模式不用填房间码，直接点加入即可。")
	await Online.join_room_async(code, nickname)
	if visible:
		_sync()

func _on_copy_pressed() -> void :
	if Online.room_code == "":
		return
	DisplayServer.clipboard_set(Online.room_code)
	_copy_button.text = "已复制 ✓"
	await get_tree().create_timer(1.5).timeout
	if is_instance_valid(_copy_button):
		_copy_button.text = "复制房间码"

func _on_start_pressed() -> void :
	if not Online.is_host or not Online.in_room or Online.guest_name == "" or Online.busy:
		return
	var payload: Dictionary = {
		host_name = Online.host_name,
		guest_name = Online.guest_name,
		match_frames = _frames_option.get_selected_id(),
	}
	start_match_requested.emit(payload)

func _on_back_pressed() -> void :
	if _leaving_ui:
		return
	_leaving_ui = true
	if Online.is_in_room() or Online.busy:
		await Online.leave_room_async()
	_leaving_ui = false
	visible = false
	closed.emit()

func _input(event: InputEvent) -> void :
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_on_back_pressed()