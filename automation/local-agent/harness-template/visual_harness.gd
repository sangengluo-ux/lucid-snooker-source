extends Node3D

const BaseView = preload("res://base_view.gd")
const Table = preload("res://table_physics.gd")

const CAPTURE_WIDTH := 1920
const CAPTURE_HEIGHT := 1080
const CAPTURE_NAME := "lucid_visual_capture.png"
const FIXED_SHADER_TIME := 0.0

func _ready() -> void:
	# Fixed window/viewport and camera. This harness does not load the practice scene.
	var base := BaseView.new()
	base.name = "VisualBase"
	add_child(base)

	var camera := Camera3D.new()
	camera.name = "HarnessCamera"
	camera.position = Vector3(0.0, 2.60, -4.60)
	camera.fov = 45.0
	camera.near = 0.05
	camera.far = 100.0
	add_child(camera)
	camera.look_at(Vector3(0.0, 0.02, 0.30), Vector3.UP)
	camera.current = true

	var balls: Array[Table.Ball] = []
	# Fixed snooker opening layout: white, full 15-red triangle, and six colours.
	balls.append(Table.Ball.new(Vector2(-0.82, 0.0), 0))
	for row in range(5):
		for column in range(row + 1):
			var red_x := 0.90 + float(row) * Table.BALL_RADIUS * sqrt(3.0)
			var red_z := (float(column) - float(row) * 0.5) * Table.BALL_RADIUS * 2.0
			balls.append(Table.Ball.new(Vector2(red_x, red_z), 1))
	balls.append(Table.Ball.new(Vector2(-1.18, 0.0), 2))
	balls.append(Table.Ball.new(Vector2(-1.18, 0.292), 3))
	balls.append(Table.Ball.new(Vector2(-1.18, -0.292), 4))
	balls.append(Table.Ball.new(Vector2(0.0, 0.0), 5))
	balls.append(Table.Ball.new(Vector2(0.62, 0.0), 6))
	balls.append(Table.Ball.new(Vector2(1.45, 0.0), 7))
	base.show_balls(balls)

	# The staging step applies the harness-only audience shader time pin.
	# Waiting allows table, venue, shader pipelines and the reflection probe to settle.
	for frame in 24:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw

	if get_viewport().size != Vector2i(CAPTURE_WIDTH, CAPTURE_HEIGHT):
		push_error("VISUAL_HARNESS_CAPTURE_FAILED: viewport size differs from the fixed target")
		get_tree().quit(4)
		return
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		push_error("VISUAL_HARNESS_CAPTURE_FAILED: viewport image is empty")
		get_tree().quit(2)
		return
	var output_path := "user://" + CAPTURE_NAME
	var err := image.save_png(output_path)
	if err != OK:
		push_error("VISUAL_HARNESS_CAPTURE_FAILED: save_png error " + str(err))
		get_tree().quit(3)
		return

	var metadata := {
		"schema": "lucid-visual-capture-v1",
		"status": "CAPTURE_CREATED_NOT_VISUALLY_ACCEPTED",
		"width": image.get_width(),
		"height": image.get_height(),
		"camera_position": [camera.position.x, camera.position.y, camera.position.z],
		"camera_fov": camera.fov,
		"fixed_shader_time": FIXED_SHADER_TIME,
		"warmup_frames": 24,
		"capture_file": CAPTURE_NAME,
		"user_data_dir": OS.get_user_data_dir(),
		"viewport_width": get_viewport().size.x,
		"viewport_height": get_viewport().size.y
	}
	var file := FileAccess.open("user://capture-metadata.json", FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(metadata, "\t"))
		file.close()
	print("VISUAL_HARNESS_CAPTURE_CREATED=", output_path)
	print("VISUAL_HARNESS_USER_DATA_DIR=", OS.get_user_data_dir())
	print("VISUAL_HARNESS_METADATA=user://capture-metadata.json")
	get_tree().quit(0)
