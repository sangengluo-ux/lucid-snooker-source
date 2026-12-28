extends Control

signal start_game(mode: int, difficulty: int)
signal music_toggle_requested
signal online_requested

const Opponent: = preload("res://computer_player.gd")
const EventType: = preload("res://event_type.gd")
const UI: = preload("res://ui_theme.gd")

const TITLE: = "露西德斯诺克"
const RULE_SECTIONS: = [
	{
		"title": "观察与瞄准", 
		"items": [
			{"keys": ["W"], "label": "起身观察", "text": "按 W 起身锁定瞄向和力度；按住左键拖动绕台，滚轮向指针位置缩放。"}, 
			{"keys": ["鼠标", "← →", "↑ ↓"], "label": "瞄准", "text": "鼠标指向瞄准；入位后 ← / → 微调方向，↑ / ↓ 调镜头高度。"}, 
			{"keys": ["Z", "F", "R"], "label": "对侧与重摆", "text": "Z 对侧瞄准，F 取消拉杆，R 立即重摆。"}, 
		], 
	}, 
	{
		"title": "加塞与出杆", 
		"items": [
			{"keys": ["Alt", "左键"], "label": "加塞", "text": "按住 Alt 并用左键点击或拖动白球选点，也可拖动右侧击球点圆盘。"}, 
			{"keys": ["E", "C"], "label": "扎杆 / 回中", "text": "E 调扎杆高度，C 将击球点回中。"}, 
			{"keys": ["设置"], "label": "出杆方式", "text": "设置里可切换“鼠标推送”和“滚轮+空格”。鼠标推送为按住左键向后拉杆再前送；滚轮模式为滚轮调力度、空格出杆。"}, 
		], 
	}, 
	{
		"title": "白球与犯规处理", 
		"items": [
			{"keys": ["D 区", "左键", "Enter"], "label": "白球落袋", "text": "在 D 区移动鼠标定位，点击左键或按 Enter 确认。"}, 
			{"keys": ["Enter", "F", "G"], "label": "对手犯规", "text": "Enter 接手；F 让对手从当前球位重打；G 复位到犯规前让对手重解（仅在判 Miss 时）。"}, 
			{"keys": ["自由球"], "label": "自由球", "text": "接手且被斯诺克时，从顶部指定一颗球；彩球为球 on 时可用顶部菜单声明本球颜色，自由球按本球分值计分。"}, 
		], 
	}, 
	{
		"title": "计分规则与模式", 
		"items": [
			{"keys": ["规则"], "label": "世锦赛计分", "text": "按世锦赛规则计分与罚分；红彩交替，最后按黄、绿、棕、蓝、粉、黑清彩。"}, 
			{"keys": ["Miss"], "label": "未击中与判负", "text": "未先碰球 on 判犯规并罚分；可以打到本球却未击中判 Foul and a Miss，需要复位重解；连续三次复位后仍未先碰球 on，本局判负。"}, 
			{"keys": ["黑球"], "label": "黑球阶段", "text": "仅剩黑球时首次得分或犯规即结束（平分重摆黑球抽签）。"}, 
			{"keys": ["个人球型"], "label": "个人球型", "text": "自由练习、清彩和蛇彩模式中，进袋球保留在袋里。"}, 
			{"keys": ["网络对战"], "label": "网络对战", "text": "主菜单选择“网络对战”，房主创建房间后把 6 位房间码发给朋友，朋友输入房间码加入。"}, 
		], 
	}, 
]

var main: Control
var cover_art: TextureRect
var secondary_dim: ColorRect
var help: VBoxContainer
var prepare: VBoxContainer
var secondary: CenterContainer
var difficulty: OptionButton
var difficulty_note: Label
var opponent_select: OptionButton
var music_button: Button
var cover_font: = EventType.sans()
var start_button: Button
var opening_player: OptionButton
var frame_count: OptionButton
var version_tag: PanelContainer
var version_tag_label: Label

