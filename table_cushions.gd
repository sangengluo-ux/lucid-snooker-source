extends RefCounted
# Stage58：程序化重建库边（Cushions）。
#
# 为什么重建：原始 GLB 的 Cushions 是 6 段拉伸粗盒子——长库中段 0.74m 内 0 个顶点，
# 剖面里还有一条 6.6mm 的硬台阶（下部面比库鼻线后退 15.5mm，然后平跳出来），
# 库头是刀口。任何"挪顶点做圆角"都是在粗面上打补丁，近景一定留接缝。
#
# 这里按真实 L 型斯诺克库边重新生成整块：
#   1. 剖面：床面处后退 4mm 的 under-cut，向上收成库鼻脊（y=0.0372），
#      翻过 2.4mm 包布圆边到库顶（0.0395，GB/T 22751-2008 标称 39.5±0.5），库背 0.0545，底面 -0.0004。
#   2. 平面：库鼻线 + 库头竖直圆角（R=4mm，切点正好落在物理鼻尖上）+
#      袋口 facing + 库背，围成每条库的平面轮廓。
#   3. 每层轮廓按剖面的内退量 u 整体内缩 → 布边圆角是几何做出来的，不是着色画出来的。
#   4. 沿库边 6mm 布点，让台呢纹理/法线真正有东西可贴。

const RAIL_TOP: = 0.0395
const BACK: = 0.0545
const BOTTOM: = -0.0004
const TIP_R: = 0.004
const STEP: = 0.006
const FACE_SAMPLES: = 6
const ARC_SAMPLES: = 8

# (u, y)：u = 相对库鼻线的内退量（米）。床面→库鼻脊→包布圆边→库顶。
const SECTION = [
	[0.00400, BOTTOM], 
	[0.00370, 0.00350], 
	[0.00320, 0.01000], 
	[0.00260, 0.01700], 
	[0.00190, 0.02400], 
	[0.00130, 0.02950], 
	[0.00070, 0.03350], 
	[0.00030, 0.03550], 
	[0.00000, 0.03720], 
	[0.00060, 0.03820], 
	[0.00140, 0.03870], 
	[0.00240, RAIL_TOP], 
]

static func _world(seg: Dictionary, p: Vector2) -> Vector2:

	var o: Vector2 = seg["o"]
	var a: Vector2 = seg["a"]
	var n: Vector2 = seg["n"]
	return Vector2(o.x + a.x * p.x + n.x * p.y, o.y + a.y * p.x + n.y * p.y)


static func _dir_world(seg: Dictionary, d: Vector2) -> Vector2:

	var a: Vector2 = seg["a"]
	var n: Vector2 = seg["n"]
	return Vector2(a.x * d.x + n.x * d.y, a.y * d.x + n.y * d.y).normalized()


static func facings(hl: float, hw: float, corner_gap: float, side_gap: float) -> Array:
	# Stage61：输出每条库两端的 facing（袋口面）在世界 xz 上的线段，供袋口重建对接。
	# tip  = 库鼻尖处的 facing 起点（袋口口的角点，落在物理鼻尖上）
	# back = facing 与库背的交点
	var out: = []
	var u: = SECTION[0][0]
	for seg in _specs(hl, hw, corner_gap, side_gap):
		var length: float = seg["L"]
		for pair in [[0.0, true, seg["start"]], [length, false, seg["end"]]]:
			var k: Dictionary = _corner(u, pair[0], pair[1], pair[2])
			var w_back: = BACK - u
			var back0: Vector2 = _line_hit(Vector2(0.0, w_back), Vector2(1.0, 0.0), k["apex"] + k["n_in"] * u, k["fin"])
			out.append({
				"tip": _world(seg, k["face"]),
				"back": _world(seg, back0),
				"dir": _dir_world(seg, k["fin"]),
			})
	return out


static func build(hl: float, hw: float, corner_gap: float, side_gap: float) -> ArrayMesh:

	var specs: = _specs(hl, hw, corner_gap, side_gap)
	var verts: = PackedVector3Array()
	var idx: = PackedInt32Array()
	var tris: = 0
	for seg in specs:
		tris += _add_cushion(seg, verts, idx)
	if verts.is_empty() or idx.is_empty():
		return null
	var normals: = PackedVector3Array()
	normals.resize(verts.size())
	for i in verts.size():
		normals[i] = Vector3.ZERO
	for t in range(0, idx.size(), 3):
		var a: = verts[idx[t]]
		var b: = verts[idx[t + 1]]
		var c: = verts[idx[t + 2]]
		var n: = (b - a).cross(c - a)
		normals[idx[t]] += n
		normals[idx[t + 1]] += n
		normals[idx[t + 2]] += n
	for i in verts.size():
		var n: = normals[i]
		normals[i] = n.normalized() if n.length_squared() > 0.0 else Vector3.UP
	var mesh: = ArrayMesh.new()
	var arrays: = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	print("[cushions] proc verts=%d tris=%d" % [verts.size(), tris])
	return mesh

