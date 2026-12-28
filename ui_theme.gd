extends RefCounted
## 《露西德斯诺克》统一 UI 设计令牌与通用控件（v5.3.2 第 1 期 UI 美化）。
## 颜色 / 字体 / 圆角 / 动效时长集中在这里，各界面通过 UI.xxx 取用，避免到处硬编码。

const INK := Color("#0b1418")
const BG := Color("#071219")
const PANEL := Color("#0b1c27f2")
const PANEL_SOFT := Color("#0b1b26d9")
const GLASS := Color("#07141eb0")
const HAIRLINE := Color("#ffffff12")

const GOLD := Color("#eacb86")
const GOLD_BRIGHT := Color("#ffe8b8")
const GOLD_DEEP := Color("#c9a86a")
const IVORY := Color("#f4eadb")
const MUTED := Color("#a9bdb5")
const DIM := Color("#7f938e")
const CYAN := Color("#6fd6e8")
const VIOLET := Color("#c29bff")
const PINK := Color("#f477ac")
const DANGER := Color("#ff8a75")
const WARN := Color("#f2c16f")
const OK := Color("#8fdc9d")

const SIZE_XS := 12
const SIZE_SM := 14
const SIZE_MD := 16
const SIZE_LG := 19
const SIZE_XL := 24
const SIZE_TITLE := 30

const RADIUS_SM := 6
const RADIUS_MD := 9
const RADIUS_LG := 14

const T_HOVER := 0.12
const T_PANEL := 0.18

static var _font_cache: Dictionary = {}

# ---------------------------------------------------------------- 字体

static func sans(weight: int = 550) -> SystemFont:
	var key: = "sans%d" % weight
	if not _font_cache.has(key):
		var font: = SystemFont.new()
		font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "PingFang SC"])
		font.font_weight = weight
		_font_cache[key] = font
	return _font_cache[key]

static func mono(weight: int = 700) -> SystemFont:
	var key: = "mono%d" % weight
	if not _font_cache.has(key):
		var font: = SystemFont.new()
		font.font_names = PackedStringArray(["Cascadia Mono", "Consolas", "Bahnschrift", "Arial"])
		font.font_weight = weight
		_font_cache[key] = font
	return _font_cache[key]

static func brand_italic() -> SystemFont:
	var key: = "brand"
	if not _font_cache.has(key):
		var font: = SystemFont.new()
		font.font_names = PackedStringArray(["Microsoft YaHei", "Arial"])
		font.font_weight = 800
		font.font_italic = true
		_font_cache[key] = font
	return _font_cache[key]

# ---------------------------------------------------------------- 样式

static func flat(fill: Color, border: Color, radius: int, border_width: int = 1,
		margin_h: float = 14.0, margin_v: float = 8.0) -> StyleBoxFlat:
	var style: = StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	if border_width > 0:
		style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin_h
	style.content_margin_right = margin_h
	style.content_margin_top = margin_v
	style.content_margin_bottom = margin_v
	return style

static func glass(radius: int = 12, margin_h: float = 14.0, margin_v: float = 8.0) -> StyleBoxFlat:
	var style: = flat(GLASS, Color("#ffffff17"), radius, 1, margin_h, margin_v)
	style.shadow_color = Color("#0000004d")
	style.shadow_size = 12
	style.shadow_offset = Vector2(0, 3)
	return style

static func panel(fill: Color = PANEL, border: Color = Color("#c9a86a55"), radius: int = RADIUS_LG) -> StyleBoxFlat:
	var style: = flat(fill, border, radius, 1, 26.0, 22.0)
	style.shadow_color = Color("#00000066")
	style.shadow_size = 24
	style.shadow_offset = Vector2(0, 8)
	return style

# ---------------------------------------------------------------- 按钮

