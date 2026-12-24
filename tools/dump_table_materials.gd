extends SceneTree

var frames := 0
var model: Node3D

func _initialize() -> void:
	var packed := load("res://external-assets/sketchfab-mark-peters-pool-table/pool-table-billiard-with-cues-balls.glb") as PackedScene
	model = packed.instantiate()
	root.add_child(model)
	process_frame.connect(_frame)

func _frame() -> void:
	frames += 1
	if frames != 3:
		return
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat == null or not ("PoolTable_MTL" in mat.resource_name):
				continue
			print("MESH=", mi.name, " SURFACE=", s, " MAT=", mat.resource_name, " CLASS=", mat.get_class())
			if mat is BaseMaterial3D:
				var bm := mat as BaseMaterial3D
				print("  color=", bm.albedo_color, " rough=", bm.roughness, " metal=", bm.metallic)
				_print_tex("albedo", bm.albedo_texture)
				_print_tex("normal", bm.normal_texture)
				_print_tex("roughness", bm.roughness_texture)
				_print_tex("metallic", bm.metallic_texture)
				_print_tex("ao", bm.ao_texture)
				_print_tex("emission", bm.emission_texture)
	quit()

func _print_tex(label: String, tex: Texture2D) -> void:
	if tex == null:
		print("  ", label, "=null")
		return
	var size := Vector2i.ZERO
	if tex is Texture2D:
		size = tex.get_size()
	print("  ", label, "=", tex.resource_path, " size=", size)