static func _specs(hl: float, hw: float, cg: float, sg: float) -> Array:

	var long_len: = hl - cg - sg
	var short_len: = 2.0 * (hw - cg)
	var out: = []
	# 长库 z=+HW：中袋→角袋，角袋→中袋（s 沿 +x）
	out.append({"o": Vector2(sg, hw), "a": Vector2(1.0, 0.0), "L": long_len, "start": "square", "end": "diag"})
	out.append({"o": Vector2( - (hl - cg), hw), "a": Vector2(1.0, 0.0), "L": long_len, "start": "diag", "end": "square"})
	# 长库 z=-HW：a=(-1,0) 使 n=(0,-1)
	out.append({"o": Vector2( - sg, - hw), "a": Vector2( - 1.0, 0.0), "L": long_len, "start": "square", "end": "diag"})
	out.append({"o": Vector2(hl - cg, - hw), "a": Vector2( - 1.0, 0.0), "L": long_len, "start": "diag", "end": "square"})
	# 短库 x=+HL：a=(0,-1) 使 n=(1,0)
	out.append({"o": Vector2(hl, hw - cg), "a": Vector2(0.0, - 1.0), "L": short_len, "start": "diag", "end": "diag"})
	out.append({"o": Vector2( - hl, - (hw - cg)), "a": Vector2(0.0, 1.0), "L": short_len, "start": "diag", "end": "diag"})
	for seg in out:
		seg["n"] = Vector2( - seg["a"].y, seg["a"].x)
	return out

static func _inward(fin: Vector2, at_start: bool) -> Vector2:
	# fin：facing 沿库体向里的走向；n_in：facing 面指向库体内部的法线
	var n: = fin.rotated( - PI * 0.5)
	if (n.x > 0.0) != at_start:
		n = - n
	return n.normalized()

static func _corner(u: float, tip_s: float, at_start: bool, kind: String) -> Dictionary:
	# 库头竖直圆角：圆心、半径、鼻线切点、facing 切点
	var r: = TIP_R
	var ru: = maxf(r - u, 0.0003)
	var df: = Vector2(1.0, 0.0) if at_start else Vector2( - 1.0, 0.0)
	var fin: = Vector2(0.7071068, 0.7071068) if kind == "diag" else Vector2(0.0, 1.0)
	if not at_start:
		fin = Vector2(fin.x, fin.y)
		if kind == "diag":
			fin = Vector2( - 0.7071068, 0.7071068)
	var n_in: = _inward(fin, at_start)
	var phi: = acos(clampf(df.dot(fin), - 1.0, 1.0))
	var t: = r / maxf(tan(phi * 0.5), 0.0001)
	var d: = r / maxf(sin(phi * 0.5), 0.0001)
	var outward: = - 1.0 if at_start else 1.0
	var apex: = Vector2(tip_s + outward * t, 0.0)
	var bis: = (df + fin).normalized()
	var c: = apex + bis * d
	var t_front: = Vector2(c.x, u)
	var t_face: = c - n_in * ru
	return {"c": c, "ru": ru, "fin": fin, "n_in": n_in, "apex": apex, "front": t_front, "face": t_face}

static func _line_hit(p1: Vector2, d1: Vector2, p2: Vector2, d2: Vector2) -> Vector2:
	# 两条直线的交点
	var den: = d1.x * d2.y - d1.y * d2.x
	if absf(den) < 0.000001:
		return p2
	var s: = ((p2 - p1).x * d2.y - (p2 - p1).y * d2.x) / den
	return p1 + d1 * s