func _ready() -> void :
	f.font_names = PackedStringArray(["Microsoft YaHei", "Arial"])
	f.font_weight = 800
	f.font_italic = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	cover_font.font_weight = 400
	var ground: = ColorRect.new()
	ground.color = Color("#07090b")
	add_child(ground)
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cover: = Control.new()

	add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover_art = TextureRect.new()
	cover_art.texture = preload("res://championship_cover.png")
	cover_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cover_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.add_child(cover_art)
	cover_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main = Control.new()
	cover.add_child(main)
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.draw.connect(_brand)
	main.resized.connect(main.queue_redraw)
	_cover_hit("快速比赛", 0, show_prepare)
	_cover_hit("网络对战", 1, func() -> void : online_requested.emit())
	_cover_hit("单人练习", 2, func() -> void : start_game.emit(1, 1))
	_cover_hit("球型训练", 3, func() -> void : start_game.emit(2, 1))
	_cover_hit("规则与键位", 4, func() -> void : show_rules(true))
	_cover_hit("退出游戏", 5, func() -> void : get_tree().quit())

	secondary_dim = ColorRect.new()
	secondary_dim.color = Color("#00101644")
	secondary_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(secondary_dim)
	secondary_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	secondary = CenterContainer.new()
	add_child(secondary)
	secondary.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel: = PanelContainer.new()
	panel.custom_minimum_size.x = 860
	panel.add_theme_stylebox_override("panel", _panel())
	secondary.add_child(panel)
	prepare = VBoxContainer.new()
	prepare.add_theme_constant_override("separation", 12)
	add_child(prepare)
	prepare.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	prepare.anchor_left = 0.535
	prepare.anchor_right = 0.925
	prepare.offset_left = 0
	prepare.offset_right = 0
	prepare.offset_top = -260
	prepare.offset_bottom = 260
	prepare.alignment = BoxContainer.ALIGNMENT_CENTER
	secondary_dim.draw.connect(_paint_setup)
	secondary_dim.resized.connect(secondary_dim.queue_redraw)
	_label(prepare, "赛前准备", 30, UI.IVORY)
	_label(prepare, "难度等级", 15, Color("#c9dacd"))
	difficulty = OptionButton.new()
	for item in Opponent.LEVEL_NAMES:
		difficulty.add_item(item)
	difficulty.select(1)
	_style(difficulty)
	prepare.add_child(difficulty)
	difficulty_note = Label.new()
	difficulty_note.text = Opponent.LEVEL_NOTES[1]
	difficulty_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	difficulty_note.custom_minimum_size.x = 510
	difficulty_note.add_theme_font_override("font", cover_font)
	difficulty_note.add_theme_font_size_override("font_size", 13)
	difficulty_note.add_theme_color_override("font_color", Color("#b9cdc4"))
	prepare.add_child(difficulty_note)
	difficulty.item_selected.connect( func(index: int) -> void :
		if difficulty_note != null:
			difficulty_note.text = Opponent.LEVEL_NOTES[clampi(index, 0, Opponent.LEVEL_NOTES.size() - 1)]
	)
	_label(prepare, "对手", 15, Color("#c9dacd"))
	opponent_select = OptionButton.new()
	for opponent_name in Opponent.NAMES:
		opponent_select.add_item(opponent_name)
	opponent_select.select(0)
	_style(opponent_select)
	prepare.add_child(opponent_select)
	var match_options: = HBoxContainer.new()
	match_options.add_theme_constant_override("separation", 14)
	prepare.add_child(match_options)
	var opening_column: = VBoxContainer.new()
	opening_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	match_options.add_child(opening_column)
	_label(opening_column, "首局开球 · 后续轮换", 15, Color("#c9dacd"))
	opening_player = OptionButton.new()
	opening_player.add_item("玩家先开")
	opening_player.add_item("对手先开")
	opening_column.add_child(opening_player)
	_style(opening_player)
	var frames_column: = VBoxContainer.new()
	frames_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	match_options.add_child(frames_column)
	_label(frames_column, "比赛局数", 15, Color("#c9dacd"))
	frame_count = OptionButton.new()
	for count in range(1, 36, 2):
		frame_count.add_item("%d 局 %d 胜" % [count, count / 2 + 1], count)
	frames_column.add_child(frame_count)
	_style(frame_count)
	var actions: = HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	prepare.add_child(actions)
	_button(actions, "返回主菜单", _show_cover)
	start_button = _button(actions, "开球", func() -> void : start_game.emit(0, difficulty.selected), "primary", 17)
	start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(prepare, "游戏原创内容归锤锤所有，侵权必究", 14, Color("#b9a991"))
	help = VBoxContainer.new()
	help.add_theme_constant_override("separation", 12)
	panel.add_child(help)
	var help_head: = HBoxContainer.new()
	help_head.add_theme_constant_override("separation", 12)
	help.add_child(help_head)
	var title_column: = VBoxContainer.new()
	title_column.add_theme_constant_override("separation", 2)
	title_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help_head.add_child(title_column)
	_label(title_column, "规则与键位", 30, Color("#f0d2a0"))
	_label(title_column, "世锦赛规则  ·  操作与计分说明", 13, UI.MUTED)
	var close_hint: = HBoxContainer.new()
	close_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_hint.add_theme_constant_override("separation", 6)
	help_head.add_child(close_hint)
	close_hint.add_child(_hint_label("返回"))
	close_hint.add_child(UI.make_keycap("ESC"))
	var rule_scroll: = ScrollContainer.new()
	rule_scroll.custom_minimum_size = Vector2(0, 512)
	rule_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rule_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	help.add_child(rule_scroll)
	var rules_body: = VBoxContainer.new()
	rules_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rules_body.add_theme_constant_override("separation", 12)
	rule_scroll.add_child(rules_body)
	for section in RULE_SECTIONS:
		rules_body.add_child(_rule_card(section))
	var credits: = HBoxContainer.new()
	credits.add_theme_constant_override("separation", 16)
	help.add_child(credits)
	var music_credit: = LinkButton.new()
	music_credit.text = "配乐 Lobby Time · Kevin MacLeod · CC BY 4.0"
	music_credit.uri = "https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1600054"
	music_credit.add_theme_font_override("font", UI.sans(500))
	music_credit.add_theme_font_size_override("font_size", 12)
	music_credit.add_theme_color_override("font_color", UI.DIM)
	music_credit.add_theme_color_override("font_hover_color", UI.GOLD)
	credits.add_child(music_credit)
	var sfx_credit: = LinkButton.new()
	sfx_credit.text = "球台音效 Iain McCurdy · KVV_Audio · 署名与许可"
	sfx_credit.uri = "https://github.com/sangengluo-ux/lucid-snooker-updates/blob/main/AUDIO_CREDITS.md"
	sfx_credit.add_theme_font_override("font", UI.sans(500))
	sfx_credit.add_theme_font_size_override("font_size", 12)
	sfx_credit.add_theme_color_override("font_color", UI.DIM)
	sfx_credit.add_theme_color_override("font_hover_color", UI.GOLD)
	credits.add_child(sfx_credit)
	var help_actions: = HBoxContainer.new()
	help_actions.add_theme_constant_override("separation", 12)
	help.add_child(help_actions)
	_button(help_actions, "返回主菜单", _show_cover)
	music_button = _button(help_actions, "音乐 开", func() -> void : music_toggle_requested.emit())
	_build_version_tag()
	_show_cover()

