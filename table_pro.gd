extends RefCounted

const FILE: = "res://assets/table_ultra_data.bin"
const Finish: = preload("res://table_finish.gdshader")
const Physics: = preload("res://table_physics.gd")
const RAIL_TOP: = 0.0395
# 原始 table_ultra_data.bin 里库顶就是 0.039018，边界校验只能比这个值
const ASSET_TOP: = 0.039018
const TYPES: = {"Baize": 1, "Rosewood": 2, "Collars": 4, "Cushions": 5, "RolledLip": 12, "Spots": 7, "Weave": 9, "Hardware": 10, "Bracket": 11}
# Stage58：库边整块程序化重建（真实 L 型剖面 + 4mm 包布圆角 + 沿库边 6mm 布点）。
# 原始 GLB 的 Cushions 是拉伸粗盒子（长库中段 0.74m 无顶点、剖面 6.6mm 硬台阶、库头刀口），
# 顶点位移做过 3mm 圆角全部失败（正对 1 像素差 / 低角出面板接缝），只能重建。
const ProCushions: = preload("res://table_cushions.gd")
const CUSHION_PROC: = true
const HIDE_COLLARS: = false
# Stage61：袋口内衬整块程序化重建（原 Collars 是皮革杯+网袋焊死的 520k 面一件）。
const ProPockets: = preload("res://table_pockets.gd")
const POCKET_PROC: = true

# Stage53：袋口视觉宽度收窄。袋口形状烘在 GLB 网格里、没有可调参数，
# 因此在运行时对 Cushions 顶点按袋心沿库边走向做压缩。
const JAW_NARROW: = true
const JAW_NARROW_COLLARS: = false
const JAW_COLLAR_MIN_Y: = -0.010
const JAW_MID_TIP: = 0.0895
const JAW_MID_SCALE: = 0.6145
const JAW_MID_FADE: = 0.075
const JAW_CORNER_TIP: = 0.1385
const JAW_CORNER_SCALE: = 0.4903
const JAW_CORNER_FADE: = 0.090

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

static func _jaw_curve(t: float, tip: float, k: float, fade: float) -> float:

	if t <= 0.0:
		return 0.0
	if t >= tip + fade:
		return t
	if t <= tip:
		return t * k
	var s: = (t - tip) / fade
	return lerpf(tip * k, t, s * s * (3.0 - 2.0 * s))

static func _jaw_axis(a: float, span: float) -> float:

	var t: = _jaw_curve(a, JAW_MID_TIP, JAW_MID_SCALE, JAW_MID_FADE)
	var d: = span - t
	if d <= 0.0:
		return t
	return span - _jaw_curve(d, JAW_CORNER_TIP, JAW_CORNER_SCALE, JAW_CORNER_FADE)

static func _narrow_pockets(mesh: ArrayMesh, min_y: float) -> ArrayMesh:

	if mesh == null or mesh.get_surface_count() != 1:
		return null
	var arrays: = mesh.surface_get_arrays(0)
	if arrays[Mesh.ARRAY_VERTEX] == null:
		return null
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals = arrays[Mesh.ARRAY_NORMAL]
	var hl: = Physics.HALF_LENGTH
	var hw: = Physics.HALF_WIDTH
	var moved: = PackedVector3Array()
	moved.resize(verts.size())
	var has_normal: bool = normals is PackedVector3Array and normals.size() == verts.size()
	var fixed: = PackedVector3Array()
	if has_normal:
		fixed.resize(verts.size())
	var eps: = 0.0004
	var changed: = 0
	for i in verts.size():
		var v: = verts[i]
		var ax: = absf(v.x)
		var az: = absf(v.z)
		var nx: = _jaw_axis(ax, hl)
		var nz: = _jaw_axis(az, hw)
		if absf(nx - ax) > 0.000001 or absf(nz - az) > 0.000001:
			changed += 1
		if v.y < min_y:
			moved[i] = v
			continue
		moved[i] = Vector3(nx if v.x >= 0.0 else - nx, v.y, nz if v.z >= 0.0 else - nz)
		if has_normal:
			var n: Vector3 = normals[i]
			var kx: = clampf((_jaw_axis(ax + eps, hl) - nx) / eps, 0.18, 1.0)
			var kz: = clampf((_jaw_axis(az + eps, hw) - nz) / eps, 0.18, 1.0)
			fixed[i] = Vector3(n.x / kx, n.y, n.z / kz).normalized()
	if changed == 0:
		return null
	arrays[Mesh.ARRAY_VERTEX] = moved
	if has_normal:
		arrays[Mesh.ARRAY_NORMAL] = fixed
	var rebuilt: = ArrayMesh.new()
	rebuilt.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var before: = mesh.get_aabb()
	var after: = rebuilt.get_aabb()
	if absf(after.end.x - before.end.x) > 0.001 or absf(after.end.z - before.end.z) > 0.001 or absf(after.end.y - before.end.y) > 0.001:
		push_warning("Jaw narrowing changed the cushion envelope; keeping the baked pockets.")
		return null
	print("[table_pro] jaw narrowing applied to %d of %d cushion vertices" % [changed, verts.size()])
	return rebuilt