static func _kind_colors(kind: String) -> Dictionary:
	match kind:
		"primary":
			return {
				"bg": Color("#e7c984"), "hover": Color("#f7dfa6"), "pressed": Color("#c9a965"),
				"border": Color("#fff1cf66"), "hover_border": Color("#fff7e0"),
				"text": Color("#17120a"), "hover_text": Color("#17120a"),
				"disabled_bg": Color("#5b5138"), "disabled_text": Color("#b7aa8a"), "bottom": 2,
			}
		"hud":
			return {
				"bg": Color("#ffffff12"), "hover": Color("#1d485fef"), "pressed": Color("#0e2230"),
				"border": Color("#ffffff24"), "hover_border": Color("#eacb86a8"),
				"text": IVORY, "hover_text": GOLD_BRIGHT,
				"disabled_bg": Color("#ffffff08"), "disabled_text": Color("#6d8181"), "bottom": 1,
			}
		"row":
			return {
				"bg": Color("#0e222eb3"), "hover": Color("#173a52ee"), "pressed": Color("#0b1a23"),
				"border": Color("#ffffff12"), "hover_border": Color("#eacb8688"),
				"text": IVORY, "hover_text": GOLD_BRIGHT,
				"disabled_bg": Color("#0a161eb3"), "disabled_text": Color("#647777"), "bottom": 1,
			}
		"ghost":
			return {
				"bg": Color("#00000000"), "hover": Color("#ffffff14"), "pressed": Color("#ffffff08"),
				"border": Color("#00000000"), "hover_border": Color("#eacb8644"),
				"text": IVORY, "hover_text": GOLD_BRIGHT,
				"disabled_bg": Color("#00000000"), "disabled_text": Color("#647777"), "bottom": 1,
			}
	return {
		"bg": Color("#123040e6"), "hover": Color("#1a4258f2"), "pressed": Color("#0d2433"),
		"border": Color("#ffffff1f"), "hover_border": Color("#eacb86aa"),
		"text": IVORY, "hover_text": GOLD_BRIGHT,
		"disabled_bg": Color("#0b1820cc"), "disabled_text": Color("#647777"), "bottom": 2,
	}

static func apply_button(button: Button, kind: String = "secondary", font_size: int = 15) -> StyleBoxFlat:
	var c: = _kind_colors(kind)
	var style: = flat(c.bg, c.border, 8, 1, 14.0, 6.0)
	style.border_width_bottom = int(c.bottom)
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", style)
	button.add_theme_stylebox_override("pressed", style)
	button.add_theme_stylebox_override("hover_pressed", style)
	button.add_theme_stylebox_override("focus", style)
	var disabled: = style.duplicate() as StyleBoxFlat
	disabled.bg_color = c.disabled_bg
	disabled.border_color = Color("#ffffff0d")
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_font_override("font", sans(600 if kind == "primary" else 550))
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", c.text)
	button.add_theme_color_override("font_hover_color", c.hover_text)
	button.add_theme_color_override("font_focus_color", c.hover_text)
	button.add_theme_color_override("font_pressed_color", c.hover_text)
	button.add_theme_color_override("font_hover_pressed_color", c.hover_text)
	button.add_theme_color_override("font_disabled_color", c.disabled_text)
	button.set_meta("ui_kind", kind)
	_wire_motion(button, style, c)
	return style

static func _wire_motion(button: BaseButton, style: StyleBoxFlat, c: Dictionary) -> void :
	button.mouse_entered.connect( func() -> void :
		if button.disabled:
			return
		_tween_prop(button, style, "bg_color", c.hover, T_HOVER)
		_tween_prop(button, style, "border_color", c.hover_border, T_HOVER))
	button.mouse_exited.connect( func() -> void :
		_tween_prop(button, style, "bg_color", c.bg, 0.14)
		_tween_prop(button, style, "border_color", c.border, 0.14))
	button.button_down.connect( func() -> void :
		if button.disabled:
			return
		_tween_prop(button, style, "bg_color", c.pressed, 0.05))
	button.button_up.connect( func() -> void :
		var hovered: = button.get_global_rect().has_point(button.get_global_mouse_position())
		_tween_prop(button, style, "bg_color", c.hover if hovered and not button.disabled else c.bg, 0.12))

