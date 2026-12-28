extends PanelContainer

const HOME: = "锤锤"
const VISITOR: = "阿鸡"
const INK: = Color("#0a131e")
const WHITE: = Color("#eaf0f5")
const GOLD: = Color("#e8c778")

var visitor_flag: Flag
var visitor: = VISITOR
var home: = HOME
var cjk_font: SystemFont
var num_font: SystemFont

class Flag:
	extends Control
	var club: = 0
	const COLORS: = ["#27ddbe", "#ff9562", "#c29bff", "#78bcff", "#f477ac", "#f4cd60"]
	func _draw() -> void :
		var c: = Color(COLORS[club])
		draw_set_transform(Vector2(0, (size.y - 18) * 0.5))
		draw_colored_polygon(PackedVector2Array([Vector2(0, 1), Vector2(27, 1), Vector2(23, 9), Vector2(27, 17), Vector2(0, 17)]), Color("#11243e"))
		for i in 2:
			var x: = 3.0 + 5.0 * i
			draw_colored_polygon(PackedVector2Array([Vector2(x, 3), Vector2(x + 4, 3), Vector2(x + 7, 9), Vector2(x + 4, 15), Vector2(x, 15), Vector2(x + 3, 9)]), c)
		draw_circle(Vector2(19, 9), 3.25, Color.WHITE, true, -1.0, true)
		draw_circle(Vector2(19, 9), 1.8, c, true, -1.0, true)

var left_points: = 0
var right_points: = 0
var active_side: = -1
var duel_mode: = true
var frame_text: = "0   (1)   0"
var target: = 1
var strokes: = 0
var run: = 0
var maximum: = 147
var counts: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
func record_pots(model, fallen: Dictionary, legal: bool, prior: int):
	if prior == 0 or not legal: counts.fill(0)
	if legal:
		for idx in fallen:
			counts[model.balls[idx].value] += 1

var toast: = 0.0
var home_flag: = Flag.new()
const COLORS = ["#627996", "#ca1331", "#e4ae13", "#107045", "#83452a", "#1252bf", "#ef799e", "#171a25"]

func _ready():
	cjk_font = SystemFont.new()
	cjk_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC"])
	cjk_font.font_weight = 550
	num_font = SystemFont.new()
	num_font.font_names = PackedStringArray(["Bahnschrift", "Cascadia Mono", "Consolas", "Arial"])
	num_font.font_weight = 700
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	visitor_flag = Flag.new()
	home_flag.club = 0
	var flags: = Control.new()
	flags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flags)
	for flag in [home_flag, visitor_flag]:
		flags.add_child(flag)
		flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flag.custom_minimum_size = Vector2(27, 18)
		flag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	resized.connect(queue_redraw)
	set_process(false)

func set_home(n: String) -> void :
	home = n if n != "" else HOME
	queue_redraw()

func set_visitor(n: String, _a: bool, _b: bool):
	visitor = n
	visitor_flag.club = 1 + maxi(0, ["阿鸡", "老色", "阿宝", "老猫", "老表"].find(n))
	visitor_flag.queue_redraw()

func update_scores(a: int, b: int, turn: int, duel: bool, seconds: int, finished: bool):
	left_points = a
	right_points = b
	active_side = turn
	duel_mode = duel
	visitor_flag.visible = duel
	if not duel: frame_text = "%02d:%02d" % [seconds / 60, seconds % 60]
	queue_redraw()

func state(ball: int, count: int, points: int, ceiling: int):
	if count == 0: counts.fill(0)
	if points > run and (points / 15 > run / 15 or (ball < 0 and points == ceiling)):
		toast = 3.6
		set_process(true)
	elif points < run or count == 0: toast = 0.0
	target = ball
	strokes = count
	run = points
	maximum = ceiling
	queue_redraw()

var margin_time: = 0.0
var margin_text: = ""
var follow_up: = false
func clear_margin():
	margin_time = 0.0
	follow_up = false
	margin_text = ""
	queue_redraw()

func margin(diff: int, left: int, was_over: bool, next_value: int):
	var lead: = absi(diff)
	var crossed: = lead > left and not was_over
	var near_point: = lead > 0 and lead <= left and left - lead < 2 * next_value
	var show_now: = crossed or near_point or follow_up
	follow_up = crossed
	if not show_now: return
	margin_time = 3.6
	margin_text = "%s   领先 %d 分    台面剩余 %d" % [home if diff > 0 else visitor, lead, left]
	set_process(true)
	queue_redraw()

func _process(dt):
	margin_time = maxf(0.0, margin_time - dt)
	toast = maxf(0.0, toast - dt)
	if toast <= 0.0 and margin_time <= 0.0: set_process(false)
	queue_redraw()

func caption(t: String, x: float, y: float, h: int, color: Color = Color.WHITE, numeric: bool = false):
	var f: Font = get_theme_default_font()
	if cjk_font != null:
		f = num_font if numeric and num_font != null else cjk_font
	var w = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, h).x
	draw_string(f, Vector2(round(x - w * 0.5), round(y + (f.get_ascent(h) - f.get_descent(h)) * 0.5)), t, HORIZONTAL_ALIGNMENT_LEFT, -1, h, color)

