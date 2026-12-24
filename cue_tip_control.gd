extends Control

signal changed(offset: Vector2)

const Table: = preload("res://table_physics.gd")
const RADIUS: = 80.0
var tip: = Vector2.ZERO
var dragging: = false

func _ready() -> void :
	custom_minimum_size = Vector2(208, 178)
	mouse_default_cursor_shape = Control.CURSOR_CROSS

func set_tip(offset: Vector2) -> void :
	tip = offset.limit_length(Table.SPIN_LIMIT)
	queue_redraw()
	changed.emit(tip)

func cancel_drag() -> void :
	dragging = false

func _notification(what: int) -> void :
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		dragging = false

func _input(event: InputEvent) -> void :
	# 无论面板是否可见、鼠标在哪里松开，左键抬起都必须结束圆盘拖动，
	# 防止 dragging 残留到下一次按 Alt 时变成“鼠标一移就改击球点”。
	if dragging and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		dragging = false

func _draw() -> void :
	var center: = size * 0.5
	draw_circle(center + Vector2(2, 5), RADIUS + 1.0, Color("#0b171d"), true, -1.0, true)
	draw_circle(center, RADIUS, Color("#ded5be"), true, -1.0, true)
	for i in range(12):
		var t: = i / 12.0
		draw_circle(center + Vector2(-6, -7) * t, RADIUS * (1.0 - 0.09 * i / 2.0), Color(1.0, 0.99, 0.92, 0.095), true, -1.0, true)
	draw_arc(center, RADIUS * Table.SPIN_LIMIT, 0.0, TAU, 64, Color("#a19277"), 1.25, true)
	draw_line(center - Vector2(37, 0), center + Vector2(37, 0), Color("#a19277"), 1.0, true)
	draw_line(center - Vector2(0, 37), center + Vector2(0, 37), Color("#a19277"), 1.0, true)
	var dot: = center + Vector2(tip.x, - tip.y) * RADIUS
	draw_circle(dot, 8.0, Color("#fff1cd"), true, -1.0, true)
	draw_circle(dot, 5.6, Color("#a84034"), true, -1.0, true)

func _gui_input(event: InputEvent) -> void :
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		if dragging:
			_choose(event.position)
		accept_event()
	elif event is InputEventMouseMotion and dragging:
		# 只有左键确实仍按着才允许拖动；仅仅把鼠标移到圆盘上不会改变击球点。
		if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			dragging = false
			accept_event()
			return
		_choose(event.position)
		accept_event()

func _choose(point: Vector2) -> void :
	var raw: = (point - size * 0.5) / RADIUS
	var offset: = Vector2(raw.x, - raw.y)
	set_tip(Vector2.ZERO if offset.length() < 0.1 else offset)