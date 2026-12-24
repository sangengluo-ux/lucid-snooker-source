extends Window

signal play_layout(title: String, points: Array[Vector2], values: Array[int])
const Table: = preload("res://table_physics.gd")
const FILE: = "user://player_library.cfg"
const NAMES: = ["白", "红", "黄", "绿", "棕", "蓝", "粉", "黑"]
const COLORS: = [Color.IVORY, Color.CRIMSON, Color.GOLD, Color.FOREST_GREEN, Color.SADDLE_BROWN, Color.ROYAL_BLUE, Color.HOT_PINK, Color.BLACK]
var data: = ConfigFile.new()
var points: Array[Vector2] = [Vector2(-1, 0)]
var values: Array[int] = [0]
var board: Control
var palette: = OptionButton.new()
var names: = OptionButton.new()
var title_field: = LineEdit.new()
var feedback: = Label.new()
var layout_box: = VBoxContainer.new()
var dragging: = -1
var loaded_ok: = true
var camera_setting: = OptionButton.new()
var debug_view: = OptionButton.new()

func _ready() -> void :
	title = "参数与个人球型"
	size = Vector2i(720, 535)
	transient = true
	exclusive = true
	close_requested.connect(hide)
	var result: = data.load(FILE)
	loaded_ok = result == OK or result == ERR_FILE_NOT_FOUND
	var margin: = MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	var body: = VBoxContainer.new()
	margin.add_child(body)
	var settings: = HBoxContainer.new()
	body.add_child(settings)
	for item in ["特写镜头：开", "特写镜头：关", "特写镜头：仅首次"]:
		camera_setting.add_item(item)
	settings.add_child(camera_setting)
	for item in ["调试视图", "预览 B · 长台", "预览 A · 薄球", "袋口边界 · F3"]:
		debug_view.add_item(item)
	settings.add_child(debug_view)
	body.add_child(layout_box)
	var tools: = HBoxContainer.new()
	layout_box.add_child(tools)
	for label in NAMES:
		palette.add_item(label + "球")
	palette.select(1)
	tools.add_child(palette)
	title_field.placeholder_text = "个人球型名称"
	title_field.max_length = 40
	title_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.add_child(title_field)
	_button(tools, "保存球型", _save_layout)
	var presets: = HBoxContainer.new()
	layout_box.add_child(presets)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	presets.add_child(names)
	_button(presets, "载入球型", _load_layout)
	_button(presets, "开始练习", _play)
	board = Control.new()
	board.custom_minimum_size = Vector2(0, 330)
	layout_box.add_child(board)
	board.draw.connect(_draw_board)
	board.gui_input.connect(_board_input)
	body.add_child(feedback)
	_reload_names()

func open(training: bool) -> void :
	layout_box.visible = training
	size = Vector2i(720, 535 if training else 150)
	feedback.text = "左键放球或拖动，右键移除目标球。" if training else "配置包含瞄向、力度、杆法、机位、运镜和音乐。"
	dragging = -1
	popup_centered()

func _button(parent: Control, caption: String, action: Callable) -> void :
	var button: = Button.new()
	button.text = caption
	parent.add_child(button)
	button.pressed.connect(action)

func store_value(section: String, key: String, value: Variant) -> bool:
	if not loaded_ok:
		feedback.text = "读取存档失败，请检查存档文件。"
		return false
	var snapshot: = data.encode_to_text()
	data.set_value(section, key, value)
	var err: = data.save(FILE + ".tmp")
	if err == OK:
		err = DirAccess.rename_absolute(ProjectSettings.globalize_path(FILE + ".tmp"), ProjectSettings.globalize_path(FILE))
	if err != OK:
		data.clear()
		data.parse(snapshot)
		feedback.text = "写入失败：" + error_string(err)
	return err == OK

func _reload_names() -> void :
	names.clear()
	if data.has_section("layouts"):
		for key in data.get_section_keys("layouts"):
			names.add_item(key)

func _save_layout() -> void :
	var key: = title_field.text.strip_edges()
	if key.is_empty() or key.contains("=") or key.contains("[") or key.contains("]") or key.contains(";") or key.contains("#") or key.contains("\""):
		feedback.text = "请输入名称，避开引号、等号、分号和方括号。"
		return
	if points.size() < 2:
		feedback.text = "至少放置一颗目标球。"
		return
	if store_value("layouts", key, {"points": points.duplicate(), "values": values.duplicate()}):
		_reload_names()
		names.select(Array(data.get_section_keys("layouts")).find(key))
		feedback.text = "已保存 · " + key

func _load_layout() -> void :
	if names.selected < 0:
		return
	var key: = names.get_item_text(names.selected)
	var saved = data.get_value("layouts", key)
	if not saved is Dictionary or not saved.get("points") is Array or not saved.get("values") is Array:
		return
	var pos: Array = saved.points
	var balls: Array = saved.values
	if pos.size() < 2 or pos.size() != balls.size() or balls[0] != 0:
		return
	for i in pos.size():
		if not pos[i] is Vector2 or not balls[i] is int or balls[i] < 0 or balls[i] > 7:
			return
	points.assign(pos)
	values.assign(balls)
	title_field.text = key
	board.queue_redraw()
	feedback.text = "已载入 · " + key

func _play() -> void :
	if points.size() < 2:
		feedback.text = "至少放置一颗目标球。"
		return
	hide()
	play_layout.emit(title_field.text.strip_edges(), points.duplicate(), values.duplicate())

func _scale_factor() -> float:
	return minf((board.size.x - 24) / (2 * Table.HALF_LENGTH), (board.size.y - 16) / (2 * Table.HALF_WIDTH))

func _draw_board() -> void :
	var scale_factor: = _scale_factor()
	var half: = Vector2(Table.HALF_LENGTH, Table.HALF_WIDTH) * scale_factor
	var center: = board.size * 0.5
	board.draw_rect(Rect2(center - half, 2 * half), Color("#246c49"))
	for hole in Table.POCKETS:
		board.draw_circle(center + hole * scale_factor, 8, Color("#101813"))
	for i in points.size():
		var at: = center + points[i] * scale_factor
		board.draw_circle(at, Table.BALL_RADIUS * scale_factor + 1, Color("#172120"))
		board.draw_circle(at, Table.BALL_RADIUS * scale_factor, COLORS[values[i]], true, -1, true)

func _board_input(event: InputEvent) -> void :
	if not event is InputEventMouse:
		return
	var at: Vector2 = (event.position - board.size * 0.5) / _scale_factor()
	var index: = -1
	for i in points.size():
		if points[i].distance_to(at) <= Table.BALL_RADIUS * 1.5:
			index = i
			break
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and index > 0:
			points.remove_at(index)
			values.remove_at(index)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			dragging = index if event.pressed else -1
			if event.pressed and index < 0:
				if palette.selected == 0:
					dragging = 0
				elif _free(at, -1):
					points.append(at)
					values.append(palette.selected)
					dragging = points.size() - 1
	if dragging >= 0 and event.button_mask & MOUSE_BUTTON_MASK_LEFT and _free(at, dragging):
		points[dragging] = at
	board.queue_redraw()

func _free(at: Vector2, exclude: int) -> bool:
	if absf(at.x) > Table.HALF_LENGTH - Table.BALL_RADIUS or absf(at.y) > Table.HALF_WIDTH - Table.BALL_RADIUS:
		return false
	for i in points.size():
		if i != exclude and points[i].distance_to(at) <= 2 * Table.BALL_RADIUS:
			return false
	return true
