extends RefCounted

const FILE: = "res://assets/table_ultra_data.bin"
const Finish: = preload("res://table_finish.gdshader")
const Physics: = preload("res://table_physics.gd")
const RAIL_TOP: = 0.039018
const TYPES: = {"Baize": 1, "Rosewood": 2, "Collars": 4, "Cushions": 5, "RolledLip": 5, "Spots": 7, "Weave": 9, "Hardware": 10, "Bracket": 11}

static func load_table() -> Node3D:

	if not OS.has_feature("editor"):
		var path: = OS.get_executable_path().get_base_dir().path_join(FILE.get_file())
		if FileAccess.file_exists(path):
			var external: = decode(path)
			if external != null:
				return external
			push_warning("Incompatible Ultra table. Using bundled calibrated table.")
	var bundled: = decode(FILE)
	assert (bundled != null, "Missing or damaged table asset")
	return bundled

static func decode(path: String) -> Node3D:
	var stream: = FileAccess.open(path, FileAccess.READ)
	if not stream or stream.get_length() < 36 or stream.get_length() > 32000000:
		return null
	var data: = stream.get_buffer(stream.get_length())
	if data.decode_u32(0) != 1179937895 or data.decode_u32(4) != 2 or data.decode_u32(8) != data.size():
		return null
	var count: = data.decode_u32(12)
	if count > data.size() - 28 or data.decode_u32(16) != 1313821514:
		return null
	var meta = JSON.parse_string(data.slice(20, 20 + count).get_string_from_utf8())
	if not meta is Dictionary or not meta.get("buffers") is Array or meta.buffers.size() != 1:
		return null
	if not meta.buffers[0] is Dictionary or meta.buffers[0].has("uri"):
		return null
	if not meta.get("nodes") is Array or meta.nodes.size() > 24 or not meta.get("meshes") is Array or meta.meshes.size() > 22:
		return null
	for key in ["images", "cameras", "animations", "skins", "extensionsRequired"]:
		if meta.has(key):
			return null
	var doc: = GLTFDocument.new()
	var state: = GLTFState.new()
	if doc.append_from_buffer(data, "", state) != OK:
		return null
	var table: = doc.generate_scene(state) as Node3D
	if not table:
		return null
	if not table.transform.is_equal_approx(Transform3D.IDENTITY) or not prepare(table):
		table.free()
		return null
	table.name = "TableUltra"
	pass
	return table

static func _image_texture(res_path: String) -> Texture2D:
	var texture := load(res_path) as Texture2D
	if texture != null:
		return texture
	push_error("Failed to load table image: " + res_path)
	return ImageTexture.new()

static func prepare(root: Node3D) -> bool:
	var seen: = {}
	var leg_count: = 0
	var mats: = {}
	var contact: = PlaneMesh.new()
	contact.size = Vector2(0.44, 0.44)
	var shade: = ShaderMaterial.new()
	shade.shader = preload("res://contact_shadow.gdshader")
	for node in root.find_children("*", "", true, false):
		if node is not MeshInstance3D:
			if node.get_class() != "Node3D" or not node.transform.is_equal_approx(Transform3D.IDENTITY):
				return false
			continue
		var part: = node as MeshInstance3D
		var key: = String(part.name)
		var kind: = int(TYPES.get(key, 0))
		if key.begins_with("GiltLeg") and key.trim_prefix("GiltLeg").to_int() in range(1, 9):
			kind = 3
			leg_count += 1
		if seen.has(key) or not part.transform.is_equal_approx(Transform3D.IDENTITY):
			return false
		if kind == 0 or not part.mesh or part.mesh.get_surface_count() != 1:
			return false
		seen[key] = true
		var bounds: = part.get_aabb()
		if not AABB(Vector3(-1.95, - 0.82, -1.05), Vector3(3.9, 0.88, 2.1)).encloses(bounds):
			return false
		if kind == 3 and absf(bounds.position.y + 0.818) > 0.0005:
			return false
		if kind == 1 or key == "Cushions":
			var target: = Vector2(Physics.HALF_LENGTH, Physics.HALF_WIDTH)
			target += Vector2.ONE * (0.042 if kind == 1 else 0.0545)
			if Vector2(bounds.end.x, bounds.end.z).distance_to(target) > 0.0005 or Vector2(bounds.position.x, bounds.position.z).distance_to( - target) > 0.0005:
				return false
			if absf(bounds.end.y - (0.0 if kind == 1 else RAIL_TOP)) > 0.0002:
				return false
		if not mats.has(kind):
			var mat: = ShaderMaterial.new()
			mat.shader = Finish
			mat.set_shader_parameter("kind", kind)
			mat.set_shader_parameter("rail_top", RAIL_TOP)
			if kind in [4, 5]:
				var path: = "res://media/lucid.jpg" if kind == 5 else "res://media/leather.jpg"
				var finish_texture: = load(path) as Texture2D
				if finish_texture == null:
					push_error("Missing table finish: " + path)
					return false
				mat.set_shader_parameter("emblem" if kind == 5 else "hide_grain", finish_texture)
			if kind == 4:
				var logo_texture: = load("res://media/lucid.jpg") as Texture2D
				if logo_texture != null:
					mat.set_shader_parameter("emblem", logo_texture)
			if kind == 2:
				var stamp: = Image.new()
				stamp.load_png_from_buffer(Marshalls.base64_to_raw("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"))
				stamp.generate_mipmaps()
				mat.set_shader_parameter("inscription", ImageTexture.create_from_image(stamp))
			if kind == 1:
				mat.set_shader_parameter("felt_color", _image_texture("res://external-assets/texturecan-snooker-cloth/fabrics_0075_color_1k.jpg"))
				mat.set_shader_parameter("felt_normal", _image_texture("res://external-assets/texturecan-snooker-cloth/fabrics_0075_normal_opengl_1k.png"))
				mat.set_shader_parameter("felt_roughness", _image_texture("res://external-assets/texturecan-snooker-cloth/fabrics_0075_roughness_1k.jpg"))
				mat.set_shader_parameter("felt_ao", _image_texture("res://external-assets/texturecan-snooker-cloth/fabrics_0075_ao_1k.jpg"))
			mats[kind] = mat
		part.material_override = mats[kind]
		if kind == 3:
			var shadow: = MeshInstance3D.new()
			shadow.mesh = contact
			shadow.material_override = shade
			shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			shadow.position = bounds.get_center()
			shadow.position.y = bounds.position.y + 0.001
			part.add_child(shadow)


		if kind in [1, 2, 4, 5, 7, 9, 10, 11]:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for tier in [Vector3(3.43, 0.119, 1.66), Vector3(3.45, 0.012, 1.68), Vector3(3.438, 0.006, 1.668)]:
		var fascia: = MeshInstance3D.new()
		var panel: = BoxMesh.new()
		panel.size = tier
		fascia.mesh = panel
		fascia.position.y = - 0.143 if tier.y > 0.1 else ( - 0.205 if tier.y > 0.01 else - 0.19)
		fascia.material_override = mats[2] if tier.y > 0.01 else mats[3]
		root.add_child(fascia)
	return seen.has_all(TYPES.keys()) and leg_count == 8