func _draw():
	var x: = size.x * 0.5
	var y: = size.y * 0.5
	draw_rect(Rect2(0, 0, size.x, size.y), Color("#070913ed"))
	draw_rect(Rect2(0, 0, size.x, 1), Color("#495775"))
	for side: float in [-1.0, 1.0]:
		var delta: = Vector2(x, y)
		var flag: = home_flag if side < 0 else visitor_flag
		flag.position = Vector2(x + side * 200.0 - 13.5, y - 9.0)
		var title: = home if side < 0 else (visitor if duel_mode else "练习模式")
		var title_font: Font = cjk_font if cjk_font else get_theme_default_font()
		var half: = title_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x * 0.5
		caption(title, x + side * (230.0 + half), y, 19)
		draw_colored_polygon(PackedVector2Array([delta + Vector2(68 * side, -17), delta + Vector2(155 * side, -17), delta + Vector2(155 * side, 17), delta + Vector2(86 * side, 17)]), Color("#fcfcfa"))
		caption(str(left_points) if side < 0 else (str(right_points) if duel_mode else "–"), x + side * 116.0, y, 21, INK, true)
		if active_side == (0 if side < 0 else 1):
			var arrow: = delta + Vector2(165 * side, 0)
			draw_colored_polygon(PackedVector2Array([arrow + Vector2(0, -7), arrow + Vector2(12 * side, 0), arrow + Vector2(0, 7)]), Color("#428fff"))
	draw_colored_polygon(PackedVector2Array([Vector2(x - 63, y - 17), Vector2(x + 63, y - 17), Vector2(x + 81, y + 17), Vector2(x - 81, y + 17)]), Color("#0845c4"))
	draw_line(Vector2(x - 63, y - 17), Vector2(x + 63, y - 17), Color("#83b8ff"), 1.0)
	caption(frame_text, x, y, 18, Color.WHITE, true)
	if margin_time > 0.0 and duel_mode:
		var opacity: = minf(1.0, minf(margin_time, 3.6 - margin_time) * 5.0)
		var margin_font: Font = cjk_font if cjk_font else get_theme_default_font()
		var width_m: = margin_font.get_string_size(margin_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 44.0
		draw_rect(Rect2(x - width_m * 0.5, -36.0, width_m, 33.0), Color(1.0, 1.0, 0.98, opacity))
		draw_rect(Rect2(x - width_m * 0.5, -36.0, 4.0, 33.0), Color(0.03, 0.27, 0.77, opacity))
		caption(margin_text, x, -20.0, 16, Color(0.035, 0.05, 0.09, opacity))
	if target < 0 and toast <= 0.0: return
	var at: = Vector2(size.x - 52.0, -36.0)
	var tint: = Color(COLORS[maxi(0, target)])
	draw_circle(at, 23.0, Color("#101526de"), true, -1, true)
	for i in 19:
		draw_circle(at + Vector2( - 0.16, - 0.27) * i, 21.0 - i, tint.darkened(0.43 - 0.024 * i), true, -1, true)
	if target == 0:
		for i in 6:
			draw_arc(at, 19.0, i * TAU / 6.0, (i + 1) * TAU / 6.0, 12, Color(COLORS[i + 2]), 4.0, true)
	draw_circle(at + Vector2(-7, -12), 3.0, Color("#ffffff80"), true, -1, true)
	caption(str(strokes), at.x, at.y + 1, 16 if strokes < 100 else 14, Color.WHITE, true)
	if toast > 0.0:
		var alpha: = minf(1.0, minf(toast, 3.6 - toast) * 5.0)
		var width: = minf(480.0, x - 156.0)
		var origin: = x + 155.0 if active_side == 1 else x - width - 155.0
		var pos: = Vector2(origin, size.y + 1.0)
		draw_rect(Rect2(pos, Vector2(width, 33)), Color(1.0, 1.0, 0.98, alpha))
		draw_rect(Rect2(pos, Vector2(4, 33)), Color(0.03, 0.27, 0.77, alpha))
		var ink: = Color(0.035, 0.05, 0.09, alpha)
		caption("最高可得", origin + 46, pos.y + 16, 15, ink)
		caption(str(maximum), origin + 98, pos.y + 16, 18, ink, true)
		caption("单杆", origin + 140, pos.y + 16, 15, ink)
		caption(str(run), origin + 180, pos.y + 16, 18, ink, true)
		for i in range(1, 8):
			var center: = pos + Vector2(width - 20.0 - (7 - i) * 31.0, 16.5)
			var colour: = Color(COLORS[i])
			colour.a = alpha
			draw_circle(center, 13.8, colour, true, -1, true)
			caption(str(counts[i]), center.x, center.y, 14, ink if i == 2 or i == 6 else Color(1, 1, 1, alpha), true)
