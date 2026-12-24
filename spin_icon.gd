extends Button

var tip: = Vector2.ZERO

func _draw() -> void :
	var center: = Vector2(size.x * 0.5, 34.0)
	draw_circle(center + Vector2(1.0, 3.0), 32.0, Color("#11151a"), true, -1.0, true)
	var light: = center + Vector2(-8.0, -10.0)
	for radius in range(30, 0, -1):
		var phase: = 1.0 - float(radius) / 30.0
		var shade: = Color("#9b9b89").lerp(Color("#fffbe7"), sin(phase * PI * 0.5))
		draw_circle(center.lerp(light, phase * 0.82), float(radius), shade, true, -1.0, true)
	draw_circle(light - Vector2(2.0, 1.0), 5.0, Color(1.0, 1.0, 1.0, 0.45), true, -1.0, true)
	var point: = center + Vector2(tip.x, - tip.y) * 29.0
	draw_circle(point, 5.6, Color("#fff5df"), true, -1.0, true)
	draw_circle(point, 4.1, Color("#a02931"), true, -1.0, true)
	var font: = get_theme_default_font()
	var label: = "Alt 选塞"
	var origin: = Vector2((size.x - font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x) * 0.5, 83.0)
	draw_string_outline(font, origin, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color("#131922"))
	draw_string(font, origin, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#f9f3e7"))