# Stage57：库头端面 3mm 全圆角（网格层）。
# 端面与库鼻在网格里是粗面相交（尖端附近最长的边 52mm），直接挪顶点只会得到折角，
# 所以先在 12 个尖端 8mm 内做保形细分（按边中点去重，同一中点全网格共用，不留 T 形接缝），
# 再把落在圆角方区内的顶点沿圆角圆心径向投影到 R=3mm 的四分之一圆弧上。
const JAW_ROUND: = false
const JAW_ROUND_R: = 0.003
const JAW_ROUND_CAPTURE: = 0.006
const JAW_ROUND_SEG: = 0.0005
const JAW_ROUND_ROUNDS: = 9
const JAW_ROUND_NUDGE: = 0.0006
# 库鼻顶部的圆边（y≈0.0379~0.0390）不动：那里的转折已经靠原网格圆过去了，
# 再插入圆角会在顶面拉出一条细棱。
const JAW_ROUND_TOP: = 0.0375
const JAW_ROUND_FADE: = 0.0015
# 库鼻端面那条棱不是竖直线：它随高度后退（顶面在鼻面线上，球心高度处后退约 2.6mm），
# 圆角必须跟着这条斜棱走，否则只能切到最上面几毫米。
const JAW_ROUND_EDGE_BACK: = 0.0026
const JAW_ROUND_EDGE_SPAN: = 0.013
const JAW_TIP_SIDE: = 0.0567
const JAW_TIP_CORNER_X: = 1.7258
const JAW_TIP_CORNER_Z: = 0.8296

static func _jaw_frames() -> Array:

	var hw: = Physics.HALF_WIDTH
	var hl: = Physics.HALF_LENGTH
	var frames: = []
	for sx in [1.0, - 1.0]:
		for sz in [1.0, - 1.0]:
			frames.append([Vector3(JAW_TIP_SIDE * sx, 0.0, hw * sz), Vector3(0.0, 0.0, - sz), Vector3(sx, 0.0, 0.0)])
			frames.append([Vector3(JAW_TIP_CORNER_X * sx, 0.0, hw * sz), Vector3(0.0, 0.0, - sz), Vector3( - sx, 0.0, 0.0)])
			frames.append([Vector3(hl * sx, 0.0, JAW_TIP_CORNER_Z * sz), Vector3( - sx, 0.0, 0.0), Vector3(0.0, 0.0, - sz)])
	return frames

static func _edge_back(h: float) -> float:
	# 棱线在不同高度相对鼻面的后退量（线性近似实测两点）。
	return - clampf((RAIL_TOP - h) / JAW_ROUND_EDGE_SPAN, 0.0, 1.0) * JAW_ROUND_EDGE_BACK

static func _in_tip_box(p: Vector3, frames: Array, cap: float) -> bool:

	for fr in frames:
		var d: = p - (fr[0] as Vector3)
		var u: = d.dot(fr[1])
		var v: = d.dot(fr[2])
		if u > - cap and u < cap and v > - cap and v < cap and p.y < JAW_ROUND_TOP:
			return true
	return false

static func _fillet_point(p: Vector3, fr: Array, r: float) -> Vector3:
	# 库鼻平面：u=0；端面：v=0；实体在 u<=0 且 v>=0 一侧。圆角圆心在 (u=-r, v=+r)。
	var origin: Vector3 = fr[0]
	var en: Vector3 = fr[1]
	var et: Vector3 = fr[2]
	var d: = p - origin
	var v: = d.dot(et)
	var back: = _edge_back(p.y)
	var u: = d.dot(en) - back
	if u < - r - 0.0000001 or u > 0.0000001 or v < - 0.0000001 or v > r + 0.0000001:
		return p
	var cn: = u + r
	var ct: = v - r
	var planar: = sqrt(cn * cn + ct * ct)
	if planar <= r or planar < 0.0000001:
		return p
	var k: = r / planar
	var arc: = origin + en * (k * cn - r + back) + et * (k * ct + r) + Vector3(0.0, d.y, 0.0)
	# 库顶盖面保持原样：只在库鼻布面高度内做圆角，向上 2.5mm 内平滑收掉，
	# 否则顶面被径向内推会在台面上拉出一条细棱。
	var fade_h: = JAW_ROUND_FADE
	var top: = JAW_ROUND_TOP
	var f: = clampf((top - p.y) / fade_h, 0.0, 1.0)
	if f <= 0.0:
		return p
	if f >= 1.0:
		return arc
	return p.lerp(arc, f)