func _hint_label(text: String) -> Label:
	var label: = Label.new()
	label.text = text
	label.add_theme_font_override("font", UI.sans(500))
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", UI.DIM)
	return label

func _rule_card(section: Dictionary) -> PanelContainer:
	var card: = PanelContainer.new()
	var style: = UI.flat(Color("#0f2531cc"), Color("#ffffff12"), 12, 1, 18.0, 14.0)
	card.add_theme_stylebox_override("panel", style)
	var column: = VBoxContainer.new()
	column.add_theme_constant_override("separation", 11)
	card.add_child(column)
	var head: = HBoxContainer.new()
	head.add_theme_constant_override("separation", 9)
	column.add_child(head)
	var accent: = ColorRect.new()
	accent.color = UI.GOLD
	accent.custom_minimum_size = Vector2(3, 15)
	accent.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(accent)
	var title: = Label.new()
	title.text = str(section["title"])
	title.add_theme_font_override("font", UI.sans(650))
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", UI.GOLD)
	head.add_child(title)
	for item in section["items"]:
		column.add_child(_rule_row(item))
	return card

func _rule_row(item: Dictionary) -> HBoxContainer:
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var keys_column: = VBoxContainer.new()
	keys_column.custom_minimum_size.x = 176
	keys_column.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(keys_column)
	var keys_row: = HBoxContainer.new()
	keys_row.add_theme_constant_override("separation", 5)
	keys_column.add_child(keys_row)
	for key in item["keys"]:
		var cap: = UI.make_keycap(str(key))
		cap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		keys_row.add_child(cap)
	var text_column: = VBoxContainer.new()
	text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_column.add_theme_constant_override("separation", 3)
	row.add_child(text_column)
	var label_text: String = str(item.get("label", ""))
	if label_text != "":
		var label: = Label.new()
		label.text = label_text
		label.add_theme_font_override("font", UI.sans(600))
		label.add_theme_font_size_override("font_size", 13)
		label.add_theme_color_override("font_color", Color("#e2c488"))
		text_column.add_child(label)
	var body: = Label.new()
	body.text = str(item["text"])
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_override("font", UI.sans(500))
	body.add_theme_font_size_override("font_size", 15)
	body.add_theme_color_override("font_color", Color("#dbe5ed"))
	body.add_theme_constant_override("line_spacing", 3)
	text_column.add_child(body)
	return row

