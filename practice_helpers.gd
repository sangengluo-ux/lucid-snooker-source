extends RefCounted
## practice.gd 的无状态辅助函数集合（2026-12-26 从 practice.gd 机械抽取）。
## 这里只放不依赖 practice 实例状态的纯函数与 HUD 控件构建器；
## practice.gd 保留同名薄包装，所有原调用点不变，行为与抽取前一致。

const STROKE_MAP: = [
	Vector3(0.0, 0.055, 3.0), Vector3(0.05, 0.29, 6.0), Vector3(0.1, 0.69, 9.0), 
	Vector3(0.15, 1.23, 12.0), Vector3(0.2, 1.91, 12.5), Vector3(0.25, 2.48, 8.0), 
	Vector3(0.35, 2.99, 4.1), Vector3(0.58, 3.9, 4.3), 
	Vector3(0.8, 5.12, 6.0), Vector3(1.0, 7.35, 11.0)]


static func look_basis(dir: Vector3, screen_up: Vector3) -> Basis:
	var z: = -dir.normalized()
	var y: = (screen_up - z * screen_up.dot(z)).normalized()
	var x: = y.cross(z).normalized()
	return Basis(x, y, z)


static func stroke_pull_per_pixel(viewport_height_raw: float, base_pull_per_pixel: float) -> float:
	var viewport_height: = maxf(viewport_height_raw, 1.0)
	var display_scale: = maxf(viewport_height / 800.0, 1.0)
	return base_pull_per_pixel / display_scale


static func shot_speed(power: float, max_shot_speed: float) -> float:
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


static func display_power(raw: float) -> float:
	return roundi(clampf(raw, 0.0, 1.0) * 100.0) / 100.0


static func hud_panel(parent: Control, bottom: bool, height: int) -> HBoxContainer:
	var panel: = PanelContainer.new()
	parent.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE if bottom else Control.PRESET_TOP_WIDE)
	panel.offset_left = 27
	panel.offset_right = -27
	panel.offset_top = - height if bottom else 20
	panel.offset_bottom = -89 if bottom else height
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var row: = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 18)
	panel.add_child(row)
	return row


static func label(parent: Control, text: String, size: int, color: Color) -> Label:
	var label: = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("#101619"))
	label.add_theme_constant_override("outline_size", 4)
	parent.add_child(label)
	return label


static func button(parent: Control, title: String, callback: Callable, gold: Color, ivory: Color) -> Button:
	var button: = Button.new()
	button.text = title
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(94, 40)
	style_button(button, gold, ivory)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


static func style_button(button: Button, gold: Color, ivory: Color) -> void :
	button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("hover", style(Color("#2b4561"), Color("#7090b6"), 4))
	button.add_theme_stylebox_override("pressed", style(Color("#142233"), Color(gold, 0.65), 4))
	button.add_theme_color_override("font_color", ivory)
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_outline_color", Color("#101619"))
	button.add_theme_constant_override("outline_size", 4)


static func style(fill: Color, border: Color, radius: int) -> StyleBoxFlat:
	var style: = StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 18
	style.content_margin_right = 18
	return style
