extends SceneTree

var frames := 0
var model: Node3D

func _initialize() -> void:
	var packed := load("res://external-assets/sketchfab-mark-peters-pool-table/pool-table-billiard-with-cues-balls.glb") as PackedScene
	model = packed.instantiate() as Node3D
	root.add_child(model)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	frames += 1
	if frames != 3:
		return
	print("ROOT name=", model.name, " transform=", model.transform)
	_dump(model, 0)
	quit()

func _dump(node: Node, depth: int) -> void:
	var prefix := ""
	for i in depth:
		prefix += "  "
	var line := prefix + node.name + " [" + node.get_class() + "]"
	if node is Node3D:
		var n3 := node as Node3D
		line += " pos=" + str(n3.position) + " scale=" + str(n3.scale)
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			var bounds := mi.global_transform * mi.get_aabb()
			line += " AABB=" + str(bounds)
			var mats: Array[String] = []
			if mi.mesh:
				for s in mi.mesh.get_surface_count():
					var mat := mi.mesh.surface_get_material(s)
					mats.append(mat.resource_name if mat else "<null>")
			line += " mats=" + str(mats)
	print(line)
	for child in node.get_children():
		_dump(child, depth + 1)
