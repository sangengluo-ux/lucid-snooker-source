extends Node3D

const BaseView = preload("res://base_view.gd")
const Table = preload("res://table_physics.gd")

const CAPTURE_WIDTH := 1920
const CAPTURE_HEIGHT := 1080
const CAPTURE_NAME := "lucid_visual_capture.png"
const FIXED_SHADER_TIME := 0.0

func _apply_ci_smoke_limits(root: Node) -> void:
	# Runtime-only overrides for CI smoke tests. The local A/B runner never passes --ci-smoke.
	if root is WorldEnvironment:
		var world := root as WorldEnvironment
		if world.environment:
			world.environment.glow_enabled = false
			world.environment.ssao_enabled = false
			world.environment.ssr_enabled = false
			world.environment.volumetric_fog_enabled = false
	if root is Light3D:
		(root as Light3D).shadow_enabled = false
	for child in root.get_children():
		_apply_ci_smoke_limits(child)

func _ready() -> void:
	var user_args := OS.get_cmdline_user_args()
	var ci_smoke_mode := user_args.has("--ci-smoke")
	var preview_mode := user_args.has("--preview")
	# Fixed window/viewport and camera. This harness does not load the practice scene.
	var base := BaseView.new()
	base.name = "VisualBase"
	add_child(base)
	# Fail closed if a dependent visual script (such as the imported broadcast camera)
	# failed to compile or the calibrated table did not load. Never save a black frame
	# and report PREVIEW_READY after the scene setup has failed.
	var base_materials: Variant = base.get("ball_materials")
	var loaded_table: Node = base.get_node_or_null("TableUltra")
	if not (base_materials is Array) or base_materials.size() != 8 or loaded_table == null:
		push_error("VISUAL_HARNESS_INITIALIZATION_FAILED: BaseView materials or TableUltra were not initialized")
		get_tree().quit(11)
		return
	if ci_smoke_mode:
		_apply_ci_smoke_limits(base)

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
	# CI smoke mode keeps the same scene/camera/assets but disables costly post effects and shortens sampling.
	var warmup_target := 8 if (ci_smoke_mode or preview_mode) else 24
	for frame in warmup_target:
		await get_tree().process_frame
	if ci_smoke_mode:
		_apply_ci_smoke_limits(base)

	# Local A/B runs preserve 120 samples; CI smoke only verifies the capture path with 8 samples.
	var sample_target := 8 if (ci_smoke_mode or preview_mode) else 120
	var frame_times_ms: Array[float] = []
	var previous_usec := Time.get_ticks_usec()
	for sample in sample_target:
		await get_tree().process_frame
		var current_usec := Time.get_ticks_usec()
		frame_times_ms.append(float(current_usec - previous_usec) / 1000.0)
		previous_usec = current_usec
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
	var capture_dir := "user://"
	var capture_file := CAPTURE_NAME
	var metadata_file := "capture-metadata.json"
	if preview_mode:
		capture_dir = "user://previews"
		var preview_stamp := Time.get_datetime_string_from_system().replace(":", "-").replace(" ", "_") + "-" + str(Time.get_ticks_usec())
		capture_file = "lucid_visual_preview_" + preview_stamp + ".png"
		metadata_file = "lucid_visual_preview_" + preview_stamp + "-metadata.json"
		var preview_dir_error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(capture_dir))
		if preview_dir_error != OK and preview_dir_error != ERR_ALREADY_EXISTS:
			push_error("VISUAL_HARNESS_CAPTURE_FAILED: preview output directory could not be created")
			get_tree().quit(6)
			return
	var capture_arg_seen := false
	for user_arg in user_args:
		if user_arg.begins_with("--capture-output="):
			if preview_mode:
				push_error("VISUAL_HARNESS_CAPTURE_FAILED: --preview cannot be combined with --capture-output")
				get_tree().quit(10)
				return
			if capture_arg_seen:
				push_error("VISUAL_HARNESS_CAPTURE_FAILED: duplicate capture output arguments")
				get_tree().quit(7)
				return
			capture_arg_seen = true
			var requested_dir := user_arg.substr("--capture-output=".length())
			var normalized_dir := requested_dir.replace("\\", "/")
			var allowed_root := "D:/Godot/test/LucidSnookerTestAgent/runs/"
			var valid_suffix := normalized_dir.ends_with("/A/captures") or normalized_dir.ends_with("/B/captures")
			if not normalized_dir.begins_with(allowed_root) or not valid_suffix or normalized_dir.contains("/../") or normalized_dir.contains("/./"):
				push_error("VISUAL_HARNESS_CAPTURE_FAILED: capture output path rejected")
				get_tree().quit(5)
				return
			capture_dir = requested_dir
			var dir_error := DirAccess.make_dir_recursive_absolute(capture_dir)
			if dir_error != OK and dir_error != ERR_ALREADY_EXISTS:
				push_error("VISUAL_HARNESS_CAPTURE_FAILED: capture directory could not be created")
				get_tree().quit(6)
				return

	var output_path := capture_dir.path_join(capture_file) if capture_dir != "user://" else "user://" + capture_file
	var metadata_path := capture_dir.path_join(metadata_file) if capture_dir != "user://" else "user://" + metadata_file
	if FileAccess.file_exists(output_path) or FileAccess.file_exists(metadata_path):
		push_error("VISUAL_HARNESS_CAPTURE_FAILED: refusing to overwrite existing capture artifacts")
		get_tree().quit(8)
		return
	var err := image.save_png(output_path)
	if err != OK:
		push_error("VISUAL_HARNESS_CAPTURE_FAILED: save_png error " + str(err))
		get_tree().quit(3)
		return

	var sorted_times: Array[float] = frame_times_ms.duplicate()
	sorted_times.sort()
	var frame_sum := 0.0
	var frame_min := INF
	var frame_max := 0.0
	for frame_time in frame_times_ms:
		frame_sum += frame_time
		frame_min = minf(frame_min, frame_time)
		frame_max = maxf(frame_max, frame_time)
	var frame_mean := frame_sum / maxf(1.0, float(frame_times_ms.size()))
	var frame_p95: float = float(sorted_times[int(floor(float(sorted_times.size() - 1) * 0.95))])

	var ball_regions: Array[Dictionary] = []
	for index in range(balls.size()):
		var ball := balls[index]
		var center := camera.unproject_position(Vector3(ball.location.x, Table.BALL_RADIUS, ball.location.y))
		var edge := camera.unproject_position(Vector3(ball.location.x + Table.BALL_RADIUS, Table.BALL_RADIUS, ball.location.y))
		ball_regions.append({
			"index": index,
			"value": ball.value,
			"screen_x": center.x,
			"screen_y": center.y,
			"radius_pixels": center.distance_to(edge)
		})

	var metadata := {
		"schema": "lucid-visual-capture-v1",
		"status": "CAPTURE_CREATED_NOT_VISUALLY_ACCEPTED",
		"width": image.get_width(),
		"height": image.get_height(),
		"camera_position": [camera.position.x, camera.position.y, camera.position.z],
		"camera_fov": camera.fov,
		"fixed_shader_time": FIXED_SHADER_TIME,
		"warmup_frames": warmup_target,
		"ci_smoke_mode": ci_smoke_mode,
		"preview_mode": preview_mode,
		"performance_samples": frame_times_ms,
		"performance": {
			"sample_count": frame_times_ms.size(),
			"mean_frame_ms": frame_mean,
			"p95_frame_ms": frame_p95,
			"min_frame_ms": frame_min,
			"max_frame_ms": frame_max,
			"mean_fps": 1000.0 / maxf(0.001, frame_mean),
			"p05_fps": 1000.0 / maxf(0.001, frame_p95)
		},
		"ball_regions": ball_regions,
		"capture_file": capture_file,
		"user_data_dir": OS.get_user_data_dir(),
		"capture_output_mode": "preview_user_data" if preview_mode else ("direct_agent_run_folder" if capture_dir != "user://" else "user_data"),
		"capture_output_dir": capture_dir,
		"viewport_width": get_viewport().size.x,
		"viewport_height": get_viewport().size.y
	}
	var file := FileAccess.open(metadata_path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(metadata, "\t"))
		file.close()
	print("VISUAL_HARNESS_CAPTURE_CREATED=", output_path)
	print("VISUAL_HARNESS_USER_DATA_DIR=", OS.get_user_data_dir())
	print("VISUAL_HARNESS_CAPTURE_DIR=", capture_dir)
	print("VISUAL_HARNESS_METADATA=", metadata_path)
	if preview_mode:
		print("VISUAL_HARNESS_PREVIEW_READY")
		return
	get_tree().quit(0)