static func _fillet_normal(p: Vector3, fr: Array, r: float) -> Vector3:

	var origin: Vector3 = fr[0]
	var en: Vector3 = fr[1]
	var et: Vector3 = fr[2]
	var d: = p - origin
	var cn: = d.dot(en) - _edge_back(p.y) + r
	var ct: = d.dot(et) - r
	var planar: = sqrt(cn * cn + ct * ct)
	if planar < 0.0000001:
		return en
	return (en * (cn / planar) + et * (ct / planar)).normalized()

static func _round_jaws(mesh: ArrayMesh, r: float) -> ArrayMesh:

	if mesh == null or mesh.get_surface_count() != 1:
		return null
	var arrays: = mesh.surface_get_arrays(0)
	if arrays[Mesh.ARRAY_VERTEX] == null or arrays[Mesh.ARRAY_INDEX] == null:
		return null
	var verts: PackedVector3Array = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var raw_normal = arrays[Mesh.ARRAY_NORMAL]
	var has_normal: bool = raw_normal is PackedVector3Array and (raw_normal as PackedVector3Array).size() == verts.size()
	var normals: = PackedVector3Array()
	if has_normal:
		normals = (raw_normal as PackedVector3Array).duplicate()
	var raw_tangent = arrays[Mesh.ARRAY_TANGENT]
	var has_tangent: bool = raw_tangent is PackedFloat32Array and (raw_tangent as PackedFloat32Array).size() == verts.size() * 4
	var tangents: = PackedFloat32Array()
	if has_tangent:
		tangents = (raw_tangent as PackedFloat32Array).duplicate()
	var raw_uv = arrays[Mesh.ARRAY_TEX_UV]
	var has_uv: bool = raw_uv is PackedVector2Array and (raw_uv as PackedVector2Array).size() == verts.size()
	var uvs: = PackedVector2Array()
	if has_uv:
		uvs = (raw_uv as PackedVector2Array).duplicate()
	var idx: PackedInt32Array = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).duplicate()
	var frames: = _jaw_frames()
	var cap: = JAW_ROUND_CAPTURE
	var seg: = JAW_ROUND_SEG
	var added: = 0
	for _round in JAW_ROUND_ROUNDS:
		var mids: = {}
		var out: = PackedInt32Array()
		var touched: = false
		var t: = 0
		while t < idx.size():
			var tri: = [idx[t], idx[t + 1], idx[t + 2]]
			var m: = [ - 1, - 1, - 1]
			var ends: = [[tri[0], tri[1]], [tri[1], tri[2]], [tri[2], tri[0]]]
			for j in 3:
				var i0: int = ends[j][0]
				var i1: int = ends[j][1]
				var key: = "%d_%d" % [mini(i0, i1), maxi(i0, i1)]
				if mids.has(key):
					m[j] = mids[key]
					continue
				var va: = verts[i0]
				var vb: = verts[i1]
				if va.distance_to(vb) <= seg or not _in_tip_box((va + vb) * 0.5, frames, cap):
					continue
				var nv: = verts.size()
				verts.append((va + vb) * 0.5)
				if has_normal:
					normals.append((normals[i0] + normals[i1]).normalized())
				if has_tangent:
					for q in 4:
						tangents.append((tangents[i0 * 4 + q] + tangents[i1 * 4 + q]) * 0.5)
				if has_uv:
					uvs.append((uvs[i0] + uvs[i1]) * 0.5)
				mids[key] = nv
				m[j] = nv
				added += 1
				touched = true
			var a: int = tri[0]
			var b: int = tri[1]
			var c: int = tri[2]
			var ab: int = m[0]
			var bc: int = m[1]
			var ca: int = m[2]
			var n: = 0
			if ab >= 0:
				n += 1
			if bc >= 0:
				n += 1
			if ca >= 0:
				n += 1
			if n == 0:
				out.append_array([a, b, c])
			elif n == 1:
				if ab >= 0:
					out.append_array([a, ab, c, ab, b, c])
				elif bc >= 0:
					out.append_array([a, b, bc, a, bc, c])
				else:
					out.append_array([a, b, ca, ca, b, c])
			elif n == 2:
				if ab >= 0 and bc >= 0:
					out.append_array([b, bc, ab, a, ab, c, ab, bc, c])
				elif bc >= 0 and ca >= 0:
					out.append_array([c, ca, bc, a, b, bc, bc, ca, a])
				else:
					out.append_array([a, ab, ca, ab, b, ca, ca, b, c])
			else:
				out.append_array([a, ab, ca, ab, b, bc, ca, bc, c, ab, bc, ca])
			t += 3
		idx = out
		if not touched:
			break
	if added == 0:
		return null
	var moved: = 0
	for i in verts.size():
		var p: = verts[i]
		for fr in frames:
			var q: = _fillet_point(p, fr, r)
			if not q.is_equal_approx(p):
				verts[i] = q
				if has_normal:
					var f: = clampf((JAW_ROUND_TOP - p.y) / JAW_ROUND_FADE, 0.0, 1.0)
					var an: = _fillet_normal(q, fr, r)
					normals[i] = (normals[i] * (1.0 - f) + an * f).normalized()
				moved += 1
				break
	if moved == 0:
		return null
	arrays[Mesh.ARRAY_VERTEX] = verts
	if has_normal:
		arrays[Mesh.ARRAY_NORMAL] = normals
	if has_tangent:
		arrays[Mesh.ARRAY_TANGENT] = tangents
	if has_uv:
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var rebuilt: = ArrayMesh.new()
	rebuilt.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	print("[table_pro] jaw fillet r=%.4f added_verts=%d moved_verts=%d tris=%d" % [r, added, moved, idx.size() / 3])
	return rebuilt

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
		if key == "Collars" and HIDE_COLLARS:
			part.visible = false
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
			if absf(bounds.end.y - (0.0 if kind == 1 else ASSET_TOP)) > 0.0002:
				return false
		if key == "Cushions" and CUSHION_PROC:
			var built: = ProCushions.build(Physics.HALF_LENGTH, Physics.HALF_WIDTH, Physics.CORNER_GAP, Physics.SIDE_GAP)
			if built != null:
				part.mesh = built
				push_warning("[table] Cushions rebuilt procedurally")
			else:
				push_error("[table] procedural cushions failed")
				return false
		elif key == "Cushions" and JAW_NARROW:
			var narrowed: = _narrow_pockets(part.mesh as ArrayMesh, - 1.0)
			if narrowed != null:
				part.mesh = narrowed
		if key == "Cushions" and not CUSHION_PROC and JAW_ROUND:
			var filleted: = _round_jaws(part.mesh as ArrayMesh, JAW_ROUND_R)
			if filleted != null:
				part.mesh = filleted
		if key == "Collars" and POCKET_PROC:
			var pocket_mesh: = ProPockets.build(Physics.HALF_LENGTH, Physics.HALF_WIDTH, Physics.CORNER_GAP, Physics.SIDE_GAP)
			if pocket_mesh != null:
				part.mesh = pocket_mesh
				push_warning("[table] Collars rebuilt procedurally")
			else:
				push_error("[table] procedural pockets failed")
				return false
		if key == "Collars" and JAW_NARROW_COLLARS:
			var trimmed: = _narrow_pockets(part.mesh as ArrayMesh, JAW_COLLAR_MIN_Y)
			if trimmed != null:
				part.mesh = trimmed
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
			if kind in [1, 5]:
				mat.set_shader_parameter("felt_color", _image_texture("res://external-assets/texturecan-snooker-cloth/fabrics_0075_color_1k.jpg"))
				mat.set_shader_parameter("felt_normal", _image_texture("res://external-assets/texturecan-snooker-cloth/fabrics_0075_normal_opengl_1k.png"))
				mat.set_shader_parameter("felt_roughness", _image_texture("res://external-assets/texturecan-snooker-cloth/fabrics_0075_roughness_1k.jpg"))
				mat.set_shader_parameter("felt_ao", _image_texture("res://external-assets/texturecan-snooker-cloth/fabrics_0075_ao_1k.jpg"))
			mats[kind] = mat
		part.material_override = mats[kind]
		if kind == 3:
			var shadow: = MeshInstance3D.new()
			shadow.mesh = contact
			var leg_shade: = shade.duplicate() as ShaderMaterial
			leg_shade.set_shader_parameter("tint", Vector3(0.0, 0.0, 0.0))
			shadow.material_override = leg_shade
			shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			shadow.position = bounds.get_center()
			shadow.position.y = bounds.position.y + 0.001
			part.add_child(shadow)


		if kind in [1, 2, 4, 5, 7, 9, 10, 11]:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if key == "RolledLip":
			# v5.3.7：实拍世锦赛袋口没有这一圈凸起黑边，袋口由台呢包布袋角 + 暗袋喉构成。
			part.visible = false

	for tier in [Vector3(3.43, 0.119, 1.66), Vector3(3.45, 0.012, 1.68), Vector3(3.438, 0.006, 1.668)]:
		var fascia: = MeshInstance3D.new()
		var panel: = BoxMesh.new()
		panel.size = tier
		fascia.mesh = panel
		fascia.position.y = - 0.143 if tier.y > 0.1 else ( - 0.205 if tier.y > 0.01 else - 0.19)
		fascia.material_override = mats[2] if tier.y > 0.01 else mats[3]
		root.add_child(fascia)
	return seen.has_all(TYPES.keys()) and leg_count == 8