func _build_version_tag() -> void :
	version_tag = PanelContainer.new()
	version_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tag_style: = StyleBoxFlat.new()
	tag_style.bg_color = Color("#06151bd9")
	tag_style.border_color = Color("#cfa86555")
	tag_style.set_border_width_all(1)
	tag_style.set_corner_radius_all(6)
	tag_style.content_margin_left = 12
	tag_style.content_margin_right = 12
	tag_style.content_margin_top = 5
	tag_style.content_margin_bottom = 5
	version_tag.add_theme_stylebox_override("panel", tag_style)
	add_child(version_tag)
	version_tag.anchor_left = 1.0
	version_tag.anchor_top = 1.0
	version_tag.anchor_right = 1.0
	version_tag.anchor_bottom = 1.0
	version_tag.offset_left = -218
	version_tag.offset_top = -52
	version_tag.offset_right = -22
	version_tag.offset_bottom = -16
	version_tag_label = Label.new()
	version_tag_label.text = "LUCID SNOOKER  ·  v%s" % str(ProjectSettings.get_setting("application/config/version", "5.0.0"))
	version_tag_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	version_tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version_tag_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	version_tag_label.add_theme_font_override("font", cover_font)
	version_tag_label.add_theme_font_size_override("font_size", 12)
	version_tag_label.add_theme_color_override("font_color", Color("#d8c8a2"))
	version_tag.add_child(version_tag_label)

func _cover_hit(title: String, row: int, callback: Callable) -> void :
	var button: = Button.new()
	button.text = title
	button.tooltip_text = title
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	button.add_theme_font_override("font", UI.sans(600))
	button.add_theme_font_size_override("font_size", 23)
	var normal_bg: = Color("#05192266")
	var hover_bg: = Color("#083042e6")
	var normal_border: = Color("#f0e6c43b")
	var hover_border: = Color("#edce86")
	var style: = StyleBoxFlat.new()
	style.bg_color = normal_bg
	style.border_color = normal_border
	style.border_width_bottom = 2
	style.set_corner_radius_all(8)
	style.content_margin_left = 18
	style.content_margin_right = 18
	for state in ["normal", "hover", "focus", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color("#f6f7f5"))
	button.add_theme_color_override("font_hover_color", Color("#ffe6aa"))
	button.add_theme_color_override("font_focus_color", Color("#ffe6aa"))
	button.add_theme_color_override("font_pressed_color", Color("#ffe6aa"))
	button.mouse_entered.connect( func() -> void :
		UI._tween_prop(button, style, "bg_color", hover_bg, UI.T_HOVER)
		UI._tween_prop(button, style, "border_color", hover_border, UI.T_HOVER))
	button.mouse_exited.connect( func() -> void :
		UI._tween_prop(button, style, "bg_color", normal_bg, 0.14)
		UI._tween_prop(button, style, "border_color", normal_border, 0.14))
	main.add_child(button)
	button.anchor_left = 0.683 if theme_id != 1 else 0.074
	button.anchor_right = button.anchor_left + 0.242
	button.anchor_top = 0.397 + 0.074 * row
	button.anchor_bottom = button.anchor_top + 0.068
	button.set_offset(SIDE_RIGHT, 0)
	button.set_offset(SIDE_BOTTOM, 0)