static func _polygon(u: float, seg: Dictionary) -> PackedVector2Array:

	var length: float = seg["L"]
	var k0: Dictionary = _corner(u, 0.0, true, seg["start"])
	var k1: Dictionary = _corner(u, length, false, seg["end"])
	var w_back: = BACK - u
	# 两端 facing 与库背的交点
	var back0: Vector2 = _line_hit(Vector2(0.0, w_back), Vector2(1.0, 0.0), k0["apex"] + k0["n_in"] * u, k0["fin"])
	var back1: Vector2 = _line_hit(Vector2(0.0, w_back), Vector2(1.0, 0.0), k1["apex"] + k1["n_in"] * u, k1["fin"])
	var nose_steps: = maxi(2, int(round(length / STEP)))
	var back_steps: = maxi(2, int(round(length / STEP)))
	var pts: = PackedVector2Array()
	# 起端 facing：库背 → 圆角切点
	_push(pts, back0, false)
	for i in range(1, FACE_SAMPLES + 1):
		_push(pts, back0.lerp(k0["face"], float(i) / float(FACE_SAMPLES)), false)
	# 起端圆角：facing 切点 → 鼻线切点
	_push(pts, k0["face"], false)
	_arc(pts, k0["c"], k0["ru"], k0["face"], k0["front"], ARC_SAMPLES)
	# 库鼻线
	var a: Vector2 = k0["front"]
	var b: Vector2 = k1["front"]
	for i in range(1, nose_steps + 1):
		_push(pts, a.lerp(b, float(i) / float(nose_steps)), false)
	# 末端圆角：鼻线切点 → facing 切点
	_arc(pts, k1["c"], k1["ru"], k1["front"], k1["face"], ARC_SAMPLES)
	# 末端 facing：切点 → 库背
	for i in range(1, FACE_SAMPLES + 1):
		_push(pts, k1["face"].lerp(back1, float(i) / float(FACE_SAMPLES)), false)
	# 库背：回到起点（末点与首点重合，丢掉）
	for i in range(1, back_steps + 1):
		_push(pts, back1.lerp(back0, float(i) / float(back_steps)), false)
	while pts.size() > 1 and pts[pts.size() - 1].distance_to(pts[0]) < 0.0000005:
		pts.remove_at(pts.size() - 1)
	return pts

static func _push(pts: PackedVector2Array, p: Vector2, allow_dup: bool) -> void :
	if not allow_dup and pts.size() > 0 and pts[pts.size() - 1].distance_to(p) < 0.0000012:
		return
	pts.append(p)

static func _arc(pts: PackedVector2Array, c: Vector2, r: float, from_p: Vector2, to_p: Vector2, steps: int) -> void :
	var a0: = atan2(from_p.y - c.y, from_p.x - c.x)
	var a1: = atan2(to_p.y - c.y, to_p.x - c.x)
	var delta: = a1 - a0
	while delta > PI:
		delta -= TAU
	while delta < - PI:
		delta += TAU
	for i in range(1, steps + 1):
		var t: = a0 + delta * float(i) / float(steps)
		_push(pts, c + Vector2(cos(t), sin(t)) * r, false)

static func _add_cushion(seg: Dictionary, verts: PackedVector3Array, idx: PackedInt32Array) -> int:

	var base: = verts.size()
	var first_tri: = idx.size()
	var o: Vector2 = seg["o"]
	var a: Vector2 = seg["a"]
	var n: Vector2 = seg["n"]
	var rings: = []
	for s in SECTION:
		var poly: = _polygon(s[0], seg)
		var ring: = PackedInt32Array()
		for p in poly:
			ring.append(verts.size())
			verts.append(Vector3(o.x + a.x * p.x + n.x * p.y, s[1], o.y + a.y * p.x + n.y * p.y))
		rings.append(ring)
	var m: int = (rings[0] as PackedInt32Array).size()
	for k in rings.size() - 1:
		var r0: PackedInt32Array = rings[k]
		var r1: PackedInt32Array = rings[k + 1]
		for i in m:
			var j: = (i + 1) % m
			idx.append_array([r0[i], r0[j], r1[j], r0[i], r1[j], r1[i]])
	# 底盖 / 顶盖（扇形）
	for cap in [0, rings.size() - 1]:
		var ring: PackedInt32Array = rings[cap]
		var y: float = SECTION[cap][1]
		var ring_y: float = y
		var center: = Vector3.ZERO
		for vi in ring:
			center += verts[vi]
		center /= float(ring.size())
		var cv: = verts.size()
		verts.append(Vector3(center.x, ring_y, center.z))
		for i in m:
			var j: = (i + 1) % m
			idx.append_array([cv, ring[i], ring[j]])
	# 统一朝外：算有符号体积
	var vol: = 0.0
	for t in range(first_tri, idx.size(), 3):
		var p0: = verts[idx[t]]
		var p1: = verts[idx[t + 1]]
		var p2: = verts[idx[t + 2]]
		vol += p0.dot(p1.cross(p2))
	if vol < 0.0:
		for t in range(first_tri, idx.size(), 3):
			var tmp: = idx[t + 1]
			idx[t + 1] = idx[t + 2]
			idx[t + 2] = tmp
	return (idx.size() - first_tri) / 3