static func _tween_prop(owner_node: Node, target: Object, prop: String, to: Color, dur: float) -> void :
	var key: = "ui_tw_" + prop
	if owner_node.has_meta(key):
		var old: Variant = owner_node.get_meta(key)
		if old != null and old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
	var tw: = owner_node.create_tween()
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(target, prop, to, dur)
	owner_node.set_meta(key, tw)

static func make_button(title: String, kind: String = "secondary", font_size: int = 15, min_height: float = 40.0) -> Button:
	var button: = Button.new()
	button.text = title
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size.y = min_height
	apply_button(button, kind, font_size)
	return button

## 设置面板的整行操作按钮：左对齐文字 + 右侧小箭头。
static func decorate_row(button: Button, font_size: int = 15, min_height: float = 44.0) -> void :
	apply_button(button, "row", font_size)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = min_height
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var style: = button.get_theme_stylebox("normal") as StyleBoxFlat
	if style != null:
		style.content_margin_left = 16
		style.content_margin_right = 34
	button.draw.connect( func() -> void :
		if button.disabled:
			return
		var x: = button.size.x - 19.0
		var y: = button.size.y * 0.5
		var col: = Color(0.92, 0.8, 0.52, 0.6)
		button.draw_polyline(PackedVector2Array([Vector2(x - 4, y - 6), Vector2(x + 1, y), Vector2(x - 4, y + 6)]), col, 1.8, true))

static func style_option(option: OptionButton, kind: String = "hud", font_size: int = 15, min_height: float = 40.0) -> StyleBoxFlat:
	option.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	option.custom_minimum_size.y = min_height
	var style: = apply_button(option, kind, font_size)
	var popup: = option.get_popup()
	popup.add_theme_font_override("font", sans(550))
	popup.add_theme_font_size_override("font_size", 15)
	popup.add_theme_color_override("font_color", IVORY)
	popup.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	popup.add_theme_color_override("font_disabled_color", DIM)
	popup.add_theme_color_override("font_separator_color", GOLD_DEEP)
	popup.add_theme_stylebox_override("panel", flat(Color("#0b1d28f7"), Color("#c9a86a66"), 10, 1, 8.0, 8.0))
	popup.add_theme_stylebox_override("hover", flat(Color("#1b3e52e6"), Color("#eacb8644"), 6, 0, 10.0, 5.0))
	popup.add_theme_constant_override("v_separation", 6)
	return style

static func make_toggle_row(title: String, on: bool, callback: Callable, hint: String = "") -> ToggleRow:
	var row: = ToggleRow.new()
	apply_button(row, "row", 15)
	var style: = row.get_theme_stylebox("normal") as StyleBoxFlat
	if style != null:
		style.content_margin_left = 16
		style.content_margin_right = 76
	row.setup(title, on, hint)
	row.pressed.connect(callback)
	return row

static func make_segmented(options: Array, selected: int, callback: Callable) -> Segmented:
	var seg: = Segmented.new()
	seg.setup(options, selected)
	seg.chosen.connect(callback)
	return seg

# ---------------------------------------------------------------- 小组件