var theme_id: = 0
var f: = SystemFont.new()
func _brand():
	var sz: = main.size
	var side: = theme_id == 1
	var base: = sz.x * (0.074 if side else 0.683)
	var w: = sz.x * 0.242
	f.font_names = PackedStringArray(["Microsoft YaHei", "Arial"])
	f.font_weight = 800
	f.font_italic = true
	var shade: = Color(["#00151b", "#060b18", "#160813"][theme_id])
	for i in 256:
		var t: = i / 256.0
		var a: = 0.09 + 0.87 * smoothstep(0.32, 0.76, 1.0 - t if side else t)
		main.draw_rect(Rect2(t * sz.x, 0, sz.x / 256.0, sz.y), Color(shade, a))
	main.draw_string(f, Vector2(base, sz.y * 0.263), "露西德", HORIZONTAL_ALIGNMENT_CENTER, w, int(minf(w * 0.242, sz.y * 0.114)), Color.WHITE)
	main.draw_string(cover_font, Vector2(base, sz.y * 0.32), "LUCID SNOOKER", HORIZONTAL_ALIGNMENT_CENTER, w, int(w * 0.077), Color("#f7e2b4"))
	main.draw_line(Vector2(base, sz.y * 0.36), Vector2(base + w, sz.y * 0.36), Color("#cfa865"), 1.6, true)

func show_prepare() -> void :
	main.hide()
	cover_art.position.x = 0
	secondary_dim.show()
	secondary.hide()
	secondary_dim.queue_redraw()
	prepare.show()
	help.hide()
	difficulty.grab_focus()

func _show_cover() -> void :
	cover_art.position.x = 0
	main.show()
	secondary_dim.hide()
	secondary.hide()
	prepare.hide()
	help.hide()

func show_rules(on: bool) -> void :
	if not on:
		_show_cover()
		return
	main.hide()
	secondary_dim.show()
	secondary.show()
	secondary_dim.queue_redraw()
	prepare.hide()
	help.show()

func _unhandled_key_input(event: InputEvent) -> void :
	if not visible or not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed("ui_cancel") and (secondary.visible or prepare.visible):
		_show_cover()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") and main.visible:
		show_prepare()
		get_viewport().set_input_as_handled()

func _label(parent: Control, value: String, font_size: int, color: Color) -> void :
	var label: = Label.new()
	label.text = value
	label.add_theme_font_override("font", cover_font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)

func _button(parent: Control, title: String, callback: Callable, kind: String = "secondary", font_size: int = 17) -> Button:
	var button: = UI.make_button(title, kind, font_size, 42.0)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _paint_setup():
	if not prepare.visible: return
	var sz: = secondary_dim.size
	secondary_dim.draw_rect(Rect2(sz.x * 0.46, 0, sz.x * 0.54, sz.y), Color("#03171ef5"))
	secondary_dim.draw_line(Vector2(sz.x * 0.46, 0), Vector2(sz.x * 0.46, sz.y), Color("#caa868"), 2.0)
	var x: = sz.x * 0.052
	secondary_dim.draw_string(f, Vector2(x, sz.y * 0.18), "露西德", HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz.x * 0.05), Color.WHITE)
	secondary_dim.draw_string(cover_font, Vector2(x, sz.y * 0.229), "LUCID SNOOKER", HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz.x * 0.016), Color("#f2d69a"))

func _style(button: OptionButton) -> void :
	UI.style_option(button, "secondary", 17, 42.0)

func _panel() -> StyleBoxFlat:
	return UI.panel(Color("#061c24e6"), Color("#bca67766"), 14)

func play_intro(_audio) -> void :
	main.show()
	main.modulate.a = 0.0
	var tw: = create_tween()
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(main, "modulate:a", 1.0, 0.28)