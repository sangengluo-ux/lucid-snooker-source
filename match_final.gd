extends CanvasLayer
signal continued
const UI: = preload("res://ui_theme.gd")
const METRICS = ["总得分", "进球数", "进球成功率", "远台成功率", "防守成功率", "最高单杆"]
const INK = Color("#171c27")
@onready var sheet: Control = $Shield / Sheet
var go: = Button.new()
var labels: = []
var fields: = [[], []]
var scores: = []
var names: = []
var outcome: Label
var format_text: Label
var stage: Label
var shown: = false
var unlocked: = false
var action: = false
var normal: = UI.sans(500)
var heavy: = UI.sans(700)
var digits: = UI.mono(700)

func place(c: Control, x: float, y: float, w: float, h: float) -> void :
	sheet.add_child(c)
	c.anchor_left = x
	c.anchor_top = y
	c.anchor_right = x + w
	c.anchor_bottom = y + h
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE

func band(x: float, y: float, w: float, h: float, colors: Array) -> void :
	var bg = TextureRect.new()
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var grad = GradientTexture2D.new()
	grad.gradient = Gradient.new()
	grad.gradient.colors = PackedColorArray(colors)
	grad.fill_to = Vector2.DOWN
	bg.texture = grad
	place(bg, x, y, w, h)

func caption(txt: String, x: float, y: float, w: float, h: float, px: int, align: int = 1, face: int = 0) -> Label:
	var l = Label.new()
	l.text = txt
	l.clip_text = true
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", [normal, heavy, digits][face])
	l.add_theme_color_override("font_color", INK)
	labels.append([l, px])
	place(l, x, y, w, h)
	return l

func _ready():
	hide()
	band(0, 0, 1, 1, [Color("#fffdf7"), Color("#f8f9fa")])
	band(0, 0, 1, 0.254, [Color("#ffca13"), Color("#fffdf7")])
	caption("比赛数据", 0.056, 0.012, 0.56, 0.091, 53, 0, 1)
	stage = caption("最终结果", 0.058, 0.098, 0.45, 0.059, 28, 0, 1)
	format_text = caption("", 0.53, 0.05, 0.41, 0.073, 30, 2, 2)
	for i in 2:
		var color = Color("#cb2834") if i == 0 else Color("#1262b6")
		band(0.059 if i == 0 else 0.931, 0.213, 0.009, 0.067, [color, color])
		names.append(caption("锤锤" if i == 0 else "AI 对手", 0.082 if i == 0 else 0.68, 0.195, 0.238, 0.1, 36, i * 2, 1))
		scores.append(caption("", 0.34 + i * 0.19, 0.17, 0.13, 0.118, 74, 1, 2))
	band(0.498, 0.203, 0.004, 0.066, [Color("#c89e49"), Color("#edd298")])
	outcome = caption("", 0.34, 0.277, 0.32, 0.053, 23, 1, 1)
	for j in 6:
		var top = 0.352 + j * 0.085
		var colors = [Color("#fff3ca"), Color("#ffe7a1")] if j == 0 else [Color.WHITE, Color("#e9edf1")]
		band(0.048, top, 0.904, 0.084, colors)
		band(0.048, top + 0.083, 0.904, 0.0016, [Color("#c4c9cf"), Color("#c4c9cf")])
		caption(METRICS[j], 0.2848, top, 0.4304, 0.084, 29, 1, 1)
		for i in 2:
			fields[i].append(caption("", 0.068 if i == 0 else 0.7152, top, 0.2168, 0.084, 33, i * 2, 2))
	go.text = "继续"
	go.focus_mode = Control.FOCUS_NONE
	go.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	go.add_theme_font_override("font", heavy)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box = StyleBoxFlat.new()
		box.bg_color = Color("#ffe180") if state == "hover" else Color("#f6c039")
		box.set_corner_radius_all(9)
		box.border_width_bottom = 2
		box.border_color = Color("#bd8a12")
		go.add_theme_stylebox_override(state, box)
		go.add_theme_color_override("font_" + state + "_color", INK)
	go.add_theme_color_override("font_color", INK)
	go.pressed.connect(close_once)
	place(go, 0.397, 0.895, 0.206, 0.079)
	go.mouse_filter = Control.MOUSE_FILTER_STOP
	sheet.resized.connect(rescale)
	rescale()

func rescale():
	var scale_factor = minf(sheet.size.x / 1080.0, sheet.size.y / 800.0)
	for item in labels:
		item[0].add_theme_font_size_override("font_size", maxi(9, roundi(item[1] * scale_factor)))
	go.add_theme_font_size_override("font_size", maxi(10, roundi(27 * scale_factor)))

func present(stats, wins: Vector2i, best: int, round_name: String = "Final", winner_name: String = "", home_name: String = "锤锤", away_name: String = "AI 对手"):
	if shown: return
	shown = true
	unlocked = false
	action = false
	names[0].text = home_name if home_name != "" else "锤锤"
	names[1].text = away_name if away_name != "" else "AI 对手"
	stage.text = "最终结果" if round_name == "Final" else round_name
	format_text.text = "%d 局 %d 胜" % [best, best / 2 + 1]
	if winner_name != "":
		outcome.text = "%s 胜" % winner_name
	else:
		outcome.text = "%s 胜" % (home_name if wins.x > wins.y else away_name)
	for i in 2:
		scores[i].text = str(wins[i])
		var v = stats.values(i)
		for j in 6: fields[i][j].text = v[j]
	sheet.modulate.a = 0.0
	go.disabled = true
	show()
	rescale()
	var fade = create_tween()
	fade.tween_property(sheet, "modulate:a", 1.0, 0.25)
	await fade.finished
	unlocked = true
	go.disabled = false

func close_once():
	if action or not unlocked: return
	action = true
	unlocked = false
	get_viewport().set_input_as_handled()
	hide()
	continued.emit()