class ToggleRow extends Button:
	var title_text := ""
	var hint_text := ""
	var on := false
	var knob_t := 0.0
	var _track: StyleBoxFlat
	var _tween: Tween
	var _font_title: SystemFont
	var _font_hint: SystemFont

	func _init() -> void :
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(0, 46)
		text = ""
		_font_title = SystemFont.new()
		_font_title.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC"])
		_font_title.font_weight = 550
		_font_hint = SystemFont.new()
		_font_hint.font_names = _font_title.font_names
		_font_hint.font_weight = 400
		_track = StyleBoxFlat.new()
		_track.set_corner_radius_all(11)
		_track.set_border_width_all(1)

	func setup(title_value: String, on_value: bool, hint_value: String = "") -> void :
		title_text = title_value
		hint_text = hint_value
		on = on_value
		knob_t = 1.0 if on_value else 0.0
		queue_redraw()

	func set_on(value: bool, animate: bool = true) -> void :
		if on == value:
			knob_t = 1.0 if value else 0.0
			queue_redraw()
			return
		on = value
		if _tween != null and _tween.is_valid():
			_tween.kill()
		if not animate:
			knob_t = 1.0 if on else 0.0
			queue_redraw()
			return
		_tween = create_tween()
		_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_tween.tween_method(_set_knob, knob_t, 1.0 if on else 0.0, 0.14)

	func is_on() -> bool:
		return on

	func _set_knob(value: float) -> void :
		knob_t = value
		queue_redraw()

	func _draw() -> void :
		var height: = size.y
		var has_hint: = not hint_text.is_empty()
		var title_y: = height * 0.5 + ( - 7.0 if has_hint else 5.0)
		draw_string(_font_title, Vector2(16, title_y), title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#f4eadb"))
		if has_hint:
			draw_string(_font_hint, Vector2(16, height * 0.5 + 13.0), hint_text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 76.0, 11, Color("#8ea4a1"))
		var tw: = 42.0
		var th: = 22.0
		var tx: = size.x - 16.0 - tw
		var ty: = (height - th) * 0.5
		_track.bg_color = Color("#25333d").lerp(Color("#eacb86"), knob_t)
		_track.border_color = Color("#ffffff26").lerp(Color("#ffe9bd"), knob_t)
		draw_style_box(_track, Rect2(tx, ty, tw, th))
		var kx: = tx + 11.0 + (tw - 22.0) * knob_t
		var ky: = ty + th * 0.5
		draw_circle(Vector2(kx, ky + 1.0), 8.0, Color(0, 0, 0, 0.35), true, -1.0, true)
		draw_circle(Vector2(kx, ky), 8.0, Color("#fff6e2") if knob_t > 0.5 else Color("#93a6ad"), true, -1.0, true)

class Segmented extends Control:
	signal chosen(index: int)
	var options: PackedStringArray = PackedStringArray()
	var selected := 0
	var hover := -1
	var _font: SystemFont
	var _box: StyleBoxFlat
	var _track: StyleBoxFlat

	func _init() -> void :
		custom_minimum_size = Vector2(200, 34)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC"])
		_font.font_weight = 550
		_box = StyleBoxFlat.new()
		_box.set_corner_radius_all(7)
		_box.set_border_width_all(1)
		_track = StyleBoxFlat.new()
		_track.bg_color = Color("#07151fcc")
		_track.border_color = Color("#ffffff10")
		_track.set_border_width_all(1)
		_track.set_corner_radius_all(10)

	func setup(items: Array, index: int) -> void :
		options = PackedStringArray(items)
		selected = clampi(index, 0, maxi(0, options.size() - 1))
		queue_redraw()

	func set_selected(index: int) -> void :
		selected = clampi(index, 0, maxi(0, options.size() - 1))
		queue_redraw()

	func _index_at(x: float) -> int:
		if options.is_empty():
			return -1
		return clampi(int(x / maxf(1.0, size.x) * options.size()), 0, options.size() - 1)

	func _gui_input(event: InputEvent) -> void :
		if event is InputEventMouseMotion:
			var hi: = _index_at(event.position.x)
			if hi != hover:
				hover = hi
				queue_redraw()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var clicked: = _index_at(event.position.x)
			if clicked >= 0 and clicked != selected:
				selected = clicked
				queue_redraw()
				chosen.emit(selected)
			accept_event()

	func _notification(what: int) -> void :
		if what == NOTIFICATION_MOUSE_EXIT and hover != -1:
			hover = -1
			queue_redraw()

	func _draw() -> void :
		if options.is_empty():
			return
		draw_style_box(_track, Rect2(Vector2.ZERO, size))
		var seg_w: = size.x / options.size()
		for i in options.size():
			var rect: = Rect2(i * seg_w + 3.0, 3.0, seg_w - 6.0, size.y - 6.0)
			if i == selected:
				_box.bg_color = Color("#eacb86")
				_box.border_color = Color("#fff0cd")
			elif i == hover:
				_box.bg_color = Color("#1c4054")
				_box.border_color = Color("#eacb8677")
			else:
				_box.bg_color = Color("#0d202b00")
				_box.border_color = Color("#00000000")
			if _box.bg_color.a > 0.0:
				draw_style_box(_box, rect)
			var txt: = options[i]
			var tw: = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			var col: = Color("#17120a") if i == selected else Color("#f4eadb")
			var ty: = size.y * 0.5 + (_font.get_ascent(13) - _font.get_descent(13)) * 0.5
			draw_string(_font, Vector2(rect.position.x + (rect.size.x - tw) * 0.5, ty), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)

class KeyCap extends PanelContainer:
	func _init() -> void :
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style: = StyleBoxFlat.new()
		style.bg_color = Color("#122833")
		style.border_color = Color("#4d6c78")
		style.set_border_width_all(1)
		style.border_width_bottom = 2
		style.set_corner_radius_all(5)
		style.content_margin_left = 7
		style.content_margin_right = 7
		style.content_margin_top = 2
		style.content_margin_bottom = 3
		add_theme_stylebox_override("panel", style)

class PowerMeter extends Control:
	var value := 0.0:
		set(v):
			var clamped := clampf(v, 0.0, 100.0)
			if is_equal_approx(clamped, value):
				return
			value = clamped
			queue_redraw()
	var _gradient: Gradient
	var _track: StyleBoxFlat

	func _init() -> void :
		custom_minimum_size = Vector2(0, 20)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_gradient = Gradient.new()
		_gradient.offsets = PackedFloat32Array([0.0, 0.5, 0.82, 1.0])
		_gradient.colors = PackedColorArray([Color("#58c9dd"), Color("#eacb86"), Color("#f3a06e"), Color("#f26a5d")])
		_track = StyleBoxFlat.new()
		_track.bg_color = Color("#0b1d29")
		_track.border_color = Color("#ffffff1c")
		_track.set_border_width_all(1)
		_track.set_corner_radius_all(7)

	func _draw() -> void :
		var w: = size.x
		var bar_h: = 14.0
		var y0: = (size.y - bar_h) * 0.5
		draw_style_box(_track, Rect2(0, y0, w, bar_h))
		var fw: = w * value / 100.0
		var radius: = bar_h * 0.5
		if fw > 1.0:
			var mid: = y0 + bar_h * 0.5
			var step: = 2.0
			var x: = 0.0
			while x < fw:
				var dx: = minf(minf(x, fw - x), fw * 0.5)
				var half: = bar_h * 0.5
				if dx < radius:
					half = (bar_h * 0.5 - radius) + sqrt(maxf(0.0, radius * radius - (radius - dx) * (radius - dx)))
				var t: = clampf((x + step * 0.5) / w, 0.0, 1.0)
				draw_rect(Rect2(x, mid - half + 1.0, minf(step + 0.5, fw - x), maxf(0.0, half * 2.0 - 2.0)), _gradient.sample(t))
				x += step
		for i in range(1, 10):
			var tx: = w * i / 10.0
			if i == 5:
				draw_line(Vector2(tx, y0 + 2.0), Vector2(tx, y0 + bar_h - 2.0), Color(0.04, 0.08, 0.1, 0.5), 1.0)
			else:
				draw_line(Vector2(tx, y0 + 4.0), Vector2(tx, y0 + bar_h - 4.0), Color(1, 1, 1, 0.14), 1.0)
		if value > 0.5:
			var cx: = clampf(fw, radius, w - radius)
			var cy: = size.y * 0.5
			draw_circle(Vector2(cx, cy), 7.0, Color(0, 0, 0, 0.4), true, -1.0, true)
			draw_circle(Vector2(cx, cy), 5.2, Color("#fff4d9"), true, -1.0, true)
			draw_circle(Vector2(cx, cy), 2.6, _gradient.sample(value / 100.0), true, -1.0, true)

static func make_keycap(text: String) -> PanelContainer:
	var cap: = KeyCap.new()
	var label: = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 12)
	var cjk: = not text.is_empty() and text.unicode_at(0) >= 128
	label.add_theme_color_override("font_color", Color("#d9e8e6") if cjk else Color("#f2dca8"))
	label.add_theme_font_override("font", sans(600) if cjk else mono(600))
	cap.add_child(label)
	return cap