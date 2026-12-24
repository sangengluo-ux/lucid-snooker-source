extends SceneTree

var frames := 0
var model: Node3D
var camera: Camera3D

func _initialize() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#201b18")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#fff0dd")
	environment.ambient_light_energy = 0.32
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 0.95

	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	root.add_child(world_environment)

	var packed_scene := load("res://external-assets/sketchfab-mark-peters-pool-table/pool-table-billiard-with-cues-balls.glb") as PackedScene
	model = packed_scene.instantiate() as Node3D
	root.add_child(model)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-46.0, -34.0, 0.0)
	key_light.light_color = Color("#fff1dc")
	key_light.light_energy = 1.55
	key_light.shadow_enabled = true
	root.add_child(key_light)

	var fill_light := OmniLight3D.new()
	fill_light.position = Vector3(-2.4, 1.9, 1.8)
	fill_light.light_color = Color("#dce8ff")
	fill_light.light_energy = 0.32
	fill_light.omni_range = 6.0
	root.add_child(fill_light)

	camera = Camera3D.new()
	camera.fov = 40.0
	camera.near = 0.01
	camera.far = 100.0
	root.add_child(camera)

	process_frame.connect(_on_process_frame)

func _on_process_frame() -> void:
	frames += 1
	if frames == 3:
		_fit_camera()
	if frames == 90:
		var image := root.get_texture().get_image()
		var output_path := "D:/Godot/diagnostics/sketchfab-pool-godot-preview.png"
		var error := image.save_png(output_path)
		print("preview_save=", output_path, " error=", error)
		quit()

func _fit_camera() -> void:
	var bounds := AABB()
	var has_bounds := false
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		var local_bounds := mesh_instance.get_aabb()
		var global_bounds := mesh_instance.global_transform * local_bounds
		if has_bounds:
			bounds = bounds.merge(global_bounds)
		else:
			bounds = global_bounds
			has_bounds = true

	var center := bounds.get_center() if has_bounds else Vector3(0.0, 0.45, 0.0)
	var size := bounds.size if has_bounds else Vector3(2.8, 0.85, 1.6)
	var radius: float = max(size.x, size.z) * 0.72
	camera.position = center + Vector3(radius * 1.12, radius * 0.78, radius * 1.22)
	camera.look_at(center + Vector3(0.0, size.y * 0.08, 0.0), Vector3.UP)
	print("model_bounds=", bounds, " size=", size)
